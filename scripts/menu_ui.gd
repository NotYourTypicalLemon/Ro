class_name MenuUI
extends RefCounted
# Shared look for the main menu and game over screens: the same dark HUD panels, gold accents
# and olive grass as the in-game HUD, plus the knight sprite from player.tscn.

const KNIGHT_PATH := "res://assets/brackeys_platformer_assets/sprites/knight.png"

const GRASS := Color("8a9455")
const TUFT := Color(0.404, 0.541, 0.4, 0.75)
const PANEL := Color(0.055, 0.063, 0.078, 0.93)
const LINE := Color("2c3240")
const INK := Color("1a1405")          # dark outline on big gold / red titles
const GOLD := Color("ffc928")
const GOLD_DARK := Color("7a5c00")
const GOLD_LIGHT := Color("fff0a8")
const TEXT := Color("e8ecf1")
const DIM := Color("8b94a1")
const RED := Color("ff5c5c")
const DROP := Color("05060a")


# Same scale rule as hud.gd, so every screen grows and shrinks together
static func ui_scale(viewport: Viewport) -> float:
	return clampf(viewport.get_visible_rect().size.y / 648.0, 0.5, 2.0)


# Whole-number scale for pixel art, so the knight never gets blurry edges
static func pixel_scale(s: float, base: float) -> int:
	return maxi(2, roundi(base * s))


static func make_label(txt: String, size_px: int, color: Color, s: float, outline_px: int = 0) -> Label:
	var l := Label.new()
	l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", roundi(size_px * s))
	l.add_theme_color_override("font_color", color)
	if outline_px > 0:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", roundi(outline_px * s))
	return l


static func panel_style(s: float, border: Color = LINE, radius: float = 12.0, pad_x: float = 14.0, pad_y: float = 6.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.border_color = border
	sb.set_border_width_all(maxi(2, roundi(2.0 * s)))
	sb.set_corner_radius_all(roundi(radius * s))
	sb.content_margin_left = pad_x * s
	sb.content_margin_right = pad_x * s
	sb.content_margin_top = pad_y * s
	sb.content_margin_bottom = pad_y * s
	if border == GOLD:   # gold border = soft glow, like the level badge in the HUD
		sb.shadow_color = Color(GOLD, 0.3)
		sb.shadow_size = roundi(6.0 * s)
	return sb


# A small stat chip: big value on top, dim caption underneath. The caller keeps the value label
# so it can change the text later.
static func make_chip(value: Label, caption_text: String, s: float, border: Color = LINE) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", panel_style(s, border, 12.0, 14.0, 6.0))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	chip.add_child(box)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(value)
	var caption := make_label(caption_text, 12, DIM, s)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(caption)
	return chip


static func style_button(button: Button, s: float, primary: bool = false, font_px: int = 19) -> void:
	var fg := INK if primary else TEXT
	button.add_theme_font_size_override("font_size", roundi(font_px * s))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, fg)
	button.add_theme_color_override("font_disabled_color", Color(DIM, 0.6))
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_ALL

	var edge := GOLD_DARK if primary else LINE
	var bg := GOLD if primary else PANEL
	var drop := GOLD_DARK if primary else DROP
	var hover_bg := GOLD.lightened(0.12) if primary else Color(0.09, 0.1, 0.13, 0.96)
	var hover_edge := GOLD_LIGHT if primary else GOLD
	var pressed := _button_box(bg.darkened(0.08), edge, drop, s, true)

	button.add_theme_stylebox_override("normal", _button_box(bg, edge, drop, s, false))
	button.add_theme_stylebox_override("hover", _button_box(hover_bg, hover_edge, drop, s, false))
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("disabled", _button_box(Color(PANEL, 0.6), LINE, DROP, s, false))

	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color.WHITE if primary else GOLD
	focus.set_border_width_all(maxi(2, roundi(3.0 * s)))
	focus.set_corner_radius_all(roundi(12.0 * s))
	button.add_theme_stylebox_override("focus", focus)


# The chunky "hard shadow" button look. When pressed, the face sinks into its shadow.
static func _button_box(bg: Color, edge: Color, drop: Color, s: float, pressed: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(maxi(2, roundi(2.0 * s)))
	sb.set_corner_radius_all(roundi(12.0 * s))
	var sink := 3.0 * s if pressed else 0.0
	sb.content_margin_left = 20.0 * s
	sb.content_margin_right = 20.0 * s
	sb.content_margin_top = 12.0 * s + sink
	sb.content_margin_bottom = 12.0 * s - sink
	sb.shadow_color = drop
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(0.0, (1.0 if pressed else 4.0) * s)
	return sb


# Frames cut from the 8x8 grid of 32px cells in knight.png (same regions as player.tscn):
# row 0 = idle, row 2 = run, row 7 = death
static func knight_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var tex := load(KNIGHT_PATH) as Texture2D
	if tex == null:
		push_warning("MenuUI: could not load " + KNIGHT_PATH)
		return frames
	_add_anim(frames, tex, "idle", 0, 4, 5.0, true)
	_add_anim(frames, tex, "run", 2, 8, 12.0, true)
	_add_anim(frames, tex, "death", 7, 4, 6.0, false)
	return frames


static func _add_anim(frames: SpriteFrames, tex: Texture2D, anim: StringName, row: int, count: int, fps: float, loop: bool) -> void:
	frames.add_animation(anim)
	frames.set_animation_speed(anim, fps)
	frames.set_animation_loop(anim, loop)
	for i in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * 32, row * 32, 32, 32)
		frames.add_frame(anim, atlas)


# px = whole-number pixel scale. The sprite is centred on the knight's body (not the 32px cell),
# so position it where you want the knight to appear. His feet sit 8.5 * px below position.
static func make_knight(px: int) -> AnimatedSprite2D:
	var knight := AnimatedSprite2D.new()
	knight.sprite_frames = knight_frames()
	knight.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	knight.scale = Vector2.ONE * float(px)
	knight.offset = Vector2(1.0, -2.5)
	return knight
