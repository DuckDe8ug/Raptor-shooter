class_name EndScreen
extends CanvasLayer
## Sortie summary shown after victory or defeat. Emits `action` with: "next", "retry", "hangar", "map".
## `summary` comes from GameState.finish_sortie().

signal action(what: String)

var summary := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	var win: bool = summary.get("victory", false)
	var lvl: int = summary.get("level", 1)
	var box := UiKit.menu_root(self, 0.8)
	box.add_child(UiKit.label("SORTIE COMPLETE" if win else "SORTIE FAILED", 38, Config.C_RADAR if win else Config.C_ENEMY))
	box.add_child(UiKit.label("%d. %s" % [lvl, LevelDB.get_def(lvl)["name"]], 20, Config.C_UI.darkened(0.15)))
	box.add_child(UiKit.label("Score: %d" % summary.get("score", 0), 24))
	var best_text := "NEW BEST!" if summary.get("new_best", false) else "Best: %d" % summary.get("best", 0)
	box.add_child(UiKit.label(best_text, 18, Config.C_CREDIT))
	box.add_child(Control.new())
	box.add_child(UiKit.label("Credits collected: %d" % summary.get("collected", 0), 20, Config.C_CREDIT))
	if win:
		box.add_child(UiKit.label("Clear bonus: +%d" % summary.get("bonus", 0), 20, Config.C_CREDIT))
	else:
		box.add_child(UiKit.label("Kept %d%% of collected credits" % int(GameState.DEATH_KEEP * 100.0), 16, Config.C_UI.darkened(0.2)))
	box.add_child(UiKit.label("Paid to your account: +%d   (bank: %d)" % [summary.get("paid", 0), GameState.bank], 20, Color.WHITE))
	box.add_child(Control.new())
	var first: Button = null
	if win and lvl < LevelDB.count():
		first = _add(box, "NEXT SORTIE  >>", "next")
	if not win:
		first = _add(box, "RETRY", "retry")
	var h := _add(box, "HANGAR (spend credits)", "hangar")
	var m := _add(box, "LEVEL MAP", "map")
	(first if first else h).grab_focus.call_deferred()

func _add(box: Container, text: String, id: String) -> Button:
	var b := UiKit.button(text)
	b.pressed.connect(func() -> void: action.emit(id))
	box.add_child(b)
	return b
