class_name ArcFx
extends Node2D
## Short-lived jagged lightning polyline through a list of points (Arc Coil chain lightning).

var points: PackedVector2Array
var life := 0.18

static func spawn(parent: Node, pts: PackedVector2Array) -> void:
	if parent == null or pts.size() < 2:
		return
	var fx := ArcFx.new()
	fx.points = pts
	fx.material = Art.additive()
	parent.add_child(fx)

func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var a := clampf(life / 0.18, 0.0, 1.0)
	for k in 2:
		var jag := PackedVector2Array()
		for i in points.size() - 1:
			var p0 := points[i]
			var p1 := points[i + 1]
			var normal := (p1 - p0).orthogonal().normalized()
			for s in 6:
				var f := s / 6.0
				jag.append(p0.lerp(p1, f) + normal * (randf_range(-9.0, 9.0) if s > 0 else 0.0))
		jag.append(points[points.size() - 1])
		draw_polyline(jag, Color(0.55, 0.85, 1.0, a) if k == 0 else Color(1, 1, 1, a), 4.0 if k == 0 else 1.6)
