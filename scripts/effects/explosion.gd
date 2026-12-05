class_name Explosion
extends Node2D
## Sprite-sheet explosion (3x3 frames, additive) + flash glow + shockwave ring + CPU spark particles.
## Falls back to a plain Burst if the sheet is missing.

const FPS := 16.0

var _sprite: Sprite2D
var _t := 0.0
var _ring_color := Color(1.0, 0.7, 0.3)
var _size := 100.0

## `size` = approximate on-screen diameter in px.
static func spawn(parent: Node, pos: Vector2, size: float = 100.0) -> void:
	var tex := Art.tex("explosion_sheet")
	if tex == null:
		Burst.spawn(parent, pos, Config.C_ENEMY.lightened(0.3), int(size / 6.0), size * 1.5)
		return
	var e := Explosion.new()
	e.position = pos
	e._size = size
	e.rotation = randf() * TAU        # random rotation so repeats don't look identical
	e.material = Art.additive()
	parent.add_child(e)
	var s := Sprite2D.new()
	s.texture = tex
	s.hframes = 3
	s.vframes = 3
	s.scale = Vector2.ONE * size / 190.0     # content fills ~190 of the 256 px cell
	s.use_parent_material = true
	e.add_child(s)
	e._sprite = s
	var sparks := CPUParticles2D.new()
	sparks.emitting = true
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = clampi(int(size / 4.0), 10, 60)
	sparks.lifetime = 0.6
	sparks.spread = 180.0
	sparks.gravity = Vector2.ZERO
	sparks.initial_velocity_min = size * 0.8
	sparks.initial_velocity_max = size * 2.2
	sparks.damping_min = size * 1.5
	sparks.damping_max = size * 2.5
	var glow := Art.tex("glow")
	if glow:
		sparks.texture = glow
		sparks.scale_amount_min = 0.06
		sparks.scale_amount_max = 0.14
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.9, 0.5, 1.0))
	ramp.set_color(1, Color(1.0, 0.3, 0.05, 0.0))
	sparks.color_ramp = ramp
	sparks.use_parent_material = true
	e.add_child(sparks)

func _process(delta: float) -> void:
	_t += delta
	var frame := int(_t * FPS)
	if frame >= 9:
		queue_free()
		return
	_sprite.frame = frame
	queue_redraw()

func _draw() -> void:
	# Quick bright flash + expanding shockwave ring.
	var k := clampf(_t / 0.45, 0.0, 1.0)
	var glow := Art.tex("glow")
	if glow and _t < 0.3:
		var d := _size * 2.2
		draw_texture_rect(glow, Rect2(Vector2(-d, -d) / 2.0, Vector2(d, d)), false, Color(1, 0.7, 0.4, 0.7 * (1.0 - _t / 0.3)))
	draw_arc(Vector2.ZERO, _size * (0.3 + 0.9 * k), 0, TAU, 40, Color(_ring_color, 0.8 * (1.0 - k)), 3.0)
