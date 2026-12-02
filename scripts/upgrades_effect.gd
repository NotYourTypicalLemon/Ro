class_name UpgradeEffects
extends Node

const HEAL_COLOR := Color("5ad45a")

var player: Node2D = null

# 1. Lifesteal
var lifesteal_ratio: float = 0.0
var _heal_accumulator: float = 0.0

# 2. Kill fire-rate buff
var kill_buff_duration: float = 0.0
var kill_buff_interval_mult: float = 1.0
var _kill_buff_timer: float = 0.0

# 3. Every Nth shot bonus damage
var nth_shot_interval: int = 0
var nth_shot_bonus_ratio: float = 0.0
var _shot_counter: int = 0

# 4. Kill-stack permanent damage
var kill_stack_step: int = 0
var kill_stack_bonus_per_step: float = 0.0
var _total_kills: int = 0
var _permanent_damage_bonus: float = 0.0

# 5. Enemy death explosion
var explode_chance: float = 0.0
var explode_radius: float = 95.0
var explode_damage_mode: int = UpgradeData.ExplosionDamageMode.GUN_DAMAGE_RATIO
var explode_damage_value: float = 0.75


func _ready() -> void:
	player = get_parent() as Node2D
	if player == null:
		player = get_tree().get_first_node_in_group("Player") as Node2D


func _process(delta: float) -> void:
	if _kill_buff_timer > 0.0:
		_kill_buff_timer = maxf(0.0, _kill_buff_timer - delta)


func apply_special_upgrade(upgrade: UpgradeData, tier: int = 0) -> void:
	if upgrade == null:
		return

	var v := upgrade.value_for(tier)

	match upgrade.special_effect:
		UpgradeData.SpecialEffect.LIFESTEAL_ON_DAMAGE:
			lifesteal_ratio += maxf(0.0, v)

		UpgradeData.SpecialEffect.KILL_FIRE_RATE_BUFF:
			var clamped_mult := clampf(v, 0.1, 1.0)
			kill_buff_interval_mult = minf(kill_buff_interval_mult, clamped_mult) if kill_buff_interval_mult < 1.0 else clamped_mult
			if upgrade.effect_duration > 0.0:
				kill_buff_duration = maxf(kill_buff_duration, upgrade.effect_duration)

		UpgradeData.SpecialEffect.EVERY_NTH_SHOT_DAMAGE:
			nth_shot_interval = maxi(1, upgrade.trigger_count)
			nth_shot_bonus_ratio += maxf(0.0, v)

		UpgradeData.SpecialEffect.KILL_STACK_DAMAGE:
			kill_stack_step = maxi(1, upgrade.trigger_count)
			kill_stack_bonus_per_step += maxf(0.0, v)
			_recalculate_kill_stacks()

		UpgradeData.SpecialEffect.EXPLOSIVE_DEATH:
			explode_chance = clampf(explode_chance + v, 0.0, 100.0)
			if upgrade.effect_radius > 0.0:
				explode_radius = upgrade.effect_radius
			explode_damage_mode = int(upgrade.explosion_damage_mode)
			if upgrade.explosion_damage_value > 0.0:
				explode_damage_value = upgrade.explosion_damage_value


func consume_shot_damage_multiplier() -> float:
	var mult := 1.0 + _permanent_damage_bonus

	if nth_shot_interval > 0 and nth_shot_bonus_ratio > 0.0:
		_shot_counter += 1
		if _shot_counter % nth_shot_interval == 0:
			mult += nth_shot_bonus_ratio

	return mult


func get_fire_interval_multiplier() -> float:
	if _kill_buff_timer > 0.0 and kill_buff_duration > 0.0:
		return kill_buff_interval_mult
	return 1.0


