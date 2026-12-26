class_name Hand
extends XRController3D
## Tracked glove for a Touch controller or a bare hand. `simulated` lets tests drive it.
## Bare hands: pinch = trigger / pick up, fist = hold, pinch empty air and drag = thumbstick.

signal action(hand: Hand, name: String)

const LOSS_GRACE := 0.4  # seconds of dropout forgiven before letting go
const PINCH_ON := 0.8
const PINCH_OFF := 0.5
const GRASP_ON := 0.7
const GRASP_OFF := 0.25
const DRAG_DEAD := 0.03
const DRAG_FULL := 0.12

var simulated := false
var ui_mode := false  # a menu is open: report input, but do not grab, drop or act
var grip_value := 0.0
var trigger_value := 0.0
var stick := Vector2.ZERO
var held: Object = null
var _gripping := false
var bare := false  # optical hand tracking instead of a controller
var tracked := true
var sim_tracked := true
var pinch := 0.0  # raw bare-hand gestures
var grasp := 0.0
var head: Node3D
var _lost := 0.0
var _by := ""  # what started the current gesture: "", "fist", "pinch", "stick"
var _armed := false  # a fist-held tool fires only after the pinch has been open
var _menu := false  # a pinch used on a menu must open before it can act again
var _anchor := Vector3.ZERO
var _reopen := false  # after lost tracking, both gestures must open first
var _fingers: Array[Node3D] = []

func _init(side: String) -> void:
	tracker = side
	name = "LeftHand" if side == "left_hand" else "RightHand"
	var glove := Build.mat(Color(0.06, 0.07, 0.08), 0.7)
	var sleeve := Build.mat(Color(0.09, 0.11, 0.14))
	Build.mesh(self, Vector3(0.075, 0.035, 0.09), Vector3(0, 0, 0.05), glove)
	Build.mesh(self, Vector3(0.08, 0.075, 0.2), Vector3(0, -0.005, 0.2), sleeve)
	for i in 4:
		var joint := Node3D.new()
		joint.position = Vector3(-0.027 + i * 0.018, 0, 0.005)
		add_child(joint)
		Build.mesh(joint, Vector3(0.015, 0.018, 0.07), Vector3(0, 0, -0.035), glove)
		_fingers.append(joint)
	button_pressed.connect(_on_pressed)

func _on_pressed(n: String) -> void:
	if not ui_mode:
		action.emit(self, n)

## Radial stick deadzone, rescaled so movement starts from zero.
static func deadzone(v: Vector2, inner := 0.15) -> Vector2:
	var n := v.length()
	return Vector2.ZERO if n < inner else v / n * minf(1.0, (n - inner) / (0.95 - inner))

func _physics_process(delta: float) -> void:
	var has := sim_tracked
	if not simulated:
		var xr := XRServer.find_interface("OpenXR")
		var live := xr != null and xr.is_initialized()
		if live:
			set_bare(_detect_bare())
		has = not live or get_has_tracking_data()
	if not has:
		_lose(delta)
		return
	_lost = 0.0
	if not tracked:
		tracked = true
		visible = true
	if not simulated:
		if bare:
			pinch = get_float("trigger")
			grasp = get_float("grip")
		else:
			grip_value = get_float("grip")
			trigger_value = get_float("trigger")
			stick = get_vector2("primary")
	if bare:
		_gestures()
	for i in _fingers.size():
		var curl := trigger_value if i == (0 if tracker == &"right_hand" else 3) else grip_value
		_fingers[i].rotation.x = lerpf(_fingers[i].rotation.x, -1.4 * curl, minf(1.0, delta * 18.0))
	if ui_mode or bare:
		return
	if not _gripping and grip_value > 0.7:
		_gripping = true
		_grab()
	elif _gripping and grip_value < 0.35:
		_gripping = false
		release()

