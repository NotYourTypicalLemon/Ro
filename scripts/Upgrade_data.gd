extends Resource
class_name UpgradeData

enum Target { GUN, PLAYER }

enum Stat {
	# Gun stats
	DAMAGE,
	FIRE_RATE,          # seconds BETWEEN shots, so smaller = faster
	CRIT_CHANCE,        # percent. Every 100 = one crit tier (gun.gd caps crits at tier 3 = 300%)
	CRIT_MULTIPLIER,
	MULTISHOT_CHANCE,   # percent. Every 100 = one multishot proc, same tier rules as crit chance
	MULTISHOT_COUNT,
	BULLET_SPEED,
	SPREAD,             # degrees, smaller = more accurate
	PIERCING,
	FIRE_CHANCE,        # % chance per bullet to ignite (damage over time)
	ICE_CHANCE,         # % chance per bullet to slow enemies
	LIGHTNING_CHANCE,   # % chance per bullet to chain lightning

	# Player stats
	MAX_HEALTH,
	HEAL_FLAT,
	MOVE_SPEED,
	PICKUP_RADIUS,
	XP_GAIN,
	IFRAME_DURATION,
}

enum Mode { ADD, MULTIPLY }
enum Rarity { COMMON, RARE, SUPER_RARE, UNIQUE }

enum SpecialEffect {
	NONE,
	LIFESTEAL_ON_DAMAGE,      # heal player based on actual damage dealt
	KILL_FIRE_RATE_BUFF,      # increase fire rate for X seconds after killing 1 enemy
	EVERY_NTH_SHOT_DAMAGE,    # every Xth shot deals +Y% more damage
	KILL_STACK_DAMAGE,        # every X kills permanently increases damage by Y%
	EXPLOSIVE_DEATH,          # enemies have X% chance to explode on death
}

enum ExplosionDamageMode {
	GUN_DAMAGE_RATIO,         # e.g. 0.75 = 75% of gun's current_damage
	FLAT_DAMAGE,              # e.g. 25.0 = deals 25 damage directly
	ENEMY_MAX_HP_RATIO,       # e.g. 0.25 = 25% of the dying enemy's max health
}

const RARITY_NAMES := ["Common", "Rare", "Super Rare", "Unique"]
const RARITY_COLORS := [Color("9aa3ad"), Color("3d8bff"), Color("b25cff"), Color("ffc928")]

@export var title: String = "New Upgrade"
@export_multiline var description: String = "+{v} something"
@export var icon: Texture2D
@export var target: Target = Target.GUN
@export var stat: Stat = Stat.DAMAGE
@export var mode: Mode = Mode.ADD
@export var first_tier: Rarity = Rarity.COMMON
@export var tier_values: Array[float] = [1.0]

@export_group("Special Effect Settings")
@export var special_effect: SpecialEffect = SpecialEffect.NONE
@export var trigger_count: int = 5
@export var effect_duration: float = 3.0
@export var effect_radius: float = 95.0
@export var secondary_value: float = 0.0

@export_group("Explosion Settings")
@export var explosion_damage_mode: ExplosionDamageMode = ExplosionDamageMode.GUN_DAMAGE_RATIO
@export var explosion_damage_value: float = 0.75

@export_group("Repeat Elemental Pick Scaling (2nd+ Pick)")
@export var fire_repeat_ratio_bonus: float = 0.15       # +15% burn damage ratio per repeat pick
@export var fire_repeat_tick_mult: float = 0.85         # 15% shorter delay between burn ticks
@export var fire_min_tick_interval: float = 0.1         # minimum seconds between burn ticks
@export var ice_repeat_slow_bonus: float = 0.10         # +10% slow strength per repeat pick
@export var ice_max_slow: float = 0.85                  # maximum slow cap
@export var lightning_repeat_hops: int = 1              # +1 extra chain lightning hop per repeat pick


func max_tier() -> int:
	return first_tier + tier_values.size() - 1


func has_tier(tier: int) -> bool:
	return not tier_values.is_empty() and tier >= first_tier and tier <= max_tier()


func value_for(tier: int) -> float:
	return tier_values[clampi(tier, first_tier, max_tier()) - first_tier]


func apply_to(current: float, tier: int) -> float:
	var v := value_for(tier)
	match mode:
		Mode.ADD:
			return current + v
		Mode.MULTIPLY:
			return current * v
	return current


func description_for(tier: int) -> String:
	var txt := description.replace("{v}", _format_value(tier))
	txt = txt.replace("{n}", str(trigger_count))
	txt = txt.replace("{t}", String.num(effect_duration, 1))
	txt = txt.replace("{r}", str(roundi(effect_radius)))
	txt = txt.replace("{v2}", str(roundi(secondary_value * 100.0)))
	var dmg_txt := str(roundi(explosion_damage_value)) if is_equal_approx(explosion_damage_value, roundf(explosion_damage_value)) else String.num(explosion_damage_value, 2)
	txt = txt.replace("{d}", dmg_txt)
	return txt


func _format_value(tier: int) -> String:
	var v := value_for(tier)
	if mode == Mode.MULTIPLY:
		if stat == Stat.FIRE_RATE:
			return str(roundi((1.0 / v - 1.0) * 100.0))
		return str(roundi(absf(v - 1.0) * 100.0))
	if is_equal_approx(v, roundf(v)):
		return str(roundi(v))
	return String.num(v, 2)


static func make(p_title: String, p_description: String, p_icon: Texture2D, p_stat: Stat, p_mode: Mode, p_values: Array, p_first_tier: Rarity = Rarity.COMMON, p_target: Target = Target.GUN) -> UpgradeData:
	var u := UpgradeData.new()
	u.title = p_title
	u.description = p_description
	u.icon = p_icon
	u.target = p_target
	u.stat = p_stat
	u.mode = p_mode
	u.first_tier = p_first_tier
	u.tier_values.assign(p_values)
	return u
