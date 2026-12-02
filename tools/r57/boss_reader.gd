extends RefCounted
## Run 57 lead (tools): THE READER. Each tick it looks ONLY at what is drawn: the boss's `drawn_pose()` and its `danger_marks()` (rect, kind, stage, shape),
## kept to the marks inside the camera's 640 x 360 view, and names the tells on screen from the contract's "tells" table (tell -> pose + shape + kind;
## data/bosses/r57_boss.json when it exists, else BUILTIN below). It never reads move_id, move_log or Events.boss_move_started: a stage uses those only
## afterwards, to label and to cross-check.
## Matching, in order: the exact (pose, shape, kind) triple; else (shape, kind) when one tell has it; else shape when one tell has it (never a gold tell). `pose_agree` says
## which (a pose that never agrees is a contract drift to report, not a read to drop: the mark is what a player reads first).

const DATA: String = "res://data/bosses/r57_boss.json"
## Section 8.2 of the frozen v2 contract (proofs/r57/baseline/BOSS_DESIGN_2c71f92d1.md). Easy to edit: tell -> [pose(s) "a/b", shape, kind, move (labels only)].
const BUILTIN: Dictionary = {
	"lamp_cone": ["aim", "cone", "red", "sweep"],
	"gold_glint": ["aim", "glint", "gold", "bolt"],
	"floor_rings": ["brace", "rings", "red", "mortar"],
	"ram_stripe": ["brace", "stripe", "red", "ram"],
	"gold_plate": ["ram", "plate", "gold", "ram"],
	"raised_foot": ["brace/stomp", "foot", "red", "stomp"],
	"belly_hiss": ["squat", "belly", "red", "belly_drop"],
	"vent_column": ["brace", "column", "red", "vent_burst"],
	"low_kick": ["stomp", "kick", "red", "leg_sweep"],
	"coil_mark": ["coil", "landing", "red", "leap_slam"],
	"fan_spots": ["brace", "fan_spot", "red", "vent_fan"],
}
const GONE_F: int = 8  ## a tell whose marks have been off the screen this long is over (its next showing is a new read)

var tells: Dictionary = {}  ## tell -> {pose, shape, kind, move}
var source: String = "builtin"
var tick: int = 0
var on_screen: Dictionary = {}  ## tell -> {"first": tick, "last": tick}
var last_named: String = ""
var last_named_tick: int = -1
var pose_agree: Dictionary = {}  ## tell -> [agree, total]
var unknown: Dictionary = {}  ## "pose/shape/kind" -> ticks (a mark no tell names)
var pose: StringName = &""
var live: Array[Rect2] = []  ## live rects on screen this tick
var marks: Array[Dictionary] = []  ## on-screen marks this tick (each + "tell")


func _init(table_path: String = DATA) -> void:
	if table_path != "" and FileAccess.file_exists(table_path):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(table_path))
		if d is Dictionary and (d as Dictionary).get("tells") is Dictionary:
			for k: Variant in ((d as Dictionary)["tells"] as Dictionary).keys():
				var t: Dictionary = ((d as Dictionary)["tells"] as Dictionary)[k] as Dictionary
				var pv: Variant = t.get("pose", "")
				var ps: String = "/".join(PackedStringArray(pv as Array)) if pv is Array else String(pv).replace(" / ", "/").replace(" ", "")
				tells[String(k)] = {"pose": ps, "shape": String(t.get("shape", "")), "kind": String(t.get("kind", "red")), "move": String(t.get("move", ""))}
			source = table_path
	if tells.is_empty():
		for k: String in BUILTIN.keys():
			var a: Array = BUILTIN[k] as Array
			tells[k] = {"pose": String(a[0]), "shape": String(a[1]), "kind": String(a[2]), "move": String(a[3])}


## A tell's pose field may list several poses ("brace/stomp").
func _pose_in(field: String, p: String) -> bool:
	return p != "" and (field == p or field.split("/").has(p))


