extends Line2D
class_name BulletTrail
# Pretty bullet trail: a tapered, fading ribbon with a bright core.
# It lives in the scene (not as a child of the bullet), follows `target` while the bullet
# exists, and when the bullet is freed it keeps shrinking until it disappears, so there is
# no sudden pop when a bullet hits something.
#
# Works for any Node2D, not just bullets:
#   var trail := BulletTrail.new()
#   trail.target = some_projectile
#   get_tree().current_scene.add_child.call_deferred(trail)

@export var target: Node2D
@export var tint: Color = Color(1.0, 0.92, 0.55)
@export var max_length: float = 70.0     # trail length in pixels
@export var head_width: float = 5.0      # thickness next to the bullet
@export var core_width: float = 2.0      # thickness of the bright centre line
@export var max_points: int = 40
@export var additive: bool = true        # glowing look; turn off for a solid look
@export var fade_time: float = 0.08      # how fast the trail vanishes once the bullet hits something

var _core: Line2D
var _fading: bool = false
var _fade_left: float = 0.0


func _ready() -> void:
	top_level = true                 # points are world positions, ignore parent transforms
	global_position = Vector2.ZERO
	global_rotation = 0.0

	_setup_line(self, head_width, Color(tint.r, tint.g, tint.b, 0.0), Color(tint.r, tint.g, tint.b, 0.85))

	var core_color := tint.lerp(Color.WHITE, 0.75)
	_core = Line2D.new()
	_setup_line(_core, core_width, Color(core_color.r, core_color.g, core_color.b, 0.0), Color(core_color.r, core_color.g, core_color.b, 1.0))
	add_child(_core)


func _setup_line(line: Line2D, line_width: float, tail_color: Color, head_color: Color) -> void:
	line.width = line_width
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.antialiased = true

	# Thin at the tail (first point), full width at the head (last point, at the bullet).
	var taper := Curve.new()
	taper.clear_points()
	taper.add_point(Vector2(0.0, 0.0))
	taper.add_point(Vector2(1.0, 1.0))
	line.width_curve = taper

	# Transparent at the tail, bright at the head.
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 1.0])
	fade.colors = PackedColorArray([tail_color, head_color])
	line.gradient = fade

	if additive:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		line.material = mat


func _physics_process(delta: float) -> void:
	if not _fading:
		var alive: bool = is_instance_valid(target) \
			and target.is_inside_tree() \
			and not target.is_queued_for_deletion()
		if alive:
			add_point(target.global_position)
			_trim()
			_core.points = points
			return
		# The bullet hit something (or expired): freeze the trail where it is and fade it out
		# quickly, so it ends at the impact point instead of sliding on into the enemy.
		_fading = true
		_fade_left = maxf(fade_time, 0.001)

	_fade_left -= delta
	modulate.a = clampf(_fade_left / maxf(fade_time, 0.001), 0.0, 1.0)
	if _fade_left <= 0.0:
		queue_free()


func _trim() -> void:
	while get_point_count() > max_points:
		remove_point(0)

	# Keep only the last `max_length` pixels so the trail is the same length at any speed.
	var pts: PackedVector2Array = points
	var total: float = 0.0
	var keep_from: int = 0
	for i in range(pts.size() - 1, 0, -1):
		total += pts[i].distance_to(pts[i - 1])
		if total > max_length:
			keep_from = i - 1
			break
	for _k in range(keep_from):
		remove_point(0)
