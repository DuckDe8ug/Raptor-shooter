class_name Hud
extends Control
## In-game heads-up display, drawn directly each frame (no scene nodes needed).

var level_name := ""
var boss: Boss                 # set by Level while a boss is alive
var _banner := ""
var _banner_time := 0.0
var _font: Font = ThemeDB.fallback_font

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_banner(text: String, seconds: float = 2.0) -> void:
	_banner = text
	_banner_time = seconds

func _process(delta: float) -> void:
	_banner_time -= delta
	queue_redraw()

func _text(pos: Vector2, s: String, size: int = 18, color: Color = Config.C_UI, align := HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(_font, pos, s, align, width, size, color)

func _bar(pos: Vector2, size: Vector2, ratio: float, color: Color) -> void:
	draw_rect(Rect2(pos, size), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(pos, Vector2(size.x * clampf(ratio, 0.0, 1.0), size.y)), color)
	draw_rect(Rect2(pos, size), Color(1, 1, 1, 0.35), false, 1.0)

func _draw() -> void:
	var gs := GameState
	var w := Config.SCREEN.x
	# Left column: hull, shield, EMP pips.
	_text(Vector2(12, 24), "HULL", 14)
	_bar(Vector2(60, 11), Vector2(150, 14), gs.hull / gs.max_hull, Color(0.9, 0.3, 0.3))
	_text(Vector2(12, 46), "SHLD", 14)
	_bar(Vector2(60, 33), Vector2(150, 14), gs.shield / gs.max_shield, Color(0.4, 0.8, 1.0))
	_text(Vector2(12, 68), "EMP", 14)
	for i in gs.emp_charges:
		draw_rect(Rect2(60 + i * 22, 56, 18, 14), Config.C_EMP)
	# Right column: score, sortie credits, level/wave.
	_text(Vector2(0, 24), "SCORE %d" % gs.score, 18, Config.C_UI, HORIZONTAL_ALIGNMENT_RIGHT, w - 12)
	var tag := "CREDITS %d%s" % [gs.credits, " (replay x%.1f)" % GameState.REPLAY_FACTOR if gs.is_replay else ""]
	_text(Vector2(0, 46), tag, 14, Config.C_CREDIT, HORIZONTAL_ALIGNMENT_RIGHT, w - 12)
	var waves := int(LevelDB.get_def(gs.level)["waves"])
	_text(Vector2(0, 68), "%s  W%d/%d" % [level_name, mini(gs.wave + 1, waves), waves], 14, Config.C_UI.darkened(0.2), HORIZONTAL_ALIGNMENT_RIGHT, w - 12)
	# Consumables.
	if gs.mod("megabomb") > 0:
		_text(Vector2(120, 68), "BOMB x%d" % gs.bomb_charges, 14, Color(1.0, 0.7, 0.3))
	if gs.kits > 0:
		_text(Vector2(12, 112), "REPAIR KIT x%d" % gs.kits, 13, Color(1.0, 0.5, 0.5))
	# Radar timer.
	if gs.radar_time > 0.0:
		_text(Vector2(12, 92), "RADAR LOCK  %.1fs  (+50%% dmg)" % gs.radar_time, 14, Config.C_RADAR)
	# Boss bar.
	if is_instance_valid(boss) and boss.arrived:
		var by := Config.SCREEN.y - 30.0
		_text(Vector2(0, by - 6.0), boss.boss_name(), 16, Config.C_ENEMY, HORIZONTAL_ALIGNMENT_CENTER, w)
		_bar(Vector2(70, by), Vector2(w - 140, 12), boss.hp / boss.max_hp, Config.C_ENEMY)
	# Banner.
	if _banner_time > 0.0:
		var a := clampf(_banner_time / 0.5, 0.0, 1.0)
		draw_multiline_string(_font, Vector2(0, 390), _banner, HORIZONTAL_ALIGNMENT_CENTER, w, 32, -1, Color(1, 1, 1, a))
