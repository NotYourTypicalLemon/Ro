extends Area2D
class_name FlameStream
# Flamethrower stream. Damage is still a cone-shaped Area2D, but the visuals are now drawn
# by this node directly (no Polygon2D node per particle), which is cheaper and lets us do:
#   - a white-yellow -> orange -> red -> transparent colour gradient over each flame's life
#   - an inner bright core on every flame puff
#   - additive blending so overlapping flames glow
#   - flames that stay in world space, so the stream whips/trails when the gun turns
#   - flicker at the muzzle, plus a few embers that shoot past the main stream

class FlameParticle:
	var pos: Vector2            # world position
	var vel: Vector2            # world velocity
	var age: float = 0.0
	var life: float = 0.3
	var size: float = 8.0
	var travel: float = 0.0     # distance covered, used to cut the flame off at flame_range
	var phase: float = 0.0      # per-particle wobble offset
	var is_spark: bool = false
	var spike_angle: float = 0.0   # world angle of the flame tongue on top of this puff
	var spike_len: float = 1.0     # tongue length, relative to the puff radius

@export var crit_chance: float = 0.0
@export var crit_multiplier: float = 1.5

const MAX_CRIT_TIER: int = 3
@export var damage: int = 5
@export var damage_interval: float = 0.2
@export var flame_range: float = 150.0
@export var flame_width: float = 65.0

@export_group("Flame Visuals")
@export var particle_spawn_interval: float = 0.012
@export var particle_speed: float = 450.0
@export var particle_lifetime: float = 0.3
@export_range(0.0, 30.0) var spread_degrees: float = 6.0
@export var turbulence: float = 14.0        # sideways wobble (px/sec)
@export var rise_speed: float = 25.0        # flames drift upward on screen (px/sec), 0 = none
@export_range(0.0, 1.0) var spark_chance: float = 0.06
@export var max_particles: int = 260
@export var additive_glow: bool = false     # off = solid cartoon flame, on = glowing flame


@export_group("Elemental Effects")
@export var fire_chance: float = 0.0
@export var burn_ratio: float = 0.4
@export var burn_tick_interval: float = 0.5
@export var ice_chance: float = 0.0
@export var slow_amount: float = 0.35
@export var lightning_chance: float = 0.0
@export var chain_count: int = 2
@export var chain_damage_ratio: float = 0.6


@onready var collision_polygon: CollisionPolygon2D = $CollisionPolygon2D
@onready var visual_polygon: Polygon2D = $Polygon2D   # no longer shown, kept so the scene still works

var damage_timer: float = 0.0
var spawn_timer: float = 0.0
var is_active: bool = false

var particles: Array[FlameParticle] = []
var flame_gradient: Gradient
var _time: float = 0.0


func _ready() -> void:
	collision_mask = 1
	_update_flame_shape()
	visual_polygon.visible = false

	flame_gradient = Gradient.new()
	flame_gradient.offsets = PackedFloat32Array([0.0, 0.2, 0.5, 0.8, 1.0])
	flame_gradient.colors = PackedColorArray([
		Color(1.0, 0.97, 0.75, 1.0),    # white-hot at the nozzle
		Color(1.0, 0.85, 0.25, 0.95),   # yellow
		Color(1.0, 0.45, 0.05, 0.8),    # orange
		Color(0.85, 0.12, 0.02, 0.45),  # red
		Color(0.4, 0.04, 0.0, 0.0),     # fades out
	])

	if additive_glow:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	# Start switched off (set_active would skip this because is_active is already false).
	is_active = false
	monitoring = false
	visible = false


func _process(delta: float) -> void:
	if not is_active and particles.is_empty():
		if visible:
			visible = false
		return

	_time += delta

	if is_active:
		spawn_timer += delta
		while spawn_timer >= particle_spawn_interval:
			spawn_timer -= particle_spawn_interval
			_spawn_particle(false)
			if randf() < spark_chance:
				_spawn_particle(true)

	_update_particles(delta)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not is_active:
		return

	damage_timer += delta

	if damage_timer >= damage_interval:
		damage_timer = 0.0
		damage_enemies()


