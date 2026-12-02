extends CanvasLayer

const ICON_DIR := "res://hud_icons/"

const GOLD := Color("ffc928")
const PANEL_BG := Color(0.055, 0.063, 0.078, 0.85)
const PANEL_BORDER := Color("2c3240")
const TEXT := Color("e8ecf1")
const TEXT_DIM := Color("8b94a1")
const HP_RED := Color("e5484d")
const XP_BLUE := Color("3fb6ff")
const CLEAR_GREEN := Color("5ad45a")
const LOW_HP_RATIO: float = 0.3

var player: Node2D
var spawn_manager: Node
var s: float = 1.0

var root: Control
var hp_bar: HudBar
var xp_bar: HudBar
var level_badge: PanelContainer
var level_number: Label
var vignette: TextureRect
var wave_chip: Control
var wave_label: Label
var time_label: Label
var kills_label: Label
var status_label: Label
var banner_box: CenterContainer
var banner_title: Label
var boss_box: VBoxContainer
var boss_name_label: Label
var boss_hp_bar: HudBar
var stats_panel: StatsPanel

var _synced: bool = false
var _last_hp: int = -1
var _last_max_hp: int = -1
var _last_level: int = -1
var _last_xp: float = -1.0
var _last_wave: int = -1
var _last_wave_finished: bool = false
var _run_time: float = 0.0
var _last_seconds: int = -1
var _kills: int = 0
var _alive: int = 0
var _vignette_flash: float = 0.0
var _banner_tween: Tween
var _stats_tween: Tween
var _stats_visible: bool = false
var _active_boss: Node2D = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	s = clampf(get_viewport().get_visible_rect().size.y / 648.0, 0.5, 2.0)
	_build()
	get_tree().node_added.connect(_on_node_added)
	_find_nodes.call_deferred()


func _find_nodes() -> void:
	player = get_tree().get_first_node_in_group("Player")
	if player == null:
		push_warning("HUD: no node in group 'Player'")
		return
	for n in get_tree().current_scene.find_children("*", "Node2D", true, false):
		if "wave_number" in n:
			spawn_manager = n
			break
	wave_chip.visible = spawn_manager != null
	status_label.visible = spawn_manager != null
	_sync_health(true)
	_sync_xp(true)
	_sync_wave()
	stats_panel.refresh(player.get("gun"))
	_synced = true


func _process(delta: float) -> void:
	if not _synced or not is_instance_valid(player):
		return
	var dead: bool = player.get("has_died")
	if not get_tree().paused and not dead:
		_run_time += delta
	_sync_health(false)
	_sync_xp(false)
	_sync_wave()
	_sync_boss_bar()
	_update_time()
	_update_low_health(delta, dead)
	_set_stats_visible(Input.is_key_pressed(KEY_TAB))
	if _stats_visible and Engine.get_frames_drawn() % 12 == 0:
		stats_panel.refresh(player.get("gun"))


func _icon(file_name: String) -> Texture2D:
	var path := ICON_DIR + file_name + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _label(txt: String, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", int(size_px * s))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", int(4 * s))
	return l


func _panel_style(radius: float, border: Color = PANEL_BORDER, bg: Color = PANEL_BG) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(radius * s))
	sb.content_margin_left = 10 * s
	sb.content_margin_right = 12 * s
	sb.content_margin_top = 5 * s
	sb.content_margin_bottom = 5 * s
	return sb


func _build() -> void:
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_vignette()
	_build_top_left()
	_build_top_right()
	_build_banner()
	_build_boss_bar()
	_build_stats()
	_build_hint()


