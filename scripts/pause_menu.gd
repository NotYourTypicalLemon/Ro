extends CanvasLayer
class_name PauseMenu
# Pause menu: press Esc (or P) during a run. Styled with MenuUI so it matches the main menu
# and game over screens. It only opens when nothing else has paused the tree (level-up
# screen, player death) and only unpauses the tree itself if it was the one that paused it.

@export_file("*.tscn") var main_menu_scene_path: String = "res://main_menu.tscn"

var s: float = 1.0
var is_open: bool = false

var root: Control
var resume_button: Button
var restart_button: Button
var main_menu_button: Button
var quit_button: Button
var volume_slider: HSlider
var fullscreen_check: CheckButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20   # above the HUD (5) and the upgrade screen (10)
	s = MenuUI.ui_scale(get_viewport())
	print("PauseMenu ready - press Esc or P to pause")
	_build()
	root.hide()

	resume_button.pressed.connect(close)
	restart_button.pressed.connect(_on_restart)
	main_menu_button.pressed.connect(_on_main_menu)
	quit_button.pressed.connect(func() -> void: get_tree().quit())


func _input(event: InputEvent) -> void:
	var pressed_p: bool = false
	var key_event := event as InputEventKey
	if key_event != null:
		pressed_p = key_event.pressed and not key_event.echo and key_event.physical_keycode == KEY_P
	if not (event.is_action_pressed("ui_cancel") or pressed_p):
		return
	get_viewport().set_input_as_handled()
	if is_open:
		close()
	elif _can_open():
		open()


func open() -> void:
	if is_open:
		return
	is_open = true
	get_tree().paused = true
	root.show()
	resume_button.grab_focus()


func close() -> void:
	if not is_open:
		return
	is_open = false
	root.hide()
	get_tree().paused = false


func _can_open() -> bool:
	if get_tree().paused:
		return false   # level-up screen or death already paused the game
	var player := get_tree().get_first_node_in_group("Player")
	if player != null and player.get("has_died"):
		return false
	return true


# ---------------------------------------------------------------- build

func _build() -> void:
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_STOP   # block clicks reaching the game
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.047, 0.03, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440.0 * s, 0.0)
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

	var title := MenuUI.make_label("Paused", 46, MenuUI.GOLD, s, 10)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var subtitle := MenuUI.make_label("Take a breather, knight", 18, MenuUI.DIM, s)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 6.0 * s)
	column.add_child(gap)

	resume_button = _add_button(column, "Resume", true, 26)

	# Quick settings, same behaviour as the main menu's settings popup
	column.add_child(MenuUI.make_label("Master volume", 15, MenuUI.DIM, s))
	volume_slider = HSlider.new()
	volume_slider.min_value = -40.0
	volume_slider.max_value = 0.0
	volume_slider.step = 1.0
	volume_slider.value = AudioServer.get_bus_volume_db(0)
	volume_slider.focus_mode = Control.FOCUS_ALL
	volume_slider.value_changed.connect(func(db: float) -> void:
		AudioServer.set_bus_volume_db(0, db)
		AudioServer.set_bus_mute(0, db <= -40.0))
	column.add_child(volume_slider)

	fullscreen_check = CheckButton.new()
	fullscreen_check.text = "Fullscreen"
	fullscreen_check.add_theme_font_size_override("font_size", roundi(16.0 * s))
	fullscreen_check.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen_check.toggled.connect(func(on: bool) -> void:
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED))
	column.add_child(fullscreen_check)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(12.0 * s))
	column.add_child(row)
	restart_button = _add_button(row, "Restart", false, 17)
	main_menu_button = _add_button(row, "Main menu", false, 17)
	quit_button = _add_button(column, "Quit", false, 17)
	restart_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_menu_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var hint := MenuUI.make_label("Esc or P to resume", 13, MenuUI.DIM, s)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)


func _add_button(parent: Node, text: String, primary: bool, font_px: int) -> Button:
	var b := Button.new()
	b.text = text
	MenuUI.style_button(b, s, primary, font_px)
	parent.add_child(b)
	return b


# ---------------------------------------------------------------- buttons

func _on_restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(main_menu_scene_path)
