
class_name LightningChain
extends RefCounted

const CHAIN_RADIUS: float = 120.0
const HOP_DELAY: float = 0.07
const DAMAGE_FALLOFF: float = 0.85
const BOLT_OFFSET := Vector2(0, -10)


static func start(source: Node2D, damage: int, jumps: int) -> void:
	if not is_instance_valid(source):
		return

	var tree := source.get_tree()
	var current_pos := source.global_position

	# Store instance IDs to prevent hitting the same enemy twice.
	var hit_ids: Array[int] = [source.get_instance_id()]

	var hop_damage := float(damage)

	for i in range(jumps):
		await tree.create_timer(HOP_DELAY, false).timeout

		if tree.current_scene == null:
			return

		# Find a living enemy NOW, not beforehand.
		var target := _nearest_enemy(tree, current_pos, hit_ids)

		if target == null:
			break

		# Final safety check.
		if not _is_valid_enemy(target):
			continue

		hit_ids.append(target.get_instance_id())

		# Save its position before applying damage.
		var target_pos := target.global_position

		# Visual effect.
		_spawn_bolt(
			tree.current_scene,
			current_pos + BOLT_OFFSET,
			target_pos + BOLT_OFFSET
		)

		# Apply damage directly.
		var final_damage := maxi(1, roundi(hop_damage))
		print("LIGHTNING HIT: ", target.name, " DAMAGE: ", final_damage)
		if target.has_method("take_status_damage"):
			target.take_status_damage(
				final_damage,
				EffectFx.color(EffectFx.Kind.LIGHTNING),
				true
			)

		# Next hop starts from this enemy.
		current_pos = target_pos
		hop_damage *= DAMAGE_FALLOFF


static func _is_valid_enemy(enemy: Node) -> bool:
	if not is_instance_valid(enemy):
		return false

	if enemy.is_queued_for_deletion():
		return false

	if not enemy.is_inside_tree():
		return false

	if not enemy.is_in_group("enemy"):
		return false

	if enemy.get("has_died") == true:
		return false

	if not enemy.has_method("take_status_damage"):
		return false

	return true


static func _nearest_enemy(
	tree: SceneTree,
	pos: Vector2,
	exclude_ids: Array[int]
) -> Node2D:


	var best: Node2D = null
	var best_dist := CHAIN_RADIUS * CHAIN_RADIUS
	print("LIGHTNING TARGET: ", best.name if best != null else "NONE")
	for e in tree.get_nodes_in_group("enemy"):
		if not _is_valid_enemy(e):
			continue

		if exclude_ids.has(e.get_instance_id()):
			continue

		var dist := pos.distance_squared_to(e.global_position)

		if dist < best_dist:
			best_dist = dist
			best = e

	return best


# VISUALS

static func _spawn_bolt(parent: Node, a: Vector2, b: Vector2) -> void:
	var bolt := Node2D.new()
	bolt.z_index = 90
	parent.add_child(bolt)
	bolt.global_position = Vector2.ZERO

	var glow_mat := CanvasItemMaterial.new()
	glow_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var lines: Array[Line2D] = []

	for layer in [
		[9.0, Color(EffectFx.color(EffectFx.Kind.LIGHTNING), 0.35)],
		[2.5, Color("fffbe0")]
	]:
		var line := Line2D.new()
		line.width = layer[0]
		line.default_color = layer[1]
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.material = glow_mat
		line.points = _jagged(a, b)

		bolt.add_child(line)
		lines.append(line)

	var t := bolt.create_tween()
	t.tween_interval(0.07)

	t.tween_callback(func() -> void:
		var pts := _jagged(a, b)
		for l in lines:
			l.points = pts
	)

	t.tween_property(bolt, "modulate:a", 0.0, 0.18)
	t.tween_callback(bolt.queue_free)


static func _jagged(a: Vector2, b: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array([a])
	var dir := b - a
	var dist := dir.length()
	var steps := maxi(2, int(dist / 14.0))
	var normal := dir.orthogonal().normalized()

	for i in range(1, steps):
		pts.append(
			a + dir * (float(i) / steps)
			+ normal * randf_range(-7.0, 7.0)
		)

	pts.append(b)
	return pts
