class_name HudBar
extends Control
# A rounded progress bar that animates: the fill glides to its new value, a pale "trail" shows
# how much was just lost, and it can flash and shake. Everything is drawn in _draw(),
# so the bar has no child nodes.

var fill_color: Color = Color("5ad45a"):
	set(v):
		fill_color = v
		queue_redraw()
var fill_gradient: Gradient = null            # optional: colours the fill by how full it is (offset 0 = empty)
var trail_color: Color = Color(1, 1, 1, 0.0)  # alpha 0 = no trail
var bg_color: Color = Color("0b0d11")
var border_color: Color = Color("2c3240"):
	set(v):
		border_color = v
		queue_redraw()
var corner: float = 6.0
var inset: float = 3.0                        # gap between the border and the fill
var ticks: int = 0                            # divides the bar into this many segments (0 = none)
var text: String = "":
	set(v):
		text = v
		queue_redraw()
var font_size: int = 13
var text_color: Color = Color.WHITE

var _target: float = 1.0       # where the fill is heading
var _display: float = 1.0      # where the fill is drawn right now
var _trail: float = 1.0        # the pale "you just lost this" part
var _trail_hold: float = 0.0
var _flash: float = 0.0
var _shake: float = 0.0
var _wrapping: bool = false
var _pending: float = 0.0
var _bg_style := StyleBoxFlat.new()
var _fill_style := StyleBoxFlat.new()
var _trail_style := StyleBoxFlat.new()
var _flash_style := StyleBoxFlat.new()


# 0..1. instant = jump there with no animation (used for the first value).
func set_ratio(r: float, instant: bool = false) -> void:
	r = clampf(r, 0.0, 1.0)
	if _wrapping:
		_pending = r
		return
	if r < _target:
		_trail_hold = 0.35   # let the player see what was lost before the trail catches up
	_target = r
	if instant:
		_display = r
		_trail = r
	queue_redraw()


# Level-up style: fill to the end, flash, then restart from empty at the new ratio
func wrap_to(r: float) -> void:
	_wrapping = true
	_pending = clampf(r, 0.0, 1.0)
	_target = 1.0
	await get_tree().create_timer(0.28).timeout
	_display = 0.0
	_trail = 0.0
	_target = _pending
	_wrapping = false
	flash()


func flash(strength: float = 1.0) -> void:
	_flash = strength
	queue_redraw()


func shake(amount: float) -> void:
	_shake = amount
	queue_redraw()


func _process(delta: float) -> void:
	var changed := false
	if _display != _target:
		_display = lerpf(_display, _target, 1.0 - exp(-14.0 * delta))
		if absf(_display - _target) < 0.0005:
			_display = _target
		changed = true
	if _trail < _display:
		_trail = _display   # gaining: no trail
		changed = true
	elif _trail > _display:
		if _trail_hold > 0.0:
			_trail_hold -= delta
		else:
			_trail = lerpf(_trail, _display, 1.0 - exp(-5.0 * delta))
			if absf(_trail - _display) < 0.0005:
				_trail = _display
		changed = true
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 3.0)
		changed = true
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 30.0)
		changed = true
	if changed:
		queue_redraw()


func _draw() -> void:
	if _shake > 0.0:
		draw_set_transform(Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake) * 0.4))

	var rect := Rect2(Vector2.ZERO, size)
	var radius := int(corner)
	_bg_style.bg_color = bg_color
	_bg_style.border_color = border_color
	_bg_style.set_border_width_all(2)
	_bg_style.set_corner_radius_all(radius)
	draw_style_box(_bg_style, rect)

	var inner := rect.grow(-inset)
	var inner_radius := maxi(1, radius - int(inset))

	# Trail (what was just lost)
	if trail_color.a > 0.0 and _trail > _display + 0.001:
		_trail_style.bg_color = trail_color
		_trail_style.set_corner_radius_all(inner_radius)
		draw_style_box(_trail_style, Rect2(inner.position, Vector2(inner.size.x * _trail, inner.size.y)))

	# Fill
	if _display > 0.002:
		var w := inner.size.x * _display
		var fill_rect := Rect2(inner.position, Vector2(w, inner.size.y))
		_fill_style.bg_color = fill_gradient.sample(_display) if fill_gradient != null else fill_color
		_fill_style.set_corner_radius_all(inner_radius)
		draw_style_box(_fill_style, fill_rect)
		# Glossy highlight across the top third + a soft shade along the bottom
		var gx := fill_rect.position.x + inner_radius
		var gw := maxf(0.0, w - inner_radius * 2.0)
		draw_rect(Rect2(gx, fill_rect.position.y + 1.0, gw, inner.size.y * 0.32), Color(1, 1, 1, 0.22))
		draw_rect(Rect2(gx, fill_rect.end.y - inner.size.y * 0.22, gw, inner.size.y * 0.2), Color(0, 0, 0, 0.14))

	# Segment lines
	if ticks > 1:
		for i in range(1, ticks):
			var x := inner.position.x + inner.size.x * float(i) / float(ticks)
			draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), Color(0, 0, 0, 0.35), 1.0)

	# White flash
	if _flash > 0.0:
		_flash_style.bg_color = Color(1, 1, 1, _flash * 0.4)
		_flash_style.set_corner_radius_all(inner_radius)
		draw_style_box(_flash_style, inner)

	# Text (outlined so it stays readable over any fill colour)
	if text != "":
		var font := get_theme_default_font()
		var pos := Vector2(0.0, (size.y - font.get_height(font_size)) / 2.0 + font.get_ascent(font_size))
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, 4, Color(0, 0, 0, 0.9))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, text_color)
