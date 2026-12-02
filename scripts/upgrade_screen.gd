extends CanvasLayer

const CHOICES_PER_LEVEL: int = 3
const ICON_DIR := "res://upgrade_icons/"

const RARITY_BASE_CHANCE := [0.0, 15.0, 4.0, 1.0]
const RARITY_CHANCE_PER_LEVEL := [0.0, 1.5, 0.8, 0.4]
const RARITY_MAX_CHANCE := [0.0, 60.0, 35.0, 15.0]

@export var upgrade_pool: Array[UpgradeData] = []

@onready var dim: ColorRect = $Dim
@onready var center: CenterContainer = $Center
@onready var title_label: Label = $Center/VBox/TitleLabel
@onready var cards: HBoxContainer = $Center/VBox/Cards

var subtitle_label: Label
var hint_label: Label
var player: Node2D = null
var pending_level_ups: int = 0
var is_open: bool = false


class Offer:
	var upgrade: UpgradeData
	var tier: int

	func _init(p_upgrade: UpgradeData, p_tier: int) -> void:
		upgrade = p_upgrade
		tier = p_tier


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

	var vbox: VBoxContainer = $Center/VBox
	subtitle_label = Label.new()
	vbox.add_child(subtitle_label)
	vbox.move_child(subtitle_label, title_label.get_index() + 1)
	hint_label = Label.new()
	vbox.add_child(hint_label)

	player = get_tree().get_first_node_in_group("Player")
	if player == null:
		push_warning("UpgradeScreen: no node in group 'Player'")
		return
	player.leveled_up.connect(_on_player_leveled_up)


func _on_player_leveled_up(levels_gained: int) -> void:
	pending_level_ups += levels_gained
	if not is_open:
		_open_next()


func _open_next() -> void:
	if pending_level_ups <= 0:
		_close()
		return

	pending_level_ups -= 1
	is_open = true
	get_tree().paused = true
	show()

	var level: int = player.player_current_level - pending_level_ups
	var s := _ui_scale()

	_style_header(level, s)
	_fade_in()

	for child in cards.get_children():
		cards.remove_child(child)
		child.queue_free()

	cards.add_theme_constant_override("separation", int(18 * s))
	var offers := _roll_offers(level)
	for i in offers.size():
		var card := UpgradeCard.new()
		card.setup(offers[i].upgrade, offers[i].tier, s)
		card.chosen.connect(_on_card_picked)
		cards.add_child(card)
		card.appear(0.07 * i, i == 0)


func _close() -> void:
	is_open = false
	hide()
	get_tree().paused = false


func _on_card_picked(upgrade: UpgradeData, tier: int) -> void:
	var special: int = int(upgrade.get("special_effect")) if upgrade.get("special_effect") != null else 0

	if special != 0:
		var effects_node: UpgradeEffects = null

		for child in player.get_children():
			if child is UpgradeEffects:
				effects_node = child as UpgradeEffects
				break

		if effects_node != null:
			effects_node.apply_special_upgrade(upgrade, tier)

	else:
		var target_type: int = int(upgrade.get("target")) if upgrade.get("target") != null else 0

		if target_type == UpgradeData.Target.PLAYER:
			if player.has_method("apply_upgrade"):
				player.apply_upgrade(upgrade, tier)

		else:
			# Apply the upgrade to EVERY weapon.
			var weapons: Array = player.get("weapon_slots")

			if weapons.is_empty():
				# Fallback if weapon slots haven't been initialized.
				if player.get("gun") != null:
					player.gun.apply_upgrade(upgrade, tier)
			else:
				for weapon in weapons:
					if is_instance_valid(weapon):
						weapon.apply_upgrade(upgrade, tier)

	print("Picked upgrade: ", upgrade.title, " (", UpgradeData.RARITY_NAMES[tier], ")")

	_open_next()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var index: int = event.keycode - KEY_1
		if index >= 0 and index < cards.get_child_count():
			var card := cards.get_child(index) as UpgradeCard
			if card != null and not card.disabled:
				get_viewport().set_input_as_handled()
				card.pressed.emit()


func _ui_scale() -> float:
	var vp := get_viewport().get_visible_rect().size
	var card_width := clampf(minf(vp.x * 0.2, vp.y * 0.36), 90.0, 220.0)
	return card_width / UpgradeCard.BASE_WIDTH


func _style_header(level: int, s: float) -> void:
	title_label.text = "LEVEL UP!"
	title_label.add_theme_font_size_override("font_size", int(40 * s))
	title_label.add_theme_color_override("font_color", UpgradeData.RARITY_COLORS[UpgradeData.Rarity.UNIQUE])
	title_label.add_theme_color_override("font_outline_color", Color.BLACK)
	title_label.add_theme_constant_override("outline_size", int(8 * s))

	subtitle_label.text = "Level %d  -  choose an upgrade" % level
	if pending_level_ups > 0:
		subtitle_label.text += "   (+%d more)" % pending_level_ups
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.add_theme_font_size_override("font_size", int(16 * s))
	subtitle_label.add_theme_color_override("font_color", Color("c5cbd3"))

	hint_label.text = "Click a card or press 1 / 2 / 3"
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.add_theme_font_size_override("font_size", int(12 * s))
	hint_label.add_theme_color_override("font_color", Color("7d8590"))

	$Center/VBox.add_theme_constant_override("separation", int(14 * s))


