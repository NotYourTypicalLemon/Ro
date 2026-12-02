class_name StatusEffects
extends Node2D

const BURN_DURATION: float = 3.0
const DEFAULT_BURN_TICK: float = 0.5
const MIN_BURN_TICK: float = 0.1
const SLOW_DURATION: float = 2.5
const MIN_SPEED_MULT: float = 0.25
const AURA_OFFSET := Vector2(0, -8)

var burn_dps: float = 0.0
var burn_tick_interval: float = DEFAULT_BURN_TICK
var slow_amount: float = 0.0

var _enemy: Node2D
var _sprite: CanvasItem
var _burn_left: float = 0.0
var _burn_tick_left: float = 0.0
var _slow_left: float = 0.0
var _fire_fx: CPUParticles2D
var _ice_fx: CPUParticles2D
var _time: float = 0.0
var _was_tinted: bool = false


func setup(enemy: Node2D, sprite: CanvasItem) -> void:
	_enemy = enemy
	_sprite = sprite
	position = AURA_OFFSET


func is_burning() -> bool:
	return _burn_left > 0.0


func is_slowed() -> bool:
	return _slow_left > 0.0


func set_burn_tick_interval(new_interval: float) -> void:
	burn_tick_interval = clampf(new_interval, MIN_BURN_TICK, 5.0)
	if _burn_tick_left > burn_tick_interval:
		_burn_tick_left = burn_tick_interval


func apply_burn(dps: float) -> void:
	burn_dps = maxf(burn_dps if is_burning() else 0.0, dps)
	if not is_burning():
		_burn_tick_left = burn_tick_interval
	_burn_left = BURN_DURATION
	if _fire_fx == null:
		_fire_fx = EffectFx.aura(EffectFx.Kind.FIRE)
		add_child(_fire_fx)
	_fire_fx.emitting = true


func apply_slow(amount: float) -> void:
	slow_amount = maxf(slow_amount if is_slowed() else 0.0, amount)
	_slow_left = SLOW_DURATION
	if _ice_fx == null:
		_ice_fx = EffectFx.aura(EffectFx.Kind.ICE)
		add_child(_ice_fx)
	_ice_fx.emitting = true


func speed_multiplier() -> float:
	if not is_slowed():
		return 1.0
	return maxf(1.0 - slow_amount, MIN_SPEED_MULT)


func _process(delta: float) -> void:
	if not is_instance_valid(_enemy):
		return
	if _enemy.get("has_died"):
		_clear()
		set_process(false)
		return

	_time += delta
	_update_burn(delta)
	_update_slow(delta)
	_update_look()


func _update_burn(delta: float) -> void:
	if not is_burning():
		return
	_burn_left -= delta
	_burn_tick_left -= delta
	if _burn_tick_left <= 0.0:
		_burn_tick_left += burn_tick_interval
		_enemy.take_status_damage(maxi(1, roundi(burn_dps * burn_tick_interval)), EffectFx.color(EffectFx.Kind.FIRE))
		if _enemy.get("has_died"):
			return
	if _burn_left <= 0.0:
		burn_dps = 0.0
		_fire_fx.emitting = false


func _update_slow(delta: float) -> void:
	if not is_slowed():
		return
	_slow_left -= delta
	if _slow_left <= 0.0:
		slow_amount = 0.0
		_ice_fx.emitting = false


func _update_look() -> void:
	if _sprite is AnimatedSprite2D:
		_sprite.speed_scale = speed_multiplier()

	var tint := Color.WHITE
	if is_burning():
		var flicker := 0.5 + 0.15 * sin(_time * 18.0)
		tint = tint.lerp(EffectFx.ENEMY_TINTS[EffectFx.Kind.FIRE], flicker)
	if is_slowed():
		tint = tint.lerp(EffectFx.ENEMY_TINTS[EffectFx.Kind.ICE], 0.6)

	var tinted := is_burning() or is_slowed()
	if tinted or _was_tinted:
		_sprite.modulate = tint
	_was_tinted = tinted


func _clear() -> void:
	burn_dps = 0.0
	slow_amount = 0.0
	_burn_left = 0.0
	_slow_left = 0.0
	if _fire_fx != null:
		_fire_fx.emitting = false
	if _ice_fx != null:
		_ice_fx.emitting = false
	if _sprite is AnimatedSprite2D:
		_sprite.speed_scale = 1.0
	if _was_tinted:
		_sprite.modulate = Color.WHITE
		_was_tinted = false