func on_player_dealt_damage(actual_damage: float) -> void:
	if lifesteal_ratio <= 0.0 or actual_damage <= 0.0:
		return
	if not is_instance_valid(player) or player.get("has_died") == true:
		return

	var max_hp: int = int(player.get("player_max_health"))
	var cur_hp: int = int(player.get("player_current_health"))
	if cur_hp >= max_hp:
		return

	_heal_accumulator += actual_damage * lifesteal_ratio
	var heal_int := int(floor(_heal_accumulator))
	if heal_int > 0:
		_heal_accumulator -= float(heal_int)
		var new_hp := mini(max_hp, cur_hp + heal_int)
		var actual_healed := new_hp - cur_hp
		if actual_healed > 0:
			player.set("player_current_health", new_hp)
			if player.has_signal("update_health"):
				player.emit_signal("update_health", new_hp, max_hp)
			DamageNumber.spawn(
				get_tree().current_scene,
				player.global_position + Vector2(0, -28),
				actual_healed,
				0,
				HEAL_COLOR
			)


func on_enemy_killed(enemy: Node2D) -> void:
	_total_kills += 1
	_recalculate_kill_stacks()

	if kill_buff_duration > 0.0:
		_kill_buff_timer = kill_buff_duration

	if explode_chance > 0.0 and is_instance_valid(enemy):
		if randf() * 100.0 < explode_chance:
			_trigger_explosion(enemy.global_position, enemy)


func _recalculate_kill_stacks() -> void:
	if kill_stack_step <= 0 or kill_stack_bonus_per_step <= 0.0:
		_permanent_damage_bonus = 0.0
		return
	var stacks := int(_total_kills / kill_stack_step)
	_permanent_damage_bonus = float(stacks) * kill_stack_bonus_per_step


func _trigger_explosion(pos: Vector2, source_enemy: Node2D) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return

	_spawn_explosion_visual(scene, pos, explode_radius)
	var boom_damage := _calculate_explosion_damage(source_enemy)

	var radius_sq := explode_radius * explode_radius
	for node in get_tree().get_nodes_in_group("enemy"):
		if node == source_enemy or not is_instance_valid(node):
			continue
		if node.get("has_died") == true or not node.has_method("take_status_damage"):
			continue
		var enemy_2d := node as Node2D
		if enemy_2d != null and pos.distance_squared_to(enemy_2d.global_position) <= radius_sq:
			node.take_status_damage(boom_damage, EffectFx.color(EffectFx.Kind.FIRE), true)


func _calculate_explosion_damage(source_enemy: Node2D) -> int:
	match explode_damage_mode:
		UpgradeData.ExplosionDamageMode.FLAT_DAMAGE:
			return maxi(1, roundi(explode_damage_value))

		UpgradeData.ExplosionDamageMode.ENEMY_MAX_HP_RATIO:
			var max_hp := 50.0
			if is_instance_valid(source_enemy) and source_enemy.get("enemy_data") != null:
				max_hp = float(source_enemy.enemy_data.get("enemy_max_health"))
			return maxi(1, roundi(max_hp * explode_damage_value))

		UpgradeData.ExplosionDamageMode.GUN_DAMAGE_RATIO, _:
			var base_dmg := 10
			if is_instance_valid(player) and player.get("gun") != null:
				base_dmg = int(player.gun.get("current_damage"))
			return maxi(1, roundi(float(base_dmg) * explode_damage_value))


func _spawn_explosion_visual(parent: Node, pos: Vector2, radius: float) -> void:
	var fx := Node2D.new()
	fx.z_index = 85
	fx.global_position = pos
	parent.add_child(fx)

	var ring := Line2D.new()
	ring.width = 4.0
	ring.default_color = EffectFx.color(EffectFx.Kind.FIRE)
	ring.closed = true

	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ring.material = mat

	var points := PackedVector2Array()
	var segments := 24
	for i in range(segments):
		var angle := (TAU * float(i)) / float(segments)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	ring.points = points
	ring.scale = Vector2.ONE * 0.25
	fx.add_child(ring)

	var t := fx.create_tween().set_parallel(true)
	t.tween_property(ring, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(fx, "modulate:a", 0.0, 0.28)
	t.chain().tween_callback(fx.queue_free)
