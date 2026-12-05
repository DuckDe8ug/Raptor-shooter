class_name Level
extends Node2D
## One sortie. Expects GameState.begin_sortie(level_number) to have been called (the level map does).
##
## Flow:  INTRO -> WAVE (x def.waves, flowing straight into each other) -> BOSS -> VICTORY
##        Player death or aborting -> OVER.   Both end with GameState.finish_sortie() + an EndScreen.
## Overlays pause the SceneTree; they use PROCESS_MODE_ALWAYS to stay interactive.

enum State { INTRO, WAVE, BOSS, OVER, VICTORY }

const MAP_SCENE := "res://scenes/level_map.tscn"
const HANGAR_SCENE := "res://scenes/hangar.tscn"
const LEVEL_SCENE := "res://scenes/level.tscn"
const STRAGGLER_TIMEOUT := 10.0    # next wave starts anyway after this long once spawning is done
const NEXT_WAVE_DELAY := 1.0       # pause once the wave is (nearly) cleared

var state := State.INTRO

var _def: Dictionary
var _background: ScrollingBackground
var _pickups: Node2D
var _enemies: Node2D
var _bullets: Node2D
var _effects: Node2D
var _player: Player
var _hud: Hud
var _director: WaveDirector
var _pause_screen: PauseScreen
var _boss: Boss
var _camera: Camera2D
var _shake := 0.0              # current shake strength in px, decays quickly
var _wave_done_timer := 0.0
var _wave_time := 0.0
var _summary := {}

func _ready() -> void:
	get_tree().paused = false
	_def = LevelDB.get_def(GameState.level)
	# Camera only exists to shake the world (HUD lives on its own CanvasLayer and stays still).
	_camera = Camera2D.new()
	_camera.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(_camera)
	GameState.shake_requested.connect(_on_shake)
	# Draw order = child order.
	_background = ScrollingBackground.new()
	_background.set_biome(_def["biome"])
	_background.modulate = _def["tint"]          # time-of-day colour grading
	add_child(_background)
	_pickups = _add_layer()
	_enemies = _add_layer()
	_bullets = _add_layer()
	_player = Player.new()
	_player.position = Vector2(Config.SCREEN.x / 2.0, Config.SCREEN.y - 120.0)
	_player.bullets_parent = _bullets
	_player.emp_fired.connect(func(pos: Vector2) -> void: EmpBlast.spawn(_effects, pos))
	_player.bomb_fired.connect(func(pos: Vector2) -> void: MegaBlast.spawn(_effects, pos))
	_player.hurt_taken.connect(func() -> void: Burst.spawn(_effects, _player.position, Color(0.6, 0.85, 1.0), 8, 160.0))
	_player.died.connect(_on_player_died)
	add_child(_player)
	_effects = _add_layer()
	_effects.add_to_group("effects")   # Burst.spawn_global() finds it
	var hud_layer := CanvasLayer.new()
	add_child(hud_layer)
	_hud = Hud.new()
	hud_layer.add_child(_hud)
	_director = WaveDirector.new()
	_director.bullets_parent = _bullets
	_director.spawn_requested.connect(_add_enemy)
	add_child(_director)
	_start_sortie()

func _add_layer() -> Node2D:
	var n := Node2D.new()
	add_child(n)
	return n

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and state in [State.INTRO, State.WAVE, State.BOSS]:
		_toggle_pause()

func _on_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)

func _process(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, 60.0 * delta)
	_camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake
	if state == State.WAVE:
		_update_wave(delta)

# --- flow --------------------------------------------------------------------

func _start_sortie() -> void:
	state = State.INTRO
	_hud.level_name = "%d. %s" % [GameState.level, _def["name"]]
	_hud.show_banner("%s\n%s" % [_hud.level_name, _def["sub"]], 3.0)
	Music.play_loop(Music.theme_for_level(GameState.level))
	await get_tree().create_timer(3.0).timeout
	if state == State.INTRO:
		_start_wave(0)

func _start_wave(index: int) -> void:
	state = State.WAVE
	GameState.wave = index
	_wave_time = 0.0
	_wave_done_timer = 0.0
	_hud.show_banner("WAVE %d / %d" % [index + 1, _def["waves"]], 1.5)
	_director.start_wave(GameState.level, index, _def["waves"])

## Waves flow into each other: once spawning is done and the screen is (nearly) clear, the next one starts.
func _update_wave(delta: float) -> void:
	_wave_time += delta
	if not _director.is_finished():
		return
	var alive := _enemies.get_child_count()
	if alive <= 2 or _wave_time > WaveDirector.WAVE_DURATION + STRAGGLER_TIMEOUT:
		_wave_done_timer += delta
		if _wave_done_timer >= (NEXT_WAVE_DELAY if alive > 0 else 0.3):
			_on_wave_cleared()

func _on_wave_cleared() -> void:
	if GameState.wave < int(_def["waves"]) - 1:
		_start_wave(GameState.wave + 1)
	else:
		_start_boss()

