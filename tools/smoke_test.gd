extends SceneTree
## Headless campaign bot. Plays the whole campaign like a (mediocre, artificial) player:
## buys hangar upgrades, clears levels in order, replays cleared levels when stuck (and once on purpose),
## then checks that the save file loads back identically and prints the credits / progress curve.
##
##   godot --headless --path . --script res://tools/smoke_test.gd -- campaign   (default)
##   godot --headless --path . --script res://tools/smoke_test.gd -- verify     (new process: reload save and compare)
## Uses user://smoke_save.json, so your real save is untouched. Exit code 0 = success.

const SAVE := "user://smoke_save.json"
const EXPECTED := "user://smoke_expected.json"
const SPEEDUP := 10.0
const MAX_SORTIES := 70
const SKILL_LAPSE := 0.4           # chance per frame the bot "looks away" and does not dodge (human-ish)
const MAX_SIM_SECONDS := 20000.0
const SKILL_REACT_DIST := 65.0      # the bot only reacts to bullets this close (bigger = better bot)

## Shopping order: each entry buys the next tier of that item (the bot saves up until it can afford it).
const PLAN := ["fire_rate", "hull_armor", "damage", "cannon", "shield_cap", "fire_rate", "cannon", "hull_armor", "damage",
	"missiles", "shield_regen", "plating", "damage", "fire_rate", "cannon", "wingman", "wing_guns", "shield_cap", "hull_armor", "missiles",
	"megabomb", "crit", "damage", "fire_rate", "arc", "side_laser", "cannon", "plating", "hull_armor", "speed", "wing_guns", "flak", "rear_gun", "shield_cap", "nano",
	"hull_armor", "greed", "missiles", "pierce", "shield_regen", "side_laser", "emp_radius", "radar_time", "magnet", "pierce",
	"greed", "speed", "side_laser", "greed", "emp_radius", "radar_time", "magnet", "shield_regen", "rear_gun", "shield_cap",
	"hull_armor", "damage", "fire_rate", "damage", "fire_rate", "wingman", "arc", "crit", "plating", "flak"]

# NOTE: class_name scripts that touch autoloads must not be referenced at compile time in a --script file,
# so ShopDB / LevelDB are loaded at runtime.
var gs: Node
var ShopDB: GDScript
var LevelDB: GDScript
var mode := "campaign"
var phase := "plan"
var sim_time := 0.0
var lv: Node = null
var lv_time := 0.0
var min_hull := 1.0           # lowest hull ratio seen this sortie (how close the bot came to dying)
var hits_taken := 0
var _last_hull := 0.0
var sortie_no := 0
var cur_level := 1
var cur_was_replay := false
var fails_on_next := 0
var forced_replay_done := false
var replays := 0
var failures := 0
var rows: Array = []
var overlays_tested := false
var finished := false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "verify":
			mode = "verify"
	gs = root.get_node("GameState")
	ShopDB = load("res://scripts/data/shop_db.gd")
	LevelDB = load("res://scripts/data/level_db.gd")
	gs.save_path = SAVE
	if mode == "verify":
		_verify()
		return
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	gs.new_game()
	Engine.physics_ticks_per_second = 600
	Engine.max_physics_steps_per_frame = 100
	Engine.time_scale = SPEEDUP
	print("Campaign bot starting. Permanent upgrade total cost: %d cr, levels: %d" % [ShopDB.total_permanent_cost(), LevelDB.count()])

func _physics_process(delta: float) -> bool:
	if mode == "verify" or finished:
		return false
	sim_time += delta
	match phase:
		"plan": _plan()
		"sortie": _play(delta)
	if sim_time > MAX_SIM_SECONDS or sortie_no > MAX_SORTIES:
		_finish(false, "gave up (limit reached)")
	return false

# --- planning (map + hangar decisions) ------------------------------------------------

func _plan() -> void:
	if not overlays_tested:
		overlays_tested = true
		_smoke_ui()
	_shop()
	var highest := 0
	for n in range(1, LevelDB.count() + 1):
		if gs.cleared.has(n):
			highest = n
	if highest >= LevelDB.count():
		_finish(true, "campaign cleared")
		return
	var target := highest + 1
	var replay := false
	if (highest >= 3 and not forced_replay_done) or fails_on_next >= 2:
		replay = highest >= 1
		if forced_replay_done and fails_on_next >= 2:
			fails_on_next = 0          # after grinding, give the next level another go
	if replay:
		target = highest
		forced_replay_done = true
		replays += 1
	_start_sortie(target)

