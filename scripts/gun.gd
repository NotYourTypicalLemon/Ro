
class_name Gun
extends Sprite2D

@export var weapon_data: WeaponData
@onready var gun_point_pos: Marker2D = $gun_point_pos
@onready var time_between_shot: Timer = $time_between_shot
@onready var camera_2d: Camera2D = $"../../Camera2D"
const flame_scene = preload("res://flame_stream.tscn")

const bullet_scene = preload("res://bullet.tscn")
const MIN_FIRE_INTERVAL: float = 0.05
const MAX_CRIT_TIER: int = 3

var can_shoot: bool = true
var is_crit: bool = false
var current_damage: int
var current_crit_chance: float
var current_crit_multiplier: float
var current_fire_rate: float
var current_bullet_speed: float
var current_multishot_chance: float
var current_multishot_multiplier: int
var current_bullet_spread: float
var current_max_piercing_count: int = 1
var flame_stream: FlameStream
var current_fire_chance: float
var current_burn_ratio: float
var current_burn_tick_interval: float = 0.5
var current_ice_chance: float
var current_slow_amount: float
var current_lightning_chance: float
var current_chain_count: int
var current_chain_damage_ratio: float

var _fire_picks: int = 0
var _ice_picks: int = 0
var _lightning_picks: int = 0


func _ready() -> void:
	if weapon_data == null:
		push_error("Gun: No WeaponData assigned!")
		return

	if weapon_data.weapon_texture != null:
		texture = weapon_data.weapon_texture

	current_damage = weapon_data.damage
	current_crit_chance = weapon_data.crit_chance
	current_crit_multiplier = weapon_data.crit_multiplier
	current_fire_rate = weapon_data.fire_rate
	current_bullet_speed = weapon_data.bullet_speed
	current_multishot_chance = weapon_data.multishot_chance
	current_multishot_multiplier = weapon_data.multishot_multiplier
	current_bullet_spread = weapon_data.bullet_spread
	current_max_piercing_count = weapon_data.pierecing_count

	current_fire_chance = weapon_data.fire_chance
	current_burn_ratio = weapon_data.burn_damage_ratio
	current_burn_tick_interval = 0.5
	current_ice_chance = weapon_data.ice_chance
	current_slow_amount = weapon_data.slow_amount
	current_lightning_chance = weapon_data.lightning_chance
	current_chain_count = weapon_data.chain_count
	current_chain_damage_ratio = weapon_data.chain_damage_ratio

	time_between_shot.wait_time = current_fire_rate
	
	if weapon_data.attack_mode == WeaponData.AttackMode.FLAMETHROWER:
		flame_stream = flame_scene.instantiate()
		flame_stream.damage = current_damage
		flame_stream.damage_interval = weapon_data.flame_damage_interval
		flame_stream.flame_range = weapon_data.flame_range
		flame_stream.flame_width = weapon_data.flame_width
		add_child(flame_stream)
		flame_stream.position = gun_point_pos.position

func set_weapon_active(active: bool) -> void:
	visible = active
	set_process(active)

	if flame_stream != null:
		flame_stream.set_active(false)


func _process(_delta: float) -> void:
	shoot()


func _on_time_between_shot_timeout() -> void:
	can_shoot = true



