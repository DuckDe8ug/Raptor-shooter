class_name SecondaryWeapons
extends Node
## Hangar-bought secondary weapons, child of the Player. They fire while the trigger is held.
##   missiles   – homing, tiers: more missiles / faster / harder
##   side_laser – piercing pulses sideways (tier 2 adds forward diagonals)
##   rear_gun   – shoots backwards (tier 2: 3-way)
##   flak       – shells that burst into a shrapnel ring (tiers: more pieces, harder, faster)
##   arc        – chain lightning: hits the nearest enemy, then jumps to the next ones
##   wingman    – escort drones flanking the jet (T2: two drones, T3: double fire rate)
## Tiers come from GameState.mod("id").

const MISSILE_INTERVAL := [0.0, 1.5, 1.2, 1.0]
const MISSILE_COUNT := [0, 2, 2, 4]
const MISSILE_DAMAGE := [0.0, 5.0, 7.0, 8.0]
const LASER_INTERVAL := [0.0, 0.40, 0.32, 0.24]
const LASER_DAMAGE := [0.0, 1.0, 1.2, 1.5]

const FLAK_INTERVAL := [0.0, 1.4, 1.15, 0.9]
const FLAK_PIECES := [0, 8, 10, 12]
const FLAK_DAMAGE := [0.0, 1.0, 1.25, 1.5]
const ARC_INTERVAL := [0.0, 1.6, 1.3, 1.0]
const ARC_TARGETS := [0, 3, 4, 6]
const ARC_DAMAGE := [0.0, 3.0, 3.6, 4.4]
const ARC_RANGE := 330.0       # first target
const ARC_JUMP := 150.0        # each further jump

var player: Player
var _flak_cd := 0.6
var _arc_cd := 0.8
var _wing_cd := 0.2
var _drones: Array[Node2D] = []
var _missile_cd := 0.5
var _laser_cd := 0.3
var _rear_cd := 0.3

func _physics_process(delta: float) -> void:
	_update_drones(delta)
	_flak_cd -= delta
	_arc_cd -= delta
	_wing_cd -= delta
	_missile_cd -= delta
	_laser_cd -= delta
	_rear_cd -= delta
	if player == null or not player.is_firing():
		return
	var parent := player.bullets_parent
	var dmg_mult := 1.0 + 0.2 * GameState.mod("damage")
	var tier := GameState.mod("missiles")
	if tier > 0 and _missile_cd <= 0.0:
		_missile_cd = MISSILE_INTERVAL[tier]
		var n: int = MISSILE_COUNT[tier]
		for i in n:
			var side := -1.0 if i % 2 == 0 else 1.0
			var spread := (i / 2) * 0.35 + 0.35
			var b := Bullet.spawn(parent, player.position + Vector2(side * 16, 0), Vector2(side * sin(spread), -cos(spread)) * 420.0, MISSILE_DAMAGE[tier] * dmg_mult, true, 0, "missile")
			b.homing = true
		Sfx.play("missile", 80)
	tier = GameState.mod("side_laser")
	if tier > 0 and _laser_cd <= 0.0:
		_laser_cd = LASER_INTERVAL[tier]
		var dirs: Array = [Vector2.LEFT, Vector2.RIGHT]
		if tier >= 2:
			dirs += [Vector2(-0.8, -0.6), Vector2(0.8, -0.6)]
		for d in dirs:
			var b := Bullet.spawn(parent, player.position + d * 14.0, d * 900.0, LASER_DAMAGE[tier] * dmg_mult, true, 99, "bolt_green")
			b.max_range = 260.0
		Sfx.play("laser", 80)
	tier = GameState.mod("rear_gun")
	if tier > 0 and _rear_cd <= 0.0:
		_rear_cd = 0.3
		var angles: Array = [0.0] if tier == 1 else [-0.25, 0.0, 0.25]
		for a in angles:
			Bullet.spawn(parent, player.position + Vector2(0, 18), Vector2(sin(a), cos(a)) * 640.0, 0.8 * dmg_mult, true, 0, "bolt_cyan")
	_fire_new_secondaries(parent, dmg_mult)

func _fire_new_secondaries(parent: Node, dmg_mult: float) -> void:
	var tier := GameState.mod("flak")
	if tier > 0 and _flak_cd <= 0.0:
		_flak_cd = FLAK_INTERVAL[tier]
		var b := Bullet.spawn(parent, player.position + Vector2(0, -26), Vector2(0, -560), 2.0 * dmg_mult, true, 0, "orb_orange")
		b.max_range = 300.0
		b.burst_count = FLAK_PIECES[tier]
		b.burst_damage = FLAK_DAMAGE[tier] * dmg_mult
		Sfx.play("missile", 80)
	tier = GameState.mod("arc")
	if tier > 0 and _arc_cd <= 0.0:
		var chain := _arc_chain(ARC_TARGETS[tier])
		if not chain.is_empty():
			_arc_cd = ARC_INTERVAL[tier]
			var pts := PackedVector2Array([player.position + Vector2(0, -20)])
			for e in chain:
				pts.append(e.position)
				e.take_damage(ARC_DAMAGE[tier] * dmg_mult)
				e.stun_for(0.15)
			ArcFx.spawn(get_tree().get_first_node_in_group("effects"), pts)
			Sfx.play("laser", 80)
	tier = GameState.mod("wingman")
	if tier > 0 and _wing_cd <= 0.0:
		_wing_cd = 0.32 if tier < 3 else 0.16
		for d in _drones:
			Bullet.spawn(parent, d.global_position + Vector2(0, -10), Vector2(0, -820), 0.8 * dmg_mult, true, 0, "bolt_green")

## Nearest enemy within ARC_RANGE, then repeatedly the nearest unvisited one within ARC_JUMP.
func _arc_chain(count: int) -> Array:
	var out: Array = []
	var from := player.position
	var reach := ARC_RANGE
	for i in count:
		var best: Enemy = null
		var best_d := reach
		for e in get_tree().get_nodes_in_group("enemies"):
			if e in out or (e as Node2D).position.y < 0.0:
				continue
			var d := from.distance_to((e as Node2D).position)
			if d < best_d:
				best_d = d
				best = e
		if best == null:
			break
		out.append(best)
		from = best.position
		reach = ARC_JUMP
	return out

## Escort drones: created/removed to match the Wingman tier, they ease towards slots beside the jet.
func _update_drones(delta: float) -> void:
	if player == null:
		return
	var want := 0
	match GameState.mod("wingman"):
		1: want = 1
		2, 3: want = 2
	while _drones.size() < want:
		var d := Node2D.new()
		var s := Art.make_sprite("player", 0.22)
		if s:
			s.modulate = Color(0.75, 0.95, 1.0)
			d.add_child(s)
		var g := Art.make_glow(Color(0.4, 0.9, 1.0, 0.5), 30.0)
		if g:
			g.position = Vector2(0, 14)
			d.add_child(g)
		d.top_level = true
		d.global_position = player.global_position
		player.add_child(d)
		_drones.append(d)
	while _drones.size() > want:
		_drones.pop_back().queue_free()
	var t := Time.get_ticks_msec() / 1000.0
	for i in _drones.size():
		var side := -1.0 if i == 0 else 1.0
		var slot := player.global_position + Vector2(side * 58.0, 26.0 + sin(t * 3.0 + i) * 6.0)
		_drones[i].global_position = _drones[i].global_position.lerp(slot, minf(1.0, 8.0 * delta))
		_drones[i].visible = player.visible
