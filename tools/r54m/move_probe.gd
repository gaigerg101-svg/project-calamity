extends Node
## Run 54 lane M: the deterministic movement probe (docs/goal54/MOVE_AUDIT.md). Builds a bare arena per trial (boxes, one-way planks, slopes),
## drops the real hero in (res://game/actors/hero.tscn, the Crisp preset, every F2 row at its default unless passed) and feeds exact inputs tick by
## tick through Input.action_press / action_release BEFORE the hero's tick (process priority -1000, exactly what a Bridge tape does), then reads the
## hero AFTER his tick (priority 1000). Every trial's per-tick rows go to <out>/<case>.txt; one line a case goes to <out>/summary.txt and stdout:
##   MOVE_PROBE <case> ours=<number> research=<number> verdict=<OK|BUG|PROPOSAL|NOTE> <detail>
## Run (from the worktree; the slot gives the run its own user://):
##   python tools/godot_slot.py --timeout 300 -- --headless --fixed-fps 60 --path C:/Users/gaige/calamity-demo-3-r54m res://tools/r54m/move_probe.tscn -- --case=all --out=C:/Users/gaige/calamity-demo-3-r54m/proofs/r54/m/probe_off
##   ... --case=grapple_dash --f2.r54_move_fixes=on --out=...   (a comma list of cases works; --f2.<row>=on|off sets any F2 row)

const FLOOR_Y: float = 448.0
const HERO_SCENE: String = "res://game/actors/hero.tscn"
const CASES: Array[String] = ["coyote", "jump_buffer", "attack_buffer", "head_corner", "lip_corner", "air_dash_corner", "ledge", "wall_gap",
	"dash_wall", "slope", "oneway", "hitstop", "lock_end", "pause_end", "down_drop", "grapple_range", "grapple_dash", "grapple_busy", "dash_len",
	"parry_catch", "parry_numbers"]

var _out: String = ""
var _summary: PackedStringArray = PackedStringArray()
var _detail: PackedStringArray = PackedStringArray()
var _world: Node2D = null
var hero: Hero = null
var _holds: Dictionary = {}
var _calls: Dictionary = {}
var _frame: int = -1
var _len: int = 0
var _running: bool = false
var _rows: Array[Dictionary] = []
var _held: Dictionary = {}
var _rings: Array[Node2D] = []


class Pump extends Node:
	var cb: Callable

	func _physics_process(_delta: float) -> void:
		cb.call()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	F2Tunables.register_r54()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var want: Array[String] = []
	for a: String in args:
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--case="):
			for c: String in a.substr(7).split(","):
				if c == "all":
					want.append_array(CASES)
				else:
					want.append(c)
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			if kv.size() == 2:
				F2Tunables.set_value(StringName(kv[0]), kv[1] == "on")
		elif a.begins_with("--scope="):
			R54Scope.force = int(a.substr(8))  # 0 elsewhere, 1 Snow, 2 Wasteland, 3 BEGIN, 4 the finale (the bare arena is 0)
	if want.is_empty():
		want.append_array(CASES)
	if _out == "":
		_out = ProjectSettings.globalize_path("user://r54m_probe")
	DirAccess.make_dir_recursive_absolute(_out)
	var drv: Pump = Pump.new()
	drv.cb = _drive
	drv.process_physics_priority = -1000
	drv.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(drv)
	var lg: Pump = Pump.new()
	lg.cb = _log
	lg.process_physics_priority = 1000
	lg.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(lg)
	await get_tree().physics_frame
	var rows_on: String = "move_fixes=%s assists=%s gameplay=%s boss_fixes=%s scope=%d" % [F2Tunables.r54_row(F2Tunables.R54_MOVE_FIXES), F2Tunables.r54_row(F2Tunables.R54_MOVE_ASSISTS), F2Tunables.r54_row(F2Tunables.R54_GAMEPLAY), F2Tunables.r54_row(F2Tunables.R54_BOSS_FIXES), R54Scope.where()]
	_summary.append("# rows: " + rows_on)
	for c: String in want:
		_detail.clear()
		_detail.append("# case %s (%s)" % [c, rows_on])
		if has_method("case_" + c):
			await call("case_" + c)
		else:
			_say(c, "-", "-", "NOTE", "no such case")
		_write(c + ".txt", _detail)
	_write("summary.txt", _summary)
	_clear()
	get_tree().quit(0)


# ------------------------------------------------------------------ the pump
func _drive() -> void:
	if not _running:
		return
	_frame += 1
	if _frame >= _len:
		_running = false
		_release_all()
		return
	var want: Dictionary = {}
	for a: Variant in _holds:
		for span: Variant in (_holds[a] as Array):
			var s: Array = span as Array
			if _frame >= int(s[0]) and _frame < int(s[1]):
				want[a] = true
	for a: Variant in _held.keys():
		if not want.has(a):
			Input.action_release(StringName(a))
			_held.erase(a)
	for a: Variant in want:
		if not _held.has(a):
			Input.action_press(StringName(a))
			_held[a] = true
	if _calls.has(_frame):
		for c: Variant in (_calls[_frame] as Array):
			(c as Callable).call()


func _log() -> void:
	if not _running or _frame < 0 or hero == null or not is_instance_valid(hero):
		return
	_rows.append(_row())


func _row() -> Dictionary:
	var h: Hero = hero
	var atk: String = ""
	var rf: int = -1
	if h.combat != null and h.combat.is_busy() and h.combat.runner.data != null:
		atk = String(h.combat.runner.data.id)
		rf = h.combat.runner.frame
	return {"f": _frame, "x": snappedf(h.global_position.x, 0.01), "y": snappedf(h.global_position.y, 0.01), "vx": snappedf(h.velocity.x, 0.1),
		"vy": snappedf(h.velocity.y, 0.1), "st": String(h.state), "sf": h.state_f, "fl": h.is_on_floor(), "wall": h.is_on_wall(),
		"ms": String(h.move_state), "gp": String(h.grapple.phase), "atk": atk, "rf": rf, "hs": h.hitstop_f, "tk": h.tick,
		"paused": get_tree().paused}


