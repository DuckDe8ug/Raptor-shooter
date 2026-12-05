class_name Bullet
extends Area2D
## A projectile. Friendly bullets hit enemies (layer ENEMY); enemy bullets hit the player.

var velocity := Vector2.ZERO
var damage := 1.0
var friendly := true
var pierce := 0            # extra enemies a friendly bullet may pass through
var radius := 4.0
var color := Config.C_PLAYER_BULLET
var style := ""            # sprite name; "" = default for this side (see _ready)
var _sprite: Sprite2D
var homing := false        # missiles steer towards the nearest enemy
var turn_rate := 4.5       # rad/s
var max_range := 0.0       # >0: despawn after travelling this many px (side lasers)
var homing_player := false # enemy SAM missiles steer towards the player
var burst_count := 0       # Flak Burst: shrapnel pieces spawned when this shell bursts (range end or hit)
var burst_damage := 1.0
var _travelled := 0.0

## Create and add a bullet to `parent` in one call.
## `sprite_style`: "bolt_cyan", "bolt_green", "orb_orange", "orb_magenta" (default by side if empty).
static func spawn(parent: Node, pos: Vector2, vel: Vector2, dmg: float, is_friendly: bool, pierce_count: int = 0, sprite_style: String = "") -> Bullet:
	var b := Bullet.new()
	b.position = pos
	b.velocity = vel
	b.damage = dmg
	b.friendly = is_friendly
	b.pierce = pierce_count
	b.style = sprite_style
	if not is_friendly:
		b.color = Config.C_ENEMY_BULLET
		b.radius = 5.0
	parent.add_child(b)
	return b

func _ready() -> void:
	monitorable = true
	monitoring = true
	collision_layer = Config.L_PLAYER_BULLET if friendly else Config.L_ENEMY_BULLET
	collision_mask = Config.L_ENEMY if friendly else Config.L_PLAYER
	var shape := CircleShape2D.new()
	shape.radius = radius
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	area_entered.connect(_on_area_entered)
	if not friendly:
		add_to_group("enemy_bullets")   # EMP clears this group
	rotation = velocity.angle() + PI / 2.0
	if style == "":
		style = "bolt_cyan" if friendly else "orb_orange"
	if style == "missile":
		material = Art.additive()       # drawn with vector shapes + glow in _draw()
	else:
		_sprite = Art.make_sprite(style)
	if _sprite:
		_sprite.material = Art.additive()    # glowing: light adds to the background
		add_child(_sprite)

func _physics_process(delta: float) -> void:
	if homing:
		_steer(delta)
	position += velocity * delta
	if max_range > 0.0:
		_travelled += velocity.length() * delta
		if _travelled > max_range:
			_burst()
			queue_free()
	if not Config.on_screen(position, 40.0):
		queue_free()

func _steer(delta: float) -> void:
	if homing_player:
		var p := get_tree().get_first_node_in_group("player") as Node2D
		if p:
			var want_p := position.direction_to(p.position)
			var diff_p := wrapf(want_p.angle() - velocity.angle(), -PI, PI)
			velocity = velocity.rotated(clampf(diff_p, -turn_rate * delta, turn_rate * delta))
			rotation = velocity.angle() + PI / 2.0
		return
	var best: Node2D = null
	var best_d := 520.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var d := position.distance_to((e as Node2D).position)
		if d < best_d and (e as Node2D).position.y < Config.SCREEN.y - 40.0:
			best_d = d
			best = e
	if best:
		var want := position.direction_to(best.position)
		var diff := wrapf(want.angle() - velocity.angle(), -PI, PI)
		velocity = velocity.rotated(clampf(diff, -turn_rate * delta, turn_rate * delta))
		rotation = velocity.angle() + PI / 2.0

func _on_area_entered(area: Area2D) -> void:
	if friendly and area is Enemy:
		# Lucky Strike: 7% crit chance per tier, crits deal x2.5 and spark gold.
		var crit := randf() < 0.07 * GameState.mod("crit")
		area.take_damage(damage * (2.5 if crit else 1.0))
		if crit:
			Burst.spawn_global(get_tree(), global_position, Color(1.0, 0.9, 0.2), 7, 150.0)
		else:
			Burst.spawn_global(get_tree(), global_position, Color(1.0, 0.85, 0.5), 3, 90.0)
		if pierce > 0:
			pierce -= 1
		else:
			_burst()
			queue_free()
	elif not friendly and area is Player:
		area.hurt(damage)
		queue_free()

## Flak shell burst: a ring of short-range shrapnel. Deferred because we may be in a physics callback.
func _burst() -> void:
	if burst_count <= 0:
		return
	var n := burst_count
	burst_count = 0
	var parent := get_parent()
	var at := position
	var dmg := burst_damage
	var spawn_ring := func() -> void:
		if not is_instance_valid(parent):
			return
		var off := randf() * TAU
		for i in n:
			var s := Bullet.spawn(parent, at, Vector2.from_angle(off + TAU * i / n) * 520.0, dmg, true, 0, "bolt_cyan")
			s.max_range = 110.0
		Burst.spawn_global(parent.get_tree(), at, Color(1.0, 0.75, 0.35), 8, 140.0)
	spawn_ring.call_deferred()

func _draw() -> void:
	if _sprite:
		return          # sprite handles the look; vector shapes below are the fallback
	if style == "missile":
		var glow := Art.tex("glow")
		if glow:
			draw_texture_rect(glow, Rect2(-14, -6, 28, 34), false, Color(1.0, 0.6, 0.2, 0.8))
		draw_rect(Rect2(-2, -9, 4, 14), Color(1, 0.95, 0.8))
		draw_colored_polygon(PackedVector2Array([Vector2(-2, -9), Vector2(2, -9), Vector2(0, -14)]), Color(1, 0.6, 0.3))
	elif friendly:
		draw_rect(Rect2(-1.8, -9, 3.6, 18), color)
	else:
		draw_circle(Vector2.ZERO, radius, color)
		draw_circle(Vector2.ZERO, radius * 0.5, Color(1, 0.9, 0.6))
