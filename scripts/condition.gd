class_name Condition
extends Node3D
## Player stun resistance, damage tint and the wrist display.

signal knocked_out

const HIT := 34.0
var value := 100.0
var hits := 0
var player: Player
var wrist: Label3D
var _calm := 0.0
var _flash := 0.0
var _tint: MeshInstance3D
var _tint_mat: StandardMaterial3D

func _init(p: Player) -> void:
	player = p

func _ready() -> void:
	_tint_mat = StandardMaterial3D.new()
	_tint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tint_mat.no_depth_test = true
	_tint_mat.render_priority = 10
	_tint = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 1.6)
	_tint.mesh = quad
	_tint.material_override = _tint_mat
	_tint.position.z = -0.25
	_tint.visible = false
	player.camera.add_child(_tint)
	wrist = Build.text(player.left, "", Vector3(0, 0.07, 0.13), 0.00035)
	wrist.rotation.x = -PI / 3

func reset() -> void:
	value = 100.0
	hits = 0
	_flash = 0.0

func hurt() -> void:
	if value <= 0.0:
		return
	hits += 1
	value = maxf(0.0, value - HIT)
	_calm = 0.0
	_flash = 0.6
	player.left.pulse(1.0, 0.2)
	player.right.pulse(1.0, 0.2)
	Sfx.play(player, "hit", player.camera.global_position)
	if value <= 0.0:
		knocked_out.emit()

func _process(delta: float) -> void:
	_calm += delta
	_flash = maxf(0.0, _flash - delta)
	if _calm > 5.0 and value > 0.0:
		value = minf(100.0, value + 12.0 * delta)
	var a := _flash * 0.5 + maxf(0.0, 50.0 - value) / 200.0
	_tint.visible = a > 0.01
	_tint_mat.albedo_color = Color(0.9, 0.15, 0.05, a)
