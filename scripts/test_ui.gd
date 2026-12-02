extends Control

@onready var progress_bar: ProgressBar = $ProgressBar
@onready var ammo: Label = $ammo
@onready var gun: Node2D
@onready var player: Node2D
@onready var health: Label = $health

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	gun = get_tree().get_first_node_in_group("gun")
	player = get_tree().get_first_node_in_group("Player")
	health.text = str(player.player_max_health)
	#gun.ammo_update.connect(_on_ammo_changed)
	player.update_health.connect(_on_health_changed)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _on_health_changed(current_health: float) -> void:
	health.text = str(current_health)

#func _on_ammo_changed(current_bullet: int) -> void:
	#ammo.text = str(current_bullet)
