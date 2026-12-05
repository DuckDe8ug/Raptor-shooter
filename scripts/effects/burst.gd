class_name Burst
extends Node2D
## One-shot particle explosion drawn with simple circles. Frees itself when done.

var _parts: Array = []   # each: [pos, vel, size]
var _color := Color.WHITE
var _life := 0.0
var _duration := 0.5

## Spawns into the node in group "effects" (the Level's effects layer); safe if there is none.
static func spawn_global(tree: SceneTree, pos: Vector2, color: Color, count: int = 8, speed: float = 120.0) -> void:
	var layer := tree.get_first_node_in_group("effects")
	if layer:
		spawn(layer, pos, color, count, speed)

static func spawn(parent: Node, pos: Vector2, color: Color, count: int = 14, speed: float = 160.0) -> void:
	var b := Burst.new()
	b.material = Art.additive()
	b.position = pos
	b._color = color
	for i in count:
		var ang := randf() * TAU
		b._parts.append([Vector2.ZERO, Vector2(cos(ang), sin(ang)) * speed * randf_range(0.3, 1.0), randf_range(2.0, 5.0)])
	parent.add_child(b)

func _process(delta: float) -> void:
	_life += delta
	for p in _parts:
		p[0] += p[1] * delta
	if _life >= _duration:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var k := 1.0 - _life / _duration
	var glow := Art.tex("glow")
	for p in _parts:
		if glow:   # soft glowing spark (additive material set in spawn)
			var d: float = p[2] * 5.0 * k
			draw_texture_rect(glow, Rect2(p[0] - Vector2(d, d) / 2.0, Vector2(d, d)), false, Color(_color, k))
		else:
			draw_circle(p[0], p[2] * k, Color(_color, k))