func _release_all() -> void:
	for a: Variant in _held.keys():
		Input.action_release(StringName(a))
	_held.clear()
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)


## Plays `holds` ({action: [[from, to), ...]}) for `n` ticks, `calls` ({frame: [Callable]}) on their frames; returns the rows (row i = after tick i).
func _run(n: int, holds: Dictionary, calls: Dictionary = {}) -> Array[Dictionary]:
	_holds = holds
	_calls = calls
	_frame = -1
	_len = n
	_rows = []
	_running = true
	while _running:
		await get_tree().physics_frame
	await get_tree().physics_frame
	return _rows


# ------------------------------------------------------------------ the arena
func _clear() -> void:
	_rings.clear()
	if get_tree().paused:
		get_tree().paused = false
	if _world != null and is_instance_valid(_world):
		if _world.get_parent() != null:
			_world.get_parent().remove_child(_world)
		_world.queue_free()
	_world = null
	hero = null


func _arena(hero_pos: Vector2, boxes: Array[Rect2], planks: Array[Rect2] = [], polys: Array[PackedVector2Array] = []) -> Hero:
	_clear()
	_release_all()
	Hero.default_preset = Hero.DEFAULT_PRESET
	_world = Node2D.new()
	_world.name = "World"
	get_tree().root.add_child(_world)
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	_world.add_child(fx)
	for r: Rect2 in boxes:
		_box(r, false)
	for r: Rect2 in planks:
		_box(r, true)
	for p: PackedVector2Array in polys:
		var body: StaticBody2D = StaticBody2D.new()
		body.collision_layer = Actor.L_WORLD
		var cp: CollisionPolygon2D = CollisionPolygon2D.new()
		cp.polygon = p
		body.add_child(cp)
		_world.add_child(body)
	var h: Hero = (load(HERO_SCENE) as PackedScene).instantiate() as Hero
	h.position = hero_pos
	_world.add_child(h)
	h.relics.set_on(&"line", true)
	hero = h
	return h


func _box(r: Rect2, oneway: bool) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_ONEWAY if oneway else Actor.L_WORLD
	if oneway:
		body.add_to_group(&"oneway")
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = r.size
	cs.shape = rs
	cs.one_way_collision = oneway
	cs.position = r.get_center()
	body.add_child(cs)
	_world.add_child(body)


func _ring(at: Vector2) -> void:
	var r: Node2D = Node2D.new()
	r.global_position = at
	r.add_to_group(Grapple.RING_GROUP)
	_world.add_child(r)
	_rings.append(r)


func _settle(n: int = 3) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _floor() -> Array[Rect2]:
	return [Rect2(-2000, FLOOR_Y, 6000, 64)]


# ------------------------------------------------------------------ helpers
func _first(rows: Array[Dictionary], from: int, cond: Callable) -> int:
	for i: int in range(maxi(from, 0), rows.size()):
		if cond.call(rows[i]):
			return i
	return -1


func _any(rows: Array[Dictionary], a: int, b: int, cond: Callable) -> bool:
	for i: int in range(maxi(a, 0), mini(b + 1, rows.size())):
		if cond.call(rows[i]):
			return true
	return false


func _fmt(r: Dictionary) -> String:
	return "f=%d x=%.2f y=%.2f vx=%.1f vy=%.1f st=%s sf=%d fl=%s wall=%s ms=%s gp=%s atk=%s rf=%d hs=%d%s" % [int(r["f"]), float(r["x"]), float(r["y"]),
		float(r["vx"]), float(r["vy"]), r["st"], int(r["sf"]), "1" if r["fl"] else "0", "1" if r["wall"] else "0", r["ms"], r["gp"], r["atk"], int(r["rf"]),
		int(r["hs"]), " PAUSED" if r["paused"] else ""]


func _dump(title: String, rows: Array[Dictionary], a: int = 0, b: int = 100000) -> void:
	_detail.append("## " + title)
	for i: int in range(maxi(a, 0), mini(b + 1, rows.size())):
		_detail.append("  " + _fmt(rows[i]))


func _say(c: String, ours: String, research: String, verdict: String, detail: String) -> void:
	var line: String = "MOVE_PROBE %s ours=%s research=%s verdict=%s %s" % [c, ours, research, verdict, detail]
	print(line)
	_summary.append(line)
	_detail.append(line)


func _write(name: String, lines: PackedStringArray) -> void:
	var f: FileAccess = FileAccess.open(_out.path_join(name), FileAccess.WRITE)
	if f == null:
		push_error("move_probe: cannot write %s" % _out.path_join(name))
		return
	f.store_string("\n".join(lines) + "\n")
	f.close()


func _jumping(r: Dictionary) -> bool:
	return float(r["vy"]) < -100.0 or String(r["st"]) == "jumpsquat"


# ------------------------------------------------------------------ cases
## Coyote: run right off a ledge (floor ends at x 200), press Jump k ticks after the first airborne tick (k = 0 is that tick).
func case_coyote() -> void:
	var ledge: Array[Rect2] = [Rect2(-2000, FLOOR_Y, 2200, 64), Rect2(-2000, FLOOR_Y + 400, 6000, 64)]
	_arena(Vector2(60, FLOOR_Y), ledge)
	await _settle()
	var base: Array[Dictionary] = await _run(70, {"move_right": [[0, 70]]})
	var leave: int = _first(base, 0, func(r: Dictionary) -> bool: return not r["fl"])
	_dump("baseline (no jump), leave tick %d" % leave, base, leave - 3, leave + 3)
	var best: int = -1
	var got: PackedStringArray = PackedStringArray()
	for k: int in range(0, 11):
		_arena(Vector2(60, FLOOR_Y), ledge)
		await _settle()
		var p: int = leave + k
		var rows: Array[Dictionary] = await _run(p + 20, {"move_right": [[0, p + 20]], "jump": [[p, p + 14]]})
		var ok: bool = _any(rows, p, p + 1, _jumping)
		got.append("%d:%s" % [k, "J" if ok else "-"])
		if ok and best == k - 1:
			best = k
		_dump("k=%d press at %d -> %s" % [k, p, "jump" if ok else "no jump"], rows, p - 1, p + 2)
	_say("coyote", "%d ticks (k=0..%d after leaving)" % [best + 1, best], "6 (Celeste JumpGraceTime 0.1 s)", "OK" if best + 1 >= 6 else "PROPOSAL", " ".join(got))


