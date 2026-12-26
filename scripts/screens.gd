class_name Screens
extends RefCounted
## Builds each menu page as real Controls. Every Button is registered in menu.buttons by id.

const SIZE := Vector2(1280, 800)
const CYAN := Color(0.3, 0.85, 1.0)
const WHITE := Color(0.92, 0.96, 1.0)
const DIM := Color(0.55, 0.66, 0.78)
const GOLD := Color(1.0, 0.82, 0.4)
const RED := Color(1.0, 0.42, 0.35)
const GREEN := Color(0.4, 1.0, 0.65)

static func box(fill: Color, edge: Color, width := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(10)
	return s

static func text(parent: Control, value: String, rect: Rect2, size: int, color := WHITE, centre := true, spacing := 0) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", maxi(size, 23))  # legibility floor in the headset
	l.add_theme_color_override("font_color", color)
	if spacing:
		var f := FontVariation.new()
		f.base_font = ThemeDB.fallback_font
		f.spacing_glyph = spacing
		l.add_theme_font_override("font", f)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centre else HORIZONTAL_ALIGNMENT_LEFT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	l.position = rect.position
	l.size = rect.size
	return l

static func button(menu: Menu, root: Control, id: String, value: String, rect: Rect2, action: Callable, primary := false, size := 34) -> Button:
	var b := Button.new()
	b.text = value
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.4, 0.45, 0.52))
	var normal := box(Color(0.07, 0.27, 0.42, 0.95) if primary else Color(0.04, 0.09, 0.15, 0.92), CYAN if primary else Color(0.18, 0.42, 0.6))
	b.set_meta("normal", normal)
	b.set_meta("hover", box(Color(0.1, 0.42, 0.62), WHITE, 4))
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("disabled", box(Color(0.04, 0.05, 0.07, 0.9), Color(0.14, 0.17, 0.22)))
	root.add_child(b)
	b.position = rect.position
	b.size = rect.size
	b.pivot_offset = rect.size / 2
	b.pressed.connect(action)
	menu.buttons[id] = b
	return b

static func header(root: Control, title: String, sub: String, color := CYAN) -> void:
	text(root, title, Rect2(40, 34, 1200, 70), 52, WHITE, true, 6)
	text(root, sub, Rect2(40, 104, 1200, 36), 24, color, true, 3)
	var line := ColorRect.new()
	line.color = Color(color, 0.7)
	root.add_child(line)
	line.position = Vector2(340, 148)
	line.size = Vector2(600, 2)

static func intro(menu: Menu, root: Control) -> void:
	var e := Emblem.new()
	root.add_child(e)
	e.position = Vector2(640, 250)
	var title := text(root, "NE3OB", Rect2(40, 390, 1200, 150), 128, WHITE, true, 22)
	var sub := text(root, "TACTICAL RESPONSE", Rect2(40, 535, 1200, 60), 40, CYAN, true, 14)
	var boot := text(root, "SECURE UPLINK  •  DISTRICT FEED  •  OFFICER PROFILE", Rect2(40, 625, 1200, 30), 20, DIM)
	var bar := ColorRect.new()
	bar.color = CYAN
	root.add_child(bar)
	bar.position = Vector2(340, 668)
	bar.size = Vector2(0, 5)
	var hint := text(root, "PINCH TO CONTINUE" if menu.player.right.bare else "PULL TRIGGER TO CONTINUE", Rect2(40, 710, 1200, 40), 26, WHITE, true, 4)
	for c: Control in [title, sub, boot, hint]:
		c.modulate.a = 0.0
	var t := root.create_tween()
	t.tween_property(title, "modulate:a", 1.0, 0.9).set_delay(0.5)
	t.tween_property(sub, "modulate:a", 1.0, 0.6)
	t.tween_property(boot, "modulate:a", 1.0, 0.3)
	t.tween_property(bar, "size:x", 600.0, 1.6).set_trans(Tween.TRANS_SINE)
	t.tween_property(hint, "modulate:a", 1.0, 0.4)

static func main_menu(menu: Menu, root: Control) -> void:
	var e := Emblem.new()
	e.scale = Vector2(0.55, 0.55)
	root.add_child(e)
	e.position = Vector2(315, 250)
	text(root, "NE3OB", Rect2(60, 360, 510, 110), 92, WHITE, true, 14)
	text(root, "TACTICAL RESPONSE", Rect2(60, 475, 510, 40), 28, CYAN, true, 7)
	var p := menu.mission.progress
	text(root, "CLEARANCE  %d / %d OPERATIONS" % [p.unlocked, Missions.all().size()], Rect2(60, 700, 510, 34), 22, DIM)
	text(root, "RESPONSE HEADQUARTERS", Rect2(680, 90, 520, 34), 22, DIM, true, 6)
	button(menu, root, "play", "PLAY", Rect2(690, 180, 500, 160), menu.open.bind("missions"), true, 60)
	button(menu, root, "settings", "SETTINGS", Rect2(690, 390, 500, 110), menu.open_settings.bind("main"), false, 40)
	button(menu, root, "intro", "REPLAY INTRO", Rect2(690, 540, 500, 90), menu.open.bind("intro"), false, 30)