## No pose: stop all input at once, let go after a short grace period.
func _lose(delta: float) -> void:
	_lost += delta
	trigger_value = 0.0
	stick = Vector2.ZERO
	pinch = 0.0
	grasp = 0.0
	if not tracked or _lost <= LOSS_GRACE:
		return
	tracked = false
	visible = false
	if not ui_mode:
		release()
	grip_value = 0.0
	_gripping = true  # must open the hand before grabbing again
	_by = ""
	_menu = true
	_reopen = true

func set_bare(on: bool) -> void:
	if on == bare:
		return
	release()
	bare = on
	grip_value = 0.0
	trigger_value = 0.0
	stick = Vector2.ZERO
	pinch = 0.0
	grasp = 0.0
	_by = ""
	_menu = on
	_reopen = false
	_gripping = not on

func _detect_bare() -> bool:
	var t := XRServer.get_tracker(tracker) as XRPositionalTracker
	if t:
		if t.profile.contains("hand_interaction"):
			return true
		if t.profile.contains("touch"):
			return false
	var h := _joints()
	return h != null and h.hand_tracking_source == XRHandTracker.HAND_TRACKING_SOURCE_UNOBSTRUCTED

func _joints() -> XRHandTracker:
	var path := &"/user/hand_tracker/left" if tracker == &"left_hand" else &"/user/hand_tracker/right"
	var h := XRServer.get_tracker(path) as XRHandTracker
	return h if h and h.has_tracking_data else null

## Where a finger press lands: the index tip when joints are available.
func touch_point() -> Vector3:
	if bare and not simulated:
		var h := _joints()
		if h:
			var tip := h.get_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP)
			return (get_parent() as Node3D).to_global(tip.origin)
	return global_position

func pinch_grabbing() -> bool:
	return bare and _by == "pinch"

func _rel() -> Vector3:
	return position - head.position if head else position

func _gestures() -> void:
	stick = Vector2.ZERO
	if ui_mode:
		trigger_value = pinch
		grip_value = grasp
		if _by == "stick":
			_by = ""
		_menu = true
		_armed = false
		return
	if _reopen:
		if pinch >= PINCH_OFF or grasp >= GRASP_OFF:
			grip_value = 0.0
			trigger_value = 0.0
			return
		_reopen = false
	if pinch < PINCH_OFF:
		_menu = false
	var fist := grasp > GRASP_ON
	if _by == "fist":
		if grasp < GRASP_OFF:
			release()
			_by = ""
			_menu = true  # do not turn a loosening fist into a walk
	elif _by != "" and pinch < PINCH_OFF:
		release()
		_by = ""
	elif fist and held == null:
		_by = "fist"
		_armed = false
		_grab()
	elif _by == "" and pinch > PINCH_ON and not _menu:
		_by = "pinch"
		_grab()
		if held == null and _by == "pinch":
			_by = "stick"
			_anchor = _rel()
	grip_value = 1.0 if _by == "fist" or _by == "pinch" else 0.0
	trigger_value = 0.0
	if _by == "fist":
		if pinch < PINCH_OFF:
			_armed = true
		if _armed:
			trigger_value = pinch
	elif _by == "stick" and not _menu:
		var d := _rel() - _anchor
		if head:
			d = d.rotated(Vector3.UP, -head.basis.get_euler().y)
		var v := Vector2(d.x, -d.z)
		var n := v.length()
		if n > DRAG_DEAD:
			stick = v / n * minf(1.0, (n - DRAG_DEAD) / (DRAG_FULL - DRAG_DEAD))

func _grab() -> void:
	var best: Object = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("grabbable"):
		if n.is_queued_for_deletion():
			continue
		var d: float = n.grab_distance(self)
		if d < best_d:
			best = n
			best_d = d
	if best:
		held = best.grab(self)
		pulse(0.4, 0.05)

func release() -> void:
	if held and is_instance_valid(held):
		held.release(self)
	held = null

func pulse(strength: float, seconds: float) -> void:
	trigger_haptic_pulse("haptic", 0.0, strength, seconds, 0.0)
