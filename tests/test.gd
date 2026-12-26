extends Node3D
## Drives the real game with simulated hands. Exit code = number of failures.

var failures := 0
var main: Node3D
var p: Player
var w: Weapon

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func frames(n := 3) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	Progress.file = "user://test_progress.cfg"
	DirAccess.remove_absolute(Progress.file)
	Settings.file = "user://test_settings.cfg"
	DirAccess.remove_absolute(Settings.file)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	main.menu.skip()  # Phase 1-5 checks drive gameplay directly
	await frames(5)
	p = main.player
	w = main.weapon
	var m: Mission = main.mission
	# Phase 1 checks run with the NPC brains paused.
	for n in m.suspects + m.civilians:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	for h in [p.left, p.right]:
		h.simulated = true
	check(p.global_position.y > -0.05, "player stands on floor")

	p.right.global_position = w.global_position
	p.right.grip_value = 1.0
	await frames()
	check(w.main_hand == p.right, "right hand grabs rifle")
	p.right.global_transform = Transform3D(Basis.IDENTITY, p.camera.global_position + Vector3(0.15, -0.25, -0.25))
	await frames()
	p.right.trigger_value = 1.0
	await frames(20)
	check(w.shots == 1 and w.ammo == 29, "semi fires once per pull")
	p.right.trigger_value = 0.0
	w.auto = true
	await frames()
	p.right.trigger_value = 1.0
	await frames(30)
	check(w.shots > 4, "auto keeps firing")
	p.right.trigger_value = 0.0
	w.auto = false

	w.eject()
	await frames()
	check(not w.has_mag and w.ammo == 1, "eject keeps chambered round")
	p.left.global_position = p.pouch.global_position
	await frames()
	p.left.grip_value = 1.0
	await frames()
	check(w.reserve == 3 and not w.has_mag, "off hand draws magazine")
	p.left.global_position = w.to_global(Weapon.MAGWELL)
	await frames()
	check(w.has_mag and w.ammo == 31, "magazine inserts")
	p.left.grip_value = 0.0
	await frames()
	p.left.global_position = w.to_global(Weapon.FOREGRIP)
	p.left.grip_value = 1.0
	await frames()
	check(w.support_hand == p.left, "two-hand hold")
	p.left.grip_value = 0.0

	var door: Door = main.level.doors[0]
	p.left.global_position = door.handle.global_position + Vector3(0, 0, 0.08)
	await frames()
	p.left.grip_value = 1.0
	await frames()
	var rel := p.left.global_position - door.global_position
	p.left.global_position = door.global_position + rel.rotated(Vector3.UP, 1.6)
	await frames()
	check(absf(door.rotation.y) > 1.3, "door swings with hand")
	p.left.grip_value = 0.0
	p.left.position = Vector3(-0.3, 1.0, -0.2)
	await frames()

	p.left.stick = Vector2(0, 1)
	await frames(150)
	p.left.stick = Vector2.ZERO
	check(p.global_position.z < Level.ENTRY_Z, "walks through open door (z=%.2f)" % p.global_position.z)
	check(m.state == Mission.State.RUNNING, "mission starts on entry")
	var yaw := p.camera.global_basis.get_euler().y
	p.right.stick = Vector2(1, 0)
	await frames()
	check(absf(wrapf(p.camera.global_basis.get_euler().y - yaw, -PI, PI) + Player.SNAP) < 0.02, "snap turn")
	p.right.stick = Vector2.ZERO
	p.right.grip_value = 0.0
	await frames()
	await ai_tests(m)
	print("failures: ", failures)
	get_tree().quit(failures)

func place(at: Vector3) -> void:
	p.global_position = at
	p.origin.position = Vector3.ZERO
	p.origin.rotation = Vector3.ZERO
	p.camera.position = Vector3(0, 1.65, 0)
	p.left.position = Vector3(-0.3, 1.0, 0)
	p.right.position = Vector3(0.3, 1.0, 0)

func until(cond: Callable, seconds: float) -> bool:
	for i in int(seconds * 60):
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()

## Reset, then wake only the NPCs under test.
func only(m: Mission, awake: Array) -> void:
	m.reset()
	for n in m.suspects + m.civilians:
		n.process_mode = Node.PROCESS_MODE_INHERIT if n in awake else Node.PROCESS_MODE_DISABLED
	await frames(3)

