extends Node
## Autoload "GameState". Two layers of state:
##   PERSISTENT (saved to user://save.json): bank credits, permanent upgrade tiers, cleared levels,
##     best score per level, consumable stock (EMP charges, mega bombs, repair kits).
##   SORTIE (one level attempt): hull/shield, credits collected, score, radar lock, ...
## Flow: map -> begin_sortie(level) -> play -> finish_sortie(victory) -> map/hangar.
## Replays of cleared levels pay REPLAY_FACTOR of the credits; dying keeps DEATH_KEEP of what you collected.

signal stats_changed
signal shake_requested(amount: float)   # Level listens and shakes the camera

const SAVE_VERSION := 1
const MAX_EMP := 5
const MAX_BOMBS := 3
const MAX_KITS := 3
const REPLAY_FACTOR := 0.7     # credits multiplier when replaying a cleared level
const DEATH_KEEP := 0.5        # share of sortie credits kept if you die / abort

var save_path := "user://save.json"   # tests point this elsewhere

# --- persistent ---------------------------------------------------------------
var bank := 0
var upgrades := {}             # upgrade id -> tier owned (see ShopDB)
var cleared := {}              # level number -> true
var best_scores := {}          # level number -> best score
var emp_stock := 2
var bomb_stock := 0
var kit_stock := 0
var music_vol := 0.8          # 0..1, applied to the Music bus
var sfx_vol := 0.85            # 0..1, applied to the SFX bus

# --- sortie ------------------------------------------------------------------
var level := 1
var wave := 0
var score := 0
var credits := 0               # credits collected this sortie (already includes replay factor)
var is_replay := false
var cannon_level := 1
var max_hull := 100.0
var hull := 100.0
var max_shield := 40.0
var shield := 40.0
var emp_charges := 0
var bomb_charges := 0
var kits := 0
var radar_time := 0.0
var _credit_f := 0.0
var _start_emp := 0
var _start_bombs := 0
var _start_kits := 0

func _ready() -> void:
	load_game()
	apply_volumes()

# --- queries ---------------------------------------------------------------------

## Tier of a permanent upgrade (0 = not owned).
func mod(id: String) -> int:
	return int(upgrades.get(id, 0))

func is_unlocked(level_number: int) -> bool:
	return level_number == 1 or cleared.has(level_number - 1)

func levels_cleared() -> int:
	return cleared.size()

## Enemies fire this much faster / their bullets fly this much faster deeper into the campaign.
func enemy_fire_scale() -> float:
	return 1.0 + 0.12 * (level - 1)

func enemy_damage_scale() -> float:
	return 1.0 + 0.08 * (level - 1)

# --- save / load -------------------------------------------------------------------

func has_save() -> bool:
	return FileAccess.file_exists(save_path)

func save_game() -> void:
	var data := {
		"version": SAVE_VERSION,
		"bank": bank,
		"upgrades": upgrades,
		"cleared": cleared.keys(),
		"best_scores": best_scores,
		"emp_stock": emp_stock,
		"bomb_stock": bomb_stock,
		"kit_stock": kit_stock,
		"music_vol": music_vol,
		"sfx_vol": sfx_vol,
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))

## Loads the save; returns false if there is none (or it is unreadable) and leaves defaults.
func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed
	bank = int(d.get("bank", 0))
	upgrades = {}
	for k in d.get("upgrades", {}):
		upgrades[str(k)] = int(d["upgrades"][k])
	cleared = {}
	for n in d.get("cleared", []):
		cleared[int(n)] = true
	best_scores = {}
	for k in d.get("best_scores", {}):
		best_scores[int(k)] = int(d["best_scores"][k])
	emp_stock = int(d.get("emp_stock", 2))
	bomb_stock = int(d.get("bomb_stock", 0))
	kit_stock = int(d.get("kit_stock", 0))
	music_vol = clampf(float(d.get("music_vol", music_vol)), 0.0, 1.0)
	sfx_vol = clampf(float(d.get("sfx_vol", sfx_vol)), 0.0, 1.0)
	apply_volumes()
	stats_changed.emit()
	return true

## Wipes progress and writes a fresh save.
func new_game() -> void:
	bank = 0
	upgrades = {}
	cleared = {}
	best_scores = {}
	emp_stock = 2
	bomb_stock = 0
	kit_stock = 0
	save_game()
	stats_changed.emit()

# --- sortie lifecycle ----------------------------------------------------------------

## Prepare ship stats from permanent upgrades and start counting a fresh sortie.
func begin_sortie(level_number: int) -> void:
	level = level_number
	wave = 0
	score = 0
	credits = 0
	_credit_f = 0.0
	is_replay = cleared.has(level_number)
	cannon_level = 1 + mod("cannon")
	max_hull = 100.0 + 20.0 * mod("hull_armor")
	hull = max_hull
	max_shield = 40.0 + 20.0 * mod("shield_cap")
	shield = max_shield
	emp_charges = emp_stock
	bomb_charges = bomb_stock
	kits = kit_stock
	_start_emp = emp_stock
	_start_bombs = bomb_stock
	_start_kits = kit_stock
	radar_time = 0.0
	stats_changed.emit()

## Ends the sortie, pays out and saves. Returns a summary dictionary for the end screen:
## {victory, collected, bonus, paid, first_clear, new_best, best, level}
func finish_sortie(victory: bool) -> Dictionary:
	var summary := {"victory": victory, "collected": credits, "bonus": 0, "level": level}
	summary["first_clear"] = victory and not cleared.has(level)
	if victory:
		var bonus := LevelDB.clear_bonus(level)
		if is_replay:
			bonus = int(round(bonus * REPLAY_FACTOR))
		summary["bonus"] = bonus
		summary["paid"] = credits + bonus
		cleared[level] = true
		emp_stock = emp_charges          # unspent consumables carry over
		bomb_stock = bomb_charges
		kit_stock = kits
	else:
		summary["paid"] = int(floor(credits * DEATH_KEEP))
		emp_stock = _start_emp           # nothing permanent (or consumable) is lost on defeat
		bomb_stock = _start_bombs
		kit_stock = _start_kits
	bank += int(summary["paid"])
	summary["new_best"] = score > int(best_scores.get(level, 0))
	if summary["new_best"]:
		best_scores[level] = score
	summary["best"] = int(best_scores.get(level, 0))
	summary["score"] = score
	save_game()
	stats_changed.emit()
	return summary

# --- in-sortie helpers ------------------------------------------------------------------

## Push music_vol / sfx_vol onto the audio buses. Volume 0 mutes the bus.
func apply_volumes() -> void:
	_set_bus("Music", music_vol)
	_set_bus("SFX", sfx_vol)

func set_music_vol(v: float) -> void:
	music_vol = clampf(v, 0.0, 1.0)
	apply_volumes()

func set_sfx_vol(v: float) -> void:
	sfx_vol = clampf(v, 0.0, 1.0)
	apply_volumes()

func _set_bus(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))

## Ask the camera to shake (amount ~ pixels: 4 light, 10 strong, 18 huge).
func shake(amount: float) -> void:
	shake_requested.emit(amount)

func add_score(n: int) -> void:
	score += n
	stats_changed.emit()

## Credit pickups call this. Applies the Black Market upgrade and the replay penalty.
func add_credits(n: int) -> void:
	add_credit_amount(float(n))

func add_credit_amount(n: float) -> void:
	_credit_f += n * (1.0 + 0.2 * mod("greed")) * (REPLAY_FACTOR if is_replay else 1.0)
	credits = int(_credit_f)
	stats_changed.emit()
