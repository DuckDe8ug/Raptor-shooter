extends Control
## Painted Latvia briefing map. Markers sit on real lon/lat (see MapProj); labels and the
## detail card are drawn in-game so the map art stays text-free. Hangar and Back stay at the bottom.

const MENU_SCENE := "res://scenes/main_menu.tscn"
const HANGAR_SCENE := "res://scenes/hangar.tscn"
const LEVEL_SCENE := "res://scenes/level.tscn"
const MAP_TEX := "res://assets/map/map_latvia.png"
const HIT := 28.0

var _selected := 1
var _focus_ui := "map"          # "map" | "fly" | "hangar" | "menu"
var _markers: Array[Control] = []
var _paths: Control
var _labels: Control
var _card: PanelContainer
var _card_title: Label
var _card_body: Label
var _fly: Button
var _hangar: Button
var _menu: Button
var _credits: Label
var _font: Font

func _ready() -> void:
	Music.play_loop("menu")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font
	_build()
	_selected = _pick_focus_level()
	_refresh()
	set_process(true)

func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = load(MAP_TEX)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_paths = _layer(_draw_paths)
	_paths.z_index = 1
	add_child(_paths)

	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.z_index = 2
	add_child(holder)
	for n in range(1, LevelDB.count() + 1):
		var m := _make_marker(n)
		holder.add_child(m)
		_markers.append(m)

	_labels = _layer(_draw_labels)
	_labels.z_index = 3
	add_child(_labels)

	_build_chrome()

func _layer(cb: Callable) -> Control:
	var c := DrawLayer.new()
	c.cb = cb
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _make_marker(n: int) -> Control:
	var m := MarkerDot.new()
	m.level_no = n
	m.custom_minimum_size = Vector2(HIT, HIT)
	m.size = Vector2(HIT, HIT)
	m.position = MapProj.marker_pos(n) - Vector2(HIT, HIT) * 0.5
	m.mouse_filter = Control.MOUSE_FILTER_STOP
	m.gui_input.connect(_on_marker_input.bind(n))
	return m

func _build_chrome() -> void:
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_right = -16
	top.offset_top = 10
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.z_index = 8
	add_child(top)
	top.add_child(UiKit.label("LEVEL MAP", 32, Config.C_RADAR))
	_credits = UiKit.label("", 16, Config.C_CREDIT)
	top.add_child(_credits)

	_card = PanelContainer.new()
	_card.z_index = 8
	_card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_card.offset_left = 16
	_card.offset_right = -16
	_card.offset_bottom = -86
	_card.offset_top = -250
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.07, 0.1, 0.92)
	style.border_color = Config.C_RADAR
	style.set_border_width_all(2)
	style.set_content_margin_all(10)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	_card.add_theme_stylebox_override("panel", style)
	add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_card.add_child(col)
	_card_title = UiKit.label("", 22, Color.WHITE)
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(_card_title)
	_card_body = UiKit.label("", 16, Config.C_UI)
	_card_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(_card_body)
	_fly = UiKit.button("FLY", 508)
	_fly.custom_minimum_size = Vector2(508, 44)
	_fly.pressed.connect(func() -> void: _start_level(_selected))
	col.add_child(_fly)

	var row := HBoxContainer.new()
	row.z_index = 8
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_left = 16
	row.offset_right = -16
	row.offset_top = -76
	row.offset_bottom = -16
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_hangar = UiKit.button("HANGAR", 249)
	_hangar.pressed.connect(func() -> void: get_tree().change_scene_to_file(HANGAR_SCENE))
	row.add_child(_hangar)
	_menu = UiKit.button("MAIN MENU", 249)
	_menu.pressed.connect(func() -> void: get_tree().change_scene_to_file(MENU_SCENE))
	row.add_child(_menu)

func _process(_dt: float) -> void:
	_paths.queue_redraw()
	_labels.queue_redraw()
	for m in _markers:
		m.queue_redraw()

func _pick_focus_level() -> int:
	for n in range(1, LevelDB.count() + 1):
		if GameState.is_unlocked(n) and not GameState.cleared.has(n):
			return n
	return LevelDB.count()

