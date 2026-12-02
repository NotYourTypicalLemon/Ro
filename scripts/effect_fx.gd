class_name EffectFx
extends RefCounted
# Shared colours + particle builders for the three elements, so the bullet, the enemy and the
# damage numbers all agree on what "fire", "ice" and "lightning" look like.

enum Kind { FIRE, ICE, LIGHTNING }

# Index = Kind. Used for damage numbers, bolts and particles.
const COLORS := [Color("ff7a1a"), Color("7fd8ff"), Color("ffe94d")]
# Multiplied onto the BULLET sprite (modulate), so they are bright
const BULLET_TINTS := [Color(1.0, 0.55, 0.25), Color(0.55, 0.85, 1.0), Color(1.0, 0.95, 0.4)]
# Multiplied onto the ENEMY sprite while it is burning / chilled, softer so the sprite stays readable
const ENEMY_TINTS := [Color(1.0, 0.6, 0.4), Color(0.6, 0.82, 1.0), Color(1.0, 1.0, 0.7)]

static var _glow: GradientTexture2D


static func color(kind: int) -> Color:
	return COLORS[kind]


# Soft round blob used for every particle (generated, so there is no image file to import)
static func glow_texture() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_glow = GradientTexture2D.new()
		_glow.gradient = g
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 32
		_glow.height = 32
	return _glow


static func _base(kind: int, amount: int, lifetime: float, size_min: float, size_max: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = glow_texture()
	p.amount = amount
	p.lifetime = lifetime
	p.scale_amount_min = size_min
	p.scale_amount_max = size_max
	# Fade from the element colour to transparent over each particle's life
	var ramp := Gradient.new()
	ramp.set_color(0, Color(color(kind), 1.0))
	ramp.set_color(1, Color(color(kind), 0.0))
	p.color_ramp = ramp
	# Additive blending = glowy
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat
	p.emitting = true
	return p


# Particles left behind a flying bullet. local_coords = false makes them stay in the world
# where they were emitted, which is what turns them into a trail.
static func trail(kind: int) -> CPUParticles2D:
	var p: CPUParticles2D
	match kind:
		Kind.FIRE:
			p = _base(kind, 28, 0.4, 0.35, 0.6)
			p.direction = Vector2(0, -1)
			p.spread = 50.0
			p.gravity = Vector2(0, -40)
			p.initial_velocity_min = 8.0
			p.initial_velocity_max = 28.0
		Kind.ICE:
			p = _base(kind, 22, 0.5, 0.25, 0.45)
			p.spread = 180.0
			p.gravity = Vector2(0, 14)
			p.initial_velocity_min = 4.0
			p.initial_velocity_max = 18.0
		_:   # LIGHTNING
			p = _base(kind, 18, 0.22, 0.18, 0.34)
			p.spread = 180.0
			p.gravity = Vector2.ZERO
			p.initial_velocity_min = 40.0
			p.initial_velocity_max = 90.0
	p.local_coords = false
	return p


# Particles that stay on an enemy while it is burning / chilled (they follow the enemy)
static func aura(kind: int) -> CPUParticles2D:
	var p: CPUParticles2D
	if kind == Kind.FIRE:
		p = _base(kind, 16, 0.6, 0.3, 0.55)
		p.direction = Vector2(0, -1)
		p.spread = 25.0
		p.gravity = Vector2(0, -55)
		p.initial_velocity_min = 5.0
		p.initial_velocity_max = 20.0
	else:
		p = _base(kind, 10, 0.9, 0.2, 0.38)
		p.spread = 180.0
		p.gravity = Vector2(0, 12)
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 12.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 7.0
	p.local_coords = false   # embers drift off behind a moving enemy instead of glued to it
	return p
