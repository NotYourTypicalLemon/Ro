extends Control
class_name MainMenu
# Main menu: the knight idles on the grass. Hover (or keyboard-focus) Play and he runs on the
# spot while the grass scrolls. Press Play and he runs off screen into the game.

signal upgrades_requested

@export_file("*.tscn") var game_scene_path: String
@export var save_file_path: String = "user://savegame.save"
## Best wave / best time are written here by game_over.gd
@export var records_path: String = "user://records.cfg"
@export var game_title: String = "Knight\nHorde"
@export var tagline: String = "Hold the line!"

const IDLE_LINE := "Ready when you are!"
const RUN_LINE := "Let's go!"
const SCROLL_SPEED: float = 150.0      # grass speed while running, px/s at UI scale 1
const KNIGHT_BASE_SCALE: float = 11.0  # pixel-art scale of the knight at UI scale 1

var s: float = 1.0
var grass: GrassField
var knight: AnimatedSprite2D
var shadow: Polygon2D
var bubble: PanelContainer
var bubble_label: Label
var bubble_tail: Polygon2D
var title_label: Label
var play_button: Button
var continue_button: Button
var upgrades_button: Button
var settings_button: Button
var quit_button: Button
var settings_popup: AcceptDialog

var _running: bool = false
var _leaving: bool = false
var _stage_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	get_tree().paused = false
	s = MenuUI.ui_scale(get_viewport())

	_build_grass()
	_build_menu_column()
	_build_records()
	_build_stage()
	_build_hint()
	_build_settings()

	play_button.pressed.connect(_start_run)
	continue_button.pressed.connect(_start_run)
	upgrades_button.pressed.connect(func() -> void: upgrades_requested.emit())
	settings_button.pressed.connect(func() -> void: settings_popup.popup_centered())
	quit_button.pressed.connect(func() -> void: get_tree().quit())

	resized.connect(_layout_stage)
	_layout_stage.call_deferred()

	play_button.grab_focus()
	# Connected after the first grab, so the knight starts out idle
	play_button.focus_entered.connect(_set_running.bind(true))
	play_button.focus_exited.connect(_set_running.bind(false))
	play_button.mouse_entered.connect(_set_running.bind(true))
	play_button.mouse_exited.connect(_set_running.bind(false))


func _process(delta: float) -> void:
	if _running:
		grass.scroll += SCROLL_SPEED * s * delta


# Enter starts a run even when no button has focus (a focused button handles Enter itself)
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and not _leaving:
		_start_run()


# ---------------------------------------------------------------- build

func _build_grass() -> void:
	grass = GrassField.new()
	grass.unit = maxf(1.0, 1.5 * s)
	add_child(grass)
	grass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_menu_column() -> void:
	var margin := MarginContainer.new()
	margin.custom_minimum_size = Vector2(420.0 * s, 0.0)
	margin.add_theme_constant_override("margin_left", roundi(44.0 * s))
	margin.add_theme_constant_override("margin_right", roundi(24.0 * s))
	margin.add_theme_constant_override("margin_top", roundi(30.0 * s))
	margin.add_theme_constant_override("margin_bottom", roundi(50.0 * s))
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE, Control.PRESET_MODE_MINSIZE)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", roundi(12.0 * s))
	margin.add_child(column)

	title_label = MenuUI.make_label(game_title, 80, MenuUI.GOLD, s, 14)
	title_label.add_theme_constant_override("line_spacing", -roundi(16.0 * s))
	title_label.rotation_degrees = -3.0
	title_label.resized.connect(func() -> void:
		title_label.pivot_offset = Vector2(0.0, title_label.size.y * 0.5))
	column.add_child(title_label)

	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.add_theme_stylebox_override("panel", MenuUI.panel_style(s, MenuUI.LINE, 100.0, 14.0, 3.0))
	pill.add_child(MenuUI.make_label(tagline, 17, MenuUI.TEXT, s))
	column.add_child(pill)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 18.0 * s)
	column.add_child(spacer)

	play_button = _add_button(column, "Play", true, 28)
	continue_button = _add_button(column, "Continue", false, 19)
	continue_button.disabled = not FileAccess.file_exists(save_file_path)
	if continue_button.disabled:
		continue_button.text = "Continue  (no save yet)"
	upgrades_button = _add_button(column, "Upgrades", false, 19)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(12.0 * s))
	column.add_child(row)
	settings_button = _add_button(row, "Settings", false, 17)
	quit_button = _add_button(row, "Quit", false, 17)
	settings_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _add_button(parent: Node, text: String, primary: bool, font_px: int) -> Button:
	var b := Button.new()
	b.text = text
	MenuUI.style_button(b, s, primary, font_px)
	parent.add_child(b)
	return b