func ai_tests(m: Mission) -> void:
	var s: Suspect = m.suspects[0]
	var c: Civilian = m.civilians[0]
	await only(m, [])
	var bad := []
	for e in Nav.EDGES:
		var a: Vector3 = Nav.POINTS[e[0]]
		var b: Vector3 = Nav.POINTS[e[1]]
		for d in m.level.doors:
			d.rotation.y = 1.7
		await frames(2)
		if not s.walkable(a, b):
			bad.append(e)
	check(bad.is_empty(), "all waypoint links are walkable %s" % [bad])

	place(Level.SPAWN)
	await only(m, [s])
	var start := s.global_position
	await frames(240)
	check(s.state == "patrol" and s.global_position.distance_to(start) > 1.0, "suspect patrols")
	check(s.rig.joints.leg_l.rotation.x != 0.0 or s.rig.speed > 0.0, "walk animation drives legs")

	await only(m, [s])
	place(Vector3(0, 0, 3.2))
	s.global_position = Vector3(0, 0.01, 0)
	s.rotation.y = 0.0
	await frames(20)
	check(s.state == "patrol", "does not see player behind its back")
	s.hear(p.global_position, 9.0)
	check(s.state == "investigate" and m.alert == 1, "noise makes it investigate, alert 1")
	s.rotation.y = PI
	check(await until(func(): return s.state == "engage", 2.0) and m.alert == 2, "sees player, alarm raised")
	check(await until(func(): return m.condition.value < 100.0, 5.0), "stun bolt lowers player condition")
	check(await until(func(): return s.state == "cover", 0.5), "moves to cover after firing")
	check(await until(func(): return s.rig.pose == "crouch", 5.0), "crouches at cover (%.1f m)" % s.global_position.distance_to(Nav.COVER[0]))

	await only(m, [s])
	place(Vector3(0, 0, 3.2))
	s.global_position = Vector3(0, 0.01, 0.5)
	s.stun_hit("body")
	check(s.state == "retreat", "retreats when hit")
	s.stun_hit("body")
	await frames(60)
	check(s.state == "stunned" and s.rig.rotation.x > 1.0, "second hit stuns, falls")
	p.left.global_position = s.rig.joints.chest.global_position
	p.left.grip_value = 1.0
	await frames(3)
	check(s.state == "secured", "grip restrains stunned suspect")
	p.left.grip_value = 0.0

	await only(m, [s])
	place(Vector3(0, 0, 2.0))
	s.global_position = Vector3(0, 0.01, 0.0)
	s.rotation.y = PI
	p.left.action.emit(p.left, "by_button")
	check(s.state != "surrender", "one unaimed shout is not enough")
	p.left.action.emit(p.left, "by_button")
	p.left.action.emit(p.left, "by_button")
	await frames(30)
	check(s.state == "surrender" and s.rig.pose == "surrender", "repeated commands make it surrender")

	await only(m, [c])
	place(Vector3(2.5, 0, 2.5))
	check(await until(func(): return c.state == "call_help", 2.0), "civilian calls for help")
	c.hear(c.global_position, 9.0)
	await frames(30)
	check(c.state == "cower" and c.rig.pose == "cower", "civilian cowers at noise")
	p.right.global_position = c.rig.joints.chest.global_position
	p.right.grip_value = 1.0
	await frames(3)
	check(c.state == "follow", "grip makes civilian follow")
	p.right.grip_value = 0.0
	place(Vector3(0, 0, 0.8))
	m.level.doors[0].reset()
	check(await until(func(): return c.global_position.distance_to(Vector3(0, c.global_position.y, 0.8)) < 1.7, 8.0), "follows the player")
	place(Vector3(0, 0, 6.8))
	check(await until(func(): return c.state == "safe", 10.0), "opens door and reaches safe zone")
	check(m.rescued() == 1, "rescue counted")

	var v: Civilian = m.civilians[1]
	await only(m, [v])
	place(Level.SPAWN)
	v.follow()
	check(await until(func(): return v.state == "safe", 30.0), "investigator escorts out from the back room (at %s)" % v.global_position)

	await only(m, [])
	c.stun_hit("body")
	check(m.civilian_errors == 1, "stunning a civilian is a mistake")
	for i in 3:
		m.condition.hurt()
	check(m.state == Mission.State.FAILED, "three hits fails the mission")
	await get_tree().create_timer(3.3).timeout
	check(m.state == Mission.State.READY and m.condition.value == 100.0, "auto respawn and reset")

	await city_tests(m)
	await phase4_tests(m)

	m.reset()
	m.start()
	for n in m.suspects:
		n.surrender()
		n.interact()
	for n in m.civilians:
		n.set_state("safe")
	await frames(3)
	check(m.state == Mission.State.DONE, "mission completes with all objectives")
	p.right.global_position = m.button.global_position
	await frames(3)
	check(m.state == Mission.State.READY and m.secured() == 0 and m.rescued() == 0, "reset button restores mission")
	await phase5_tests(m)
	await phase6_tests(m)
	await phase7_tests(m)

