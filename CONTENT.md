# Baltic Static — full content list

Generated for the variety update (Dec 2026). Numbers come from `scripts/data/*.gd`, `enemy.gd`, `boss.gd`.
**NEW** = added in this update.

## Totals at a glance
| Content | Count |
|---|---|
| Campaign levels | 12 |
| Biomes (painted backgrounds) | 8 (4 **NEW**) |
| Regular enemy types | 10 (6 **NEW**) + 2 spawned sub-units (mines, splitlings) |
| Bosses / mini-bosses | 5 (3 bosses, 2 mini-bosses), 3 HP phases each |
| Permanent hangar lines | 23 (6 **NEW**), 70 tiers, **90,250 cr** to max (was 61,200) |
| Consumables | 3 |
| In-level pickups | 4 |
| Music tracks / SFX | 6 / 14 |

## Levels
| # | Level | Biome | Time | Waves | Enemies introduced | Boss |
|---|---|---|---|---|---|---|
| 1 | Daugavgrīva — fortress at the river mouth | Daugava River **NEW** | Dawn | 4 | Scout drone, Diver | Radar Dome (mini) |
| 2 | Jūrmala — beach resort under attack | Baltic Coast | Day | 4 | Strafer heli **NEW** | Drone Carrier (mini) |
| 3 | Rīga — old town and the Daugava | Old Town | Dusk | 4 | Gunship, Sniper bunker **NEW** | Mast Mother |
| 4 | Sigulda — Gauja valley forests | Pine Forest | Morning | 5 | Splitter **NEW** | Radar Dome |
| 5 | Cēsis — medieval rooftops | Old Town | Day | 5 | Jammer | Iron Gull |
| 6 | Ķemeri bog — boardwalks in the mist | Raised Bog | Overcast | 5 | Minelayer **NEW** | Drone Carrier |
| 7 | Liepāja — naval port defence line | Seaport **NEW** | Dusk | 6 | SAM launcher **NEW** | Leviathan |
| 8 | Ventspils — oil port at night | Seaport **NEW** | Night | 6 | Shield tank **NEW** | Mast Mother |
| 9 | Rēzekne — snowbound Latgale forests | Winter Latgale **NEW** | Night | 6 | all 10 (diver-heavy) | Iron Gull |
| 10 | Kolka — the cape in a storm | Kolka Dunes **NEW** | Storm | 6 | all 10 (heli/minelayer-heavy) | Leviathan |
| 11 | Teiču bog — nature reserve at midnight | Raised Bog | Night | 6 | all 10 (jammer/splitter-heavy) | Drone Carrier |
| 12 | Rīga: Last Stand — defend the capital | Old Town | Night fire | 6 | all 10 (densest mix) | Leviathan |

Clear bonus 250 + 120·(L−1) cr; replays pay 70%, defeat keeps 50% of collected credits.

## Enemies
| Enemy | First level | HP* | Credits* | Behaviour |
|---|---|---|---|---|
| Scout drone | 1 | 3 | 4 | Sine-wave descent in groups of 3–6, single shots straight down. |
| Diver | 1 | 4 | 6 | Flies in, flashes a 0.9 s lock-on, then dives at your position. |
| Strafer heli **NEW** | 2 | 11 | 12 | Hovers, strafes side to side firing aimed 3-round bursts, leaves after ~13 s. |
| Gunship | 3 | 14 | 15 | Strafes the top of the screen with aimed 3-way spreads. |
| Sniper bunker **NEW** (ground) | 3 | 12 | 14 | Red laser sight tracks you, locks for 0.3 s, then one very fast heavy shot. |
| Splitter **NEW** | 4 | 9 | 10 | Weaving cluster drone with twin shots; dies into 3 splitlings. |
| Splitling **NEW** (spawned) | 4 | 1.5 | 2 | Scatters outwards, then homes on you; rams. |
| Jammer | 5 | 22 | 22 | Slow emitter that fires telegraphed 12-bullet signal rings. |
| Minelayer **NEW** | 6 | 14 | 16 | Slow plane that drops a proximity mine every ~1.1 s. |
| Sea mine **NEW** (spawned, ground) | 6 | 2 | 1 | Blinks, then bursts into 8 shrapnel orbs after 3.2 s or when you get close; shoot it first. |
| SAM launcher **NEW** (ground) | 7 | 16 | 18 | Flashes, then launches a slow homing missile that tracks you. |
| Shield tank **NEW** (ground) | 8 | 24 (+shield) | 26 | Frontal energy shield soaks hits (60% of HP) until broken or EMP-stunned; twin cannon shells. |

*Base values at level 1; HP ×(1 + 0.45(L−1) + 0.03·wave), credits × the level's `cm`. Ground units scroll with the terrain and draw under aircraft.

## Bosses
| Boss | Levels | Patterns (3 phases) |
|---|---|---|
| Radar Dome (mini) | 1, 4 | Sweeping radar-beam streams → mirrored sweeps → rings |
| Drone Carrier (mini) | 2, 6, 11 | Launches scouts, then divers; twin aimed bursts; rings |
| Mast Mother | 3, 8 | Aimed fans → rotating spiral → signal rings |
| Iron Gull | 5, 9 | Wide barrages → bullet curtains with a gap → aimed streams |
| Leviathan (zeppelin) | 7, 10, 12 | Spine turrets in turn → 7-way fans → curtains |

