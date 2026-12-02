class_name UpgradeCard
extends Button
# One upgrade card, built entirely in code (no scene needed).
# The card IS a Button, so mouse, keyboard and gamepad focus all work for free.

signal chosen(upgrade: UpgradeData, tier: int)

const BASE_WIDTH: float = 180.0
const BASE_HEIGHT: float = 230.0
const BG_COLOR := Color("14161c")
const DESC_COLOR := Color("c5cbd3")

var upgrade: UpgradeData
var tier: int = 0
var ui_scale: float = 1.0

var _color: Color
var _normal_style: StyleBoxFlat
var _scale_tween: Tween
var _glow_tween: Tween


# Builds the whole card. Call this before add_child().
func setup(p_upgrade: UpgradeData, p_tier: int, p_scale: float) -> void:
	upgrade = p_upgrade
	tier = p_tier
	ui_scale = p_scale
	_color = UpgradeData.RARITY_COLORS[tier]

	custom_minimum_size = Vector2(BASE_WIDTH, BASE_HEIGHT) * ui_scale
	pivot_offset = custom_minimum_size / 2.0   # scale animations grow from the centre
	focus_mode = Control.FOCUS_ALL
	text = ""

	_apply_styles()
	_build_contents()

	pressed.connect(func() -> void: chosen.emit(upgrade, tier))
	mouse_entered.connect(_on_mouse_entered)
	focus_entered.connect(_on_focus_changed.bind(true))
	focus_exited.connect(_on_focus_changed.bind(false))
	resized.connect(func() -> void: pivot_offset = size / 2.0)


# Pop-in animation. The card can't be clicked until it has finished, which also
# stops a spammed attack click from picking an upgrade by accident.
func appear(delay: float, take_focus: bool) -> void:
	disabled = true
	modulate.a = 0.0
	scale = Vector2.ONE * 0.85

	var t := create_tween().set_parallel(true)
	t.tween_property(self, "modulate:a", 1.0, 0.18).set_delay(delay)
	t.tween_property(self, "scale", Vector2.ONE, 0.28).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await t.finished

	disabled = false
	if take_focus:
		grab_focus()
	if tier >= UpgradeData.Rarity.UNIQUE:
		_start_glow()


# ---------------------------------------------------------------- look

func _make_style(bg_mix: float, border: int, border_color: Color, glow: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG_COLOR.lerp(_color, bg_mix)   # dark card, faintly tinted by rarity
	sb.set_border_width_all(border)
	sb.border_color = border_color
	sb.set_corner_radius_all(int(14 * ui_scale))
	sb.shadow_color = Color(_color, 0.35)
	sb.shadow_size = glow
	return sb


func _apply_styles() -> void:
	var border := 4 if tier >= UpgradeData.Rarity.UNIQUE else 3
	_normal_style = _make_style(0.08, border, _color, int(6 * ui_scale))
	var hover_style := _make_style(0.18, border, _color.lightened(0.2), int(14 * ui_scale))
	var pressed_style := _make_style(0.28, border, _color.lightened(0.4), int(4 * ui_scale))

	# Focus = a brighter outline drawn over the card (no fill, no shadow)
	var focus_style := StyleBoxFlat.new()
	focus_style.draw_center = false
	focus_style.set_border_width_all(border + 1)
	focus_style.border_color = _color.lightened(0.5)
	focus_style.set_corner_radius_all(int(14 * ui_scale))

	add_theme_stylebox_override("normal", _normal_style)
	add_theme_stylebox_override("disabled", _normal_style)
	add_theme_stylebox_override("hover", hover_style)
	add_theme_stylebox_override("pressed", pressed_style)
	add_theme_stylebox_override("hover_pressed", pressed_style)
	add_theme_stylebox_override("focus", focus_style)


func _label(txt: String, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE   # clicks must fall through to the Button
	l.add_theme_font_size_override("font_size", int(size_px * ui_scale))
	l.add_theme_color_override("font_color", color)
	return l


func _build_contents() -> void:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(12 * ui_scale))

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", int(8 * ui_scale))
	margin.add_child(vbox)

	# Rarity name
	vbox.add_child(_label(String(UpgradeData.RARITY_NAMES[tier]).to_upper(), 11, _color.lightened(0.2)))
	# Icon in a tinted frame
	vbox.add_child(_make_icon_frame())
	# Title
	vbox.add_child(_label(upgrade.title, 18, Color.WHITE))
	# Divider in the rarity colour
	var line := ColorRect.new()
	line.color = Color(_color, 0.7)
	line.custom_minimum_size = Vector2(0, maxf(2.0, 2.0 * ui_scale))
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(line)
	# Description takes whatever space is left
	var desc := _label(upgrade.description_for(tier), 14, DESC_COLOR)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	vbox.add_child(desc)


func _make_icon_frame() -> Control:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.custom_minimum_size = Vector2.ONE * 78.0 * ui_scale
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(_color, 0.18)
	fs.border_color = Color(_color, 0.8)
	fs.set_border_width_all(2)
	fs.set_corner_radius_all(int(12 * ui_scale))
	fs.set_content_margin_all(8.0 * ui_scale)
	frame.add_theme_stylebox_override("panel", fs)
	center.add_child(frame)

	if upgrade.icon != null:
		var icon := TextureRect.new()
		icon.texture = upgrade.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # smooth icons; use NEAREST for pixel-art icons
		icon.modulate = _color.lightened(0.3)                    # white glyph -> tinted by rarity
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(icon)
	else:
		# No icon assigned: show a "?" so the layout still works
		var q := _label("?", 28, _color.lightened(0.3))
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		frame.add_child(q)
	return center


# ---------------------------------------------------------------- motion

func _on_mouse_entered() -> void:
	if not disabled:
		grab_focus()   # hovering moves focus, so mouse and keyboard share one "selected" look


func _on_focus_changed(focused: bool) -> void:
	if disabled:
		return
	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()
	_scale_tween = create_tween()
	_scale_tween.tween_property(self, "scale", Vector2.ONE * (1.06 if focused else 1.0), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# Unique cards pulse a golden glow
func _start_glow() -> void:
	_glow_tween = create_tween().set_loops()
	_glow_tween.tween_property(_normal_style, "shadow_size", int(18 * ui_scale), 0.9).set_trans(Tween.TRANS_SINE)
	_glow_tween.tween_property(_normal_style, "shadow_size", int(6 * ui_scale), 0.9).set_trans(Tween.TRANS_SINE)
