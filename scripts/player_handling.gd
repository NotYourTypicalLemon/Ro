
extends CharacterBody2D

@export var moving_speed: float = 130

@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
#@onready var gun_pivot: Marker2D = $gun_pivot
#@onready var gun: Gun = $gun_manager/gun


@export_group("Weapon Slots")
@export var additional_weapon_data: Array[WeaponData] = []

var weapon_slots: Array[Gun] = []
var current_weapon_slot: int = 1


@export_group("Player's Stats")
@export var gun_hold_distance: float
@export var player_max_health: int = 100
@export var player_current_xp: float = 0
@export var acceleration_speed: float = 200
@export var iframe_duration: float = 1
@export var camera_shake_amount: float = 5
@export var damage_number_offset: Vector2 = Vector2(0, -24)
@export var base_pickup_radius: float = 70.0
@export var base_xp_multiplier: float = 1.0

@export_group("Player's XP")
@export var base_xp_cap: float = 100
@export var xp_growth_multiplier: float = 1.25

var current_xp_cap: float
var player_current_level: int = 1
var current_xp: float = 0
var xp_to_next_level: float

@onready var player_collision: CollisionShape2D = $player_collision
@onready var player_iframe_after_damaged: Timer = $player_iframe_after_damaged
@onready var is_invicible: bool = false
var player: Node2D = null
var has_died: bool = false

@onready var pause_game_after_player_dies: Timer = $pause_game_after_player_dies
@onready var camera_2d: Camera2D = $Camera2D
@onready var effect_animation: AnimatedSprite2D = $effect_animation

var pickup_area: Area2D = null
var pickup_shape: CircleShape2D = null

var player_current_health: int
var player_current_speed: float
var current_pickup_radius: float
var current_xp_multiplier: float

signal update_health(player_current_health, player_max_health)
signal leveled_up(levels_gained: int)


func _ready() -> void:
	current_xp_cap = base_xp_cap
	xp_to_next_level = current_xp_cap

	player_iframe_after_damaged.wait_time = iframe_duration
	player_current_health = player_max_health
	player_current_speed = moving_speed
	current_pickup_radius = base_pickup_radius
	current_xp_multiplier = base_xp_multiplier

	#_setup_weapon_slots()

	pickup_area = get_node_or_null("PickupArea") as Area2D

	if pickup_area != null:
		var col := pickup_area.get_node_or_null("CollisionShape2D") as CollisionShape2D

		if col != null and col.shape is CircleShape2D:
			pickup_shape = col.shape as CircleShape2D

	_sync_pickup_radius()


## Create the four weapon slots.
#func _setup_weapon_slots() -> void:
	#weapon_slots.clear()
#
	## Slot 1: existing gun.
	#weapon_slots.append(gun)
#
	## Create the remaining three guns.
	#for i in range(3):
		#var new_gun := gun.duplicate() as Gun
		#var data: WeaponData
#
		#if i < additional_weapon_data.size() and additional_weapon_data[i] != null:
			#data = additional_weapon_data[i]
		#else:
			#data = gun.weapon_data.duplicate(true) as WeaponData
#
		#new_gun.weapon_data = data
		#new_gun.name = "gun_slot_%d" % (i + 2)
#
		#add_child(new_gun)
		#weapon_slots.append(new_gun)
#
		#new_gun.set_weapon_active(false)
#
	#print("Initialized ", weapon_slots.size(), " weapon slots.")


func _physics_process(delta: float) -> void:
	if has_died:
		return

	get_input(delta)
	move_and_slide()
	animation_handling()

#func _unhandled_input(event: InputEvent) -> void:
	#if has_died:
		#return
#
	## Number keys 1-4.
	#if event is InputEventKey and event.pressed and not event.echo:
		#var key_event := event as InputEventKey
#
		#if key_event.keycode >= KEY_1 and key_event.keycode <= KEY_4:
			#var slot_index: int = key_event.keycode - KEY_1
			#switch_weapon(slot_index)
			#get_viewport().set_input_as_handled()
			#return
#
	## Mouse wheel weapon switching.
	#if event is InputEventMouseButton and event.pressed:
		#var mouse_event := event as InputEventMouseButton
#
		#if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP:
			#switch_weapon((current_weapon_slot + 1) % weapon_slots.size())
			#get_viewport().set_input_as_handled()
#
		#elif mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			#switch_weapon(
				#(current_weapon_slot - 1 + weapon_slots.size()) % weapon_slots.size()
			#)
			#get_viewport().set_input_as_handled()


#func switch_weapon(slot_index: int) -> void:
	#if slot_index < 1 or slot_index > weapon_slots.size():
		#return
#
	#if slot_index == current_weapon_slot:
		#return
#
	#weapon_slots[current_weapon_slot - 1].set_weapon_active(false)
#
	#current_weapon_slot = slot_index
	#gun = weapon_slots[current_weapon_slot - 1]
#
	#gun.set_weapon_active(true)
#
	#print("Switched to: ", gun.weapon_data.weapon_name)


func animation_handling() -> void:
	if not has_died:
		if velocity != Vector2.ZERO:
			animated_sprite_2d.play("running")
		else:
			animated_sprite_2d.play("default")
	else:
		animated_sprite_2d.play("die")


