class_name DamageNumber
extends Label

# --- Tuning: change these to change the feel ---
# Index = crit tier (gun.gd caps crits at tier 3): 0 = normal hit, 1 = yellow, 2 = orange, 3 = red
const TIER_COLORS := [Color("ffffff"), Color("ffd23f"), Color("ff8c1a"), Color("ff3b3b")]
const PLAYER_HIT_COLOR := Color("ff4d4d")   # pass as `tint` for damage the PLAYER takes
const MAX_STYLE_TIER: int = 3               # safety net for the colour lookup; gun.gd already caps crit tiers at 3
const NORMAL_FONT_SIZE: int = 14
const CRIT_FONT_SIZE: int = 22              # tier 1 size, each tier above adds FONT_SIZE_PER_TIER
const FONT_SIZE_PER_TIER: int = 4
const OUTLINE_SIZE: int = 4
const RISE_DISTANCE: float = 28.0
const CRIT_RISE_DISTANCE: float = 40.0
const LIFETIME: float = 0.7
const CRIT_LIFETIME: float = 1.0            # crits hang around longer, higher tiers longer still
const SPAWN_JITTER := Vector2(10, 6)        # random offset so separate numbers don't sit exactly on top of each other
const MERGE_WINDOW_MS: int = 100            # hits closer together than this get added into one number

var total_amount: int = 0
var _crit_tier: int = 0
var _tint: Color = Color(0, 0, 0, 0)        # alpha 0 means "no override, use the tier colour"
var _spawn_time_ms: int = 0
var _tween: Tween


# One-line API:
#   DamageNumber.spawn(get_tree().current_scene, global_position, 12)                          # normal hit
#   DamageNumber.spawn(get_tree().current_scene, global_position, 30, 2)                       # tier 2 crit
#   DamageNumber.spawn(get_tree().current_scene, global_position, 8, 0, DamageNumber.PLAYER_HIT_COLOR)
# Returns the number so the caller can merge later hits into it (see can_merge / merge_hit).
static func spawn(parent: Node, world_pos: Vector2, amount: int, crit_tier: int = 0, tint: Color = Color(0, 0, 0, 0)) -> DamageNumber:
	if parent == null or amount <= 0:
		return null
	var number := DamageNumber.new()
	parent.add_child(number)   # must be in the tree BEFORE we set global_position
	number.setup(world_pos, amount, crit_tier, tint)
	return number


func setup(world_pos: Vector2, amount: int, crit_tier: int, tint: Color) -> void:
	total_amount = amount
	_crit_tier = crit_tier
	_tint = tint
	_spawn_time_ms = Time.get_ticks_msec()

	z_index = 100
	z_as_relative = false   # always draw above enemies, whatever their z_index is
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", OUTLINE_SIZE)

	_refresh_look()
	var jitter := Vector2(randf_range(-SPAWN_JITTER.x, SPAWN_JITTER.x), randf_range(-SPAWN_JITTER.y, SPAWN_JITTER.y))
	global_position = world_pos - size / 2.0 + jitter
	_animate()


# True while this number is "fresh" enough to absorb another hit
func can_merge() -> bool:
	return Time.get_ticks_msec() - _spawn_time_ms < MERGE_WINDOW_MS


# Adds another hit into this number, then replays the pop so the player sees it grow
func merge_hit(amount: int, crit_tier: int) -> void:
	total_amount += amount
	_crit_tier = maxi(_crit_tier, crit_tier)   # the merged number takes the highest tier

	var center := global_position + size / 2.0   # the text changes width, so keep it centred
	_refresh_look()
	global_position = center - size / 2.0
	_animate()


# Crit tier clamped to what we have visuals for (damage is NOT clamped, only the look)
func _style_tier() -> int:
	return mini(_crit_tier, MAX_STYLE_TIER)


func _refresh_look() -> void:
	var tier := _style_tier()
	text = str(total_amount) + "!".repeat(tier)   # one "!" per tier
	var color: Color = _tint if _tint.a > 0.0 else TIER_COLORS[tier]
	var font_size := NORMAL_FONT_SIZE if tier == 0 else CRIT_FONT_SIZE + (tier - 1) * FONT_SIZE_PER_TIER
	add_theme_font_size_override("font_size", font_size)
	add_theme_color_override("font_color", color)
	reset_size()                 # shrink the label to fit its text
	pivot_offset = size / 2.0    # so scale pops from the centre


func _animate() -> void:
	var tier := _style_tier()
	var is_crit := tier > 0
	var rise := CRIT_RISE_DISTANCE + (tier - 1) * 6.0 if is_crit else RISE_DISTANCE
	var life := CRIT_LIFETIME + (tier - 1) * 0.15 if is_crit else LIFETIME
	var pop := 1.5 + (tier - 1) * 0.1 if is_crit else 1.25
	var drift := randf_range(-8.0, 8.0)

	# When merging, stop the old animation first or the two would fight over the same properties
	if _tween != null and _tween.is_valid():
		_tween.kill()

	modulate.a = 1.0
	scale = Vector2.ONE * 0.5
	_tween = create_tween().set_parallel(true)

	# 1. Pop: overshoot, then settle back to normal size
	_tween.tween_property(self, "scale", Vector2.ONE * pop, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.12).set_delay(0.1)

	# 2. Float upward with a little sideways drift
	_tween.tween_property(self, "global_position", global_position + Vector2(drift, -rise), life).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# 3. Fade out during the last 40% of its life
	_tween.tween_property(self, "modulate:a", 0.0, life * 0.4).set_delay(life * 0.6)

	# 4. Clean up once everything above has finished
	_tween.finished.connect(queue_free)
