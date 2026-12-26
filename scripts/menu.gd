class_name Menu
extends Node3D
## Game flow and the floating holographic panel. Pointer: controller aim ray + trigger.
## While a page is open the tree is paused and hands only report input.

const W := 1.6
const H := 1.0
const DIST := 1.5
const INTRO_TIME := 8.0
const RESULT_DELAY := 1.5

var player: Player
var mission: Mission
var weapon: Weapon
var level: Level
var settings := Settings.new()
var active := true  # false = menu flow switched off (gameplay tests, screenshots)
var page := ""  # "" while playing
var selected := 0
var outcome := {}
var buttons := {}
var busy := 0.0
var panel: MeshInstance3D
var _viewport: SubViewport
var _root: Control
var _holo: Node3D
var _dim: StandardMaterial3D
var _lasers := {}
var _aims := {}
var _was := {}
var _hover := {}
var _settings_from := "main"
var _page_time := 0.0
var _pending := -1.0
var _unlocked_before := 1
var _away := 0.0
var _was_lost := false
var _placed_at := Vector3.ZERO

func setup(l: Level, p: Player, w: Weapon, m: Mission) -> void:
	level = l
	player = p
	weapon = w
	mission = m

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	settings.load_data()
	settings.apply(player, level)
	var comfort := Comfort.new(player)
	comfort.strength = settings.value("vignette")
	comfort.name = "Comfort"
	player.camera.add_child(comfort)
	_build_panel()
	_build_hologram()
	for h: Hand in [player.left, player.right]:
		h.process_mode = Node.PROCESS_MODE_ALWAYS
		h.button_pressed.connect(_on_button.bind(h))
		var aim := XRController3D.new()
		aim.tracker = h.tracker
		aim.pose = &"aim"
		player.origin.add_child(aim)
		_aims[h] = aim
		var ray := Build.mesh(self, Vector3(0.004, 0.004, 1.0), Vector3.ZERO, _glow(Color(0.35, 0.9, 1.0, 0.85), 22))
		var dot := Build.mesh(self, Vector3(0.016, 0.016, 0.004), Vector3.ZERO, _glow(Color.WHITE, 23))
		_lasers[h] = [ray, dot]
		_was[h] = true
		_hover[h] = null
	mission.auto_respawn = false
	mission.finished.connect(_on_finished)
	mission.menu_requested.connect(_on_menu_requested)
	var xr := XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr:
		# Taking the headset off or opening the system menu pauses the operation.
		xr.session_visible.connect(pause_game)
	open("intro")

