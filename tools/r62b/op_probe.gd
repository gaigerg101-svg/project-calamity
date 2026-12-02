extends RefCounted
## Run 62 B (D8, the walk bots re-timed for x0.85 air acceleration): a READ-ONLY per-tick probe of the walk's route bots. The walk loads it by path
## (`python tools/bots/walkthrough.py ... --nocap=1 --probe=res://tools/r62b/op_probe.gd`) and calls tick(scene) each physics frame; it never drives.
## Env R62B_WATCH = "trail:80-90,ridge:14-40,place44:30-40" (piece id : a range of route steps); R62B_OUT = an absolute file for the per-tick rows
## (default user://r62b_op_probe.txt). Each watched tick: one row "t piece ri op x y vx vy state move_state keys pairs dashes"; each watched step's end,
## and EVERY step on any piece that had a double tap, a dash, a fall, a fail or an assist: a summary row "STEP piece ri op ticks pairs dashes falls fails assists" (also a walk note "R62B ...", so walk_log.json carries it).
## Counts: pairs = R35Move.pairs (a double-tap that fired), dashes = ticks where hero.state turned &"dash".

var walk: Node = null
var _watch: Dictionary = {}  ## piece id -> [lo, hi]
var _f: FileAccess = null
var _last_ri: int = -1
var _last_piece: String = ""
var _step_t: int = 0
var _step_pairs0: int = 0
var _step_dash: int = 0
var _step_fails0: int = 0
var _step_assists0: int = 0
var _step_falls0: int = 0
var _was_dash: bool = false
var _t: int = 0
var totals: Dictionary = {"pairs": 0, "dashes": 0, "assists": 0}


func attach(w: Node) -> void:
	walk = w
	var spec: String = OS.get_environment("R62B_WATCH")
	for part: String in spec.split(",", false):
		var kv: PackedStringArray = part.split(":")
		if kv.size() == 2:
			var lohi: PackedStringArray = kv[1].split("-")
			_watch[kv[0]] = [int(lohi[0]), int(lohi[1]) if lohi.size() > 1 else int(lohi[0])]
	var path: String = OS.get_environment("R62B_OUT")
	if path == "":
		path = "user://r62b_op_probe.txt"
	_f = FileAccess.open(path, FileAccess.WRITE)
	_row("# R62B op probe watch=%s air_mult=%.2f feel=%s dtap=%s" % [spec, R61BFeel.air_accel_mult(), str(R61Scope.feel()), str(CombatConfig.get_f("r35m", "double_tap_ticks", -1.0))])


func _row(s: String) -> void:
	if _f != null:
		_f.store_line(s)
		_f.flush()


func _note(s: String) -> void:
	if walk != null and walk.has_method(&"_note"):
		walk.call(&"_note", "R62B " + s)


func _bot(scene: Node) -> Node:
	for nm: String in ["WalkSnowBot", "WalkWastelandBot"]:
		var b: Node = scene.get_node_or_null(NodePath(nm))
		if b != null:
			return b
	return null


func tick(scene: Node) -> void:
	_t += 1
	if scene == null:
		return
	var b: Node = _bot(scene)
	if b == null:
		return
	var hero: Hero = scene.get(&"hero") as Hero
	if hero == null:
		return
	var rd: Dictionary = scene.get(&"rd") as Dictionary
	var piece: String = String(rd.get("id", ""))
	var ri: int = int(b.get(&"ri"))
	var route: Array = b.get(&"route") as Array
	var is_dash: bool = hero.state == &"dash"
	if is_dash and not _was_dash:
		totals["dashes"] = int(totals["dashes"]) + 1
		_step_dash += 1
	_was_dash = is_dash
	var pairs: int = hero.r35.pairs
	if ri != _last_ri or piece != _last_piece:
		_end_step(b, piece, route, pairs)
		_last_ri = ri
		_last_piece = piece
		_step_t = 0
		_step_pairs0 = pairs
		_step_dash = 0
		_step_fails0 = (b.get(&"fail_log") as Array).size()
		_step_assists0 = int(b.get(&"assists"))
		_step_falls0 = int(b.get(&"falls"))
	_step_t += 1
	if not _watch.has(piece):
		return
	var lohi: Array = _watch[piece] as Array
	if ri < int(lohi[0]) or ri > int(lohi[1]):
		return
	var keys: String = ""
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"grapple"]:
		keys += String(a).substr(0, 1).to_upper() + String(a).substr(5, 1) if Input.is_action_pressed(a) else ".."
	var op: String = String((route[ri] as Dictionary).get("op", "")) if ri < route.size() else "end"
	_row("%d %s %d %s %.1f %.1f %.0f %.0f %s %s %s %d %d" % [_t, piece, ri, op, hero.global_position.x, hero.global_position.y, hero.velocity.x, hero.velocity.y,
		String(hero.state), String(hero.move_state), keys, pairs - _step_pairs0, _step_dash])


func _end_step(b: Node, piece: String, route: Array, pairs: int) -> void:
	if _last_ri < 0:
		return
	var watched: bool = _watch.has(_last_piece) and _last_ri >= int((_watch[_last_piece] as Array)[0]) and _last_ri <= int((_watch[_last_piece] as Array)[1])
	var fl: Array = b.get(&"fail_log") as Array if _last_piece == piece else []
	var new_fails: Array = fl.slice(_step_fails0) if fl.size() > _step_fails0 else []
	var asis: int = int(b.get(&"assists")) - _step_assists0 if _last_piece == piece else 0
	var falls: int = int(b.get(&"falls")) - _step_falls0 if _last_piece == piece else 0
	totals["pairs"] = int(totals["pairs"]) + pairs - _step_pairs0
	totals["assists"] = int(totals["assists"]) + maxi(asis, 0)
	var rs: Dictionary = route[_last_ri] as Dictionary if _last_piece == piece and _last_ri < route.size() else {}
	if not watched and pairs - _step_pairs0 == 0 and _step_dash == 0 and falls == 0 and new_fails.is_empty() and asis == 0:
		return  # an unwatched step that went clean: no row (every step with a double tap, a dash, a fall, a fail or an assist is a row)
	var s: String = "STEP %s ri=%d %s ticks=%d pairs=%d dashes=%d falls=%d fails=%d assists=%d step=%s" % [_last_piece, _last_ri, String(rs.get("op", "")), _step_t,
		pairs - _step_pairs0, _step_dash, falls, new_fails.size(), asis, str(rs)]
	_row(s)
	for fv: Variant in new_fails:
		_row("  FAIL " + String(fv))
	_note(s)