static func missions(menu: Menu, root: Control) -> void:
	header(root, "SELECT OPERATION", "COMPLETE AN OPERATION TO UNLOCK THE NEXT")
	var list := Missions.all()
	var p := menu.mission.progress
	for i in list.size():
		var d: Dictionary = list[i]
		var open: bool = i < p.unlocked
		var x := 30.0 + i * 246.0
		var b := button(menu, root, "op%d" % i, "", Rect2(x, 180, 236, 500), menu.brief.bind(i), false)
		b.disabled = not open
		text(b, "OP %02d" % (i + 1), Rect2(12, 18, 212, 30), 22, CYAN if open else DIM)
		text(b, d.name, Rect2(12, 60, 212, 80), 30, WHITE if open else DIM)
		text(b, d.type, Rect2(12, 150, 212, 28), 18, GOLD if open else DIM, true, 2)
		text(b, str(d.brief).replace("\n", " "), Rect2(18, 196, 200, 210), 20, DIM)
		var status := "LOCKED"
		var tint := RED
		if p.best.has(i):
			status = "COMPLETE  %s\n%d pts" % [p.best[i][1], p.best[i][0]]
			tint = GREEN
		elif open:
			status = "AVAILABLE"
			tint = CYAN
		text(b, status, Rect2(12, 420, 212, 66), 22, tint)
		for c: Control in b.get_children():
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button(menu, root, "back", "BACK", Rect2(490, 705, 300, 70), menu.open.bind("main"))

static func briefing(menu: Menu, root: Control) -> void:
	var i := menu.selected
	var d: Dictionary = Missions.all()[i]
	header(root, d.name, "OPERATION %02d  •  %s  •  BRIEFING" % [i + 1, d.type])
	text(root, "SITUATION", Rect2(100, 190, 520, 30), 22, CYAN, false, 3)
	text(root, str(d.brief).replace("\n", " "), Rect2(100, 235, 520, 260), 32, WHITE, false)
	var goals: Array[String] = []
	if d.get("secure_all", false):
		goals.append("Secure all %d suspects" % d.suspects.size())
	if d.has("target"):
		goals.append("Restrain the one suspect the clues describe")
	if d.has("evidence"):
		goals.append("Scan %d evidence cases" % d.evidence.size())
	if not d.civilians.is_empty():
		goals.append("Bring %d to the safe zone" % d.civilians.size())
	text(root, "OBJECTIVES", Rect2(700, 190, 480, 30), 22, CYAN, false, 3)
	text(root, "• " + "\n• ".join(goals), Rect2(700, 235, 480, 200), 28, WHITE, false)
	var facts := "Hostiles: %d\nPar time: %d s" % [d.suspects.size(), int(d.par)]
	if d.has("limit"):
		facts += "\nTime limit: %d s" % int(d.limit)
	var best: Dictionary = menu.mission.progress.best
	if best.has(i):
		facts += "\nBest: %s  %d pts" % [best[i][1], best[i][0]]
	text(root, facts, Rect2(700, 455, 480, 160), 26, DIM, false)
	text(root, "Wrist ORDER / PAUSE   •   Pinch: restrain or lead   •   Fist: hold tool   •   Pinch-drag: move" if menu.player.right.bare else "Free hand B/Y: \"Hands up!\"   •   Grip to restrain or lead   •   Left Menu: pause", Rect2(60, 625, 1160, 34), 22, DIM)
	button(menu, root, "back", "BACK", Rect2(100, 685, 320, 85), menu.open.bind("missions"))
	button(menu, root, "deploy", "DEPLOY", Rect2(700, 685, 480, 85), menu.deploy.bind(i), true, 42)

static func pause(menu: Menu, root: Control) -> void:
	header(root, "PAUSED", menu.mission.data.name)
	button(menu, root, "resume", "RESUME", Rect2(390, 200, 500, 110), menu.resume, true, 44)
	button(menu, root, "restart", "RESTART", Rect2(390, 340, 500, 100), menu.deploy.bind(menu.mission.index))
	button(menu, root, "settings", "SETTINGS", Rect2(390, 470, 500, 100), menu.open_settings.bind("pause"))
	button(menu, root, "menu", "MAIN MENU", Rect2(390, 600, 500, 100), menu.open.bind("main"))

