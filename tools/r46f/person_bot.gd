extends "res://tools/r46f/precision_bot.gd"
## Run 50 lane T: the PERSON bot (Run 49 LEARNED: balance was set by a bot that reacts in 10-14 ticks; RESEARCH.md s.1: a person reacts in ~231 ms, ~350 ms with a
## choice). The precision bot's answers BY PATH (it extends tools/r46f/precision_bot.gd: never a copy, Run 23 rule), read from what a player sees, with a person's limits:
##   * it reacts in 22-30 ticks (0.37-0.5 s) to a read it has met fewer than twice, 16-20 ticks once it has met it twice;
##   * it misses 1 read in 3 (that read gets no answer at all);
##   * it never sees off its screen: a read starts only when the thing (the leopard's body, its mark, the lance, the crest, the ring) is inside the camera's view;
##   * the gold parry (the claws' last swipe, the ball's gold hop) is timed from the gold's first tick, and it mistimes 1 ball in 3.
## Its answers are the precision bot's, Run 50's to the R50 footprints included (get off a locked footprint, flying or not; step off a ball bounce's footprint).
## `--bot=person` (tools/r46f/r46f_fight.gd loads res://tools/r46f/<name>_bot.gd: no runner change).
## Measurement only (its answers never read these): report()["r50t"] = the most px a tick the leopard's body moved per "<move id>:<brain state>", and the reads
## it took / missed / could not see.

const P_REACT_NEW: Vector2i = Vector2i(22, 30)
const P_REACT_LEARNED: Vector2i = Vector2i(16, 20)
const P_MISS_ONE_IN: int = 3
const VIEW_HALF: Vector2 = Vector2(320.0, 180.0)

var _p_prev: Vector2 = Vector2.INF
var _p_state: String = ""
var _p_conv: String = ""
var _p_speed: Dictionary = {}  ## move id -> max px a tick in its strike (measurement)
var _p_reads: Dictionary = {"new": 0, "learned": 0, "missed": 0, "unseen_ticks": 0}


func _physics_process(d: float) -> void:
	if alive():
		_measure()
		if boss.pose.begins_with("ball_gold") and _ball_try < 0:
			_ball_try = 1 if rng.randi() % P_MISS_ONE_IN != 0 else 0  # a person mistimes 1 gold ball in 3 (the precision bot: 1 in 6); set before the parent reads it
		if boss.pose.begins_with("swipe") and boss.pose.ends_with("_gold") and not _seen.has("gold"):
			_ready_for("gold")  # the gold read starts at the glint's first tick (the parent asks only 10 ticks in)
	super._physics_process(d)


## The camera's view (the den's camera through the boss, else the viewport's camera, else 640 x 360 round the hero).
func _view() -> Rect2:
	var v: Rect2 = boss.cam_view()
	if v.size != Vector2.ZERO:
		return v
	var cam: Camera2D = hero.get_viewport().get_camera_2d() if hero.is_inside_tree() else null
	var c: Vector2 = cam.get_screen_center_position() if cam != null else hero.global_position + Vector2(0.0, -24.0)
	return Rect2(c - VIEW_HALF, VIEW_HALF * 2.0)


func _boss_seen(v: Rect2) -> bool:
	var mid: Vector2 = boss._pos + (Vector2.ZERO if boss.on_wall else Vector2(0.0, -RimefangR46.BODY_CY))
	return v.grow(24.0).has_point(mid)  # any part of the ~100 px body inside the view


## Can a person see what this read is about right now?
func _sees(key: String) -> bool:
	var v: Rect2 = _view()
	var kind: String = key.rstrip("0123456789")
	if kind == "lance" or kind == "wave":
		var o: Object = instance_from_id(int(key.substr(kind.length()))) if key.length() > kind.length() else null
		if o == null or not is_instance_valid(o):
			return false
		if kind == "lance":
			return v.has_point(o.get(&"_pos") as Vector2)
		return v.has_point(Vector2(float(o.get(&"x")), hero.global_position.y))
	if kind == "ballbar" or kind == "ballhot":
		return true  # the ball's footprint under his own feet (precision's _floor_bars already keeps only the bars on his screen)
	if kind == "ring":
		return boss.ring != null and v.has_point(boss.ring.global_position)
	if kind == "flight":
		if _boss_seen(v):
			return true
		for r: Rect2 in super._red_marks():
			if v.intersects(r):
				return true  # the leopard is off his screen but its mark on him is not
		return false
	return _boss_seen(v)


