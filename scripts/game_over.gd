extends Control
class_name GameOver
# Game over: the knight collapses on top of a dark card with the run summary.
# Call show_run_summary() after adding this scene to the tree (or before; it waits for _ready).

@export_file("*.tscn") var game_scene_path: String = "res://game.tscn"
@export_file("*.tscn") var main_menu_scene_path: String = "res://main_menu.tscn"
## Best wave / best time are saved here, and shown on the main menu
@export var records_path: String = "user://records.cfg"

var s: float = 1.0
var knight: AnimatedSprite2D
var stars: Control
var subtitle_label: Label
var time_value: Label
var kills_value: Label
var level_value: Label
var restart_button: Button
var main_menu_button: Button
var quit_button: Button

var _pending: Dictionary = {}
var _stars_on: bool = false
var _star_time: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # in case the game left the tree paused
	get_tree().paused = false
	s = MenuUI.ui_scale(get_viewport())

	_build_background()
	_build_card()

	restart_button.pressed.connect(_on_restart)
	main_menu_button.pressed.connect(_on_main_menu)
	quit_button.pressed.connect(func() -> void: get_tree().quit())
	restart_button.grab_focus()

	if not _pending.is_empty():
		_apply_summary()
	get_tree().create_timer(0.35).timeout.connect(_play_death)


func _process(delta: float) -> void:
	if _stars_on:
		_star_time += delta
		stars.queue_redraw()


## wave is optional; pass it to show "got you on wave N" and record your best wave.
func show_run_summary(survival_seconds: float, enemies_killed: int, player_level: int, wave: int = 0) -> void:
	_pending = {
		"time": survival_seconds,
		"kills": enemies_killed,
		"level": player_level,
		"wave": wave,
	}
	if is_node_ready():
		_apply_summary()


# ---------------------------------------------------------------- build

func _build_background() -> void:
	var grass := GrassField.new()
	grass.unit = maxf(1.0, 1.5 * s)
	add_child(grass)
	grass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.047, 0.03, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_card() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(480.0 * s, 0.0)
	var style := MenuUI.panel_style(s, MenuUI.LINE, 20.0, 28.0, 20.0)
	style.content_margin_bottom = 28.0 * s
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	style.shadow_size = 1
	style.shadow_offset = Vector2(0.0, 10.0 * s)
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", roundi(10.0 * s))
	card.add_child(column)

	# The knight lies across the top edge of the card. He lives in this holder, but his
	# sprite is positioned above it, so he overlaps the card's border.
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0.0, 20.0 * s)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(holder)

	var px := MenuUI.pixel_scale(s, 5.0)
	knight = MenuUI.make_knight(px)
	knight.offset = Vector2.ZERO
	holder.add_child(knight)
	knight.position.y = -8.0 * s - 11.0 * px   # feet land just inside the card's top edge
	holder.resized.connect(func() -> void:
		knight.position.x = holder.size.x * 0.5
		stars.position = knight.position + Vector2(2.5 * px, -12.0 * s))

	stars = Control.new()
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stars.draw.connect(_draw_stars)
	holder.add_child(stars)

	var title := MenuUI.make_label("Knocked out!", 46, MenuUI.RED, s, 10)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	subtitle_label = MenuUI.make_label("The horde got you", 18, MenuUI.DIM, s)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle_label)

	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", roundi(10.0 * s))
	column.add_child(stats)
	time_value = MenuUI.make_label("00:00", 24, MenuUI.TEXT, s)
	kills_value = MenuUI.make_label("0", 24, MenuUI.TEXT, s)
	level_value = MenuUI.make_label("LV 1", 24, MenuUI.TEXT, s)
	stats.add_child(MenuUI.make_chip(time_value, "survived", s))
	stats.add_child(MenuUI.make_chip(kills_value, "kills", s))
	stats.add_child(MenuUI.make_chip(level_value, "level", s, MenuUI.GOLD))
	for chip in stats.get_children():
		(chip as Control).custom_minimum_size.x = 112.0 * s

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 6.0 * s)
	column.add_child(gap)

	restart_button = Button.new()
	restart_button.text = "Try again"
	MenuUI.style_button(restart_button, s, true, 26)
	column.add_child(restart_button)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(12.0 * s))
	column.add_child(row)
	main_menu_button = Button.new()
	main_menu_button.text = "Main menu"
	quit_button = Button.new()
	quit_button.text = "Quit"
	for b in [main_menu_button, quit_button]:
		MenuUI.style_button(b, s, false, 17)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)


# ---------------------------------------------------------------- summary

func _apply_summary() -> void:
	var seconds: float = _pending.get("time", 0.0)
	var wave: int = _pending.get("wave", 0)
	time_value.text = _format_time(seconds)
	kills_value.text = str(_pending.get("kills", 0))
	level_value.text = "LV %d" % int(_pending.get("level", 1))
	subtitle_label.text = "The horde got you on wave %d" % wave if wave > 0 else "The horde got you"
	_save_records(seconds, wave)


func _format_time(seconds: float) -> String:
	var total := int(seconds)
	return "%02d:%02d" % [total / 60, total % 60]


func _save_records(seconds: float, wave: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load(records_path)   # fine if it doesn't exist yet
	cfg.set_value("best", "time", maxf(float(cfg.get_value("best", "time", 0.0)), seconds))
	cfg.set_value("best", "wave", maxi(int(cfg.get_value("best", "wave", 0)), wave))
	cfg.save(records_path)


# ---------------------------------------------------------------- knight + stars

func _play_death() -> void:
	if not is_instance_valid(knight):
		return
	knight.play("death")
	knight.animation_finished.connect(func() -> void: _stars_on = true, CONNECT_ONE_SHOT)


func _draw_stars() -> void:
	var rx := 74.0 * s
	var ry := 12.0 * s
	for i in 3:
		var a := _star_time * 2.6 + TAU * float(i) / 3.0
		var depth := 0.75 + 0.25 * sin(a)   # smaller on the "far" side of the orbit
		var c := Vector2(cos(a) * rx, sin(a) * ry)
		var r := 11.0 * s * depth
		var pts := PackedVector2Array()
		for k in 8:
			var ang := TAU * float(k) / 8.0 - PI / 2.0
			var rad := r if k % 2 == 0 else r * 0.42
			pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
		stars.draw_colored_polygon(pts, MenuUI.GOLD if i % 2 == 0 else MenuUI.GOLD_LIGHT)


# ---------------------------------------------------------------- buttons

func _on_restart() -> void:
	get_tree().change_scene_to_file(game_scene_path)


func _on_main_menu() -> void:
	get_tree().change_scene_to_file(main_menu_scene_path)
