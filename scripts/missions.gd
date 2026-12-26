class_name Missions
extends RefCounted
## Mission data. A new operation is a new entry here, not new mission code.
## suspects: [look, route (Nav keys, first = spawn), yaw]   civilians: [look, position, yaw, important, vip]
## safe: Rect2 on the XZ plane. park: where rescued civilians gather. par: seconds for full time bonus.

const HOUSE := Rect2(-6, 5, 12, 100)
const HQ := Rect2(-5, 20, 10, 9.5)

static func all() -> Array[Dictionary]:
	return [
	{"name": "NIGHT RESCUE", "type": "RESCUE", "brief": "Secure 4 suspects. Escort 3 civilians\nbehind the green line.",
	"safe": HOUSE, "park": Vector3(-4.2, 0, 7.0), "par": 150.0, "secure_all": true,
	"suspects": [["suspect", ["a_w", "a_e"], PI], ["suspect_b", ["b_mid", "b_e", "b_w"], PI], ["suspect", ["c_mid", "c_back"], PI], ["suspect_b", ["c_w", "c_l"], PI]],
	"civilians": [["civilian", Vector3(4.9, 0, 2.8), 2.4, false, false], ["investigator", Vector3(-5.2, 0, -11.3), 3.9, true, false], ["worker", Vector3(5.2, 0, -11.3), 2.4, false, false]]},

	{"name": "SAFE PASSAGE", "type": "ESCORT", "brief": "Walk the witness from the noodle shop\n(west) into HQ. Keep hostiles away.",
	"safe": HQ, "park": Vector3(-3.0, 0, 27.0), "par": 120.0,
	"suspects": [["suspect", ["st_w", "al_s"], -PI / 2], ["suspect_b", ["road", "st_e"], PI / 2]],
	"civilians": [["investigator", Vector3(-14.5, 0, 22.6), 0.0, true, true]]},

	{"name": "COLD TRAIL", "type": "INVESTIGATION", "brief": "Grip 3 evidence cases: noodle shop,\nwest alley, HQ. Then restrain the\nONE suspect the clues describe.",
	"safe": HOUSE, "park": Vector3(-4.2, 0, 7.0), "par": 210.0, "target": 2,
	"suspects": [["suspect", ["al_n", "al_m"], PI], ["suspect", ["ln_m", "ln_e"], PI / 2], ["suspect_b", ["yd_m", "yd_s"], 0.0]],
	"civilians": [],
	"evidence": [[Vector3(-14.5, 1.15, 24.2), "Witness: the leader has GREY hair."], [Vector3(-8.4, 1.0, 1.0), "Torn patch: the leader wears BLUE kit."], [Vector3(3.5, 1.0, 26.0), "Camera log: seen near the DRONE YARD."]]},

	{"name": "SCATTERED", "type": "RESCUE", "brief": "Find 3 civilians across the district\nand bring them into HQ.\nSecure all 5 suspects.",
	"safe": HQ, "park": Vector3(-3.0, 0, 27.0), "par": 270.0, "limit": 480.0, "secure_all": true,
	"health": 3, "morale": 4, "aim": 1.05,
	"suspects": [["suspect", ["st_w", "al_s"], PI], ["suspect_b", ["al_m", "al_n"], PI], ["suspect", ["ln_m", "ln_e"], PI / 2], ["suspect_b", ["yd_m", "yd_s"], 0.0], ["suspect", ["road", "st_e"], PI / 2]],
	"civilians": [["civilian", Vector3(-14.5, 0, 22.6), 0.0, false, false], ["worker", Vector3(-8.4, 0, -13.8), PI, false, false], ["civilian", Vector3(7.4, 0, -3.0), 0.0, false, false]]},

	{"name": "LAST CONVOY", "type": "ESCORT", "brief": "Move 2 witnesses from the back rooms\nto HQ. Both must stay composed.",
	"safe": HQ, "park": Vector3(-3.0, 0, 27.0), "par": 240.0, "limit": 420.0,
	"health": 3, "morale": 5, "aim": 0.9,
	"suspects": [["suspect", ["a_w", "a_e"], PI], ["suspect_b", ["c_mid", "c_back"], PI], ["suspect", ["road", "st_w"], PI], ["suspect_b", ["st_e", "road"], PI], ["suspect", ["hq_w", "hq_back"], PI]],
	"civilians": [["investigator", Vector3(-5.2, 0, -11.3), 3.9, true, true], ["worker", Vector3(5.2, 0, -11.3), 2.4, false, true]]},
	]
