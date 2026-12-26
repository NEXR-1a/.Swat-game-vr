class_name Door
extends Node3D
## Hinged door pulled or pushed by its handle. Node origin is the hinge.

const WIDTH := 1.2
var panel: AnimatableBody3D
var handle: Node3D
var _hand: Hand
var _offset := 0.0
var _creaked := false
var _swing: Tween

func _ready() -> void:
	add_to_group("grabbable")
	panel = AnimatableBody3D.new()
	panel.sync_to_physics = false
	add_child(panel)
	var wood := Build.grime(Color(0.07, 0.09, 0.09), Color(0.2, 0.22, 0.21), 0.9)
	Build.mesh(panel, Vector3(WIDTH - 0.04, 2.3, 0.07), Vector3(WIDTH / 2, 1.15, 0), wood)
	Build.collider(panel, Vector3(WIDTH - 0.04, 2.3, 0.07), Vector3(WIDTH / 2, 1.15, 0))
	for i in 4:
		Build.mesh(panel, Vector3(0.03, 0.7, 0.085), Vector3(0.35 + i * 0.16, 1.65, 0), Build.mat(Color(0.03, 0.03, 0.03), 0.5, 0.6))
	handle = Node3D.new()
	handle.position = Vector3(WIDTH - 0.14, 1.05, 0)
	panel.add_child(handle)
	for z in [-0.08, 0.08]:
		Build.mesh(handle, Vector3(0.14, 0.035, 0.035), Vector3(0, 0, z), Build.mat(Color(0.7, 0.55, 0.25), 0.35, 0.8))

func grab_distance(hand: Hand) -> float:
	var d := hand.global_position.distance_to(handle.global_position)
	return d if d < 0.3 else INF

func grab(hand: Hand) -> Object:
	if _swing:
		_swing.kill()
	_hand = hand
	_offset = rotation.y - _angle_to(hand.global_position)
	return self

func release(h: Hand) -> void:
	if h != _hand:
		return
	_hand = null
	_creaked = false

func reset() -> void:
	if _swing:
		_swing.kill()
	if _hand:
		_hand.release()
	rotation.y = 0.0

func centre() -> Vector3:
	return get_parent().to_global(position + Vector3(WIDTH / 2, 0, 0))

## True if the closed-door opening lies between a and b and the door is not open enough.
func blocks(a: Vector3, b: Vector3) -> bool:
	if absf(rotation.y) > 1.2 or (a.z - position.z) * (b.z - position.z) >= 0.0:
		return false
	var x := lerpf(a.x, b.x, (position.z - a.z) / (b.z - a.z))
	return x > position.x - 0.1 and x < position.x + WIDTH + 0.1

func open_from(who: Vector3) -> void:
	if _hand or absf(rotation.y) > 1.2:
		return
	Sfx.play(get_parent(), "door", handle.global_position)
	_swing = create_tween()
	_swing.tween_property(self, "rotation:y", 1.7 if who.z > position.z else -1.7, 0.35)

func _angle_to(p: Vector3) -> float:
	var v := p - global_position
	return atan2(-v.z, v.x)

func _physics_process(_delta: float) -> void:
	if _hand == null:
		return
	var from_hinge := _hand.global_position - global_position
	if Vector2(from_hinge.x, from_hinge.z).length() < 0.2:
		return  # too close to the hinge for a stable angle
	var a := clampf(wrapf(_angle_to(_hand.global_position) + _offset, -PI, PI), -1.9, 1.9)
	if absf(a - rotation.y) > 0.02 and not _creaked:
		_creaked = true
		Sfx.play(get_parent(), "door", handle.global_position)
	rotation.y = a
	var gap := _hand.global_position - handle.global_position
	if Vector2(gap.x, gap.z).length() > 0.7:
		_hand.release()  # the hand has left the handle behind
