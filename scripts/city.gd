class_name City
extends Node3D
## Neon district around the training house: street, headquarters, shop, alley, yard, back lane.

const CYAN := Color(0.15, 0.85, 1.0)
const PINK := Color(1.0, 0.2, 0.65)
const AMBER := Color(1.0, 0.6, 0.15)
const GREEN := Color(0.3, 1.0, 0.55)

var _drones: Array[Node3D] = []
var _holo: Node3D
var _time := 0.0
static var _pool_tex: GradientTexture2D

func _ready() -> void:
	_ground()
	_street()
	_headquarters()
	_shop()
	_alley()
	_yard()
	_skyline()
	_atmosphere()

# --- helpers -----------------------------------------------------------------

func slab(x0: float, x1: float, z0: float, z1: float, m: Material, top := 0.0) -> void:
	Build.solid(self, Vector3(x1 - x0, 0.2, z1 - z0), Vector3((x0 + x1) / 2, top - 0.1, (z0 + z1) / 2), m)

func box(size: Vector3, pos: Vector3, m: Material) -> void:
	Build.mesh(self, size, pos, m)

func block(size: Vector3, pos: Vector3, m: Material) -> void:
	Build.solid(self, size, pos, m)

func neon(size: Vector3, pos: Vector3, color: Color) -> void:
	box(size, pos, Build.mat(color, 1.0, 0.0, 2.2))

func sign_(value: String, pos: Vector3, yaw: float, color: Color, px := 0.004) -> void:
	var l := Build.text(self, value, pos, px, color)
	l.rotation.y = yaw
	l.outline_size = 14
	l.outline_modulate = Color(color.r, color.g, color.b, 0.3)

## A solid building footprint with rooftop clutter and a lit cornice.
func building(x0: float, x1: float, z0: float, z1: float, h: float, kind: String, trim: Color) -> void:
	var c := Vector3((x0 + x1) / 2, h / 2, (z0 + z1) / 2)
	var w := Vector3(x1 - x0, h, z1 - z0)
	block(w, c, Surface.get_mat(kind))
	box(Vector3(w.x + 0.25, 0.22, w.z + 0.25), Vector3(c.x, 3.3, c.z), Surface.get_mat("deck"))
	neon(Vector3(w.x + 0.28, 0.04, w.z + 0.28), Vector3(c.x, 3.18, c.z), trim)
	box(Vector3(w.x * 0.4, 0.8, w.z * 0.4), Vector3(c.x, h + 0.4, c.z), Surface.get_mat("panel"))
	box(Vector3(0.08, 2.0, 0.08), Vector3(c.x + w.x * 0.3, h + 1.0, c.z), Build.mat(Color.BLACK))
	neon(Vector3(0.14, 0.14, 0.14), Vector3(c.x + w.x * 0.3, h + 2.0, c.z), Color(1, 0.15, 0.1))

## Cheap fake light spill on the ground.
func pool(pos: Vector3, radius: float, color: Color) -> void:
	if _pool_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(0, 0, 0, 1))
		_pool_tex = GradientTexture2D.new()
		_pool_tex.gradient = g
		_pool_tex.fill = GradientTexture2D.FILL_RADIAL
		_pool_tex.fill_from = Vector2(0.5, 0.5)
		_pool_tex.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _pool_tex
	m.albedo_color = Color(color.r, color.g, color.b, 0.22)
	var q := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	q.mesh = plane
	q.material_override = m
	q.position = pos + Vector3(0, 0.012, 0)
	add_child(q)

func light(pos: Vector3, color: Color, reach: float, energy: float) -> void:
	var o := OmniLight3D.new()
	o.position = pos
	o.light_color = color
	o.omni_range = reach
	o.light_energy = energy
	add_child(o)

