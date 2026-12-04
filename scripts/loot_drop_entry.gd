extends Resource
class_name LootDropEntry

@export_group("Drop")
@export var drop_name: String = "Loot"
@export var drop_scene: PackedScene

@export_range(0.0, 100.0, 0.1)
var drop_chance: float = 10.0

@export_range(1, 20, 1)
var min_quantity: int = 1

@export_range(1, 20, 1)
var max_quantity: int = 1

@export_group("Optional Data")
## Name of the exported property on the pickup scene that receives this resource.
## For example, WeaponPickup uses "weapon_data".
@export var resource_property: StringName = &""
@export var drop_resource: Resource