## Instantiate the UI scenes once to make sure they build without errors.
func _smoke_ui() -> void:
	for path in ["res://scenes/main_menu.tscn", "res://scenes/level_map.tscn", "res://scenes/hangar.tscn"]:
		var s: Node = load(path).instantiate()
		root.add_child(s)
		s.queue_free()
	print("UI scenes (menu, map, hangar) instantiated OK")

func _shop() -> void:
	if gs.cleared.size() >= 1 and gs.emp_stock < 2:
		ShopDB.buy_consumable("emp")
	if gs.cleared.size() >= 4 and gs.kit_stock < 1:
		ShopDB.buy_consumable("kit")
	if gs.mod("megabomb") > 0 and gs.bomb_stock < 2:
		ShopDB.buy_consumable("bomb")
	var want := {}
	for id in PLAN:
		want[id] = int(want.get(id, 0)) + 1
		if gs.mod(id) < want[id]:
			if not ShopDB.buy(id):
				return              # save up for this one
	# Plan exhausted: pour leftovers into anything still affordable.
	for it in ShopDB.ITEMS:
		while ShopDB.buy(it["id"]):
			pass

func _start_sortie(n: int) -> void:
	sortie_no += 1
	cur_level = n
	cur_was_replay = gs.cleared.has(n)
	gs.begin_sortie(n)
	lv = load("res://scenes/level.tscn").instantiate()
	root.add_child(lv)
	lv_time = 0.0
	min_hull = 1.0
	hits_taken = 0
	_last_hull = gs.hull + gs.shield
	phase = "sortie"

# --- playing a sortie -----------------------------------------------------------------

func _play(delta: float) -> void:
	lv_time += delta
	var player := lv.get("_player") as Node2D
	if player == null:
		return
	Input.action_press("shoot")
	_steer(player)
	var hp_now: float = gs.hull + gs.shield
	if hp_now < _last_hull - 0.5:
		hits_taken += 1
	_last_hull = hp_now
	min_hull = minf(min_hull, gs.hull / gs.max_hull)
	# Sortie over? (Level shows an EndScreen and pauses the tree.)
	for child in lv.get_children():
		if child is CanvasLayer and child.get_script() != null and child.get_script().get_global_name() == &"EndScreen":
			_on_sortie_end(child.summary)
			return

func _steer(player: Node2D) -> void:
	var p := player.position
	var enemies := get_nodes_in_group("enemies")
	var bullets := get_nodes_in_group("enemy_bullets")
	# Aim: follow the nearest enemy above us (bosses first).
	var target_x := 270.0
	var best := 1e9
	for e in enemies:
		var d: float = absf(e.position.x - p.x) + (0.0 if e.position.y < p.y else 500.0)
		if e.has_method("is_boss") and e.is_boss():
			d -= 400.0
		if d < best:
			best = d
			target_x = e.position.x
	# Collect credits / pickups that are drifting near our row when nothing is threatening.
	if best > 150.0 or true:
		var pb := 1e9
		for pk in get_nodes_in_group("pickups"):
			var r: Vector2 = pk.position - p
			if r.y > -260.0 and r.y < 40.0 and absf(r.x) < pb:
				pb = absf(r.x)
				if pb < 240.0:
					target_x = pk.position.x
	# Dodge: push away from bullets (and fast enemies) that are about to hit.
	var push := 0.0
	var close_bullets := 0
	for b in bullets:
		var rel: Vector2 = b.position - p
		if rel.length() < 170.0:
			close_bullets += 1
		if rel.y > -SKILL_REACT_DIST and rel.y < 30.0 and absf(rel.x) < 46.0:
			push += signf(-rel.x if rel.x != 0.0 else 1.0) * (1.0 - absf(rel.x) / 46.0 + 0.3)
	for e in enemies:
		var rel2: Vector2 = e.position - p
		if rel2.length() < 90.0:
			push += signf(-rel2.x if rel2.x != 0.0 else 1.0)
	var dx := 0.0
	if randf() < SKILL_LAPSE:
		push = 0.0
	if absf(push) > 0.01:
		dx = signf(push)
	elif absf(target_x - p.x) > 8.0:
		dx = signf(target_x - p.x)
	# Keep off the screen edges / bounce away from walls.
	if p.x < 40.0:
		dx = 1.0
	elif p.x > 500.0:
		dx = -1.0
	Input.action_release("move_left")
	Input.action_release("move_right")
	if dx > 0.0:
		Input.action_press("move_right")
	elif dx < 0.0:
		Input.action_press("move_left")
	# Hold a low position, back off a bit when divers approach.
	Input.action_release("move_up")
	Input.action_release("move_down")
	if p.y > 800.0:
		Input.action_press("move_up")
	elif p.y < 740.0:
		Input.action_press("move_down")
	# Panic buttons.
	Input.action_release("emp")
	Input.action_release("megabomb")
	if close_bullets >= 9 and gs.emp_charges > 0:
		Input.action_press("emp")
	elif gs.hull < gs.max_hull * 0.45 and gs.bomb_charges > 0:
		Input.action_press("megabomb")