func _glow(c: Color, priority: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = true
	m.disable_fog = true
	m.render_priority = priority
	return m

func _build_panel() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(Screens.SIZE)
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	add_child(_viewport)
	var back := Panel.new()
	back.size = Screens.SIZE
	back.add_theme_stylebox_override("panel", Screens.box(Color(0.015, 0.03, 0.06, 0.93), Color(0.2, 0.6, 0.85), 3))
	_viewport.add_child(back)
	panel = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(W, H)
	panel.mesh = q
	var mat := _glow(Color.WHITE, 20)
	mat.albedo_texture = _viewport.get_texture()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	panel.material_override = mat
	add_child(panel)

## Darkened shell, holographic floor rings and light pillars around the player.
func _build_hologram() -> void:
	_holo = Node3D.new()
	add_child(_holo)
	var sphere := SphereMesh.new()
	sphere.radius = 8.0
	sphere.height = 16.0
	sphere.radial_segments = 24
	sphere.rings = 12
	var shell := MeshInstance3D.new()
	shell.mesh = sphere
	_dim = _glow(Color(0.005, 0.012, 0.03, 0.8), 5)
	_dim.cull_mode = BaseMaterial3D.CULL_FRONT
	shell.material_override = _dim
	shell.position.y = 1.5
	_holo.add_child(shell)
	var blue := _glow(Color(0.2, 0.65, 1.0, 0.4), 6)
	for r in [1.1, 2.0, 3.0]:
		var torus := TorusMesh.new()
		torus.inner_radius = r - 0.012
		torus.outer_radius = r
		torus.rings = 48
		torus.ring_segments = 4
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		ring.material_override = blue
		ring.position.y = 0.03
		_holo.add_child(ring)
	var spin := Node3D.new()
	spin.name = "Spin"
	_holo.add_child(spin)
	for i in 10:
		var a := TAU * i / 10.0
		Build.mesh(spin, Vector3(0.015, 1.2 + (i % 3) * 0.5, 0.015), Vector3(cos(a) * 3.0, 1.2, sin(a) * 3.0), blue)

func open(next: String) -> void:
	if not active:
		return
	var from := page
	page = next
	_page_time = 0.0
	_pending = -1.0
	busy = 0.2
	get_tree().paused = true
	for h: Hand in [player.left, player.right]:
		h.ui_mode = true
		_was[h] = true  # a trigger already held must be released before it can click
		_hover[h] = null
	if from == "":
		place_panel()
	visible = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_render()
	_dim.albedo_color.a = 0.55 if next == "pause" else 0.82
	ui_sound("intro" if next == "intro" else "whoosh")

func _render() -> void:
	buttons.clear()
	if _root:
		_root.queue_free()
	_root = Control.new()
	_root.size = Screens.SIZE
	_viewport.add_child(_root)
	match page:
		"intro": Screens.intro(self, _root)
		"main": Screens.main_menu(self, _root)
		"missions": Screens.missions(self, _root)
		"briefing": Screens.briefing(self, _root)
		"pause": Screens.pause(self, _root)
		"settings": Screens.settings(self, _root)
		"results": Screens.results(self, _root)
	_root.modulate.a = 0.0
	_root.position.y = 24.0
	var t := _root.create_tween().set_parallel()
	t.tween_property(_root, "modulate:a", 1.0, 0.18)
	t.tween_property(_root, "position:y", 0.0, 0.18).set_ease(Tween.EASE_OUT)

func close() -> void:
	page = ""
	buttons.clear()
	visible = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for h: Hand in [player.left, player.right]:
		h.ui_mode = false
	weapon.hold_fire = true
	get_tree().paused = false

## Switch the whole flow off; the mission behaves as it did before the menu existed.
func skip() -> void:
	active = false
	mission.auto_respawn = true
	close()

func enable() -> void:
	active = true
	mission.auto_respawn = false

func brief(i: int) -> void:
	if i < 0 or i >= mini(mission.progress.unlocked, Missions.all().size()):
		return
	selected = i
	open("briefing")

## Load (or restart) an operation and put the officer back at staging, facing the house.
func deploy(i: int) -> void:
	for h: Hand in [player.left, player.right]:
		h.release()
	mission.load_mission(i)
	mission.progress.save()
	_unlocked_before = mission.progress.unlocked
	player.global_position = Level.SPAWN
	player.velocity = Vector3.ZERO
	player.origin.transform = Transform3D.IDENTITY
	player.origin.position = -Vector3(player.camera.position.x, 0, player.camera.position.z)
	player.turn(-player.camera.global_basis.get_euler().y)
	close()

func pause_game() -> void:
	if active and page == "" and _pending < 0.0:
		open("pause")

func resume() -> void:
	close()

func open_settings(from: String) -> void:
	_settings_from = from
	open("settings")

func close_settings() -> void:
	open(_settings_from)

func change(key: String, by: int) -> void:
	settings.step(key, by)
	settings.apply(player, level)
	(player.camera.get_node("Comfort") as Comfort).strength = settings.value("vignette")
	_render()

func _on_button(button_name: String, _hand: Hand) -> void:
	if button_name != "menu_button" or not active:
		return
	if page == "":
		pause_game()
	elif page == "pause":
		resume()

func _on_menu_requested() -> void:
	if active and page == "":
		open("missions")

func _on_finished(success: bool, reason: String) -> void:
	if not active:
		return
	outcome = {"success": success, "reason": reason, "unlocked": mission.progress.unlocked > _unlocked_before}
	_unlocked_before = mission.progress.unlocked
	_pending = RESULT_DELAY

func place_panel() -> void:
	var head := player.camera.global_position
	var yaw := player.camera.global_basis.get_euler().y
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	panel.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(head.x, maxf(head.y - 0.08, 1.0), head.z) + forward * DIST)
	_holo.global_position = Vector3(head.x, player.global_position.y, head.z)
	_placed_at = head
	_away = 0.0

func ui_sound(kind: String) -> void:
	var a := AudioStreamPlayer.new()
	a.stream = Sfx.stream(kind)
	a.bus = "UI"
	add_child(a)
	a.finished.connect(a.queue_free)
	a.play()

## World position of a button's centre (used to aim at it).
func button_point(id: String) -> Vector3:
	var c: Vector2 = buttons[id].get_global_rect().get_center()
	return panel.to_global(Vector3((c.x / Screens.SIZE.x - 0.5) * W, (0.5 - c.y / Screens.SIZE.y) * H, 0))