func set_active(active: bool) -> void:
	if is_active == active:
		return

	is_active = active
	set_deferred("monitoring", active)
	damage_timer = 0.0
	spawn_timer = 0.0

	if active:
		visible = true
	# When turned off, the flames already in the air burn out naturally; _process hides the
	# node once the last one is gone.


func _update_flame_shape() -> void:
	var points := PackedVector2Array([
		Vector2(0, -5),
		Vector2(flame_range * 0.35, -flame_width * 0.35),
		Vector2(flame_range, -flame_width * 0.15),
		Vector2(flame_range, flame_width * 0.15),
		Vector2(flame_range * 0.35, flame_width * 0.35),
		Vector2(0, 5)
	])

	collision_polygon.polygon = points


# ------------------------------------------------
# FLAME PARTICLES
# ------------------------------------------------

func _spawn_particle(is_spark: bool) -> void:
	if particles.size() >= max_particles:
		return

	var forward: Vector2 = global_transform.x.normalized()
	var spread: float = spread_degrees * (2.0 if is_spark else 1.0)
	var dir: Vector2 = forward.rotated(deg_to_rad(randf_range(-spread, spread)))

	var p := FlameParticle.new()
	var speed: float = randf_range(particle_speed * 0.75, particle_speed * 1.25)

	p.pos = global_position \
		+ forward * randf_range(0.0, 8.0) \
		+ forward.orthogonal() * randf_range(-3.0, 3.0)
	p.vel = dir * speed
	p.life = randf_range(particle_lifetime * 0.75, particle_lifetime * 1.25)
	p.phase = randf() * TAU
	p.is_spark = is_spark

	if is_spark:
		p.size = randf_range(1.5, 3.0)
		p.life *= 1.4
	else:
		p.size = randf_range(9.0, 16.0)
		p.spike_angle = -PI / 2.0 + randf_range(-0.8, 0.8)
		p.spike_len = randf_range(0.7, 1.7)

	particles.append(p)


