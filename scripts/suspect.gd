class_name Suspect
extends NPC
## patrol > investigate > engage <> cover > retreat > surrender / stunned > secured

var route: Array[String] = []
var max_health := 2
var max_morale := 3
var aim_time := 1.2
var health := 2
var morale := 3
var _leg := 0
var _sense := 0.0
var _sees := false
var _last_seen := Vector3.ZERO
var _fire := 0.0
var _cover := Vector3.ZERO
var _retreated := false
var _tool: Node3D
var _glow: MeshInstance3D

func _ready() -> void:
	super()
	var fore: Node3D = rig.joints.fore_r
	_tool = Node3D.new()
	_tool.position = Vector3(0, -0.34, -0.02)
	fore.add_child(_tool)
	Build.mesh(_tool, Vector3(0.055, 0.2, 0.075), Vector3(0, -0.05, 0), Build.mat(Color(0.12, 0.12, 0.13), 0.5, 0.5))
	_glow = Build.mesh(_tool, Vector3(0.04, 0.035, 0.05), Vector3(0, -0.17, 0), Build.mat(Color(1.0, 0.45, 0.05), 1, 0, 3.0))

func reset() -> void:
	super()
	health = max_health
	morale = max_morale
	_leg = 0
	_sees = false
	_retreated = false
	_fire = 0.0
	set_state("patrol")
	rig.pose = "idle"
	if _tool:
		_tool.visible = true

func is_neutralised() -> bool:
	return state in ["surrender", "stunned", "secured"]

func is_secured() -> bool:
	return state == "secured"

func think(delta: float) -> void:
	if is_neutralised():
		rig.speed = 0.0
		rig.clear_look()
		return
	rig.look_at_point(_last_seen if state != "patrol" else Vector3.INF)
	var player := mission.player
	_sense -= delta
	if _sense <= 0.0:
		_sense = 0.2
		var fov := 130.0 if state == "patrol" else 250.0
		_sees = sees(player.camera.global_position, 11.0, fov)
		if _sees:
			_last_seen = Vector3(player.camera.global_position.x, home.y, player.camera.global_position.z)
			if state in ["patrol", "investigate"]:
				say("Intruder!")
				mission.raise_alert(2, _last_seen)
				_fire = 0.0
				set_state("engage")
	match state:
		"patrol":
			rig.pose = "idle"
			if follow_path(0.7, delta) and state_time > 1.5 and not route.is_empty():
				_leg = (_leg + 1) % route.size()
				go_to(Nav.POINTS[route[_leg]])
				state_time = 0.0
		"investigate":
			rig.pose = "aim"
			if follow_path(1.1, delta):
				rotation.y += delta * 1.6
				if state_time > 7.0:
					set_state("patrol")
		"engage":
			path.clear()
			rig.speed = 0.0
			rig.pose = "aim"
			face(_last_seen, delta)
			_fire += delta
			_glow.scale = Vector3.ONE * (1.0 + clampf(_fire - 0.6, 0.0, 0.6) * 3.0)
			if _fire > aim_time and _sees:
				_fire = 0.0
				_shoot()
				_take_cover()
			elif state_time > 3.0 and not _sees:
				say("Where did they go?")
				go_to(_last_seen)
				set_state("investigate")
		"cover":
			if follow_path(2.0, delta):
				rig.pose = "crouch"
				face(_last_seen, delta)
				if state_time > 3.2:
					set_state("engage")
			else:
				rig.pose = "idle"
		"retreat":
			rig.pose = "idle"
			if follow_path(2.2, delta):
				rig.pose = "crouch"
				face(_last_seen, delta)
				if state_time > 4.0:
					set_state("engage")

func _shoot() -> void:
	var from := eye() - global_basis.z * 0.45 - Vector3(0, 0.15, 0)
	var at := mission.player.camera.global_position - Vector3(0, 0.25, 0)
	mission.spawn_bolt(from, (at - from).normalized())
	Sfx.play(self, "zap", from)

func _take_cover() -> void:
	var best := Vector3.INF
	for c in Nav.COVER:
		var d := global_position.distance_to(c)
		# Only cover in this room: close, and reachable without crossing a door.
		if d < 4.5 and d < global_position.distance_to(best) and not mission.level.door_between(global_position, c):
			best = c
	if best == Vector3.INF:
		return
	_cover = best
	go_to(best)
	set_state("cover")

func hear(at: Vector3, loud: float) -> void:
	if is_neutralised() or state in ["engage", "cover", "retreat"]:
		return
	var reach := loud if clear_line(eye(), at + Vector3(0, 1, 0)) else loud * 0.45
	if global_position.distance_to(at) > reach:
		return
	_last_seen = Vector3(at.x, home.y, at.z)
	say("What was that?")
	mission.raise_alert(1, _last_seen)
	go_to(_last_seen)
	set_state("investigate")

## A shouted command. Pressure counts more when the stun tool is aimed at them.
func challenge(aimed: bool) -> void:
	if is_neutralised() or not sees(mission.player.camera.global_position, 7.0, 220.0):
		return
	morale -= 2 if aimed else 1
	if morale <= 0:
		surrender()
	else:
		say("Back off!")

func ally_down(at: Vector3) -> void:
	if not is_neutralised() and global_position.distance_to(at) < 8.0:
		morale -= 1

func surrender() -> void:
	path.clear()
	rig.pose = "surrender"
	rig.speed = 0.0
	_tool.visible = false
	say("Okay! I give up!")
	set_state("surrender")
	get_tree().call_group("npc", "ally_down", global_position)

func stun_hit(zone: String) -> bool:
	if state in ["stunned", "secured"]:
		return false
	health -= 2 if zone == "head" else 1
	morale -= 1
	rig.flinch()
	Sfx.play(self, "hit", eye())
	if health <= 0:
		path.clear()
		rig.pose = "down"
		rig.speed = 0.0
		_tool.visible = false
		set_state("stunned")
		say("Ugh...", false)
		get_tree().call_group("npc", "ally_down", global_position)
	elif state != "surrender":
		_last_seen = Vector3(mission.player.camera.global_position.x, home.y, mission.player.camera.global_position.z)
		mission.raise_alert(2, _last_seen)
		if morale <= 0:
			surrender()
		elif not _retreated:
			_retreated = true
			say("Falling back!")
			go_to(_retreat_point())
			set_state("retreat")
		else:
			set_state("engage")
	return true

func _retreat_point() -> Vector3:
	var best := global_position
	var score := -INF
	# Outside the training house: fall back to any nearby point in a straight walkable line.
	if not mission.level._indoors(global_position):
		for p: Vector3 in Nav.POINTS.values():
			var away := p.distance_to(_last_seen)
			if p.distance_to(global_position) < 10.0 and away > score and walkable(global_position, p):
				best = p
				score = away
		return best
	for p: Vector3 in Nav.POINTS.values():
		var away := p.distance_to(_last_seen) - p.distance_to(global_position) * 0.5
		if p.z < 3.0 and absf(p.x) < 6.0 and p.z > -12.0 and away > score and not mission.level.door_between(global_position, p):
			best = p
			score = away
	return best

func can_interact() -> bool:
	return state in ["surrender", "stunned"]

func interact() -> void:
	set_state("secured")
	say("Restrained.", false)
	Sfx.play(self, "mag", eye())
