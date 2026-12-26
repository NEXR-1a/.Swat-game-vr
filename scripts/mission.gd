class_name Mission
extends Node3D
## Runs one operation from Missions.all(). Red button resets, blue button opens mission select.

signal finished(success: bool, reason: String)
signal menu_requested

enum State { READY, RUNNING, DONE, FAILED }
const ALERTS := ["CALM", "SUSPICIOUS", "ALARM"]

var state := State.READY
var time := 0.0
var alert := 0
var civilian_errors := 0
var suspects: Array[Suspect] = []
var civilians: Array[Civilian] = []
var nav := Nav.new()
var level: Level
var player: Player
var weapon: Weapon
var condition: Condition
var board: Label3D
var button: Node3D
var _alert_t := 0.0
var _noise_t := 0.0
var _was_touching := false
var missions_button: Node3D
var auto_respawn := true  # off when the menu shows a results page instead
var data := {}
var index := 0
var progress := Progress.new()
var evidence: Array[Evidence] = []
var composure := 100.0
var score := 0
var rank := ""
var _extras: Node3D
var _was_missions := false

func setup(l: Level, p: Player, w: Weapon) -> void:
	level = l
	player = p
	weapon = w

func _ready() -> void:
	Build.mesh(self, Vector3(1.8, 1.0, 0.04), Vector3(-2.6, 1.7, 4.13), Build.mat(Color(0.02, 0.03, 0.04)))
	board = Build.text(self, "", Vector3(-2.6, 1.7, 4.16), 0.002)
	button = Node3D.new()
	button.position = Vector3(1.5, 1.05, 4.2)
	add_child(button)
	Build.mesh(button, Vector3(0.14, 0.14, 0.08), Vector3.ZERO, Build.mat(Color(0.9, 0.06, 0.04), 0.5, 0, 1.0))
	Build.text(button, "RESET", Vector3(0, 0.14, 0.05), 0.0012)
	condition = Condition.new(player)
	add_child(condition)
	condition.knocked_out.connect(_on_knocked_out)
	# Officer waiting at the safe zone.
	var officer := Humanoid.new("operator")
	officer.position = Vector3(3.6, 0, 6.6)
	officer.rotation.y = 0.5
	add_child(officer)
	Build.text(self, "SAFE ZONE", Vector3(-3.0, 2.3, 8.96), 0.004, Color(0.3, 1.0, 0.5)).rotation.y = PI
	Build.mesh(self, Vector3(11.8, 0.01, 0.08), Vector3(0, 0.006, Level.SAFE_Z), Build.mat(Color(0.2, 0.9, 0.4), 1, 0, 0.6))
	for h in [player.left, player.right]:
		h.action.connect(_on_hand_action)
	missions_button = Node3D.new()
	missions_button.position = Vector3(2.1, 1.05, 4.2)
	add_child(missions_button)
	Build.mesh(missions_button, Vector3(0.14, 0.14, 0.08), Vector3.ZERO, Build.mat(Color(0.05, 0.35, 0.95), 0.5, 0, 1.0))
	Build.text(missions_button, "MISSIONS", Vector3(0, 0.14, 0.05), 0.0012)
	progress.load_data()
	load_mission(clampi(progress.current, 0, progress.unlocked - 1))

## Swap in another operation: new NPCs, evidence and safe zone, same district.
func load_mission(i: int) -> void:
	for h: Hand in [player.left, player.right]:
		if h.held is NPC or h.held is Evidence:
			h.release()
	for n in suspects + civilians + evidence + ([_extras] if _extras else []):
		remove_child(n)
		n.queue_free()
	suspects.clear()
	civilians.clear()
	evidence.clear()
	var list := Missions.all()
	index = clampi(i, 0, list.size() - 1)
	data = list[index]
	for d in data.suspects:
		var n := Suspect.new()
		n.route.assign(d[1])
		n.max_health = data.get("health", 2)
		n.max_morale = data.get("morale", 3)
		n.aim_time = data.get("aim", 1.2)
		n.setup(d[0], self, Nav.POINTS[d[1][0]] + Vector3(0, 0.01, 0), d[2])
		add_child(n)
		suspects.append(n)
	for d in data.civilians:
		var n := Civilian.new()
		n.important = d[3]
		n.vip = d[4]
		n.setup(d[0], self, d[1] + Vector3(0, 0.01, 0), d[2])
		add_child(n)
		civilians.append(n)
	for d in data.get("evidence", []):
		var e := Evidence.new()
		e.mission = self
		e.clue = d[1]
		e.position = d[0]
		add_child(e)
		evidence.append(e)
	_extras = Node3D.new()
	add_child(_extras)
	if data.safe == Missions.HQ:
		var green := Build.mat(Color(0.2, 0.9, 0.4), 1, 0, 0.6)
		Build.mesh(_extras, Vector3(10, 0.01, 0.08), Vector3(0, 0.006, Missions.HQ.position.y), green)
		Build.text(_extras, "SAFE ZONE", Vector3(0, 2.4, 29.0), 0.004, Color(0.3, 1.0, 0.5)).rotation.y = PI
	progress.current = index
	reset()

