class_name Build
## Shared primitive meshes and materials (keeps draw state small on Quest).

static var _mats := {}
static var _meshes := {}

static func mat(color: Color, rough := 0.85, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var key := [color, rough, metal, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = glow
		_mats[key] = m
	return _mats[key]

static func grime(dark: Color, light: Color, scale := 0.35) -> StandardMaterial3D:
	var key := ["grime", dark, light, scale]
	if not _mats.has(key):
		var noise := FastNoiseLite.new()
		noise.fractal_octaves = 4
		var ramp := Gradient.new()
		ramp.set_color(0, dark)
		ramp.set_color(1, light)
		var tex := NoiseTexture2D.new()
		tex.width = 256
		tex.height = 256
		tex.seamless = true
		tex.noise = noise
		tex.color_ramp = ramp
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
		m.roughness = 0.9
		_mats[key] = m
	return _mats[key]

static func mesh(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	if not _meshes.has(size):
		var b := BoxMesh.new()
		b.size = size
		_meshes[size] = b
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[size]
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

static func collider(body: CollisionObject3D, size: Vector3, pos := Vector3.ZERO) -> void:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	c.position = pos
	body.add_child(c)

static func solid(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	parent.add_child(b)
	mesh(b, size, Vector3.ZERO, m)
	collider(b, size)
	return b

static func text(parent: Node3D, value: String, pos: Vector3, px := 0.002, color := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = value
	l.position = pos
	l.pixel_size = px
	l.font_size = 64
	l.modulate = color
	parent.add_child(l)
	return l
