extends SceneTree
## Quick headless check for the variety update: maxes every hangar line, starts level 12,
## spawns every enemy kind (incl. mines/splitlings via their parents) and lets it all fight for a while.
##   godot --headless --path . --script res://tools/variety_check.gd
## Uses user://variety_save.json. Exit 0 = no crash; watch the log for SCRIPT ERROR lines.

var gs: Node
var lv: Node
var t := 0.0
var spawned_all := false
var kills := 0
var seen := {}

func _initialize() -> void:
	gs = root.get_node("GameState")
	gs.save_path = "user://variety_save.json"

func _physics_process(delta: float) -> bool:
	t += delta
	if lv == null:
		gs.new_game()
		var ShopDB: GDScript = load("res://scripts/data/shop_db.gd")
		for it in ShopDB.ITEMS:
			gs.upgrades[it["id"]] = (it["prices"] as Array).size()
		gs.bomb_stock = 3
		gs.begin_sortie(12)
		lv = load("res://scenes/level.tscn").instantiate()
		root.add_child(lv)
		Input.action_press("shoot")
		Engine.time_scale = 4.0
		return false
	gs.hull = gs.max_hull           # keep the jet alive; we test systems, not skill
	if not spawned_all and t > 3.5:
		spawned_all = true
		var Enemy_: GDScript = load("res://scripts/entities/enemy.gd")
		for k in 10:
			var e = Enemy_.create(k, Vector2(60 + k * 46, 40 + (k % 3) * 40), 1.0, lv.get("_bullets"))
			lv.call("_add_enemy", e)
		print("spawned all 10 spawnable kinds")
	for e in get_nodes_in_group("enemies"):
		seen[int(e.get("kind"))] = true
	if t > 25.0:
		var names: Array = load("res://scripts/entities/enemy.gd").KIND_NAMES
		var got := []
		for k in seen:
			got.append(names[k])
		print("kinds seen alive: ", seen.size(), " ", got)
		print("bank-free run OK, score=", gs.score, " wave=", gs.wave)
		quit(0 if seen.size() >= 11 else 1)
	return false
