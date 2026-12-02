class_name R61Snow
extends RefCounted
## Run 61 D (GG 1 Dec 08:05, N20: "snow ... a little too big should be slightly cut and prioritize better enemy placement"; WORLD > R61 SNOW,
## OFF = today's Snow exactly). docs/goal61/SNOW_CUT.md (the lead's word 08:59: the default, three cuts WHOLE, each at a piece's edge, so no x is re-mapped):
##   the Frozen Falls' shaft whole (the trail's door leads to the ridge), the trail's last two screens (s2_j, s2_j2: from x 14080), the ridge's exam yard
##   (s5_n: from x 9600). A piece's room_w, its exit, the camera and the far wall follow its chunk list, so dropping the last chunks moves them all.
## Only the shaped layouts (R38 SNOW WHOLE, the default): the x's belong to them.

const CUT_FROM: Dictionary = {"trail": 14080.0, "ridge": 9600.0}  ## piece id -> the x where it now ends (its chunks from here are dropped)
const SKIP: Dictionary = {"res://rooms/snow/falls.tscn": "res://rooms/snow/ridge.tscn"}  ## a door to a cut piece leads past it
## The bot's route where it expected a landing the jump does not make (the walk's ASSISTs): piece -> [[op, x, tx, key, value]]. Run 61 D (N20 item 5):
## the ravine of s1_d: the double jump from 1928 lands ON the plank at (2125, 43), a floor a person stands on and walks off; the step waited for
## y 100 and failed five times (the walk's ASSIST ri=38 every build, row ON and OFF; tools/r61d/snow_meter.tscn --x=1700 --y=100 reads it).
## The lip of s2_f / s2_g (the walk's ASSIST ri=114 every build): the hop onto the hump from 9456 lands on the zig-zag climb's own second ledge
## (9515, -140), the ledge the route reaches two steps later; the hop down, the walk back and the first two zig-zag jumps (ROUTE_DROP) are then behind
## him, and the route goes on up the climb from there (9515 -> (9593, -190) -> (9686, -240)), as a person does.
const ROUTE_FIX: Dictionary = {"trail": [["jump", 1928.0, 2128.0, "ty", 43.0], ["jump", 9456.0, 9516.0, "ty", -140.0], ["jump", 9456.0, 9516.0, "tx", 9515.0]]}
const ROUTE_DROP: Dictionary = {"trail": [["walk", 9518.0], ["drop", 9542.0], ["walk", 9500.0], ["jump", 9520.0], ["jump", 9593.0, 9515.0]]}  ## [op, x(, tx)]

static var on_override: int = -1  ## tests: 0 / 1 pins the answer; -1 reads the row


static func on() -> bool:
	if on_override >= 0:
		return on_override == 1
	return R61Scope.snow()


## The layout `rd` (a piece's data file, parsed) with the cuts applied: a copy; `rd` itself is untouched. OFF, or a layout the cuts do not know: `rd`.
static func trim(rd: Dictionary) -> Dictionary:
	if not on():
		return rd
	var id: String = String(rd.get("id", ""))
	var chunks: Array = rd.get("chunks", []) as Array
	if chunks.is_empty() or not String((chunks[0] as Dictionary).get("id", "")).contains("_r38_"):
		return rd
	var out: Dictionary = rd.duplicate(true)
	for fx: Variant in (ROUTE_FIX.get(id, []) as Array):
		var f: Array = fx as Array
		for st: Variant in (out.get("route", []) as Array):
			var d: Dictionary = st as Dictionary
			if String(d.get("op", "")) == String(f[0]) and float(d.get("x", -1.0)) == float(f[1]) and float(d.get("tx", -1.0)) == float(f[2]):
				d[String(f[3])] = f[4]
	var drops: Array = ROUTE_DROP.get(id, []) as Array
	if not drops.is_empty():
		var kept_route: Array = []
		for st: Variant in (out.get("route", []) as Array):
			var d: Dictionary = st as Dictionary
			var gone: bool = false
			for dv: Variant in drops:
				var dr: Array = dv as Array
				if String(d.get("op", "")) == String(dr[0]) and float(d.get("x", -1.0)) == float(dr[1]) and (dr.size() < 3 or float(d.get("tx", -1.0)) == float(dr[2])):
					gone = true
			if not gone:
				kept_route.append(st)
		out["route"] = kept_route
	var nx: String = String(out.get("next", ""))
	if SKIP.has(nx):
		out["next"] = SKIP[nx]
	if CUT_FROM.has(id):
		var cut: float = float(CUT_FROM[id])
		var kept: Array = []
		for c: Variant in chunks:
			if float((c as Dictionary).get("x0", 0.0)) < cut:
				kept.append((c as Dictionary).duplicate(true))
		out["chunks"] = kept
		var route: Array = []
		for s: Variant in (out.get("route", []) as Array):
			if not (s is Dictionary) or float((s as Dictionary).get("x", 0.0)) < cut - 24.0:
				route.append(s)
		route.append({"op": "walk", "x": cut - 8.0})  # the bot's last step is the new door (the walk and the meter end where the piece ends)
		out["route"] = route
		var cps: Array = []
		for c: Variant in (out.get("checkpoints", []) as Array):
			if not (c is Dictionary) or float((c as Dictionary).get("x", 0.0)) < cut:
				cps.append(c)
		out["checkpoints"] = cps
		out["r61_cut_from"] = cut
	return out


## The piece a door names, after the cuts (the Snow's joins and JUMP TO's next-piece lookups).
static func door(next: String) -> String:
	if on() and SKIP.has(next):
		return String(SKIP[next])
	return next
