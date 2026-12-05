# BALTIC STATIC — Design Document

## Working title
Options considered: **Baltic Static** ← *used*, Jammer Sky, Daugava Dogfight.
(Change in `project.godot` → `config/name` and `TITLE` in `scripts/ui/main_menu.gd`.)

## Pitch
An arcade vertical-scrolling shooter in the spirit of *Raptor: Call of the Shadows* (1994) over a stylised Latvia — Riga, the Baltic coast, pine forest and bogs. Fly the lone interceptor against Soviet-era drones and aircraft. Your radio-engineer toolkit: **radar lock** (+50% damage), an **EMP pulse** (clears bullets, stuns), and a hangar full of **permanent upgrades** bought with credits from a 12-sortie campaign you can replay to grind.

## Campaign loop (Raptor-style)
1. **Level map**: a painted top-down map of Latvia. Markers sit at real lon/lat; a level unlocks when the previous one is cleared. Cleared sites show a check and best score, the next sortie pulses, and locked sites are greyed. Tap a marker for name / biome / boss / pay, then Fly.
2. **Sortie** (3–4 min): 4–6 waves of a steady enemy stream, then a boss / mini-boss. Collect credits, radar, EMP and repair pickups.
3. **Payout**: clear → collected credits + *clear bonus*. Die or abort → you keep **50%** of the credits you collected; nothing permanent or consumable is lost.
4. **Hangar**: spend the bank on permanent tiered upgrades, secondary weapons and consumables.
5. **Replay** any cleared level for **70%** credits (and 70% of the clear bonus) to afford gear for harder levels. Grinding works but is slower than progressing.
6. Progress is saved to `user://save.json` after every sortie and purchase. Main menu: **Continue / New Game** (New Game asks for a second press to erase).

Ship hull and shield refill at the start of every sortie (hull armour/shield upgrades are permanent); the Repair Kit consumable is an extra life.

## Controls
| Action | Keyboard | Gamepad |
|---|---|---|
| Move | WASD / Arrows | Left stick / D-pad |
| Fire (hold; secondaries fire with it) | Space / J / Z | A / Right trigger |
| EMP bomb | E / X / K | B / X |
| Mega bomb | Q | Y |
| Pause | Esc / P | Start |

## Player ship and weapons
- Base hull 100, shield 40 (regen after 2.5 s without damage).
- **EMP** (stock up to 5): expanding ring, destroys enemy bullets, stuns enemies 2.5 s (bosses 0.8 s), 8 damage.
- **Mega bomb** (needs Bay, stock up to 3): 70 damage to everything on screen (bosses: 40 + 8% max HP), wipes bullets, big shake.
- **Repair Kit** (stock up to 3): when hull would hit 0, revive at 50% hull + full shield and 2 s invulnerability.
- **Radar lock** (pickup, 8 s + 3 s/tier): enemies show brackets and take +50% damage; your shots turn green.
- **Secondary weapons** (fire while the trigger is held): homing missiles (3 tiers), side lasers (3 tiers, T2 adds diagonals), rear gun (2 tiers, T2 is 3-way), **flak burst** (shells that pop into an 8/10/12-piece shrapnel ring), **arc coil** (chain lightning through 3/4/6 enemies, brief stun), **wingman drones** (1 → 2 escort drones, T3 doubles their fire rate).
- **Passive perks**: **Lucky Strike** crits (7%/tier, ×2.5), **Reactive Plating** (−8% damage taken per tier), **Nano Repair** (hull regen 0.6/1.2 hp/s after 3 s without a hit).

