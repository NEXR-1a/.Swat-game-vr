class_name Level
extends Node3D
## Training house (staging area, hall, two rooms) set inside the City district.

const SPAWN := Vector3(0, 0.02, 7.2)
const ENTRY_Z := 3.8
const SAFE_Z := 5.0

var doors: Array[Door] = []
var _wall: Material
var batch_stats: Array = []

func _ready() -> void:
	_environment()
	_wall = Surface.get_mat("panel")
	Build.solid(self, Vector3(12.4, 0.2, 21.4), Vector3(0, -0.1, -1.5), Surface.get_mat("deck"))
	for x in [-6.1, 6.1]:
		Build.solid(self, Vector3(0.2, 3.2, 21.4), Vector3(x, 1.6, -1.5), _wall)
	_wall_with_doors(4.0, [0.0])
	_wall_with_doors(-3.0, [-3.0, 3.0])
	_wall_with_doors(9.1, [0.0])
	Build.solid(self, Vector3(12, 3.2, 0.2), Vector3(0, 1.6, -12.1), _wall)
	Build.solid(self, Vector3(0.2, 3.2, 9.0), Vector3(0, 1.6, -7.5), _wall)
	_props()
	_dress()
	add_child(City.new())
	batch_stats = Batch.bake(self)

func _environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.012, 0.016, 0.045)
	sky_mat.sky_horizon_color = Color(0.2, 0.09, 0.26)
	sky_mat.ground_horizon_color = Color(0.2, 0.09, 0.26)
	sky_mat.ground_bottom_color = Color(0.01, 0.01, 0.02)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45, 0.5, 0.72)
	e.ambient_light_energy = 0.7
	e.fog_enabled = true
	e.fog_light_color = Color(0.13, 0.12, 0.25)
	e.fog_density = 0.012
	e.fog_sky_affect = 0.2
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation = Vector3(-0.95, 0.6, 0)
	moon.light_color = Color(0.6, 0.72, 1.0)
	moon.light_energy = 0.55
	add_child(moon)
	for l in [[0.0, 6.5], [0.0, 0.5], [-3.0, -7.5], [3.0, -7.5]]:
		_lamp(Vector3(l[0], 2.75, l[1]))

func _lamp(p: Vector3) -> void:
	Build.mesh(self, Vector3(0.015, 0.45, 0.015), p + Vector3(0, 0.3, 0), Build.mat(Color.BLACK))
	Build.mesh(self, Vector3(0.3, 0.07, 0.3), p + Vector3(0, 0.07, 0), Build.mat(Color(0.05, 0.05, 0.05), 0.5, 0.6))
	Build.mesh(self, Vector3(0.12, 0.08, 0.12), p, Build.mat(Color(1.0, 0.75, 0.42), 1, 0, 3.0))
	var o := OmniLight3D.new()
	o.position = p - Vector3(0, 0.15, 0)
	o.light_color = Color(1.0, 0.72, 0.45)
	o.light_energy = 2.8
	o.omni_range = 8.0
	add_child(o)

func _wall_with_doors(z: float, centres: Array) -> void:
	var x := -6.0
	for c in centres:
		var left: float = c - Door.WIDTH / 2
		Build.solid(self, Vector3(left - x, 3.2, 0.2), Vector3((left + x) / 2, 1.6, z), _wall)
		Build.solid(self, Vector3(Door.WIDTH, 0.85, 0.2), Vector3(c, 2.775, z), _wall)
		var d := Door.new()
		d.position = Vector3(left, 0, z)
		add_child(d)
		doors.append(d)
		x = c + Door.WIDTH / 2
	Build.solid(self, Vector3(6.0 - x, 3.2, 0.2), Vector3((6.0 + x) / 2, 1.6, z), _wall)