func _build_vignette() -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.78, 1.0])
	g.colors = PackedColorArray([Color(0.9, 0.05, 0.08, 0.0), Color(0.9, 0.05, 0.08, 0.0), Color(0.9, 0.05, 0.08, 0.85)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	vignette = TextureRect.new()
	vignette.texture = tex
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.modulate.a = 0.0
	root.add_child(vignette)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_top_left() -> void:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top"]:
		margin.add_theme_constant_override("margin_" + side, int(20 * s))
	root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(10 * s))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)

	level_badge = PanelContainer.new()
	level_badge.custom_minimum_size = Vector2(58, 58) * s
	level_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	level_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := _panel_style(16, GOLD, Color(0.07, 0.08, 0.1, 0.95))
	bs.set_border_width_all(int(3 * s))
	bs.shadow_color = Color(GOLD, 0.3)
	bs.shadow_size = int(6 * s)
	level_badge.add_theme_stylebox_override("panel", bs)
	level_badge.resized.connect(func() -> void: level_badge.pivot_offset = level_badge.size / 2.0)
	row.add_child(level_badge)

	var badge_box := VBoxContainer.new()
	badge_box.alignment = BoxContainer.ALIGNMENT_CENTER
	badge_box.add_theme_constant_override("separation", int(-4 * s))
	badge_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_badge.add_child(badge_box)
	var lv := _label("LV", 10, Color(GOLD, 0.85))
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_box.add_child(lv)
	level_number = _label("1", 26, Color.WHITE)
	level_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_box.add_child(level_number)

	var bars := VBoxContainer.new()
	bars.add_theme_constant_override("separation", int(6 * s))
	bars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bars)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", int(6 * s))
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.add_child(hp_row)
	var heart := TextureRect.new()
	heart.texture = _icon("heart")
	heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heart.custom_minimum_size = Vector2.ONE * 24.0 * s
	heart.modulate = HP_RED.lightened(0.15)
	heart.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_child(heart)

	hp_bar = HudBar.new()
	hp_bar.custom_minimum_size = Vector2(270, 28) * s
	hp_bar.corner = 8.0 * s
	hp_bar.inset = 3.0 * s
	hp_bar.font_size = int(14 * s)
	hp_bar.trail_color = Color("f4f1ea", 0.85)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.3, 0.6, 1.0])
	grad.colors = PackedColorArray([Color("e5484d"), Color("f0883e"), Color("e7c94a"), Color("5ad45a")])
	hp_bar.fill_gradient = grad
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_child(hp_bar)

	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 0)
	xp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.add_child(xp_row)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2((24 + 6) * s, 0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_row.add_child(spacer)
	xp_bar = HudBar.new()
	xp_bar.custom_minimum_size = Vector2(270, 16) * s
	xp_bar.corner = 6.0 * s
	xp_bar.inset = 2.5 * s
	xp_bar.font_size = int(10 * s)
	xp_bar.fill_color = XP_BLUE
	xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_row.add_child(xp_bar)


func _make_chip(parent: Control, icon_file: String, tint: Color, txt: String) -> Label:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", _panel_style(10))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(chip)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(7 * s))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)

	var icon := TextureRect.new()
	icon.texture = _icon(icon_file)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * 18.0 * s
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.modulate = tint
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)

	var label := _label(txt, 15, TEXT)
	row.add_child(label)
	return label


func _build_top_right() -> void:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["right", "top"]:
		margin.add_theme_constant_override("margin_" + side, int(20 * s))
	margin.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", int(6 * s))
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(col)

	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_END
	chips.add_theme_constant_override("separation", int(8 * s))
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(chips)

	wave_label = _make_chip(chips, "wave", Color("6ebeff"), "WAVE 1")
	wave_chip = wave_label.get_parent().get_parent()
	time_label = _make_chip(chips, "clock", Color("dce1e8"), "00:00")
	kills_label = _make_chip(chips, "skull", Color("dce1e8"), "0")

	status_label = _label("", 13, TEXT_DIM)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(status_label)


func _build_banner() -> void:
	banner_box = CenterContainer.new()
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_box.modulate.a = 0.0
	root.add_child(banner_box)
	banner_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner_box.offset_top = 110.0 * s
	banner_box.offset_bottom = 190.0 * s
	banner_title = _label("WAVE 1", 44, GOLD)
	banner_title.add_theme_constant_override("outline_size", int(10 * s))
	banner_box.add_child(banner_title)


