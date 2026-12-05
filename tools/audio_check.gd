extends SceneTree
## Headless check: every music and SFX file must load. Exit 0 on success.
##   godot --headless --path . --script res://tools/audio_check.gd

func _initialize() -> void:
	var missing: Array = []
	var loaded := 0
	var music := ["menu", "level_a", "level_b", "boss", "victory", "gameover"]
	var sfx := ["player_shot", "missile", "laser", "enemy_shot", "hit", "explode",
		"explode_big", "emp", "megabomb", "pickup", "credits", "shield_hit", "ui", "ui_buy"]
	for name in music:
		var path := "res://assets/audio/music/%s.ogg" % name
		if not ResourceLoader.exists(path) or load(path) == null:
			missing.append(path)
		else:
			loaded += 1
			print("OK  music/%s.ogg" % name)
	for name in sfx:
		var path := "res://assets/audio/sfx/%s.ogg" % name
		if not ResourceLoader.exists(path) or load(path) == null:
			missing.append(path)
		else:
			loaded += 1
			print("OK  sfx/%s.ogg" % name)
	# Touch the autoloads (they must exist and have finished _ready).
	var ok_auto := root.has_node("Music") and root.has_node("Sfx") and root.has_node("GameState")
	print("Autoloads Music/Sfx/GameState: %s" % ("OK" if ok_auto else "MISSING"))
	if not missing.is_empty() or not ok_auto:
		print("FAILED, missing: ", missing)
		quit(1)
		return
	print("AUDIO CHECK OK  (%d files)" % loaded)
	quit(0)
