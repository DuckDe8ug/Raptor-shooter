class_name ScrollingBackground
extends Node2D
## Endless top-down Latvia. Eight biomes (see Config.BIOME_NAMES):
## 0 Old Town, 1 Baltic coast, 2 pine forest, 3 raised bog, 4 Daugava river, 5 seaport,
## 6 winter Latgale, 7 Kolka dunes. Painted tiles + animated ground props (boats, snow, mist, gulls);
## the procedural vector drawing below is only a fallback when a texture is missing.
## The world is cut into rows of TILE px; each row is generated from a seeded RNG so the
## scenery is stable while it scrolls. World y increases as we "fly"; screen_y = scroll - world_y.

const TILE := 240.0
const GROUND := [Color(0.16, 0.18, 0.22), Color(0.80, 0.72, 0.50), Color(0.10, 0.22, 0.12), Color(0.20, 0.25, 0.14),
	Color(0.14, 0.24, 0.14), Color(0.22, 0.2, 0.18), Color(0.82, 0.86, 0.9), Color(0.78, 0.74, 0.62)]

const BG_NAMES := ["bg_riga", "bg_coast", "bg_forest", "bg_bog", "bg_river", "bg_port", "bg_winter", "bg_dunes"]
const CLOUD_SPEED_FACTOR := 1.6   # cloud shadows scroll faster than the ground => parallax depth

var biome := 0
var scroll := 0.0
var speed := 70.0

func _ready() -> void:
	z_index = -10      # always under ground units (z -1) and aircraft

func set_biome(i: int) -> void:
	biome = i % GROUND.size()

func _process(delta: float) -> void:
	scroll += speed * delta
	queue_redraw()

func _draw() -> void:
	var photo := Art.tex(BG_NAMES[biome], Art.BG_DIR)
	if photo:
		_draw_photo(photo)
		return
	_draw_vector()

## Painted background: a mirror-doubled (so seamless) tile drawn twice, then clouds + vignette.
func _draw_photo(photo: Texture2D) -> void:
	var size := Config.SCREEN
	var th := float(photo.get_height()) * size.x / float(photo.get_width())
	var y := fmod(scroll, th)
	draw_texture_rect(photo, Rect2(0, y - th, size.x, th), false)
	draw_texture_rect(photo, Rect2(0, y, size.x, th), false)
	_draw_props()
	# Drifting cloud shadows (soft dark blobs from the glow texture).
	var glow := Art.tex("glow")
	if glow:
		for i in 6:
			var rng := RandomNumberGenerator.new()
			rng.seed = i * 977 + biome
			var cy := fposmod(scroll * CLOUD_SPEED_FACTOR + rng.randf() * 1800.0, 1800.0) - 450.0
			var d := rng.randf_range(260.0, 420.0)
			draw_texture_rect(glow, Rect2(rng.randf() * size.x - d / 2.0, cy - d / 2.0, d, d), false, Color(0, 0.03, 0.06, 0.28))
	# Vignette + darker top so the HUD stays readable.
	var top := PackedColorArray([Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), Color(0, 0, 0, 0)])
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, 150), Vector2(0, 150)]), top)
	var bottom := PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.35)])
	draw_polygon(PackedVector2Array([Vector2(0, size.y - 160), Vector2(size.x, size.y - 160), Vector2(size.x, size.y), Vector2(0, size.y)]), bottom)

## Fallback when no texture exists: procedural vector scenery.
func _draw_vector() -> void:
	var size := Config.SCREEN
	draw_rect(Rect2(Vector2.ZERO, size), GROUND[biome])
	match biome:
		0: _draw_water_band(270.0, 140.0, 0.003, 78.0, Color(0.12, 0.28, 0.45))   # Daugava
		1, 5, 7: _draw_sea()
		3: _draw_boardwalk()
		4: _draw_water_band(270.0, 60.0, 0.002, 230.0, Color(0.14, 0.3, 0.42))
	var r0 := int(floor((scroll - size.y - 120.0) / TILE))
	var r1 := int(floor(scroll / TILE)) + 1
	for r in range(r0, r1 + 1):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector2i(r, biome + 7))
		match biome:
			0, 5: _row_city(r, rng)
			1, 7: _row_coast(r, rng)
			2, 4, 6: _row_forest(r, rng)
			3: _row_bog(r, rng)
	_draw_radar_grid()

