class_name Humanoid
extends Node3D
## Jointed low-poly person with procedurally blended animation. One merged mesh per joint.
## Faces -Z. Poses: idle, aim, surrender, cower, wave, crouch, crouch_aim, down. Walking layers on top.

static var _cache := {}
static var _mat: StandardMaterial3D

var variant: String
var pose := "idle"
var speed := 0.0
var joints := {}
var turn_rate := 0.0
var look_target := Vector3.INF
var _phase := 0.0
var _clock := 0.0
var _flinch_t := 0.0

const LOOKS := {
	# skin, hair, top, under, legs, boots, gear
	"operator": [Color(0.55, 0.39, 0.29), Color(0.03, 0.03, 0.035), Color(0.035, 0.037, 0.042), Color(0.05, 0.05, 0.055), Color(0.033, 0.035, 0.04), Color(0.02, 0.02, 0.022), Color(0.065, 0.068, 0.075)],
	"investigator": [Color(0.78, 0.57, 0.47), Color(0.09, 0.05, 0.035), Color(0.14, 0.14, 0.145), Color(0.2, 0.31, 0.38), Color(0.12, 0.15, 0.1), Color(0.25, 0.13, 0.07), Color(0.28, 0.15, 0.08)],
	"civilian": [Color(0.62, 0.43, 0.31), Color(0.05, 0.035, 0.03), Color(0.75, 0.55, 0.16), Color(0.8, 0.78, 0.72), Color(0.17, 0.22, 0.32), Color(0.2, 0.18, 0.16), Color(0.5, 0.35, 0.1)],
	"worker": [Color(0.45, 0.29, 0.2), Color(0.02, 0.018, 0.016), Color(0.2, 0.42, 0.4), Color(0.7, 0.72, 0.7), Color(0.25, 0.22, 0.18), Color(0.1, 0.07, 0.05), Color(0.15, 0.3, 0.3)],
	"suspect": [Color(0.55, 0.38, 0.28), Color(0.04, 0.03, 0.03), Color(0.3, 0.06, 0.05), Color(0.08, 0.08, 0.09), Color(0.09, 0.09, 0.11), Color(0.06, 0.045, 0.035), Color(0.55, 0.2, 0.03)],
	# "_b" palette variants reuse their base archetype's shape (see _parts' `geo`) with a different colourway,
	# so squads stop looking like identical clones at near-zero extra render cost (one more cached mesh set).
	"suspect_b": [Color(0.47, 0.34, 0.27), Color(0.45, 0.42, 0.4), Color(0.07, 0.09, 0.13), Color(0.08, 0.08, 0.09), Color(0.1, 0.1, 0.11), Color(0.05, 0.05, 0.055), Color(0.1, 0.22, 0.32)],
}

## Per-archetype height scale; a small per-instance jitter is added on top in _init so no two
## NPCs of the same look are quite the same size. Purely a root Node3D scale, so it costs nothing.
const BUILD := {"operator": 1.04, "investigator": 0.97, "worker": 1.02, "suspect": 1.0, "suspect_b": 0.96}

func _init(look := "civilian") -> void:
	variant = look
	var s: float = BUILD.get(look, 1.0) + randf_range(-0.025, 0.025)
	scale = Vector3.ONE * s

func _ready() -> void:
	_clock = randf() * 10.0  # desyncs idle breathing/cower/wave across NPCs that share a look
	var hips := _joint("hips", self, Vector3(0, 0.94, 0))
	var chest := _joint("chest", hips, Vector3(0, 0.12, 0))
	_joint("head", chest, Vector3(0, 0.47, 0))
	for s in [["l", -1.0], ["r", 1.0]]:
		var arm := _joint("arm_" + s[0], chest, Vector3(0.22 * s[1], 0.38, 0))
		_joint("fore_" + s[0], arm, Vector3(0, -0.29, 0))
		var leg := _joint("leg_" + s[0], hips, Vector3(0.1 * s[1], -0.04, 0))
		_joint("shin_" + s[0], leg, Vector3(0, -0.44, 0))
	for id in joints:
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh_for(id)
		joints[id].add_child(mi)

