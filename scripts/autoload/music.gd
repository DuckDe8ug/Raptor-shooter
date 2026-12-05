extends Node
## Autoload "Music": plays looped tracks with a crossfade, plus one-shot stingers.
## Tracks live in res://assets/audio/music/*.ogg (see tools/make_music.py).
## If a file is missing the call is a no-op, so the game still runs silently.
## Volume is applied on the Music bus by GameState.apply_volumes().

const DIR := "res://assets/audio/music/"
const FADE := 0.85          # seconds for a loop crossfade
const STINGER_DUCK := 0.15  # loop volume while a stinger plays

var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _stinger: AudioStreamPlayer
var _front: AudioStreamPlayer
var _back: AudioStreamPlayer
var _current := ""
var _fade := 0.0
var _fading := false
var _streams := {}          # name -> AudioStream (or null if missing)
var _ducking := false
var _duck_t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_a = _make_player()
	_b = _make_player()
	_stinger = _make_player()
	_front = _a
	_back = _b
	for name in ["menu", "level_a", "level_b", "boss", "victory", "gameover"]:
		_streams[name] = _load_stream(name)

func _make_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	p.volume_db = -80.0
	add_child(p)
	return p

func _load_stream(name: String) -> AudioStream:
	var path := DIR + name + ".ogg"
	if not ResourceLoader.exists(path):
		push_warning("Music track missing: " + path)
		return null
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	return stream

## Level theme: "level_b" for night / storm / overcast, otherwise "level_a".
func theme_for_level(level_number: int) -> String:
	var t: String = str(LevelDB.get_def(level_number).get("time", ""))
	for tag in ["Night", "Storm", "Overcast"]:
		if tag in t:
			return "level_b"
	return "level_a"

## Crossfade to a named loop. Calling the already-playing track is a no-op.
func play_loop(track: String) -> void:
	if track == _current and _front.playing:
		return
	var stream: AudioStream = _streams.get(track)
	if stream == null:
		# Still stop the current track if we were asked to switch to a missing one.
		if _front.playing:
			_fade_out_only()
		_current = track
		return
	# Swap: back becomes the new front.
	_back.stop()
	_back.stream = stream
	_back.volume_db = -80.0
	_back.play()
	var tmp := _front
	_front = _back
	_back = tmp
	_current = track
	_fading = true
	_fade = 0.0
	_ducking = false

## Play a one-shot (victory / gameover). Ducks the loop, then leaves it faded out
## so the next scene can start a new loop.
func play_stinger(track: String) -> void:
	var stream: AudioStream = _streams.get(track)
	if stream == null:
		return
	# Stingers must not loop.
	if stream is AudioStreamOggVorbis:
		var copy: AudioStreamOggVorbis = stream.duplicate()
		copy.loop = false
		stream = copy
	_stinger.stop()
	_stinger.stream = stream
	_stinger.volume_db = 0.0
	_stinger.play()
	_ducking = true
	_duck_t = 0.0
	_fading = false

func stop(fade_out: bool = true) -> void:
	_current = ""
	if fade_out:
		_fade_out_only()
	else:
		_front.stop()
		_back.stop()
		_stinger.stop()

func _fade_out_only() -> void:
	_fading = true
	_fade = 0.0
	# Swap so _front is silent (no new stream) and _back is the outgoing track.
	if _front.playing:
		var tmp := _front
		_front = _back
		_back = tmp
		_front.stop()
		_front.volume_db = -80.0

func _process(delta: float) -> void:
	if _fading:
		_fade = minf(1.0, _fade + delta / FADE)
		_front.volume_db = linear_to_db(lerpf(0.0001, 1.0, _fade))
		_back.volume_db = linear_to_db(lerpf(1.0, 0.0001, _fade))
		if _fade >= 1.0:
			_fading = false
			_back.stop()
			_front.volume_db = 0.0
	if _ducking:
		_duck_t += delta
		var k := clampf(_duck_t / 0.4, 0.0, 1.0)
		_front.volume_db = linear_to_db(lerpf(1.0, STINGER_DUCK, k))
		if not _stinger.playing and _duck_t > 0.4:
			# Stinger finished: fade the loop all the way out.
			_ducking = false
			_fade_out_only()
			_current = ""
