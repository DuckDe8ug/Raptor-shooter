class_name Config
extends RefCounted
## Global constants: screen size, collision layers, balance knobs, palette.
## Keep tweakable numbers here so balancing doesn't mean hunting through scripts.

const SCREEN := Vector2(540, 960)

# Collision layers (bitmask values, see Project Settings > Layer Names).
const L_PLAYER := 1
const L_ENEMY := 2
const L_PLAYER_BULLET := 4
const L_ENEMY_BULLET := 8
const L_PICKUP := 16

const WAVES_PER_LEVEL := 3   # regular waves before each boss
const MAX_LEVEL := 4         # beating level 4's boss wins the run

const BIOME_NAMES := ["Old Town", "Baltic Coast", "Pine Forest", "Raised Bog", "Daugava River", "Seaport", "Winter Latgale", "Kolka Dunes"]

# Palette (radar-green / amber on dark).
const C_PLAYER := Color(0.45, 0.9, 1.0)
const C_PLAYER_BULLET := Color(0.6, 1.0, 0.9)
const C_ENEMY_BULLET := Color(1.0, 0.45, 0.25)
const C_ENEMY := Color(0.95, 0.35, 0.3)
const C_RADAR := Color(0.3, 1.0, 0.45)
const C_EMP := Color(0.4, 0.6, 1.0)
const C_CREDIT := Color(1.0, 0.85, 0.25)
const C_UI := Color(0.8, 1.0, 0.9)

## Is this point inside the playfield (plus a margin)?
static func on_screen(p: Vector2, margin: float = 0.0) -> bool:
	return p.x > -margin and p.x < SCREEN.x + margin and p.y > -margin and p.y < SCREEN.y + margin
