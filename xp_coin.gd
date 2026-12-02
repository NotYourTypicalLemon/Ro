extends Area2D
class_name XpCoin

@export var current_xp_reward: float = 10.0
@export var coin_speed: float = 320.0
@export var pickup_collect_distance: float = 14.0

var player: Node2D = null
var is_moving: bool = false


func _ready() -> void:
	if current_xp_reward <= 0.0:
		current_xp_reward = 10.0

	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if not is_moving:
		return

	if not is_instance_valid(player):
		is_moving = false
		player = null
		return

	if player.get("has_died") == true:
		is_moving = false
		return

	_move_to_player(delta)
	_check_collection()


func _move_to_player(delta: float) -> void:
	# Tăng tốc nhẹ khi bay tới để cảm giác hút coin mượt hơn
	var dist := global_position.distance_to(player.global_position)
	var current_speed := coin_speed * clampf(1.0 + (120.0 - minf(dist, 120.0)) / 120.0, 1.0, 2.2)
	global_position = global_position.move_toward(player.global_position, current_speed * delta)


func _check_collection() -> void:
	if not is_instance_valid(player):
		return

	if global_position.distance_to(player.global_position) <= pickup_collect_distance:
		if player.has_method("gain_xp"):
			player.gain_xp(current_xp_reward)
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if is_moving:
		return

	var owner_node := area.get_parent()
	if area.is_in_group("player_pickup") and owner_node != null and is_instance_valid(owner_node):
		if owner_node.is_in_group("Player") and owner_node.get("has_died") != true:
			player = owner_node as Node2D
			is_moving = true


func _on_body_entered(body: Node2D) -> void:
	if is_moving:
		return

	if is_instance_valid(body) and body.is_in_group("Player") and body.get("has_died") != true:
		player = body
		is_moving = true
