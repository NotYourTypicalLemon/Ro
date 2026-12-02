class_name GrassField
extends Control
# The olive grass field with little teal tufts from the game, drawn in code.
# Tufts are seeded per tile, so they stay put in the world while `scroll` moves them.

const TILE := 120.0        # tile size in tuft units
const TUFTS_PER_TILE := 6

## Size of one tuft stroke in pixels (the tufts scale with this)
var unit: float = 2.0
## World scroll in pixels. Increase it to make the grass slide left.
var scroll: float = 0.0:
	set(value):
		scroll = value
		queue_redraw()

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), MenuUI.GRASS)

	var tile := TILE * unit
	var first_col := floori(scroll / tile)
	var shift := scroll - first_col * tile
	var cols := int(size.x / tile) + 2
	var rows := int(size.y / tile) + 2
	var lines := PackedVector2Array()

	for ty in rows:
		for tx in cols:
			_rng.seed = hash(Vector2i(first_col + tx, ty))
			var origin := Vector2(tx * tile - shift, ty * tile)
			for i in TUFTS_PER_TILE:
				var base := origin + Vector2(_rng.randf(), _rng.randf()) * tile
				for step in [[-3.0, 3.0], [0.0, 5.0], [3.0, 3.0]]:
					var x: float = base.x + float(step[0]) * unit
					lines.append(Vector2(x, base.y))
					lines.append(Vector2(x, base.y - float(step[1]) * unit))

	draw_multiline(lines, MenuUI.TUFT, unit)
