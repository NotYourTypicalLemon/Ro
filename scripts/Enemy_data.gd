extends Resource
class_name EnemyData

@export_group("Enemies' Stats")
@export var attack_range: float = 30
@export var enemy_name: String = "Thief"
@export var speed: float = 50
@export var enemy_max_health: int = 50
@export var attack_dmg: int = 5
@export var enemy_attack_interval: float = 1
@export var xp_reward: float = 0.5
@export var enemy_level: int = 1
@export var hit_frame: int = 5
@export var spawn_weight: float = 1

@export_group("Spawning Stats")
@export var spawn_cost: float = 1.0
@export var enemy_scene: PackedScene

@export_group("Enemies' Visual")
@export var animated_sprite_frame: SpriteFrames

@export_group("Ranged Attack")
## Turn this on to make the enemy shoot instead of hit. Set "Attack Range" (above) to how far it can shoot,
## and "Hit Frame" to the frame of its attack animation where the shot leaves.
@export var is_ranged: bool = false
@export var projectile_scene: PackedScene
## Optional: overrides the projectile's sprite, so one projectile scene can serve every enemy
@export var projectile_texture: Texture2D
@export var projectile_speed: float = 180.0
@export var projectile_lifetime: float = 3.0
## The enemy backs away if the player gets closer than this (0 = never backs away)
@export var keep_distance: float = 0.0
@export var shots_per_attack: int = 1
## Total fan angle when shooting several at once
@export var spread_degrees: float = 15.0
## 0 = aim where the player is, 1 = aim where the player will be
@export_range(0.0, 1.0) var aim_lead: float = 0.0
## Where the shot leaves, relative to the enemy (x is mirrored when it faces left)
@export var muzzle_offset: Vector2 = Vector2(10, -6)

@export_group("Dash Attack")
## Turn this on to make the enemy telegraph and then dash at the player. It still attacks normally up close.
@export var is_dasher: bool = false
## A dash starts when the player is closer than this...
@export var dash_trigger_range: float = 220.0
## ...but farther than this (closer than this, the enemy just uses its normal attack)
@export var dash_min_range: float = 70.0
## Wind-up: the enemy stops and a red line shows where it will dash
@export var dash_windup: float = 0.6
## The line follows the player until this many seconds before the dash, then locks. Lower = harder to dodge.
@export var dash_aim_lock_time: float = 0.25
@export var dash_speed: float = 420.0
@export var dash_distance: float = 260.0
## Dash damage = Attack Dmg x this
@export var dash_damage_multiplier: float = 1.5
## How close the enemy must get to the player to land the dash
@export var dash_hit_radius: float = 36.0
## After the dash the enemy stands still this long. This is your window to hit it.
@export var dash_recovery: float = 0.9
## Wait after recovering before it can dash again
@export var dash_cooldown: float = 2.5

@export_group("Loot Drops")
@export var loot_pool: Array[LootDropEntry] = []
@export_range(0, 50, 1) var coin_drop_amount: int = 1
