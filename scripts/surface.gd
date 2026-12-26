class_name Surface
## Procedural city materials, painted once in code (no asset files).

static var _cache := {}

static func _material(img: Image, scale: float, rough: float, metal := 0.0, glow: Image = null) -> StandardMaterial3D:
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = rough
	m.metallic = metal
	if glow:
		glow.generate_mipmaps()
		m.emission_enabled = true
		m.emission = Color.WHITE
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission_texture = ImageTexture.create_from_image(glow)
		m.emission_energy_multiplier = 1.4
	return m

## Speckled base colour with optional seams every `tile` pixels.
static func _paint(base: Color, grain: float, tile: int, seam: float, seed_value: int) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.045
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var img := Image.create_empty(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var v := 1.0 + noise.get_noise_2d(x, y) * grain + rng.randf_range(-grain, grain) * 0.35
			if tile > 0 and (x % tile < 2 or y % tile < 2):
				v *= seam
			img.set_pixel(x, y, Color(base.r * v, base.g * v, base.b * v))
	return img

static func get_mat(kind: String) -> StandardMaterial3D:
	if not _cache.has(kind):
		match kind:
			"asphalt": _cache[kind] = _material(_paint(Color(0.075, 0.08, 0.095), 0.5, 0, 1.0, 3), 0.3, 0.32, 0.25)
			"pavement": _cache[kind] = _material(_paint(Color(0.2, 0.2, 0.22), 0.3, 64, 0.55, 5), 0.5, 0.6)
			"panel": _cache[kind] = _material(_paint(Color(0.3, 0.32, 0.35), 0.28, 64, 0.6, 7), 0.55, 0.75)
			"deck": _cache[kind] = _material(_paint(Color(0.17, 0.18, 0.2), 0.3, 32, 0.65, 9), 0.5, 0.45, 0.35)
			"hq": _cache[kind] = _material(_paint(Color(0.46, 0.5, 0.56), 0.1, 64, 0.7, 11), 0.5, 0.4, 0.2)
			"tower_a": _cache[kind] = _tower(Color(0.09, 0.1, 0.14), Color(1.0, 0.72, 0.38), 21)
			"tower_b": _cache[kind] = _tower(Color(0.12, 0.09, 0.13), Color(0.35, 0.8, 1.0), 33)
			"tower_c": _cache[kind] = _tower(Color(0.08, 0.11, 0.12), Color(0.85, 0.4, 0.9), 45)
	return _cache[kind]

## Facade with a 4 x 4 window grid per tile; some windows are lit.
static func _tower(wall: Color, light: Color, seed_value: int) -> StandardMaterial3D:
	var img := _paint(wall, 0.2, 0, 1.0, seed_value)
	var glow := Image.create_empty(128, 128, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for wy in 4:
		for wx in 4:
			var lit := rng.randf() < 0.34
			var r := Rect2i(wx * 32 + 6, wy * 32 + 8, 20, 17)
			var tone := light * rng.randf_range(0.45, 0.9)
			img.fill_rect(r, tone if lit else Color(0.03, 0.045, 0.07))
			if lit:
				glow.fill_rect(r, tone * 0.7)
				glow.fill_rect(Rect2i(r.position, Vector2i(20, rng.randi_range(2, 8))), tone * 0.25)
	return _material(img, 0.16, 0.5, 0.2, glow)
