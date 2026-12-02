extends CharacterBody2D

@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D

@export var enemy_data: EnemyData

enum EnemyState { IDLE, CHASE, ATTACK, DASH }
enum DashPhase { WINDUP, DASHING, RECOVER }

var current_enemy_state: EnemyState = EnemyState.IDLE
var player: Node2D = null
var enemy_current_health: float
var has_died: bool = false
var current_hit_frame: int
@onready var collision_shape_2d: CollisionShape2D = $CollisionShape2D
const XP_COIN = preload("res://xp_coin.tscn")
var flash_tween: Tween

@onready var seperation_area: Area2D = $seperation_area
@export var separation_radius: float = 24.0
@export var separation_strength: float = 1.5
var lateral_bias: float
@export var damage_number_offset: Vector2 = Vector2(0, -20)
@export var crit_shake_amount: float = 3.0
var _last_number: DamageNumber = null

var knockback_velocity: Vector2 = Vector2.ZERO
var status_effects: StatusEffects

var is_attacking: bool = false
var _shot_cooldown: float = 0.0   # ranged enemies wait this long between shots

# Dash attack
var _dash_phase: DashPhase = DashPhase.WINDUP
var _dash_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _dash_cooldown_left: float = 0.0
var _dash_hit_done: bool = false
var _telegraph: Line2D
var _squash_tween: Tween
var _sprite_base_scale: Vector2 = Vector2.ONE
@onready var despawn_after_time: Timer = $despawn_after_time
@onready var attack_interval: Timer = $attack_interval

signal died(power_cost: float)


func _ready() -> void:
	lateral_bias = randf_range(-0.4, 0.4)
	_sprite_base_scale = animated_sprite_2d.scale
	animated_sprite_2d.sprite_frames = enemy_data.animated_sprite_frame
	attack_interval.wait_time = enemy_data.enemy_attack_interval
	current_hit_frame = enemy_data.hit_frame
	enemy_current_health = enemy_data.enemy_max_health
	player = get_tree().get_first_node_in_group("Player")
	status_effects = StatusEffects.new()
	add_child(status_effects)
	status_effects.setup(self, animated_sprite_2d)


func _physics_process(delta: float) -> void:
	_shot_cooldown = maxf(0.0, _shot_cooldown - delta)
	_dash_cooldown_left = maxf(0.0, _dash_cooldown_left - delta)
	if is_instance_valid(player) and !has_died:
		if current_enemy_state == EnemyState.DASH and _dash_phase != DashPhase.WINDUP:
			animated_sprite_2d.flip_h = _dash_dir.x < 0.0   # face where it is going, not at the player
		else:
			animated_sprite_2d.flip_h = player.global_position.x < global_position.x
	if has_died:
		return

	match current_enemy_state:
		EnemyState.IDLE:
			enemy_idle()
		EnemyState.CHASE:
			enemy_chase()
		EnemyState.ATTACK:
			enemy_attack()
		EnemyState.DASH:
			enemy_dash(delta)

	move_and_slide()


func enemy_idle() -> void:
	velocity = Vector2.ZERO
	animated_sprite_2d.play("idle")
	if is_instance_valid(player) and not player.has_died:
		current_enemy_state = EnemyState.CHASE


func enemy_chase() -> void:
	if not is_instance_valid(player) or player.has_died:
		current_enemy_state = EnemyState.IDLE
		attack_interval.stop()
		return

	var distance = global_position.distance_to(player.global_position)
	if _can_start_dash(distance):
		_start_dash()
		return
	if distance > enemy_data.attack_range:
		var to_player := global_position.direction_to(player.global_position)
		to_player += to_player.orthogonal() * lateral_bias
		var direction := (to_player + get_separation() * separation_strength).normalized()
		velocity = direction * enemy_data.speed * status_effects.speed_multiplier()
		attack_interval.stop()
		animated_sprite_2d.play("running")
	else:
		current_enemy_state = EnemyState.ATTACK