# Best wave / best time chips (top right). Hidden until a run has been recorded.
func _build_records() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(records_path) != OK:
		return
	var best_wave := int(cfg.get_value("best", "wave", 0))
	var best_time := float(cfg.get_value("best", "time", 0.0))
	if best_wave <= 0 and best_time <= 0.0:
		return

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", roundi(20.0 * s))
	margin.add_theme_constant_override("margin_right", roundi(20.0 * s))
	margin.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(8.0 * s))
	margin.add_child(row)
	if best_wave > 0:
		row.add_child(MenuUI.make_chip(MenuUI.make_label(str(best_wave), 20, MenuUI.TEXT, s), "best wave", s))
	if best_time > 0.0:
		var total := int(best_time)
		var txt := "%02d:%02d" % [total / 60, total % 60]
		row.add_child(MenuUI.make_chip(MenuUI.make_label(txt, 20, MenuUI.TEXT, s), "best time", s))


func _build_stage() -> void:
	var px := MenuUI.pixel_scale(s, KNIGHT_BASE_SCALE)

	shadow = Polygon2D.new()
	shadow.color = Color(0.0, 0.0, 0.0, 0.25)
	shadow.polygon = _ellipse(8.0 * px, 1.6 * px)
	add_child(shadow)

	knight = MenuUI.make_knight(px)
	add_child(knight)
	knight.play("idle")

	bubble = PanelContainer.new()
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_theme_stylebox_override("panel", MenuUI.panel_style(s, MenuUI.LINE, 14.0, 14.0, 8.0))
	bubble_label = MenuUI.make_label(IDLE_LINE, 16, MenuUI.TEXT, s)
	bubble.add_child(bubble_label)
	add_child(bubble)

	bubble_tail = Polygon2D.new()
	bubble_tail.color = MenuUI.PANEL
	bubble_tail.polygon = PackedVector2Array([Vector2.ZERO, Vector2(16.0, 0.0) * s, Vector2(2.0, 13.0) * s])
	bubble.add_child(bubble_tail)


func _build_hint() -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", roundi(32.0 * s))
	margin.add_theme_constant_override("margin_bottom", roundi(14.0 * s))
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	var hint := MenuUI.make_label("Press Enter to play", 14, Color(MenuUI.INK, 0.75), s)
	margin.add_child(hint)


func _build_settings() -> void:
	settings_popup = AcceptDialog.new()
	settings_popup.title = "Settings"
	settings_popup.ok_button_text = "Close"
	add_child(settings_popup)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(330.0, 100.0)
	box.add_theme_constant_override("separation", 10)
	settings_popup.add_child(box)

	box.add_child(Label.new())
	(box.get_child(0) as Label).text = "Master volume"
	var volume := HSlider.new()
	volume.min_value = -40.0
	volume.max_value = 0.0
	volume.step = 1.0
	volume.value = AudioServer.get_bus_volume_db(0)
	volume.value_changed.connect(func(db: float) -> void:
		AudioServer.set_bus_volume_db(0, db)
		AudioServer.set_bus_mute(0, db <= -40.0))
	box.add_child(volume)

	var fullscreen := CheckButton.new()
	fullscreen.text = "Fullscreen"
	fullscreen.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen.toggled.connect(func(on: bool) -> void:
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED))
	box.add_child(fullscreen)


