class_name WristPad
extends Node3D
## Bare-hand stand-in for a controller button: pinch it on the other wrist.

var wearer: Hand
var kind := ""
var _pressed: Callable

func _init(hand: Hand, label: String, pressed: Callable) -> void:
	wearer = hand
	kind = label
	_pressed = pressed
	visible = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("grabbable")
	Build.mesh(self, Vector3(0.055, 0.008, 0.042), Vector3.ZERO, Build.mat(Color(0.05, 0.3, 0.45), 0.6, 0.0, 0.8))
	Build.text(self, kind, Vector3(0, 0.006, 0), 0.0004).rotation.x = -PI / 2

func _process(_delta: float) -> void:
	visible = wearer.bare

func grab_distance(hand: Hand) -> float:
	if hand == wearer or not hand.bare or not wearer.bare or not wearer.tracked:
		return INF
	var d := hand.touch_point().distance_to(global_position)
	return d if d < 0.06 else INF

func grab(hand: Hand) -> Object:
	hand.pulse(0.5, 0.04)
	_pressed.call(hand)
	return self

func release(_hand: Hand) -> void:
	pass