func enemy_attack() -> void:
	if enemy_data.is_ranged:
		_ranged_attack()
		return

	velocity = Vector2.ZERO

	if is_attacking:
		return

	if not is_instance_valid(player) or player.has_died:
		current_enemy_state = EnemyState.IDLE
		return

	if global_position.distance_to(player.global_position) > enemy_data.attack_range:
		current_enemy_state = EnemyState.CHASE
		return

	is_attacking = true
	animated_sprite_2d.play("attack")


# ---------------------------------------------------------------- dash attack
# WINDUP: stops, squashes down and shows a red line (it tracks the player, then locks).
# DASHING: straight line at dash_speed. Hurts the player once, or ends at dash_distance / a wall.
# RECOVER: stands still for dash_recovery. Then waits dash_cooldown before it can dash again.

func _can_start_dash(distance: float) -> bool:
	return enemy_data.is_dasher \
		and _dash_cooldown_left <= 0.0 \
		and distance <= enemy_data.dash_trigger_range \
		and distance >= enemy_data.dash_min_range


func _start_dash() -> void:
	current_enemy_state = EnemyState.DASH
	_dash_phase = DashPhase.WINDUP
	_dash_timer = enemy_data.dash_windup
	_dash_hit_done = false
	_dash_dir = global_position.direction_to(player.global_position)
	velocity = Vector2.ZERO
	is_attacking = false
	attack_interval.stop()
	_play_anim("windup", "idle")
	_build_telegraph()
	_squash(Vector2(1.15, 0.8), enemy_data.dash_windup)


func enemy_dash(delta: float) -> void:
	if not is_instance_valid(player) or player.has_died:
		_cancel_dash()
		return

	_dash_timer -= delta
	match _dash_phase:
		DashPhase.WINDUP:
			velocity = Vector2.ZERO
			if _dash_timer > enemy_data.dash_aim_lock_time:
				_dash_dir = global_position.direction_to(player.global_position)
			_update_telegraph()
			if _dash_timer <= 0.0:
				_dash_phase = DashPhase.DASHING
				_dash_timer = enemy_data.dash_distance / maxf(enemy_data.dash_speed, 1.0)
				_clear_telegraph()
				_play_anim("dash", "running")
				_squash(Vector2(1.25, 0.85), 0.08)

		DashPhase.DASHING:
			velocity = _dash_dir * enemy_data.dash_speed * status_effects.speed_multiplier()
			if not _dash_hit_done and global_position.distance_to(player.global_position) <= enemy_data.dash_hit_radius:
				_dash_hit_done = true
				player.take_damage(roundi(enemy_data.attack_dmg * enemy_data.dash_damage_multiplier))
				_begin_dash_recovery()
			elif _dash_timer <= 0.0 or _dash_hit_wall():
				_begin_dash_recovery()

		DashPhase.RECOVER:
			velocity = Vector2.ZERO
			if _dash_timer <= 0.0:
				_dash_cooldown_left = enemy_data.dash_cooldown
				current_enemy_state = EnemyState.CHASE


func _begin_dash_recovery() -> void:
	_dash_phase = DashPhase.RECOVER
	_dash_timer = enemy_data.dash_recovery
	velocity = Vector2.ZERO
	_play_anim("idle", "idle")
	_squash(Vector2.ONE, 0.15)


func _cancel_dash() -> void:
	_clear_telegraph()
	_squash(Vector2.ONE, 0.1)
	velocity = Vector2.ZERO
	current_enemy_state = EnemyState.IDLE


# Walls stop the dash. Other enemies do not (a horde would cancel every dash otherwise).
func _dash_hit_wall() -> bool:
	for i in get_slide_collision_count():
		var other := get_slide_collision(i).get_collider()
		if other is StaticBody2D or other is TileMapLayer:
			return true
	return false


func _play_anim(wanted: StringName, fallback: StringName) -> void:
	var frames := animated_sprite_2d.sprite_frames
	animated_sprite_2d.play(wanted if frames.has_animation(wanted) else fallback)


func _squash(factor: Vector2, time: float) -> void:
	if _squash_tween and _squash_tween.is_valid():
		_squash_tween.kill()
	_squash_tween = create_tween()
	_squash_tween.tween_property(animated_sprite_2d, "scale", _sprite_base_scale * factor, time)