# --- ground props over the painted tiles -------------------------------------------
## World-anchored props scroll with the ground; some also move on their own (boats, gulls, snow).
func _draw_props() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	match biome:
		0:  # Old Town: warm street lamps / windows glinting
			_seeded_rows(90.0, 3, func(rng: RandomNumberGenerator, p: Vector2) -> void:
				var a := 0.25 + 0.2 * sin(now * 3.0 + rng.randf() * 6.0)
				_glow(p, 26.0, Color(1.0, 0.75, 0.35, a)))
		1, 7:  # coast + dunes: gulls gliding and foam streaks
			_gulls(now, 4)
			_seeded_rows(70.0, 2, func(rng: RandomNumberGenerator, p: Vector2) -> void:
				var x := (p.x * 0.3 + 380.0) if biome == 7 else (p.x * 0.35)
				draw_line(Vector2(x, p.y), Vector2(x + rng.randf_range(14, 30), p.y), Color(1, 1, 1, 0.28), 2.0))
		2:  # forest: birds
			_gulls(now, 3)
		3:  # bog: drifting mist banks
			for i in 5:
				var rng := RandomNumberGenerator.new()
				rng.seed = i * 31 + 5
				var y := fposmod(scroll * 1.1 + rng.randf() * 1400.0, 1400.0) - 220.0
				var x := fposmod(rng.randf() * 540.0 + now * rng.randf_range(6.0, 14.0), 700.0) - 80.0
				_glow(Vector2(x, y), rng.randf_range(220.0, 340.0), Color(0.85, 0.9, 0.88, 0.16))
		4:  # Daugava: barges moving downstream in two lanes
			_boats(now, [205.0, 350.0], 22.0, Color(0.32, 0.22, 0.14), true)
		5:  # seaport: tugs and patrol boats on the harbour water
			_boats(now, [55.0, 120.0], 30.0, Color(0.3, 0.32, 0.34), false)
		6:  # winter: falling snow (screen space) + chimney smoke
			for i in 70:
				var rng := RandomNumberGenerator.new()
				rng.seed = i * 7919
				var sp := rng.randf_range(40.0, 110.0)
				var y := fposmod(rng.randf() * 1000.0 + now * sp + scroll * 0.3, 1000.0) - 20.0
				var x := fposmod(rng.randf() * 540.0 + sin(now * 0.8 + i) * 14.0, 540.0)
				draw_circle(Vector2(x, y), rng.randf_range(1.2, 2.6), Color(1, 1, 1, 0.75))

## Calls `cb(rng, screen_pos)` `per_row` times for each `row_h` band, seeded per band so props stick to the ground.
func _seeded_rows(row_h: float, per_row: int, cb: Callable) -> void:
	var r0 := int(floor((scroll - Config.SCREEN.y - row_h) / row_h))
	var r1 := int(floor(scroll / row_h)) + 1
	for r in range(r0, r1 + 1):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector2i(r, biome * 13 + 3))
		for i in per_row:
			if rng.randf() < 0.5:
				continue
			cb.call(rng, Vector2(rng.randf() * Config.SCREEN.x, scroll - (r * row_h + rng.randf() * row_h)))

func _glow(p: Vector2, d: float, c: Color) -> void:
	var g := Art.tex("glow")
	if g:
		draw_texture_rect(g, Rect2(p - Vector2(d, d) * 0.5, Vector2(d, d)), false, c)

func _gulls(now: float, n: int) -> void:
	for i in n:
		var rng := RandomNumberGenerator.new()
		rng.seed = i * 1301 + biome
		var x := fposmod(rng.randf() * 600.0 + now * rng.randf_range(20.0, 45.0), 640.0) - 50.0
		var y := fposmod(rng.randf() * 900.0 + scroll * 0.4, 900.0)
		var flap := sin(now * 6.0 + i) * 3.0
		var c := Color(0.95, 0.95, 0.95, 0.85)
		draw_polyline(PackedVector2Array([Vector2(x - 8, y - flap), Vector2(x, y + 2), Vector2(x + 8, y - flap)]), c, 2.0)

