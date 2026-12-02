extends RefCounted
## Run 60 lane B: THE READER for the final boss at Cairnspire (X6; Run 57's reader rule). Each tick it looks ONLY at what is drawn: the boss's
## `drawn_pose()` and its `danger_marks()` ({rect, kind, stage, shape}) inside the camera's 640 x 360 view, and names the tells on screen from the
## "tells" table of data/bosses/r59_boss.json (tell -> pose(s) + shape + kind). It never reads move_id, move_log, a mark's "src" or
## Events.boss_move_started (the stage uses those only afterwards, to label). Never named as a class: loaded by path (Run 23 lesson 4).
## Matching: the (pose, shape, kind) triple; else (shape, kind) when one tell has it. A mark no tell names (a live column, a wave, a red shot) is
## still on `marks` / `live` for the bot: it is drawn, so a person sees it.

const DATA: String = "res://data/bosses/r59_boss.json"
const GONE_F: int = 8  ## a tell whose marks have been off the screen this long is over (its next showing is a new read)

var tells: Dictionary = {}  ## tell -> {pose: Array[String], shape, kind, move}
var tick: int = 0
var on_screen: Dictionary = {}  ## tell -> {"first": tick, "last": tick}
var last_named: String = ""
var last_named_tick: int = -1
var pose: StringName = &""
var marks: Array[Dictionary] = []  ## on-screen marks this tick (each + "tell")
var live: Array[Rect2] = []
var unknown: Dictionary = {}  ## "pose/shape/kind" -> ticks (a warn mark no tell names)


func _init(table_path: String = DATA) -> void:
	if FileAccess.file_exists(table_path):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(table_path))
		if d is Dictionary and (d as Dictionary).get("tells") is Dictionary:
			var tb: Dictionary = (d as Dictionary)["tells"] as Dictionary
			for k: Variant in tb.keys():
				if String(k).begins_with("_"):
					continue
				var t: Dictionary = tb[k] as Dictionary
				var ps: Array[String] = []
				for p: Variant in (t.get("pose", []) as Array):
					ps.append(String(p))
				tells[String(k)] = {"pose": ps, "shape": String(t.get("shape", "")), "kind": String(t.get("kind", "red")), "move": String(t.get("move", ""))}
				# R63H begin
				var also: Array[String] = []
				for a: Variant in (t.get("also", []) as Array):
					also.append(String(a))
				(tells[String(k)] as Dictionary)["also"] = also  # Run 63 H: a tell that is the same drawing for a second move (crook_arc: crook_turn; rain_columns: lantern_lines)
				# R63H end


func name_of(p: String, shape: String, kind: String) -> String:
	var by_sk: Array[String] = []
	for k: String in tells.keys():
		var t: Dictionary = tells[k] as Dictionary
		if t["shape"] != shape or t["kind"] != kind:
			continue
		by_sk.append(k)
		if (t["pose"] as Array).has(p):
			return k
	return by_sk[0] if by_sk.size() == 1 else ""


## One tick of reading (`view` = the camera's rect in world px). Returns the tells first named this tick.
func read(boss: Object, view: Rect2) -> Array[String]:
	tick += 1
	pose = boss.call(&"drawn_pose") as StringName if boss.has_method(&"drawn_pose") else &""
	var ms: Array = boss.call(&"danger_marks") as Array if boss.has_method(&"danger_marks") else []
	marks.clear()
	live.clear()
	var named_now: Dictionary = {}
	for v: Variant in ms:
		var m: Dictionary = v as Dictionary
		var r: Rect2 = m.get("rect", Rect2()) as Rect2
		if not view.intersects(r, true):
			continue  # off his screen: a person cannot see it
		var shape: String = String(m.get("shape", ""))
		var kind: String = String(m.get("kind", "red"))
		var stage: String = String(m.get("stage", "warn"))
		var mm: Dictionary = {"rect": r, "shape": shape, "kind": kind, "stage": stage}  # what is drawn, nothing else (never "src")
		if stage == "live":
			live.append(r)
		var tn: String = name_of(String(pose), shape, kind)
		mm["tell"] = tn
		marks.append(mm)
		if tn == "":
			if stage == "warn" and shape != "shot":
				var uk: String = "%s/%s/%s" % [String(pose), shape, kind]
				unknown[uk] = int(unknown.get(uk, 0)) + 1
			continue
		if stage == "warn" or shape == "shot":
			named_now[tn] = true
	var fresh: Array[String] = []
	for tn: String in named_now.keys():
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


func marks_of(tn: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Dictionary in marks:
		if String(m["tell"]) == tn:
			out.append(m)
	return out


func marks_shaped(shape: String, stage: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Dictionary in marks:
		if String(m["shape"]) == shape and (stage == "" or String(m["stage"]) == stage):
			out.append(m)
	return out


func move_of(tn: String) -> String:
	return String((tells.get(tn, {}) as Dictionary).get("move", ""))


# R63H begin
## The moves a tell is the drawn tell of: its move and its "also" list (Run 63 H: crook_turn shows the crook's arc, lantern_lines the rain's columns).
func moves_of(tn: String) -> Array[String]:
	var t: Dictionary = tells.get(tn, {}) as Dictionary
	var out: Array[String] = [String(t.get("move", ""))]
	for a: Variant in (t.get("also", []) as Array):
		out.append(String(a))
	return out
# R63H end


## Is `hurt` (his hurt rect) under a LIVE mark of `ms` (the boss's danger_marks() this tick)?
static func live_mark_over(ms: Array, hurt: Rect2) -> bool:
	for v: Variant in ms:
		var m: Dictionary = v as Dictionary
		if StringName(m.get("stage", &"")) == &"live" and (m.get("rect", Rect2()) as Rect2).grow(2.0).intersects(hurt):
			return true
	return false
