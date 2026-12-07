extends Area2D

@onready var GUN = preload("res://gun.tscn")
@export var damage: int = 1
@export var speed: float = 800.0
var has_pierced: int = 0
var crit_tier: int = 0
var max_piercing_count: int

# Elemental effects
var burn_ratio: float = 0.0
var burn_tick_interval: float = 0.5
var slow_amount: float = 0.0
var chain_jumps: int = 0
var chain_damage_ratio: float = 0.6

@onready var bullet_life_time: Timer = $bullet_life_time


func _ready() -> void:
	bullet_life_time.one_shot = true
	bullet_life_time.start()

	_build_effect_visuals()
	_add_trail()


func _build_effect_visuals() -> void:
	var kinds: Array[int] = []
	if burn_ratio > 0.0:
		kinds.append(EffectFx.Kind.FIRE)
	if slow_amount > 0.0:
		kinds.append(EffectFx.Kind.ICE)
	if chain_jumps > 0:
		kinds.append(EffectFx.Kind.LIGHTNING)
	if kinds.is_empty():
		return

	var tint := Color(0, 0, 0, 1)
	for kind in kinds:
		add_child(EffectFx.trail(kind))
		var c: Color = EffectFx.BULLET_TINTS[kind]
		tint += Color(c.r, c.g, c.b, 0.0)
	modulate = Color(tint.r / kinds.size(), tint.g / kinds.size(), tint.b / kinds.size(), 1.0)


# Ribbon trail that follows this bullet. Plain bullets get a warm yellow trail; elemental
# bullets get their element colour (averaged if a bullet has more than one element).
func _add_trail() -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return

	var colors: Array[Color] = []
	if burn_ratio > 0.0:
		colors.append(EffectFx.BULLET_TINTS[EffectFx.Kind.FIRE])
	if slow_amount > 0.0:
		colors.append(EffectFx.BULLET_TINTS[EffectFx.Kind.ICE])
	if chain_jumps > 0:
		colors.append(EffectFx.BULLET_TINTS[EffectFx.Kind.LIGHTNING])

	var tint: Color = Color(1.0, 0.92, 0.55)
	if not colors.is_empty():
		var sum := Color(0.0, 0.0, 0.0, 1.0)
		for c in colors:
			sum += Color(c.r, c.g, c.b, 0.0)
		tint = Color(sum.r / colors.size(), sum.g / colors.size(), sum.b / colors.size(), 1.0)
	var trail := BulletTrail.new()
	trail.target = self
	trail.tint = tint
	scene.add_child.call_deferred(trail)


func _physics_process(delta: float) -> void:
	global_position += global_transform.x * speed * delta


func _on_bullet_life_time_timeout() -> void:
	queue_free()


func _apply_effects(enemy: Node2D) -> void:
	if burn_ratio > 0.0 and enemy.has_method("apply_burn"):
		enemy.apply_burn(damage * burn_ratio, burn_tick_interval)
	if slow_amount > 0.0 and enemy.has_method("apply_slow"):
		enemy.apply_slow(slow_amount)
	if chain_jumps > 0:
		LightningChain.start(enemy, maxi(1, roundi(damage * chain_damage_ratio)), chain_jumps)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("enemy"):
		if body.has_died:
			return
		body.take_damage(damage, crit_tier)
		_apply_effects(body)
		has_pierced += 1
		if has_pierced >= max_piercing_count + 1:
			queue_free()
		else:
			return
	elif body.is_in_group("Player"):
		return
	else:
		queue_free()
