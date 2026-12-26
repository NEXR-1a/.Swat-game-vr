class_name Player
extends CharacterBody3D
## Room-scale body with smooth movement, snap turn and a kit vest.
## All input arrives through the two Hands, so a remote player can reuse this rig later.

const SPEED := 2.2
const SNAP := deg_to_rad(30.0)

var origin: XROrigin3D
var camera: XRCamera3D
var left: Hand
var right: Hand
var vest: Node3D
var pouch: Node3D
var speed := SPEED
var turn_mode := "snap"
var snap_angle := SNAP
var smooth_turn := deg_to_rad(90.0)
var snaps := 0
var _turn_ready := true
var _walked := 0.0
var _capsule: CapsuleShape3D
var _shape: CollisionShape3D

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	_shape = CollisionShape3D.new()
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.22
	_capsule.height = 1.7
	_shape.shape = _capsule
	_shape.position.y = 0.85
	add_child(_shape)
	origin = XROrigin3D.new()
	add_child(origin)
	camera = XRCamera3D.new()
	camera.position.y = 1.65
	camera.near = 0.05
	camera.far = 110.0
	origin.add_child(camera)
	left = Hand.new("left_hand")
	right = Hand.new("right_hand")
	left.head = camera
	right.head = camera
	left.position = Vector3(-0.25, 1.15, -0.3)
	right.position = Vector3(0.25, 1.15, -0.3)
	origin.add_child(left)
	origin.add_child(right)
	vest = Node3D.new()
	add_child(vest)
	var cloth := Build.mat(Color(0.07, 0.08, 0.09))
	Build.mesh(vest, Vector3(0.34, 0.3, 0.05), Vector3(0, -0.45, -0.1), cloth)
	Build.text(vest, "NE3OB", Vector3(0, -0.34, -0.128), 0.0009).rotation.y = PI
	pouch = Node3D.new()
	pouch.position = Vector3(-0.2, -0.55, -0.2)
	vest.add_child(pouch)
	Build.mesh(pouch, Vector3(0.09, 0.12, 0.05), Vector3.ZERO, Build.mat(Color(0.13, 0.14, 0.1)))

func _physics_process(delta: float) -> void:
	_follow_head()
	var yaw := camera.global_basis.get_euler().y
	var axis := Hand.deadzone(left.stick)
	var move := Vector3(axis.x, 0, -axis.y)
	var v := move.rotated(Vector3.UP, yaw) * speed
	velocity = Vector3(v.x, velocity.y - 9.8 * delta if not is_on_floor() else 0.0, v.z)
	var before := global_position
	move_and_slide()
	_walked += Vector2(global_position.x - before.x, global_position.z - before.z).length()
	if _walked > 0.75:
		_walked = 0.0
		Sfx.play(self, "step", global_position)
	if turn_mode == "smooth":
		var x := Hand.deadzone(right.stick).x
		if absf(x) > 0.0:
			turn(-x * smooth_turn * delta)
	elif turn_mode == "snap" and absf(right.stick.x) > 0.7 and absf(right.stick.x) > absf(right.stick.y) and _turn_ready:
		turn(-signf(right.stick.x) * snap_angle)
		_turn_ready = false
		snaps += 1
	elif absf(right.stick.x) < 0.3:
		_turn_ready = true
	vest.global_position = Vector3(camera.global_position.x, camera.global_position.y, camera.global_position.z)
	vest.global_rotation = Vector3(0, camera.global_basis.get_euler().y, 0)

## Move the body under the headset when the player walks physically.
func _follow_head() -> void:
	var h := clampf(camera.position.y, 0.9, 2.1)
	_capsule.height = h
	_shape.position.y = h / 2.0
	var offset := camera.global_position - global_position
	offset.y = 0.0
	if offset.length() > 0.001:
		var start := global_position
		move_and_collide(offset)
		origin.global_position -= global_position - start

func turn(angle: float) -> void:
	var pivot := camera.global_position
	var t := origin.global_transform
	t.origin -= pivot
	t = t.rotated(Vector3.UP, angle)
	t.origin += pivot
	origin.global_transform = t
