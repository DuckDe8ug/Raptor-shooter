class_name MegaBlast
extends Node2D
## Mega bomb: instantly damages everything on screen (bosses take a fixed chunk + a % of max HP),
## wipes enemy bullets, and plays a big white flash with chained explosions.

const DAMAGE := 70.0
const BOSS_FLAT := 40.0
const BOSS_PERCENT := 0.08
const DURATION := 0.9

var _t := 0.0

static func spawn(parent: Node, pos: Vector2) -> void:
	var m := MegaBlast.new()
	m.position = Vector2.ZERO
	m.material = Art.additive()
	parent.add_child(m)
	m._detonate(pos)

func _detonate(origin: Vector2) -> void:
	Sfx.play("megabomb", 0)
	GameState.shake(20.0)
	for b in get_tree().get_nodes_in_group("enemy_bullets"):
		b.queue_free()
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		en.take_damage(BOSS_FLAT + BOSS_PERCENT * en.max_hp if en.is_boss() else DAMAGE)
	for i in 7:     # chained blasts across the screen
		var p := Vector2(randf_range(40, Config.SCREEN.x - 40), randf_range(80, Config.SCREEN.y - 200))
		Explosion.spawn(get_parent(), p.lerp(origin, 0.2), randf_range(160.0, 260.0))

func _process(delta: float) -> void:
	_t += delta
	if _t > DURATION:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var a := 1.0 - _t / DURATION
	draw_rect(Rect2(Vector2.ZERO, Config.SCREEN), Color(1.0, 0.85, 0.6, 0.55 * a * a))