static func settings(menu: Menu, root: Control) -> void:
	header(root, "SETTINGS", "SAVED AUTOMATICALLY")
	var groups := [["COMFORT", ["turn", "snap" if menu.settings.value("turn") != "smooth" else "smooth", "speed", "vignette"]],
		["AUDIO", ["master", "effects", "ambience", "interface"]], ["GRAPHICS", ["msaa", "foveation", "refresh", "fog"]]]
	for g in groups.size():
		var x := 40.0 + g * 405.0
		text(root, groups[g][0], Rect2(x, 165, 390, 34), 26, CYAN, true, 5)
		for r in 4:
			var k: String = groups[g][1][r]
			var y := 210.0 + r * 117.0
			text(root, Settings.OPTIONS[k][0], Rect2(x, y, 390, 28), 20, DIM)
			button(menu, root, k + "-", "<", Rect2(x, y + 32, 80, 68), menu.change.bind(k, -1))
			text(root, menu.settings.label(k), Rect2(x + 90, y + 46, 210, 40), 28)
			button(menu, root, k + "+", ">", Rect2(x + 310, y + 32, 80, 68), menu.change.bind(k, 1))
	button(menu, root, "back", "BACK", Rect2(490, 705, 300, 75), menu.close_settings)

static func results(menu: Menu, root: Control) -> void:
	var m := menu.mission
	var won: bool = menu.outcome.success
	header(root, "MISSION COMPLETE" if won else "MISSION FAILED", m.data.name if won else menu.outcome.reason, GREEN if won else RED)
	var rows := [["TIME", "%d s" % int(m.time)], ["HITS TAKEN", str(m.condition.hits)],
		["SUSPECTS SECURED", "%d / %d" % [m.secured(), m.suspects.size()]], ["CIVILIANS SAFE", "%d / %d" % [m.rescued(), m.civilians.size()]],
		["EVIDENCE", "%d / %d" % [m.found_count(), m.evidence.size()]], ["CIVILIAN MISTAKES", str(m.civilian_errors)]]
	for i in rows.size():
		var y := 200.0 + i * 62.0
		text(root, rows[i][0], Rect2(120, y, 360, 40), 26, DIM, false)
		text(root, rows[i][1], Rect2(480, y, 180, 40), 30, WHITE, false)
	text(root, "RANK", Rect2(780, 180, 380, 34), 24, DIM, true, 8)
	var rank := text(root, m.rank if won else "—", Rect2(780, 205, 380, 220), 180, GOLD if won else RED)
	var score := text(root, "0 pts", Rect2(780, 440, 380, 60), 46)
	var t := root.create_tween()
	rank.modulate.a = 0.0
	t.tween_property(rank, "modulate:a", 1.0, 0.5).set_delay(0.3)
	t.parallel().tween_method(func(v: float): score.text = "%d pts" % int(v), 0.0, float(m.score if won else 0), 1.2)
	if won:
		var best: Array = m.progress.best[m.index]
		var note := "BEST  %s  %d pts" % [best[1], best[0]]
		if menu.outcome.unlocked:
			note = "NEW OPERATION UNLOCKED   •   " + note
		text(root, note, Rect2(60, 590, 1160, 40), 26, GOLD)
	var next: bool = won and m.index + 1 < Missions.all().size()
	button(menu, root, "menu", "MAIN MENU", Rect2(70, 670, 340, 95), menu.open.bind("main"))
	button(menu, root, "restart", "REPLAY" if won else "RETRY", Rect2(470, 670, 340, 95), menu.deploy.bind(m.index), not next)
	if next:
		button(menu, root, "next", "NEXT MISSION", Rect2(870, 670, 340, 95), menu.brief.bind(m.index + 1), true)

## Animated holographic insignia.
class Emblem extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var grow := clampf(t / 0.9, 0.0, 1.0)
		for k in 3:
			var r := (80.0 + k * 24.0) * grow
			var a := t * (0.5 + k * 0.3) * (1 if k % 2 == 0 else -1)
			for s in 3:
				draw_arc(Vector2.ZERO, r, a + s * TAU / 3, a + s * TAU / 3 + 1.3, 24, Color(0.3, 0.85, 1.0, 0.9 - k * 0.25), 4.0, true)
		var hex := PackedVector2Array()
		for i in 7:
			hex.append(Vector2.from_angle(TAU * i / 6.0 - PI / 2) * 60.0 * grow)
		draw_polyline(hex, Color(0.85, 0.96, 1.0), 5.0, true)
		draw_polyline(PackedVector2Array([Vector2(-24, 24) * grow, Vector2(-24, -24) * grow, Vector2(24, 24) * grow, Vector2(24, -24) * grow]), Color(0.3, 0.85, 1.0), 9.0, true)