## Walk the real player body along the waypoint route using only the thumbstick.
func walk(to: Vector3, m: Mission) -> bool:
	var probe: NPC = m.suspects[0]
	var route := m.nav.path(p.global_position, to, probe.walkable)
	for point in route:
		var ok := await until(func():
			var d := point - p.global_position
			d.y = 0
			p.left.stick = Vector2(d.x, -d.z).normalized()
			return d.length() < 0.35, 20.0)
		if not ok:
			print("  stuck at ", p.global_position, " heading to ", point)
			p.left.stick = Vector2.ZERO
			return false
	p.left.stick = Vector2.ZERO
	return true

## Phase 4: rig look-tracking, turn lean, hit flinch and per-NPC visual variety.
func phase4_tests(m: Mission) -> void:
	var rig := Humanoid.new("suspect")
	add_child(rig)
	await frames(2)
	rig.look_at_point(rig.global_position + Vector3(2, 0, -2))
	await frames(5)
	check(rig.joints.head.rotation.y != 0.0, "head tracks a look target independent of body")
	rig.clear_look()
	await frames(30)
	check(absf(rig.joints.head.rotation.y) < 0.05, "head returns to neutral when look is cleared")

	rig.turn_rate = 2.0
	await frames(5)
	check(rig.joints.chest.rotation.z < -0.01, "turning on the spot banks the chest")
	rig.turn_rate = 0.0
	await frames(20)

	rig.flinch()
	await frames(2)
	check(rig.joints.chest.rotation.x < -0.05, "flinch layers a recoil on the current pose")
	await frames(60)
	check(absf(rig.joints.chest.rotation.x) < 0.05, "flinch recoil fades back out")
	rig.queue_free()

	check(Humanoid.LOOKS.has("suspect_b"), "a second suspect colourway exists")
	check(m.suspects[0].rig.variant != m.suspects[1].rig.variant, "adjacent suspects don't look identical")

func city_tests(m: Mission) -> void:
	await only(m, [])
	var space := get_world_3d().direct_space_state
	var holes := []
	for key in Nav.POINTS:
		var at: Vector3 = Nav.POINTS[key]
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.5, 0), at - Vector3(0, 0.5, 0), 1)
		if space.intersect_ray(q).is_empty():
			holes.append(key)
	check(holes.is_empty(), "solid floor under every route point %s" % [holes])
	var leaks := 0
	for from: Vector3 in [Nav.POINTS.road, Nav.POINTS.al_m, Nav.POINTS.ln_m, Nav.POINTS.yd_m, Nav.POINTS.st_e, Nav.POINTS.shop]:
		for i in 72:
			var a := TAU * i / 72.0
			var q := PhysicsRayQueryParameters3D.create(from + Vector3(0, 0.3, 0), from + Vector3(cos(a) * 80.0, 0.3, sin(a) * 80.0), 1)
			if space.intersect_ray(q).is_empty():
				leaks += 1
	check(leaks == 0, "district is enclosed (%d open rays)" % leaks)
	# Doors open for the walking tour.
	place(Level.SPAWN)
	for d: Door in m.level.doors:
		d.rotation.y = 1.7
	await frames(3)
	for stop in ["hq_back", "shop", "al_m", "ln_m", "yd_m", "safe"]:
		check(await walk(Nav.POINTS[stop], m), "player walks to " + stop)
		if stop == "al_m":
			check(m.state == Mission.State.READY, "alley does not start the mission")
	var door: Door = m.level.doors[3]
	door.reset()
	check(door.blocks(Nav.POINTS.gate_in, Nav.POINTS.gate_out), "street gate is a working door")
	var stats: Array = m.level.batch_stats
	check(stats[0] > 500 and stats[1] < stats[0] / 2, "static geometry batched: %d boxes into %d meshes" % stats)

