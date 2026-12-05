# Asset generation prompts

All art was generated with an AI image generator, then processed by `tools/process_assets.py`
(chroma-green keying → transparent PNG, black-background FX kept additive, backgrounds mirror-doubled for a seamless tile).
Raw outputs live in `assets/source_raw/` (ignored by Godot via `.gdignore`). To regenerate: generate a new image with the
prompt, save it over the matching `assets/source_raw/<name>.jpg`, then run `python3 tools/process_assets.py` (Pillow + numpy).

Common style line: *top-down, straight from above, painted semi-realistic military game art like Raptor 1994*.
Sprites use the suffix: *"Centered, isolated on a perfectly flat solid pure chroma green (#00FF00) background, no shadow, no text."* (1:1 unless noted)

## Ships (source_raw/player, enemy_*, boss_*)
- **player** (v1, kept as `sprites/player_v1.png`) – Single sleek modern fighter jet sprite, nose pointing up, carmine red (dark crimson) fuselage with white accent stripes and white wing tips, swept wings, twin engine nozzles, subtle panel lines and shading.
- **player_v2** (now `sprites/player.png`, 112 px in-game vs 88) – Same silhouette as v1 (F-15 / Su-27-like, nose up, twin nozzles, swept wings), higher detail: crisp panel lines, metallic carmine-red shading, Latvian flag stripe (carmine-white-carmine) across each wing, under-wing missiles, glowing cyan-blue canopy, twin nozzles with a faint hot glow, thin bright rim light. Chroma green background. Use `sprites/player.png` (or v1) as the reference image.
- **player_damaged** – Same jet as v2 with scorch marks, chipped paint, holes, and grey-black smoke from the engines. Same reference and chroma green.
- Bank-left / bank-right frames (and the damaged banks) are derived in Python from a perspective squash + a slight rotation of the idle/damaged sprite, not generated as separate raw plates. Regeneration: process `player_v2` and `player_damaged`, then re-run the bank-frame script (the one-shot in the jet upgrade, or extend `process_assets.py`).
- **enemy_scout** – Small Soviet-era industrial quadcopter scout drone, four rotors with blurred blades, olive-grey and rusty red painted metal body with a red sensor eye, riveted panels, nose pointing down.
- **enemy_diver** – Small dart-shaped kamikaze attack drone, Soviet-era industrial look, narrow pointed body with an explosive warhead nose, dull olive green and red hazard stripes, nose pointing down. (Came out as a bomb — it works well as a kamikaze.)
- **enemy_gunship** – Soviet-era twin-engine gunship attack aircraft, straight wings with underwing rocket pods and cannons, dark steel grey and olive paint, hazard markings, weathered riveted metal, nose pointing down.
- **enemy_jammer** – Hexagonal Soviet-era electronic-warfare jammer drone platform, rusty industrial metal body with a central radar dish, multiple antennas and spiky aerials, small glowing orange emitter lights.
- **boss_mast_mother** – Huge flying radio mast fortress boss: armored circular hovering platform with a giant central lattice radio antenna mast with guy-wires and cross-arms, four rotor pods on arms, dish antennas, rusted steel and grey-green paint, red warning lights; symmetrical.
- **boss_iron_gull** (4:3) – Enormous flying-wing heavy bomber boss, very wide swept wing, multiple jet engines, turrets and gun pods, bomb bay doors, dark steel grey and faded olive with rust; nose pointing down, symmetrical.

## Added in the campaign update (source_raw/mini_*, boss_zeppelin)
- **mini_radar_dome** – Soviet-era mobile radar dome fortress mini-boss: large pale grey radome sphere seen from above on an octagonal armored steel base, four hydraulic outriggers at the corners, rotating radar dish on top, four small gun turrets, hazard stripes and rust; symmetrical.
- **mini_drone_carrier** – Large Soviet-era twin-fuselage drone carrier aircraft mini-boss: wide straight wing joining two long fuselages, open launch bays with small drones visible, engines at the rear, olive drab and dark steel with red hazard markings and rust; nose pointing down.
- **boss_zeppelin** (3:4) – Gigantic armored military zeppelin boss: long cigar-shaped riveted dark steel hull in faded olive, rows of gun turrets along the spine, four propeller engine pods with blurred propellers, tail fins, red warning lights; nose pointing down, long axis vertical.

## Pickups (source_raw/pickups_sheet, pickup_repair)
- **pickups_sheet** (16:9) – Three items in one row with wide spacing on chroma green: left a green radar scope (dark glass disc, glowing green rings and sweep line, metal rim), centre a shiny gold credit coin with embossed star, right an EMP charge battery canister (blue metal cylinder with glowing electric-blue lightning emblem). Painted, same size each.
- **pickup_repair** – Military repair kit: rounded olive-green metal case with a white cross in a red circle and a small wrench silhouette.

