class_name WaveDirector
extends Node
## Generates and spawns a steady stream of enemies for one wave of a level.
## A wave = a series of small "groups" (same kind, spaced out) scheduled across WAVE_DURATION seconds,
## with a gap between groups that shrinks as intensity grows. Group sizes are capped, so there are
## neither long empty gaps nor sudden spikes. Emits `spawn_requested` with a ready Enemy.

signal spawn_requested(enemy: Enemy)

const WAVE_DURATION := 30.0

var bullets_parent: Node
var _queue: Array = []     # pending spawns: [time, kind, x]
var _clock := 0.0
var _hp_scale := 1.0
var expected_credit_value := 0.0   # sum of credit values of this wave (balance tool)

## `level` = level number (1-based), `wave` = 0-based index, `total` = waves in this level.
func start_wave(level: int, wave: int, total: int) -> void:
	_queue.clear()
	_clock = 0.0
	expected_credit_value = 0.0
	var def := LevelDB.get_def(level)
	var mix: Array = def["mix"]
	var inten := LevelDB.intensity(level, wave, total)
	_hp_scale = LevelDB.hp_scale(level, wave)
	var t := 0.4
	while t < WAVE_DURATION:
		var kind := _pick_kind(mix, wave)
		var count := _group_size(kind, inten)
		var x := randf_range(80.0, Config.SCREEN.x - 80.0)
		var step := randf_range(-45.0, 45.0)
		var gap := 0.5 if kind == Enemy.Kind.SCOUT else 0.9
		if kind in [Enemy.Kind.SAM, Enemy.Kind.TANK, Enemy.Kind.SNIPER]:
			gap = 1.6           # ground units: spaced along the road
		for i in count:
			_queue.append([t + i * gap, kind, clampf(x + step * i, 40.0, Config.SCREEN.x - 40.0)])
			expected_credit_value += _credit_value(kind)
		# Next group starts after a short, intensity-dependent pause; groups may overlap slightly.
		t += count * gap * 0.55 + lerpf(2.0, 0.55, inten)
	_queue.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])

func is_finished() -> bool:
	return _queue.is_empty()

func _process(delta: float) -> void:
	if _queue.is_empty():
		return
	_clock += delta
	while not _queue.is_empty() and _queue[0][0] <= _clock:
		var s: Array = _queue.pop_front()
		spawn_requested.emit(Enemy.create(s[1], Vector2(s[2], -30.0), _hp_scale, bullets_parent))

func _pick_kind(mix: Array, wave: int) -> Enemy.Kind:
	var weights: Array = mix.duplicate()
	if wave == 0:                 # open each level gently: no jammers / tanks in the first wave
		weights[3] = 0
		if weights.size() > 6:
			weights[6] = 0
	var total := 0.0
	for w in weights:
		total += float(w)
	var r := randf() * total
	for i in weights.size():
		r -= float(weights[i])
		if r <= 0.0:
			return i as Enemy.Kind
	return Enemy.Kind.SCOUT

func _group_size(kind: Enemy.Kind, inten: float) -> int:
	match kind:
		Enemy.Kind.SCOUT: return randi_range(3, 4) + int(inten * 2.0)
		Enemy.Kind.DIVER: return randi_range(2, 3) + int(inten * 1.5)
		Enemy.Kind.GUNSHIP: return 1 + (1 if inten > 0.55 and randf() < 0.5 else 0)
		Enemy.Kind.HELI, Enemy.Kind.SPLITTER, Enemy.Kind.SNIPER: return 1 + (1 if inten > 0.4 and randf() < 0.5 else 0)
		_: return 1

func _credit_value(kind: Enemy.Kind) -> float:
	return Enemy.BASE_CREDITS[kind]
