class_name Boss
extends Enemy
## Boss / mini-boss enemies with three HP phases (phase rises as HP drops: <66% and <33%).
##   0 MAST MOTHER   – radio-mast drone: aimed fans, rotating spiral, signal rings
##   1 IRON GULL     – flying-wing bomber: wide barrages, bullet curtains with a gap
##   2 RADAR DOME    – (mini) sweeping radar-beam bullet streams, then rings
##   3 DRONE CARRIER – (mini) launches scouts/divers, twin aimed bursts
##   4 LEVIATHAN     – armored zeppelin: turret volleys, fans, curtains
## HP is set per level by LevelDB. To add a boss: extend the tables below, add a _pattern_x() and
## a branch in _behave() (and a vector _draw_body() branch if you want a fallback look).

signal minion_spawned(enemy: Enemy)

const NAMES := ["MAST MOTHER", "IRON GULL", "RADAR DOME", "DRONE CARRIER", "LEVIATHAN"]
const SPRITES := ["boss_mast_mother", "boss_iron_gull", "mini_radar_dome", "mini_drone_carrier", "boss_zeppelin"]
const HOVER_Y := [235.0, 200.0, 205.0, 200.0, 235.0]
const SWAY := [150.0, 190.0, 60.0, 170.0, 120.0]
const SWAY_RATE := [0.6, 0.9, 0.5, 0.7, 0.35]

var boss_id := 0
var phase := 0                    # 0..2
var arrived := false
var _timer_a := 1.5
var _timer_b := 0.5
var _timer_c := 2.0
var _spiral := 0.0
var _turret := 0

## `hp_total` = absolute HP for this level (see LevelDB).
static func create_boss(id: int, hp_total: float, bullets: Node) -> Boss:
	var b := Boss.new()
	b.boss_id = id % NAMES.size()
	b.position = Vector2(Config.SCREEN.x / 2.0, -120.0)
	b.spawn_x = b.position.x
	b.bullets_parent = bullets
	b.hp = hp_total
	b.max_hp = hp_total
	b.sprite_name = SPRITES[b.boss_id]
	b.score_value = 3000 + 1500 * b.boss_id
	b.credit_value = 100 + 60 * b.boss_id
	match b.boss_id:
		0:
			b.radius = 70.0                              # central disc of the mast fortress
			b.sprite_offset = Vector2(0, -38)            # sprite centre is above the disc centre
		1:
			b.radius = 60.0
			b.hit_size = Vector2(200.0, 110.0)           # wide flying wing
		2:
			b.radius = 62.0
		3:
			b.radius = 60.0
			b.hit_size = Vector2(190.0, 130.0)
		4:
			b.radius = 70.0
			b.hit_size = Vector2(90.0, 220.0)
	return b

func is_boss() -> bool:
	return true

func boss_name() -> String:
	return NAMES[boss_id]

func take_damage(amount: float) -> void:
	if not arrived:
		return                     # invulnerable during the entrance
	super.take_damage(amount)
	if Engine.get_physics_frames() % 6 == 0:
		GameState.shake(2.5)       # light rumble while we pound on it

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _sprite and phase >= 1:
		_sprite.modulate = _sprite.modulate.lerp(Color(1.25, 0.85, 0.8), 0.25 * phase / 2.0)   # angry tint in later phases
	var ratio := hp / max_hp
	phase = 0 if ratio > 0.66 else (1 if ratio > 0.33 else 2)

func _behave(delta: float) -> void:
	var hover: float = HOVER_Y[boss_id]
	if not arrived:
		position.y += 90.0 * delta
		if position.y >= hover:
			arrived = true
		return
	position.x = Config.SCREEN.x / 2.0 + sin(t * SWAY_RATE[boss_id]) * SWAY[boss_id]
	position.y = hover + sin(t * 0.7) * 12.0
	var pd := delta * GameState.enemy_fire_scale()     # attack timers run faster deeper in the campaign
	match boss_id:
		0: _pattern_mast(pd)
		1: _pattern_gull(pd)
		2: _pattern_dome(pd)
		3: _pattern_carrier(pd)
		4: _pattern_leviathan(pd)

# --- helpers ---------------------------------------------------------------------

func _shoot_from(offset: Vector2, dir: Vector2, speed: float, style: String = "orb_orange") -> void:
	var dmg := 12.0 * GameState.enemy_damage_scale()
	Bullet.spawn(bullets_parent, position + offset, dir.normalized() * speed, dmg, false, 0, style)

func _ring(count: int, speed: float) -> void:
	var off := randf() * TAU
	for i in count:
		shoot(Vector2.from_angle(off + TAU * i / count), speed, -1.0, "orb_magenta")

## Bullet curtain across the screen leaving `gap_cols` columns open around a random gap.
func _curtain(y_offset: float, speed: float, gap_width: int = 1) -> void:
	var gap := randi_range(1, 9)
	for i in 11:
		if absi(i - gap) > gap_width:
			Bullet.spawn(bullets_parent, Vector2(25.0 + i * 49.0, position.y + y_offset), Vector2(0, speed), 12.0 * GameState.enemy_damage_scale(), false)

# --- patterns --------------------------------------------------------------------

## MAST MOTHER: fan every ~1.2 s; from phase 1 a spiral; from phase 2 signal rings too.
func _pattern_mast(delta: float) -> void:
	_timer_a -= delta
	if _timer_a <= 0.0:
		_timer_a = 1.4 - 0.2 * phase
		var base := _aim_at_player()
		for a in [-0.3, 0.0, 0.3]:
			shoot(base.rotated(a), 260.0)
	if phase >= 1:
		_timer_b -= delta
		if _timer_b <= 0.0:
			_timer_b = 0.11
			_spiral += 0.37
			shoot(Vector2.from_angle(_spiral), 190.0, -1.0, "orb_magenta")
			shoot(Vector2.from_angle(_spiral + PI), 190.0, -1.0, "orb_magenta")
	if phase >= 2:
		_timer_c -= delta
		if _timer_c <= 0.0:
			_timer_c = 2.6
			_ring(16, 160.0)

