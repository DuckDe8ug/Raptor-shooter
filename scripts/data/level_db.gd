class_name LevelDB
extends RefCounted
## The campaign: 12 sorties. Each = N waves of a steady enemy stream, then a boss / mini-boss.
## `mix` = relative spawn weights, one per Enemy.Kind up to Enemy.SPAWNABLE:
##   [scout, diver, gunship, jammer, heli, sam, tank, splitter, minelayer, sniper].
## `biome` indexes Config.BIOME_NAMES / ScrollingBackground.BG_NAMES.
## `boss` indexes Boss.NAMES; `boss_hp` is the absolute boss HP for that level.
## `cm` multiplies enemy credit values (tuned so income tracks hangar prices, see DESIGN.md).

const LEVELS := [
	{"name": "Daugavgrīva",  "sub": "Fortress at the river mouth", "biome": 4, "time": "Dawn",  "tint": Color(1.0, 0.86, 0.78), "waves": 4, "mix": [9, 1, 0, 0, 0, 0, 0, 0, 0, 0], "boss": 2, "boss_hp": 125,   "cm": 1.22},
	{"name": "Jūrmala",      "sub": "Beach resort under attack",   "biome": 1, "time": "Day",   "tint": Color(1.0, 1.0, 1.0),   "waves": 4, "mix": [7, 3, 0, 0, 2, 0, 0, 0, 0, 0], "boss": 3, "boss_hp": 210,  "cm": 1.17},
	{"name": "Rīga",         "sub": "Old town and the Daugava",    "biome": 0, "time": "Dusk",  "tint": Color(1.0, 0.76, 0.62), "waves": 4, "mix": [6, 3, 2, 0, 1, 0, 0, 0, 0, 1], "boss": 0, "boss_hp": 364,  "cm": 1.08},
	{"name": "Sigulda",      "sub": "Gauja valley forests",        "biome": 2, "time": "Morning", "tint": Color(0.95, 1.0, 0.95), "waves": 5, "mix": [5, 3, 2, 0, 2, 0, 0, 2, 0, 1], "boss": 2, "boss_hp": 364, "cm": 0.99},
	{"name": "Cēsis",        "sub": "Medieval rooftops",           "biome": 0, "time": "Day",   "tint": Color(1.0, 1.0, 1.0),   "waves": 5, "mix": [4, 3, 3, 2, 1, 0, 0, 2, 0, 2], "boss": 1, "boss_hp": 602,  "cm": 0.95},
	{"name": "Ķemeri bog",   "sub": "Boardwalks in the mist",      "biome": 3, "time": "Overcast", "tint": Color(0.82, 0.88, 0.88), "waves": 5, "mix": [4, 2, 2, 4, 1, 0, 0, 2, 2, 1], "boss": 3, "boss_hp": 588, "cm": 0.90},
	{"name": "Liepāja",      "sub": "Naval port defence line",     "biome": 5, "time": "Dusk",  "tint": Color(1.0, 0.72, 0.6),  "waves": 6, "mix": [3, 3, 3, 1, 2, 2, 0, 1, 2, 1], "boss": 4, "boss_hp": 979,  "cm": 0.85},
	{"name": "Ventspils",    "sub": "Oil port at night",           "biome": 5, "time": "Night", "tint": Color(0.5, 0.58, 0.85), "waves": 6, "mix": [3, 3, 3, 2, 2, 2, 2, 2, 2, 1], "boss": 0, "boss_hp": 979,  "cm": 0.81},
	{"name": "Rēzekne",      "sub": "Snowbound Latgale forests",   "biome": 6, "time": "Night", "tint": Color(0.5, 0.6, 0.8),   "waves": 6, "mix": [3, 5, 2, 2, 2, 1, 2, 2, 1, 2], "boss": 1, "boss_hp": 1260,  "cm": 0.79},
	{"name": "Kolka",        "sub": "The cape in a storm",         "biome": 7, "time": "Storm", "tint": Color(0.6, 0.66, 0.78), "waves": 6, "mix": [3, 3, 3, 3, 3, 2, 1, 2, 3, 1], "boss": 4, "boss_hp": 1680, "cm": 0.77},
	{"name": "Teiču bog",    "sub": "Nature reserve at midnight",  "biome": 3, "time": "Night", "tint": Color(0.45, 0.55, 0.8), "waves": 6, "mix": [3, 3, 3, 4, 2, 1, 2, 3, 2, 2], "boss": 3, "boss_hp": 1400, "cm": 0.74},
	{"name": "Rīga: Last Stand", "sub": "Defend the capital",      "biome": 0, "time": "Night fire", "tint": Color(0.85, 0.55, 0.55), "waves": 6, "mix": [3, 4, 4, 4, 3, 2, 3, 3, 2, 3], "boss": 4, "boss_hp": 2380, "cm": 0.72},
]

static func count() -> int:
	return LEVELS.size()

## 1-based level number -> definition.
static func get_def(level_number: int) -> Dictionary:
	return LEVELS[clampi(level_number, 1, LEVELS.size()) - 1]

## Credits for finishing a sortie (reduced on replays by GameState.REPLAY_FACTOR).
static func clear_bonus(level_number: int) -> int:
	return 250 + 120 * (level_number - 1)

## Regular enemy HP multiplier for this level / wave.
static func hp_scale(level_number: int, wave_index: int) -> float:
	return 1.0 + 0.45 * (level_number - 1) + 0.03 * wave_index

## 0..1 difficulty used by the wave director.
static func intensity(level_number: int, wave_index: int, waves: int) -> float:
	return clampf((level_number - 1) / 11.0 * 0.65 + float(wave_index) / maxf(1.0, waves - 1.0) * 0.2, 0.0, 1.0)