func _start_boss() -> void:
	state = State.BOSS
	_hud.show_banner("WARNING", 2.0)
	Music.play_loop("boss")
	await get_tree().create_timer(2.0).timeout
	if state != State.BOSS:
		return
	_boss = Boss.create_boss(int(_def["boss"]), float(_def["boss_hp"]), _bullets)
	_boss.killed.connect(_on_boss_killed)
	_boss.minion_spawned.connect(_add_enemy)
	_add_enemy(_boss)
	_hud.boss = _boss

func _on_boss_killed(_enemy: Enemy) -> void:
	_hud.boss = null
	_clear_enemy_bullets()
	_hud.show_banner("SORTIE COMPLETE", 2.5)
	await get_tree().create_timer(3.0).timeout
	if state != State.BOSS:
		return
	_end_sortie(true)

func _on_player_died() -> void:
	if state in [State.OVER, State.VICTORY]:
		return
	state = State.OVER
	Explosion.spawn(_effects, _player.position, 150.0)
	GameState.shake(16.0)
	Sfx.play("explode_big", 0)
	await get_tree().create_timer(1.5).timeout
	_end_sortie(false)

func _end_sortie(victory: bool) -> void:
	state = State.VICTORY if victory else State.OVER
	Music.play_stinger("victory" if victory else "gameover")
	_summary = GameState.finish_sortie(victory)
	var screen := EndScreen.new()
	screen.summary = _summary
	screen.action.connect(_on_end_action)
	add_child(screen)
	get_tree().paused = true

func _on_end_action(what: String) -> void:
	get_tree().paused = false
	match what:
		"retry", "next":
			GameState.begin_sortie(GameState.level + (1 if what == "next" else 0))
			get_tree().reload_current_scene()
		"hangar":
			get_tree().change_scene_to_file(HANGAR_SCENE)
		_:
			get_tree().change_scene_to_file(MAP_SCENE)

# --- enemies, drops, effects ---------------------------------------------------

func _add_enemy(enemy: Enemy) -> void:
	enemy.killed.connect(_on_enemy_killed)
	enemy.spawned.connect(_add_enemy)          # mines / splitlings
	_enemies.add_child(enemy)

func _on_enemy_killed(enemy: Enemy) -> void:
	GameState.add_score(enemy.score_value)
	Explosion.spawn(_effects, enemy.position, 300.0 if enemy.is_boss() else clampf(enemy.radius * 4.0, 70.0, 130.0))
	if enemy.is_boss():
		GameState.shake(18.0)
		for i in 4:     # extra blasts around a boss
			Explosion.spawn(_effects, enemy.position + Vector2(randf_range(-80, 80), randf_range(-50, 50)), 140.0)
	Sfx.play("explode_big" if enemy.is_boss() else "explode", 40)
	_drop_loot(enemy)

## Always drops credits (scaled per level); small chance of radar / EMP / repair. Bosses shower rewards.
func _drop_loot(enemy: Enemy) -> void:
	var cm: float = _def["cm"]
	var total := enemy.credit_value * cm
	var pieces := 10 if enemy.is_boss() else 1
	for i in pieces:
		var offset := Vector2(randf_range(-50, 50), randf_range(-50, 50)) if enemy.is_boss() else Vector2.ZERO
		Pickup.spawn(_pickups, enemy.position + offset, Pickup.Kind.CREDIT, 0).value_f = total / pieces
	var roll := randf()
	if enemy.is_boss():
		Pickup.spawn(_pickups, enemy.position, Pickup.Kind.REPAIR)
		Pickup.spawn(_pickups, enemy.position + Vector2(30, 0), Pickup.Kind.EMP)
	elif roll < 0.10:
		Pickup.spawn(_pickups, enemy.position, Pickup.Kind.RADAR)
	elif roll < 0.14:
		Pickup.spawn(_pickups, enemy.position, Pickup.Kind.EMP)
	elif roll < 0.18:
		Pickup.spawn(_pickups, enemy.position, Pickup.Kind.REPAIR)

func _clear_enemy_bullets() -> void:
	for b in get_tree().get_nodes_in_group("enemy_bullets"):
		b.queue_free()

# --- pause / navigation ---------------------------------------------------------

func _toggle_pause() -> void:
	if is_instance_valid(_pause_screen):
		_resume()
		return
	_pause_screen = PauseScreen.new()
	_pause_screen.resume_requested.connect(_resume)
	_pause_screen.abort_requested.connect(_abort)
	add_child(_pause_screen)
	get_tree().paused = true

func _resume() -> void:
	if is_instance_valid(_pause_screen):
		_pause_screen.queue_free()
	get_tree().paused = false

## Abort = defeat: you keep DEATH_KEEP of the credits collected.
func _abort() -> void:
	if is_instance_valid(_pause_screen):
		_pause_screen.queue_free()
	_end_sortie(false)