func crate(pos: Vector3, s: float) -> void:
	block(Vector3.ONE * s, pos + Vector3(0, s / 2, 0), Surface.get_mat("deck"))
	neon(Vector3(s + 0.01, 0.025, s + 0.01), pos + Vector3(0, s * 0.75, 0), AMBER)

# --- districts ---------------------------------------------------------------

func _ground() -> void:
	var paving := Surface.get_mat("pavement")
	slab(-22, -6.2, -16, 9.2, paving)
	slab(6.2, 22, -16, 9.2, paving)
	slab(-6.2, 6.2, -16, -12.2, paving)
	slab(-22, 22, 9.2, 11.0, paving)
	slab(-22, 22, 11.0, 17.0, Surface.get_mat("asphalt"))
	slab(-22, 22, 17.0, 34, paving)
	for z in [11.05, 16.95]:
		neon(Vector3(44, 0.015, 0.09), Vector3(0, 0.008, z), CYAN)
	for i in 15:
		box(Vector3(1.4, 0.01, 0.14), Vector3(-21 + i * 3.0, 0.006, 14), Build.mat(Color(0.8, 0.75, 0.45), 0.6))
	for i in 6:
		box(Vector3(2.6, 0.012, 0.45), Vector3(0, 0.007, 11.5 + i * 1.0), Build.mat(Color(0.55, 0.58, 0.62), 0.5))

func _street() -> void:
	var metal := Build.mat(Color(0.1, 0.11, 0.13), 0.45, 0.7)
	for x in [-16.0, -6.5, 6.5, 16.0]:
		block(Vector3(0.18, 4.6, 0.18), Vector3(x, 2.3, 10.4), metal)
		box(Vector3(0.12, 0.1, 1.5), Vector3(x, 4.55, 11.05), metal)
		neon(Vector3(0.34, 0.07, 0.6), Vector3(x, 4.48, 11.7), Color(0.75, 0.9, 1.0))
		light(Vector3(x, 4.1, 11.8), Color(0.65, 0.82, 1.0), 9.0, 2.0)
		pool(Vector3(x, 0, 11.8), 3.0, Color(0.6, 0.8, 1.0))
	for x in [-19.0, -10.0, 10.0, 19.0]:
		block(Vector3(1.6, 0.55, 0.6), Vector3(x, 0.28, 17.8), Surface.get_mat("panel"))
		for i in 4:
			box(Vector3(0.28, 0.5, 0.28), Vector3(x - 0.55 + i * 0.37, 0.8 - 0.05 * (i % 2), 17.8), Build.mat(Color(0.08, 0.25, 0.17)))
	# Road ends are closed by energy barriers in front of buildings.
	for x in [-21.4, 21.4]:
		block(Vector3(0.4, 1.3, 9.8), Vector3(x, 0.65, 14.1), Surface.get_mat("deck"))
		for y in [0.5, 0.9, 1.2]:
			neon(Vector3(0.43, 0.05, 9.8), Vector3(x, y, 14.1), AMBER)
	building(-30, -22, 9.2, 19, 12, "tower_b", PINK)
	building(22, 30, 9.2, 19, 14, "tower_a", CYAN)
	_hover_car(Vector3(-12.8, 0, 12.4), 0.0, CYAN)
	_hover_car(Vector3(12.0, 0, 15.6), PI, PINK)
	sign_("NE3OB DISTRICT 7", Vector3(0, 3.55, 9.24), 0.0, CYAN, 0.006)