func _fade_in() -> void:
	dim.modulate.a = 0.0
	center.modulate.a = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(dim, "modulate:a", 1.0, 0.2)
	t.tween_property(center, "modulate:a", 1.0, 0.15)


func _roll_offers(level: int) -> Array[Offer]:
	var candidates := _build_candidates()
	var offers: Array[Offer] = []
	for i in CHOICES_PER_LEVEL:
		var offer := _pick_offer(candidates, _roll_rarity(level))
		if offer == null:
			break
		candidates.erase(offer.upgrade)
		offers.append(offer)
	return offers


func _build_candidates() -> Array[UpgradeData]:
	var list := _valid_upgrades(upgrade_pool)
	if list.size() < CHOICES_PER_LEVEL:
		var titles: Array[String] = []
		for u in list:
			titles.append(u.title)
		for u in _valid_upgrades(_default_pool()):
			if not titles.has(u.title):
				list.append(u)
	return list


func _valid_upgrades(source: Array[UpgradeData]) -> Array[UpgradeData]:
	var valid: Array[UpgradeData] = []
	for u in source:
		if u != null and not u.tier_values.is_empty():
			valid.append(u)
	return valid


func _roll_rarity(level: int) -> int:
	for tier in range(RARITY_BASE_CHANCE.size() - 1, 0, -1):
		var chance := minf(RARITY_BASE_CHANCE[tier] + RARITY_CHANCE_PER_LEVEL[tier] * (level - 1), RARITY_MAX_CHANCE[tier])
		if randf() * 100.0 < chance:
			return tier
	return UpgradeData.Rarity.COMMON


func _pick_offer(candidates: Array[UpgradeData], tier: int) -> Offer:
	for t in range(tier, -1, -1):
		var options: Array[UpgradeData] = []
		for u in candidates:
			if u.has_tier(t):
				options.append(u)
		if not options.is_empty():
			return Offer.new(options.pick_random(), t)
	if not candidates.is_empty():
		var u: UpgradeData = candidates.pick_random()
		return Offer.new(u, u.first_tier)
	return null


func _icon(file_name: String) -> Texture2D:
	var path := ICON_DIR + file_name + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _default_pool() -> Array[UpgradeData]:
	var list: Array[UpgradeData] = [
		UpgradeData.make("Heavy Rounds", "+{v}% damage", _icon("damage"),
			UpgradeData.Stat.DAMAGE, UpgradeData.Mode.MULTIPLY, [1.10, 1.20, 1.35, 1.60]),
		UpgradeData.make("Rapid Fire", "+{v}% fire rate", _icon("fire_rate"),
			UpgradeData.Stat.FIRE_RATE, UpgradeData.Mode.MULTIPLY, [0.91, 0.83, 0.74, 0.625]),
		UpgradeData.make("Sharpshooter", "+{v}% crit chance", _icon("crit_chance"),
			UpgradeData.Stat.CRIT_CHANCE, UpgradeData.Mode.ADD, [5.0, 10.0, 20.0, 40.0]),
		UpgradeData.make("Brutal Crits", "+{v}x crit damage", _icon("crit_damage"),
			UpgradeData.Stat.CRIT_MULTIPLIER, UpgradeData.Mode.ADD, [0.2, 0.4, 0.7, 1.2]),
		UpgradeData.make("Lucky Shots", "+{v}% multishot chance", _icon("multishot_chance"),
			UpgradeData.Stat.MULTISHOT_CHANCE, UpgradeData.Mode.ADD, [10.0, 20.0, 35.0, 60.0]),
		UpgradeData.make("Double Barrel", "+{v} extra bullet when multishot triggers", _icon("multishot_count"),
			UpgradeData.Stat.MULTISHOT_COUNT, UpgradeData.Mode.ADD, [1.0, 2.0], UpgradeData.Rarity.SUPER_RARE),
		UpgradeData.make("Steady Hands", "-{v}% bullet spread", _icon("spread"),
			UpgradeData.Stat.SPREAD, UpgradeData.Mode.MULTIPLY, [0.90, 0.80, 0.65, 0.45]),
		UpgradeData.make("Piercing Rounds", "+{v} pierce", _icon("piercing"),
			UpgradeData.Stat.PIERCING, UpgradeData.Mode.ADD, [1.0, 2.0, 3.0], UpgradeData.Rarity.RARE),
		UpgradeData.make("Velocity", "+{v}% bullet speed", _icon("bullet_speed"),
			UpgradeData.Stat.BULLET_SPEED, UpgradeData.Mode.MULTIPLY, [1.10, 1.20, 1.35, 1.60]),
		UpgradeData.make("Incendiary Rounds", "+{v}% chance to ignite enemies", _icon("fire"),
			UpgradeData.Stat.FIRE_CHANCE, UpgradeData.Mode.ADD, [5.0, 10.0, 20.0, 35.0]),
		UpgradeData.make("Frostbite Rounds", "+{v}% chance to slow enemies", _icon("ice"),
			UpgradeData.Stat.ICE_CHANCE, UpgradeData.Mode.ADD, [5.0, 10.0, 20.0, 35.0]),
		UpgradeData.make("Storm Rounds", "+{v}% chance to chain lightning", _icon("lightning"),
			UpgradeData.Stat.LIGHTNING_CHANCE, UpgradeData.Mode.ADD, [5.0, 10.0, 20.0, 35.0]),
	]
	return list