# ---------------------------------------------------------------- stage

func _ellipse(rx: float, ry: float, points: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points:
		var a := TAU * float(i) / float(points)
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _layout_stage() -> void:
	if knight == null or _leaving:
		return
	var px := knight.scale.x
	_stage_pos = Vector2(size.x * 0.68, size.y * 0.56)
	knight.position = _stage_pos
	shadow.position = _stage_pos + Vector2(0.0, 8.7 * px)

	var bubble_h := bubble.get_combined_minimum_size().y
	bubble.position = _stage_pos + Vector2(px * 0.5, -px * 9.5 - bubble_h - 16.0 * s)
	bubble_tail.position = Vector2(20.0 * s, bubble_h - 1.0 * s)


func _set_running(on: bool) -> void:
	if _leaving or _running == on:
		return
	_running = on
	knight.play("run" if on else "idle")
	bubble_label.text = RUN_LINE if on else IDLE_LINE
	bubble.size = Vector2.ZERO   # shrink back to fit the new text


# ---------------------------------------------------------------- start

func _start_run() -> void:
	if _leaving:
		return
	if game_scene_path.is_empty():
		push_warning("MainMenu: assign the gameplay scene to 'Game Scene Path' in the Inspector.")
		return

	_leaving = true
	_running = true
	knight.play("run")
	bubble_label.text = RUN_LINE
	bubble.size = Vector2.ZERO

	for b: Button in [play_button, continue_button, upgrades_button, settings_button, quit_button]:
		b.disabled = true

	var exit_x := size.x + 160.0 * s
	var tween := create_tween().set_parallel(true)

	tween.tween_property(knight, "position:x", exit_x, 0.8)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	tween.tween_property(shadow, "position:x", exit_x, 0.8)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	tween.tween_property(bubble, "modulate:a", 0.0, 0.2)

	# Start the split transition immediately.
	call_deferred("_load_game")


func _load_game() -> void:
	var tree := get_tree()
	var viewport_size := get_viewport().get_visible_rect().size
	var half_height := viewport_size.y * 0.5

	# Create an overlay that survives the scene change.
	var transition_layer := CanvasLayer.new()
	transition_layer.layer = 100
	tree.root.add_child(transition_layer)

	# Top half.
	var top_panel := ColorRect.new()
	top_panel.color = MenuUI.DROP
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_panel.position = Vector2(0.0, -half_height)
	top_panel.size = Vector2(viewport_size.x, half_height)
	transition_layer.add_child(top_panel)

	# Bottom half.
	var bottom_panel := ColorRect.new()
	bottom_panel.color = MenuUI.DROP
	bottom_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_panel.position = Vector2(0.0, viewport_size.y)
	bottom_panel.size = Vector2(viewport_size.x, half_height)
	transition_layer.add_child(bottom_panel)

	# Close: both halves slide towards the centre.
	var close_tween := transition_layer.create_tween().set_parallel(true)

	close_tween.tween_property(
		top_panel, "position:y", 0.0, 0.8
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

	close_tween.tween_property(
		bottom_panel, "position:y", half_height, 0.8
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

	await close_tween.finished

	# Open: reveal the newly loaded game scene.
	var open_transition := func() -> void:
		var open_tween := transition_layer.create_tween().set_parallel(true)

		open_tween.tween_property(
			top_panel, "position:y", -half_height, 0.42
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

		open_tween.tween_property(
			bottom_panel, "position:y", viewport_size.y, 0.42
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

		open_tween.finished.connect(transition_layer.queue_free)

	# Wait until the new scene is ready before opening the panels.
	tree.scene_changed.connect(open_transition, CONNECT_ONE_SHOT)

	var err := tree.change_scene_to_file(game_scene_path)

	if err != OK:
		tree.scene_changed.disconnect(open_transition)
		transition_layer.queue_free()
		push_warning("MainMenu: could not load the game scene (error %d)" % err)
		_leaving = false
