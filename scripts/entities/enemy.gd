class_name Enemy
extends Area2D
## Base enemy. One script, ten spawnable kinds (+2 spawned sub-kinds) selected by `kind`; each has its own
## movement/attack pattern in a _behave_*() method and its own silhouette in _draw_body().
## Bosses extend this class (see boss.gd) and override _behave() / _draw_body().

signal killed(enemy: Enemy)
signal spawned(enemy: Enemy)      # mines / splitlings created by this enemy (Level adds them)

## Order matters: LevelDB `mix` arrays index the first SPAWNABLE kinds. SPLITLING and MINE are only
## created by other enemies. Ground kinds (SAM, TANK, SNIPER) scroll with the terrain.
enum Kind { SCOUT, DIVER, GUNSHIP, JAMMER, HELI, SAM, TANK, SPLITTER, MINELAYER, SNIPER, SPLITLING, MINE }
const SPAWNABLE := 10
const KIND_NAMES := ["Scout drone", "Diver", "Gunship", "Jammer", "Strafer heli", "SAM launcher", "Shield tank", "Splitter", "Minelayer", "Sniper bunker", "Splitling", "Sea mine"]
## Base credit value per kind (before the per-level multiplier LevelDB.cm).
const BASE_CREDITS := [4.0, 6.0, 15.0, 22.0, 12.0, 18.0, 26.0, 10.0, 16.0, 14.0, 2.0, 1.0]
const GROUND_SPEED := 70.0        # matches ScrollingBackground.speed so ground units sit on the terrain

var shield_hp := 0.0              # TANK: frontal energy shield, absorbs hits until broken
var _aim := Vector2.DOWN          # SNIPER: locked firing direction
var _burst_left := 0              # HELI: shots left in the current burst
var _burst_cd := 0.0

var kind := Kind.SCOUT
var hp := 3.0
var max_hp := 3.0
var radius := 14.0
var hit_size := Vector2.ZERO      # if set, the hitbox is this rectangle instead of a circle
var sprite_name := ""              # texture in assets/sprites ("" or missing -> vector drawing)
var sprite_offset := Vector2.ZERO
var score_value := 100
var credit_value := 10
var bullets_parent: Node          # where this enemy's bullets go (set by Level)

var t := 0.0                      # seconds alive
var stun := 0.0                   # >0: disabled by EMP
var flash := 0.0                  # >0: hit flash
var spawn_x := 0.0
var _fire_timer := 1.0
var _state := 0
var _state_t := 0.0
var _dir := Vector2.DOWN
var _dying := false
var _sprite: Sprite2D              # null -> vector fallback
var _phase := 0.0                 # random phase offset so groups don't move in lockstep

## Builds an enemy of `k` at `pos`. hp_scale grows with level/wave.
static func create(k: Kind, pos: Vector2, hp_scale: float, bullets: Node) -> Enemy:
	var e := Enemy.new()
	e.kind = k
	e.position = pos
	e.spawn_x = pos.x
	e.bullets_parent = bullets
	e._configure(hp_scale)
	return e

