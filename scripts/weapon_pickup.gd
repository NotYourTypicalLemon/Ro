
extends Area2D
class_name WeaponPickup

@export var weapon_data: WeaponData
@export var despawn_time: float = 15.0

@onready var sprite: Sprite2D = $gun
@onready var pickup_prompt: Label = $pickup_prompt
@onready var despawn_timer: Timer = $despawn_timer

var nearby_player: Node2D = null
var nearby_gun_manager: GunManager = null


func _ready() -> void:
	pickup_prompt.hide()

	if weapon_data != null and weapon_data.weapon_texture != null:
		sprite.texture = weapon_data.weapon_texture

	despawn_timer.wait_time = despawn_time
	despawn_timer.start()


func _process(_delta: float) -> void:
	if nearby_player == null:
		return

	# Keep the prompt above the dropped weapon.
	pickup_prompt.global_position = global_position + Vector2(-20, -35)


func _input(event: InputEvent) -> void:
	if nearby_player == null:
		return

	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_try_pickup()


func _on_body_entered(body: Node2D) -> void:
	pickup_prompt.text = "E - Pick up"
	if not body.is_in_group("Player"):
		return

	nearby_player = body
	nearby_gun_manager = body.get_node_or_null("gun_manager") as GunManager

	pickup_prompt.show()


func _on_body_exited(body: Node2D) -> void:
	if body != nearby_player:
		return

	nearby_player = null
	nearby_gun_manager = null
	pickup_prompt.hide()


func _try_pickup() -> void:
	if nearby_gun_manager == null:
		return

	if not nearby_gun_manager.has_free_slot():
		pickup_prompt.text = "Inventory Full!"
		return

	if nearby_gun_manager.add_weapon(weapon_data):
		print("Picked up: ", weapon_data.weapon_name)
		queue_free()


func _on_despawn_timer_timeout() -> void:
	queue_free()