## Jump buffer: fall 100 px onto the floor; a 2-tick Jump tap k ticks before the landing tick. Fires = jumps within 1 tick of landing.
func case_jump_buffer() -> void:
	_arena(Vector2(0, FLOOR_Y - 100), _floor())
	await _settle(1)
	var base: Array[Dictionary] = await _run(60, {})
	var land: int = _first(base, 1, func(r: Dictionary) -> bool: return r["fl"])
	_dump("baseline fall, land tick %d" % land, base, land - 2, land + 1)
	var best: int = -1
	var got: PackedStringArray = PackedStringArray()
	for k: int in range(0, 11):
		_arena(Vector2(0, FLOOR_Y - 100), _floor())
		await _settle(1)
		var p: int = land - k
		var rows: Array[Dictionary] = await _run(land + 12, {"jump": [[p, p + 2]]})
		var ok: bool = _any(rows, land, land + 1, _jumping)
		got.append("%d:%s" % [k, "J" if ok else "-"])
		if ok and best == k - 1:
			best = k
		_dump("k=%d tap at %d -> %s" % [k, p, "jump" if ok else "eaten"], rows, land - 1, land + 2)
	_say("jump_buffer", "%d ticks before landing (a 2-tick tap)" % best, "5-8 (ROT, 80-130 ms)", "OK" if best >= 5 else "PROPOSAL", " ".join(got))


## Attack buffer: the first swing at tick 5; a single press k ticks before the earliest tick the next swing can start (found by mashing).
func case_attack_buffer() -> void:
	_arena(Vector2(0, FLOOR_Y), _floor())
	await _settle()
	var mash: Array = [[5, 7]]
	for t: int in range(9, 80, 2):
		mash.append([t, t + 1])
	var base: Array[Dictionary] = await _run(80, {"attack_a": mash})
	var starts: Array[int] = []
	for i: int in range(1, base.size()):
		var a0: String = String(base[i - 1]["atk"])
		var a1: String = String(base[i]["atk"])
		if a1 != "" and (a0 == "" or int(base[i]["rf"]) < int(base[i - 1]["rf"]) or a1 != a0):
			starts.append(i)
	_dump("mash from 5: move starts %s" % str(starts), base, 4, 40)
	if starts.size() < 2:
		_say("attack_buffer", "-", "8 (CLAUDE.md sword pace: 8-tick buffer)", "NOTE", "no second move by mashing (starts %s)" % str(starts))
		return
	var s2: int = starts[1]
	var best: int = -1
	var got: PackedStringArray = PackedStringArray()
	for k: int in range(0, 14):
		var p: int = s2 - k
		if p <= 6:
			break
		_arena(Vector2(0, FLOOR_Y), _floor())
		await _settle()
		var rows: Array[Dictionary] = await _run(s2 + 12, {"attack_a": [[5, 7], [p, p + 1]]})
		var ok: bool = false
		for i: int in range(maxi(p, 6), mini(s2 + 2, rows.size())):
			var a0: String = String(rows[i - 1]["atk"])
			var a1: String = String(rows[i]["atk"])
			if a1 != "" and (a0 == "" or int(rows[i]["rf"]) < int(rows[i - 1]["rf"]) or a1 != a0):
				ok = true
		got.append("%d:%s" % [k, "A" if ok else "-"])
		if ok and best == k - 1:
			best = k
	_say("attack_buffer", "%d ticks before the next swing can start (s2=%d)" % [best, s2], "8 (CLAUDE.md: 8-tick buffer)", "OK" if best >= 8 else "BUG?", " ".join(got))


## Head corner: a ceiling block 20 px over his head overlaps his body by d px on the right; he jumps straight up (no direction held).
func case_head_corner() -> void:
	var best: int = 0
	var got: PackedStringArray = PackedStringArray()
	for moving: bool in [false, true]:
		for d: int in range(1, 9):
			var top: float = FLOOR_Y - Hero.BODY_H - 20.0
			var blocks: Array[Rect2] = [Rect2(-2000, FLOOR_Y, 6000, 64), Rect2(Hero.HALF_W - d, top - 40.0, 200, 40)]
			_arena(Vector2(0, FLOOR_Y), blocks)
			await _settle()
			var holds: Dictionary = {"jump": [[2, 30]]}
			if moving:
				holds["move_left"] = [[0, 30]]
			var rows: Array[Dictionary] = await _run(40, holds)
			var miny: float = INF
			for r: Dictionary in rows:
				miny = minf(miny, float(r["y"]))
			var ok: bool = miny < top - 20.0 + Hero.BODY_H - 30.0  # his feet went well above the block's underside (head past it)
			got.append("%s%d:%s" % ["L" if moving else "", d, "pass" if ok else "bonk"])
			if ok and not moving:
				best = maxi(best, d)
			if d <= 5:
				_dump("d=%d moving_left=%s miny=%.1f" % [d, moving, miny], rows, 2, 14)
	_say("head_corner", "%d px" % best, "4 px at 320x180 -> ~8 px at our 640x360 (body 12 px wide)", "OK" if best >= 4 else "PROPOSAL", " ".join(got))


