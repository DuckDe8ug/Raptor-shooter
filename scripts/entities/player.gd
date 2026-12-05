class_name Player
extends Area2D
## The player's ship: movement, auto-aimed-forward cannon, shield/hull, EMP bomb.
## Stats come from GameState (cannon level, upgrades, shield, hull, EMP charges).

signal emp_fired(pos: Vector2)
signal hurt_taken
signal died
signal bomb_fired(pos: Vector2)

const BASE_SPEED := 330.0
const BASE_FIRE_INTERVAL := 0.17
const BULLET_SPEED := 760.0
const SHIELD_REGEN_DELAY := 2.5   # seconds without damage before shield recharges
const SHIELD_REGEN_RATE := 6.0    # shield points / second
const INVULN_AFTER_HIT := 0.5
const EMP_COOLDOWN := 1.0
const MARGIN := 24.0

## Shot patterns per cannon level: [x offset, angle in degrees from straight up].
const PATTERNS := {
	1: [[0, 0]],
	2: [[-8, 0], [8, 0]],
	3: [[0, 0], [-12, -7], [12, 7]],
	4: [[-8, 0], [8, 0], [-14, -9], [14, 9]],
	5: [[0, 0], [-10, 0], [10, 0], [-16, -10], [16, 10]],
}

var bullets_parent: Node          # set by Level; where bullets are added
var _fire_cd := 0.0
var _since_hit := 99.0
var _invuln := 0.0
var _emp_cd := 0.0
var _dead := false
var _tilt := 0.0
var _sprite: Sprite2D     # null -> vector fallback in _draw()
var _hit_flash := 0.0
var _bomb_cd := 0.0
var _secondary: SecondaryWeapons

func _ready() -> void:
	add_to_group("player")
	collision_layer = Config.L_PLAYER
	collision_mask = Config.L_ENEMY | Config.L_PICKUP
	var shape := CircleShape2D.new()
	shape.radius = 14.0
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	area_entered.connect(_on_area_entered)
	_build_visuals()
	_secondary = SecondaryWeapons.new()
	_secondary.player = self
	add_child(_secondary)

## Sprite, soft glow and twin engine trails. If the texture is missing, _draw() draws vectors.
## Frames: player / player_bank_left / player_bank_right, plus player_damaged* below 35% hull.
## Bank frames are chosen from horizontal tilt (velocity). Hit flash and engine glow stay on.
func _build_visuals() -> void:
	_sprite = Art.make_sprite("player")
	if _sprite == null:
		return
	_sprite.material = Art.flash_material()
	var halo := Art.make_glow(Color(0.3, 0.7, 1.0, 0.22), 140.0)
	if halo:
		add_child(halo)
	add_child(_sprite)
	for x in [-6.0, 6.0]:    # engine nozzles sit at the tail of the (now larger) jet
		var trail := Art.make_trail(Color(0.5, 0.8, 1.0, 0.9), Vector2.DOWN, 18.0, 36, 110.0, 0.3)
		trail.position = Vector2(x, 50)
		add_child(trail)
		var core := Art.make_glow(Color(0.7, 0.9, 1.0, 0.9), 18.0)
		if core:
			core.position = Vector2(x, 52)
			add_child(core)

func _physics_process(delta: float) -> void:
	if _dead:
		return
	_move(delta)
	_fire_cd -= delta
	_emp_cd -= delta
	_bomb_cd -= delta
	_invuln -= delta
	_since_hit += delta
	if Input.is_action_pressed("shoot") and _fire_cd <= 0.0:
		_fire()
	if Input.is_action_just_pressed("emp"):
		_try_emp()
	if Input.is_action_just_pressed("megabomb"):
		_try_megabomb()
	_regen_shield(delta)
	_update_sprite(delta)
	GameState.radar_time = maxf(0.0, GameState.radar_time - delta)
	queue_redraw()

func _update_sprite(delta: float) -> void:
	if _sprite == null:
		return
	_hit_flash = maxf(0.0, _hit_flash - delta)
	(_sprite.material as ShaderMaterial).set_shader_parameter("flash", _hit_flash / 0.15)
	# Bank frames from horizontal velocity (_tilt follows input); damaged swap below 35% hull.
	var damaged := GameState.hull / maxf(1.0, GameState.max_hull) <= 0.35
	var frame := "player_damaged" if damaged else "player"
	if _tilt < -0.28:
		frame += "_bank_left"
	elif _tilt > 0.28:
		frame += "_bank_right"
	var tex := Art.tex(frame)
	if tex:
		_sprite.texture = tex
	_sprite.rotation = _tilt * 0.06                                   # leftover yaw; roll is in the frame
	_sprite.scale = Vector2.ONE * Art.SPRITE_SCALE
	# Invulnerability flicker.
	_sprite.visible = not (_invuln > 0.0 and int(_invuln * 20.0) % 2 == 0)

func _move(delta: float) -> void:
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var speed := BASE_SPEED * (1.0 + 0.10 * GameState.mod("speed"))
	position += dir * speed * delta
	position.x = clampf(position.x, MARGIN, Config.SCREEN.x - MARGIN)
	position.y = clampf(position.y, 120.0, Config.SCREEN.y - MARGIN)
	_tilt = lerpf(_tilt, dir.x, minf(1.0, 10.0 * delta))