func _configure(hp_scale: float) -> void:
	match kind:
		Kind.SCOUT:   # light drone: sine-wave descent, single shots
			hp = 3.0; radius = 16.0; score_value = 100; credit_value = 4; sprite_name = "enemy_scout"
		Kind.DIVER:   # kamikaze: hovers, locks on, then dives at the player
			hp = 4.0; radius = 14.0; score_value = 150; credit_value = 6; sprite_name = "enemy_diver"
		Kind.GUNSHIP: # strafes the top of the screen firing 3-way spreads
			hp = 14.0; radius = 22.0; score_value = 300; credit_value = 15; sprite_name = "enemy_gunship"
		Kind.JAMMER:  # slow emitter: rotating rings of signal bullets
			hp = 22.0; radius = 27.0; score_value = 400; credit_value = 22; sprite_name = "enemy_jammer"
		Kind.HELI:    # hovers, strafes sideways, fires aimed 3-round bursts, then leaves
			hp = 11.0; radius = 22.0; score_value = 250; credit_value = 12; sprite_name = "enemy_heli"
		Kind.SAM:     # ground launcher: telegraphs, then fires a slow homing missile
			hp = 16.0; radius = 22.0; score_value = 350; credit_value = 18; sprite_name = "enemy_sam"
		Kind.TANK:    # ground: frontal shield soaks hits until broken; double cannon shells
			hp = 24.0; radius = 24.0; score_value = 450; credit_value = 26; sprite_name = "enemy_tank"
		Kind.SPLITTER: # weaving drone cluster: bursts into 3 homing splitlings when destroyed
			hp = 9.0; radius = 22.0; score_value = 200; credit_value = 10; sprite_name = "enemy_splitter"
		Kind.MINELAYER: # slow plane that sows proximity mines behind it
			hp = 14.0; radius = 26.0; score_value = 300; credit_value = 16; sprite_name = "enemy_minelayer"
		Kind.SNIPER:  # ground bunker: red laser sight locks on, then one very fast shot
			hp = 12.0; radius = 20.0; score_value = 300; credit_value = 14; sprite_name = "enemy_sniper"
		Kind.SPLITLING:
			hp = 1.5; radius = 10.0; score_value = 50; credit_value = 2; sprite_name = "enemy_splitling"
		Kind.MINE:
			hp = 2.0; radius = 12.0; score_value = 40; credit_value = 1; sprite_name = "enemy_mine"
	hp *= hp_scale
	max_hp = hp
	if kind == Kind.TANK:
		shield_hp = hp * 0.6

func is_ground() -> bool:
	return kind in [Kind.SAM, Kind.TANK, Kind.SNIPER, Kind.MINE]

func _ready() -> void:
	add_to_group("enemies")
	collision_layer = Config.L_ENEMY
	collision_mask = 0              # bullets/player detect us, we don't need to detect them
	monitoring = false
	var cs := CollisionShape2D.new()
	if hit_size != Vector2.ZERO:
		var rect := RectangleShape2D.new()
		rect.size = hit_size
		cs.shape = rect
	else:
		var shape := CircleShape2D.new()
		shape.radius = radius
		cs.shape = shape
	add_child(cs)
	if is_ground():
		z_index = -1                # ground units draw under aircraft
	_build_visuals()
	_phase = randf() * TAU
	_fire_timer = randf_range(0.6, 1.6)

## Sprite + glow + trails per kind. Without a texture we keep _sprite == null and draw vectors.
func _build_visuals() -> void:
	if sprite_name == "":
		return
	_sprite = Art.make_sprite(sprite_name)
	if _sprite == null:
		return
	_sprite.material = Art.flash_material()
	_sprite.position = sprite_offset
	add_child(_sprite)
	match kind:
		Kind.GUNSHIP:      # two engine flames at the tail (up = behind us, we fly down)
			for x in [-10.0, 10.0]:
				var t := Art.make_trail(Color(1.0, 0.6, 0.25, 0.8), Vector2.UP, 12.0, 24, 70.0, 0.3)
				t.position = Vector2(x, -30)
				add_child(t)
		Kind.DIVER:        # fiery tail
			var t := Art.make_trail(Color(1.0, 0.55, 0.2, 0.9), Vector2.UP, 16.0, 30, 90.0, 0.35)
			t.position = Vector2(0, -34)
			add_child(t)
		Kind.JAMMER:       # pulsing emitter glow
			var g := Art.make_glow(Color(1.0, 0.6, 0.2, 0.5), 70.0)
			g.name = "EmitterGlow"
			add_child(g)
		Kind.MINELAYER:    # twin prop exhaust
			for x in [-22.0, 22.0]:
				var tr := Art.make_trail(Color(0.8, 0.8, 0.8, 0.35), Vector2.UP, 10.0, 16, 50.0, 0.4)
				tr.position = Vector2(x, -10)
				add_child(tr)
		Kind.SPLITLING:
			var tr2 := Art.make_trail(Color(1.0, 0.4, 0.2, 0.8), Vector2.UP, 9.0, 18, 70.0, 0.25)
			tr2.position = Vector2(0, -12)
			add_child(tr2)
		Kind.MINE:         # blinking arming light
			var g2 := Art.make_glow(Color(1.0, 0.2, 0.1, 0.6), 34.0)
			g2.name = "EmitterGlow"
			add_child(g2)