## Lip: a step h px high 40 px ahead; he runs into it (hold right), then he dashes into it.
func case_lip_corner() -> void:
	var got: PackedStringArray = PackedStringArray()
	var best_run: int = 0
	var best_dash: int = 0
	for dash: bool in [false, true]:
		for h: int in range(1, 9):
			var blocks: Array[Rect2] = [Rect2(-2000, FLOOR_Y, 6000, 64), Rect2(40 + Hero.HALF_W, FLOOR_Y - h, 600, h)]
			_arena(Vector2(0, FLOOR_Y), blocks)
			await _settle()
			var holds: Dictionary = {"move_right": [[0, 40]]}
			if dash:
				holds = {"dash": [[2, 4]]}
			var rows: Array[Dictionary] = await _run(40, holds)
			var last: Dictionary = rows[rows.size() - 1]
			var ok: bool = float(last["x"]) > 60.0 + Hero.HALF_W
			got.append("%s%d:%s" % ["D" if dash else "R", h, "up" if ok else "stop"])
			if ok:
				if dash:
					best_dash = maxi(best_dash, h)
				else:
					best_run = maxi(best_run, h)
			if h >= 2 and h <= 5:
				_dump("%s h=%d -> x %.1f" % ["dash" if dash else "run", h, float(last["x"])], rows, 0, 20)
	_say("lip_corner", "run %d px, dash %d px (ground)" % [best_run, best_dash], "4 px at 320x180 (dash corner correction)", "OK" if best_dash >= 3 else "PROPOSAL", " ".join(got))


## Air-dash corners: in the air, dashing right into a block whose top is h px above his feet (feet clip the top corner), and into a block whose
## underside is h px below the top of his head (head clips the bottom corner). OK = he carries on past the corner; snag = the dash dies at the face.
func case_air_dash_corner() -> void:
	var got: PackedStringArray = PackedStringArray()
	var feet_ok: int = 0
	var head_ok: int = 0
	var y0: float = FLOOR_Y - 200.0
	for head: bool in [false, true]:
		for h: int in range(1, 9):
			var blocks: Array[Rect2] = [Rect2(-2000, FLOOR_Y, 6000, 64)]
			if head:
				blocks.append(Rect2(50, y0 - Hero.BODY_H + h - 200.0, 400, 200))  # its underside h px below his head
			else:
				blocks.append(Rect2(50, y0 - h, 400, 400))  # its top h px above his feet
			_arena(Vector2(0, y0), blocks)
			var rows: Array[Dictionary] = await _run(24, {"dash": [[1, 3]]})
			var stop: int = _first(rows, 2, func(r: Dictionary) -> bool: return String(r["st"]) != "dash")
			var last: Dictionary = rows[rows.size() - 1]
			var ok: bool = float(last["x"]) > 60.0
			var how: String = "past" if ok else ("mantle" if _any(rows, 0, rows.size() - 1, func(r: Dictionary) -> bool: return String(r["st"]) == "mantle") else "snag")
			got.append("%s%d:%s" % ["H" if head else "F", h, how])
			if ok:
				if head:
					head_ok = maxi(head_ok, h)
				else:
					feet_ok = maxi(feet_ok, h)
			if h <= 4:
				_dump("%s h=%d -> %s (dash ended at %d)" % ["head" if head else "feet", h, how, stop], rows, 0, 16)
	_say("air_dash_corner", "feet %d px, head %d px" % [feet_ok, head_ok], "4 px (Celeste dash corner correction, up and down)", "PROPOSAL" if feet_ok < 3 or head_ok < 3 else "OK", " ".join(got))


## Ledge: in the air beside a wall, his feet k px below its top, falling, Right held: does the auto mantle catch him?
func case_ledge() -> void:
	var got: PackedStringArray = PackedStringArray()
	var best: int = -1
	var top: float = FLOOR_Y - 120.0
	for k: int in range(0, 60, 4):
		var blocks: Array[Rect2] = [Rect2(-2000, FLOOR_Y, 6000, 64), Rect2(20 + Hero.HALF_W, top, 400, 200)]
		_arena(Vector2(18, top + k), blocks)
		var rows: Array[Dictionary] = await _run(40, {"move_right": [[0, 40]]})
		var ok: bool = _any(rows, 0, rows.size() - 1, func(r: Dictionary) -> bool: return String(r["st"]) == "mantle")
		got.append("%d:%s" % [k, "M" if ok else "-"])
		if ok:
			best = maxi(best, k)
		if k == 36 or k == 44:
			_dump("k=%d -> %s" % [k, "mantle" if ok else "fell"], rows, 0, 12)
	_say("ledge", "feet up to %d px below the top (hands +-6 px of the lip: 40 + 6)" % best, "no number published (Celeste: ledge climb assist)", "NOTE", " ".join(got))


## Wall-jump distance: falling beside a wall g px away (not touching), Jump pressed; is it a wall jump (kicked away from the wall)?
func case_wall_gap() -> void:
	var got: PackedStringArray = PackedStringArray()
	var best: int = -1
	for into: bool in [false, true]:
		for g: int in range(0, 7):
			var blocks: Array[Rect2] = [Rect2(-2000, FLOOR_Y, 6000, 64), Rect2(100, FLOOR_Y - 400, 40, 400)]
			_arena(Vector2(100 - Hero.HALF_W - g, FLOOR_Y - 250), blocks)
			var holds: Dictionary = {"jump": [[6, 18]]}
			if into:
				holds["move_right"] = [[0, 6]]
			var rows: Array[Dictionary] = await _run(24, holds)
			var ok: bool = _any(rows, 6, 8, func(r: Dictionary) -> bool: return float(r["vx"]) < -60.0 and float(r["vy"]) < -100.0)
			got.append("%s%d:%s" % ["I" if into else "", g, "WJ" if ok else "-"])
			if ok and not into:
				best = maxi(best, g)
			if g <= 3:
				_dump("gap=%d into=%s -> %s" % [g, into, "wall jump" if ok else "none"], rows, 4, 9)
	_say("wall_gap", "%d px gap (no direction held)" % best, "2-3 px (Celeste, wall-jump check distance)", "OK" if best >= 2 else "PROPOSAL", " ".join(got))