## Boats: hull + wake, moving along vertical lanes (downstream = faster than the scroll).
func _boats(now: float, lanes: Array, length: float, hull: Color, cargo: bool) -> void:
	for i in 4:
		var rng := RandomNumberGenerator.new()
		rng.seed = i * 4421 + biome
		var lane: float = lanes[i % lanes.size()]
		var y := fposmod(rng.randf() * 1400.0 + scroll + now * rng.randf_range(-25.0, 30.0), 1400.0) - 200.0
		var p := Vector2(lane + rng.randf_range(-12, 12), y)
		var w := length * 0.36
		# wake
		draw_colored_polygon(PackedVector2Array([p + Vector2(-w * 0.6, -length * 0.5), p + Vector2(w * 0.6, -length * 0.5), p + Vector2(w * 1.8, -length * 1.6), p + Vector2(-w * 1.8, -length * 1.6)]), Color(1, 1, 1, 0.12))
		draw_rect(Rect2(p + Vector2(-w + 2, -length * 0.5 + 3), Vector2(w * 2, length)), Color(0, 0, 0, 0.3))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, length * 0.62), p + Vector2(w, length * 0.3), p + Vector2(w, -length * 0.5), p + Vector2(-w, -length * 0.5), p + Vector2(-w, length * 0.3)]), hull)
		if cargo:
			for k in 3:
				draw_rect(Rect2(p + Vector2(-w + 2, -length * 0.42 + k * length * 0.28), Vector2(w * 2 - 4, length * 0.22)), [Color(0.6, 0.2, 0.15), Color(0.2, 0.35, 0.5), Color(0.55, 0.5, 0.2)][(k + i) % 3])
		else:
			draw_rect(Rect2(p + Vector2(-w * 0.55, -length * 0.15), Vector2(w * 1.1, length * 0.35)), Color(0.9, 0.9, 0.85))

func _sy(r: int, local_y: float) -> float:
	return scroll - (r * TILE + local_y)

# --- shared shapes ------------------------------------------------------------

func _river_x(world_y: float) -> float:
	return 270.0 + 140.0 * sin(world_y * 0.003)

func _shore_x(world_y: float) -> float:
	return 300.0 + 110.0 * sin(world_y * 0.0035) + 40.0 * sin(world_y * 0.011)

