extends SceneTree
## Captures a screenshot from a real (xvfb) run. Needs a renderer, so NOT --headless.
##   xvfb-run -a godot --path . --script res://tools/capture_screenshot.gd -- scene=level level=8 boss=1 out=x.png
## Args (all optional):
##   scene=level|map|hangar   what to show (default level)
##   level=N                  campaign level 1-12 (also how many levels are "cleared" for map/hangar = N-1)
##   boss=1                   jump straight to the boss     emp=1  fire an EMP before the shot
##   wait=SECONDS             delay before the shot          out=FILE (saved into res://screenshots-preview/)
##   spawn=1                  spawn one of each new enemy kind (heli, SAM, tank, splitter, minelayer, sniper)
##   lead=S  spawn S seconds before the shot   noshoot=1  hold fire
##   max=1                    max out every hangar line (shows wingmen, arc coil, flak...)
## Uses a throw-away save (user://capture_save.json) with a demo loadout, so your real save is untouched.

var node: Node
var gs: Node
var elapsed := 0.0
var args := {}
var emp_fired := false
var boss_started := false
var spawned := false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	gs = root.get_node("GameState")
	gs.save_path = "user://capture_save.json"
	gs.new_game()
	var lvl := int(args.get("level", "1"))
	# Demo progress: levels below `lvl` cleared, a mid-game loadout and some credits.
	for n in range(1, lvl):
		gs.cleared[n] = true
		gs.best_scores[n] = 9000 + n * 2500
	var demo := {"cannon": 2 + lvl / 4, "fire_rate": 1 + lvl / 4, "damage": 1 + lvl / 4, "hull_armor": 1 + lvl / 4, "shield_cap": 1, "missiles": 1 if lvl > 2 else 0, "side_laser": 1 if lvl > 5 else 0, "rear_gun": 1 if lvl > 7 else 0, "megabomb": 1}
	for k in demo:
		gs.upgrades[k] = mini(int(demo[k]), 4)
	if args.get("max", "0") == "1":
		for it in load("res://scripts/data/shop_db.gd").ITEMS:
			gs.upgrades[it["id"]] = (it["prices"] as Array).size()
	gs.bank = 2350
	gs.emp_stock = 3
	gs.bomb_stock = 2
	gs.kit_stock = 1
	gs.save_game()      # the autoload re-loads the save file after _initialize, so persist the demo state
	var which: String = args.get("scene", "level")
	if which == "level":
		gs.begin_sortie(lvl)
		gs.radar_time = 40.0
		node = load("res://scenes/level.tscn").instantiate()
		if args.get("noshoot", "0") != "1":
			Input.action_press("shoot")
	else:
		node = load("res://scenes/%s.tscn" % ("level_map" if which == "map" else "hangar")).instantiate()
	root.add_child(node)

func _physics_process(delta: float) -> bool:
	elapsed += delta
	if args.get("scene", "level") == "level":
		var p := node.get("_player") as Node2D
		p.position.x = 270.0 + sin(elapsed * 1.3) * 140.0
		p.set("_tilt", cos(elapsed * 1.3))
		gs.hull = gs.max_hull
		gs.emp_charges = 3
		if not spawned and args.get("spawn", "0") == "1" and elapsed > float(args.get("wait", "9")) - float(args.get("lead", "3.2")):
			spawned = true
			var E: GDScript = load("res://scripts/entities/enemy.gd")
			var spots := {4: Vector2(110, 160), 5: Vector2(430, 330), 6: Vector2(290, 420), 7: Vector2(250, 180), 8: Vector2(400, 150), 9: Vector2(100, 380)}
			for k in spots:
				node.call("_add_enemy", E.create(k, spots[k], 1.0, node.get("_bullets")))
		if not boss_started and args.get("boss", "0") == "1" and elapsed > 0.2:
			boss_started = true          # skip straight to the boss once the level is ready
			node.set("state", 3)
			node.call("_start_boss")
	var wait := float(args.get("wait", "9" if args.get("scene", "level") == "level" else "1"))
	if args.get("emp", "0") == "1" and elapsed > wait and not emp_fired:
		emp_fired = true
		Input.action_press("emp")
	if elapsed > wait + (0.35 if emp_fired else 0.0):
		var img := root.get_texture().get_image()
		var file: String = args.get("out", "shot.png")
		img.save_png("res://screenshots-preview/" + file)
		print("saved ", file, " ", img.get_size())
		quit(0)
	return false