## Hangar: permanent upgrades (tier prices in credits)
| Category | Item | Effect per tier | Tier prices | Total |
|---|---|---|---|---|
| Primary | Pulse Cannon | +barrels (1→5-way) | 500 / 1200 / 2400 / 4200 | 8300 |
| Primary | Overclock | +15% fire rate | 300 / 600 / 1000 / 1600 | 3500 |
| Primary | Hot Rounds | +20% damage | 350 / 700 / 1200 / 1900 | 4150 |
| Primary | Wing Pods | +2 wing guns | 600 / 1500 | 2100 |
| Primary | Piercing Pulse | +1 pierce | 700 / 1800 | 2500 |
| Primary | Lucky Strike *(new)* | +7% crit chance (×2.5) | 450 / 1000 / 1800 | 3250 |
| Secondary | Homing Missiles | 2→4 missiles, faster, harder | 900 / 1800 / 3000 | 5700 |
| Secondary | Side Lasers | piercing sideways pulses | 1200 / 2400 / 3800 | 7400 |
| Secondary | Rear Gun | covers the tail | 600 / 1400 | 2000 |
| Secondary | Mega Bomb Bay | unlocks mega bombs | 800 | 800 |
| Secondary | Flak Burst *(new)* | shrapnel ring shells, 8/10/12 pieces | 800 / 1700 / 2800 | 5300 |
| Secondary | Arc Coil *(new)* | chain lightning 3/4/6 targets | 1100 / 2200 / 3500 | 6800 |
| Secondary | Wingman Drones *(new)* | 1 → 2 drones → double fire rate | 1000 / 2000 / 3200 | 6200 |
| Ship | Hull Armor | +20 max hull | 250 / 500 / 900 / 1400 / 2000 | 5050 |
| Ship | Shield Capacitor | +20 max shield | 300 / 600 / 1000 / 1500 | 3400 |
| Ship | Fast Recharge | +50% shield regen | 400 / 900 / 1600 | 2900 |
| Ship | Reactive Plating *(new)* | −8% damage taken | 400 / 900 / 1600 / 2400 | 5300 |
| Ship | Nano Repair *(new)* | +0.6 hp/s hull regen out of combat | 700 / 1500 | 2200 |
| Ship | Ion Thrusters | +10% speed | 300 / 700 / 1300 | 2300 |
| Ship | Wide-band EMP | +25% EMP radius | 400 / 900 / 1500 | 2800 |
| Ship | Salvage Beam | bigger pickup magnet | 250 / 500 / 900 | 1650 |
| Ship | Black Market | +20% credits | 500 / 1200 / 2400 | 4100 |
| Ship | Long-range Radar | +3 s radar lock | 350 / 800 / 1400 | 2550 |
| | **All permanent tiers (23 lines, 70 tiers)** | | | **90,250** (was 61,200) |

Consumables: EMP charge 150 (max 5), Mega bomb 250 (max 3), Repair kit 300 (max 3).

## Enemies
| Enemy | Pattern | HP | Base credits |
|---|---|---|---|
| Scout drone | sine-wave descent, single shots, groups of 3–6 | 3 | 4 |
| Diver | hovers, flashes (0.9 s telegraph), dives at you | 4 | 6 |
| Gunship | strafes, aimed 3-way spreads | 14 | 15 |
| Jammer | slow emitter, telegraphed 12-bullet rings | 22 | 22 |
| Strafer heli *(new, L2)* | hovers, strafes sideways, aimed 3-round bursts, leaves after ~13 s | 11 | 12 |
| Sniper bunker *(new, L3, ground)* | red laser sight tracks you, locks 0.3 s, then one very fast shot | 12 | 14 |
| Splitter *(new, L4)* | weaving cluster drone, twin shots; bursts into 3 homing splitlings | 9 (+3×1.5) | 10 (+3×2) |
| Minelayer *(new, L6)* | slow plane sowing proximity mines (8-way blast after 3.2 s or when you are close) | 14 (mine 2) | 16 (mine 1) |
| SAM launcher *(new, L7, ground)* | flashes, then fires a slow homing missile | 16 | 18 |
| Shield tank *(new, L8, ground)* | frontal shield soaks 60% of its HP worth of hits (EMP drops it), twin cannon shells | 24 (+14 shield) | 26 |

Ground units (sniper, SAM, tank, mines) ride the terrain scroll and draw under aircraft.
Scaling per level L: HP ×(1 + 0.45(L−1) + 0.03·wave), enemy fire rate ×(1 + 0.12(L−1)), bullet damage ×(1 + 0.08(L−1)), bullet speed +2%/level. Each level has its own enemy mix weights (see `level_db.gd`); every level up to 8 introduces at least one new enemy type, levels 9–12 mix all ten.

