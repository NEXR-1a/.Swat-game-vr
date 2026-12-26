extends Node3D
## Boots OpenXR and assembles the training mission.

var level: Level
var player: Player
var weapon: Weapon
var mission: Mission
var menu: Menu

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var xr := XRServer.find_interface("OpenXR")
	if xr and xr.is_initialized():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.physics_ticks_per_second = 72
		get_viewport().use_xr = true
	level = Level.new()
	add_child(level)
	player = Player.new()
	player.position = Level.SPAWN
	add_child(player)
	weapon = Weapon.new()
	weapon.player = player
	add_child(weapon)
	mission = Mission.new()
	mission.setup(level, player, weapon)
	add_child(mission)
	menu = Menu.new()
	menu.setup(level, player, weapon, mission)
	add_child(menu)
	_add_wrist_pads()

func _add_wrist_pads() -> void:
	var pads := {"PAUSE": _pad_pause, "ORDER": _pad_order, "MODE": _pad_mode}
	for wearer: Hand in [player.left, player.right]:
		var i := 0
		for label: String in pads:
			var pad := WristPad.new(wearer, label, pads[label])
			pad.position = Vector3(0, 0.035, 0.1 + i * 0.05)
			wearer.add_child(pad)
			i += 1

func _pad_pause(_h: Hand) -> void:
	menu.pause_game()

func _pad_order(h: Hand) -> void:
	h.action.emit(h, "by_button")

func _pad_mode(_h: Hand) -> void:
	weapon.toggle_mode()