func _draw_water_band(cx: float, amp: float, freq: float, width: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for y in range(-20, int(Config.SCREEN.y) + 40, 20):
		pts.append(Vector2(cx + amp * sin((scroll - y) * freq), y))
	draw_polyline(pts, color, width)

func _draw_sea() -> void:
	var poly := PackedVector2Array([Vector2(-10, -20)])
	for y in range(-20, int(Config.SCREEN.y) + 40, 20):
		poly.append(Vector2(_shore_x(scroll - y), y))
	poly.append(Vector2(-10, Config.SCREEN.y + 40))
	draw_colored_polygon(poly, Color(0.10, 0.30, 0.48))
	var edge := PackedVector2Array()
	for i in range(1, poly.size() - 1):
		edge.append(poly[i])
	draw_polyline(edge, Color(0.9, 0.95, 1.0, 0.8), 4.0)       # surf line

func _draw_boardwalk() -> void:
	var pts := PackedVector2Array()
	for y in range(-20, int(Config.SCREEN.y) + 40, 20):
		pts.append(Vector2(270.0 + 60.0 * sin((scroll - y) * 0.002) + 70.0, y))
	draw_polyline(pts, Color(0.45, 0.32, 0.2), 14.0)
	for i in range(0, pts.size(), 1):
		draw_line(pts[i] + Vector2(-9, 0), pts[i] + Vector2(9, 0), Color(0.3, 0.2, 0.12), 2.0)

func _ellipse(c: Vector2, rx: float, ry: float, n: int = 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		pts.append(c + Vector2(cos(TAU * i / n) * rx, sin(TAU * i / n) * ry))
	return pts

func _pine(p: Vector2, s: float) -> void:
	draw_circle(p + Vector2(3, 3), s, Color(0, 0, 0, 0.25))
	draw_circle(p, s, Color(0.05, 0.18, 0.08))
	draw_circle(p, s * 0.65, Color(0.08, 0.28, 0.12))
	draw_circle(p, s * 0.3, Color(0.15, 0.4, 0.18))

# --- biome rows -------------------------------------------------------------

func _row_city(r: int, rng: RandomNumberGenerator) -> void:
	for i in 7:
		var wy := r * TILE + rng.randf() * TILE
		var x := rng.randf() * Config.SCREEN.x
		var w := rng.randf_range(36.0, 90.0)
		var h := rng.randf_range(36.0, 100.0)
		var shade := rng.randf_range(0.28, 0.5)
		if absf(x - _river_x(wy)) < 85.0:
			continue          # keep the river free of buildings
		var y := scroll - wy
		draw_rect(Rect2(x - w / 2.0 + 4, y - h / 2.0 + 4, w, h), Color(0, 0, 0, 0.3))
		draw_rect(Rect2(x - w / 2.0, y - h / 2.0, w, h), Color(shade, shade, shade + 0.05))
		draw_rect(Rect2(x - w / 2.0 + 4, y - h / 2.0 + 4, w - 8, h - 8), Color(shade + 0.08, shade + 0.08, shade + 0.12))
		if rng.randf() < 0.5:
			draw_circle(Vector2(x, y), 3.0, Color(1, 0.85, 0.4, 0.8))   # lit window / lamp
	if rng.randf() < 0.35:        # church spire (St. Peter's silhouette)
		var wy2 := r * TILE + rng.randf() * TILE
		var x2 := rng.randf_range(40.0, Config.SCREEN.x - 40.0)
		if absf(x2 - _river_x(wy2)) > 90.0:
			var y2 := scroll - wy2
			draw_rect(Rect2(x2 - 18, y2 - 18, 36, 36), Color(0.45, 0.25, 0.2))
			draw_colored_polygon(PackedVector2Array([Vector2(x2, y2 - 52), Vector2(x2 + 16, y2 + 12), Vector2(x2 - 16, y2 + 12)]), Color(0.2, 0.5, 0.5))

func _row_coast(r: int, rng: RandomNumberGenerator) -> void:
	for i in 12:
		var wy := r * TILE + rng.randf() * TILE
		var x := rng.randf() * Config.SCREEN.x
		var shore := _shore_x(wy)
		var y := scroll - wy
		if x < shore - 20.0:   # waves on the sea
			draw_line(Vector2(x, y), Vector2(x + 22, y), Color(1, 1, 1, 0.25), 2.0)
		elif x > shore + 70.0:
			_pine(Vector2(x, y), rng.randf_range(10.0, 17.0))
		elif i % 3 == 0:        # dune grass on the sand
			draw_circle(Vector2(x, y), 4.0, Color(0.55, 0.6, 0.3))

func _row_forest(r: int, rng: RandomNumberGenerator) -> void:
	if rng.randf() < 0.3:     # forest lake
		var lc := Vector2(rng.randf_range(60.0, 480.0), scroll - (r * TILE + rng.randf() * TILE))
		draw_colored_polygon(_ellipse(lc, rng.randf_range(40.0, 80.0), rng.randf_range(25.0, 50.0)), Color(0.1, 0.28, 0.4))
	for i in 28:
		var wy := r * TILE + rng.randf() * TILE
		_pine(Vector2(rng.randf() * Config.SCREEN.x, scroll - wy), rng.randf_range(11.0, 19.0))

func _row_bog(r: int, rng: RandomNumberGenerator) -> void:
	for i in 5:           # dark pools
		var c := Vector2(rng.randf() * Config.SCREEN.x, scroll - (r * TILE + rng.randf() * TILE))
		draw_colored_polygon(_ellipse(c, rng.randf_range(24.0, 60.0), rng.randf_range(16.0, 38.0)), Color(0.08, 0.16, 0.14))
	for i in 18:          # grass tufts and lone dwarf pines
		var c := Vector2(rng.randf() * Config.SCREEN.x, scroll - (r * TILE + rng.randf() * TILE))
		if i % 4 == 0:
			_pine(c, rng.randf_range(6.0, 9.0))
		else:
			draw_circle(c, rng.randf_range(3.0, 6.0), Color(0.45, 0.5, 0.25, 0.8))

## Faint radar grid over everything; ties into the signal/radar theme.
func _draw_radar_grid() -> void:
	var c := Color(0.3, 1.0, 0.5, 0.06)
	var off := fmod(scroll, 90.0)
	for i in range(-1, 12):
		draw_line(Vector2(0, i * 90.0 + off), Vector2(Config.SCREEN.x, i * 90.0 + off), c, 1.0)
	for j in range(0, 7):
		draw_line(Vector2(j * 90.0, 0), Vector2(j * 90.0, Config.SCREEN.y), c, 1.0)