## Hangar: permanent upgrades
| Category | Line | Effect | Max tier | Tier prices (cr) | Total |
|---|---|---|---|---|---|
| Primary Weapon | Pulse Cannon | More barrels per tier (up to 5-way) | 4 | 500 / 1200 / 2400 / 4200 | 8,300 |
| Primary Weapon | Overclock | +15% fire rate per tier | 4 | 300 / 600 / 1000 / 1600 | 3,500 |
| Primary Weapon | Hot Rounds | +20% bullet damage per tier | 4 | 350 / 700 / 1200 / 1900 | 4,150 |
| Primary Weapon | Wing Pods | +2 wing guns per tier | 2 | 600 / 1500 | 2,100 |
| Primary Weapon | Piercing Pulse | Bullets pass through +1 enemy per tier | 2 | 700 / 1800 | 2,500 |
| Primary Weapon | Lucky Strike **NEW** | +7% chance per tier for x2.5 critical hits | 3 | 450 / 1000 / 1800 | 3,250 |
| Secondary Weapon | Homing Missiles | Seek the nearest enemy; more/faster per tier | 3 | 900 / 1800 / 3000 | 5,700 |
| Secondary Weapon | Side Lasers | Piercing pulses to both sides (T2: +diagonals) | 3 | 1200 / 2400 / 3800 | 7,400 |
| Secondary Weapon | Rear Gun | Covers your tail (T2: 3-way) | 2 | 600 / 1400 | 2,000 |
| Secondary Weapon | Mega Bomb Bay | Unlocks mega bombs (key Q / Y button) | 1 | 800 | 800 |
| Secondary Weapon | Flak Burst **NEW** | Shells burst into a ring of shrapnel (more/harder per tier) | 3 | 800 / 1700 / 2800 | 5,300 |
| Secondary Weapon | Arc Coil **NEW** | Chain lightning jumps between 3 / 4 / 6 enemies | 3 | 1100 / 2200 / 3500 | 6,800 |
| Secondary Weapon | Wingman Drones **NEW** | T1: one escort drone, T2: two, T3: double fire rate | 3 | 1000 / 2000 / 3200 | 6,200 |
| Ship | Hull Armor | +20 max hull per tier | 5 | 250 / 500 / 900 / 1400 / 2000 | 5,050 |
| Ship | Shield Capacitor | +20 max shield per tier | 4 | 300 / 600 / 1000 / 1500 | 3,400 |
| Ship | Fast Recharge | +50% shield regeneration per tier | 3 | 400 / 900 / 1600 | 2,900 |
| Ship | Reactive Plating **NEW** | -8% damage taken per tier | 4 | 400 / 900 / 1600 / 2400 | 5,300 |
| Ship | Nano Repair **NEW** | Hull regenerates 0.6 / 1.2 hp/s when not hit for 3 s | 2 | 700 / 1500 | 2,200 |
| Ship | Ion Thrusters | +10% ship speed per tier | 3 | 300 / 700 / 1300 | 2,300 |
| Ship | Wide-band EMP | +25% EMP radius per tier | 3 | 400 / 900 / 1500 | 2,800 |
| Ship | Salvage Beam | Pickups fly to you from farther | 3 | 250 / 500 / 900 | 1,650 |
| Ship | Black Market | +20% credits per tier | 3 | 500 / 1200 / 2400 | 4,100 |
| Ship | Long-range Radar | Radar lock lasts +3 s per tier | 3 | 350 / 800 / 1400 | 2,550 |
| | **All 23 lines** | | **70 tiers** | | **90,250** |

Primary total 23,800 · Secondary total 34,200 · Ship total 32,250. New lines add 29,050 cr.

## Consumables (restock any time in the hangar)
| Item | Price | Max | Effect |
|---|---|---|---|
| EMP Charge | 150 | 5 | Expanding ring: clears bullets, stuns enemies 2.5 s (bosses 0.8 s), drops tank shields while stunned. |
| Mega Bomb | 250 | 3 | Needs Mega Bomb Bay; heavy damage to everything on screen, wipes bullets. |
| Repair Kit | 300 | 3 | Auto-revive at 50% hull + full shield when you would die. |

## In-level pickups
Credits (every kill; bosses drop 10), Radar lock (10% chance: +50% damage, 8 s + 3 s/tier), EMP charge (4%), Repair (4%; bosses always drop Repair + EMP).

## Biomes
| Biome | Used in | Painted tile | Animated ground props |
|---|---|---|---|
| Old Town | Rīga, Cēsis, Last Stand | Red roofs, spires, the Daugava | Warm lamp/window glints |
| Baltic Coast | Jūrmala | Sea, beach, dunes, pines | Gulls, foam streaks |
| Pine Forest | Sigulda | Pine canopies, forest lakes | Bird flocks |
| Raised Bog | Ķemeri, Teiči | Moss, peat pools, boardwalk | Drifting mist banks |
| Daugava River **NEW** | Daugavgrīva | Wide river, island, dam, farms | Barges in two lanes |
| Seaport **NEW** | Liepāja, Ventspils | Quays, ships, containers, oil tanks, cranes | Tugboats with wakes |
| Winter Latgale **NEW** | Rēzekne | Snowy spruce, frozen lake, village | Falling snow |
| Kolka Dunes **NEW** | Kolka | Storm sea, driftwood beach, lighthouse, bunker | Gulls, storm foam |

Time of day (dawn, day, dusk, night, overcast, storm, night fire) is a colour tint over the biome.

## Audio
Music: menu, level_a, level_b, boss, victory sting, game-over sting (crossfaded; night/storm/overcast levels use level_b). 14 SFX with Master/Music/SFX volume sliders.
