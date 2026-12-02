class_name R63Snow
extends RefCounted
## Run 63 W (W3, WORLD > R63 SNOW; GG 1 Dec ~22:00: "snow area is way too big some littl epieces of it need to be cut and removes and sticke
## dtogether to make it a littyle shorter by 30ish percent or more"). docs/goal63/W3_SNOW_CUT.md is the contract. Laid on Run 61's cut
## (R61Snow.trim) and only on the shaped layouts. Every cut is a whole run of chunks at a piece's EDGE, so no x is re-mapped and nothing floats:
##   START cuts: the trail begins at s2_a (x 5760: the Fir Line, s1, never built), the ridge at s5_a (x 1280: the Waystation, s4, never built).
##     The piece's start point moves to the first kept beat's own arrival, its left wall and the camera's left limit stand at the cut, the route,
##     the checkpoints and the lights before it go; an entry (a checkpoint, a JUMP TO, a CONTINUE) inside the cut lands at the new start.
##   END cut: the ridge ends at s5_j's edge (x 7680, the mountain's mouth: s5_k, s5_l, s5_m never built); room_w, the exit, the camera and the far
##     wall follow the chunk list (Run 61's mechanism).
## OFF = Run 61's cut Snow exactly.

const START_FROM: Dictionary = {"trail": 5760.0, "ridge": 1280.0}  ## piece -> the x its kept part starts at (chunks before it are dropped)
const START_AT: Dictionary = {"trail": Vector2(5800.0, -40.0), "ridge": Vector2(1320.0, 320.0)}  ## the first kept beat's arrival (its checkpoint's ground)
const END_AT: Dictionary = {"ridge": 7680.0}  ## piece -> the x it now ends at

static var on_override: int = -1  ## tests and tools: 0 / 1 pins the answer; -1 reads the row


static func on() -> bool:
	if on_override >= 0:
		return on_override == 1
	return R63Scope.snow()


## The layout `rd` (already through R61Snow.trim) with the R63 cuts: a copy; `rd` itself is untouched. OFF, or an unshaped layout: `rd`.
static func trim(rd: Dictionary) -> Dictionary:
	if not on():
		return rd
	var id: String = String(rd.get("id", ""))
	var chunks: Array = rd.get("chunks", []) as Array
	if chunks.is_empty() or not String((chunks[0] as Dictionary).get("id", "")).contains("_r38_"):
		return rd
	if not START_FROM.has(id) and not END_AT.has(id):
		return rd
	var out: Dictionary = rd.duplicate(true)
	var lo: float = float(START_FROM.get(id, -1.0e9))
	var hi: float = float(END_AT.get(id, 1.0e9))
	var kept: Array = []
	for c: Variant in out.get("chunks", []) as Array:
		var cd: Dictionary = c as Dictionary
		if float(cd.get("x0", 0.0)) >= lo and float(cd.get("x0", 0.0)) < hi:
			kept.append(cd)
	out["chunks"] = kept
	var route: Array = []
	for s: Variant in out.get("route", []) as Array:
		if not (s is Dictionary):
			route.append(s)
			continue
		var x: float = float((s as Dictionary).get("x", 0.0))
		if x >= lo and x < hi - 24.0:
			route.append(s)
	if END_AT.has(id):
		route.append({"op": "walk", "x": hi - 8.0})  # the bot's last step is the new door
	# the bot's crossing of s5_d's cracking span (thin ice 3650-4010 over the Ichor: 40 ticks of standing or walking on it cracks it): with the
	# ridge starting at s5_a the walk bot WALKED the span and broke through (ASSIST ri=27 at x 3947, 2 of 2 walks; OFF 0 of 1, by its speed);
	# the span's own design ("run the plates, double jump and dash over the Ichor") is what a person does: the bot now does it too
	for k: int in route.size():
		var st: Variant = route[k]
		if st is Dictionary and String((st as Dictionary).get("op", "")) == "walk" and float((st as Dictionary).get("x", 0.0)) == 4076.0 and id == "ridge":
			route[k] = {"op": "jump", "x": 3700.0, "tx": 4076.0, "ty": 130.0, "dj": 1.0, "dash": 1.0, "crossing": 1.0}
	out["route"] = route
	var cps: Array = []
	for c: Variant in out.get("checkpoints", []) as Array:
		var x: float = float((c as Dictionary).get("x", 0.0)) if c is Dictionary else 0.0
		if x >= lo and x < hi:
			cps.append(c)
	out["checkpoints"] = cps
	if START_FROM.has(id):
		var at: Vector2 = START_AT[id] as Vector2
		out["start_x"] = at.x
		out["start_y"] = at.y
		out["r63_start_from"] = lo
		var lights: Array = []
		for l: Variant in out.get("lights", []) as Array:
			if not (l is Dictionary) or float((l as Dictionary).get("x", 0.0)) >= lo - 64.0:
				lights.append(l)
		out["lights"] = lights
	if END_AT.has(id):
		out["r63_end_at"] = hi
	return out


## The left end of a piece's kept part (0 when nothing was cut at its start).
static func start_of(rd: Dictionary) -> float:
	return float(rd.get("r63_start_from", 0.0))


## An entry point inside a cut part lands at the piece's new start (a checkpoint saved there, a JUMP TO, a CONTINUE).
static func entry_ok(rd: Dictionary, p: Vector2) -> Vector2:
	var lo: float = start_of(rd)
	if lo > 0.0 and p.x < lo + 8.0:
		return Vector2(float(rd.get("start_x", lo + 40.0)), float(rd.get("start_y", 320.0)))
	var room_end: float = float(rd.get("r63_end_at", 1.0e9))
	if p.x > room_end - 8.0:
		return Vector2(float(rd.get("start_x", 96.0)), float(rd.get("start_y", 320.0)))
	return p
