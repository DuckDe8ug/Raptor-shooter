extends Control
## Main menu: animated background, title, Start / Quit, controls cheat sheet.

const MAP_SCENE := "res://scenes/level_map.tscn"

var _confirm_erase := false
const TITLE := "BALTIC STATIC"

func _ready() -> void:
	Music.play_loop("menu")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ScrollingBackground.new()
	bg.speed = 40.0
	add_child(bg)
	var box := UiKit.menu_root(self, 0.55)
	box.add_child(UiKit.label(TITLE, 54, Config.C_RADAR))
	box.add_child(UiKit.label("Jam the sky over Latvia", 20, Config.C_UI.darkened(0.15)))
	box.add_child(Control.new())
	var has_save := GameState.has_save()
	var first: Button
	if has_save:
		var cont := UiKit.button("CONTINUE  (%d/%d cleared, %d cr)" % [GameState.levels_cleared(), LevelDB.count(), GameState.bank])
		cont.pressed.connect(_on_continue)
		box.add_child(cont)
		first = cont
	var new_game := UiKit.button("NEW GAME")
	new_game.pressed.connect(_on_new_game.bind(new_game))
	box.add_child(new_game)
	if first == null:
		first = new_game
	var opts := UiKit.button("OPTIONS")
	opts.pressed.connect(_on_options)
	box.add_child(opts)
	var quit := UiKit.button("QUIT")
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)
	box.add_child(Control.new())
	box.add_child(UiKit.label("Move: WASD / Arrows / Left stick\nFire: Space / J / A button\nEMP: E / X / B   Mega bomb: Q / Y\nPause: Esc / Start", 16, Config.C_UI.darkened(0.3)))
	first.grab_focus()

func _on_continue() -> void:
	Sfx.play("ui", 0)
	get_tree().change_scene_to_file(MAP_SCENE)

## NEW GAME erases the save, so an existing save needs a second press to confirm.
func _on_new_game(button: Button) -> void:
	Sfx.play("ui", 0)
	if GameState.has_save() and not _confirm_erase:
		_confirm_erase = true
		button.text = "PRESS AGAIN TO ERASE SAVE"
		return
	GameState.new_game()
	get_tree().change_scene_to_file(MAP_SCENE)

func _on_options() -> void:
	Sfx.play("ui", 0)
	add_child(OptionsPopup.new())