## Bosses and mini-bosses
1. **MAST MOTHER** – aimed fans → rotating spiral → signal rings.
2. **IRON GULL** – wide barrages → bullet curtains with a gap → aimed streams.
3. **RADAR DOME** (mini) – sweeping radar-beam bullet streams (mirrored in phase 2) → rings.
4. **DRONE CARRIER** (mini) – launches scouts, then divers; twin aimed bursts; rings.
5. **LEVIATHAN** (zeppelin) – spine turrets in turn → 7-way fans → curtains.
All have three HP phases, a HP bar, an invulnerable entrance, and shower credits plus repair/EMP drops. Each sortie's boss HP is set in `level_db.gd`.

## Levels
| # | Level | Biome | Time | Waves | New enemies | Boss | Boss HP | Clear bonus |
|---|---|---|---|---|---|---|---|---|
| 1 | Daugavgrīva | Daugava River | Dawn | 4 | Scout, Diver | Radar Dome (mini) | 125 | 250 |
| 2 | Jūrmala | Baltic Coast | Day | 4 | Strafer heli | Drone Carrier (mini) | 210 | 370 |
| 3 | Rīga | Old Town | Dusk | 4 | Gunship, Sniper bunker | Mast Mother | 364 | 490 |
| 4 | Sigulda | Pine Forest | Morning | 5 | Splitter | Radar Dome | 364 | 610 |
| 5 | Cēsis | Old Town | Day | 5 | Jammer | Iron Gull | 602 | 730 |
| 6 | Ķemeri bog | Raised Bog | Overcast | 5 | Minelayer | Drone Carrier | 588 | 850 |
| 7 | Liepāja | Seaport | Dusk | 6 | SAM launcher | Leviathan | 979 | 970 |
| 8 | Ventspils | Seaport | Night | 6 | Shield tank | Mast Mother | 979 | 1090 |
| 9 | Rēzekne | Winter Latgale | Night | 6 | (all, diver-heavy) | Iron Gull | 1260 | 1210 |
| 10 | Kolka | Kolka Dunes | Storm | 6 | (all, minelayer/heli-heavy) | Leviathan | 1680 | 1330 |
| 11 | Teiču bog | Raised Bog | Night | 6 | (all, jammer-heavy) | Drone Carrier | 1400 | 1450 |
| 12 | Rīga: Last Stand | Old Town | Night fire | 6 | (all, densest) | Leviathan | 2380 | 1570 |

Biomes (8 painted tiles + animated props): Old Town (lamp glints), Baltic Coast (gulls, foam), Pine Forest (birds), Raised Bog (drifting mist), Daugava River (barges in two lanes), Seaport (tugboats), Winter Latgale (falling snow), Kolka Dunes (gulls, storm foam).
Time-of-day is a colour tint over the biome painting (dawn warm, dusk orange, night blue, storm grey).

## Pacing
`WaveDirector` schedules *groups* across each 30 s wave: group size is capped (scouts 3–6, divers 2–4, gunships 1–2, jammers 1), the pause between groups shrinks from 2.0 s to 0.55 s with intensity, and groups can overlap slightly, so there are no long gaps or sudden spikes. Waves flow into each other: the next wave starts once spawning is done and ≤2 enemies remain (or after a 10 s straggler timeout). Wave 1 never contains jammers. Result: 3–4 minute sorties.

## Economy (balance sheet)
- Enemy credit = base value × level multiplier `cm` (1.2 on level 1 falling to 0.72 on level 12 because enemies are tankier and denser). Bosses drop ×10 pieces. Clear bonus = 250 + 120·(L−1) (replay: ×0.7). Replay and defeat rules: 70% / 50%.
- Measured income per first clear by the test bot after the variety update (collected + bonus): 615, 938, 1004, 1296, 1516, 1964, 2086, 2169, 2361, 2481, 2839, 2643 credits for levels 1–12, about **21,900 in total** (all 18 sorties incl. replays/defeats paid 25,032) against **90,250** for every permanent tier. Maxing the ship takes ≈3–4× the campaign's income via replays; grinding stays optional, progress is not blocked.
- Replay of level 12 pays ≈1,900; a replay of an earlier level is a worse deal, so the best grind is the highest cleared level.
- Early game: first items (Overclock 300, Hull Armor 250, Hot Rounds 350) are affordable after level 1 (≈650 cr); the first big spike is Pulse Cannon tier 1 (500) after level 2.