func _hover_car(pos: Vector3, yaw: float, color: Color) -> void:
	var car := StaticBody3D.new()
	car.position = pos
	car.rotation.y = yaw
	add_child(car)
	var paint := Build.mat(Color(0.12, 0.15, 0.2), 0.25, 0.75)
	Build.mesh(car, Vector3(3.4, 0.55, 1.6), Vector3(0, 0.7, 0), paint)
	Build.mesh(car, Vector3(1.8, 0.45, 1.45), Vector3(-0.2, 1.18, 0), Build.mat(Color(0.03, 0.08, 0.12), 0.1, 0.8))
	Build.mesh(car, Vector3(3.5, 0.07, 1.66), Vector3(0, 0.6, 0), Build.mat(color, 1, 0, 2.0))
	for x in [-1.2, 1.2]:
		Build.mesh(car, Vector3(0.7, 0.18, 1.75), Vector3(x, 0.34, 0), paint)
		Build.mesh(car, Vector3(0.6, 0.03, 1.5), Vector3(x, 0.23, 0), Build.mat(color, 1, 0, 2.5))
	Build.collider(car, Vector3(3.5, 1.4, 1.75), Vector3(0, 0.7, 0))

func _headquarters() -> void:
	var wall := Surface.get_mat("hq")
	var dark := Surface.get_mat("deck")
	slab(-8, 8, 19, 31, dark, 0.004)
	# Shell with a 3.2 m wide open entrance.
	for x in [-4.8, 4.8]:
		block(Vector3(6.4, 4.0, 0.3), Vector3(x, 2.0, 19.15), wall)
	block(Vector3(3.2, 1.1, 0.3), Vector3(0, 3.45, 19.15), wall)
	for x in [-8.0, 8.0]:
		block(Vector3(0.3, 4.0, 12.0), Vector3(x, 2.0, 25), wall)
	block(Vector3(16.3, 4.0, 0.3), Vector3(0, 2.0, 31), wall)
	box(Vector3(16.6, 0.25, 12.4), Vector3(0, 4.12, 25), dark)
	building(-8, 8, 31.2, 34, 13, "tower_b", CYAN)
	box(Vector3(16.6, 2.2, 0.4), Vector3(0, 5.3, 19.2), dark)
	sign_("NE3OB TACTICAL RESPONSE  HQ", Vector3(0, 5.3, 18.98), PI, CYAN, 0.009)
	for x in [-1.68, 1.68]:
		neon(Vector3(0.08, 2.9, 0.08), Vector3(x, 1.45, 18.98), CYAN)
	neon(Vector3(3.44, 0.08, 0.08), Vector3(0, 2.92, 18.98), CYAN)
	# Ceiling strips and three real lights.
	for x in [-4.5, 0.0, 4.5]:
		neon(Vector3(0.18, 0.03, 9.0), Vector3(x, 3.96, 25), Color(0.8, 0.92, 1.0))
	for p in [Vector3(-4, 3.4, 23), Vector3(4, 3.4, 23), Vector3(0, 3.4, 28.5)]:
		light(p, Color(0.8, 0.9, 1.0), 8.0, 1.5)
	# Holographic operations table.
	block(Vector3(2.4, 0.85, 1.5), Vector3(0, 0.43, 25), dark)
	neon(Vector3(2.44, 0.04, 1.54), Vector3(0, 0.8, 25), CYAN)
	_holo = Node3D.new()
	_holo.position = Vector3(0, 0.9, 25)
	_holo.add_to_group("no_bake")
	add_child(_holo)
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.2, 0.9, 1.0, 0.45)
	for i in 12:
		var h := 0.08 + 0.05 * ((i * 7) % 5)
		Build.mesh(_holo, Vector3(0.13, h, 0.13), Vector3(-0.45 + (i % 4) * 0.3, h / 2, -0.3 + (i / 4) * 0.3), glass)
	# Desks with screens.
	for x in [-6.9, 6.9]:
		for z in [21.5, 23.8]:
			block(Vector3(0.9, 0.78, 1.5), Vector3(x, 0.39, z), wall)
			box(Vector3(0.06, 0.45, 0.8), Vector3(x + signf(x) * 0.2, 1.12, z), Build.mat(Color.BLACK))
			neon(Vector3(0.02, 0.38, 0.72), Vector3(x + signf(x) * 0.16, 1.12, z), Color(0.1, 0.45, 0.7))
			box(Vector3(0.5, 0.45, 0.5), Vector3(x - signf(x) * 0.85, 0.23, z), dark)
	# Lockers and equipment wall.
	for i in 6:
		block(Vector3(0.55, 2.1, 0.7), Vector3(7.55, 1.05, 26.0 + i * 0.74), dark)
		neon(Vector3(0.02, 0.06, 0.2), Vector3(7.26, 1.6, 26.0 + i * 0.74), GREEN)
		box(Vector3(0.12, 0.07, 0.5), Vector3(-7.7, 0.9 + (i % 3) * 0.45, 26.2 + (i / 3) * 1.6), Build.mat(Color(0.5, 0.54, 0.58), 0.4, 0.6))
		neon(Vector3(0.13, 0.02, 0.3), Vector3(-7.68, 0.9 + (i % 3) * 0.45, 26.2 + (i / 3) * 1.6), CYAN)
	block(Vector3(0.8, 0.8, 3.4), Vector3(-7.4, 0.4, 27.2), wall)
	# Mission wall.
	box(Vector3(6.0, 2.2, 0.08), Vector3(0, 2.2, 30.8), Build.mat(Color(0.015, 0.03, 0.05), 0.2))
	for y in [1.08, 3.32]:
		neon(Vector3(6.1, 0.05, 0.1), Vector3(0, y, 30.79), CYAN)
	sign_("OPERATIONS\nTraining house: across the street\nReport suspects. Protect civilians.", Vector3(0, 2.2, 30.74), PI, Color(0.6, 0.95, 1.0), 0.003)
	sign_("ARMORY", Vector3(-7.8, 2.7, 27), PI / 2, AMBER)
	sign_("LOCKERS", Vector3(7.8, 2.7, 27.8), -PI / 2, GREEN)
	for s in [[Vector3(-1.9, 0, 25.0), -PI / 2], [Vector3(5.6, 0, 22.4), -PI / 2 + 0.4], [Vector3(-5.9, 0, 27.4), PI / 2]]:
		var staff := Humanoid.new("operator")
		staff.position = s[0]
		staff.rotation.y = s[1]
		add_child(staff)