## IRON GULL: wide aimed fan; phase 1 adds a curtain with a gap; phase 2 is faster + streams.
func _pattern_gull(delta: float) -> void:
	_timer_a -= delta
	if _timer_a <= 0.0:
		_timer_a = 1.6 - 0.25 * phase
		var base := _aim_at_player()
		for i in 5:
			shoot(base.rotated((i - 2) * 0.22), 280.0)
	if phase >= 1:
		_timer_b -= delta
		if _timer_b <= 0.0:
			_timer_b = 2.4 - 0.4 * (phase - 1)
			_curtain(40.0, 170.0)
	if phase >= 2:
		_timer_c -= delta
		if _timer_c <= 0.0:
			_timer_c = 0.18
			shoot(_aim_at_player().rotated(randf_range(-0.12, 0.12)), 340.0)

## RADAR DOME: a rotating radar "beam" of bullets sweeps back and forth; later mirrored; then rings.
func _pattern_dome(delta: float) -> void:
	_timer_b -= delta
	if _timer_b <= 0.0:
		_timer_b = 0.13
		var ang := PI / 2.0 + sin(t * 1.3) * 0.95
		shoot(Vector2.from_angle(ang), 210.0)
		if phase >= 1:
			shoot(Vector2.from_angle(PI - ang), 210.0)
	_timer_a -= delta
	if _timer_a <= 0.0:
		_timer_a = 2.0 - 0.3 * phase
		shoot(_aim_at_player(), 270.0)
	if phase >= 2:
		_timer_c -= delta
		if _timer_c <= 0.0:
			_timer_c = 3.0
			_ring(14, 150.0)

## DRONE CARRIER: launches minions from its bays; twin aimed bursts from the fuselages.
func _pattern_carrier(delta: float) -> void:
	_timer_a -= delta
	if _timer_a <= 0.0:
		_timer_a = 1.5 - 0.2 * phase
		var d := _aim_at_player()
		for x in [-65.0, 65.0]:
			_shoot_from(Vector2(x, 40), d, 260.0)
	_timer_c -= delta
	if _timer_c <= 0.0:
		_timer_c = 4.2 - 0.9 * phase
		if get_tree().get_nodes_in_group("enemies").size() < 8:
			var kinds: Array = [Enemy.Kind.SCOUT, Enemy.Kind.SCOUT, Enemy.Kind.SCOUT]
			if phase >= 1:
				kinds = [Enemy.Kind.SCOUT, Enemy.Kind.DIVER, Enemy.Kind.DIVER]
			for i in kinds.size():
				var m := Enemy.create(kinds[i], position + Vector2((i - 1) * 55.0, 30.0), LevelDB.hp_scale(GameState.level, 0), bullets_parent)
				minion_spawned.emit(m)
	if phase >= 2:
		_timer_b -= delta
		if _timer_b <= 0.0:
			_timer_b = 2.2
			_ring(10, 170.0)

## LEVIATHAN: spine turrets fire aimed volleys in turn; phase 1 fans; phase 2 curtains + faster turrets.
func _pattern_leviathan(delta: float) -> void:
	_timer_a -= delta
	if _timer_a <= 0.0:
		_timer_a = 0.8 - 0.12 * phase
		_turret = (_turret + 1) % 4
		_shoot_from(Vector2(0, -60 + _turret * 40), _aim_at_player(), 270.0)
	if phase >= 1:
		_timer_b -= delta
		if _timer_b <= 0.0:
			_timer_b = 2.4
			var base := _aim_at_player()
			for i in 7:
				_shoot_from(Vector2(0, 110), base.rotated((i - 3) * 0.2), 240.0)
	if phase >= 2:
		_timer_c -= delta
		if _timer_c <= 0.0:
			_timer_c = 3.0
			_curtain(30.0, 160.0, 1)

# --- vector fallback look -------------------------------------------------------------

func _draw_body() -> void:
	var c := _body_color()
	match boss_id:
		0:
			draw_circle(Vector2.ZERO, 34.0, c.darkened(0.3))
			draw_circle(Vector2.ZERO, 22.0, c)
			draw_line(Vector2(0, -20), Vector2(0, -62), c.lightened(0.2), 4.0)
			for p in [Vector2(-44, -10), Vector2(44, -10), Vector2(-40, 26), Vector2(40, 26)]:
				draw_line(Vector2.ZERO, p, c.darkened(0.2), 5.0)
				draw_circle(p, 11.0, c.darkened(0.4))
		1:
			draw_colored_polygon(PackedVector2Array([Vector2(0, 40), Vector2(14, 10), Vector2(80, -4), Vector2(86, -24), Vector2(16, -22), Vector2(10, -42), Vector2(-10, -42), Vector2(-16, -22), Vector2(-86, -24), Vector2(-80, -4), Vector2(-14, 10)]), c)
		2:
			draw_circle(Vector2.ZERO, 55.0, c.darkened(0.3))
			draw_circle(Vector2.ZERO, 36.0, c.lightened(0.2))
		3:
			draw_rect(Rect2(-95, -45, 190, 90), c.darkened(0.2))
			draw_rect(Rect2(-95, -60, 30, 120), c)
			draw_rect(Rect2(65, -60, 30, 120), c)
		_:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.5, 1.0))
			draw_circle(Vector2.ZERO, 110.0, c.darkened(0.2))
			draw_set_transform(Vector2.ZERO)