func _build_telegraph() -> void:
	_clear_telegraph()
	_telegraph = Line2D.new()
	_telegraph.width = 10.0
	_telegraph.default_color = Color(1.0, 0.25, 0.25, 0.45)
	_telegraph.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_telegraph.end_cap_mode = Line2D.LINE_CAP_ROUND
	_telegraph.z_index = -1
	_telegraph.add_point(Vector2(0.0, 4.0))
	_telegraph.add_point(Vector2(0.0, 4.0))
	add_child(_telegraph)
	_update_telegraph()


func _update_telegraph() -> void:
	if _telegraph != null:
		_telegraph.set_point_position(1, to_local(global_position + _dash_dir * enemy_data.dash_distance))


func _clear_telegraph() -> void:
	if is_instance_valid(_telegraph):
		_telegraph.queue_free()
	_telegraph = null


# Ranged enemies stop at attack_range, back away if the player gets inside keep_distance,
# and shoot every enemy_attack_interval seconds.
func _ranged_attack() -> void:
	if not is_instance_valid(player) or player.has_died:
		velocity = Vector2.ZERO
		is_attacking = false
		current_enemy_state = EnemyState.IDLE
		return

	if is_attacking:
		velocity = Vector2.ZERO   # committed to the shot
		return

	var dist := global_position.distance_to(player.global_position)
	if dist > enemy_data.attack_range:
		current_enemy_state = EnemyState.CHASE
		return

	if dist < enemy_data.keep_distance:
		var away := player.global_position.direction_to(global_position)
		var dir := (away + get_separation() * separation_strength).normalized()
		velocity = dir * enemy_data.speed * status_effects.speed_multiplier()
		animated_sprite_2d.play("running")
		return

	velocity = Vector2.ZERO
	if _shot_cooldown > 0.0:
		animated_sprite_2d.play("idle")
		return

	is_attacking = true
	animated_sprite_2d.play("attack")


func _fire_projectiles() -> void:
	if enemy_data.projectile_scene == null:
		push_warning("%s is ranged but has no Projectile Scene set." % enemy_data.enemy_name)
		return

	var facing := -1.0 if animated_sprite_2d.flip_h else 1.0
	var origin := global_position + Vector2(enemy_data.muzzle_offset.x * facing, enemy_data.muzzle_offset.y)

	var target := player.global_position
	if enemy_data.aim_lead > 0.0 and "velocity" in player:
		var travel_time := origin.distance_to(target) / maxf(enemy_data.projectile_speed, 1.0)
		target += player.velocity * travel_time * enemy_data.aim_lead
	var aim := origin.direction_to(target)

	var shots := maxi(1, enemy_data.shots_per_attack)
	var fan := deg_to_rad(enemy_data.spread_degrees)
	for i in shots:
		var offset := 0.0 if shots == 1 else lerpf(-fan * 0.5, fan * 0.5, float(i) / float(shots - 1))
		EnemyProjectile.spawn(
			enemy_data.projectile_scene, get_tree().current_scene, origin, aim.rotated(offset),
			enemy_data.attack_dmg, enemy_data.projectile_speed, enemy_data.projectile_lifetime,
			enemy_data.projectile_texture)


func _get_player_effects() -> UpgradeEffects:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player")
	if is_instance_valid(player):
		for child in player.get_children():
			if child is UpgradeEffects:
				return child as UpgradeEffects
	return null


func take_damage(amount: int, crit_tier: int = 0) -> void:
	if has_died:
		return
	hit_flash()
	_show_damage_number(amount, crit_tier)
	if crit_tier > 0:
		_crit_camera_shake(crit_tier)

	var actual_dealt := minf(float(amount), maxf(0.0, enemy_current_health))
	enemy_current_health -= amount

	var effects := _get_player_effects()
	if effects != null and actual_dealt > 0.0:
		effects.on_player_dealt_damage(actual_dealt)

	if enemy_current_health <= 0:
		die()


func apply_burn(dps: float, tick_interval: float = -1.0) -> void:
	if not has_died:
		if tick_interval > 0.0 and status_effects.has_method("set_burn_tick_interval"):
			status_effects.set_burn_tick_interval(tick_interval)
		status_effects.apply_burn(dps)