## Walk-in corner shop west of the headquarters.
func _shop() -> void:
	var wall := Surface.get_mat("panel")
	building(-30, -18, 19, 34, 11, "tower_c", GREEN)
	building(-11, -8.2, 19, 34, 9, "tower_a", AMBER)
	building(-18, -11, 27.2, 34, 10, "tower_a", PINK)
	slab(-18, -11, 19, 27, Surface.get_mat("deck"), 0.004)
	for x in [-17.85, -11.15]:
		block(Vector3(0.3, 3.2, 8.2), Vector3(x, 1.6, 23.1), wall)
	block(Vector3(6.4, 3.2, 0.3), Vector3(-14.5, 1.6, 27.05), wall)
	box(Vector3(7.0, 0.2, 8.4), Vector3(-14.5, 3.3, 23.1), wall)
	box(Vector3(7.0, 0.7, 0.3), Vector3(-14.5, 2.85, 19.1), Surface.get_mat("deck"))
	sign_("KUMO NOODLES", Vector3(-14.5, 2.85, 18.9), PI, PINK, 0.006)
	neon(Vector3(7.0, 0.06, 0.1), Vector3(-14.5, 2.45, 18.96), PINK)
	block(Vector3(3.6, 1.05, 0.6), Vector3(-14.5, 0.52, 24.4), Surface.get_mat("deck"))
	neon(Vector3(3.62, 0.04, 0.62), Vector3(-14.5, 0.98, 24.4), AMBER)
	for i in 4:
		block(Vector3(0.36, 0.65, 0.36), Vector3(-15.9 + i * 0.9, 0.33, 23.5), Build.mat(Color(0.35, 0.08, 0.1), 0.6))
		box(Vector3(0.22, 0.12, 0.22), Vector3(-15.9 + i * 0.9, 1.11, 24.3), Build.mat(Color(0.8, 0.8, 0.76), 0.4))
	for y in [1.3, 1.8, 2.3]:
		box(Vector3(5.0, 0.05, 0.3), Vector3(-14.5, y, 26.75), Surface.get_mat("deck"))
		for i in 11:
			box(Vector3(0.14, 0.26, 0.14), Vector3(-16.8 + i * 0.46, y + 0.16, 26.75), Build.mat([CYAN, PINK, AMBER, GREEN][i % 4] * 0.55, 0.3))
	light(Vector3(-14.5, 2.8, 22.5), Color(1.0, 0.6, 0.4), 7.0, 1.8)
	building(8.2, 14, 19, 34, 12, "tower_c", CYAN)
	building(14, 30, 19, 34, 9, "tower_b", AMBER)
	sign_("24H CLINIC", Vector3(11.1, 2.5, 18.9), PI, GREEN)
	sign_("DATA EXCHANGE", Vector3(18, 2.5, 18.9), PI, CYAN)
	for x in [11.1, 18.0]:
		box(Vector3(2.6, 2.0, 0.1), Vector3(x, 1.0, 18.98), Build.mat(Color(0.05, 0.12, 0.16), 0.1, 0.8))
		neon(Vector3(2.7, 0.05, 0.12), Vector3(x, 2.05, 18.96), CYAN)