## A dash into a wall: no clip into the wall, the dash ends at its face, and a Jump pressed on the contact tick still fires.
func case_dash_wall() -> void:
	var blocks: Array[Rect2] = [Rect2(-2000, FLOOR_Y, 6000, 64), Rect2(60, FLOOR_Y - 300, 40, 300)]
	_arena(Vector2(0, FLOOR_Y), blocks)
	await _settle()
	var rows: Array[Dictionary] = await _run(30, {"dash": [[2, 4]]})
	var maxx: float = -INF
	for r: Dictionary in rows:
		maxx = maxf(maxx, float(r["x"]))
	var contact: int = _first(rows, 2, func(r: Dictionary) -> bool: return r["wall"])
	_dump("ground dash into a wall at x 60", rows, 0, 16)
	var clip: bool = maxx + Hero.HALF_W > 60.5
	var jump_ok: bool = false
	if contact > 0:
		_arena(Vector2(0, FLOOR_Y), blocks)
		await _settle()
		var r2: Array[Dictionary] = await _run(contact + 10, {"dash": [[2, 4]], "jump": [[contact, contact + 10]]})
		jump_ok = _any(r2, contact, contact + 2, _jumping)
		_dump("jump pressed on the contact tick %d" % contact, r2, contact - 2, contact + 4)
	# the air: dash into the wall, then stays on it?
	_arena(Vector2(0, FLOOR_Y - 150), blocks)
	var r3: Array[Dictionary] = await _run(30, {"dash": [[1, 3]]})
	_dump("air dash into the wall", r3, 0, 20)
	var stuck: int = 0
	for r: Dictionary in r3:
		if String(r["st"]) == "dash" and absf(float(r["vx"])) < 1.0:
			stuck += 1
	_say("dash_wall", "max x %.2f (face at %.1f) contact tick %d, jump on contact %s, dash ticks at 0 px/s in the air %d" % [maxx + Hero.HALF_W, 60.0, contact, "fires" if jump_ok else "EATEN", stuck],
		"no clip, no stick", "BUG" if clip or not jump_ok or stuck > 1 else "OK", "")


## Slopes (the Snow and the Wasteland chunks are polygons): run and dash up and down a 45 deg and a 26 deg slope; count airborne ticks while on it
## (a flicker loses the jump: coyote) and whether he stops.
func case_slope() -> void:
	var got: PackedStringArray = PackedStringArray()
	var worst_air: int = 0
	for steep: bool in [true, false]:
		var rise: float = 100.0 if steep else 50.0
		var poly: PackedVector2Array = PackedVector2Array([Vector2(100, FLOOR_Y), Vector2(200, FLOOR_Y - rise), Vector2(400, FLOOR_Y - rise), Vector2(500, FLOOR_Y), Vector2(500, FLOOR_Y + 64), Vector2(100, FLOOR_Y + 64)])
		for mode: String in ["run", "dash_up", "dash_down"]:
			var start: Vector2 = Vector2(40, FLOOR_Y)
			var holds: Dictionary = {"move_right": [[0, 140]]}
			if mode == "dash_up":
				start = Vector2(110, FLOOR_Y - 10.0 * rise / 100.0)
				holds = {"move_right": [[0, 140]], "dash": [[10, 12]]}
			elif mode == "dash_down":
				start = Vector2(410, FLOOR_Y - rise)
				holds = {"move_right": [[0, 140]], "dash": [[10, 12]]}
			_arena(start, [Rect2(-2000, FLOOR_Y, 2100, 64), Rect2(500, FLOOR_Y, 2000, 64)], [], [poly])
			await _settle(4)
			var rows: Array[Dictionary] = await _run(140, holds)
			var air: int = 0
			var stalls: int = 0
			for i: int in range(1, rows.size()):
				var r: Dictionary = rows[i]
				var on_slope: bool = float(r["x"]) > 100.0 and float(r["x"]) < 500.0
				if on_slope and not r["fl"]:
					air += 1
				if on_slope and absf(float(r["x"]) - float(rows[i - 1]["x"])) < 0.5:
					stalls += 1
			got.append("%s/%s: air %d stall %d" % ["45" if steep else "27", mode, air, stalls])
			worst_air = maxi(worst_air, air)
			_dump("%s deg %s" % ["45" if steep else "27", mode], rows, 0, 139)
	_say("slope", "worst %d airborne ticks on a slope" % worst_air, "Godot floor_snap (ours 4 px), 45 deg max", "BUG?" if worst_air > 2 else "OK", "; ".join(got))


## One-way planks: jump up through one from below and land on it; dash sideways through one at body height; Down-drop is its own case.
func case_oneway() -> void:
	var plank: Rect2 = Rect2(60, FLOOR_Y - 60, 120, 8)
	_arena(Vector2(100, FLOOR_Y), _floor(), [plank])
	await _settle()
	var rows: Array[Dictionary] = await _run(70, {"jump": [[2, 30]]})
	var landed: bool = _any(rows, 20, 69, func(r: Dictionary) -> bool: return r["fl"] and absf(float(r["y"]) - (FLOOR_Y - 60)) < 1.0)
	_dump("jump up through a plank", rows, 0, 60)
	_arena(Vector2(0, FLOOR_Y), _floor(), [Rect2(50, FLOOR_Y - 30, 8, 8)])
	await _settle()
	var r2: Array[Dictionary] = await _run(30, {"dash": [[2, 4]]})
	var through: bool = float(r2[r2.size() - 1]["x"]) > 80.0
	_dump("dash through a plank end at body height", r2, 0, 14)
	# the semi-solid pop: running along, the plank top 2 px above his feet (a run into a plank edge)
	_arena(Vector2(0, FLOOR_Y), _floor(), [Rect2(40 + Hero.HALF_W, FLOOR_Y - 2, 200, 8)])
	await _settle()
	var r3: Array[Dictionary] = await _run(40, {"move_right": [[0, 40]]})
	var pop: bool = float(r3[r3.size() - 1]["y"]) < FLOOR_Y - 1.0
	_dump("run into a plank 2 px above the floor", r3, 0, 20)
	_say("oneway", "up-through-and-land %s, dash through %s, 2 px plank step %s" % [landed, through, "pops up" if pop else "walks under/stops"], "semi-solid popping (Celeste)", "OK" if landed and through else "BUG", "")


