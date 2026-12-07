
extends Area2D

@export var coin_value: int = 1
@export var pickup_speed: float = 300.0
@export var scatter_speed_min: float = 70.0
@export var scatter_speed_max: float = 130.0
@export var scatter_friction: float = 400.0
@export var auto_pickup_delay: float = 5.0

var time_since_spawn: float = 0.0
@onready var player_collision_check: CollisionShape2D = $player_collision_check

var player: Node2D = null
var is_moving: bool = false

var scatter_velocity: Vector2 = Vector2.ZERO
var collection_radius: float = 9.0


func _ready() -> void:
	# Scatter outward in a random direction when spawned.
	var direction := Vector2.RIGHT.rotated(
		randf_range(0.0, TAU)
	)

	scatter_velocity = direction * randf_range(
		scatter_speed_min,
		scatter_speed_max
	)

	if player_collision_check.shape is CircleShape2D:
		collection_radius = player_collision_check.shape.radius


func _physics_process(delta: float) -> void:
	if not is_moving:
		time_since_spawn += delta

		# Automatically magnetize toward the player after the delay.
		if time_since_spawn >= auto_pickup_delay:
			if player == null:
				player = get_tree().get_first_node_in_group("Player")

			if is_instance_valid(player):
				is_moving = true
				scatter_velocity = Vector2.ZERO

	if is_moving and is_instance_valid(player):
		global_position = global_position.move_toward(
			player.global_position,
			pickup_speed * delta
		)

		check_collection()

	elif not is_moving and scatter_velocity.length() > 1.0:
		global_position += scatter_velocity * delta

		scatter_velocity = scatter_velocity.move_toward(
			Vector2.ZERO,
			scatter_friction * delta
		)


func check_collection() -> void:
	if not is_instance_valid(player):
		return

	var distance := global_position.distance_to(
		player.global_position
	)

	if distance <= collection_radius:
		GameData.add_coins(coin_value)
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player") and not body.has_died:
		player = body
		is_moving = true
		scatter_velocity = Vector2.ZERO