func _fire() -> void:
	_fire_cd = BASE_FIRE_INTERVAL / (1.0 + 0.15 * GameState.mod("fire_rate"))
	var dmg := 1.0 * (1.0 + 0.20 * GameState.mod("damage"))
	var pierce := GameState.mod("pierce")
	var shots: Array = PATTERNS[GameState.cannon_level].duplicate()
	for i in GameState.mod("wing_guns"):          # each stack adds a pair further out
		shots.append([-28 - 8 * i, 0])
		shots.append([28 + 8 * i, 0])
	for s in shots:
		var ang := deg_to_rad(float(s[1]))
		var vel := Vector2(sin(ang), -cos(ang)) * BULLET_SPEED
		Bullet.spawn(bullets_parent, position + Vector2(s[0], -16), vel, dmg, true, pierce, "bolt_green" if GameState.radar_time > 0.0 else "bolt_cyan")
	Sfx.play("shoot", 60)

func is_firing() -> bool:
	return not _dead and Input.is_action_pressed("shoot")

func _try_emp() -> void:
	if GameState.emp_charges <= 0 or _emp_cd > 0.0:
		return
	GameState.emp_charges -= 1
	GameState.stats_changed.emit()
	_emp_cd = EMP_COOLDOWN
	_invuln = maxf(_invuln, 0.6)    # brief grace while the pulse expands
	GameState.shake(11.0)
	emp_fired.emit(global_position)

## Mega bomb: needs the Bomb Bay upgrade and a bomb in stock. Effect is handled by MegaBlast.
func _try_megabomb() -> void:
	if GameState.mod("megabomb") == 0 or GameState.bomb_charges <= 0 or _bomb_cd > 0.0:
		return
	GameState.bomb_charges -= 1
	GameState.stats_changed.emit()
	_bomb_cd = 2.0
	_invuln = maxf(_invuln, 1.0)
	bomb_fired.emit(global_position)

func _regen_shield(delta: float) -> void:
	if _since_hit > SHIELD_REGEN_DELAY and GameState.shield < GameState.max_shield:
		var rate := SHIELD_REGEN_RATE * (1.0 + 0.5 * GameState.mod("shield_regen"))
		GameState.shield = minf(GameState.max_shield, GameState.shield + rate * delta)
	# Nano Repair: slow hull regeneration after a few quiet seconds (0.6 hull/s per tier).
	var nano := GameState.mod("nano")
	if nano > 0 and _since_hit > 3.0 and GameState.hull < GameState.max_hull:
		GameState.hull = minf(GameState.max_hull, GameState.hull + 0.6 * nano * delta)

## Damage goes to the shield first, then the hull.
func hurt(amount: float) -> void:
	if _dead or _invuln > 0.0:
		return
	_since_hit = 0.0
	_invuln = INVULN_AFTER_HIT
	amount *= 1.0 - 0.08 * GameState.mod("plating")     # Reactive Plating: -8% damage per tier
	var leftover := amount
	if GameState.shield > 0.0:
		var absorbed := minf(GameState.shield, amount)
		GameState.shield -= absorbed
		leftover -= absorbed
	if leftover > 0.0:
		GameState.hull -= leftover
	_hit_flash = 0.15
	GameState.shake(7.0)
	Sfx.play("hurt" if leftover > 0.0 else "shield_hit", 80)
	hurt_taken.emit()
	GameState.stats_changed.emit()
	if GameState.hull <= 0.0 and GameState.kits > 0:
		GameState.kits -= 1                                  # Repair Kit: auto-revive at half hull
		GameState.hull = GameState.max_hull * 0.5
		GameState.shield = GameState.max_shield
		_invuln = 2.0
		GameState.shake(14.0)
		GameState.stats_changed.emit()
		return
	if GameState.hull <= 0.0:
		_dead = true
		hide()
		died.emit()

func _on_area_entered(area: Area2D) -> void:
	if area is Pickup:
		area.collect()
	elif area is Enemy and not (area as Enemy).is_boss():
		hurt(20.0)                       # ramming a small enemy hurts both
		(area as Enemy).take_damage(6.0)
	elif area is Enemy:
		hurt(30.0)

func _draw() -> void:
	if _sprite:
		_draw_shield()   # sprite is a child node; only the shield bubble is drawn here
		return
	# Invulnerability flicker.
	if _invuln > 0.0 and int(_invuln * 20.0) % 2 == 0:
		return
	var w := 1.0 - absf(_tilt) * 0.25
	var body := PackedVector2Array([Vector2(0, -22), Vector2(10 * w, 6), Vector2(5, 14), Vector2(-5, 14), Vector2(-10 * w, 6)])
	var wings := PackedVector2Array([Vector2(0, -4), Vector2(24 * w, 14), Vector2(8, 12), Vector2(-8, 12), Vector2(-24 * w, 14)])
	draw_colored_polygon(wings, Config.C_PLAYER.darkened(0.45))
	draw_colored_polygon(body, Config.C_PLAYER)
	draw_circle(Vector2(0, -6), 3.5, Color(0.1, 0.2, 0.3))
	# Engine flame.
	var flame := 8.0 + randf() * 6.0
	draw_colored_polygon(PackedVector2Array([Vector2(-4, 14), Vector2(4, 14), Vector2(0, 14 + flame)]), Color(1.0, 0.7, 0.2))
	_draw_shield(26.0)

func _draw_shield(radius: float = 50.0) -> void:
	if GameState.shield > 0.0:
		var a := 0.15 + 0.25 * GameState.shield / maxf(1.0, GameState.max_shield)
		draw_circle(Vector2.ZERO, radius, Color(0.3, 0.6, 1.0, a * 0.25))
		draw_arc(Vector2.ZERO, radius, 0, TAU, 40, Color(0.4, 0.8, 1.0, a), 2.0)
