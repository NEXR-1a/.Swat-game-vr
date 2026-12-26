class_name Nav
extends RefCounted
## Hand-placed waypoint graph. Cheap on Quest and predictable.

const POINTS := {
	"safe": Vector3(0, 0, 6.5), "out": Vector3(0, 0, 5.0), "in": Vector3(0, 0, 2.2), "a_mid": Vector3(0, 0, 0.8),
	"a_w": Vector3(-3.5, 0, 2.0), "a_e": Vector3(3.5, 0, 0.8), "a_bd": Vector3(-3, 0, -2), "a_cd": Vector3(3, 0, -2),
	"b_in": Vector3(-3, 0, -4.2), "b_mid": Vector3(-2, 0, -6), "b_w": Vector3(-4.5, 0, -6), "b_back": Vector3(-4.5, 0, -10.5), "b_e": Vector3(-1.2, 0, -10),
	"c_in": Vector3(3, 0, -4.2), "c_mid": Vector3(4, 0, -6), "c_l": Vector3(1.2, 0, -5.2), "c_w": Vector3(1.2, 0, -8.4), "c_back": Vector3(3.8, 0, -10.5),
	"gate_in": Vector3(0, 0, 8.0), "gate_out": Vector3(0, 0, 10.4), "road": Vector3(0, 0, 14), "hq_door": Vector3(0, 0, 18.3),
	"hq_in": Vector3(0, 0, 21), "hq_w": Vector3(-3.5, 0, 25), "hq_e": Vector3(3.5, 0, 25), "hq_back": Vector3(0, 0, 28.5),
	"st_w": Vector3(-8.6, 0, 14), "st_shop": Vector3(-14.5, 0, 17.5), "shop": Vector3(-14.5, 0, 21.8), "st_e": Vector3(8.6, 0, 14),
	"al_s": Vector3(-8.4, 0, 8.5), "al_m": Vector3(-8.4, 0, -3.2), "al_n": Vector3(-8.4, 0, -13.8),
	"ln_m": Vector3(0, 0, -13.8), "ln_e": Vector3(8.4, 0, -13.8), "yd_m": Vector3(7.4, 0, -3), "yd_s": Vector3(8.4, 0, 8.5),
}
const EDGES := [
	["safe", "out"], ["out", "in"], ["in", "a_mid"], ["in", "a_w"], ["in", "a_e"], ["a_mid", "a_w"], ["a_mid", "a_e"],
	["a_mid", "a_bd"], ["a_mid", "a_cd"], ["a_w", "a_bd"], ["a_e", "a_cd"],
	["a_bd", "b_in"], ["b_in", "b_mid"], ["b_in", "b_w"], ["b_mid", "b_w"], ["b_w", "b_back"], ["b_mid", "b_e"], ["b_back", "b_e"],
	["a_cd", "c_in"], ["c_in", "c_mid"], ["c_in", "c_l"], ["c_l", "c_w"], ["c_mid", "c_back"], ["c_w", "c_back"],
	["safe", "gate_in"], ["gate_in", "gate_out"], ["gate_out", "road"], ["road", "hq_door"], ["hq_door", "hq_in"],
	["hq_in", "hq_w"], ["hq_in", "hq_e"], ["hq_w", "hq_back"], ["hq_e", "hq_back"],
	["road", "st_w"], ["st_w", "st_shop"], ["st_shop", "shop"], ["road", "st_e"],
	["st_w", "al_s"], ["al_s", "al_m"], ["al_m", "al_n"], ["al_n", "ln_m"], ["ln_m", "ln_e"], ["ln_e", "yd_m"], ["yd_m", "yd_s"], ["yd_s", "st_e"],
]
const COVER := [Vector3(-2.0, 0, -0.35), Vector3(5.2, 0, -2.6), Vector3(-3.2, 0, -9.85), Vector3(2.6, 0, -7.55)]

var astar := AStar3D.new()
var ids := {}

func _init() -> void:
	for key in POINTS:
		ids[key] = ids.size()
		astar.add_point(ids[key], POINTS[key])
	for e in EDGES:
		astar.connect_points(ids[e[0]], ids[e[1]])

## Path from a to b. `clear` is a Callable(from, to) -> bool used to pick entry and exit points.
func path(a: Vector3, b: Vector3, clear: Callable) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if clear.call(a, b):
		out.append(b)
		return out
	for p in astar.get_point_path(_nearest(a, clear), _nearest(b, clear)):
		out.append(p)
	out.append(b)
	# Never walk back to a waypoint when the one after it is already reachable.
	while out.size() > 1 and clear.call(a, out[1]):
		out.remove_at(0)
	return out

func _nearest(p: Vector3, clear: Callable) -> int:
	var best := -1
	var best_d := INF
	for key in POINTS:
		var d: float = p.distance_to(POINTS[key]) + (0.0 if clear.call(p, POINTS[key]) else 100.0)
		if d < best_d:
			best = ids[key]
			best_d = d
	return best