func _on_sortie_end(summary: Dictionary) -> void:
	var won: bool = summary["victory"]
	if won:
		fails_on_next = 0 if not cur_was_replay else fails_on_next
	else:
		failures += 1
		if not cur_was_replay:
			fails_on_next += 1
	var tiers := 0
	for k in gs.upgrades:
		tiers += int(gs.upgrades[k])
	rows.append([sortie_no, cur_level, "replay" if cur_was_replay else "new", "WIN" if won else "LOSS", int(lv_time), summary["collected"], summary["paid"], gs.bank, gs.cleared.size(), tiers, hits_taken, int(min_hull * 100.0)])
	print("sortie %2d  L%-2d %-6s %-4s %4ds  collected=%5d paid=%5d bank=%5d cleared=%2d tiers=%2d  hits=%d minhull=%d%%" % [rows.back()[0], cur_level, rows.back()[2], rows.back()[3], rows.back()[4], rows.back()[5], rows.back()[6], gs.bank, gs.cleared.size(), tiers, hits_taken, int(min_hull * 100.0)])
	Input.action_release("shoot")
	Input.action_release("emp")
	Input.action_release("megabomb")
	paused = false
	lv.queue_free()
	lv = null
	phase = "plan"

# --- finish / save checks ----------------------------------------------------------------

func _finish(ok: bool, why: String) -> void:
	finished = true
	Engine.time_scale = 1.0
	if lv:
		lv.queue_free()
	print("\n=== CAMPAIGN RESULT: %s (%s) ===" % ["SUCCESS" if ok else "FAILED", why])
	print("sorties=%d replays=%d losses=%d  levels_cleared=%d/%d  sim_time=%.0fs (%.0f min)" % [sortie_no, replays, failures, gs.cleared.size(), LevelDB.count(), sim_time, sim_time / 60.0])
	print("final bank=%d, upgrade tiers owned: %s" % [gs.bank, gs.upgrades])
	print("\nsortie,level,kind,result,secs,collected,paid,bank,cleared,tiers,hits,min_hull_pct")
	for r in rows:
		print(",".join(PackedStringArray(r.map(func(v: Variant) -> String: return str(v)))))
	# Save round-trip inside this process...
	var expected := _snapshot()
	var f := FileAccess.open(EXPECTED, FileAccess.WRITE)
	f.store_string(JSON.stringify(expected))
	f.close()
	gs.bank = -1
	gs.upgrades = {}
	gs.cleared = {}
	gs.best_scores = {}
	var loaded: bool = gs.load_game()
	var same: bool = loaded and _normalized(_snapshot()) == _normalized(expected)
	print("SAVE ROUND-TRIP (same process): %s" % ("OK" if same else "MISMATCH"))
	print("Now run with `-- verify` in a fresh process to check the save after a restart.")
	quit(0 if (ok and same) else 1)

func _snapshot() -> Dictionary:
	var up := {}
	for k in gs.upgrades:
		up[str(k)] = int(gs.upgrades[k])
	var cl := []
	for k in gs.cleared:
		cl.append(int(k))
	cl.sort()
	var bs := {}
	for k in gs.best_scores:
		bs[str(k)] = int(gs.best_scores[k])
	return {"bank": gs.bank, "upgrades": up, "cleared": cl, "best": bs, "emp": gs.emp_stock, "bombs": gs.bomb_stock, "kits": gs.kit_stock}

func _normalized(v: Variant) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(v)), "", true)

## Second process: the autoload already tried loading the default save; load the smoke save and compare.
func _verify() -> void:
	var loaded: bool = gs.load_game()
	var exp: Variant = JSON.parse_string(FileAccess.get_file_as_string(EXPECTED))
	var snap := _snapshot()
	# JSON turns ints into floats; normalise through stringify/parse before comparing.
	var same: bool = loaded and _normalized(snap) == _normalized(exp)
	print("SAVE AFTER RESTART: %s  (bank=%d cleared=%d levels, %d upgrade types)" % ["OK" if same else "MISMATCH", gs.bank, gs.cleared.size(), gs.upgrades.size()])
	quit(0 if same else 1)