func get_input(delta: float) -> void:
	var direction := Input.get_vector("left", "right", "up", "down")
	velocity = velocity.move_toward(
		direction * player_current_speed,
		acceleration_speed * delta
	)


#func gun_handling() -> void:
	#var mouse_direction := gun_pivot.global_position.direction_to(
		#get_global_mouse_position()
	#)
#
	#gun.global_position = gun_pivot.global_position + mouse_direction * gun_hold_distance
#
	#if mouse_direction.x > 0:
		#gun.flip_v = false
		#animated_sprite_2d.flip_h = false
	#else:
		#gun.flip_v = true
		#animated_sprite_2d.flip_h = true
#
	#gun.look_at(get_global_mouse_position())

func heal(amount: int) -> int:
	if has_died or amount <= 0:
		return 0

	var old_health := player_current_health

	player_current_health = mini(
		player_max_health,
		player_current_health + amount
	)

	var healed_amount := player_current_health - old_health

	if healed_amount > 0:
		update_health.emit(player_current_health, player_max_health)

	return healed_amount

func take_damage(amount: int) -> void:
	if is_invicible:
		return
	player_collision.set_deferred("disabled", true)
	camera_2d.apply_shake(camera_shake_amount)

	player_current_health -= amount

	DamageNumber.spawn(
		get_tree().current_scene,
		global_position + damage_number_offset,
		amount,
		0,
		DamageNumber.PLAYER_HIT_COLOR
	)

	player_iframe_after_damaged.start()
	is_invicible = true

	animated_sprite_2d.set_deferred("modulate", "ffffff97")
	update_health.emit(player_current_health, player_max_health)

	if player_current_health <= 0:
		die()


func die() -> void:
	has_died = true
	animated_sprite_2d.play("die")
	print("player has died")
	pause_game_after_player_dies.start()


func _on_player_iframe_after_damaged_timeout() -> void:
	player_collision.set_deferred("disabled", false)
	is_invicible = false
	animated_sprite_2d.set_deferred("modulate", "ffffff")


func _on_pause_game_after_player_dies_timeout() -> void:
	get_tree().paused = true


func gain_xp(xp_amount: float) -> void:
	var final_xp := xp_amount * current_xp_multiplier

	print(
		"XP debug -> raw: ", xp_amount,
		" | mult: ", current_xp_multiplier,
		" | final: ", final_xp
	)

	current_xp += final_xp
	check_level_up()


func check_level_up() -> void:
	var levels_gained := 0

	while current_xp >= xp_to_next_level:
		current_xp -= xp_to_next_level
		player_current_level += 1
		levels_gained += 1
		xp_to_next_level = ceil(xp_to_next_level * xp_growth_multiplier)
		current_xp_cap = xp_to_next_level

	if levels_gained > 0:
		level_up(levels_gained)


func level_up(levels_gained: int = 1) -> void:
	effect_animation.play("level_up")
	leveled_up.emit(levels_gained)

	print("======================")
	print("LEVEL UP!")
	print("Current Level: ", player_current_level)
	print("XP remaining: ", current_xp)
	print("XP required: ", xp_to_next_level)
	print("======================")


func apply_upgrade(upgrade: UpgradeData, tier: int = 0) -> void:
	match upgrade.stat:
		UpgradeData.Stat.MAX_HEALTH:
			var old_max := player_max_health

			player_max_health = maxi(
				1,
				roundi(upgrade.apply_to(player_max_health, tier))
			)

			var gained_hp := maxi(0, player_max_health - old_max)

			if not has_died:
				player_current_health = mini(
					player_max_health,
					player_current_health + gained_hp
				)

			update_health.emit(player_current_health, player_max_health)

		UpgradeData.Stat.HEAL_FLAT:
			if not has_died:
				var heal_amount := roundi(upgrade.apply_to(0.0, tier))

				player_current_health = mini(
					player_max_health,
					player_current_health + heal_amount
				)

				update_health.emit(player_current_health, player_max_health)

		UpgradeData.Stat.MOVE_SPEED:
			player_current_speed = maxf(
				20.0,
				upgrade.apply_to(player_current_speed, tier)
			)

		UpgradeData.Stat.PICKUP_RADIUS:
			current_pickup_radius = maxf(
				16.0,
				upgrade.apply_to(current_pickup_radius, tier)
			)
			_sync_pickup_radius()

		UpgradeData.Stat.XP_GAIN:
			current_xp_multiplier = maxf(
				0.1,
				upgrade.apply_to(current_xp_multiplier, tier)
			)

		UpgradeData.Stat.IFRAME_DURATION:
			iframe_duration = maxf(
				0.05,
				upgrade.apply_to(iframe_duration, tier)
			)
			player_iframe_after_damaged.wait_time = iframe_duration


func _sync_pickup_radius() -> void:
	if pickup_shape != null:
		pickup_shape.radius = current_pickup_radius


func _on_animated_sprite_2d_animation_finished() -> void:
	if animated_sprite_2d.animation == "die":
		get_tree().change_scene_to_file("res://game_over.tscn")