func _build_boss_bar() -> void:
	boss_box = VBoxContainer.new()
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.add_theme_constant_override("separation", int(4 * s))
	boss_box.visible = false
	root.add_child(boss_box)

	boss_name_label = _label("BOSS", 15, Color("ff5c5c"))
	boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_box.add_child(boss_name_label)

	var center_bar := CenterContainer.new()
	center_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.add_child(center_bar)

	boss_hp_bar = HudBar.new()
	boss_hp_bar.custom_minimum_size = Vector2(360, 22) * s
	boss_hp_bar.corner = 7.0 * s
	boss_hp_bar.inset = 3.0 * s
	boss_hp_bar.font_size = int(12 * s)
	boss_hp_bar.trail_color = Color("ffd97d", 0.85)
	var bgrad := Gradient.new()
	bgrad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	bgrad.colors = PackedColorArray([Color("9e1b24"), Color("d9383a"), Color("ff5c5c")])
	boss_hp_bar.fill_gradient = bgrad
	boss_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_bar.add_child(boss_hp_bar)

	boss_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	boss_box.offset_top = 64.0 * s


func _build_stats() -> void:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", int(20 * s))
	margin.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	stats_panel = StatsPanel.new()
	stats_panel.setup(s)
	stats_panel.modulate.a = 0.0
	stats_panel.visible = false
	margin.add_child(stats_panel)


func _build_hint() -> void:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", int(20 * s))
	margin.add_theme_constant_override("margin_bottom", int(14 * s))
	margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	var hint := _label("Hold TAB for stats", 12, Color(TEXT_DIM, 0.7))
	margin.add_child(hint)


func _sync_health(instant: bool) -> void:
	var hp: int = maxi(0, player.player_current_health)
	var max_hp: int = player.player_max_health
	if hp == _last_hp and max_hp == _last_max_hp:
		return
	hp_bar.ticks = clampi(int(max_hp / 25.0), 0, 20)
	hp_bar.text = "%d / %d" % [hp, max_hp]
	hp_bar.set_ratio(float(hp) / maxf(max_hp, 1.0), instant)
	if not instant and hp < _last_hp:
		hp_bar.flash()
		hp_bar.shake(4.0 * s)
		_vignette_flash = 1.0
	_last_hp = hp
	_last_max_hp = max_hp


func _sync_xp(instant: bool) -> void:
	var xp: float = player.current_xp
	var need: float = maxf(player.xp_to_next_level, 1.0)
	var level: int = player.player_current_level
	if xp == _last_xp and level == _last_level:
		return
	xp_bar.text = "%d / %d" % [floori(xp), ceili(need)]
	if not instant and level != _last_level:
		level_number.text = str(level)
		xp_bar.wrap_to(xp / need)
		_pop(level_badge, 1.4)
	else:
		level_number.text = str(level)
		xp_bar.set_ratio(xp / need, instant)
	_last_xp = xp
	_last_level = level


func _sync_wave() -> void:
	if spawn_manager == null:
		return
	var wave: int = spawn_manager.wave_number
	var finished: bool = spawn_manager.wave_finished
	if wave != _last_wave:
		var is_boss_wave := false
		if "boss_wave_interval" in spawn_manager:
			var interval: int = int(spawn_manager.get("boss_wave_interval"))
			if interval > 0 and wave > 0 and wave % interval == 0:
				is_boss_wave = true

		wave_label.text = ("BOSS %d" if is_boss_wave else "WAVE %d") % wave
		if is_boss_wave:
			_show_banner("BOSS WAVE %d" % wave, Color("ff4d4d"))
		else:
			_show_banner("WAVE %d" % wave, GOLD)
		_pop(wave_chip, 1.2)
		_last_wave = wave
	if finished != _last_wave_finished:
		if finished:
			_show_banner("WAVE CLEARED", CLEAR_GREEN)
		_last_wave_finished = finished
	if finished:
		var timer: Timer = spawn_manager.get("intermission_timer")
		var left: int = ceili(timer.time_left) if timer != null else 0
		status_label.text = "Next wave in %d" % left
		status_label.add_theme_color_override("font_color", CLEAR_GREEN)
	else:
		status_label.text = "%d enem%s" % [_alive, "y" if _alive == 1 else "ies"]
		status_label.add_theme_color_override("font_color", TEXT_DIM)