## FX on pure black (additive in game)
- **bullets_sheet** – 2x2 grid on black: top-left vertical cyan-white plasma bolt, top-right vertical green-white plasma bolt, bottom-left round orange-red plasma orb with yellow core, bottom-right small round magenta-red glowing orb. Luminous, no text.
- **explosion_sheet** – 3x3 grid of 9 equal square cells on black, reading order: tiny flash, small orange fireball, growing fireball, large fireball with yellow-white core and sparks, peak explosion with dark smoke, expanding fading fire, dissipating smoke and embers, thin smoke wisps, almost nothing. Each frame centered with margin, no borders.

## Backgrounds (3:4, all "seamless tileable top-down aerial painted view … straight-down orthographic, flat even lighting, no horizon, slightly darkened muted colours, no text/UI/aircraft")
- **bg_riga** – Riga old town: red clay tile rooftops, narrow cobblestone streets, copper-green church spires, wide blue-grey Daugava river flowing vertically through the middle, bridges, small parks.
- **bg_coast** – Baltic coast: dark sea with white foam waves on the left third, pale sand beach, grassy dunes with wooden walkways, pine trees on the right; shoreline runs vertically.
- **bg_forest** – Dense Latvian pine forest canopies from above with soft shadows, two small dark blue forest lakes, a thin dirt track.
- **bg_bog** – Raised bog: brown-green moss and heather, dark reddish peat pools, dwarf pines, cotton-grass, wooden plank boardwalk winding vertically.

## Generated in code
`glow.png` (soft radial light used for engine flames, halos, EMP flash, sparks, cloud shadows) is made by `process_assets.py`.

## Level map (text-free art; labels are drawn in-game)
The country outline is not generated by the model — it is clipped from Natural Earth 50m (`assets/map/countries_ne50.geojson`) by `tools/make_map.py`, which also strokes the coast, draws the Daugava (NE 10m) and an approximate Gauja polyline, and projects lon/lat onto the 540×960 plate. These two textures only provide the paint:

- **tex_latvia_land** – Seamless painted top-down military-briefing texture of Latvian countryside: pine and mixed forest canopies, ochre and green fields, brown raised bogs, no coast, no country outline, no rivers as maps, no text, no labels, no UI, no cities, no roads as typography, slightly worn gouache / oil-paint look, even lighting.
- **tex_baltic_sea** – Seamless painted Baltic Sea water for a briefing map: deep blue-green waves, softer foam, cooler teal in the swells, no land, no islands, no coastline, no text, no labels, no UI, gouache / oil-paint look, even lighting.

The compositor writes `assets/map/map_latvia.png` (no baked type) and `scripts/data/map_proj.gd` (equirectangular projection + site lon/lat).

## Variety update: new enemies (chroma green, 1:1, common style line + sprite suffix)
- **enemy_heli** – Soviet-era attack helicopter gunship from directly above, nose down, tail boom up, five main rotor blades as a translucent motion-blurred disc, stub wings with rocket pods, olive drab / dark grey camo, weathered riveted metal.
- **enemy_sam** – Soviet-era mobile SAM launcher vehicle from above: six-wheeled armored truck, launcher with four large missiles angled forward, small radar dish, dark olive with rust and hazard stripes, front down.
- **enemy_tank** – Heavy Soviet-era main battle tank from above, wide tracks, round cast turret with a long cannon pointing down, reactive armor blocks, faint glowing cyan shield emitter on the front hull, dark steel / olive camo.
- **enemy_splitter** – Triangular cluster drone mothership from above: three docked drone pods around a glowing red core, visible split seams, rusty orange and dark steel, small rotors at each corner, point down. (`enemy_splitling` is a crop of one pod.)
- **enemy_minelayer** – Soviet-era twin-propeller mine-laying aircraft from above, wide straight wings, boxy fuselage with an open rear hatch dropping spiked naval mines, navy grey / olive with yellow hazard stripes, nose down. (`enemy_mine` is a crop of one falling mine; the plane is cropped above it.)
- **enemy_sniper** – Concrete octagonal ground bunker with sandbags and a rotating armored turret with one very long rail-cannon barrel pointing down, glowing red targeting lens, moss and cracks.

## Variety update: new backgrounds (3:4, common background line)
- **bg_river** – The wide Daugava flowing vertically through the middle: blue-grey water, a long river island, a concrete hydroelectric dam spillway near the top, wooden piers, sandy banks, birch/pine woods and farm fields on both banks.
- **bg_port** – Industrial Baltic seaport of Ventspils: dark harbour water on the left third with moored cargo ships and tugs, concrete quays, container rows, white oil storage tanks, gantry cranes, rail tracks and warehouses.
- **bg_winter** – Latgale winter: snow-covered pine/spruce canopies, a frozen blue-white lake, snowy fields with fences, a small wooden village with snowy roofs, a winding snow road, cold blue shadows.
- **bg_dunes** – Cape Kolka: stormy grey-green sea with foam on the right third, pale sand beach with driftwood and fallen pines, white dunes with marram grass, wind-bent pines on the left, a small old lighthouse and a ruined concrete bunker.
Animated ground props (gulls, barges, tugs, mist, snow, lamp glints) are drawn in code in `scrolling_background.gd`.
