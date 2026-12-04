extends Area2D
class_name HealthPickup

@export_range(1.0, 100.0, 1.0)
var heal_percentage: float = 25.0

@export var coin_speed: float = 300.0

@onready var player_collision_check: CollisionShape2D = $player_check

var player: Node2D = null
var is_moving: bool = false


func _process(delta: float) -> void:
	if not is_moving or not is_instance_valid(player):
		return

	if player.player_current_health >= player.player_max_health:
		player = null
		is_moving = false
		return

	move_to_player(delta)
	check_collection()


func move_to_player(delta: float) -> void:
	global_position = global_position.move_toward(
		player.global_position,
		coin_speed * delta
	)


func check_collection() -> void:
	var distance := global_position.distance_to(player.global_position)

	if distance <= player_collision_check.shape.radius:
		var max_health: int = player.get("player_max_health")
		var heal_amount := roundi(max_health * heal_percentage / 100.0)

		var healed: int = player.call("heal", heal_amount)

		if healed > 0:
			print("Health pickup: restored ", healed, " HP")
			queue_free()
		else:
			player = null
			is_moving = false


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player") and not body.get("has_died"):
		player = body
		is_moving = true


func _on_despawn_timer_timeout() -> void:
	queue_free()