func _on_marker_input(event: InputEvent, n: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_select(n, "map")
		Sfx.play("ui", 0)
		accept_event()

func _input(event: InputEvent) -> void:
	# Only move_* (WASD, arrows, d-pad, stick) so we do not double-step with built-in ui_left.
	if event.is_action_pressed("move_left") and not event.is_echo():
		if not event is InputEventJoypadMotion or Input.is_action_just_pressed("move_left"):
			_nav(Vector2.LEFT)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_right") and not event.is_echo():
		if not event is InputEventJoypadMotion or Input.is_action_just_pressed("move_right"):
			_nav(Vector2.RIGHT)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_up") and not event.is_echo():
		if not event is InputEventJoypadMotion or Input.is_action_just_pressed("move_up"):
			_nav(Vector2.UP)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_down") and not event.is_echo():
		if not event is InputEventJoypadMotion or Input.is_action_just_pressed("move_down"):
			_nav(Vector2.DOWN)
			get_viewport().set_input_as_handled()
	elif (event.is_action_pressed("ui_accept") or event.is_action_pressed("shoot")) and not event.is_echo():
		if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("shoot"):
			_confirm()
			get_viewport().set_input_as_handled()

func _nav(dir: Vector2) -> void:
	if _focus_ui == "hangar":
		if dir.x > 0:
			_set_ui("menu")
		elif dir.y < 0:
			_set_ui("fly" if GameState.is_unlocked(_selected) else "map")
		return
	if _focus_ui == "menu":
		if dir.x < 0:
			_set_ui("hangar")
		elif dir.y < 0:
			_set_ui("fly" if GameState.is_unlocked(_selected) else "map")
		return
	if _focus_ui == "fly":
		if dir.y > 0:
			_set_ui("hangar")
		elif dir.y < 0 or dir.x != 0:
			_focus_ui = "map"
			if dir.y < 0 or dir.x != 0:
				_select(_nearest(_selected, dir if dir.y < 0 else dir), "map")
		return
	# Map: down from the southern half jumps to the card / buttons.
	if dir.y > 0:
		var pos := MapProj.marker_pos(_selected)
		var south := _nearest(_selected, Vector2.DOWN)
		if south == _selected or MapProj.marker_pos(south).y <= pos.y + 4.0:
			_set_ui("fly" if GameState.is_unlocked(_selected) else "hangar")
			return
	_select(_nearest(_selected, dir), "map")

func _nearest(from_n: int, dir: Vector2) -> int:
	var origin := MapProj.marker_pos(from_n)
	var best := from_n
	var best_score := 1.0e12
	for n in range(1, LevelDB.count() + 1):
		if n == from_n:
			continue
		var d: Vector2 = MapProj.marker_pos(n) - origin
		var along := d.dot(dir)
		if along < 8.0:
			continue
		var perp := absf(d.x * dir.y - d.y * dir.x)
		var score := along + perp * 0.85
		if score < best_score:
			best_score = score
			best = n
	return best

func _confirm() -> void:
	Sfx.play("ui", 0)
	if _focus_ui == "hangar":
		get_tree().change_scene_to_file(HANGAR_SCENE)
	elif _focus_ui == "menu":
		get_tree().change_scene_to_file(MENU_SCENE)
	elif _focus_ui == "fly" or GameState.is_unlocked(_selected):
		if GameState.is_unlocked(_selected):
			_start_level(_selected)
		else:
			_set_ui("map")

func _select(n: int, ui: String) -> void:
	_selected = n
	_focus_ui = ui
	_refresh()

func _set_ui(ui: String) -> void:
	_focus_ui = ui
	_refresh()

func _refresh() -> void:
	_credits.text = "Bank: %d cr     Cleared: %d / %d" % [GameState.bank, GameState.levels_cleared(), LevelDB.count()]
	var def := LevelDB.get_def(_selected)
	var unlocked := GameState.is_unlocked(_selected)
	var done: bool = GameState.cleared.has(_selected)
	var boss: String = Boss.NAMES[int(def["boss"])]
	_card_title.text = "%d. %s" % [_selected, def["name"]]
	var pay := "Clear bonus %d cr" % LevelDB.clear_bonus(_selected)
	if done:
		pay = "Replay pay x%.1f  ·  best %d" % [GameState.REPLAY_FACTOR, int(GameState.best_scores.get(_selected, 0))]
	elif not unlocked:
		pay = "Locked  ·  clear the previous sortie"
	_card_body.text = "%s  ·  %s\n%s\nBoss: %s\n%s" % [
		Config.BIOME_NAMES[int(def["biome"])], def["time"], def["sub"], boss, pay]
	_fly.disabled = not unlocked
	_fly.modulate = Color.WHITE if unlocked else Color(0.55, 0.55, 0.55)
	_fly.release_focus()
	_hangar.release_focus()
	_menu.release_focus()
	if _focus_ui == "fly" and unlocked:
		_fly.grab_focus()
	elif _focus_ui == "hangar":
		_hangar.grab_focus()
	elif _focus_ui == "menu":
		_menu.grab_focus()
	_paths.queue_redraw()
	_labels.queue_redraw()
	for m in _markers:
		(m as MarkerDot).selected = (m as MarkerDot).level_no == _selected
		m.queue_redraw()

func _start_level(n: int) -> void:
	if not GameState.is_unlocked(n):
		return
	Sfx.play("ui", 0)
	GameState.begin_sortie(n)
	get_tree().change_scene_to_file(LEVEL_SCENE)

func _draw_paths(c: Control) -> void:
	var phase := Time.get_ticks_msec() / 1000.0 * 28.0
	for n in range(1, LevelDB.count()):
		var a := MapProj.marker_pos(n)
		var b := MapProj.marker_pos(n + 1)
		var open := GameState.is_unlocked(n + 1) or GameState.cleared.has(n)
		var col := Color(0.95, 0.82, 0.35, 0.9) if open else Color(0.55, 0.58, 0.6, 0.35)
		_dash(c, a, b, col, 2.0, 7.0, 5.0, phase)

func _dash(c: Control, a: Vector2, b: Vector2, col: Color, width: float, dash: float, gap: float, phase: float) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 1.0:
		return
	var dir := delta / length
	var pat := dash + gap
	var d := fposmod(-phase, pat)
	while d < length:
		var d2: float = minf(d + dash, length)
		c.draw_line(a + dir * d, a + dir * d2, col, width, true)
		d += pat

func _draw_labels(c: Control) -> void:
	for n in range(1, LevelDB.count() + 1):
		var def := LevelDB.get_def(n)
		var pos := MapProj.marker_pos(n) + MapProj.label_off(n)
		var unlocked := GameState.is_unlocked(n)
		var done: bool = GameState.cleared.has(n)
		var col := Color(0.82, 0.84, 0.86, 0.92)
		if done:
			col = Color(0.95, 0.9, 0.65, 1.0)
		elif unlocked:
			col = Color(0.85, 1.0, 0.9, 1.0)
		if n == _selected:
			col = Color.WHITE
		var fs := 13 if n != _selected else 15
		var text := str(def["name"])
		var size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var off := MapProj.label_off(n)
		# Anchor the label so it grows away from the marker.
		var origin := pos
		if off.x < 0:
			origin.x -= size.x
		elif off.x == 0:
			origin.x -= size.x * 0.5
		origin.y += 4
		c.draw_string(_font, origin + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.7))
		c.draw_string(_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		if done and (n == _selected or MapProj.label_off(n).length() >= 18.0):
			# In the tight Riga cluster, only the selected cleared site shows a score on the map.
			var isolated := true
			if n != _selected:
				var here := MapProj.marker_pos(n)
				for other in range(1, LevelDB.count() + 1):
					if other == n:
						continue
					if here.distance_to(MapProj.marker_pos(other)) < 26.0:
						isolated = false
						break
			if n == _selected or isolated:
				var score := "best %d" % int(GameState.best_scores.get(n, 0))
				c.draw_string(_font, origin + Vector2(1, 13), score, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0, 0.7))
				c.draw_string(_font, origin + Vector2(0, 12), score, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Config.C_CREDIT)