func _joint(id: String, parent: Node3D, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.name = id
	j.position = pos
	parent.add_child(j)
	joints[id] = j
	return j

## Parts: [shape, size, position, colour index, rotation.z]. Shape 0 box, 1 capsule, 2 sphere,
## 3 tapered (size = top width, height, depth; position; colour; 0; bottom width).
func _parts(id: String) -> Array:
	var p: Array = []
	var side := 1.0 if id.ends_with("_r") else -1.0
	# Shape family: a "_b", "_c" ... palette variant (see LOOKS) wears the same silhouette as its
	# base archetype and only differs in colour, so it stays cheap and still reads as that role.
	var geo := variant.get_slice("_", 0) if variant.get_slice("_", 1) in ["b", "c", "d"] else variant
	match id.get_slice("_", 0):
		"hips":
			p = [[3, Vector3(0.27, 0.19, 0.18), Vector3(0, -0.01, 0), 4, 0.0, 0.31], [0, Vector3(0.31, 0.055, 0.205), Vector3(0, 0.07, 0), 6]]
			if geo == "operator":
				p.append_array([[0, Vector3(0.07, 0.19, 0.1), Vector3(0.19, -0.09, 0), 6], [0, Vector3(0.06, 0.13, 0.08), Vector3(-0.19, -0.14, 0), 6]])
			if geo == "investigator":
				p.append_array([[0, Vector3(0.09, 0.27, 0.22), Vector3(-0.23, -0.04, -0.02), 6], [0, Vector3(0.095, 0.1, 0.225), Vector3(-0.232, 0.05, -0.02), 5], [0, Vector3(0.04, 0.09, 0.14), Vector3(-0.23, 0.13, -0.02), 3]])
		"chest":
			p = [[3, Vector3(0.39, 0.33, 0.2), Vector3(0, 0.25, 0), 2, 0.0, 0.27], [3, Vector3(0.27, 0.17, 0.17), Vector3(0, 0.01, 0), 2, 0.0, 0.29], [3, Vector3(0.18, 0.05, 0.14), Vector3(0, 0.43, 0), 2, 0.0, 0.39], [1, Vector3(0.095, 0.14, 0.095), Vector3(0, 0.47, 0), 0]]
			match geo:
				"operator":
					p.append_array([[0, Vector3(0.33, 0.3, 0.07), Vector3(0, 0.24, -0.11), 6], [0, Vector3(0.33, 0.3, 0.07), Vector3(0, 0.24, 0.11), 6], [0, Vector3(0.38, 0.1, 0.25), Vector3(0, 0.13, 0), 6]])
					for x in [-0.09, 0.0, 0.09]:
						p.append([0, Vector3(0.07, 0.13, 0.05), Vector3(x, 0.19, -0.165), 5])
					p.append([0, Vector3(0.012, 0.19, 0.012), Vector3(0.13, 0.45, -0.12), 5])
				"investigator":
					p.append_array([[0, Vector3(0.085, 0.38, 0.02), Vector3(0, 0.22, -0.115), 3], [0, Vector3(0.035, 0.62, 0.015), Vector3(0, 0.2, -0.13), 6, 0.62],
						[0, Vector3(0.09, 0.08, 0.015), Vector3(-0.11, 0.3, -0.118), 2], [0, Vector3(0.09, 0.08, 0.015), Vector3(0.11, 0.3, -0.118), 2]])
				"suspect":
					p.append_array([[0, Vector3(0.3, 0.2, 0.05), Vector3(0, 0.22, -0.11), 3], [0, Vector3(0.055, 0.45, 0.02), Vector3(0.02, 0.25, -0.14), 6, -0.55]])
				_:
					p.append([0, Vector3(0.07, 0.36, 0.02), Vector3(0, 0.24, -0.115), 3])
		"head":
			p = [[2, Vector3(0.19, 0.23, 0.2), Vector3(0, 0.11, 0), 0], [0, Vector3(0.028, 0.045, 0.035), Vector3(0, 0.1, -0.1), 0],
				[0, Vector3(0.03, 0.014, 0.01), Vector3(-0.038, 0.135, -0.094), 1], [0, Vector3(0.03, 0.014, 0.01), Vector3(0.038, 0.135, -0.094), 1]]
			match geo:
				"operator":
					p.append_array([[2, Vector3(0.24, 0.18, 0.25), Vector3(0, 0.19, 0.008), 6], [0, Vector3(0.18, 0.04, 0.03), Vector3(0, 0.142, -0.1), 1], [0, Vector3(0.245, 0.07, 0.08), Vector3(0, 0.12, 0.01), 5]])
				"investigator":
					p.append_array([[2, Vector3(0.22, 0.17, 0.23), Vector3(0, 0.19, 0.015), 1], [1, Vector3(0.07, 0.24, 0.15), Vector3(-0.095, 0.08, 0.035), 1], [1, Vector3(0.07, 0.24, 0.15), Vector3(0.095, 0.08, 0.035), 1], [1, Vector3(0.19, 0.25, 0.09), Vector3(0, 0.08, 0.075), 1]])
				"suspect":
					p.append_array([[2, Vector3(0.21, 0.13, 0.22), Vector3(0, 0.19, 0.008), 3], [0, Vector3(0.18, 0.085, 0.03), Vector3(0, 0.052, -0.09), 3]])
				_:
					p.append([2, Vector3(0.205, 0.13, 0.215), Vector3(0, 0.19, 0.012), 1])
		"arm":
			p = [[2, Vector3(0.12, 0.12, 0.12), Vector3(-0.012 * side, -0.01, 0), 2], [3, Vector3(0.11, 0.3, 0.11), Vector3(0, -0.145, 0), 2, 0.0, 0.08]]
			if geo == "operator":
				p.append([0, Vector3(0.125, 0.09, 0.09), Vector3(0.004 * side, -0.1, 0), 6])
		"fore":
			p = [[2, Vector3(0.082, 0.082, 0.082), Vector3(0, 0, 0), 2], [3, Vector3(0.085, 0.27, 0.085), Vector3(0, -0.13, 0), 2, 0.0, 0.062], [1, Vector3(0.065, 0.13, 0.045), Vector3(0, -0.31, 0), 5 if geo == "operator" else 0]]
		"leg":
			p = [[3, Vector3(0.165, 0.44, 0.17), Vector3(0, -0.22, 0), 4, 0.0, 0.115], [0, Vector3(0.035, 0.13, 0.1), Vector3(0.075 * side, -0.27, 0), 4]]
			if geo == "operator" and side > 0:
				p.append([0, Vector3(0.175, 0.04, 0.185), Vector3(0, -0.17, 0), 6])
		"shin":
			p = [[2, Vector3(0.117, 0.117, 0.117), Vector3(0, 0, 0), 4], [3, Vector3(0.115, 0.4, 0.125), Vector3(0, -0.19, 0), 4, 0.0, 0.09], [1, Vector3(0.125, 0.19, 0.135), Vector3(0, -0.36, 0), 5], [0, Vector3(0.12, 0.085, 0.24), Vector3(0, -0.437, -0.045), 5]]
	return p

func _mesh_for(id: String) -> ArrayMesh:
	var key := variant + id
	if _cache.has(key):
		return _cache[key]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part in _parts(id):
		var size: Vector3 = part[1]
		var prim: PrimitiveMesh
		var scale_by := Vector3.ONE
		if part[0] == 0:
			prim = BoxMesh.new()
			prim.size = size
		elif part[0] == 1:
			prim = CapsuleMesh.new()
			prim.radius = size.x / 2.0
			prim.height = size.y
			prim.radial_segments = 8
			prim.rings = 2
			scale_by.z = size.z / size.x
		elif part[0] == 3:
			prim = CylinderMesh.new()
			prim.top_radius = size.x / 2.0
			prim.bottom_radius = part[5] / 2.0
			prim.height = size.y
			prim.radial_segments = 10
			prim.rings = 0
			scale_by.z = size.z / maxf(size.x, part[5])
		else:
			prim = SphereMesh.new()
			prim.radius = 0.5
			prim.height = 1.0
			prim.radial_segments = 10
			prim.rings = 6
			scale_by = size
		var b := Basis.from_euler(Vector3(0, 0, part[4] if part.size() > 4 else 0.0)) * Basis.from_scale(scale_by)
		var nb := b.inverse().transposed()
		var arrays := prim.get_mesh_arrays()
		var base := verts.size()
		for i in arrays[Mesh.ARRAY_VERTEX].size():
			verts.append(b * arrays[Mesh.ARRAY_VERTEX][i] + part[2])
			normals.append((nb * arrays[Mesh.ARRAY_NORMAL][i]).normalized())
			colors.append(LOOKS[variant][part[3]])
		for i in arrays[Mesh.ARRAY_INDEX]:
			indices.append(base + i)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_INDEX] = indices
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.75
		_mat.rim_enabled = false
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	mesh.surface_set_material(0, _mat)
	_cache[key] = mesh
	return mesh

