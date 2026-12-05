class_name Art
extends RefCounted
## Sprite loading helpers. Every visual asks Art for a texture; if the PNG is missing
## (deleted, not imported yet) the helpers return null and the caller falls back to its
## vector drawing, so the game always runs.
## Sprites in assets/sprites are stored at 2x resolution and shown at SPRITE_SCALE.
## Regenerate assets with tools/process_assets.py (prompts in assets/PROMPTS.md).

const SPRITE_DIR := "res://assets/sprites/"
const BG_DIR := "res://assets/backgrounds/"
const SPRITE_SCALE := 0.5
const FLASH_SHADER := "res://assets/shaders/flash.gdshader"

static var _cache := {}
static var _additive: CanvasItemMaterial

## Texture from assets/sprites (or `dir`), or null if missing.
static func tex(sprite_name: String, dir: String = SPRITE_DIR) -> Texture2D:
	var path := dir + sprite_name + ".png"
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]

## A Sprite2D with the named texture at game scale, or null when the texture is missing.
static func make_sprite(sprite_name: String, scale: float = SPRITE_SCALE) -> Sprite2D:
	var t := tex(sprite_name)
	if t == null:
		return null
	var s := Sprite2D.new()
	s.texture = t
	s.scale = Vector2.ONE * scale
	return s

## Shared additive-blend material (light adds up: glows, bullets, fire).
static func additive() -> CanvasItemMaterial:
	if _additive == null:
		_additive = CanvasItemMaterial.new()
		_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _additive

## Per-sprite material that supports the white hit flash (needs its own instance per sprite).
static func flash_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(FLASH_SHADER)
	return m

## Additive soft glow sprite. `diameter` in game px.
static func make_glow(color: Color, diameter: float) -> Sprite2D:
	var t := tex("glow")
	if t == null:
		return null
	var s := Sprite2D.new()
	s.texture = t
	s.modulate = color
	s.material = additive()
	s.scale = Vector2.ONE * diameter / float(t.get_width())
	return s

## Particle trail (engine flame, smoke). Emits in world space so it streaks behind a moving parent.
## `dir` is the emission direction in the parent's local space (e.g. Vector2.DOWN behind a jet).
static func make_trail(color: Color, dir: Vector2, size: float = 14.0, rate: int = 40, speed: float = 90.0, lifetime: float = 0.35) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = rate
	p.lifetime = lifetime
	p.local_coords = false
	p.direction = dir
	p.spread = 12.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = speed * 0.7
	p.initial_velocity_max = speed
	var t := tex("glow")
	if t:
		p.texture = t
		p.scale_amount_min = size / float(t.get_width())
		p.scale_amount_max = p.scale_amount_min * 1.4
	else:
		p.scale_amount_min = size * 0.15
		p.scale_amount_max = size * 0.2
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color.r * 0.6, color.g * 0.25, color.b * 0.1, 0.0))
	p.color_ramp = ramp
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = curve
	p.material = additive()
	return p
