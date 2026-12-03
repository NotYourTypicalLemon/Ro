
extends Node2D
class_name GunManager

@export_group("Gun Settings")
@export var max_weapons: int = 4
@export var orbit_radius: float = 28.0

@export_group("Hover Settings")
@export var hover_amplitude: float = 4.0
@export var hover_speed: float = 2.0
var hover_time: float = 0.0

const GUN_SCENE: PackedScene = preload("res://gun.tscn")

var weapon_slots: Array[Gun] = []
var weapon_upgrade_history: Array[Dictionary] = []


@onready var player: CharacterBody2D = get_parent() as CharacterBody2D
@onready var gun_pivot: Marker2D = player.get_node("gun_pivot")
@onready var player_sprite: AnimatedSprite2D = player.get_node("AnimatedSprite2D")
@onready var starting_gun: Gun = $gun


func _ready() -> void:
	##TEMPORARILY##
	if player.additional_weapon_data.size() > 0:
		spawn_test_pickup(player.additional_weapon_data[0])
	
	
	weapon_slots.clear()
	weapon_slots.append(starting_gun)
	if player.additional_weapon_data.size() > 0:
		add_weapon(player.additional_weapon_data[0])


func _process(delta: float) -> void:
	if bool(player.get("has_died")):
		return

	hover_time += delta
	_update_gun_positions()

func _update_gun_positions() -> void:
	if weapon_slots.is_empty():
		return

	var mouse_position := get_global_mouse_position()
	var weapon_count := weapon_slots.size()

	for i in range(weapon_count):
		var current_gun := weapon_slots[i]

		if not is_instance_valid(current_gun):
			continue

		# Give each gun a fixed position around the player.
		var angle := (TAU / weapon_count) * i - PI / 2.0

		var offset := Vector2(
			cos(angle) * orbit_radius,
			sin(angle) * orbit_radius
		)

		# Give each gun a slightly different floating animation.
		var phase := float(i) * 1.5
		var hover_offset := sin(hover_time * hover_speed + phase) * hover_amplitude

		current_gun.global_position = (
			gun_pivot.global_position
			+ offset
			+ Vector2(0, hover_offset)
		)

		# Aim independently at the mouse.
		current_gun.look_at(mouse_position)
		current_gun.flip_v = mouse_position.x < current_gun.global_position.x

	player_sprite.flip_h = mouse_position.x < player.global_position.x


func add_weapon(data: WeaponData) -> bool:
	if data == null:
		return false

	if weapon_slots.size() >= max_weapons:
		print("Weapon inventory is full!")
		return false

	var new_gun := GUN_SCENE.instantiate() as Gun

	# Each gun gets its own copy of its weapon resource.
	new_gun.weapon_data = data.duplicate(true) as WeaponData

	# Match the appearance of the starting gun.
	new_gun.scale = starting_gun.scale
	new_gun.z_index = starting_gun.z_index

	add_child(new_gun)
	weapon_slots.append(new_gun)

	# Apply upgrades the player already owns.
	for entry in weapon_upgrade_history:
		new_gun.apply_upgrade(
			entry["upgrade"],
			entry["tier"]
		)

	print("Added weapon: ", data.weapon_name)
	return true


func remove_weapon(weapon: Gun) -> void:
	if not is_instance_valid(weapon):
		return

	if not weapon_slots.has(weapon):
		return

	weapon_slots.erase(weapon)
	weapon.queue_free()


func apply_weapon_upgrade_to_all(upgrade: UpgradeData, tier: int) -> void:
	# Save the upgrade so future pickups inherit it.
	weapon_upgrade_history.append({
		"upgrade": upgrade,
		"tier": tier
	})

	for weapon in weapon_slots:
		if is_instance_valid(weapon):
			weapon.apply_upgrade(upgrade, tier)


func has_free_slot() -> bool:
	return weapon_slots.size() < max_weapons

#################################################
################## TEMPORARILY ##################
#################################################
const WEAPON_PICKUP_SCENE: PackedScene = preload("res://weapon_pickup.tscn")


func spawn_test_pickup(data: WeaponData) -> void:
	var pickup := WEAPON_PICKUP_SCENE.instantiate() as WeaponPickup
	pickup.weapon_data = data
	get_tree().current_scene.add_child(pickup)
	pickup.global_position = player.global_position + Vector2(80, 0)
