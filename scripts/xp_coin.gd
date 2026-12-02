extends Area2D


@export var current_xp_reward: float
@export var coin_speed: float = 300.0
@onready var player_collision_check: CollisionShape2D = $player_collision_check


var player: Node2D = null
var is_moving: bool = false

func _ready() -> void:
	current_xp_reward = 100

func _process(delta: float) -> void:
	if is_moving and is_instance_valid(player):
		move_to_player(delta)
		check_collection()

func check_collection() -> void:
	var distance = global_position.distance_to(player.global_position)
	
	if distance <= player_collision_check.shape.radius:
		player.gain_xp(current_xp_reward)
		queue_free()
		
		
func move_to_player(delta: float) -> void:
	global_position = global_position.move_toward(player.global_position,coin_speed * delta)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player") and !body.has_died:
		player = body
		is_moving = true
