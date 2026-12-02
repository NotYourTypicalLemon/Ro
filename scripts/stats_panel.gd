class_name StatsPanel
extends PanelContainer
# The "hold TAB" panel: shows the gun's current stats, so the player can see what their
# upgrades actually did. Rows for elements you don't have yet stay hidden.

const ICON_DIR := "res://upgrade_icons/"
const TEXT := Color("e8ecf1")
const TEXT_DIM := Color("8b94a1")
const GOLD := Color("ffc928")

# key, label, icon file, colour of the value
const ROWS := [
	["damage", "Damage", "damage", Color("e8ecf1")],
	["fire_rate", "Fire rate", "fire_rate", Color("e8ecf1")],
	["crit_chance", "Crit chance", "crit_chance", Color("ffd23f")],
	["crit_damage", "Crit damage", "crit_damage", Color("ffd23f")],
	["multishot", "Multishot", "multishot_chance", Color("e8ecf1")],
	["pierce", "Pierce", "piercing", Color("e8ecf1")],
	["bullet_speed", "Bullet speed", "bullet_speed", Color("e8ecf1")],
	["spread", "Spread", "spread", Color("e8ecf1")],
	["fire", "Ignite chance", "fire", Color("ff7a1a")],
	["ice", "Slow chance", "ice", Color("7fd8ff")],
	["lightning", "Shock chance", "lightning", Color("ffe94d")],
]

var _rows: Dictionary = {}   # key -> [row Control, value Label]


func setup(s: float) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.063, 0.078, 0.9)
	style.border_color = Color("2c3240")
	style.set_border_width_all(2)
	style.set_corner_radius_all(int(12 * s))
	style.content_margin_left = 14 * s
	style.content_margin_right = 14 * s
	style.content_margin_top = 10 * s
	style.content_margin_bottom = 12 * s
	add_theme_stylebox_override("panel", style)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", int(6 * s))
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vbox)

	var title := _label("STATS", int(13 * s), GOLD)
	vbox.add_child(title)
	var line := ColorRect.new()
	line.color = Color(GOLD, 0.45)
	line.custom_minimum_size = Vector2(0, maxf(1.0, 2.0 * s))
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(line)

	for def in ROWS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", int(8 * s))
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(row)

		var icon_path: String = ICON_DIR + String(def[2]) + ".png"
		var icon := TextureRect.new()
		if ResourceLoader.exists(icon_path):
			icon.texture = load(icon_path) as Texture2D
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2.ONE * 18.0 * s
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.modulate = def[3]
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)

		var name_label := _label(String(def[1]), int(14 * s), TEXT_DIM)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)

		var value_label := _label("-", int(14 * s), def[3])
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_label.custom_minimum_size.x = 70.0 * s
		row.add_child(value_label)

		_rows[def[0]] = [row, value_label]


func _label(txt: String, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# `gun` is the player's gun.gd node (anything with the current_* variables works)
func refresh(gun: Object) -> void:
	if gun == null:
		return
	var fire_rate: float = gun.get("current_fire_rate")
	var crit_chance: float = gun.get("current_crit_chance")
	var multishot_chance: float = gun.get("current_multishot_chance")

	_put("damage", "%d" % int(gun.get("current_damage")))
	_put("fire_rate", "%.1f / s" % (1.0 / maxf(fire_rate, 0.01)))
	var crit_text := "%d%%" % roundi(crit_chance)
	if crit_chance >= 100.0:
		crit_text += "  T%d" % mini(int(crit_chance / 100.0), 3)   # crit tier, like Warframe
	_put("crit_chance", crit_text)
	_put("crit_damage", "x%.2f" % float(gun.get("current_crit_multiplier")))
	_put("multishot", "%d%%  x%d" % [roundi(multishot_chance), int(gun.get("current_multishot_multiplier"))])
	_put("pierce", "%d" % int(gun.get("current_max_piercing_count")))
	_put("bullet_speed", "%d" % roundi(float(gun.get("current_bullet_speed"))))
	_put("spread", "%.1f°" % float(gun.get("current_bullet_spread")))
	_set_optional("fire", float(gun.get("current_fire_chance")))
	_set_optional("ice", float(gun.get("current_ice_chance")))
	_set_optional("lightning", float(gun.get("current_lightning_chance")))


func _put(key: String, value: String) -> void:
	(_rows[key][1] as Label).text = value


# Element rows only show once you actually have that element
func _set_optional(key: String, chance: float) -> void:
	(_rows[key][0] as Control).visible = chance > 0.0
	_put(key, "%d%%" % roundi(chance))
