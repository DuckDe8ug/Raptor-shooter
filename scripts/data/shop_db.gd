class_name ShopDB
extends RefCounted
## The hangar: permanent tiered upgrades + consumables. All prices in credits.
## Passive upgrades are read through GameState.mod("id") (= tier owned) in Player etc.
## To add one: add a dictionary to ITEMS (prices = one entry per tier) and use mod("id") where it matters.

const ITEMS := [
	# --- primary weapons
	{"id": "cannon",     "cat": "PRIMARY WEAPON",   "name": "Pulse Cannon",    "desc": "More barrels per tier (up to 5-way)",     "prices": [500, 1200, 2400, 4200]},
	{"id": "fire_rate",  "cat": "PRIMARY WEAPON",   "name": "Overclock",       "desc": "+15% fire rate per tier",                 "prices": [300, 600, 1000, 1600]},
	{"id": "damage",     "cat": "PRIMARY WEAPON",   "name": "Hot Rounds",      "desc": "+20% bullet damage per tier",             "prices": [350, 700, 1200, 1900]},
	{"id": "wing_guns",  "cat": "PRIMARY WEAPON",   "name": "Wing Pods",       "desc": "+2 wing guns per tier",                   "prices": [600, 1500]},
	{"id": "pierce",     "cat": "PRIMARY WEAPON",   "name": "Piercing Pulse",  "desc": "Bullets pass through +1 enemy per tier",  "prices": [700, 1800]},
	{"id": "crit",       "cat": "PRIMARY WEAPON",   "name": "Lucky Strike",    "desc": "+7% chance per tier for x2.5 critical hits", "prices": [450, 1000, 1800]},
	# --- secondary weapons (fire while you hold the trigger)
	{"id": "missiles",   "cat": "SECONDARY WEAPON", "name": "Homing Missiles", "desc": "Seek the nearest enemy; more/faster per tier", "prices": [900, 1800, 3000]},
	{"id": "side_laser", "cat": "SECONDARY WEAPON", "name": "Side Lasers",     "desc": "Piercing pulses to both sides (T2: +diagonals)", "prices": [1200, 2400, 3800]},
	{"id": "rear_gun",   "cat": "SECONDARY WEAPON", "name": "Rear Gun",        "desc": "Covers your tail (T2: 3-way)",            "prices": [600, 1400]},
	{"id": "megabomb",   "cat": "SECONDARY WEAPON", "name": "Mega Bomb Bay",   "desc": "Unlocks mega bombs (key Q / Y button)",    "prices": [800]},
	{"id": "flak",       "cat": "SECONDARY WEAPON", "name": "Flak Burst",      "desc": "Shells burst into a ring of shrapnel (more/harder per tier)", "prices": [800, 1700, 2800]},
	{"id": "arc",        "cat": "SECONDARY WEAPON", "name": "Arc Coil",        "desc": "Chain lightning jumps between 3 / 4 / 6 enemies", "prices": [1100, 2200, 3500]},
	{"id": "wingman",    "cat": "SECONDARY WEAPON", "name": "Wingman Drones",  "desc": "T1: one escort drone, T2: two, T3: double fire rate", "prices": [1000, 2000, 3200]},
	# --- ship
	{"id": "hull_armor", "cat": "SHIP",             "name": "Hull Armor",      "desc": "+20 max hull per tier",                   "prices": [250, 500, 900, 1400, 2000]},
	{"id": "shield_cap", "cat": "SHIP",             "name": "Shield Capacitor","desc": "+20 max shield per tier",                 "prices": [300, 600, 1000, 1500]},
	{"id": "shield_regen","cat": "SHIP",            "name": "Fast Recharge",   "desc": "+50% shield regeneration per tier",       "prices": [400, 900, 1600]},
	{"id": "plating",    "cat": "SHIP",             "name": "Reactive Plating","desc": "-8% damage taken per tier",               "prices": [400, 900, 1600, 2400]},
	{"id": "nano",       "cat": "SHIP",             "name": "Nano Repair",     "desc": "Hull regenerates 0.6 / 1.2 hp/s when not hit for 3 s", "prices": [700, 1500]},
	{"id": "speed",      "cat": "SHIP",             "name": "Ion Thrusters",   "desc": "+10% ship speed per tier",                "prices": [300, 700, 1300]},
	{"id": "emp_radius", "cat": "SHIP",             "name": "Wide-band EMP",   "desc": "+25% EMP radius per tier",                "prices": [400, 900, 1500]},
	{"id": "magnet",     "cat": "SHIP",             "name": "Salvage Beam",    "desc": "Pickups fly to you from farther",         "prices": [250, 500, 900]},
	{"id": "greed",      "cat": "SHIP",             "name": "Black Market",    "desc": "+20% credits per tier",                   "prices": [500, 1200, 2400]},
	{"id": "radar_time", "cat": "SHIP",             "name": "Long-range Radar","desc": "Radar lock lasts +3 s per tier",          "prices": [350, 800, 1400]},
]

## Consumables: stock lives in GameState (`stock_var`); restocked any time, capped by `max`.
const CONSUMABLES := [
	{"id": "emp",  "cat": "CONSUMABLES", "name": "EMP Charge",  "desc": "Clears bullets, stuns enemies",           "price": 150, "max": 5},
	{"id": "bomb", "cat": "CONSUMABLES", "name": "Mega Bomb",   "desc": "Massive damage to everything on screen (needs Bay)", "price": 250, "max": 3},
	{"id": "kit",  "cat": "CONSUMABLES", "name": "Repair Kit",  "desc": "Auto-revives you at 50% hull when you would die", "price": 300, "max": 3},
]

static func item(id: String) -> Dictionary:
	for it in ITEMS:
		if it["id"] == id:
			return it
	for c in CONSUMABLES:
		if c["id"] == id:
			return c
	return {}

static func max_tier(id: String) -> int:
	return (item(id)["prices"] as Array).size()

static func tier(id: String) -> int:
	return GameState.mod(id)

static func is_maxed(id: String) -> bool:
	return tier(id) >= max_tier(id)

## Price of the next tier (permanent items).
static func next_price(id: String) -> int:
	return int(item(id)["prices"][tier(id)])

static func can_buy(id: String) -> bool:
	return not is_maxed(id) and GameState.bank >= next_price(id)

static func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	GameState.bank -= next_price(id)
	GameState.upgrades[id] = tier(id) + 1
	GameState.save_game()
	GameState.stats_changed.emit()
	return true

# --- consumables ----------------------------------------------------------------

static func stock(id: String) -> int:
	match id:
		"emp": return GameState.emp_stock
		"bomb": return GameState.bomb_stock
		_: return GameState.kit_stock

static func consumable_available(id: String) -> bool:
	if id == "bomb" and GameState.mod("megabomb") == 0:
		return false
	return stock(id) < int(item(id)["max"])

static func can_buy_consumable(id: String) -> bool:
	return consumable_available(id) and GameState.bank >= int(item(id)["price"])

static func buy_consumable(id: String) -> bool:
	if not can_buy_consumable(id):
		return false
	GameState.bank -= int(item(id)["price"])
	match id:
		"emp": GameState.emp_stock += 1
		"bomb": GameState.bomb_stock += 1
		_: GameState.kit_stock += 1
	GameState.save_game()
	GameState.stats_changed.emit()
	return true

## Total cost of every permanent tier (for the economy table / balance checks).
static func total_permanent_cost() -> int:
	var sum := 0
	for it in ITEMS:
		for p in it["prices"]:
			sum += int(p)
	return sum