func is_boss() -> bool:
	return false

func stun_for(seconds: float) -> void:
	stun = maxf(stun, seconds)

func take_damage(amount: float) -> void:
	if _dying:
		return
	# Radar lock makes every hit stronger.
	amount *= 1.5 if GameState.radar_time > 0.0 else 1.0
	if shield_hp > 0.0:            # TANK shield soaks the hit (EMP stun drops it: hits go straight through)
		if stun <= 0.0:
			shield_hp -= amount
			flash = 0.04
			Sfx.play("shield_hit", 60)
			return
	hp -= amount
	flash = 0.08
	Sfx.play("hit", 50)
	if hp <= 0.0:
		_dying = true
		_die.call_deferred()   # deferred: we may be inside a physics callback

func _die() -> void:
	if kind == Kind.SPLITTER:      # burst into three splitlings
		for i in 3:
			var s := Enemy.create(Kind.SPLITLING, position + Vector2.from_angle(TAU * i / 3.0 - PI / 2.0) * 18.0, maxf(1.0, max_hp / 9.0), bullets_parent)
			s._dir = Vector2.from_angle(TAU * i / 3.0 + PI / 2.0)
			spawned.emit(s)
	killed.emit(self)
	queue_free()

func _physics_process(delta: float) -> void:
	t += delta
	flash = maxf(0.0, flash - delta)
	_update_sprite()
	if stun > 0.0:
		stun -= delta
	else:
		_behave(delta)
	if position.y > Config.SCREEN.y + 60.0 or position.y < -140.0 or absf(position.x - Config.SCREEN.x / 2.0) > Config.SCREEN.x:
		queue_free()      # left the playfield without dying
	queue_redraw()

func _update_sprite() -> void:
	if _sprite == null:
		return
	(_sprite.material as ShaderMaterial).set_shader_parameter("flash", clampf(flash / 0.08, 0.0, 1.0))
	var tint := Color.WHITE
	if stun > 0.0:
		tint = Color(0.55, 0.7, 1.2) if int(t * 16.0) % 2 == 0 else Color(0.8, 0.9, 1.0)   # EMP: flickering blue
	elif kind == Kind.DIVER and _state == 1 and int(_state_t * 12.0) % 2 == 0:
		tint = Color(1.4, 1.0, 0.5)                                                         # lock-on telegraph
	elif kind == Kind.SAM and _fire_timer < 0.6 and int(t * 14.0) % 2 == 0:
		tint = Color(1.5, 0.9, 0.6)                                                         # launch telegraph
	elif kind == Kind.MINE and _state_t > 2.4 and int(t * 16.0) % 2 == 0:
		tint = Color(1.6, 0.6, 0.5)                                                         # about to blow
	_sprite.modulate = tint
	var glow := get_node_or_null("EmitterGlow") as Sprite2D
	if glow:
		var pulse := fmod(t, 3.0) / 3.0
		glow.modulate.a = 0.3 + (0.6 * (pulse - 0.7) / 0.3 if pulse > 0.7 else 0.0)

# --- behaviours -------------------------------------------------------------

func _behave(delta: float) -> void:
	match kind:
		Kind.SCOUT: _behave_scout(delta)
		Kind.DIVER: _behave_diver(delta)
		Kind.GUNSHIP: _behave_gunship(delta)
		Kind.JAMMER: _behave_jammer(delta)
		Kind.HELI: _behave_heli(delta)
		Kind.SAM: _behave_sam(delta)
		Kind.TANK: _behave_tank(delta)
		Kind.SPLITTER: _behave_splitter(delta)
		Kind.MINELAYER: _behave_minelayer(delta)
		Kind.SNIPER: _behave_sniper(delta)
		Kind.SPLITLING: _behave_splitling(delta)
		Kind.MINE: _behave_mine(delta)

