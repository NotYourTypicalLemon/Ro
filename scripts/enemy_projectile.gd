extends Area2D
class_name EnemyProjectile
# A shot fired by a ranged enemy. Flies in a straight line, hurts the player on contact,
# and disappears on a wall or after `lifetime` seconds. Other enemies and the player's
# own bullets don't affect it.

@export var speed: float = 180.0
@export var damage: int = 5
@export var lifetime: float = 3.0

var direction: Vector2 = Vector2.RIGHT
var start_position: Vector2 = Vector2.ZERO
var texture_override: Texture2D = null
var _age: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D


static func spawn(scene: PackedScene, parent: Node, from: Vector2, dir: Vector2,
		dmg: int, spd: float, life: float, tex: Texture2D = null) -> EnemyProjectile:
	var p := scene.instantiate() as EnemyProjectile
	p.start_position = from
	p.direction = dir.normalized()
	p.damage = dmg
	p.speed = spd
	p.lifetime = life
	p.texture_override = tex
	parent.add_child.call_deferred(p)   # safe even when fired from a physics/animation callback
	return p


func _ready() -> void:
	global_position = start_position
	rotation = direction.angle()
	if texture_override != null:
		sprite.texture = texture_override
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	_age += delta
	if _age >= lifetime:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player"):
		if not body.get("has_died") and body.has_method("take_damage"):
			body.take_damage(damage)
		queue_free()
	elif body is StaticBody2D or body is TileMapLayer:
		queue_free()