func _props() -> void:
	var card := Build.grime(Color(0.22, 0.15, 0.08), Color(0.42, 0.3, 0.17), 1.5)
	var metal := Build.mat(Color(0.14, 0.17, 0.18), 0.55, 0.6)
	for c in [[-5.3, 3.3, 0.8], [-5.3, 2.4, 0.6], [5.2, -1.8, 0.9], [-2.0, 0.6, 0.9], [2.6, -6.6, 1.0], [-3.2, -9.0, 0.9], [5.3, 8.2, 0.7]]:
		var s: float = c[2]
		Build.solid(self, Vector3(s, s, s), Vector3(c[0], s / 2, c[1]), card)
	Build.text(self, "SWAT", Vector3(5.3, 0.45, 7.84), 0.003, Color(0.05, 0.05, 0.05)).rotation.y = PI
	# Stocked shelves.
	for shelf in [Vector3(-5.75, 0, -1.0), Vector3(5.75, 0, -7.0)]:
		for h in [0.5, 1.1, 1.7]:
			Build.mesh(self, Vector3(0.45, 0.04, 1.8), shelf + Vector3(0, h, 0), metal)
			for i in 4:
				Build.mesh(self, Vector3(0.25, 0.22 + 0.05 * (i % 2), 0.28), shelf + Vector3(0, h + 0.14, -0.65 + i * 0.43), card)
		for dz in [-0.9, 0.9]:
			Build.solid(self, Vector3(0.45, 2.0, 0.05), shelf + Vector3(0, 1.0, dz), metal)
	# Air conditioners, pipes and overhead cables.
	for a in [Vector3(-5.82, 2.3, 7.0), Vector3(5.82, 2.4, 2.0), Vector3(-5.82, 2.4, -8.0)]:
		Build.mesh(self, Vector3(0.35, 0.55, 0.85), a, Build.mat(Color(0.45, 0.45, 0.42), 0.6, 0.3))
		for i in 5:
			Build.mesh(self, Vector3(0.37, 0.025, 0.7), a + Vector3(0, -0.18 + i * 0.09, 0), metal)
	for x in [-5.93, 5.93]:
		Build.mesh(self, Vector3(0.09, 0.09, 21.0), Vector3(x, 2.9, -1.5), metal)
	for z in [7.8, 2.2, -1.4, -5.0, -10.0]:
		Build.mesh(self, Vector3(12.0, 0.02, 0.02), Vector3(0, 3.0, z), Build.mat(Color.BLACK)).rotation.z = 0.02
	Build.text(self, "NE3OB TRAINING HOUSE", Vector3(0, 2.75, 4.12), 0.003, Color(0.9, 0.8, 0.5))

## Visual detail for the training house. Thin, non-colliding, so routes stay clear.
func _dress() -> void:
	var trim := Surface.get_mat("deck")
	var cyan := Build.mat(Color(0.15, 0.85, 1.0), 1, 0, 1.6)
	var amber := Build.mat(Color(1.0, 0.6, 0.15), 1, 0, 1.2)
	for x in [-5.97, 5.97]:
		Build.mesh(self, Vector3(0.05, 0.22, 21.0), Vector3(x, 0.11, -1.5), trim)
		Build.mesh(self, Vector3(0.03, 0.03, 21.0), Vector3(x, 0.26, -1.5), cyan)
		Build.mesh(self, Vector3(0.35, 0.18, 21.3), Vector3(x * 1.02, 3.29, -1.5), trim)
		for z in [8.9, 6.0, 1.0, -5.5, -11.8]:
			Build.mesh(self, Vector3(0.09, 3.2, 0.24), Vector3(x * 0.99, 1.6, z), trim)
	for z in [4.0, -3.0]:
		for c in ([0.0] if z > 0 else [-3.0, 3.0]):
			for dx in [-0.66, 0.66]:
				for i in 6:
					Build.mesh(self, Vector3(0.1, 0.18, 0.23), Vector3(c + dx, 0.2 + i * 0.4, z), amber if i % 2 == 0 else trim)
	for z in [1.5, -0.8]:
		for i in 9:
			Build.mesh(self, Vector3(0.5, 0.006, 0.06), Vector3(-4.0 + i, 0.004, z), amber)
	for z in [6.5, -0.5, -7.5]:
		Build.mesh(self, Vector3(12.0, 0.14, 0.18), Vector3(0, 3.27, z), trim)
	for p in [["ROOM A", -1.6, 3.89, PI], ["ROOM B", -4.4, -2.89, 0.0], ["ROOM C", 4.4, -2.89, 0.0], ["EXIT TO HQ", 1.6, 8.99, PI]]:
		Build.text(self, p[0], Vector3(p[1], 2.45, p[2]), 0.0025, Color(0.5, 0.95, 1.0)).rotation.y = p[3]

## True if a and b are on opposite sides of a dividing wall.
func door_between(a: Vector3, b: Vector3) -> bool:
	if _indoors(a) != _indoors(b):
		return true
	for z in [4.0, -3.0]:
		if (a.z - z) * (b.z - z) < 0.0:
			return true
	return a.z < -3.0 and b.z < -3.0 and a.x * b.x < 0.0

func _indoors(p: Vector3) -> bool:
	return absf(p.x) < 6.1 and p.z < 9.1 and p.z > -12.1
