class_name NPC
extends CharacterBody3D
## Shared body, senses, path following and speech bubble.

var rig: Humanoid
var mission: Mission
var state := ""
var state_time := 0.0
var path: Array[Vector3] = []
var home := Vector3.ZERO
var home_yaw := 0.0
var bubble: Label3D
var _bubble_t := 0.0
var _capsule: CapsuleShape3D
var _shape: CollisionShape3D
var _door_wait := 0.0
var _stuck := 0.0
var _prev_yaw := 0.0

func setup(look: String, m: Mission, at: Vector3, yaw := 0.0) -> void:
	mission = m
	home = at
	home_yaw = yaw
	rig = Humanoid.new(look)

func _ready() -> void:
	add_to_group("npc")
	add_to_group("grabbable")
	collision_layer = 4
	collision_mask = 1
	_shape = CollisionShape3D.new()
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.24
	_shape.shape = _capsule
	add_child(_shape)
	add_child(rig)
	bubble = Build.text(self, "", Vector3(0, 2.05, 0), 0.0016)
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	reset()

func reset() -> void:
	position = home
	rotation = Vector3(0, home_yaw, 0)
	velocity = Vector3.ZERO
	path.clear()
	bubble.text = ""
	rig.speed = 0.0
	rig.rotation.x = 0.0
	rig.turn_rate = 0.0
	rig.clear_look()
	_prev_yaw = home_yaw

func set_state(s: String) -> void:
	if s != state:
		state = s
		state_time = 0.0

func say(line: String, voice := true) -> void:
	bubble.text = line
	_bubble_t = 2.5
	if voice:
		Sfx.play(self, "voice", global_position + Vector3(0, 1.6, 0))

func eye() -> Vector3:
	return global_position + Vector3(0, 1.0 if rig.pose in ["cower", "crouch", "surrender"] else 1.58, 0)

func clear_line(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Walkability test: two rays at shoulder width, low enough to hit crates.
func walkable(a: Vector3, b: Vector3) -> bool:
	var side := (b - a).cross(Vector3.UP).normalized() * 0.22
	var h := Vector3(0, 0.45, 0)
	return clear_line(a + h + side, b + h + side) and clear_line(a + h - side, b + h - side)

func sees(point: Vector3, reach := 11.0, fov := 130.0) -> bool:
	var to := point - eye()
	if to.length() > reach:
		return false
	var flat := Vector3(to.x, 0, to.z).normalized()
	if to.length() > 1.2 and flat.angle_to(-global_basis.z) > deg_to_rad(fov / 2.0):
		return false
	return clear_line(eye(), point)

func go_to(dest: Vector3) -> void:
	path = mission.nav.path(global_position, Vector3(dest.x, global_position.y, dest.z), walkable)

func face(point: Vector3, delta: float, rate := 7.0) -> void:
	var d := point - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * rate))

## Walk the path. Returns true on arrival. NPCs open closed doors in their way.
func follow_path(pace: float, delta: float) -> bool:
	if path.is_empty():
		velocity = Vector3.ZERO
		rig.speed = 0.0
		return true
	var next := path[0]
	var to := Vector3(next.x - global_position.x, 0, next.z - global_position.z)
	if to.length() < 0.2:
		path.remove_at(0)
		return path.is_empty()
	_door_wait -= delta
	for door: Door in mission.level.doors:
		if door.blocks(global_position, next) and door.centre().distance_to(global_position) < 1.5:
			door.open_from(global_position)
			_door_wait = 0.45
	face(next, delta)
	velocity = Vector3.ZERO if _door_wait > 0.0 else to.normalized() * pace
	var before := global_position
	move_and_slide()
	global_position.y = home.y
	var moved := global_position.distance_to(before) / maxf(delta, 0.001)
	rig.speed = moved
	_stuck = _stuck + delta if moved < pace * 0.3 and _door_wait <= 0.0 else 0.0
	if _stuck > 1.0:
		# Slide off whatever we caught on and try the route again.
		_stuck = 0.0
		global_position += to.normalized().rotated(Vector3.UP, PI / 2) * 0.15
		go_to(path[-1])
	return false

func _physics_process(delta: float) -> void:
	state_time += delta
	_bubble_t -= delta
	if _bubble_t <= 0.0:
		bubble.text = ""
	if delta > 0.0:
		var rate := wrapf(rotation.y - _prev_yaw, -PI, PI) / delta
		rig.turn_rate = lerpf(rig.turn_rate, rate, minf(1.0, delta * 8.0))
	_prev_yaw = rotation.y
	think(delta)
	var low := rig.pose in ["down", "cower", "crouch", "crouch_aim", "surrender"]
	_capsule.height = 0.5 if rig.pose == "down" else (1.2 if low else 1.78)
	_shape.position.y = _capsule.height / 2.0
	bubble.position.y = _capsule.height + 0.3

func think(_delta: float) -> void:
	pass

func hear(_at: Vector3, _loud: float) -> void:
	pass

func grab_distance(hand: Hand) -> float:
	if not can_interact():
		return INF
	var chest: Node3D = rig.joints.chest
	var d := hand.global_position.distance_to(chest.global_position + chest.global_basis.y * 0.2)
	return d if d < 0.5 else INF

func can_interact() -> bool:
	return false

func grab(_hand: Hand) -> Object:
	interact()
	return self

func release(_hand: Hand) -> void:
	pass

func interact() -> void:
	pass