func apply_slow(amount: float) -> void:
	if not has_died:
		status_effects.apply_slow(amount)


func take_status_damage(amount: int, color: Color, flash: bool = false) -> void:
	if has_died:
		return
	if flash:
		hit_flash()
	DamageNumber.spawn(get_tree().current_scene, global_position + damage_number_offset, amount, 0, color)
	enemy_current_health -= amount
	if enemy_current_health <= 0:
		die()


func _show_damage_number(amount: int, crit_tier: int) -> void:
	if is_instance_valid(_last_number) and _last_number.can_merge():
		_last_number.merge_hit(amount, crit_tier)
	else:
		_last_number = DamageNumber.spawn(get_tree().current_scene, global_position + damage_number_offset, amount, crit_tier)


func _crit_camera_shake(crit_tier: int) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or not cam.has_method("apply_shake"):
		return
	var strength := crit_shake_amount * (1.0 + 0.5 * (crit_tier - 1))
	cam.apply_shake(maxf(float(cam.get("shake_strength")), strength))


func die() -> void:
	_clear_telegraph()
	if _squash_tween and _squash_tween.is_valid():
		_squash_tween.kill()
	animated_sprite_2d.scale = _sprite_base_scale
	animated_sprite_2d.set_deferred("z_index", -100)
	collision_shape_2d.set_deferred("disabled", true)
	has_died = true
	remove_from_group("enemy")

	var effects := _get_player_effects()
	if effects != null:
		effects.on_enemy_killed(self)

	is_attacking = false
	velocity = Vector2.ZERO
	animated_sprite_2d.play("die")
	despawn_after_time.start()
	died.emit(enemy_data.spawn_cost)
	spawn_xp_coin()


func spawn_xp_coin() -> void:
	var coin = XP_COIN.instantiate()
	if enemy_data != null:
		print("Enemy XP reward: ", enemy_data.xp_reward)
	if coin.get("current_xp_reward") != null and enemy_data != null:
		coin.current_xp_reward = enemy_data.xp_reward
	coin.global_position = global_position
	get_tree().current_scene.call_deferred("add_child", coin)


func _on_despawn_after_time_timeout() -> void:
	queue_free()


func _on_animated_sprite_2d_frame_changed() -> void:
	if has_died or not is_attacking:
		return
	if animated_sprite_2d.animation != "attack" or animated_sprite_2d.frame != current_hit_frame:
		return
	if not is_instance_valid(player) or player.has_died:
		return

	if enemy_data.is_ranged:
		_fire_projectiles()
		return

	var dist_now := global_position.distance_to(player.global_position)
	if dist_now <= enemy_data.attack_range:
		player.take_damage(enemy_data.attack_dmg)


func _on_animated_sprite_2d_animation_finished() -> void:
	if animated_sprite_2d.animation != "attack":
		return

	is_attacking = false
	if enemy_data.is_ranged:
		_shot_cooldown = enemy_data.enemy_attack_interval

	if not is_instance_valid(player) or player.has_died:
		current_enemy_state = EnemyState.IDLE
	elif global_position.distance_to(player.global_position) > enemy_data.attack_range:
		current_enemy_state = EnemyState.CHASE


func hit_flash() -> void:
	var mat := animated_sprite_2d.material as ShaderMaterial
	if mat == null:
		return

	if flash_tween and flash_tween.is_valid():
		flash_tween.kill()

	mat.set_shader_parameter("flash_amount", 1)
	flash_tween = create_tween()
	flash_tween.tween_property(mat, "shader_parameter/flash_amount", 0.0, 0.15)


func get_separation() -> Vector2:
	var push := Vector2.ZERO
	for other in seperation_area.get_overlapping_bodies():
		if other == self or other.get("has_died"):
			continue
		var offset: Vector2 = global_position - other.global_position
		var dist := maxf(offset.length(), 0.01)
		push += (offset / dist) * (1.0 - clampf(dist / separation_radius, 0.0, 1.0))
	return push
