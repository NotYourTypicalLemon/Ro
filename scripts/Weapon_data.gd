extends Resource
class_name WeaponData

@export_group("Weapon Information")
@export var weapon_name: String = "Pistol"
enum WeaponType {ASSAULT_RIFLE, SNIPER_RIFLE, SHOTGUN, SPECIAL}
@export var weapon_type: WeaponType = WeaponType.ASSAULT_RIFLE
@export var weapon_texture: Texture2D
@export var attack_mode: AttackMode = AttackMode.PROJECTILE

enum AttackMode {
	PROJECTILE,
	FLAMETHROWER
}



@export_group("Combat Statistics")
@export var damage: int = 10
@export var max_bullet: int = 7
@export var fire_rate: float = 0.3
@export var reload_duration: float = 1.5
@export var crit_multiplier: float = 1.5
@export var crit_chance: float = 0
@export var multishot_multiplier: int = 1
@export var multishot_chance: float = 0
@export var bullet_spread: float = 5
@export var pierecing_count: int = 0
@export var screen_shake_amount: float = 0.4
enum ReloadType { MAGAZINE, PER_BULLET }
@export var reload_type: ReloadType = ReloadType.MAGAZINE

@export_group("Stats Scaling")
@export var damage_scaling: float = 1
@export var crit_chance_scaling: float = 1
@export var crit_damage_scaling: float = 1
@export var multi_shot_chance_scaling: float = 1
@export var multi_shot_bullet_number_scaling: float = 1
@export var fire_rate_scaling: float = 1


@export_group("Bullet Statistics")
@export var bullet_speed: float = 800.0

@export_group("Flamethrower Statistics")
@export var flame_range: float = 150.0
@export var flame_width: float = 65.0
@export var flame_damage_interval: float = 0.2

@export_group("Elemental Effects")
@export var fire_chance: float = 0            # % chance per bullet to set enemies on fire
@export var burn_damage_ratio: float = 0.4    # burn damage per second, as a fraction of the hit's damage (burns for 3s)
@export var ice_chance: float = 0             # % chance per bullet to slow enemies
@export var slow_amount: float = 0.35         # 0.35 = enemies move and attack 35% slower for 2.5s
@export var lightning_chance: float = 0       # % chance per bullet to chain lightning
@export var chain_count: int = 2              # how many extra enemies the bolt jumps to
@export var chain_damage_ratio: float = 0.6   # first jump deals this fraction of the hit's damage
