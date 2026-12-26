class_name Weapon
extends Node3D
## Fictional sci-fi stun tool: one or two handed, semi/auto, physical magazine reload, chest sling.

const MAG_SIZE := 30
const INTERVAL := 0.09
const MUZZLE := Vector3(0, 0.02, -0.56)
const FOREGRIP := Vector3(0, 0, -0.3)
const MAGWELL := Vector3(0, -0.08, -0.11)

var player: Player
var main_hand: Hand
var support_hand: Hand
var ammo := MAG_SIZE
var reserve := 4
var auto := false
var has_mag := true
var shots := 0
var hits := 0
var _cool := 0.0
var hold_fire := false  # set after a menu closes; cleared when the trigger is let go
var _trigger_was := false
var _mag: Node3D
var _spare: Node3D
var _spare_hand: Hand
var _falling: Array[Node3D] = []
var _flash: MeshInstance3D
var _flash_t := 0.0
var _hud: Label3D
var _kick := 0.0

func _ready() -> void:
	add_to_group("grabbable")
	var black := Build.mat(Color(0.12, 0.13, 0.15), 0.45, 0.5)
	var poly := Build.mat(Color(0.55, 0.58, 0.6), 0.6)
	var cyan := Build.mat(Color(0.1, 0.85, 1.0), 1, 0, 2.5)
	for x in [-0.03, 0.03]:
		Build.mesh(self, Vector3(0.004, 0.012, 0.16), Vector3(x, 0.025, -0.3), cyan)
	for z in [-0.42, -0.47, -0.52]:
		Build.mesh(self, Vector3(0.042, 0.042, 0.012), Vector3(0, 0.025, z), cyan)
	Build.mesh(self, Vector3(0.05, 0.075, 0.28), Vector3(0, 0.02, -0.06), black)
	Build.mesh(self, Vector3(0.056, 0.06, 0.2), Vector3(0, 0.02, -0.3), poly)
	Build.mesh(self, Vector3(0.022, 0.022, 0.17), Vector3(0, 0.025, -0.47), black)
	Build.mesh(self, Vector3(0.035, 0.1, 0.045), Vector3(0, -0.055, 0.025), poly).rotation.x = -0.3
	Build.mesh(self, Vector3(0.042, 0.085, 0.18), Vector3(0, 0, 0.18), poly)
	Build.mesh(self, Vector3(0.03, 0.012, 0.26), Vector3(0, 0.066, -0.14), black)
	for z in [-0.02, -0.09]:
		Build.mesh(self, Vector3(0.04, 0.045, 0.008), Vector3(0, 0.094, z), black)
	Build.mesh(self, Vector3(0.004, 0.004, 0.004), Vector3(0, 0.094, -0.09), Build.mat(Color(0.1, 0.9, 1.0), 1, 0, 4.0))
	_mag = _make_mag()
	add_child(_mag)
	_mag.position = MAGWELL
	_flash = Build.mesh(self, Vector3(0.07, 0.07, 0.12), MUZZLE + Vector3(0, 0, -0.07), Build.mat(Color(0.35, 0.9, 1.0), 1, 0, 5.0))
	_flash.visible = false
	_hud = Build.text(self, "", Vector3(-0.05, 0.06, 0.04), 0.00022)

func _make_mag() -> Node3D:
	var m := Node3D.new()
	Build.mesh(m, Vector3(0.03, 0.13, 0.06), Vector3.ZERO, Build.mat(Color(0.1, 0.1, 0.11), 0.5, 0.5))
	Build.mesh(m, Vector3(0.034, 0.09, 0.012), Vector3.ZERO, Build.mat(Color(0.1, 0.85, 1.0), 1, 0, 2.0))
	return m

func grab_distance(hand: Hand) -> float:
	var p := hand.global_position
	if main_hand == null:
		if hand.pinch_grabbing():
			return INF  # the tool is held in a fist so the index can fire it
		var d := p.distance_to(global_position)
		return d if d < 0.3 else INF
	if hand == main_hand:
		return INF
	if hand.pinch_grabbing() and has_mag:
		var well := p.distance_to(to_global(MAGWELL))
		if well < 0.08:
			return well
	if not has_mag and _spare == null and reserve > 0 and p.distance_to(player.pouch.global_position) < 0.22:
		return p.distance_to(player.pouch.global_position)
	var f := p.distance_to(to_global(FOREGRIP))
	return f if f < 0.18 else INF

func grab(hand: Hand) -> Object:
	if main_hand == null:
		main_hand = hand
		if not hand.action.is_connected(_on_action):
			hand.action.connect(_on_action)
	elif not has_mag and reserve > 0 and hand.global_position.distance_to(player.pouch.global_position) < 0.22:
		_spare = _make_mag()
		_spare_hand = hand
		hand.add_child(_spare)
		reserve -= 1
		Sfx.play(get_parent(), "mag", hand.global_position)
	elif hand.pinch_grabbing() and has_mag and hand.global_position.distance_to(to_global(MAGWELL)) < 0.08:
		eject()  # bare hands have no eject button
	else:
		support_hand = hand
	return self

func release(hand: Hand) -> void:
	if hand == main_hand:
		main_hand = null
		if support_hand:
			support_hand.held = null
			support_hand = null
		hand.action.disconnect(_on_action)
	elif hand == support_hand:
		support_hand = null
	elif hand == _spare_hand:
		_spare.queue_free()
		_spare = null
		_spare_hand = null
		reserve += 1