## Phase 5: every operation loads, spawns clear, can be escorted and completed, and saves progress.
func phase5_tests(m: Mission) -> void:
	var list := Missions.all()
	check(list.size() == 5, "five operations")
	check(m.progress.unlocked == 2, "finishing op 1 unlocks op 2 only")
	place(Level.SPAWN)
	p.right.global_position = m.missions_button.global_position
	var asked := [false]
	m.menu_requested.connect(func(): asked[0] = true, CONNECT_ONE_SHOT)
	await frames(3)
	m.load_mission(1)
	await frames(3)
	check(asked[0] and m.index == 1 and m.civilians.size() == 1 and m.civilians[0].vip, "MISSIONS button requests mission select, escort loads")
	check(get_tree().get_nodes_in_group("npc").size() == 3, "old NPCs are removed")
	p.right.position = Vector3(0.3, 1.0, 0)
	for i in list.size():
		m.load_mission(i)
		for n in m.suspects + m.civilians:
			n.process_mode = Node.PROCESS_MODE_DISABLED
		for d: Door in m.level.doors:
			d.rotation.y = 1.7
		await frames(3)
		var blocked := []
		for n: NPC in m.suspects + m.civilians:
			var q := PhysicsShapeQueryParameters3D.new()
			var shape := CapsuleShape3D.new()
			shape.radius = 0.24
			shape.height = 1.6
			q.shape = shape
			q.transform = Transform3D(Basis.IDENTITY, n.home + Vector3(0, 0.85, 0))
			q.collision_mask = 1
			if not get_world_3d().direct_space_state.intersect_shape(q).is_empty():
				blocked.append(n.home)
		check(blocked.is_empty(), "op %d spawns are clear %s" % [i + 1, blocked])
		for s: Suspect in m.suspects:
			var from: Vector3 = Nav.POINTS[s.route[0]]
			for k in s.route.size():
				var to: Vector3 = Nav.POINTS[s.route[(k + 1) % s.route.size()]]
				if not s.walkable(from, to):
					check(false, "op %d patrol leg %s walkable" % [i + 1, s.route])
				from = to
		for e: Evidence in m.evidence:
			place(Level.SPAWN)
			var near := Vector3(e.position.x, 0, e.position.z - 0.9)
			check(await walk(near, m), "op %d evidence reachable at %s" % [i + 1, e.position])
			p.left.global_position = e.global_position
			p.left.grip_value = 1.0
			await frames(3)
			check(e.found, "op %d evidence scanned by grip" % [i + 1])
			p.left.grip_value = 0.0
			await frames(3)
		for c: Civilian in m.civilians:
			m.condition.reset()
			var rect: Rect2 = m.data.safe
			place(Vector3(0, 0, 7.0) if rect == Missions.HOUSE else Vector3(0, 0, 24.0))
			c.process_mode = Node.PROCESS_MODE_INHERIT
			c.follow()
			check(await until(func(): return c.state == "safe", 60.0), "op %d %s escorted to safety (at %s)" % [i + 1, c.rig.variant, c.global_position])
		m.start()
		if m.data.has("target"):
			check(m.state == Mission.State.RUNNING, "op %d needs the right suspect" % [i + 1])
			m.suspects[0].surrender()
			m.suspects[0].interact()
			await frames(3)
			check(m.state == Mission.State.RUNNING, "op %d wrong suspect does not complete it" % [i + 1])
		for s: Suspect in m.suspects:
			if m.data.get("secure_all", false) or m.data.get("target", -1) == m.suspects.find(s):
				s.surrender()
				s.interact()
		await frames(3)
		check(m.state == Mission.State.DONE and m.rank != "", "op %d completes, rank %s %d" % [i + 1, m.rank, m.score])
	var saved := Progress.new()
	saved.load_data()
	check(saved.unlocked == 5 and saved.best.size() == 5, "progress is saved")

	m.load_mission(4)
	for n in m.suspects + m.civilians:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	m.start()
	m.time = m.data.limit + 1.0
	await frames(3)
	check(m.state == Mission.State.FAILED, "time limit fails the operation")
	m.load_mission(1)
	var s: Suspect = m.suspects[0]
	var v: Civilian = m.civilians[0]
	for n in m.suspects + m.civilians:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	v.global_position = Nav.POINTS.road
	s.global_position = Nav.POINTS.st_w
	s.set_state("engage")
	m.start()
	await frames(60)
	check(m.composure < 95.0, "hostile in sight drains witness composure")
	m.composure = 0.01
	await frames(3)
	check(m.state == Mission.State.FAILED, "witness panic fails the escort")
	m.load_mission(3)
	check(m.suspects[0].health == 3 and m.suspects[0].aim_time < 1.2, "later operations are tougher")
	m.load_mission(0)
	m.condition.hits = 3
	m.time = 1000.0
	check(m.compute_score() == 1000 and m.rank_for(1000) == "C", "slow, battered run scores low")