func _physics_process(delta: float) -> void:
	# Both hands gone (controllers asleep or out of view): pause rather than leave the player exposed.
	var lost := not player.left.tracked and not player.right.tracked
	if lost and not _was_lost:
		pause_game()
	_was_lost = lost
	if page == "":
		for h in _lasers:
			_lasers[h][0].visible = false
			_lasers[h][1].visible = false
		if _pending >= 0.0:
			# The wall RESET button can cancel a result before it is shown.
			if mission.state != Mission.State.DONE and mission.state != Mission.State.FAILED:
				_pending = -1.0
				return
			_pending -= delta
			if _pending < 0.0:
				open("results")
				ui_sound("win" if outcome.success else "lose")
		return
	_page_time += delta
	busy -= delta
	(_holo.get_node("Spin") as Node3D).rotate_y(delta * 0.12)
	_recentre(delta)
	if page == "intro" and _page_time > INTRO_TIME:
		open("main")
	for h: Hand in [player.left, player.right]:
		_point(h)

## Bring the panel back if the player walks off or looks well away from it.
func _recentre(delta: float) -> void:
	var head := player.camera.global_position
	var to := panel.global_position - head
	to.y = 0
	var look := -player.camera.global_basis.z
	look.y = 0
	var lost := head.distance_to(_placed_at) > 0.9 or (look.length() > 0.2 and look.angle_to(to) > deg_to_rad(70))
	_away = _away + delta if lost else 0.0
	if _away > 0.8 or (_page_time < 0.3 and head.distance_to(_placed_at) > 0.3):
		place_panel()

func _point(h: Hand) -> void:
	if not h.tracked:
		_lasers[h][0].visible = false
		_lasers[h][1].visible = false
		_set_hover(h, null)
		_was[h] = true
		return
	var source: Node3D = h
	if not h.simulated and _aims[h].get_has_tracking_data():
		source = _aims[h]
	var from := source.global_position
	var dir := -source.global_basis.z.normalized()
	var local := panel.to_local(from)
	var d := panel.global_basis.inverse() * dir
	var hit: Button = null
	var length := 0.6
	var on := false
	if d.z < -0.05 and local.z > 0.0:
		var t := -local.z / d.z
		var at := local + d * t
		if absf(at.x) <= W / 2 and absf(at.y) <= H / 2:
			on = true
			length = t
			var px := Vector2(at.x / W + 0.5, 0.5 - at.y / H) * Screens.SIZE
			for b: Button in buttons.values():
				if not b.disabled and b.get_global_rect().has_point(px):
					hit = b
			# Squeezing or pinching nudges the aim; stay on the button it started on.
			var prev: Variant = _hover[h]
			if h.trigger_value > 0.25 and is_instance_valid(prev) and buttons.values().has(prev):
				var was_on: Button = prev
				if not was_on.disabled and was_on.get_global_rect().grow(40).has_point(px):
					hit = was_on
	var ray: MeshInstance3D = _lasers[h][0]
	var dot: MeshInstance3D = _lasers[h][1]
	ray.visible = true
	ray.global_transform = Transform3D(source.global_basis.orthonormalized() * Basis.from_scale(Vector3(1, 1, length)), from + dir * length / 2)
	dot.visible = on
	dot.global_transform = Transform3D(panel.global_basis, from + dir * length)
	_set_hover(h, hit)
	var press := Hand.PINCH_ON if h.bare else 0.65
	var let_go := Hand.PINCH_OFF if h.bare else 0.4
	var pulled := h.trigger_value > (let_go if _was[h] else press)
	if pulled and not _was[h] and busy <= 0.0:
		if page == "intro":
			open("main")
		elif hit:
			ui_sound("back" if hit.text == "BACK" else "click")
			h.pulse(0.6, 0.04)
			_was[h] = true
			hit.pressed.emit()
			return
	_was[h] = pulled

func _set_hover(h: Hand, b: Button) -> void:
	var old: Variant = _hover[h]
	if is_instance_valid(old) and old == b:
		return
	_hover[h] = b
	if is_instance_valid(old) and not _hover.values().has(old):
		old.add_theme_stylebox_override("normal", old.get_meta("normal"))
		old.scale = Vector2.ONE
	if b:
		b.add_theme_stylebox_override("normal", b.get_meta("hover"))
		b.create_tween().tween_property(b, "scale", Vector2(1.03, 1.03), 0.1)
		h.pulse(0.15, 0.02)
		ui_sound("hover")