func _behave_scout(delta: float) -> void:
	position.y += 110.0 * delta
	position.x = spawn_x + sin(t * 2.0 + _phase) * 60.0
	_fire_timer -= delta * GameState.enemy_fire_scale()
	if _fire_timer <= 0.0 and position.y < 600.0:
		_fire_timer = 2.2
		shoot(Vector2.DOWN, 230.0)

func _behave_diver(delta: float) -> void:
	_state_t += delta
	match _state:
		0:   # fly in
			position.y += 220.0 * delta
			if position.y >= 130.0 + _phase * 10.0:
				_state = 1
				_state_t = 0.0
		1:   # telegraph: flashing red while locking on
			if _state_t > 0.9:
				var p := get_tree().get_first_node_in_group("player") as Node2D
				_dir = (p.position - position).normalized() if p else Vector2.DOWN
				_state = 2
		2:   # dive
			position += _dir * 430.0 * delta
			rotation = _dir.angle() - PI / 2.0

func _behave_gunship(delta: float) -> void:
	if position.y < 140.0 + _phase * 8.0:
		position.y += 120.0 * delta                   # fly in
	else:
		if _state == 0:
			_state = 1 if randf() < 0.5 else -1       # strafe direction (+1 right, -1 left)
		position.x += _state * 70.0 * delta
		if position.x > Config.SCREEN.x - 50.0:
			_state = -1
		elif position.x < 50.0:
			_state = 1
		if t > 14.0:
			position.y += 60.0 * delta                # eventually drifts off
	_fire_timer -= delta * GameState.enemy_fire_scale()
	if _fire_timer <= 0.0:
		_fire_timer = 1.7
		var base := _aim_at_player()
		for a in [-0.28, 0.0, 0.28]:
			shoot(base.rotated(a), 250.0)

func _behave_jammer(delta: float) -> void:
	position.y += (45.0 if position.y < 200.0 else 18.0) * delta
	position.x = spawn_x + sin(t * 0.8 + _phase) * 40.0
	_fire_timer -= delta * GameState.enemy_fire_scale()
	if _fire_timer <= 0.0:
		_fire_timer = 3.0
		var offset := randf() * TAU
		for i in 12:
			shoot(Vector2.from_angle(offset + TAU * i / 12.0), 150.0, -1.0, "orb_magenta")

func _behave_heli(delta: float) -> void:
	_state_t += delta
	if _state == 0:                                   # fly in to a hover line
		position.y += 150.0 * delta
		if position.y >= 150.0 + _phase * 14.0:
			_state = 1 if randf() < 0.5 else -1
	elif t < 13.0:                                    # strafe
		position.x += _state * 95.0 * delta
		position.y += sin(t * 2.0) * 10.0 * delta
		if position.x > Config.SCREEN.x - 50.0:
			_state = -1
		elif position.x < 50.0:
			_state = 1
	else:                                             # leave
		position.y += 160.0 * delta
	rotation = -_state * 0.12 if _state != 0 else 0.0
	_fire_timer -= delta * GameState.enemy_fire_scale()
	if _fire_timer <= 0.0 and _state != 0:
		_fire_timer = 2.4
		_burst_left = 3
	_burst_cd -= delta
	if _burst_left > 0 and _burst_cd <= 0.0:          # 3-round burst, 0.12 s apart
		_burst_left -= 1
		_burst_cd = 0.12
		shoot(_aim_at_player(), 300.0)

func _behave_sam(delta: float) -> void:
	position.y += GROUND_SPEED * delta
	_fire_timer -= delta * GameState.enemy_fire_scale()
	if _fire_timer <= 0.0 and position.y > 40.0 and position.y < 680.0:
		_fire_timer = 3.6
		var b := Bullet.spawn(bullets_parent, position + Vector2(0, 20), _aim_at_player() * 190.0, 16.0 * GameState.enemy_damage_scale(), false, 0, "missile")
		b.homing_player = true
		b.turn_rate = 1.5
		b.max_range = 900.0
		Sfx.play("missile", 80)