## Aim the simulated right controller at a button and pull the trigger.
func click(menu: Menu, id: String) -> bool:
	p.right.trigger_value = 0.0
	await frames(16)
	if not menu.buttons.has(id):
		print("  no button ", id, " on page '", menu.page, "'")
		return false
	var at := menu.button_point(id)
	var from := p.camera.global_position + Vector3(0.15, -0.3, 0)
	p.right.global_transform = Transform3D(Basis.looking_at(at - from), from)
	await frames(2)
	p.right.trigger_value = 1.0
	await frames(2)
	p.right.trigger_value = 0.0
	await frames(2)
	return true

## Phase 6: intro, menus, pointer, pause, settings, results.
func phase6_tests(m: Mission) -> void:
	var menu: Menu = main.menu
	DirAccess.remove_absolute(Progress.file)
	m.progress = Progress.new()
	m.load_mission(0)
	place(Level.SPAWN)
	menu.enable()
	menu.open("intro")
	await frames(3)
	check(get_tree().paused and menu.visible and menu.page == "intro", "intro shows and freezes the world")
	p.right.trigger_value = 1.0
	await frames(30)
	p.right.trigger_value = 0.0
	check(menu.page in ["intro", "main"], "intro accepts a skip")
	await frames(16)
	p.right.trigger_value = 1.0
	await frames(3)
	check(menu.page == "main", "trigger opens main menu")
	await click(menu, "play")
	check(menu.page == "missions" and menu.buttons.size() == 6, "PLAY opens mission select with 5 cards")
	check(not menu.buttons.op0.disabled and menu.buttons.op1.disabled, "locked operations are disabled")
	await click(menu, "op1")
	check(menu.page == "missions", "locked card does nothing")
	await click(menu, "op0")
	check(menu.page == "briefing" and menu.selected == 0, "card opens briefing")
	await click(menu, "back")
	check(menu.page == "missions", "briefing BACK works")
	await click(menu, "op0")
	await click(menu, "deploy")
	check(menu.page == "" and not get_tree().paused and m.index == 0, "DEPLOY starts the operation")
	check(p.global_position.distance_to(Level.SPAWN) < 0.1, "deploy puts officer at staging")

	m.start()
	await frames(5)
	p.left.button_pressed.emit("menu_button")
	var t := m.time
	await frames(30)
	check(menu.page == "pause" and get_tree().paused and m.time == t, "menu button pauses the clock")
	var shots := w.shots
	p.left.button_pressed.emit("by_button")
	p.left.grip_value = 1.0
	await frames(3)
	check(p.left.held == null and w.shots == shots, "hands cannot act while a menu is open")
	p.left.grip_value = 0.0
	await click(menu, "resume")
	check(menu.page == "" and m.state == Mission.State.RUNNING, "RESUME continues")

	menu.pause_game()
	await click(menu, "settings")
	check(menu.page == "settings", "pause opens settings")
	await click(menu, "turn+")
	check(p.turn_mode == "smooth" and menu.buttons.has("smooth+"), "turning set to smooth")
	await click(menu, "smooth+")
	check(is_equal_approx(p.smooth_turn, deg_to_rad(120)), "smooth turn speed changes")
	await click(menu, "speed+")
	check(p.speed > Player.SPEED, "move speed changes")
	await click(menu, "vignette+")
	check(p.camera.get_node("Comfort").strength == 1.0, "vignette strength changes")
	await click(menu, "master-")
	check(is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.8)), "master volume changes")
	for i in 6:
		await click(menu, "effects-")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "effects can be muted")
	await click(menu, "msaa+")
	check(get_viewport().msaa_3d == Viewport.MSAA_4X, "anti-aliasing changes")
	await click(menu, "fog+")
	var env: Environment = main.level.get_children().filter(func(n): return n is WorldEnvironment)[0].environment
	check(not env.fog_enabled, "fog toggles")
	for id in ["ambience-", "interface-", "foveation+", "refresh+"]:
		await click(menu, id)
	check(menu.settings.picks.foveation == 3 and menu.settings.picks.refresh == 1, "headset graphics options step")
	var saved := Settings.new()
	saved.load_data()
	check(saved.picks == menu.settings.picks, "settings are saved")
	await click(menu, "back")
	check(menu.page == "pause", "settings returns to pause")
	await click(menu, "restart")
	check(menu.page == "" and m.state == Mission.State.READY and m.time == 0.0, "RESTART resets the operation")
	var yaw := p.camera.global_basis.get_euler().y
	p.right.stick = Vector2(1, 0)
	await frames(30)
	p.right.stick = Vector2.ZERO
	check(absf(wrapf(p.camera.global_basis.get_euler().y - yaw, -PI, PI)) > 0.8, "smooth turn rotates the view")
	menu.pause_game()
	await click(menu, "menu")
	check(menu.page == "main", "MAIN MENU from pause")

	menu.deploy(0)
	m.start()
	for n in m.suspects + m.civilians:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	for n: Suspect in m.suspects:
		n.surrender()
		n.interact()
	for n in m.civilians:
		n.set_state("safe")
	check(await until(func(): return menu.page == "results", 3.0), "results page follows completion")
	check(menu.outcome.success and menu.outcome.unlocked and m.score > 0 and menu.buttons.has("next"), "results report score, unlock and NEXT")
	await click(menu, "next")
	check(menu.page == "briefing" and menu.selected == 1, "NEXT MISSION briefs operation 2")
	await click(menu, "deploy")
	check(m.index == 1 and menu.page == "", "operation 2 deploys")
	m.start()
	for i in 3:
		m.condition.hurt()
	check(await until(func(): return menu.page == "results", 3.0), "results page follows failure")
	check(not menu.outcome.success and menu.outcome.reason == "OFFICER DOWN" and not menu.buttons.has("next"), "failure shows reason, no NEXT")
	await click(menu, "restart")
	check(m.state == Mission.State.READY and m.condition.value == 100.0 and m.index == 1, "RETRY restarts cleanly")
	p.right.global_position = m.missions_button.global_position
	check(await until(func(): return menu.page == "missions", 1.0), "wall MISSIONS button opens mission select")
	menu.skip()