## Hit stop: running, a 10-tick freeze from tick 20; a Jump tap (2 ticks) inside it, an attack tap inside it, an E tap inside it.
func case_hitstop() -> void:
	var got: PackedStringArray = PackedStringArray()
	for act: String in ["jump", "attack_a", "grapple", "dash"]:
		_arena(Vector2(0, FLOOR_Y), _floor())
		await _settle()
		hero.grapple.aim_point = hero.global_position + Vector2(200, -200)
		var freeze: Callable = func() -> void: hero.add_hitstop(10)
		var rows: Array[Dictionary] = await _run(50, {"move_right": [[0, 50]], act: [[24, 26]]}, {20: [freeze]})
		var out_at: int = _first(rows, 21, func(r: Dictionary) -> bool: return int(r["hs"]) == 0)
		var ok: bool = false
		match act:
			"jump":
				ok = _any(rows, out_at, out_at + 1, _jumping)
			"attack_a":
				ok = _any(rows, out_at, out_at + 1, func(r: Dictionary) -> bool: return String(r["atk"]) != "")
			"grapple":
				ok = _any(rows, out_at, out_at + 1, func(r: Dictionary) -> bool: return String(r["gp"]) != "none")
			"dash":
				ok = _any(rows, out_at, out_at + 1, func(r: Dictionary) -> bool: return String(r["st"]) == "dash")
		got.append("%s:%s" % [act, "kept" if ok else "EATEN"])
		_dump("%s tapped at 24-25 inside the freeze 20-30 (out at %d)" % [act, out_at], rows, 18, out_at + 2)
	var bad: bool = " ".join(got).contains("EATEN")
	_say("hitstop", " ".join(got), "a press in a freeze is kept", "BUG" if bad else "OK", "")


## A lock that ends (a cutscene, the unlock card): locked 5..40; Jump held across the end; a tap that ends 1 tick before; a tap made on the last locked tick.
func case_lock_end() -> void:
	var got: PackedStringArray = PackedStringArray()
	for v: String in ["held_across", "tap_before_end", "tap_last_locked", "attack_held_across"]:
		_arena(Vector2(0, FLOOR_Y), _floor())
		await _settle()
		var lock: Callable = func() -> void: hero.input.set_lock(&"probe", true)
		var unlock: Callable = func() -> void: hero.input.set_lock(&"probe", false)
		var holds: Dictionary = {}
		match v:
			"held_across":
				holds = {"jump": [[34, 50]]}
			"tap_before_end":
				holds = {"jump": [[36, 39]]}
			"tap_last_locked":
				holds = {"jump": [[39, 41]]}
			"attack_held_across":
				holds = {"attack_a": [[34, 50]]}
		var rows: Array[Dictionary] = await _run(56, holds, {5: [lock], 40: [unlock]})
		var fired: int = -1
		if v.begins_with("attack"):
			fired = _first(rows, 30, func(r: Dictionary) -> bool: return String(r["atk"]) != "")
		else:
			fired = _first(rows, 30, _jumping)
		got.append("%s:%s" % [v, "fires@%d" % fired if fired >= 0 else "none"])
		_dump(v, rows, 33, 46)
	_say("lock_end", " ".join(got), "held across = fires on the unlock tick; a tap that ended in the lock = none (the cutscene had it)", "NOTE", "")


## A menu that closes (the tree paused 10..40, as Esc / F2 do): Jump held across the unpause; a tap that ended inside the pause.
func case_pause_end() -> void:
	var got: PackedStringArray = PackedStringArray()
	for v: String in ["held_across", "tap_inside"]:
		_arena(Vector2(0, FLOOR_Y), _floor())
		await _settle()
		var pz: Callable = func() -> void: get_tree().paused = true
		var up: Callable = func() -> void: get_tree().paused = false
		var holds: Dictionary = {"jump": [[34, 50]]} if v == "held_across" else {"jump": [[30, 33]]}
		var rows: Array[Dictionary] = await _run(56, holds, {10: [pz], 40: [up]})
		var fired: int = _first(rows, 30, _jumping)
		got.append("%s:%s" % [v, "fires@%d" % fired if fired >= 0 else "none"])
		_dump(v, rows, 33, 46)
	_say("pause_end", " ".join(got), "held across fires on resume", "NOTE", "")


## Down-drop: standing on a plank, Down held; Down + Jump; and Down held while landing on a plank from above (the fast fall).
func case_down_drop() -> void:
	var got: PackedStringArray = PackedStringArray()
	var plank: Rect2 = Rect2(-100, FLOOR_Y - 80, 200, 8)
	for v: String in ["down", "down_jump", "jump_down", "fall_holding_down"]:
		var start: Vector2 = Vector2(0, FLOOR_Y - 80)
		if v == "fall_holding_down":
			start = Vector2(0, FLOOR_Y - 200)
		_arena(start, _floor(), [plank])
		await _settle(1 if v == "fall_holding_down" else 3)
		var holds: Dictionary = {}
		match v:
			"down":
				holds = {"move_down": [[10, 30]]}
			"down_jump":
				holds = {"move_down": [[10, 30]], "jump": [[10, 12]]}
			"jump_down":
				holds = {"jump": [[10, 12]], "move_down": [[11, 30]]}
			"fall_holding_down":
				holds = {"move_down": [[0, 60]]}
		var rows: Array[Dictionary] = await _run(60, holds)
		var below: int = _first(rows, 0, func(r: Dictionary) -> bool: return float(r["y"]) > FLOOR_Y - 80 + 2.0)
		var landed_plank: bool = _any(rows, 0, 59, func(r: Dictionary) -> bool: return r["fl"] and absf(float(r["y"]) - (FLOOR_Y - 80)) < 1.0)
		got.append("%s:%s" % [v, ("below the plank @%d (%d ticks)" % [below, below - 10]) if below >= 0 else "stays"] + (" (stood on it)" if landed_plank and v == "fall_holding_down" else ""))
		_dump(v, rows, 8, 26)
	_say("down_drop", "; ".join(got), "Down drops (GG 9 Nov)", "NOTE", "")