func _alley() -> void:
	building(-22, -11, -16, -5, 10, "tower_a", PINK)
	building(-22, -11, -5, 9.2, 8, "tower_c", CYAN)
	building(-22, 22, -24, -16, 12, "tower_b", PINK)
	var metal := Build.mat(Color(0.1, 0.16, 0.15), 0.55, 0.6)
	for z in [-9.0, 1.5]:
		block(Vector3(0.9, 1.1, 1.8), Vector3(-10.4, 0.55, z), metal)
		box(Vector3(1.0, 0.1, 1.9), Vector3(-10.4, 1.15, z), Surface.get_mat("deck"))
	# Market stall.
	block(Vector3(1.0, 0.95, 2.4), Vector3(-10.3, 0.48, -3.2), Surface.get_mat("deck"))
	box(Vector3(1.7, 0.08, 2.8), Vector3(-10.2, 2.45, -3.2), Build.mat(Color(0.35, 0.07, 0.3), 0.8))
	for z in [-4.5, -1.9]:
		box(Vector3(0.06, 2.45, 0.06), Vector3(-9.45, 1.22, z), metal)
	for i in 6:
		box(Vector3(0.3, 0.2, 0.3), Vector3(-10.3, 1.06, -4.1 + i * 0.36), Build.mat([AMBER, GREEN, PINK][i % 3] * 0.6, 0.5))
	for d in [["SYNTH REPAIR", -11.0, 5.5, PINK], ["ROOMS", -11.0, -0.5, CYAN], ["VOLT BAR", -11.0, -7.0, AMBER]]:
		sign_(d[0], Vector3(d[1] + 0.06, 2.6, d[2]), PI / 2, d[3], 0.005)
		neon(Vector3(0.05, 0.05, 2.4), Vector3(d[1] + 0.04, 2.25, d[2]), d[3])
	for z in [6.0, -2.0, -10.0]:
		box(Vector3(0.14, 0.14, 4.6), Vector3(-6.32, 2.6, z), metal)
		neon(Vector3(0.04, 1.8, 0.04), Vector3(-6.24, 1.4, z + 2.0), CYAN)
	light(Vector3(-8.6, 3.0, 3.0), PINK, 8.0, 1.6)
	light(Vector3(-8.6, 3.0, -8.0), CYAN, 8.0, 1.6)
	pool(Vector3(-8.6, 0, 3.0), 2.4, PINK)
	pool(Vector3(-8.6, 0, -8.0), 2.4, CYAN)
	_steam(Vector3(-10.0, 0.1, 4.5))
	_steam(Vector3(-7.2, 0.1, -13.8))

