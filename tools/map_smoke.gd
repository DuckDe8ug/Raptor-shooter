extends SceneTree
## Short check for the illustrated map: instantiate it, sanity-check 12 markers,
## start level 5 for a moment, write a save, then `-- verify` in a fresh process.
##   godot --headless --path . --script res://tools/map_smoke.gd --
##   godot --headless --path . --script res://tools/map_smoke.gd -- verify
## Uses user://map_smoke_save.json. Exit 0 = success.

const SAVE := "user://map_smoke_save.json"
var gs: Node
var mode := "run"
var _done := false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "verify":
			mode = "verify"
	gs = root.get_node("GameState")
	gs.save_path = SAVE

func _physics_process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	if mode == "verify":
		_verify()
		return false
	_run()
	return false

func _run() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	gs.new_game()
	# Mixed progress, same shape the preview screenshot uses (1-4 cleared, 5 next).
	for n in range(1, 5):
		gs.cleared[n] = true
		gs.best_scores[n] = 8000 + n * 1000
	gs.bank = 1800
	gs.save_game()
	gs.load_game()
	var map: Node = load("res://scenes/level_map.tscn").instantiate()
	root.add_child(map)
	var markers := 0
	if map.get("_markers"):
		markers = map.get("_markers").size()
	var sel := int(map.get("_selected"))
	print("map instantiated, markers=", markers, " selected=", sel)
	if markers != 12:
		push_error("expected 12 markers, got %d" % markers)
		quit(1)
		return
	if sel != 5:
		push_error("expected next unlocked (5) selected, got %d" % sel)
		quit(1)
		return
	var MapProj = load("res://scripts/data/map_proj.gd")
	var lie = MapProj.marker_pos(7)
	var rez = MapProj.marker_pos(9)
	var kol = MapProj.marker_pos(10)
	var rig = MapProj.marker_pos(3)
	if not (lie.x < rig.x and rez.x > rig.x and kol.y < rig.y):
		push_error("projection order looks wrong: lie=%s rez=%s kol=%s rig=%s" % [lie, rez, kol, rig])
		quit(1)
		return
	print("projection OK  Liepaja=", lie, " Riga=", rig, " Rezekne=", rez, " Kolka=", kol)
	map.queue_free()
	gs.begin_sortie(5)
	var lv: Node = load("res://scenes/level.tscn").instantiate()
	root.add_child(lv)
	print("level 5 instantiated, sortie=", gs.level)
	gs.finish_sortie(true)
	gs.save_game()
	print("saved bank=", gs.bank, " cleared=", gs.cleared.size())
	quit(0)

func _verify() -> void:
	var loaded: bool = gs.load_game()
	if not loaded:
		push_error("missing or unreadable save")
		quit(1)
		return
	if not gs.cleared.has(5) or gs.cleared.size() != 5:
		push_error("save reload expected 5 cleared including 5, got %s" % [gs.cleared.keys()])
		quit(1)
		return
	print("save reload OK  cleared=", gs.cleared.keys(), " bank=", gs.bank)
	quit(0)