## The tell a (pose, shape, kind) names, "" when none. Sets pose agreement as a side note.
func name_of(p: String, shape: String, kind: String) -> String:
	var by_sk: Array[String] = []
	var by_s: Array[String] = []
	for k: String in tells.keys():
		var t: Dictionary = tells[k] as Dictionary
		if t["shape"] != shape:
			continue
		by_s.append(k)
		if t["kind"] == kind:
			by_sk.append(k)
			if _pose_in(String(t["pose"]), p):
				return k
	if by_sk.size() == 1:
		return by_sk[0]
	if by_s.size() == 1 and String((tells[by_s[0]] as Dictionary)["kind"]) != "gold":
		return by_s[0]  # a red mark never names a gold tell (gold = parry only: the plate red in the brace is the stripe's, not the gold end)
	return ""


## One tick of reading. `view` = the camera's rect in world px. Returns the tells first named this tick.
func read(boss: Object, view: Rect2) -> Array[String]:
	tick += 1
	pose = boss.call(&"drawn_pose") as StringName if boss.has_method(&"drawn_pose") else &""
	var ms: Array = boss.call(&"danger_marks") as Array if boss.has_method(&"danger_marks") else []
	live.clear()
	marks.clear()
	var named_now: Dictionary = {}
	for v: Variant in ms:
		var m: Dictionary = v as Dictionary
		var r: Rect2 = m.get("rect", Rect2()) as Rect2
		if not view.intersects(r, true):
			continue  # off his screen: a person cannot see it
		var shape: String = String(m.get("shape", ""))
		var kind: String = String(m.get("kind", "red"))
		var stage: String = String(m.get("stage", "warn"))
		var mm: Dictionary = m.duplicate()
		if stage == "live":
			live.append(r)
		var tn: String = name_of(String(pose), shape, kind)
		mm["tell"] = tn
		marks.append(mm)
		if tn == "":
			if shape != "shot" and shape != "wave":
				var uk: String = "%s/%s/%s" % [String(pose), shape, kind]
				unknown[uk] = int(unknown.get(uk, 0)) + 1
			continue
		named_now[tn] = true
	var fresh: Array[String] = []
	for tn: String in named_now.keys():
		var pa: Array = pose_agree.get(tn, [0, 0]) as Array
		pose_agree[tn] = [int(pa[0]) + (1 if _pose_in(String((tells[tn] as Dictionary)["pose"]), String(pose)) else 0), int(pa[1]) + 1]
		if not on_screen.has(tn):
			on_screen[tn] = {"first": tick, "last": tick}
			fresh.append(tn)
			last_named = tn
			last_named_tick = tick
		else:
			(on_screen[tn] as Dictionary)["last"] = tick
	for tn: String in on_screen.keys():
		if tick - int((on_screen[tn] as Dictionary)["last"]) > GONE_F:
			on_screen.erase(tn)
	return fresh


## Marks of one tell on screen this tick.
func marks_of(tn: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Dictionary in marks:
		if String(m["tell"]) == tn:
			out.append(m)
	return out


## Is `hurt` (his hurt rect) inside (touching) a live mark drawn this tick?
func live_covers(hurt: Rect2) -> bool:
	for r: Rect2 in live:
		if r.grow(1.0).intersects(hurt):
			return true
	return false


func move_of(tn: String) -> String:
	return String((tells.get(tn, {}) as Dictionary).get("move", ""))


## Is his hurt rect under a LIVE mark of `ms` (the boss's danger_marks() this tick)? A mark's optional "poly" (world points: the cone, the jets) wins over its rect.
func live_mark_over(ms: Array, hurt: Rect2) -> bool:
	for v: Variant in ms:
		var m: Dictionary = v as Dictionary
		if StringName(m.get("stage", &"")) != &"live":
			continue
		if m.has("poly") and (m["poly"] as PackedVector2Array).size() >= 3:
			if poly_hits_rect(m["poly"] as PackedVector2Array, hurt.grow(2.0)):
				return true
		elif (m.get("rect", Rect2()) as Rect2).grow(2.0).intersects(hurt):
			return true
	return false


static func poly_hits_rect(poly: PackedVector2Array, r: Rect2) -> bool:
	var rp: PackedVector2Array = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	return not Geometry2D.intersect_polygons(poly, rp).is_empty()