func _behave_tank(delta: float) -> void:
	position.y += (GROUND_SPEED - 12.0) * delta       # crawls "up" the road a little
	position.x += sin(t * 0.6 + _phase) * 12.0 * delta
	_fire_timer -= delta * GameState.enemy_fire_scale()
	if _fire_timer <= 0.0 and position.y > 30.0 and position.y < 720.0:
		_fire_timer = 2.1
		var dir := _aim_at_player()
		for off in [-8.0, 8.0]:
			Bullet.spawn(bullets_parent, position + dir.orthogonal() * off + dir * 30.0, dir * 260.0, 18.0 * GameState.enemy_damage_scale(), false, 0, "orb_orange")
		Sfx.play("enemy_shot", 80)

func _behave_splitter(delta: float) -> void:
	position.y += 95.0 * delta
	position.x = spawn_x + sin(t * 1.4 + _phase) * 80.0
	rotation = sin(t * 1.4 + _phase) * 0.3
	_fire_timer -= delta * GameState.enemy_fire_scale()
	if _fire_timer <= 0.0 and position.y < 600.0:
		_fire_timer = 2.6
		var base := _aim_at_player()
		for a in [-0.15, 0.15]:
			shoot(base.rotated(a), 220.0)

func _behave_splitling(delta: float) -> void:
	# Scatter outwards briefly, then home loosely on the player.
	if t < 0.45:
		position += _dir * 180.0 * delta
	else:
		var want := _aim_at_player()
		_dir = _dir.lerp(want, minf(1.0, 2.2 * delta)).normalized()
		position += _dir * 230.0 * delta
	rotation = _dir.angle() - PI / 2.0

func _behave_minelayer(delta: float) -> void:
	position.y += 75.0 * delta
	position.x = spawn_x + sin(t * 0.5 + _phase) * 50.0
	_fire_timer -= delta
	if _fire_timer <= 0.0 and position.y > 20.0 and position.y < 640.0:
		_fire_timer = 1.15
		var m := Enemy.create(Kind.MINE, position + Vector2(0, -26), maxf(1.0, max_hp / 14.0), bullets_parent)
		spawned.emit(m)

func _behave_mine(delta: float) -> void:
	_state_t += delta
	position.y += GROUND_SPEED * 0.6 * delta          # drifts slowly
	var p := get_tree().get_first_node_in_group("player") as Node2D
	var near := p != null and p.position.distance_to(position) < 85.0
	if _state_t > 3.2 or (near and _state_t > 0.6):
		_dying = true                                 # detonates: ring of shrapnel, no loot
		var off := randf() * TAU
		for i in 8:
			shoot(Vector2.from_angle(off + TAU * i / 8.0), 170.0, 10.0 * GameState.enemy_damage_scale(), "orb_magenta")
		Burst.spawn_global(get_tree(), global_position, Color(1.0, 0.5, 0.2), 10, 160.0)
		queue_free()

func _behave_sniper(delta: float) -> void:
	position.y += GROUND_SPEED * delta
	_state_t += delta
	if position.y < 60.0 or position.y > 700.0:
		return
	match _state:
		0:   # idle / reload, barrel tracks the player
			_aim = _aim_at_player()
			if _state_t > 1.6:
				_state = 1
				_state_t = 0.0
		1:   # laser sight, still tracking
			if _state_t < 0.9:
				_aim = _aim_at_player()
			if _state_t > 1.2:                           # locked for the last 0.3 s, then fire
				shoot(_aim, 640.0, 20.0 * GameState.enemy_damage_scale(), "orb_magenta")
				_state = 0
				_state_t = 0.0
	if _sprite:
		_sprite.rotation = _aim.angle() - PI / 2.0

# --- helpers ---------------------------------------------------------------

func shoot(dir: Vector2, speed: float, dmg: float = -1.0, style: String = "orb_orange") -> void:
	if dmg < 0.0:
		dmg = 12.0 * GameState.enemy_damage_scale()      # enemy bullets hit a bit harder deeper into the campaign
	Bullet.spawn(bullets_parent, position, dir.normalized() * speed * (1.0 + 0.02 * (GameState.level - 1)), dmg, false, 0, style)
	Sfx.play("enemy_shot", 80)

func _aim_at_player() -> Vector2:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	return (p.position - position).normalized() if p else Vector2.DOWN

# --- drawing ---------------------------------------------------------------