func in_safe_zone(at: Vector3) -> bool:
	return (data.safe as Rect2).has_point(Vector2(at.x, at.z))

func found_count() -> int:
	return evidence.filter(func(e: Evidence): return e.found).size()

func evidence_found(e: Evidence) -> void:
	if state == State.READY:
		start()
	Sfx.play(self, "beep", e.global_position)
	_popup("EVIDENCE %d/%d\n%s" % [found_count(), evidence.size(), e.clue])

func objectives_met() -> bool:
	if found_count() < evidence.size() or rescued() < civilians.size():
		return false
	if data.has("target") and not suspects[data.target].is_secured():
		return false
	return not data.get("secure_all", false) or secured() == suspects.size()

## Witnesses lose composure while an active hostile has them in sight.
func _update_composure(delta: float) -> void:
	var threatened := false
	for c in civilians:
		if not c.vip or c.state == "safe":
			continue
		for s in suspects:
			if s.state in ["engage", "cover"] and s.global_position.distance_to(c.global_position) < 9.0 and s.clear_line(s.eye(), c.eye()):
				threatened = true
	composure = clampf(composure + (-8.0 if threatened else 3.0) * delta, 0.0, 100.0)
	if composure <= 0.0:
		_fail("WITNESS PANICKED")

func reset() -> void:
	state = State.READY
	time = 0.0
	alert = 0
	civilian_errors = 0
	condition.reset()
	composure = 100.0
	score = 0
	rank = ""
	for e in evidence:
		e.reset()
	for n in suspects + civilians:
		n.reset()
	for d in level.doors:
		d.reset()
	get_tree().call_group("bolt", "queue_free")
	weapon.refill()
	var best: String = "  BEST %s %d" % [progress.best[index][1], progress.best[index][0]] if progress.best.has(index) else ""
	board.text = "OP %d/%d: %s\n%s%s\n%s\nFree hand B/Y: \"Hands up!\"\nGrip a person to restrain or lead." % [index + 1, Missions.all().size(), data.name, data.type, best, data.brief]

func start() -> void:
	state = State.RUNNING
	Sfx.play(self, "beep", player.camera.global_position)

func secured() -> int:
	return suspects.filter(func(s: Suspect): return s.is_secured()).size()

func rescued() -> int:
	return civilians.filter(func(c: Civilian): return c.state == "safe").size()

func raise_alert(level_to: int, at: Vector3) -> void:
	_alert_t = 12.0
	if level_to <= alert:
		return
	alert = level_to
	if alert == 2:
		Sfx.play(self, "alert", at + Vector3(0, 2, 0))

func make_noise(at: Vector3, loud: float) -> void:
	get_tree().call_group("npc", "hear", at, loud)

func spawn_bolt(from: Vector3, dir: Vector3) -> void:
	var b := Bolt.new()
	b.mission = self
	b.dir = dir
	b.position = from
	add_child(b)

func shout() -> void:
	var head := player.camera.global_position
	Sfx.play(self, "voice", head)
	for s in suspects:
		var to := (s.eye() - weapon.global_position).normalized()
		var aimed := weapon.main_hand != null and to.angle_to(-weapon.global_basis.z) < 0.3
		s.challenge(aimed)
	for c in civilians:
		if c.state in ["cower", "call_help", "wait", "idle"] and c.sees(head, 3.5, 360.0):
			c.follow()

func civilian_stunned() -> void:
	civilian_errors += 1

func _on_hand_action(hand: Hand, action_name: String) -> void:
	if action_name == "by_button" and hand != weapon.main_hand:
		shout()

func _on_knocked_out() -> void:
	_fail("OFFICER DOWN")

