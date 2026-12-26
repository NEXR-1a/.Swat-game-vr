class_name Comfort
extends MeshInstance3D
## Tunnel vignette that closes in only while the stick moves or smooth-turns the player.

const CODE := "shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, cull_disabled, fog_disabled;
uniform float amount = 0.0;
void fragment() {
	float r = length(VERTEX.xy) / max(-VERTEX.z, 0.001);
	ALBEDO = vec3(0.0);
	ALPHA = smoothstep(mix(1.4, 0.55, amount), mix(1.8, 0.95, amount), r) * step(0.01, amount);
}"

var player: Player
var strength := 0.6
var amount := 0.0
var _snaps := 0
var _mat := ShaderMaterial.new()

func _init(p: Player) -> void:
	player = p
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	mesh = q
	var s := Shader.new()
	s.code = CODE
	_mat.shader = s
	_mat.render_priority = 9
	material_override = _mat
	position.z = -0.25
	visible = false

func _process(delta: float) -> void:
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.3
	var turning := player.turn_mode == "smooth" and absf(player.right.stick.x) > 0.2
	amount = move_toward(amount, strength if moving or turning else 0.0, delta * 4.0)
	if player.snaps != _snaps:
		_snaps = player.snaps
		amount = strength
	visible = amount > 0.01
	_mat.set_shader_parameter("amount", amount)
