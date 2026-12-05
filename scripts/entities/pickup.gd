class_name Pickup
extends Area2D
## Falling collectible: credits, radar, EMP charge or hull repair. Drawn with vector shapes.

enum Kind { CREDIT, RADAR, EMP, REPAIR }

const FALL_SPEED := 90.0
const BASE_MAGNET := 70.0

var kind := Kind.CREDIT
var value := 10
var value_f := 0.0          # credit value as float (levels scale it); used when > 0
var _t := 0.0
var _sprite: Sprite2D

static func spawn(parent: Node, pos: Vector2, k: Kind, v: int = 0) -> Pickup:
	var p := Pickup.new()
	p.position = pos
	p.kind = k
	p.value = v
	parent.add_child(p)
	return p

func _ready() -> void:
	monitoring = false
	add_to_group("pickups")
	collision_layer = Config.L_PICKUP
	collision_mask = 0
	var shape := CircleShape2D.new()
	shape.radius = 14.0
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	var names := ["pickup_credit", "pickup_radar", "pickup_emp", "pickup_repair"]
	var halo_colors := [Config.C_CREDIT, Config.C_RADAR, Config.C_EMP, Color(1.0, 0.3, 0.3)]
	_sprite = Art.make_sprite(names[kind])
	if _sprite:
		var halo := Art.make_glow(Color(halo_colors[kind], 0.55), 54.0)   # glow behind the icon
		halo.name = "Halo"
		add_child(halo)
		add_child(_sprite)

func _physics_process(delta: float) -> void:
	_t += delta
	if _sprite:
		_sprite.scale = Vector2.ONE * Art.SPRITE_SCALE * (1.0 + 0.08 * sin(_t * 6.0))   # gentle pulse
	position.y += FALL_SPEED * delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and player.visible:
		var reach := BASE_MAGNET + 50.0 * GameState.mod("magnet")
		if position.distance_to(player.position) < reach:
			position = position.move_toward(player.position, 420.0 * delta)
	if position.y > Config.SCREEN.y + 30.0:
		queue_free()
	queue_redraw()

## Called by the Player on contact.
func collect() -> void:
	match kind:
		Kind.CREDIT: GameState.add_credit_amount(value_f if value_f > 0.0 else float(value))
		Kind.RADAR: GameState.radar_time = 8.0 + 3.0 * GameState.mod("radar_time")
		Kind.EMP: GameState.emp_charges = mini(GameState.emp_charges + 1, GameState.MAX_EMP)
		Kind.REPAIR: GameState.hull = minf(GameState.max_hull, GameState.hull + 20.0)
	GameState.stats_changed.emit()
	Sfx.play("credits" if kind == Kind.CREDIT else "pickup", 40)
	queue_free()

func _draw() -> void:
	if _sprite:
		return          # sprite handles the look; vector shapes below are the fallback
	match kind:
		Kind.CREDIT:
			draw_circle(Vector2.ZERO, 7.0, Config.C_CREDIT)
			draw_arc(Vector2.ZERO, 7.0, 0, TAU, 16, Color(1, 1, 0.7), 1.5)
		Kind.RADAR:
			draw_arc(Vector2.ZERO, 11.0, 0, TAU, 24, Config.C_RADAR, 2.0)
			draw_arc(Vector2.ZERO, 6.0, 0, TAU, 16, Config.C_RADAR, 1.5)
			var a := _t * 4.0
			draw_line(Vector2.ZERO, Vector2(cos(a), sin(a)) * 11.0, Config.C_RADAR, 2.0)
		Kind.EMP:
			draw_rect(Rect2(-10, -10, 20, 20), Config.C_EMP.darkened(0.5))
			draw_polyline(PackedVector2Array([Vector2(3, -9), Vector2(-4, 1), Vector2(3, 1), Vector2(-3, 9)]), Config.C_EMP.lightened(0.4), 2.5)
		Kind.REPAIR:
			draw_circle(Vector2.ZERO, 11.0, Color(0.9, 0.2, 0.25))
			draw_rect(Rect2(-6, -2, 12, 4), Color.WHITE)
			draw_rect(Rect2(-2, -6, 4, 12), Color.WHITE)