func _fail(reason: String) -> void:
	if state == State.DONE or state == State.FAILED:
		return
	state = State.FAILED
	board.text = "%s\nTouch RESET to try again." % reason
	if auto_respawn:
		_popup("%s\nReturning to staging" % reason)
		get_tree().create_timer(3.0, false).timeout.connect(_respawn)
	else:
		_popup(reason)
	finished.emit(false, reason)

func _respawn() -> void:
	if state != State.FAILED or not auto_respawn:
		return
	player.global_position = Level.SPAWN
	reset()

func _popup(value: String) -> void:
	var f := -player.camera.global_basis.z
	f.y = 0
	var l := Build.text(self, value, Vector3.ZERO, 0.0014, Color(1, 0.9, 0.6))
	l.global_position = player.camera.global_position + f.normalized() * 1.2
	l.rotation.y = player.camera.global_basis.get_euler().y
	l.no_depth_test = true
	get_tree().create_timer(5.0).timeout.connect(l.queue_free)

## 1000 for success, up to 500 for speed, up to 300 for staying unhit, minus civilian mistakes.
func compute_score() -> int:
	var par: float = data.par
	var speed := int(500.0 * clampf((2.0 * par - time) / par, 0.0, 1.0))
	return maxi(0, 1000 + speed + maxi(0, 300 - condition.hits * 100) - civilian_errors * 300)

func rank_for(points: int) -> String:
	if points >= 1600 and civilian_errors == 0:
		return "S"
	return "A" if points >= 1350 else ("B" if points >= 1100 else "C")

func _complete() -> void:
	state = State.DONE
	alert = 0
	score = compute_score()
	rank = rank_for(score)
	var count := Missions.all().size()
	var fresh := progress.unlocked
	progress.record(index, score, rank, count)
	var tail := "Touch MISSIONS" if index + 1 < count else "ALL OPERATIONS COMPLETE"
	if progress.unlocked > fresh:
		tail = "New operation unlocked"
	board.text = "COMPLETE   RANK %s   %d pts\nTime %.0f s   Hits taken %d\nSecured %d/%d   Safe %d/%d\nCivilian mistakes %d\n%s" % [rank, score, time, condition.hits, secured(), suspects.size(), rescued(), civilians.size(), civilian_errors, tail]
	if auto_respawn:
		_popup(board.text)
	Sfx.play(self, "beep", player.camera.global_position)
	finished.emit(true, "")

func _physics_process(delta: float) -> void:
	var head := player.camera.global_position
	var entered := head.z < Level.ENTRY_Z and absf(head.x) < 6.0 and head.z > -12.0
	# District operations also start when leaving through the street gate.
	if state == State.READY and (entered or (index > 0 and head.z > 9.4)):
		start()
	elif state == State.RUNNING:
		time += delta
		_update_composure(delta)
		if state == State.RUNNING and objectives_met():
			_complete()
		elif state == State.RUNNING and data.has("limit") and time > data.limit:
			_fail("TIME UP")
	_alert_t -= delta
	if _alert_t <= 0.0 and alert > 0:
		alert -= 1
		_alert_t = 6.0
	# Running is audible nearby.
	_noise_t -= delta
	if _noise_t <= 0.0 and Vector2(player.velocity.x, player.velocity.z).length() > 1.8:
		_noise_t = 1.0
		make_noise(player.global_position, 3.5)
	var goals := "ALERT %s\nSUSPECTS %d/%d" % [ALERTS[alert], secured(), suspects.size()]
	if not civilians.is_empty():
		goals += "\nSAFE %d/%d" % [rescued(), civilians.size()]
	if not evidence.is_empty():
		goals += "\nEVIDENCE %d/%d" % [found_count(), evidence.size()]
	if civilians.any(func(c: Civilian): return c.vip):
		goals += "\nCOMPOSURE %d" % int(composure)
	if data.has("limit"):
		goals += "\nTIME LEFT %d" % maxi(0, int(data.limit - time))
	condition.wrist.text = "CONDITION %d\n%s" % [int(condition.value), goals]
	var touching := false
	var touching_missions := false
	for h in [player.left, player.right]:
		touching = touching or h.global_position.distance_to(button.global_position) < 0.12
		touching_missions = touching_missions or h.global_position.distance_to(missions_button.global_position) < 0.12
	if touching and not _was_touching:
		reset()
		Sfx.play(self, "beep", button.global_position)
	_was_touching = touching
	# Locked while an operation is running, so a stray hand cannot discard it.
	if touching_missions and not _was_missions and state != State.RUNNING:
		Sfx.play(self, "beep", missions_button.global_position)
		menu_requested.emit()
	_was_missions = touching_missions