func pad(h: Hand, kind: String) -> WristPad:
	for n in h.get_children():
		if n is WristPad and n.kind == kind:
			return n
	return null

## Phase 7: OpenXR hand config, bare-hand gestures, tracking loss and interaction safety.
func phase7_tests(m: Mission) -> void:
	check(ProjectSettings.get_setting("xr/openxr/extensions/hand_tracking", false) and ProjectSettings.get_setting("xr/openxr/extensions/hand_interaction_profile", false), "hand tracking is enabled")
	var map: OpenXRActionMap = load("res://openxr_action_map.tres")
	var bound := {}
	for i in map.get_interaction_profile_count():
		var profile := map.get_interaction_profile(i)
		if profile.interaction_profile_path.ends_with("hand_interaction_ext"):
			for k in profile.get_binding_count():
				var b := profile.get_binding(k)
				bound[b.binding_path.trim_prefix("/user/hand/left/input/")] = b.action.resource_name
	check(bound.get("pinch_ext/value") == "trigger" and bound.get("grasp_ext/value") == "grip", "pinch drives trigger, grasp drives grip")
	check(not bound.values().has("primary") and not bound.values().has("secondary"), "no hand gesture feeds a thumbstick")
	check(Hand.deadzone(Vector2(0.1, 0)) == Vector2.ZERO and Hand.deadzone(Vector2(1, 0)).is_equal_approx(Vector2(1, 0)), "stick deadzone")

	m.load_mission(0)
	for n in m.suspects + m.civilians:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	p.turn_mode = "snap"
	for h: Hand in [p.left, p.right]:
		h.release()
		h.grip_value = 0.0
		h.trigger_value = 0.0
		h.stick = Vector2.ZERO
	place(Level.SPAWN)
	await frames(5)
	var snaps := p.snaps
	p.right.stick = Vector2(0.75, 0.9)
	await frames()
	check(p.snaps == snaps, "mostly-vertical stick does not snap turn")
	p.right.stick = Vector2.ZERO

	p.left.set_bare(true)
	p.right.set_bare(true)
	await frames()
	var z := p.global_position.z
	p.left.pinch = 1.0
	await frames()
	p.left.position.z -= 0.1
	await frames(20)
	check(p.left.held == null and p.left.stick.y > 0.3 and p.global_position.z < z - 0.1, "pinch-drag walks")
	p.left.pinch = 0.0
	await frames()
	check(p.left.stick == Vector2.ZERO, "releasing the pinch stops")

	place(Level.SPAWN)
	await frames(5)
	w.refill()
	w.auto = false
	p.right.global_position = w.global_position
	p.right.pinch = 1.0
	await frames()
	check(w.main_hand == null, "a pinch does not draw the tool")
	p.right.pinch = 0.0
	await frames()
	p.right.global_position = w.global_position
	p.right.grasp = 1.0
	await frames(5)
	check(w.main_hand == p.right, "a fist draws the tool")
	var shots := w.shots
	p.right.pinch = 1.0
	await frames(10)
	check(w.shots == shots + 1, "pinch fires once while fisted")
	p.right.pinch = 0.0
	await frames()
	p.left.global_position = w.to_global(Weapon.MAGWELL)
	p.left.pinch = 1.0
	await frames()
	check(not w.has_mag, "pinch at the magazine well ejects")
	p.left.pinch = 0.0
	p.left.position = Vector3(-0.3, 1.0, 0)
	p.right.grasp = 0.0
	await frames()
	check(w.main_hand == null, "opening the fist slings the tool")

	await frames()
	var auto := w.auto
	p.right.global_position = pad(p.left, "MODE").global_position
	p.right.pinch = 1.0
	await frames()
	check(w.auto != auto, "wrist pad stands in for a button")
	p.right.pinch = 0.0
	await frames()
	p.right.position = Vector3(0.3, 1.0, 0)
	p.left.set_bare(false)
	p.right.set_bare(false)
	w.refill()

	await frames(5)
	p.right.global_position = w.global_position
	p.right.grip_value = 1.0
	await frames()
	check(w.main_hand == p.right, "controller grab still works")
	p.right.sim_tracked = false
	await frames(6)
	check(w.main_hand == p.right, "a brief dropout keeps the item")
	await frames(40)
	check(w.main_hand == null and not p.right.visible, "lost tracking lets go and hides the hand")
	p.right.sim_tracked = true
	p.right.grip_value = 1.0
	p.right.global_position = w.global_position
	await frames()
	check(w.main_hand == null and p.right.visible, "a regained hand must reopen before grabbing")
	p.right.grip_value = 0.0
	await frames()
	p.right.position = Vector3(0.3, 1.0, 0)

	var door: Door = m.level.doors[0]
	door.reset()
	await frames()
	p.left.global_position = door.handle.global_position + Vector3(0, 0, 0.08)
	p.left.grip_value = 1.0
	await frames()
	check(p.left.held == door, "hand takes the door handle")
	p.left.global_position += Vector3(0, 0, 2.0)
	await frames()
	check(p.left.held == null, "door handle breaks away when left behind")
	p.left.grip_value = 0.0
	p.left.position = Vector3(-0.3, 1.0, 0)
	door.reset()

	var menu: Menu = main.menu
	menu.enable()
	p.left.sim_tracked = false
	p.right.sim_tracked = false
	await frames(40)
	check(menu.page == "pause", "losing both hands pauses")
	p.left.sim_tracked = true
	p.right.sim_tracked = true
	await frames()
	menu.skip()