func _sync_boss_bar() -> void:
	if not is_instance_valid(_active_boss) or _active_boss.get("has_died") == true or not _active_boss.is_inside_tree():
		_active_boss = null
		for b in get_tree().get_nodes_in_group("boss"):
			if is_instance_valid(b) and b.get("has_died") != true and b.is_inside_tree():
				_active_boss = b as Node2D
				break

	if _active_boss == null:
		boss_box.visible = false
		return

	var data: Resource = _active_boss.get("enemy_data")
	var max_hp: float = maxf(float(data.get("enemy_max_health")) if data != null else 100.0, 1.0)
	var cur_hp: float = maxf(float(_active_boss.get("enemy_current_health")), 0.0)
	var boss_title: String = String(data.get("enemy_name")) if data != null else "BOSS"

	if not boss_box.visible:
		boss_name_label.text = boss_title
		boss_hp_bar.text = "%d / %d" % [ceili(cur_hp), roundi(max_hp)]
		boss_hp_bar.set_ratio(cur_hp / max_hp, true)
		boss_box.visible = true
	else:
		boss_name_label.text = boss_title
		boss_hp_bar.text = "%d / %d" % [ceili(cur_hp), roundi(max_hp)]
		boss_hp_bar.set_ratio(cur_hp / max_hp, false)


func _update_time() -> void:
	var seconds := int(_run_time)
	if seconds == _last_seconds:
		return
	_last_seconds = seconds
	time_label.text = "%02d:%02d" % [seconds / 60, seconds % 60]


func _on_node_added(node: Node) -> void:
	if node == player or not node.has_signal("died"):
		return
	_alive += 1
	node.connect("died", _on_enemy_died, CONNECT_ONE_SHOT)


func _on_enemy_died(_power_cost: float) -> void:
	_alive = maxi(0, _alive - 1)
	_kills += 1
	kills_label.text = str(_kills)
	_pop(kills_label.get_parent().get_parent(), 1.15)


func _update_low_health(delta: float, dead: bool) -> void:
	var ratio: float = float(maxi(0, player.player_current_health)) / maxf(player.player_max_health, 1.0)
	var low := 0.0
	if ratio < LOW_HP_RATIO and not dead:
		low = (LOW_HP_RATIO - ratio) / LOW_HP_RATIO
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * (4.0 + 5.0 * low))
	_vignette_flash = maxf(0.0, _vignette_flash - delta * 2.5)
	vignette.modulate.a = clampf(maxf(low * (0.2 + 0.5 * pulse), _vignette_flash * 0.5), 0.0, 1.0)
	hp_bar.border_color = Color("2c3240").lerp(HP_RED, low * pulse)


func _pop(control: Control, amount: float) -> void:
	control.pivot_offset = control.size / 2.0
	var t := control.create_tween()
	t.tween_property(control, "scale", Vector2.ONE * amount, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(control, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_banner(text: String, color: Color) -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	banner_title.text = text
	banner_title.add_theme_color_override("font_color", color)
	banner_box.offset_top = 125.0 * s
	banner_box.modulate.a = 0.0
	_banner_tween = create_tween().set_parallel(true)
	_banner_tween.tween_property(banner_box, "modulate:a", 1.0, 0.25)
	_banner_tween.tween_property(banner_box, "offset_top", 110.0 * s, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.chain().tween_interval(1.4)
	_banner_tween.chain().tween_property(banner_box, "modulate:a", 0.0, 0.5)


func _set_stats_visible(show_it: bool) -> void:
	if show_it == _stats_visible:
		return
	_stats_visible = show_it
	if _stats_tween != null and _stats_tween.is_valid():
		_stats_tween.kill()
	_stats_tween = create_tween()
	if show_it:
		stats_panel.refresh(player.get("gun"))
		stats_panel.visible = true
		_stats_tween.tween_property(stats_panel, "modulate:a", 1.0, 0.12)
	else:
		_stats_tween.tween_property(stats_panel, "modulate:a", 0.0, 0.12)
		_stats_tween.tween_callback(func() -> void: stats_panel.visible = false)