### Bot results (artificial skill)
In `tools/smoke_test.gd` a mediocre bot (dodges only close bullets, ignores 40% of frames) cleared all 12 levels in **18 sorties: 2 replays and 4 losses** (L4, L5, and twice on L8 where the shield tank arrives) with 23 tiers bought by level 12 (it now also buys Reactive Plating, Wingman, Lucky Strike and Arc Coil). Before the variety update it needed 13–16 sorties, so the new enemies make the mid-game a little harder; level 8 is the main spike. See README for the log format.

## Art direction
- **Now:** everything is drawn in code with vector shapes (no assets) — clean "radar/phosphor" look: dark terrain, bright cyan player, red/orange enemies, green radar UI.
- **Next:** swap to sprites. Free sources: **Kenney.nl** (CC0: *Space Shooter Redux/Extension*, *Pixel Shmup*), **OpenGameArt.org** (check each licence), **itch.io free assets**. Keep a consistent palette; add a subtle CRT/scan-line shader and screen shake. Latvian-flavoured terrain tiles are worth drawing by hand (red-brick Riga rooftops, Art Nouveau facades).
- UI font: free pixel/mono font (e.g. *Press Start 2P*, SIL OFL).

## Audio
All music and SFX are original, written in Python (`tools/make_music.py`, `tools/make_sfx.py`) and rendered to OGG Vorbis. Nothing is copyrighted.

**Music** (seamless loops except the stingers), played by the Music autoload with a ~0.85 s crossfade:
| Track | Role | Length | Notes |
|---|---|---|---|
| `menu` | Main menu, hangar, level map | 76 s | Calm D Dorian, folk-ish lead, soft drone |
| `level_a` | Day / dawn / dusk sorties | 65 s | Driving E minor, 132 BPM |
| `level_b` | Night / storm / overcast sorties | 66 s | Darker A Phrygian, 116 BPM |
| `boss` | Every boss / mini-boss | 63 s | Intense E Phrygian, 152 BPM |
| `victory` | Sortie cleared stinger | 5 s | D major fanfare |
| `gameover` | Defeat stinger | 6 s | Falling D minor |

**SFX:** player shot, missile launch, laser, enemy shot, hit, small / big explosion, EMP, mega bomb, pickup, credits, shield hit, UI click, purchase. Procedural beeps remain as a fallback if a file is missing.

Volume: Master / Music / SFX buses, sliders in the main-menu Options popup, stored in the save file (`music_vol`, `sfx_vol`). New Game does not reset volume.

## Monetisation & publishing
- **itch.io first**: web (HTML5) demo playable in the browser + downloadable Linux/Windows builds; "pay what you want", suggested **€3–5**, free demo with levels 1–2. Use itch's `butler` for updates. Good for feedback and a devlog.
- **Steam later**: needs a $100 app fee (recoupable), store page with trailer/screenshots, Steam achievements and Steam Deck verification (gamepad is already first-class). Price idea **€4.99–€7.99** at launch, 10–20 % launch discount. Wishlist-building starts ~3 months before launch.
- Licensing: keep a `CREDITS.md` of all third-party assets; prefer CC0 / CC-BY with attribution.
- Marketing: devlogs on itch + Reddit (r/godot, r/shmups, r/latvia), short GIFs of the EMP effect; the Latvian setting is the hook.

## Milestone roadmap to v1
| Milestone | Scope |
|---|---|
| **M0 Prototype** ✅ | Menu, AI sprites, 4 biomes, 4 enemies, 5 bosses, campaign + save, hangar, secondary weapons. |
| **M1 Feel** | Screen shake polish, hit-stop, difficulty modes, options menu (volume, fullscreen, remap). |
| **M2 Content** | 8–10 enemy types, ground targets, hand-authored wave scripts for key moments, level intros, more bosses. |
| **M3 Art & audio** | Animated sprites, music + real SFX, a real map illustration. |
| **M4 Meta** | Achievements, local leaderboards, new-game-plus. |
| **M5 Release candidate** | Playtesting, export presets (Linux/Windows/Web), itch page. **v1.0 on itch.io.** |
| **M6 Steam** | Steamworks integration, store page, Steam Deck test, launch. |
