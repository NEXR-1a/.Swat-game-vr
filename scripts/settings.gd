class_name Settings
extends RefCounted
## Player options: stepped choices, saved on the device and applied live.

static var file := "user://settings.cfg"

## key: [label, choices, choice names, default index]
const OPTIONS := {
	"turn": ["TURNING", ["snap", "smooth", "off"], ["SNAP", "SMOOTH", "OFF"], 0],
	"snap": ["SNAP ANGLE", [30, 45, 60], ["30°", "45°", "60°"], 0],
	"smooth": ["SMOOTH SPEED", [60, 90, 120], ["60°/s", "90°/s", "120°/s"], 1],
	"speed": ["MOVE SPEED", [1.6, 2.2, 2.8], ["CALM", "NORMAL", "FAST"], 1],
	"vignette": ["VIGNETTE", [0.0, 0.6, 1.0], ["OFF", "LIGHT", "STRONG"], 1],
	"master": ["MASTER", [0, 20, 40, 60, 80, 100], ["0", "20", "40", "60", "80", "100"], 5],
	"effects": ["EFFECTS", [0, 20, 40, 60, 80, 100], ["0", "20", "40", "60", "80", "100"], 5],
	"ambience": ["AMBIENCE", [0, 20, 40, 60, 80, 100], ["0", "20", "40", "60", "80", "100"], 4],
	"interface": ["INTERFACE", [0, 20, 40, 60, 80, 100], ["0", "20", "40", "60", "80", "100"], 4],
	"msaa": ["ANTI-ALIASING", [0, 1, 2], ["OFF", "2X", "4X"], 1],
	"foveation": ["FOVEATION", [0, 1, 2, 3], ["OFF", "LOW", "MEDIUM", "HIGH"], 2],
	"refresh": ["REFRESH RATE", [72, 90], ["72 Hz", "90 Hz"], 0],
	"fog": ["FOG", [true, false], ["ON", "OFF"], 0],
}
const BUSES := {"effects": "SFX", "ambience": "Ambience", "interface": "UI"}

var picks := {}  # key -> choice index

func _init() -> void:
	for k in OPTIONS:
		picks[k] = OPTIONS[k][3]

static func ensure_buses() -> void:
	for n: String in BUSES.values():
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, n)

func value(k: String) -> Variant:
	return OPTIONS[k][1][picks[k]]

func label(k: String) -> String:
	return OPTIONS[k][2][picks[k]]

func step(k: String, by: int) -> void:
	var n: int = OPTIONS[k][1].size()
	# Volumes stop at the ends; everything else cycles.
	picks[k] = clampi(picks[k] + by, 0, n - 1) if k in ["master", "effects", "ambience", "interface"] else posmod(picks[k] + by, n)
	save()

func load_data() -> void:
	var c := ConfigFile.new()
	if c.load(file) != OK:
		return
	for k in OPTIONS:
		picks[k] = clampi(int(c.get_value("s", k, picks[k])), 0, OPTIONS[k][1].size() - 1)

func save() -> void:
	var c := ConfigFile.new()
	for k in picks:
		c.set_value("s", k, picks[k])
	c.save(file)

func apply(player: Player, level: Level) -> void:
	player.turn_mode = value("turn")
	player.snap_angle = deg_to_rad(value("snap"))
	player.smooth_turn = deg_to_rad(value("smooth"))
	player.speed = value("speed")
	ensure_buses()
	_volume(0, value("master"))
	for k in BUSES:
		_volume(AudioServer.get_bus_index(BUSES[k]), value(k))
	player.get_viewport().msaa_3d = value("msaa")
	for n in level.get_children():
		if n is WorldEnvironment:
			n.environment.fog_enabled = value("fog")
	var xr := XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr and xr.is_initialized():
		xr.foveation_level = value("foveation")
		if float(value("refresh")) in xr.get_available_display_refresh_rates().map(func(r): return float(r)):
			xr.display_refresh_rate = value("refresh")
			Engine.physics_ticks_per_second = value("refresh")

func _volume(bus: int, percent: int) -> void:
	AudioServer.set_bus_mute(bus, percent == 0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(percent, 1) / 100.0))
