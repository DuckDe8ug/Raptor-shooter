class_name OptionsPopup
extends CanvasLayer
## Minimal options: Music and SFX volume sliders. Values are written to the save file
## as they're changed. Esc / the Close button dismisses the popup.

signal closed

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	var box := UiKit.menu_root(self, 0.8)
	box.add_child(UiKit.label("OPTIONS", 36, Config.C_RADAR))
	box.add_child(Control.new())
	box.add_child(_slider_row("Music", GameState.music_vol, func(v: float) -> void:
		GameState.set_music_vol(v)
		GameState.save_game()))
	box.add_child(_slider_row("SFX", GameState.sfx_vol, func(v: float) -> void:
		GameState.set_sfx_vol(v)
		GameState.save_game()
		Sfx.play("ui", 0)))
	box.add_child(Control.new())
	var close := UiKit.button("CLOSE")
	close.pressed.connect(_close)
	box.add_child(close)
	close.grab_focus.call_deferred()

func _slider_row(title: String, value: float, on_change: Callable) -> Control:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 4)
	wrap.custom_minimum_size = Vector2(400, 0)
	var header := HBoxContainer.new()
	var name := UiKit.label(title, 18)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name)
	var pct := UiKit.label("%d%%" % int(round(value * 100.0)), 18, Config.C_CREDIT)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.custom_minimum_size.x = 60
	header.add_child(pct)
	wrap.add_child(header)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.01
	sl.value = value
	sl.custom_minimum_size = Vector2(400, 28)
	sl.value_changed.connect(func(v: float) -> void:
		pct.text = "%d%%" % int(round(v * 100.0))
		on_change.call(v))
	wrap.add_child(sl)
	return wrap

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()

func _close() -> void:
	Sfx.play("ui", 0)
	closed.emit()
	queue_free()