## A person's read: 22-30 ticks the first two times, 16-20 after; 1 in 3 missed; nothing off the screen.
func _ready_for(key: String) -> bool:
	if not _sees(key):
		_seen.erase(key)  # not on his screen: no read yet (the clock starts when it shows)
		_p_reads["unseen_ticks"] = int(_p_reads["unseen_ticks"]) + 1
		return false
	if not _seen.has(key):
		var kind: String = key.rstrip("0123456789")
		var n: int = int(_met.get(kind, 0))
		_met[kind] = n + 1
		var react: int = rng.randi_range(P_REACT_NEW.x, P_REACT_NEW.y) if n < 2 else rng.randi_range(P_REACT_LEARNED.x, P_REACT_LEARNED.y)
		var miss: bool = rng.randi() % P_MISS_ONE_IN == 0
		_seen[key] = {"at": _t, "act_at": _t + react, "miss": miss}
		_p_reads["missed" if miss else ("new" if n < 2 else "learned")] = int(_p_reads["missed" if miss else ("new" if n < 2 else "learned")]) + 1
	var s: Dictionary = _seen[key] as Dictionary
	if _t - int(s["at"]) > 240:
		_seen.erase(key)
		return false
	return not bool(s["miss"]) and _t >= int(s["act_at"])


## The marks a person sees: the precision bot's crimson rects, only those on his screen.
func _red_marks() -> Array[Rect2]:
	var v: Rect2 = _view()
	var out: Array[Rect2] = []
	for r: Rect2 in super._red_marks():
		if v.intersects(r):
			out.append(r)
	return out


## Where the leopard's body middle is (its _pos is the FEET on a footing, the MIDDLE in a flight, a bound, on a wall): "" when this tick changes convention
## (a settle or a take-off moves _pos by BODY_CY without the drawing moving: never counted as speed).
func _conv() -> String:
	var st: String = String(boss.brain_state())
	var k: String = R46Moves.kind_of(boss.cur)
	if boss.fsm != null and boss.fsm.current != null and boss.fsm.current.t == 0:
		return ""  # the state was entered this tick (its begin ran, its first tick not yet)
	if boss.mv.has("lp_from") or boss.on_wall:
		return "mid"
	if st == "strike" and k in ["pounce", "dive", "wall_launch", "hop"]:
		return "mid"
	if st == "strike" and k == "ball":
		return "mid" if boss._pos.y < boss.stand_y() - 2.0 else "feet"
	if st == "recover" and k in ["pounce", "dive", "hop"] and not bool(boss.cur.get("landed", false)):
		return "mid"
	if st == "tell" and k == "dive":
		return "mid"
	return "feet"


func _measure() -> void:
	var st: String = String(boss.brain_state())
	var id: String = String(boss.cur.get("id", ""))
	var cv: String = _conv()
	if st == _p_state and cv == _p_conv and cv != "" and _p_prev != Vector2.INF and st != "ridden" and st != "open":
		var step: float = boss._pos.distance_to(_p_prev)
		var key: String = (id if id != "" else "-") + ":" + st
		if step > float(_p_speed.get(key, 0.0)):
			_p_speed[key] = snappedf(step, 0.01)
		if debug and step > 12.0:
			print("R50T STEP %s %.1f from (%.0f,%.0f) to (%.0f,%.0f) conv=%s ff=%s t=%d" % [key, step, _p_prev.x, _p_prev.y, boss._pos.x, boss._pos.y, cv, str(boss.cur.get("flight_f", "-")), boss.fsm.current.t if boss.fsm != null and boss.fsm.current != null else -1] + (" dir=%s far=%s wall=%s on_wall=%s lim=%s" % [str(boss.cur.get("dir")), str((boss.cur.get("far", {}) as Dictionary).get("pos")), str((boss.cur.get("wall", {}) as Dictionary).get("pos")), str(boss.on_wall), str(boss.cur.get("launch_lim"))]))
	_p_prev = boss._pos
	_p_state = st
	_p_conv = cv


func report() -> Dictionary:
	var d: Dictionary = super.report()
	d["r50t"] = {"px_f_max": _p_speed.duplicate(), "reads": _p_reads.duplicate()}
	return d