func shoot() -> void:
	# Flamethrower attack
	if weapon_data.attack_mode == WeaponData.AttackMode.FLAMETHROWER:
		if flame_stream == null:
			return

		var should_fire := Input.is_action_pressed("shoot")

		# Sync upgraded weapon stats.
		flame_stream.damage = current_damage
		flame_stream.crit_chance = current_crit_chance
		flame_stream.crit_multiplier = current_crit_multiplier

		# Sync elemental stats.
		flame_stream.fire_chance = current_fire_chance
		flame_stream.burn_ratio = current_burn_ratio
		flame_stream.burn_tick_interval = current_burn_tick_interval

		flame_stream.ice_chance = current_ice_chance
		flame_stream.slow_amount = current_slow_amount

		flame_stream.lightning_chance = current_lightning_chance
		flame_stream.chain_count = current_chain_count
		flame_stream.chain_damage_ratio = current_chain_damage_ratio

		# Fire rate controls damage pulse frequency.
		var rate_ratio := current_fire_rate / maxf(
			weapon_data.fire_rate,
			MIN_FIRE_INTERVAL
		)

		flame_stream.damage_interval = maxf(
			0.02,
			weapon_data.flame_damage_interval * rate_ratio
		)

		if should_fire and not flame_stream.is_active:
			camera_2d.apply_shake(weapon_data.screen_shake_amount)

		flame_stream.set_active(should_fire)
		return

	# Normal projectile attack
	if Input.is_action_pressed("shoot") and can_shoot:
		camera_2d.apply_shake(weapon_data.screen_shake_amount)

		var shot_tier := roll_tier(current_multishot_chance)
		var shot_count := 1 + shot_tier * (
			maxi(1, current_multishot_multiplier) - 1
		)

		for n in shot_count:
			bullet_handling()

		can_shoot = false

		var effects := _get_upgrade_effects()
		var interval_mult := effects.get_fire_interval_multiplier() if effects != null else 1.0

		time_between_shot.wait_time = maxf(
			MIN_FIRE_INTERVAL,
			current_fire_rate * interval_mult
		)
		time_between_shot.start()


func apply_scaled_bonus(current_stat: float, upgrade: UpgradeData, tier: int, scaling: float) -> float:
	var upgraded_stat: float = upgrade.apply_to(current_stat, tier)
	var upgrade_bonus: float = upgraded_stat - current_stat
	return current_stat + (upgrade_bonus * scaling)

static func roll_tier(chance_percent: float, max_tier: int = -1) -> int:
	var tier := int(chance_percent / 100.0)
	var leftover := fmod(chance_percent, 100.0)

	if randf_range(0.0, 100.0) < leftover:
		tier += 1

	tier = maxi(tier, 0)

	if max_tier >= 0:
		tier = mini(tier, max_tier)

	return tier


func bullet_handling() -> void:
	var new_bullet = bullet_scene.instantiate()
	new_bullet.max_piercing_count = current_max_piercing_count

	var final_damage = current_damage

	var crit_tier := roll_tier(current_crit_chance, MAX_CRIT_TIER)

	if crit_tier > 0:
		final_damage = roundi(
			current_damage * (1.0 + crit_tier * (current_crit_multiplier - 1.0))
		)

	var effects := _get_upgrade_effects()

	if effects != null:
		final_damage = maxi(
			1,
			roundi(float(final_damage) * effects.consume_shot_damage_multiplier())
		)

	var random_spread = deg_to_rad(
		randf_range(-current_bullet_spread, current_bullet_spread)
	)

	new_bullet.damage = final_damage
	new_bullet.crit_tier = crit_tier
	new_bullet.speed = current_bullet_speed

	if randf_range(0.0, 100.0) < current_fire_chance:
		new_bullet.burn_ratio = current_burn_ratio
		new_bullet.burn_tick_interval = current_burn_tick_interval

	if randf_range(0.0, 100.0) < current_ice_chance:
		new_bullet.slow_amount = current_slow_amount

	if randf_range(0.0, 100.0) < current_lightning_chance:
		new_bullet.chain_jumps = current_chain_count
		new_bullet.chain_damage_ratio = current_chain_damage_ratio

	get_tree().current_scene.add_child(new_bullet)
	new_bullet.global_position = gun_point_pos.global_position
	new_bullet.global_rotation = gun_point_pos.global_rotation + random_spread


func _get_upgrade_effects() -> UpgradeEffects:
	var parent_node := get_parent()

	if parent_node != null:
		for child in parent_node.get_children():
			if child is UpgradeEffects:
				return child as UpgradeEffects

	var player := get_tree().get_first_node_in_group("Player")

	if player != null:
		for child in player.get_children():
			if child is UpgradeEffects:
				return child as UpgradeEffects

	return null


