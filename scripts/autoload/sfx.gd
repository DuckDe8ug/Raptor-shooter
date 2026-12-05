extends Node
## Autoload "Sfx": plays named sounds from res://assets/audio/sfx/*.ogg, falling
## back to a short procedural beep if a file is missing (so the game always has audio).
## Volume is applied on the SFX bus by GameState.apply_volumes().

const DIR := "res://assets/audio/sfx/"
const RATE := 22050
const POOL_SIZE := 12

## Logical name -> filename (without extension). Several logical names can share a file.
const FILES := {
	"shoot": "player_shot",
	"player_shot": "player_shot",
	"missile": "missile",
	"laser": "laser",
	"enemy_shot": "enemy_shot",
	"hit": "hit",
	"explode": "explode",
	"explode_big": "explode_big",
	"emp": "emp",
	"megabomb": "megabomb",
	"pickup": "pickup",
	"credits": "credits",
	"shield_hit": "shield_hit",
	"hurt": "shield_hit",
	"ui": "ui",
	"ui_buy": "ui_buy",
}

var _sounds := {}            # logical name -> AudioStream
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_played := {}       # name -> msec, used to rate-limit spammy sounds

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.volume_db = 0.0
		add_child(p)
		_players.append(p)
	# Procedural fallbacks first, then overlay any file that exists.
	_sounds["shoot"] = _tone(900.0, 500.0, 0.06, false)
	_sounds["hit"] = _tone(300.0, 200.0, 0.05, true)
	_sounds["explode"] = _tone(180.0, 40.0, 0.35, true)
	_sounds["explode_big"] = _tone(140.0, 30.0, 0.7, true)
	_sounds["emp"] = _tone(1200.0, 80.0, 0.6, false)
	_sounds["megabomb"] = _tone(200.0, 40.0, 0.9, true)
	_sounds["pickup"] = _tone(600.0, 1200.0, 0.1, false)
	_sounds["credits"] = _tone(800.0, 1400.0, 0.08, false)
	_sounds["hurt"] = _tone(220.0, 90.0, 0.25, true)
	_sounds["shield_hit"] = _tone(900.0, 300.0, 0.15, false)
	_sounds["ui"] = _tone(700.0, 900.0, 0.05, false)
	_sounds["ui_buy"] = _tone(500.0, 1200.0, 0.18, false)
	_sounds["missile"] = _tone(400.0, 200.0, 0.2, true)
	_sounds["laser"] = _tone(800.0, 800.0, 0.12, false)
	_sounds["enemy_shot"] = _tone(280.0, 120.0, 0.1, false)
	_sounds["player_shot"] = _sounds["shoot"]
	for logical in FILES:
		var path := DIR + str(FILES[logical]) + ".ogg"
		if ResourceLoader.exists(path):
			_sounds[logical] = load(path)

## Play a named sound. `min_gap_ms` rate-limits repeated calls (0 = always).
func play(sound: String, min_gap_ms: int = 30) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(sound, -1000)) < min_gap_ms:
		return
	_last_played[sound] = now
	if not _sounds.has(sound):
		return
	var p := _players[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = _sounds[sound]
	p.play()

func _tone(f0: float, f1: float, dur: float, noise: bool) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var k := float(i) / n
		phase += TAU * lerpf(f0, f1, k) / RATE
		var s := (randf() * 2.0 - 1.0) if noise else signf(sin(phase)) * 0.6
		data.encode_s16(i * 2, int(clampf(s * (1.0 - k) * 0.8, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w