## Grapple reach: a ring at distance d, 45 deg up and forward from his chest; E pressed once (aim at the ring). Latched?
func case_grapple_range() -> void:
	var got: PackedStringArray = PackedStringArray()
	var best: int = 0
	for d: int in [120, 200, 240, 280, 296, 300, 304, 320]:
		_arena(Vector2(0, FLOOR_Y), _floor())
		await _settle()
		var at: Vector2 = hero.global_position + Vector2(0, -30) + Vector2(1, -1).normalized() * float(d)
		_ring(at)
		hero.grapple.aim_point = at
		var rows: Array[Dictionary] = await _run(60, {"grapple": [[2, 4]]})
		var ok: bool = _any(rows, 2, 59, func(r: Dictionary) -> bool: return String(r["gp"]) == "pull" or String(r["gp"]) == "hold")
		got.append("%d:%s" % [d, "latch" if ok else "miss"])
		if ok:
			best = maxi(best, d)
	_say("grapple_range", "%d px (rings, from the chest)" % best, "Terraria hook 300 px (18.75 tiles)", "OK" if best >= 296 else "BUG?", " ".join(got))


## E pressed in each tick of a dash (8 ticks): is the throw kept until the dash ends, or eaten?
func case_grapple_dash() -> void:
	var got: PackedStringArray = PackedStringArray()
	var eaten: int = 0
	for f: int in range(0, 9):
		_arena(Vector2(0, FLOOR_Y), _floor())
		await _settle()
		var at: Vector2 = hero.global_position + Vector2(160, -180)
		_ring(at)
		var aim: Callable = func() -> void: hero.grapple.aim_point = hero.global_position + Vector2(160, -180)
		var p: int = 4 + f
		var rows: Array[Dictionary] = await _run(50, {"dash": [[4, 6]], "grapple": [[p, p + 2]]}, {0: [aim]})
		var thrown: int = _first(rows, p, func(r: Dictionary) -> bool: return String(r["gp"]) != "none")
		got.append("f%d:%s" % [f, ("thrown@%d" % thrown) if thrown >= 0 else "EATEN"])
		if thrown < 0:
			eaten += 1
		if f <= 2:
			_dump("E tapped at dash tick %d (frame %d)" % [f, p], rows, 3, 20)
	_say("grapple_dash", "%d of 9 E taps during a dash eaten" % eaten, "a press is never lost", "BUG" if eaten > 0 else "OK", " ".join(got))


## E pressed while the hero cannot throw for longer than the buffer: the climb (mantle 14 ticks) and the hurt stagger.
func case_grapple_busy() -> void:
	var got: PackedStringArray = PackedStringArray()
	var eaten: int = 0
	# the mantle: up a 120 px ledge from the air, E at the mantle's second tick
	var top: float = FLOOR_Y - 120.0
	var blocks: Array[Rect2] = [Rect2(-2000, FLOOR_Y, 6000, 64), Rect2(20 + Hero.HALF_W, top, 400, 200)]
	_arena(Vector2(18, top + 30), blocks)
	_ring(Vector2(200, top - 200))
	var aim: Callable = func() -> void: hero.grapple.aim_point = Vector2(200, top - 200)
	var base: Array[Dictionary] = await _run(40, {"move_right": [[0, 40]]}, {0: [aim]})
	var m0: int = _first(base, 0, func(r: Dictionary) -> bool: return String(r["st"]) == "mantle")
	if m0 >= 0:
		_arena(Vector2(18, top + 30), blocks)
		_ring(Vector2(200, top - 200))
		var rows: Array[Dictionary] = await _run(60, {"move_right": [[0, 30]], "grapple": [[m0 + 1, m0 + 3]]}, {0: [aim]})
		var thrown: int = _first(rows, m0, func(r: Dictionary) -> bool: return String(r["gp"]) != "none")
		got.append("mantle@%d:%s" % [m0, ("thrown@%d" % thrown) if thrown >= 0 else "EATEN"])
		if thrown < 0:
			eaten += 1
		_dump("E in the climb (mantle from %d)" % m0, rows, m0 - 1, m0 + 20)
	# the hurt: a 1-damage hit at tick 10, E at tick 11
	_arena(Vector2(0, FLOOR_Y), _floor())
	await _settle()
	_ring(Vector2(150, FLOOR_Y - 200))
	var hurt: Callable = func() -> void: hero.take_hit(1, hero.global_position + Vector2(30, 0))
	var r2: Array[Dictionary] = await _run(80, {"grapple": [[11, 13]]}, {0: [func() -> void: hero.grapple.aim_point = Vector2(150, FLOOR_Y - 200)], 10: [hurt]})
	var t2: int = _first(r2, 11, func(r: Dictionary) -> bool: return String(r["gp"]) != "none")
	got.append("hurt:%s" % (("thrown@%d" % t2) if t2 >= 0 else "EATEN"))
	if t2 < 0:
		eaten += 1
	_dump("E right after a hurt at 10", r2, 9, 40)
	_say("grapple_busy", "%d eaten" % eaten, "a press is never lost", "BUG" if eaten > 0 else "OK", " ".join(got))


## The dash: its length in ticks and px, and the keys bound to it (GG 18 Nov: 8 frames, Left Shift + L).
func case_dash_len() -> void:
	_arena(Vector2(0, FLOOR_Y), _floor())
	await _settle()
	var rows: Array[Dictionary] = await _run(30, {"dash": [[2, 4]]})
	var n: int = 0
	var x0: float = float(rows[1]["x"])
	var x1: float = x0
	for r: Dictionary in rows:
		if String(r["st"]) == "dash":
			n += 1
			x1 = float(r["x"])
	var keys: PackedStringArray = PackedStringArray()
	for e: InputEvent in InputMap.action_get_events(&"dash"):
		keys.append(e.as_text())
	_dump("ground dash", rows, 0, 14)
	_say("dash_len", "%d ticks, %.0f px; keys %s" % [n, x1 - x0, ", ".join(keys)], "8 frames, Left Shift + L (GG 18 Nov)", "OK" if n == 8 else "BUG", "")


func _gold_blow() -> void:
	var info: HitInfo = HitInfo.new()
	info.parryable = true
	info.kind = &"gold"
	info.damage = 1
	info.team = &"enemy"
	info.source_pos = hero.global_position + Vector2(40.0, -20.0)
	info.contact = hero.global_position + Vector2(12.0, -26.0)
	hero.combat.call(&"_on_hero_hit", info)


