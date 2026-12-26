class_name Civilian
extends NPC
## idle > call_help / cower > follow <> wait > safe. "dazed" if stunned by mistake.

var important := false
var vip := false
var _sense := 0.0
var _repath := 0.0
var _met := false

func reset() -> void:
	super()
	_met = false
	set_state("idle")
	rig.pose = "idle"

func think(delta: float) -> void:
	var player := mission.player
	_sense -= delta
	rig.look_at_point(player.camera.global_position if state in ["call_help", "cower", "follow"] else Vector3.INF)
	match state:
		"idle":
			rig.pose = "idle"
			if _sense <= 0.0:
				_sense = 0.25
				if sees(player.camera.global_position, 7.0, 240.0):
					_met = true
					set_state("call_help")
					say("Help! Over here!")
		"call_help":
			rig.pose = "wave"
			face(player.camera.global_position, delta)
			if state_time > 3.0:
				set_state("cower")
		"cower":
			rig.pose = "cower"
			rig.speed = 0.0
			if _sense <= 0.0:
				_sense = 3.5
				if sees(player.camera.global_position, 6.0, 300.0):
					say("Please, help me!" if _met else "Is someone there?")
					_met = true
		"follow":
			var target := Vector3(player.camera.global_position.x, home.y, player.camera.global_position.z)
			var gap := global_position.distance_to(target)
			_repath -= delta
			if gap > 1.4:
				rig.pose = "idle"
				if _repath <= 0.0:
					_repath = 0.5
					go_to(target)
				follow_path(2.0 if gap > 3.0 else 1.4, delta)
			else:
				path.clear()
				rig.speed = 0.0
				face(target, delta)
			if mission.in_safe_zone(global_position):
				set_state("safe")
				say("Thank you!")
				go_to(mission.data.park + Vector3(mission.rescued() * 1.1, home.y, 0))
		"wait":
			rig.pose = "crouch"
			rig.speed = 0.0
		"safe":
			rig.pose = "idle"
			if follow_path(1.2, delta):
				face(player.camera.global_position, delta, 2.0)
		"dazed":
			rig.pose = "down"
			rig.speed = 0.0
			if state_time > 5.0:
				set_state("cower")

func hear(at: Vector3, loud: float) -> void:
	if state in ["idle", "call_help"] and global_position.distance_to(at) < loud * 0.7:
		set_state("cower")
		say("Aah!")

func can_interact() -> bool:
	return state in ["idle", "call_help", "cower", "follow", "wait"]

func interact() -> void:
	if state == "follow":
		set_state("wait")
		say("I'll stay here.")
	else:
		follow()

func follow() -> void:
	if not can_interact() or state == "follow":
		return
	set_state("follow")
	_repath = 0.0
	say("Don't leave me!" if not important else "I have the files. Lead on.")

func stun_hit(_zone: String) -> bool:
	if state in ["safe", "dazed"]:
		return false
	mission.civilian_stunned()
	path.clear()
	rig.flinch()
	rig.clear_look()
	set_state("dazed")
	say("Hey...!")
	return false
