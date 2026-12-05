class_name EmpBlast
extends Node2D
## The EMP bomb. An expanding ring; anything it reaches is affected once:
## enemy bullets are destroyed, enemies are stunned (bosses only briefly) and take light damage.

const BASE_RADIUS := 520.0
const EXPAND_TIME := 0.55
const STUN_TIME := 2.5
const BOSS_STUN_TIME := 0.8
const DAMAGE := 8.0

var max_radius := BASE_RADIUS
var _t := 0.0
var _hit := {}   # instance ids already affected

static func spawn(parent: Node, pos: Vector2) -> void:
	var e := EmpBlast.new()
	e.position = pos
	e.material = Art.additive()
	e.max_radius = BASE_RADIUS * (1.0 + 0.25 * GameState.mod("emp_radius"))
	parent.add_child(e)
	Sfx.play("emp", 0)

func _process(delta: float) -> void:
	_t += delta
	var radius := max_radius * clampf(_t / EXPAND_TIME, 0.0, 1.0)
	for b in get_tree().get_nodes_in_group("enemy_bullets"):
		if b.global_position.distance_to(global_position) <= radius and _fresh(b):
			Burst.spawn(get_parent(), b.global_position, Config.C_EMP, 3, 60.0)
			b.queue_free()
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(global_position) <= radius and _fresh(e):
			(e as Enemy).stun_for(BOSS_STUN_TIME if (e as Enemy).is_boss() else STUN_TIME)
			(e as Enemy).take_damage(DAMAGE)
	if _t > EXPAND_TIME + 0.25:
		queue_free()
	queue_redraw()

## True the first time a node is seen.
func _fresh(n: Node) -> bool:
	var id := n.get_instance_id()
	if _hit.has(id):
		return false
	_hit[id] = true
	return true

func _draw() -> void:
	var k := clampf(_t / EXPAND_TIME, 0.0, 1.0)
	var radius := max_radius * k
	var a := 1.0 - clampf((_t - EXPAND_TIME) / 0.25, 0.0, 1.0)
	draw_circle(Vector2.ZERO, radius, Color(Config.C_EMP, 0.12 * a))
	var glow := Art.tex("glow")
	if glow:    # bright core flash + soft halo along the front (additive material set in spawn)
		var d := radius * 2.0
		draw_texture_rect(glow, Rect2(Vector2(-d, -d) / 2.0, Vector2(d, d)), false, Color(0.5, 0.7, 1.0, 0.35 * a))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color(0.5, 0.7, 1.0, 0.4 * a), 12.0)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color(0.7, 0.85, 1.0, a), 4.0)
	draw_arc(Vector2.ZERO, radius * 0.92, 0, TAU, 64, Color(Config.C_EMP, 0.5 * a), 2.0)