func _process(delta: float) -> void:
	_clock += delta
	_phase += delta * speed * 5.2
	var r := {}
	for id in joints:
		r[id] = Vector3.ZERO
	var hip_y := 0.94
	var fall := 0.0
	var breathe := sin(_clock * 2.0) * 0.025
	r.chest.x = breathe
	r.arm_l = Vector3(breathe, 0, -0.08)
	r.arm_r = Vector3(breathe, 0, 0.08)
	r.fore_l.x = 0.15
	r.fore_r.x = 0.15
	var walk := clampf(speed / 1.2, 0.0, 1.0)
	if walk > 0.05:
		var s := sin(_phase)
		r.leg_l.x = s * 0.55 * walk
		r.leg_r.x = -s * 0.55 * walk
		r.shin_l.x = -maxf(0.0, cos(_phase)) * 0.9 * walk
		r.shin_r.x = -maxf(0.0, -cos(_phase)) * 0.9 * walk
		r.arm_l.x = -s * 0.45 * walk
		r.arm_r.x = s * 0.45 * walk
		hip_y += absf(cos(_phase)) * 0.025 * walk
		r.chest.x = -0.05 * walk
	match pose:
		"aim", "crouch_aim":
			r.arm_r = Vector3(1.45, 0, 0.05)
			r.fore_r = Vector3(0.1, 0, 0)
			r.arm_l = Vector3(1.2, 0, 0.45)
			r.fore_l = Vector3(0.45, 0, 0)
		"surrender":
			hip_y = 0.53
			r.arm_l = Vector3(0, 0, -2.5)
			r.arm_r = Vector3(0, 0, 2.5)
			r.fore_l = Vector3(0, 0, -0.45)
			r.fore_r = Vector3(0, 0, 0.45)
			r.leg_l.x = 0.15
			r.leg_r.x = 0.15
			r.shin_l.x = -1.75
			r.shin_r.x = -1.75
		"cower":
			hip_y = 0.56
			r.chest.x = -0.55 + sin(_clock * 17.0) * 0.015
			r.head.x = -0.35
			r.arm_l = Vector3(2.3, 0, 0.25)
			r.arm_r = Vector3(2.3, 0, -0.25)
			r.fore_l.x = 1.5
			r.fore_r.x = 1.5
		"wave":
			r.arm_r = Vector3(0, 0, 2.6)
			r.fore_r = Vector3(0, 0, sin(_clock * 9.0) * 0.55)
	if pose in ["cower", "crouch", "crouch_aim"]:
		if pose != "cower":
			hip_y = 0.6
			r.chest.x = -0.25
		if walk <= 0.05:
			r.leg_l.x = 1.25
			r.leg_r.x = 0.75
			r.shin_l.x = -1.9
			r.shin_r.x = -1.8
	if pose == "down":
		fall = PI / 2
		r.arm_l = Vector3(0, 0, -0.7)
		r.arm_r = Vector3(0, 0, 0.9)
		r.leg_l.z = -0.12
		r.leg_r.z = 0.15
	# Weight shift while turning on the spot or pivoting a corner: a small bank, not a new gait.
	r.chest.z += clampf(-turn_rate * 0.1, -0.2, 0.2)
	# Head tracks a point of interest independently of body facing, while still staying inside pose.
	if look_target != Vector3.INF and pose != "down" and joints.has("head"):
		var head: Node3D = joints.head
		var to_local: Vector3 = head.get_parent().global_transform.affine_inverse() * look_target - head.position
		if Vector2(to_local.x, to_local.z).length() > 0.05 or absf(to_local.y) > 0.05:
			var yaw := clampf(atan2(to_local.x, -to_local.z), -0.85, 0.85)
			var pitch := clampf(atan2(to_local.y, Vector2(to_local.x, to_local.z).length()), -0.4, 0.4)
			r.head.y = yaw
			r.head.x -= pitch
	# Brief impact recoil layered on top of whatever pose is already playing.
	if _flinch_t > 0.0:
		_flinch_t -= delta
		var f := clampf(_flinch_t * 3.0, 0.0, 1.0)
		r.chest.x -= 0.35 * f
		r.head.x += 0.2 * f
		r.arm_l.x += 0.3 * f
		r.arm_r.x += 0.3 * f
	var k := minf(1.0, delta * 10.0)
	for id in joints:
		joints[id].rotation = joints[id].rotation.lerp(r[id], k)
	joints.hips.position.y = lerpf(joints.hips.position.y, hip_y, k)
	rotation.x = lerp_angle(rotation.x, fall, minf(1.0, delta * 7.0))
	position.y = lerpf(position.y, 0.14 if pose == "down" else 0.0, k)

## Aim the head at a world point without turning the body. Independent of pose/walk.
func look_at_point(p: Vector3) -> void:
	look_target = p

func clear_look() -> void:
	look_target = Vector3.INF

## A short reactive flinch (hit, stun) layered on the current pose; does not change `pose` itself.
func flinch() -> void:
	_flinch_t = 0.4

func head_position() -> Vector3:
	return joints.head.global_position + joints.head.global_basis.y * 0.11
