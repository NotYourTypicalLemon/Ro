extends RefCounted
class_name LootDropManager


static func drop_loot(enemy_data: EnemyData, drop_position: Vector2) -> void:
	if enemy_data == null:
		return

	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return

	for entry in enemy_data.loot_pool:
		if entry == null or entry.drop_scene == null:
			continue

		# Roll each entry independently.
		if randf() * 100.0 >= entry.drop_chance:
			continue

		var quantity := randi_range(
			entry.min_quantity,
			maxi(entry.min_quantity, entry.max_quantity)
		)

		for i in range(quantity):
			var pickup := entry.drop_scene.instantiate() as Node2D
			if pickup == null:
				continue

			# Pass optional data to the pickup scene.
			if entry.drop_resource != null and entry.resource_property != &"":
				pickup.set(entry.resource_property, entry.drop_resource)

			# Slightly scatter multiple drops around the enemy.
			var offset := Vector2(
				randf_range(-18.0, 18.0),
				randf_range(-18.0, 18.0)
			)

			pickup.global_position = drop_position + offset
			tree.current_scene.add_child.call_deferred(pickup)