func apply_upgrade(upgrade: UpgradeData, tier: int = 0) -> void:
	match upgrade.stat:
		UpgradeData.Stat.DAMAGE:
			current_damage = maxi(
				1,
				roundi(apply_scaled_bonus(
					current_damage,
					upgrade,
					tier,
					weapon_data.damage_scaling
				))
			)

		UpgradeData.Stat.FIRE_RATE:
			current_fire_rate = maxf(
				MIN_FIRE_INTERVAL,
				apply_scaled_bonus(
					current_fire_rate,
					upgrade,
					tier,
					weapon_data.fire_rate_scaling
				)
			)
			time_between_shot.wait_time = current_fire_rate

		UpgradeData.Stat.CRIT_CHANCE:
			current_crit_chance = clampf(
				apply_scaled_bonus(
					current_crit_chance,
					upgrade,
					tier,
					weapon_data.crit_chance_scaling
				),
				0.0,
				MAX_CRIT_TIER * 100.0
			)

		UpgradeData.Stat.CRIT_MULTIPLIER:
			current_crit_multiplier = apply_scaled_bonus(
				current_crit_multiplier,
				upgrade,
				tier,
				weapon_data.crit_damage_scaling
			)

		UpgradeData.Stat.MULTISHOT_CHANCE:
			current_multishot_chance = maxf(
				0.0,
				apply_scaled_bonus(
					current_multishot_chance,
					upgrade,
					tier,
					weapon_data.multi_shot_chance_scaling
				)
			)

		UpgradeData.Stat.MULTISHOT_COUNT:
			current_multishot_multiplier = maxi(
				1,
				roundi(apply_scaled_bonus(
					current_multishot_multiplier,
					upgrade,
					tier,
					weapon_data.multi_shot_bullet_number_scaling
				))
			)

		UpgradeData.Stat.BULLET_SPEED:
			current_bullet_speed = apply_scaled_bonus(
				current_bullet_speed,
				upgrade,
				tier,
				weapon_data.fire_rate_scaling
			)

		UpgradeData.Stat.SPREAD:
			current_bullet_spread = maxf(
				0.0,
				apply_scaled_bonus(
					current_bullet_spread,
					upgrade,
					tier,
					1.0
				)
			)

		UpgradeData.Stat.PIERCING:
			current_max_piercing_count = maxi(
				0,
				roundi(apply_scaled_bonus(
					current_max_piercing_count,
					upgrade,
					tier,
					1.0
				))
			)

		UpgradeData.Stat.FIRE_CHANCE:
			_fire_picks += 1
			current_fire_chance = clampf(
				apply_scaled_bonus(current_fire_chance, upgrade, tier, 1.0),
				0.0,
				100.0
			)

			if _fire_picks >= 2:
				var ratio_bonus: float = float(upgrade.fire_repeat_ratio_bonus)
				var tick_mult: float = float(upgrade.fire_repeat_tick_mult)
				var min_tick: float = maxf(0.05, float(upgrade.fire_min_tick_interval))

				current_burn_ratio += ratio_bonus
				current_burn_tick_interval = maxf(
					min_tick,
					current_burn_tick_interval * tick_mult
				)

		UpgradeData.Stat.ICE_CHANCE:
			_ice_picks += 1
			current_ice_chance = clampf(
				apply_scaled_bonus(current_ice_chance, upgrade, tier, 1.0),
				0.0,
				100.0
			)

			if _ice_picks >= 2:
				current_slow_amount = clampf(
					current_slow_amount + float(upgrade.ice_repeat_slow_bonus),
					0.0,
					float(upgrade.ice_max_slow)
				)

		UpgradeData.Stat.LIGHTNING_CHANCE:
			_lightning_picks += 1
			current_lightning_chance = clampf(
				apply_scaled_bonus(current_lightning_chance, upgrade, tier, 1.0),
				0.0,
				100.0
			)

			if _lightning_picks >= 2:
				current_chain_count = maxi(
					0,
					current_chain_count + maxi(1, int(upgrade.lightning_repeat_hops))
				)
