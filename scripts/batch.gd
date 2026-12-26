class_name Batch
## Merges static box meshes by material and map chunk, to cut draw calls on Quest.

const CHUNK := 16.0

## Returns [boxes merged, meshes produced].
static func bake(root: Node3D) -> Array:
	var found: Array[MeshInstance3D] = []
	_collect(root, found)
	var tools := {}
	var inverse := root.global_transform.affine_inverse()
	for mi in found:
		var xf := inverse * mi.global_transform
		var key := [mi.material_override, floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK)]
		if not tools.has(key):
			tools[key] = SurfaceTool.new()
		tools[key].append_from(mi.mesh, 0, xf)
		mi.free()
	for key in tools:
		var out := MeshInstance3D.new()
		out.mesh = tools[key].commit()
		out.material_override = key[0]
		root.add_child(out)
	return [found.size(), tools.size()]

static func _collect(node: Node, found: Array[MeshInstance3D]) -> void:
	for child in node.get_children():
		if child is Door or child is Humanoid or child.is_in_group("no_bake"):
			continue
		if child is MeshInstance3D and child.mesh is BoxMesh and child.material_override:
			found.append(child)
		_collect(child, found)