func _on_action(_hand: Hand, button: String) -> void:
	if button == "ax_button":
		eject()
	elif button == "by_button":
		toggle_mode()

func toggle_mode() -> void:
	auto = not auto
	Sfx.play(get_parent(), "dry", global_position)

func eject() -> void:
	if not has_mag:
		return
	has_mag = false
	ammo = mini(ammo, 1)  # one round stays chambered
	_mag.visible = false
	var drop := _make_mag()
	get_parent().add_child(drop)
	drop.global_transform = _mag.global_transform
	_falling.append(drop)
	Sfx.play(get_parent(), "mag", global_position)

func insert() -> void:
	has_mag = true
	ammo = MAG_SIZE + mini(ammo, 1)
	_mag.visible = true
	_spare.queue_free()
	_spare = null
	_spare_hand.held = null
	_spare_hand.pulse(0.8, 0.1)
	_spare_hand = null
	Sfx.play(get_parent(), "mag", global_position)

func _physics_process(delta: float) -> void:
	_pose(delta)
	_cool -= delta
	_flash_t -= delta
	_flash.visible = _flash_t > 0.0
	var pulled := main_hand != null and main_hand.trigger_value > 0.65
	if hold_fire:
		hold_fire = main_hand != null and main_hand.trigger_value > 0.3
		pulled = false
	if pulled and _cool <= 0.0 and (auto or not _trigger_was):
		fire()
	_trigger_was = pulled
	if _spare and _spare.global_position.distance_to(to_global(MAGWELL)) < 0.12:
		insert()
	for m in _falling.duplicate():
		m.global_position.y -= 3.0 * delta
		if m.global_position.y < 0.03:
			_falling.erase(m)
			m.queue_free()
	_hud.text = "%d | %d  %s" % [ammo, reserve, "RAPID" if auto else "SINGLE"]

func _pose(delta: float) -> void:
	_kick = move_toward(_kick, 0.0, delta * 0.4)
	if main_hand:
		var h := main_hand.global_transform
		var b := h.basis.orthonormalized()
		if support_hand:
			var aim := support_hand.global_position - h.origin
			if aim.length() > 0.75:
				support_hand.release()
			elif aim.length() > 0.08 and aim.normalized().dot(-b.z) > 0.3:
				var n := aim.normalized()
				b = Basis.looking_at(n, b.y if absf(n.dot(b.y)) < 0.98 else b.z)
		global_transform = Transform3D(b, h.origin + b.z * _kick)
	else:
		# Slung across the chest, muzzle down.
		var yaw := player.vest.global_basis
		var b := yaw * Basis.from_euler(Vector3(-1.0, 0.5, 0))
		global_transform = Transform3D(b, player.vest.global_position + yaw * Vector3(0.14, -0.48, -0.22))

func fire() -> void:
	_cool = INTERVAL
	if ammo <= 0:
		Sfx.play(get_parent(), "dry", global_position)
		return
	ammo -= 1
	shots += 1
	_flash_t = 0.045
	_kick = 0.03 if support_hand == null else 0.015
	main_hand.pulse(0.9, 0.06)
	if support_hand:
		support_hand.pulse(0.5, 0.05)
	Sfx.play(get_parent(), "zap", to_global(MUZZLE))
	get_tree().call_group("npc", "hear", player.global_position, 9.0)
	var from := to_global(MUZZLE)
	var dir := -global_basis.z
	var spread := 0.004 if support_hand else 0.018
	dir = (dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
	# Start at the receiver so a muzzle pushed into a wall cannot shoot through it.
	var q := PhysicsRayQueryParameters3D.create(to_global(Vector3(0, 0.02, 0)), from + dir * 40.0, 1 | 4)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = from + dir * 12.0 if r.is_empty() else r.position
	_tracer(from, end)
	if r.is_empty():
		return
	var body: Object = r.collider
	if body is NPC and body.has_method("stun_hit"):
		var head: bool = r.position.distance_to(body.rig.head_position()) < 0.3
		if body.stun_hit("head" if head else "body"):
			hits += 1
	else:
		var puff := Build.mesh(get_parent(), Vector3(0.035, 0.035, 0.035), Vector3.ZERO, Build.mat(Color(0.1, 0.6, 0.8), 1, 0, 1.0))
		puff.global_position = r.position
		get_tree().create_timer(2.0).timeout.connect(puff.queue_free)

func _tracer(a: Vector3, b: Vector3) -> void:
	if a.distance_to(b) < 0.1:
		return
	var t := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.012, 0.012, a.distance_to(b))
	t.mesh = box
	t.material_override = Build.mat(Color(0.3, 0.9, 1.0), 1, 0, 4.0)
	get_parent().add_child(t)
	t.look_at_from_position((a + b) / 2.0, b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	get_tree().create_timer(0.06).timeout.connect(t.queue_free)

func refill() -> void:
	ammo = MAG_SIZE
	reserve = 4
	shots = 0
	hits = 0
	has_mag = true
	_mag.visible = true
	if _spare:
		_spare.queue_free()
		_spare = null
		_spare_hand.held = null
		_spare_hand = null