func _yard() -> void:
	building(16, 30, -16, -2, 9, "tower_c", AMBER)
	building(16, 30, -2, 9.2, 13, "tower_a", CYAN)
	_hover_car(Vector3(13.5, 0, 4.5), PI / 2, AMBER)
	# Drone landing pad.
	slab(8.5, 14.5, -9, -3, Surface.get_mat("deck"), 0.006)
	for z in [-8.9, -3.1]:
		neon(Vector3(6, 0.02, 0.1), Vector3(11.5, 0.016, z), GREEN)
	for x in [8.6, 14.4]:
		neon(Vector3(0.1, 0.02, 5.9), Vector3(x, 0.016, -6), GREEN)
	sign_("DRONE BAY", Vector3(15.94, 2.6, -6), -PI / 2, GREEN, 0.006)
	for c in [[Vector3(15.2, 0, -12), 1.1], [Vector3(15.2, 0, -10.8), 0.8], [Vector3(7.0, 0, -14.8), 1.0], [Vector3(-3.0, 0, -15.3), 0.9]]:
		crate(c[0], c[1])
	light(Vector3(11.5, 3.4, -6), GREEN, 9.0, 1.3)
	light(Vector3(0, 3.0, -14.2), AMBER, 9.0, 1.5)
	pool(Vector3(0, 0, -14.2), 2.0, AMBER)
	sign_("SERVICE LANE", Vector3(0, 2.7, -15.94), 0.0, AMBER)
	for i in 3:
		var d := Node3D.new()
		d.add_to_group("no_bake")
		add_child(d)
		Build.mesh(d, Vector3(0.6, 0.14, 0.6), Vector3.ZERO, Build.mat(Color(0.1, 0.11, 0.13), 0.3, 0.8))
		Build.mesh(d, Vector3(0.72, 0.03, 0.08), Vector3.ZERO, Build.mat([CYAN, AMBER, PINK][i], 1, 0, 3.0))
		_drones.append(d)

func _skyline() -> void:
	for i in 22:
		var a := TAU * i / 22.0
		var h := 20.0 + float((i * 37) % 23)
		var p := Vector3(cos(a) * 45.0, h / 2, 6.0 + sin(a) * 48.0)
		box(Vector3(6.0 + (i % 3) * 2.0, h, 6.0), p, Surface.get_mat(["tower_a", "tower_b", "tower_c"][i % 3]))
		neon(Vector3(0.25, h * 0.6, 0.25), p + Vector3(-signf(p.x) * 4.0, 0, 0), [CYAN, PINK, AMBER][i % 3])

func _atmosphere() -> void:
	var hum := AudioStreamPlayer.new()
	hum.stream = Sfx.ambience()
	Settings.ensure_buses()
	hum.bus = "Ambience"
	hum.process_mode = Node.PROCESS_MODE_ALWAYS
	hum.volume_db = -20.0
	hum.autoplay = true
	add_child(hum)

func _steam(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 14
	p.lifetime = 2.2
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0.1, 0.2, 0)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.6
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.particles_anim_h_frames = 1
	m.particles_anim_v_frames = 1
	var g := Gradient.new()
	g.set_color(0, Color(0.7, 0.8, 0.9, 0.16))
	g.set_color(1, Color(0.7, 0.8, 0.9, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = tex
	q.material = m
	p.mesh = q
	add_child(p)

func _process(delta: float) -> void:
	_time += delta
	_holo.rotation.y += delta * 0.25
	for i in _drones.size():
		var a := _time * (0.18 + i * 0.05) + i * 2.1
		_drones[i].position = Vector3(cos(a) * (9.0 + i * 3.0), 5.5 + i + sin(a * 3.0) * 0.3, 4.0 + sin(a) * 11.0)
		_drones[i].rotation.y = -a