func _draw() -> void:
	if _sprite == null:
		_draw_body()      # vector fallback
	_draw_health_bar()
	if kind == Kind.SNIPER and _state == 1:
		var locked := _state_t >= 0.9
		draw_line(_aim * 30.0, _aim * 1100.0, Color(1, 0.15, 0.1, 0.85 if locked else 0.35), 2.0 if locked else 1.0)
	if kind == Kind.TANK and shield_hp > 0.0 and stun <= 0.0:
		var a := 0.35 + 0.25 * sin(t * 6.0)
		draw_arc(Vector2(0, 6), radius + 8.0, 0.25, PI - 0.25, 20, Color(0.4, 0.9, 1.0, a), 3.0)
	if stun > 0.0:                      # EMP stun: crackling arcs
		for i in 3:
			var a := randf() * TAU
			draw_line(Vector2.from_angle(a) * radius * 0.4, Vector2.from_angle(a + 0.4) * radius * 1.2, Config.C_EMP.lightened(0.5), 2.0)
	if GameState.radar_time > 0.0:      # radar lock brackets
		var r := radius + 6.0
		var c := Config.C_RADAR
		for sx in [-1, 1]:
			for sy in [-1, 1]:
				draw_polyline(PackedVector2Array([Vector2(sx * r, sy * (r - 7)), Vector2(sx * r, sy * r), Vector2(sx * (r - 7), sy * r)]), c, 2.0)

func _body_color() -> Color:
	var c := Config.C_ENEMY
	if kind == Kind.DIVER and _state == 1 and int(_state_t * 12.0) % 2 == 0:
		c = Color(1, 0.9, 0.3)
	if stun > 0.0:
		c = c.lerp(Config.C_EMP, 0.6)
	return c.lerp(Color.WHITE, 0.8) if flash > 0.0 else c

func _draw_body() -> void:
	var c := _body_color()
	match kind:
		Kind.SCOUT:   # small quad-rotor drone
			draw_colored_polygon(PackedVector2Array([Vector2(0, 14), Vector2(12, -8), Vector2(0, -3), Vector2(-12, -8)]), c)
			draw_circle(Vector2(-12, -8), 4.0, c.darkened(0.3))
			draw_circle(Vector2(12, -8), 4.0, c.darkened(0.3))
		Kind.DIVER:   # dart
			draw_colored_polygon(PackedVector2Array([Vector2(0, 16), Vector2(10, -10), Vector2(0, -4), Vector2(-10, -10)]), c)
			draw_line(Vector2(0, 16), Vector2(0, -2), Color(1, 0.8, 0.5), 2.0)
		Kind.GUNSHIP:   # fixed-wing aircraft
			draw_colored_polygon(PackedVector2Array([Vector2(0, 22), Vector2(8, 4), Vector2(30, -8), Vector2(30, -14), Vector2(8, -10), Vector2(6, -22), Vector2(-6, -22), Vector2(-8, -10), Vector2(-30, -14), Vector2(-30, -8), Vector2(-8, 4)]), c)
			draw_circle(Vector2(0, 6), 5.0, c.darkened(0.5))
		Kind.JAMMER:   # hexagonal emitter with pulsing signal arcs
			var hex := PackedVector2Array()
			for i in 6:
				hex.append(Vector2.from_angle(TAU * i / 6.0 + PI / 6.0) * radius)
			draw_colored_polygon(hex, c.darkened(0.2))
			draw_circle(Vector2.ZERO, 7.0, c)
			var pulse := fmod(t, 3.0) / 3.0
			if pulse > 0.75:    # telegraph the coming ring
				draw_arc(Vector2.ZERO, radius + (pulse - 0.75) * 120.0, 0, TAU, 24, Color(1, 0.7, 0.3, 0.8), 2.0)

func _draw_health_bar() -> void:
	if max_hp > 8.0 and not is_boss():    # tougher enemies show a small bar
		var w := radius * 2.0
		var y := radius + 6.0
		draw_rect(Rect2(-w / 2.0, y, w, 3.0), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-w / 2.0, y, w * clampf(hp / max_hp, 0.0, 1.0), 3.0), Config.C_ENEMY)