class DrawLayer extends Control:
	var cb: Callable
	func _draw() -> void:
		if cb.is_valid():
			cb.call(self)


class MarkerDot extends Control:
	var level_no := 1
	var selected := false

	func _draw() -> void:
		var r := size * 0.5
		var center := r
		var unlocked := GameState.is_unlocked(level_no)
		var done: bool = GameState.cleared.has(level_no)
		var next := unlocked and not done
		var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() / 1000.0 * TAU * 1.15)
		if next:
			var glow := r.x + 7.0 + pulse * 4.0
			draw_circle(center, glow, Color(0.3, 1.0, 0.45, 0.18 + 0.18 * pulse))
			draw_arc(center, r.x + 3.0 + pulse * 2.0, 0, TAU, 28, Color(0.4, 1.0, 0.5, 0.45 + 0.4 * pulse), 2.0, true)
		if selected:
			draw_arc(center, r.x - 1.0, 0, TAU, 24, Color(1, 1, 1, 0.95), 2.0, true)
		var fill := Color(0.45, 0.47, 0.5)
		var ring := Color(0.25, 0.25, 0.28)
		if done:
			fill = Color(0.25, 0.55, 0.3)
			ring = Color(0.95, 0.82, 0.35)
		elif next:
			fill = Color(0.15, 0.45, 0.25)
			ring = Color(0.4, 1.0, 0.5)
		elif unlocked:
			fill = Color(0.2, 0.35, 0.4)
			ring = Color(0.7, 0.9, 0.8)
		if level_no == 12:
			_draw_flame(center, r.x - 3.0, fill, ring)
		else:
			draw_circle(center, r.x - 5.0, fill)
			draw_arc(center, r.x - 5.0, 0, TAU, 20, ring, 2.0, true)
		if done:
			# Checkmark.
			var a := center + Vector2(-5, 0)
			var b := center + Vector2(-1, 5)
			var d := center + Vector2(7, -6)
			draw_line(a, b, Color(1, 1, 0.85), 2.2, true)
			draw_line(b, d, Color(1, 1, 0.85), 2.2, true)

	func _draw_flame(center: Vector2, rad: float, fill: Color, ring: Color) -> void:
		var flame := PackedVector2Array([
			center + Vector2(0, -rad - 3),
			center + Vector2(rad * 0.7, -rad * 0.1),
			center + Vector2(rad * 0.45, rad * 0.85),
			center + Vector2(-rad * 0.45, rad * 0.85),
			center + Vector2(-rad * 0.7, -rad * 0.1),
		])
		var lit := fill.lerp(Color(1.0, 0.45, 0.15), 0.55)
		draw_colored_polygon(flame, lit)
		draw_polyline(flame + PackedVector2Array([flame[0]]), ring, 2.0, true)
