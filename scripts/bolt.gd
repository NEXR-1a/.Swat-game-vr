class_name Bolt
extends Node3D
## Slow, visible stun bolt fired by suspects. Can be dodged or blocked by cover.

const SPEED := 9.0
var dir := Vector3.FORWARD
var mission: Mission
var _life := 3.0

func _ready() -> void:
	add_to_group("bolt")
	Build.mesh(self, Vector3(0.05, 0.05, 0.16), Vector3.ZERO, Build.mat(Color(1.0, 0.5, 0.1), 1, 0, 4.0))
	look_at(global_position + dir, Vector3.UP)

func _physics_process(delta: float) -> void:
	_life -= delta
	var a := global_position
	var b := a + dir * SPEED * delta
	var head := mission.player.camera.global_position
	for part in [head, head - Vector3(0, 0.4, 0)]:
		if Geometry3D.get_closest_point_to_segment(part, a, b).distance_to(part) < 0.2:
			mission.condition.hurt()
			queue_free()
			return
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	if _life <= 0.0 or not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		queue_free()
		return
	global_position = b