func _update_particles(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p: FlameParticle = particles[i]
		p.age += delta

		var max_travel: float = flame_range * (1.1 if p.is_spark else 1.0)
		if p.age >= p.life or p.travel >= max_travel:
			particles.remove_at(i)
			continue

		var side: Vector2 = p.vel.orthogonal().normalized()
		var step: Vector2 = p.vel * delta \
			+ side * sin(p.age * 30.0 + p.phase) * turbulence * delta \
			+ Vector2(0.0, -rise_speed) * delta

		p.pos += step
		p.travel += step.length()


func clear_flame_particles() -> void:
	particles.clear()
	queue_redraw()


# ------------------------------------------------
# DRAWING
# ------------------------------------------------
# Solid cartoon flame: every puff is drawn in 4 passes (outline, body, mid, core) so all the
# outlines merge into ONE silhouette with a bright centre. Each puff has a pointed tongue,
# which gives the jagged edge. Puffs shrink over their life so the flame tapers to a thin tail.

const OUTLINE_COLOR := Color(0.85, 0.2, 0.02)
const BODY_COLOR := Color(1.0, 0.55, 0.05)
const MID_COLOR := Color(1.0, 0.85, 0.12)
const CORE_COLOR := Color(1.0, 0.97, 0.65)


func _draw() -> void:
	if particles.is_empty() and not is_active:
		return

	var inverse: Transform2D = global_transform.affine_inverse()

	# Pass 1-4: each pass is drawn for every puff before the next one starts.
	for pass_index in range(4):
		for p in particles:
			if p.is_spark:
				continue

			var t: float = clampf(p.age / p.life, 0.0, 1.0)
			var radius: float = p.size * _size_curve(t)
			var local_pos: Vector2 = inverse * p.pos
			var tongue_dir: Vector2 = inverse.basis_xform(Vector2.from_angle(p.spike_angle)).normalized()
			var tongue: float = p.spike_len if t < 0.85 else 0.0

			match pass_index:
				0:
					_draw_puff(local_pos, radius * 1.18, tongue_dir, tongue, OUTLINE_COLOR)
				1:
					var body: Color = BODY_COLOR.lerp(OUTLINE_COLOR, t * t)
					_draw_puff(local_pos, radius, tongue_dir, tongue, body)
				2:
					if t < 0.8:
						_draw_puff(local_pos, radius * 0.68, tongue_dir, tongue * 0.6, MID_COLOR)
				3:
					if t < 0.55:
						_draw_puff(local_pos, radius * 0.38, tongue_dir, 0.0, CORE_COLOR)

	# Embers
	for p in particles:
		if not p.is_spark:
			continue
		var t: float = clampf(p.age / p.life, 0.0, 1.0)
		draw_circle(inverse * p.pos, p.size * (1.0 - t * 0.5), Color(1.0, 0.8, 0.35, 1.0 - t))

	# Muzzle flare while firing
	if is_active:
		var flicker: float = 0.85 + 0.15 * sin(_time * 45.0) + randf_range(-0.05, 0.05)
		draw_circle(Vector2.ZERO, 9.0 * flicker, OUTLINE_COLOR)
		draw_circle(Vector2.ZERO, 7.0 * flicker, BODY_COLOR)
		draw_circle(Vector2.ZERO, 4.0 * flicker, MID_COLOR)


# 0..1 -> size multiplier: starts medium, fattest around the first third, then tapers to a point.
func _size_curve(t: float) -> float:
	return sin(PI * clampf(t * 0.85 + 0.1, 0.0, 1.0))


func _draw_puff(center: Vector2, radius: float, tongue_dir: Vector2, tongue_len: float, color: Color) -> void:
	if radius <= 0.5:
		return
	draw_circle(center, radius, color)
	if tongue_len <= 0.0:
		return
	var side: Vector2 = tongue_dir.orthogonal()
	var tip: Vector2 = center + tongue_dir * radius * (1.0 + tongue_len)
	var base_a: Vector2 = center + side * radius * 0.75 + tongue_dir * radius * 0.3
	var base_b: Vector2 = center - side * radius * 0.75 + tongue_dir * radius * 0.3
	draw_colored_polygon(PackedVector2Array([base_a, tip, base_b]), color)


# ------------------------------------------------
# DAMAGE
# ------------------------------------------------

func damage_enemies() -> void:
	var effects := _get_upgrade_effects()

	# Every damage pulse counts as one trigger for nth-shot upgrades.
	var damage_multiplier := 1.0

	if effects != null:
		damage_multiplier = effects.consume_shot_damage_multiplier()

	var tick_damage := maxi(
		1,
		roundi(damage * damage_multiplier)
	)

	for body in get_overlapping_bodies():
		if not body.is_in_group("enemy"):
			continue

		if body.has_died:
			continue

		# Critical hit.
		var crit_tier := Gun.roll_tier(
			crit_chance,
			MAX_CRIT_TIER
		)

		var final_damage := tick_damage

		if crit_tier > 0:
			final_damage = roundi(
				tick_damage * (
					1.0 + crit_tier * (crit_multiplier - 1.0)
				)
			)

		# Normal damage. This also triggers the player's lifesteal.
		body.take_damage(final_damage, crit_tier)

		if body.has_died:
			continue

		# FIRE: Apply burn damage over time.
		if fire_chance > 0.0:
			if randf_range(0.0, 100.0) < fire_chance:
				if body.has_method("apply_burn"):
					body.apply_burn(
						final_damage * burn_ratio,
						burn_tick_interval
					)

		# ICE: Slow the enemy.
		if ice_chance > 0.0:
			if randf_range(0.0, 100.0) < ice_chance:
				if body.has_method("apply_slow"):
					body.apply_slow(slow_amount)

		# LIGHTNING: Chain damage to nearby enemies.
		if lightning_chance > 0.0:
			if randf_range(0.0, 100.0) < lightning_chance:
				if chain_count > 0:
					LightningChain.start(
						body,
						maxi(
							1,
							roundi(final_damage * chain_damage_ratio)
						),
						chain_count
					)


func _get_upgrade_effects() -> UpgradeEffects:
	var player := get_tree().get_first_node_in_group("Player")

	if not is_instance_valid(player):
		return null

	for child in player.get_children():
		if child is UpgradeEffects:
			return child as UpgradeEffects

	return null