## What a blow got: "perfect" | "late" | "hit" | "none" (read from the counters and his health around the call).
func _blow_result(before: Array[int]) -> String:
	var c: HeroCombat = hero.combat
	if c.perfect_parries > before[0]:
		return "perfect"
	if c.late_parries > before[1]:
		return "late"
	if hero.hp < before[2]:
		return "HIT"
	return "none"


## A parry (F) at tick 10. A: one gold blow k ticks later (the guard's own windows). B: a perfect parry at tick 12, then a second gold blow j
## ticks later, with no new press (the catch has replaced the guard) and with a new F press 2 ticks before it.
func case_parry_catch() -> void:
	var got_a: PackedStringArray = PackedStringArray()
	for k: int in range(0, 18, 1):
		_arena(Vector2(0, FLOOR_Y), _floor())
		await _settle()
		var res: Array[String] = [""]
		var snap: Array[int] = [0, 0, 0]
		var pre: Callable = func() -> void:
			snap[0] = hero.combat.perfect_parries
			snap[1] = hero.combat.late_parries
			snap[2] = hero.hp
			_gold_blow()
			res[0] = _blow_result(snap)
		await _run(10 + k + 6, {"parry": [[10, 12]]}, {10 + k: [pre]})
		got_a.append("%d:%s" % [k, res[0]])
	_say("parry_window", " ".join(got_a), "-", "NOTE", "one gold blow k ticks after the F press")
	var got_b: PackedStringArray = PackedStringArray()
	var got_c: PackedStringArray = PackedStringArray()
	var hit_b: int = 0
	var hit_c: int = 0
	for second_press: bool in [false, true]:
		for j: int in [2, 4, 6, 8, 10, 12, 14, 16, 20, 24, 28]:
			_arena(Vector2(0, FLOOR_Y), _floor())
			await _settle()
			var res1: Array[String] = [""]
			var res2: Array[String] = [""]
			var s1: Array[int] = [0, 0, 0]
			var s2: Array[int] = [0, 0, 0]
			var b1: Callable = func() -> void:
				s1[0] = hero.combat.perfect_parries
				s1[1] = hero.combat.late_parries
				s1[2] = hero.hp
				_gold_blow()
				res1[0] = _blow_result(s1)
			var b2: Callable = func() -> void:
				s2[0] = hero.combat.perfect_parries
				s2[1] = hero.combat.late_parries
				s2[2] = hero.hp
				_gold_blow()
				res2[0] = _blow_result(s2)
			var holds: Dictionary = {"parry": [[10, 12]]}
			if second_press:
				holds = {"parry": [[10, 12], [12 + j - 2, 12 + j]]}
			var rows: Array[Dictionary] = await _run(12 + j + 10, holds, {12: [b1], 12 + j: [b2]})
			var line: String = "j%d:%s>%s" % [j, res1[0], res2[0]]
			if second_press:
				got_c.append(line)
				if res1[0] == "perfect" and res2[0] == "HIT":
					hit_c += 1
			else:
				got_b.append(line)
				if res1[0] == "perfect" and res2[0] == "HIT":
					hit_b += 1
			if j == 8:
				_dump("perfect at 12, second blow at %d, second press %s: %s then %s" % [12 + j, second_press, res1[0], res2[0]], rows, 9, 12 + j + 2)
	_say("parry_catch", "%d of 11 second gold blows land after a PERFECT parry with F pressed again 2 ticks before (%d of 11 with no new press)" % [hit_c, hit_b], "a new press guards the next blow once the catch's freeze is over (j >= 12)", "BUG" if hit_c > 5 else "OK",
		"no press: " + " ".join(got_b) + " | new F 2 ticks before: " + " ".join(got_c))


## The parry as it is today, per weapon (lane E builds its gold beats to these): one gold blow k ticks after the F press (k = 0..30), the catch's length,
## and the code's numbers (buffer, freezes, the counter window, the riposte multiplier, the late block share, the enemy's stagger).
func case_parry_numbers() -> void:
	for w: StringName in [&"ferrum", &"arcanum", &"sagitta"]:
		Loadout.set_value("weapon", w)
		var perf: Array[int] = []
		var late: Array[int] = []
		var catch_f: int = 0
		for k: int in range(0, 31):
			_arena(Vector2(0, FLOOR_Y), _floor())
			await _settle()
			hero.combat.weapon = w
			var res: Array[String] = [""]
			var snap: Array[int] = [0, 0, 0]
			var pre: Callable = func() -> void:
				snap[0] = hero.combat.perfect_parries
				snap[1] = hero.combat.late_parries
				snap[2] = hero.hp
				_gold_blow()
				res[0] = _blow_result(snap)
			var rows: Array[Dictionary] = await _run(10 + k + 50, {"parry": [[10, 12]]}, {10 + k: [pre]})
			if res[0] == "perfect":
				perf.append(k)
				if catch_f == 0:
					for r: Dictionary in rows:
						if String(r["atk"]).ends_with("_parry_catch"):
							catch_f += 1
			elif res[0] == "late":
				late.append(k)
		var c: HeroCombat = hero.combat
		_say("parry_numbers", "%s: perfect k=%s, late k=%s (k = ticks from the F press to the blow), catch %d ticks incl. the freeze" % [w,
			("%d..%d" % [perf.front(), perf.back()]) if not perf.is_empty() else "none", ("%d..%d" % [late.front(), late.back()]) if not late.is_empty() else "none", catch_f],
			"-", "NOTE", "buffer %d ticks; hero freeze %d (perfect) / %d (late); counter window %d ticks at x%.1f damage; late block keeps %.0f %% off; shot box %s; melee box %s; enemy stagger data parry_stagger_f (default 60)" % [
			c.parry_buffer_f(), c.parry_freeze_f(), c.late_freeze_f(), c.counter_frames(), c.riposte_mult_f(), F2Tunables.get_f(&"parry_late_block", 50.0), str(ParryWard.box(hero).size), str(ParryWard.melee_box(hero).size)])
	Loadout.set_value("weapon", &"ferrum")
