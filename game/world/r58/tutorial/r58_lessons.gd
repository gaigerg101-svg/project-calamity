class_name R58Lessons
extends RefCounted
## Run 58 T: the tutorial's lesson counters (docs/goal58/TUTORIAL_DESIGN.md v3 section 2; the paper approved at 973eec4f0). One state
## machine per room. Each lesson has an ordered list of clean repetitions; the next one is LIT; a repetition done lights the next lamp of the
## room's R58Gate (add_rep: the ONLY way a gate opens). Pressure beats arm the room's RedBag / Log. The scene (rooms/story/tutorial58/
## tutorial58.gd) owns the rooms, the camera, the restart and the flow; this file only judges what he does.

# R60O begin
const R60_DASH_PIT: String = "res://assets/world/tutorial58/r60o_dash_pit.png"  ## Run 60 O: lane D's DASH pit (240 x 44, PixelLab in context)
# R60O end
const STILL_SPEED: float = 20.0  ## lesson 1: "speed < 20 px/s"
const STILL_F: int = 6
const RISE_MIN: float = 88.0  ## lesson 4: a landing counts when it is this much over the ground he left (a tap + mantle tops out ~87)
const LAND_EPS: float = 3.0
const AIR_FEET_PX: float = 6.0  ## lesson 2's log: his feet this far over the floor (and airborne) when it passes under him

var scene: Node2D = null
var hero: Hero = null
var rooms: Array = []
var gates: Array = []
var room_nodes: Array = []
var reps: Array[int] = []  ## per room: clean repetitions done (= the lamps lit)
var pieces: Array[Dictionary] = []  ## per room: id -> R58Trainers.Piece
var bags: Array = []  ## per room: the RedBag or null
var hollows: Array = []  ## per room: the R58Hollow or null (lesson 14's refill foe)
var logs: Array = []  ## per room: the Log or null
var events: Array[String] = []  ## "<tick> <room> <what>" (the bots' timelines, the tests)
var ticks: int = 0
# transient per-lesson state (reset by reset_room)
var _still_f: int = 0
var _side: Dictionary = {}  ## pit key -> -1 / 1: the side he last stood on
var _ground_y: float = NAN
var _prev_ground_y: float = NAN
var _level: int = 0


# R59T begin: WORLD > R59 TUTORIAL PASS (docs/goal59/TUTORIAL_PASS.md): the ONE switch every R59T path of this lane asks (swapped to
## R59Scope.tutorial() at the first merge of the lead's helper). pass59_pin: tests and tools (1 ON, 0 OFF, -1 the row).
const ROW59: StringName = &"r59_tutorial"
static var pass59_pin: int = -1


static func pass59() -> bool:
	if pass59_pin >= 0:
		return pass59_pin == 1
	return R59Scope.tutorial()


## A room of the R59 table: its repetitions are listed in its data ("steps": [piece, judge]) and judged by the STEP's judge.
func stepped(i: int) -> bool:
	return i >= 0 and i < rooms.size() and (rooms[i] as Dictionary).has("steps")


func judge_of(i: int) -> String:
	var cs: Array = cur_step(i)
	return String(cs[2]) if cs.size() > 2 else ""


func index_of(id: String) -> int:
	for k: int in rooms.size():
		if room_id(k) == id:
			return k
	return -1
# R59T end


func setup(s: Node2D) -> void:
	scene = s
	hero = s.get(&"hero") as Hero
	rooms = s.get(&"rooms") as Array
	gates = s.get(&"gates") as Array
	room_nodes = s.get(&"room_nodes") as Array
	for i: int in rooms.size():
		reps.append(0)
		pieces.append({})
		bags.append(null)
		logs.append(null)
		hollows.append(null)
		_build_pieces(i)
		var g: R58Gate = gates[i] as R58Gate
		g.opened.connect(_on_gate_opened.bind(i))
	for i: int in rooms.size():
		_light(i)


func _on_gate_opened(i: int) -> void:
	_note(i, "open")
	for p: Variant in (pieces[i] as Dictionary).values():  # R59T: a thrower stops throwing once its room's gate is open
		if p is R58Trainers.Thrower:
			(p as R58Trainers.Thrower).set_active(false)
	if scene != null and scene.has_method(&"gate_opened"):
		scene.call(&"gate_opened", i)


func _note(i: int, what: String) -> void:
	if events.size() < 2000:
		events.append("%d %d %s" % [ticks, i, what])


func room_id(i: int) -> String:
	return String((rooms[i] as Dictionary).get("id", "")) if i >= 0 and i < rooms.size() else ""


func floor_of(i: int) -> float:
	return float((rooms[i] as Dictionary).get("floor", 320)) if i >= 0 and i < rooms.size() else 320.0


func x0(i: int) -> float:
	return 640.0 * float(i)


func piece(i: int, id: String) -> R58Trainers.Piece:
	return (pieces[i] as Dictionary).get(id, null) as R58Trainers.Piece


# ------------------------------------------------------------------ the pieces, from the room table's "things"
func _build_pieces(i: int) -> void:
	var r: Dictionary = rooms[i] as Dictionary
	var node: Node2D = room_nodes[i] as Node2D
	var fy: float = floor_of(i)
	var id: String = room_id(i)
	for t: Variant in r.get("things", []) as Array:
		var d: Dictionary = t as Dictionary
		var k: String = String(d.get("kind", ""))
		var pid: String = String(d.get("id", k))
		var at: Vector2 = Vector2.ZERO
		if d.has("at"):
			var a: Array = d["at"] as Array
			at = Vector2(float(a[0]), float(a[1]))
		var p: R58Trainers.Piece = null
		match k:
			"mark":
				p = R58Trainers.Mark.new(pid, float(d.get("w", 40)))
				p.position = at
			"trapdoor":  # a lit trapdoor mark (the COURSE room)
				p = R58Trainers.Mark.new(pid, 48.0)
				p.position = at
				p.set_meta(&"kind", "trapdoor")
			"highmark":  # a lamp hung high: his head must touch it (a full held jump); drawn as a mark under the lamp's bracket
				p = R58Trainers.Mark.new(pid, float(d.get("w", 20)))
				p.position = at
				p.set_meta(&"kind", "highmark")
			"block":
				p = R58Trainers.Mark.new(pid, float(d.get("w", 40)))
				p.position = at
				p.set_meta(&"kind", "block")
				if d.has("from_y"):
					p.set_meta(&"from_y", float(d["from_y"]))
			"lip":
				var pit: Array = d.get("pit", [0, 0]) as Array
				var dir: int = int(d.get("dir", 1))
				p = R58Trainers.Mark.new(pid, 32.0)
				p.position = Vector2((float(pit[1]) + 22.0) if dir > 0 else (float(pit[0]) - 22.0), float(d.get("y", fy)))
				p.set_meta(&"kind", "lip")
				p.set_meta(&"pit", pit)
				p.set_meta(&"dir", dir)
			"ledge":
				p = R58Trainers.Mark.new(pid, 40.0)
				p.position = Vector2((float(d.get("x0", 0)) + float(d.get("x1", 0))) * 0.5, float(d.get("top", fy)))
				p.set_meta(&"kind", "ledge")
				p.set_meta(&"top", float(d.get("top", fy)))
				p.set_meta(&"x0", float(d.get("x0", 0)))
				p.set_meta(&"x1", float(d.get("x1", 0)))
			"target":
				if d.has("reach") and not d.has("at"):
					at = Vector2(_reach_x(d), fy)
				if d.has("travel"):
					var pu: R58Trainers.Pulley = R58Trainers.Pulley.new("target", pid)
					pu.travel = float(d.get("travel", 60))
					p = pu
				else:
					p = R58Trainers.Struck.new("target", pid)
				p.position = at
			"post":
				p = R58Trainers.Struck.new("post", pid, Vector2(12.0, 56.0))
				p.position = at
			"lever", "crank", "bell":
				p = R58Trainers.UseThing.new(k, pid)
				p.position = at
				p.set_meta(&"turns", int(d.get("turns", 1)))
				if r.has("steps"):  # R59T (N3): the reach = half the DRAWN width + his feet's 6 (lane Y 22:01: lever / crank 42 wide, the bell 25)
					(p as R58Trainers.UseThing).reach = 27.0 if k in ["lever", "crank"] else 23.0
			"sack":
				var sk: R58Trainers.Sack = R58Trainers.Sack.new(pid, float(d.get("swing", 0)))
				if r.has("steps"):  # R59T (N3, N4): the hurtbox is the DRAWN bag (lane Y: 18 x 30 under the rope); a swing slower than Run 58's
					sk.size = Vector2(18.0, 30.0)
					sk.period = int(d.get("period", 220))
				sk.position = Vector2(at.x, at.y - 24.0 - sk.rope)  # "at" is the sack's bottom; the node is its rope pivot
				p = sk
			"gold":
				var gp: R58Trainers.GoldPost = R58Trainers.GoldPost.new(pid)
				gp.hero = hero
				gp.position = at
				p = gp
			"iron":
				var ip: R58Trainers.IronPost = R58Trainers.IronPost.new(pid, int(d.get("bands", 3)))
				ip.position = at
				p = ip
			"hollow":
				var ho: R58Hollow = R58Hollow.new()
				ho.name = "Hollow_%s" % pid
				ho.position = at
				node.add_child(ho)
				hollows[i] = ho
				continue
			"log":
				var lg: R58Trainers.Log = R58Trainers.Log.new(pid)
				lg.x_start = x0(i) + at.x
				lg.x_end = x0(i) + float(d.get("x_end", 20.0))  # R59T: the R59 table's log rolls on the far side of the gap only
				lg.floor_y = fy
				lg.hero = hero
				logs[i] = lg
				p = lg
			"thrower":  # R59T: the parry trainer that throws a slow gold shot (the R59 table only)
				var th: R58Trainers.Thrower = R58Trainers.Thrower.new(pid)
				th.hero = hero
				th.after = int(d.get("after", 0))
				# R60O begin
				th.first_gap_f = int(d.get("first_gap_f", R58Trainers.Thrower.GAP_F))  # the R60 table's parry room: 10
				# R60O end
				# R61O begin
				th.first_tell_f = int(d.get("first_tell_f", R58Trainers.Thrower.TELL_F))  # R61 YARD's parry room: 16
				# R61O end
				th.position = at
				p = th
			# R60O begin
			"thrall":  # Run 60 O (the R60 table only): the first living foe in its training ring (game/world/r58/tutorial/r60_thrall_step.gd)
				var ts: R60ThrallStep = R60ThrallStep.new(pid)
				ts.hero = hero
				ts.room_x0 = x0(i)
				# R61O begin: NEXT 1: a ring across a pit keeps its Thrall on its own side ("leash": room-local x min, max)
				if d.has("leash"):
					var lz: Array = d["leash"] as Array
					ts.leash_lo = float(lz[0])
					ts.leash_hi = float(lz[1])
				# R61O end
				ts.position = at
				p = ts
			# R60O end
			"redbag":
				# R61O begin: N3 (GG 1 Dec: "remove the punching bags from tutorial, the red ones, not the ones for air attack"): no red bag in
				# the 11-room yard (it was a hazard on each room's last lamp, never a lesson's target: the lamp is the room's own move again)
				if R61Scope.yard() and r.has("steps"):
					continue
				# R61O end
				var bag: R58Trainers.RedBag = R58Trainers.RedBag.new(pid)
				var pv: Array = d.get("pivot", [320, 200]) as Array
				bag.pivot = Vector2(x0(i) + float(pv[0]), float(pv[1]))
				bag.rope = float(d.get("rope", 70))
				bag.hero = hero
				if pid == "bag":
					bags[i] = bag  # the room's pressure bag; others (bag2) are armed by their own step
				p = bag
		if p == null:
			continue
		# R63W begin: C4 (WORLD > R63 YARD): THE WEAPON room's irons: each answers only its own weapon's special (meta weapon), a big RMB cap over it
		if k == "iron" and bool(r.get("r63_rmb", false)):
			if d.has("weapon"):
				p.set_meta(&"weapon", StringName(String(d["weapon"])))
			var cap: R63Yard.RmbCap = R63Yard.RmbCap.new()
			cap.name = "R63RmbCap"
			cap.lessons = self
			cap.room_i = i
			cap.pid = pid
			cap.weapon = StringName(String(d.get("weapon", "")))
			cap.key = String(d.get("key", ""))
			cap.position = Vector2(0.0, -84.0)
			p.add_child(cap)
		# R63W end
		p.name = "%s_%s" % [k.capitalize(), pid]
		if p is R58Trainers.Log or p is R58Trainers.RedBag:
			scene.get(&"space").add_child(p)  # world-space pieces (they place themselves)
			if p is R58Trainers.Log:
				(p as R58Trainers.Log).reset_phase()
		else:
			node.add_child(p)
		(pieces[i] as Dictionary)[pid] = p
	# R60O begin
	if id == "dash" and R60Scope.opening() and ResourceLoader.exists(R60_DASH_PIT):  # the readers: "nothing to dash over": lane D's drawn pit (deep, roots, the lit far lip)
		var pit: Sprite2D = Sprite2D.new()
		pit.name = "R60DashPit"
		pit.texture = load(R60_DASH_PIT) as Texture2D
		pit.centered = false
		pit.position = Vector2(212.0, 316.0)  # room-local, where D drew it on the room's still
		node.add_child(pit)
		node.move_child(pit, 0)  # behind the room's pieces and him
	# R60O end
	# R59T: the PARRY room's timing bar, over its plate (N5: a press outside the guard is told why, no words)
	if stepped(i) and room_id(i) == "parry":
		var pl: Dictionary = r.get("plate", {}) as Dictionary
		var pa: Array = pl.get("at", [250, 320]) as Array
		var pm: R58Trainers.ParryMeter = R58Trainers.ParryMeter.new()
		pm.name = "ParryMeter"
		pm.lessons = self
		pm.guard_f = guard_ticks()
		pm.position = Vector2(float(pa[0]), float(pa[1]) - 80.0)
		node.add_child(pm)
	# lesson 5 (DROP): one Mark on each layer's trapdoor (the lit one is the next drop)
	if id == "drop":
		var n: int = 0
		for l: Variant in r.get("layers", []) as Array:
			var ld: Dictionary = l as Dictionary
			var m: R58Trainers.Mark = R58Trainers.Mark.new("D%d" % n, 48.0)
			m.position = Vector2(float(ld.get("door", 0)) + 24.0, float(ld.get("y", 0)))
			m.set_meta(&"kind", "trapdoor")
			m.name = "Trapdoor_D%d" % n
			node.add_child(m)
			(pieces[i] as Dictionary)["D%d" % n] = m
			n += 1


# ------------------------------------------------------------------ the order of each lesson's repetitions
## Room i's ordered steps; each entry is [piece id, lamp after it?]. The lit piece = the current step's.
func steps_of(i: int) -> Array:
	if stepped(i):  # R59T: the R59 table lists its own steps: [piece, lamp, judge]
		var out: Array = []
		for s: Variant in (rooms[i] as Dictionary).get("steps", []) as Array:
			var sa: Array = s as Array
			out.append([String(sa[0]), true, String(sa[1]) if sa.size() > 1 else ""])
		return out
	match room_id(i):
		"move":  # there and back twice, then the narrow pair, then a stop under the swinging bag (between its passes)
			return [["L", false], ["R", true], ["L", false], ["R", true], ["L3", false], ["R3", true], ["M", true]]
		"jump":  # a low block ahead, the low one behind, a higher one, block to block both ways without touching the floor, the log
			return [["B", true], ["A", true], ["C", true], ["C2", true], ["B2", true], ["log", true]]
		"jump_across":  # a gap, the same gap back, a wide one (a run-up), the wide one back, a gap onto a short landing under the bag
			return [["P1R", true], ["P1L", true], ["P2R", true], ["P2L", true], ["P3R", true]]
		"hold_jump":  # a lamp hung high (his head must touch it), a crate stack in the floor path, then the switchback
			return [["H0", true], ["C0", true], ["L1", true], ["L2", true], ["L3", true]]
		"drop":  # four trapdoors, alternating ends; the last under the bag
			return [["D0", true], ["D1", true], ["D2", true], ["D3", true]]
		"attack":  # ahead, behind, on the pulley, up on a block, under the swinging bag
			return [["T1", true], ["T2", true], ["T3", true], ["T4", true], ["T5", true]]
		"combo":  # strings on two posts back to back (turn between them); the last two inside the RedBag's gaps
			return [["post", true], ["post2", true], ["post", true], ["post2", true]]
		"air_attack":  # ahead, behind, swinging, one hung high (a held jump, then the air blow), two in ONE jump
			return [["S1", true], ["S2", true], ["S3", true], ["S4", true], ["S5", true]]
		"dash":  # across with a dash, back across, across under the bag, then a GROUND dash past a swinging bag (a dash to dodge)
			return [["DR", true], ["DL", true], ["DR2", true], ["DL2", true], ["DB", true]]
		"exam2":  # the fight moves together: one blow, a string, an air blow, two parries under a red-and-gold trainer
			return [["T", true], ["post", true], ["S", true], ["gold", true], ["gold", true]]
		"parry":  # a 60-tick gold tell, a 42-tick one, then red first and gold 30 ticks later
			return [["gold", true], ["gold", true], ["gold", true]]
		"touch":  # a lever ahead, a crank up on a block behind him, a bell rope under the RedBag, a lever up a high ledge
			return [["lever", true], ["crank", true], ["bell", true], ["lever2", true], ["crank2", true]]
		"course":  # the MOVEMENT exam: the high lamp (hold), up the block (hold + mantle), down its trapdoor (drop), across the pit (dash) under the bag
			return [["H", true], ["K", true], ["D", true], ["P", true]]
		"exam":  # the sack over the pit from the air, the drop into the pocket, the gold beat in the pocket
			return [["S", true], ["drop", true], ["gold", true]]
		"weapon":  # ahead, behind, far, moving, under the swinging bag
			return [["T1", true], ["T2", true], ["T4", true], ["T3", true], ["T5", true]]
		"special":  # the special on the full bar; refill (>= 20 from hits or parries), the special; again under the bag
			return [["iron", true], ["iron", true], ["iron", true]]
	return []


var step_i: Array[int] = []  ## per room: the index into steps_of(i)


func cur_step(i: int) -> Array:
	while step_i.size() <= i:
		step_i.append(0)
	var st: Array = steps_of(i)
	return (st[step_i[i]] as Array) if step_i[i] < st.size() else []


func pressure(i: int) -> bool:
	return reps[i] >= (gates[i] as R58Gate).reps_needed - 1


func _light(i: int) -> void:
	var cs: Array = cur_step(i)
	var lit_id: String = String(cs[0]) if not cs.is_empty() else ""
	for pid: String in (pieces[i] as Dictionary).keys():
		if lit_id == "S5" and pid in ["S5a", "S5b"]:
			((pieces[i] as Dictionary)[pid] as R58Trainers.Piece).lit = true
			continue
		var p: R58Trainers.Piece = (pieces[i] as Dictionary)[pid] as R58Trainers.Piece
		if p is R58Trainers.Mark or p is R58Trainers.Struck or p is R58Trainers.UseThing or p is R58Trainers.Thrower or p is R60ThrallStep:  # R60O: the Thrall's ring
			p.lit = pid == lit_id
	# lesson 1: the 40 px Marks for reps 1-2, the 28 px ones for rep 3 (only the pair in use is shown)
	if room_id(i) == "move" and not stepped(i):
		var si: int = step_i[i]
		for pid: String in ["L", "R"]:
			(piece(i, pid) as Node2D).visible = si < 4
		for pid: String in ["L3", "R3"]:
			(piece(i, pid) as Node2D).visible = si >= 4 and si < 6
		(piece(i, "M") as Node2D).visible = si >= 6
	var bag: R58Trainers.RedBag = bags[i] as R58Trainers.RedBag
	if bag != null:
		var armed: bool = pressure(i) or (room_id(i) == "dash" and lit_id in ["DR2", "DL2"])
		bag.arm(armed and not (gates[i] as R58Gate).is_open() and i == int(scene.get(&"cur_room")))
	var lg: R58Trainers.Log = logs[i] as R58Trainers.Log
	if lg != null:
		var want: bool = lit_id == "log" and i == int(scene.get(&"cur_room"))
		if lg.armed != want:
			lg.arm(want)
	# R61O begin
	_r61_plate_lit(i)
	# R61O end


## A clean repetition: the step is done; a lamp lights when the step says so.
func _step_done(i: int, why: String) -> void:
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return
	var p: R58Trainers.Piece = piece(i, String(cs[0]))
	if p != null and (p is R58Trainers.Struck or room_id(i) != "move"):
		p.done = true
	step_i[i] += 1
	if stepped(i):  # R59T (the critic's blocker 2): a merged room's judges hold per-step state: cleared on every step change
		_clear_step_state()
	# R61O begin
	_fs_from[i] = ticks
	_fs_tries[i] = 0
	# R61O end
	_note(i, "step %s %s" % [String(cs[0]), why])
	if bool(cs[1]):
		reps[i] += 1
		_note(i, "lamp %d" % reps[i])
		(gates[i] as R58Gate).add_rep()
	if room_id(i) == "move" and step_i[i] % 2 == 0 and not stepped(i):
		for pid: String in ["L", "R", "L3", "R3"]:
			piece(i, pid).done = false
	_light(i)


# ------------------------------------------------------------------ the scene's calls
func enter(i: int) -> void:
	_still_f = 0
	_ground_y = NAN
	_prev_ground_y = NAN
	_side.clear()
	_level = 0
	for k: int in rooms.size():
		_light(k)
	if bool((rooms[i] as Dictionary).get("r63_rmb", false)):  # R63W: C4: THE WEAPON room starts with his bar full (the right click works on the first press)
		r63_full_bar()
	match room_id(i):
		"dash":
			Kit.unlock_quiet(&"dash", hero.global_position)
		"parry":
			Kit.unlock_quiet(&"parry", hero.global_position)
	# R61O begin: N18: the room with the Tab step gives Tab as he enters it (the Forest shrine then finds it owned: no second moment)
	if has_tab_step(i) and not Kit.has(&"tab"):
		Kit.unlock_quiet(&"tab", hero.global_position)
	# R61O end


func reset_room(i: int) -> void:
	_still_f = 0
	_ground_y = NAN
	_prev_ground_y = NAN
	_side.clear()
	for pid: String in (pieces[i] as Dictionary).keys():
		((pieces[i] as Dictionary)[pid] as R58Trainers.Piece).reset_phase()
	_light(i)


## Where a restart puts him (null = the room's entry): the crossing's near lip in JUMP ACROSS and DASH.
func restart_spot(i: int) -> Variant:
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return null
	var p: R58Trainers.Piece = piece(i, String(cs[0]))
	if p != null and String(cs[0]) == "DB":
		return Vector2(x0(i) + 450.0, floor_of(i))  # the ground dash's station is past the pit: a fall there never sends him back across it
	if p != null and String(p.get_meta(&"kind", "")) == "lip":
		var pit: Array = p.get_meta(&"pit") as Array
		var dir: int = int(p.get_meta(&"dir"))
		var x: float = (float(pit[0]) - 30.0) if dir > 0 else (float(pit[1]) + 30.0)
		return Vector2(x0(i) + x, floor_of(i))
	return null


## The Kit a JUMP TO into room i expects (the dash from lesson 9, the parry from lesson 10).
func kit_for(i: int) -> void:
	var di: int = index_of("dash")  # R59T: by the rooms' ids (Run 58's table: 8 and 9, the same answer as before)
	var pi: int = index_of("parry")
	if i >= (di if di >= 0 else 8):
		Kit.unlock_quiet(&"dash", hero.global_position)
	if i >= (pi if pi >= 0 else 9):
		Kit.unlock_quiet(&"parry", hero.global_position)


## The spar's mercy (DESIGN row 12; not a timer on the gate): the ATTACK cap again after 8 s with no blow landed; after 2 of his blows in a
## row that miss her (she backed off), she holds still MERCY_F ticks (guide mode at her own x: no back-off) under her RED tell's stance.
const SPAR_CAP_F: int = 480
const MERCY_F: int = 40
const MISS_F: int = 30
var spar_misses: int = 0
var spar_mercies: int = 0
var _spar_hits_seen: int = -1
var _spar_last_hit: int = 0
var _spar_busy_was: bool = false
var _spar_swing_t: int = -1
var _mercy_until: int = -1
var _spar_cap: bool = false


func spar_help(tf: int) -> void:
	var seren: SerenSpar = scene.get(&"seren") as SerenSpar
	if seren == null:
		return
	var hits: int = seren.hits_taken_r28 + seren.hits_taken + seren.blocked_hits
	if seren.r59:  # R59T: every blow that landed (opening or guard); no mercy hold (her openings come from her own rhythm)
		hits = seren.r59_blows
	if _spar_hits_seen < 0:
		_spar_hits_seen = hits
		_spar_last_hit = tf
	if hits != _spar_hits_seen:
		_spar_hits_seen = hits
		_spar_last_hit = tf
		spar_misses = 0
		_spar_swing_t = -1
		if _spar_cap:
			_spar_cap = false
	var busy: bool = hero.combat != null and hero.combat.is_busy()
	if busy and not _spar_busy_was:
		_spar_swing_t = tf
	_spar_busy_was = busy
	if _spar_swing_t >= 0 and tf - _spar_swing_t > MISS_F:
		_spar_swing_t = -1
		spar_misses += 1
	if tf - _spar_last_hit >= SPAR_CAP_F and not _spar_cap:
		_spar_cap = true
		var k: Variant = scene.get(&"keys")
		if k is OpeningKeyPrompt:
			(k as OpeningKeyPrompt).show_lesson("attack")
	if spar_misses >= 2 and _mercy_until < 0 and not seren.r59:
		spar_misses = 0
		spar_mercies += 1
		_mercy_until = tf + MERCY_F
		seren.mode = &"guide"
		seren.guide_to(seren.global_position.x)
		_note(int(scene.get(&"cur_room")), "spar mercy")
	if _mercy_until >= 0 and tf >= _mercy_until:
		_mercy_until = -1
		seren.mode = &"spar"


func tick(i: int) -> void:
	ticks += 1
	if Input.is_action_just_pressed(&"attack_a"):  # every attack press, for the behind targets' "one deliberate blow" rule
		_atk_presses.append(Engine.get_physics_frames())
		if _atk_presses.size() > 64:
			_atk_presses.pop_front()
	if i < 0 or i >= rooms.size() or (gates[i] as R58Gate).is_open():
		return
	_track_ground(i)
	if stepped(i):  # R59T: the R59 table: judged by the step
		# R61O begin
		if has_tab_step(i):
			_tab_watch(i)
		if _fs_tick(i):
			return
		# R61O end
		_tick_judge(i)
		return
	match room_id(i):
		"move":
			_tick_move(i)
		"jump":
			_tick_jump(i)
		"jump_across":
			_tick_across(i)
		"hold_jump":
			_tick_hold(i)
		"drop":
			_tick_drop(i)
		"attack", "weapon":
			_tick_struck(i)
		"combo":
			_tick_combo(i)
		"exam2":
			_tick_exam2(i)
		"course":
			_tick_course(i)
		"air_attack":
			_tick_air(i)
		"dash":
			_tick_dash(i)
		"parry":
			_tick_parry(i)
		"exam":
			_tick_exam(i)
		"touch":
			_tick_touch(i)
		"special":
			_tick_special(i)


func _hx(i: int) -> float:
	return hero.global_position.x - x0(i)


func _track_ground(_i: int) -> void:
	if not hero.is_on_floor():
		return
	var y: float = hero.global_position.y
	if is_nan(_ground_y) or absf(y - _ground_y) > LAND_EPS:
		_prev_ground_y = _ground_y
		_ground_y = y


# lesson 1 MOVE: his centre inside the lit Mark, speed < 20 px/s for 6 ticks
func _tick_move(i: int) -> void:
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return
	var m: R58Trainers.Mark = piece(i, String(cs[0])) as R58Trainers.Mark
	if hero.state == &"stagger":
		_still_f = 0
		return
	if m != null and hero.is_on_floor() and m.contains_x(hero.global_position.x) and absf(hero.velocity.x) < STILL_SPEED:
		_still_f += 1
		if _still_f >= STILL_F:
			_still_f = 0
			_step_done(i, "stood")
	else:
		_still_f = 0


# lesson 2 JUMP: on the LIT block's top; then the log passes under him in the air
func _tick_jump(i: int) -> void:
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return
	var pid: String = String(cs[0])
	if pid == "log":
		var lg: R58Trainers.Log = logs[i] as R58Trainers.Log
		if lg != null and lg.phase == &"roll":
			var hx: float = hero.global_position.x
			var air: bool = not hero.is_on_floor() and hero.global_position.y <= floor_of(i) - AIR_FEET_PX
			if lg.x_prev > hx and lg.global_position.x <= hx and air:
				_step_done(i, "log under him")
		return
	var m: R58Trainers.Mark = piece(i, pid) as R58Trainers.Mark
	if m != null and hero.is_on_floor() and absf(hero.global_position.y - m.global_position.y) <= LAND_EPS and m.contains_x(hero.global_position.x):
		if m.has_meta(&"from_y") and (is_nan(_prev_ground_y) or absf(_prev_ground_y - float(m.get_meta(&"from_y"))) > LAND_EPS):
			return  # block to block: his last ground must be the other block's top, not the floor
		_step_done(i, "landed")


# lesson 3 JUMP ACROSS: a crossing of the lit pit in the lit direction (the side he last stood on, then the far lip)
func _tick_across(i: int) -> void:
	var cs: Array = cur_step(i)
	if cs.is_empty() or not hero.is_on_floor():
		return
	var m: R58Trainers.Piece = piece(i, String(cs[0]))
	if m == null:
		return
	var pit: Array = m.get_meta(&"pit") as Array
	var dir: int = int(m.get_meta(&"dir"))
	var key: String = "%d_%d" % [int(pit[0]), int(pit[1])]
	var hx: float = _hx(i)
	var side: int = 0
	if hx < float(pit[0]):
		side = -1
	elif hx > float(pit[1]):
		side = 1
	if side == 0:
		return
	var was: int = int(_side.get(key, 0))
	_side[key] = side
	if was == -dir and side == dir:
		_step_done(i, "crossed")


# lesson 4 HOLD JUMP: a landing on the lit ledge that rose >= 88 px over the ground he left (and first: his head touches the high lamp)
func _tick_hold(i: int) -> void:
	var cs: Array = cur_step(i)
	if not cs.is_empty() and String(cs[0]) == "H0":
		var hm: R58Trainers.Mark = piece(i, "H0") as R58Trainers.Mark
		if hm != null and not hero.is_on_floor() and hero.global_position.y - 48.0 <= hm.global_position.y + 2.0 and absf(hero.global_position.x - hm.global_position.x) <= hm.w * 0.5 + 6.0:
			_step_done(i, "head touched the high lamp")
		return
	if cs.is_empty() or not hero.is_on_floor():
		return
	var m: R58Trainers.Piece = piece(i, String(cs[0]))
	if m == null:
		return
	var top: float = float(m.get_meta(&"top"))
	var hx: float = _hx(i)
	if absf(hero.global_position.y - top) > LAND_EPS or hx < float(m.get_meta(&"x0")) - 6.0 or hx > float(m.get_meta(&"x1")) + 6.0:
		return
	if not is_nan(_prev_ground_y) and _prev_ground_y - top >= RISE_MIN and absf(_ground_y - top) <= LAND_EPS:
		_step_done(i, "rose %d" % int(_prev_ground_y - top))


# lesson 5 DROP: each layer is solid except its trapdoor, so reaching the next layer down IS the drop through the lit trapdoor
func _tick_drop(i: int) -> void:
	if not hero.is_on_floor():
		return
	var levels: Array[float] = []
	for l: Variant in (rooms[i] as Dictionary).get("layers", []) as Array:
		levels.append(float((l as Dictionary).get("y", 0)))
	levels.append(floor_of(i))
	var y: float = hero.global_position.y
	for k: int in levels.size():
		if absf(y - levels[k]) <= LAND_EPS and k == step_i[i] + 1:
			_step_done(i, "dropped to %d" % int(levels[k]))
			return


# lesson 6 ATTACK (and later the struck lessons): a blow lands on the LIT piece
func _tick_struck(i: int) -> void:
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return
	var p: R58Trainers.Struck = piece(i, String(cs[0])) as R58Trainers.Struck
	if p != null and p.hits > 0 and p.last_hit_tick >= 0:
		p.hits = 0
		if room_id(i) == "weapon" and String(cs[0]) == "T2" and not behind_ok(p):
			_note(i, "T2 struck by a mashed blow: not counted")
		else:
			_step_done(i, "struck")
	# blows on unlit pieces do not count (and are forgotten)
	for pid: String in (pieces[i] as Dictionary).keys():
		var q: R58Trainers.Piece = (pieces[i] as Dictionary)[pid] as R58Trainers.Piece
		if q is R58Trainers.Struck and q != p:
			(q as R58Trainers.Struck).hits = 0


# ------------------------------------------------------------------ lessons 7-14
const STRING_GAP_F: int = 40  ## lesson 7: each blow of a string at most this many ticks after the last
const PARRY_EARLY_F: int = 20  ## lesson 10: the first F after the gold lamp lit must be within this many ticks of the swing
const PARRY_CLEAN_F: int = 20  ## ... and F not pressed in the 20 ticks before the lamp lit (finding 4)
const SPECIAL_F: int = 90  ## lesson 14: a hit this soon after a special started is the special's
const EARN_MIN: int = 20  ## lesson 14: mana earned by hits (+5) or parries (+10) since the last special
var _string: int = 0
var _last_blow: int = -1000
var _dashed: bool = false
var _first_f: int = -1  ## lesson 10: the input tick of the first F after the gold lamp lit
var _lamp_in: int = 0
var _last_f_press: int = -1
var _strike_in: int = -1
var _pre_ok: bool = false
var _beat_seen: int = -1
var _special_seen: int = 0
var _special_t: int = -1000
var _hits0: int = 0
var _parries0: int = 0
var _on_layer: bool = false
var _db_prev_x: float = 0.0
var _db_hits0: int = 0


## Lesson 13's targets: placed from the weapon's reach once the class is known (sword close, magic and bow at range; all on the ground).
func _reach_x(d: Dictionary) -> float:
	var reach: float = 260.0 if Story.picked in [&"magic", &"bow"] else 44.0
	var k: float = float(d.get("reach", 0.6))
	var base: float = 300.0
	if bool(d.get("behind", false)):
		return base - 160.0
	return clampf(base + reach * k * (1.0 if reach > 60.0 else 2.0), 220.0, 590.0)


## Re-place lesson 13's targets once the pick is made (the scene calls it as the class rooms start); its RedBag hangs over T5.
func place_class(i: int) -> void:
	var t5: R58Trainers.Piece = piece(i, "T5")
	var bag: R58Trainers.RedBag = bags[i] as R58Trainers.RedBag
	if t5 != null and bag != null:
		bag.pivot.x = x0(i) + _reach_x({"reach": 0.7})
	for t: Variant in (rooms[i] as Dictionary).get("things", []) as Array:
		var d: Dictionary = t as Dictionary
		var p: R58Trainers.Piece = piece(i, String(d.get("id", "")))
		if p != null and d.has("reach"):
			p.position.x = _reach_x(d)
			if p is R58Trainers.Pulley:
				(p as R58Trainers.Pulley).reset_phase()


func _tick_combo(i: int) -> void:
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return
	for pid: String in (pieces[i] as Dictionary).keys():  # blows on the post that is not lit are forgotten
		var q: R58Trainers.Piece = (pieces[i] as Dictionary)[pid] as R58Trainers.Piece
		if q is R58Trainers.Struck and pid != String(cs[0]) and (q as R58Trainers.Struck).hits > 0:
			(q as R58Trainers.Struck).hits = 0
			_string = 0
	var post: R58Trainers.Struck = piece(i, String(cs[0])) as R58Trainers.Struck
	if post == null or post.hits <= 0:
		return
	post.hits = 0
	var facing_ok: bool = signf(post.global_position.x - hero.global_position.x) == float(hero.facing)
	if post.tick - _last_blow <= STRING_GAP_F and facing_ok:
		_string += 1
	else:
		_string = 1 if facing_ok else 0
		# R61O begin
		if stepped(i) and facing_ok and _presses_in(_atk_presses, 40) <= 2:
			_fs_try(i, "a blow on the post, no string")
		# R61O end
	_last_blow = post.tick
	if _string >= 3:
		_string = 0
		_step_done(i, "string of 3")
	if hero.state == &"stagger":
		_string = 0


var _pair_hits: Dictionary = {}


func _tick_air(i: int) -> void:
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return
	if String(cs[0]) == "S5":  # two sacks in ONE jump: both struck from the air before he lands
		if hero.is_on_floor():
			_pair_hits.clear()
		for pid: String in ["S5a", "S5b"]:
			var sk: R58Trainers.Sack = piece(i, pid) as R58Trainers.Sack
			if sk != null and sk.hits > 0:
				if sk.last_air:
					_pair_hits[pid] = true
				sk.hits = 0
		if _pair_hits.size() >= 2:
			_pair_hits.clear()
			_step_done(i, "two sacks in one jump")
		return
	for pid: String in (pieces[i] as Dictionary).keys():
		var q: R58Trainers.Piece = (pieces[i] as Dictionary)[pid] as R58Trainers.Piece
		if q is R58Trainers.Sack:
			var sk: R58Trainers.Sack = q as R58Trainers.Sack
			if sk.hits > 0:
				var ok: bool = pid == String(cs[0]) and sk.last_air and (pid != "S2" or room_id(i) != "air_attack" or behind_ok(sk))  # the sack behind him: one deliberate blow (random blows never count)
				if ok and stepped(i) and not deliberate_ok(sk):  # R59T (N4, the critic's 6): every air step: one deliberate press (a mash never counts)
					ok = false
					_note(i, "%s struck by a mashed air blow: not counted" % pid)
					# R61O begin
					if _presses_in(_atk_presses, 60) <= 2:
						_fs_try(i, "air blow on %s" % pid)
					# R61O end
				sk.hits = 0
				if ok:
					_step_done(i, "air blow")
					return


func _tick_dash(i: int) -> void:
	var cs0: Array = cur_step(i)
	var bag2: R58Trainers.RedBag = piece(i, "bag2") as R58Trainers.RedBag
	if bag2 != null:
		bag2.arm(not cs0.is_empty() and String(cs0[0]) == "DB")
	if not cs0.is_empty() and String(cs0[0]) == "DB":
		var m: R58Trainers.Piece = piece(i, "DB")
		var mx: float = m.global_position.x
		if _db_prev_x < mx and hero.global_position.x >= mx and hero.state == &"dash" and bag2 != null and bag2.phase == &"swing" and bag2.hits_given == _db_hits0:
			_step_done(i, "dashed past the swinging bag")
		if bag2 != null and bag2.hits_given != _db_hits0 and hero.global_position.x < mx:
			_db_hits0 = bag2.hits_given  # hit on the way: try again
		_db_prev_x = hero.global_position.x
		return
	if hero.state == &"dash" and not hero.is_on_floor():
		_dashed = true
	if hero.is_on_floor():
		var cs: Array = cur_step(i)
		if not cs.is_empty():
			var m: R58Trainers.Piece = piece(i, String(cs[0]))
			var pit: Array = m.get_meta(&"pit") as Array
			var dir: int = int(m.get_meta(&"dir"))
			var key: String = "%d_%d" % [int(pit[0]), int(pit[1])]
			var hx: float = _hx(i)
			var side: int = -1 if hx < float(pit[0]) else (1 if hx > float(pit[1]) else 0)
			if side != 0:
				var was: int = int(_side.get(key, 0))
				_side[key] = side
				if was == -dir and side == dir and _dashed:
					_step_done(i, "dashed across")
		if hero.state != &"dash":
			_dashed = false


## Lesson 10 (and the exam's gold part): a perfect parry of the gold beat, F NOT pressed in the 20 ticks before the lamp lit, and the first F
## after the lamp within PARRY_EARLY_F ticks of the swing (a mash never counts: finding 4).
func _gold_rep(gp: R58Trainers.GoldPost) -> bool:
	var it: int = Engine.get_physics_frames()
	if Input.is_action_just_pressed(&"parry"):
		_last_f_press = it  # F seen here, before the hero's combat consumes it
	if gp.beat_n != _beat_seen and gp.phase == &"tell" and gp.phase_f <= 1:
		_beat_seen = gp.beat_n
		_pre_ok = _last_f_press < 0 or it - _last_f_press > PARRY_CLEAN_F  # never pressed, or not in the 20 ticks before the lamp
		_lamp_in = it
		_first_f = -1
		_strike_in = -1
		gp.parried = false
	if gp.phase == &"swing" and _strike_in < 0:
		_strike_in = it
	if _first_f < 0 and _last_f_press > _lamp_in:
		_first_f = _last_f_press  # the first F after the gold lamp lit
	if gp.parried and gp.phase in [&"swing", &"recover"] and _beat_seen == gp.beat_n:
		_beat_seen = -2  # judged once
		var strike: int = _strike_in if _strike_in >= 0 else it
		var in_window: bool = _first_f >= 0 and strike - _first_f <= PARRY_EARLY_F
		_note(int(scene.get(&"cur_room")), "gold beat: pre_ok %s first %d strike %d" % [_pre_ok, _first_f, strike])
		return _pre_ok and in_window
	return false


func _tick_parry(i: int) -> void:
	var gp: R58Trainers.GoldPost = piece(i, "gold") as R58Trainers.GoldPost
	if gp == null:
		return
	gp.set_active(true)
	gp.tell_f = 60 if reps[i] == 0 else 42
	gp.red_first = pressure(i)
	if _gold_rep(gp):
		_step_done(i, "parried")


func _tick_exam(i: int) -> void:
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return
	var step: String = String(cs[0])
	var gp: R58Trainers.GoldPost = piece(i, "gold") as R58Trainers.GoldPost
	if gp != null:
		gp.set_active(step == "gold")
		gp.tell_f = 42
		gp.red_first = true  # the exam's pressure: a red sweep, then the gold beat
	match step:
		"S":
			var sk: R58Trainers.Sack = piece(i, "S") as R58Trainers.Sack
			if sk != null and sk.hits > 0:
				var ok: bool = sk.last_air
				sk.hits = 0
				if ok:
					_step_done(i, "air blow over the pit")
		"drop":
			var ld: Dictionary = ((rooms[i] as Dictionary).get("layers", [{}]) as Array)[0] as Dictionary
			var lay: float = float(ld.get("y", 232))
			var lx0: float = float(ld.get("x0", 340))
			var lx1: float = float(ld.get("x1", 616))
			if hero.is_on_floor() and absf(hero.global_position.y - lay) <= LAND_EPS and _hx(i) > lx0 and _hx(i) < lx1:
				_on_layer = true
			if _on_layer and hero.is_on_floor() and absf(hero.global_position.y - floor_of(i)) <= LAND_EPS and _hx(i) > lx0 and _hx(i) < lx1:
				_on_layer = false
				_step_done(i, "dropped into the pocket")
		"gold":
			if gp != null and _gold_rep(gp):
				_step_done(i, "parried in the pocket")


func _tick_special(i: int) -> void:
	_special_judge(i, reps[i] == 0)


## The special's judge (R59T: split out of _tick_special so the R59 class room, where the special is the 2nd and 3rd lamp, can say which
## special is free): `free_first` = this special needs no mana earned first (the full bar).
func _special_judge(i: int, free_first: bool) -> void:
	var ip: R58Trainers.IronPost = piece(i, "iron") as R58Trainers.IronPost
	# R63W begin: C4: the lit iron is the step's own (one per weapon); a blow from another weapon in hand does not count on it
	var cs63: Array = cur_step(i)
	if not cs63.is_empty() and String(cs63[0]).begins_with("iron_"):
		ip = piece(i, String(cs63[0])) as R58Trainers.IronPost
		if ip != null and ip.has_meta(&"weapon") and hero.combat != null and hero.combat.weapon != StringName(ip.get_meta(&"weapon")):
			ip.hits = 0
	# R63W end
	var gp: R58Trainers.GoldPost = piece(i, "gold") as R58Trainers.GoldPost
	if gp != null:
		gp.set_active(reps[i] >= 1)  # the quick refill: its gold beat (+10 a parry) once the bar is spent
		gp.tell_f = 42
	var mm: ManaMomentum = hero.combat.momentum if hero.combat != null else null
	if hero.combat.specials != _special_seen:
		_special_seen = hero.combat.specials
		_special_t = ip.tick if ip != null else 0
	# R61O begin: N4: a charged special (the beam, the plasma shot) is in flight from its RELEASE: the window counts from there
	if ip != null and bool(hero.combat.get(&"_special_charge")) and _special_t > -1000:
		_special_t = ip.tick
	# R61O end
	if ip == null or ip.hits <= 0:
		return
	ip.hits = 0
	var is_special: bool = ip.tick - _special_t <= SPECIAL_F
	if not is_special:
		return  # a blow that is not a special: the dull spark only
	var earned: int = earned_since(i)
	# R61O begin: N4 (GG 1 Dec: "wont let you through after you special attack and parry"): ANY special that lands on the lit iron lights its
	# lamp, whatever paid the bar. The earned rule (>= EARN_MIN by hits / parries since the last special) refused a person who waited for the
	# bar (a standing trickle, a parry at a full bar pays nothing) with nothing on screen (tools/r61o/repro.py n4: 3 refused specials, 58 s).
	free_first = true
	# R61O end
	if free_first or earned >= EARN_MIN:
		ip.break_band()
		_mark_earned(i)
		_special_t = -1000
		_step_done(i, "special (earned %d)" % earned)
		if bool((rooms[i] as Dictionary).get("r63_rmb", false)):  # R63W: C4: the bar full again for the next weapon's special (the lesson is the right click, not the mana)
			r63_full_bar()
	else:
		_note(i, "special paid by waiting (earned %d): no band" % earned)


## Lesson 11 TOUCH: the interact key pressed while he stands at the LIT thing (on its level). Read with Input.is_action_just_pressed in this
## tick (before any other reader consumes it).
func _tick_touch(i: int) -> void:
	if not Input.is_action_just_pressed(&"interact") or TalkKey.world_blocked():  # Run 59 F (N13): a Q press that moves a line on belongs to the line
		return
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return
	var u: R58Trainers.UseThing = piece(i, String(cs[0])) as R58Trainers.UseThing
	if u != null and hero.is_on_floor() and u.near(hero.global_position.x, hero.global_position.y):
		u.use(hero)
		if u.used >= int(u.get_meta(&"turns", 1)):  # a crank wants three turns (three presses): a new shape of the same key
			_step_done(i, "used %s" % u.kind)


## Mana earned since the last special (finding 3): the story's paid hits (+5, a real foe only) and paid parries (+10), read from
## ManaMomentum (scarce_hits / parries_paid, never a lamp). Outside the story's scarce mana (a headless tool run) the Hollow's own hits and
## the GoldPost's parries stand in for them.
var _hollow0: int = 0
var _gold0: int = 0


# R63W begin
var _r63_cap_shot: int = 0  ## the gold shot the F cap was last shown for


func r63_full_bar() -> void:
	if hero != null and hero.combat != null:
		hero.combat.mana = hero.combat.mana_max


# R63W end
func earned_since(i: int) -> int:
	var mm: ManaMomentum = hero.combat.momentum if hero.combat != null else null
	if mm != null and ManaMomentum.scarce():
		return (mm.scarce_hits - _hits0) * 5 + (mm.parries_paid - _parries0) * 10
	var ho: R58Hollow = hollows[i] as R58Hollow
	var gp: R58Trainers.GoldPost = piece(i, "gold") as R58Trainers.GoldPost
	return ((ho.hits if ho != null else 0) - _hollow0) * 5 + ((gp.parries if gp != null else 0) - _gold0) * 10


func _mark_earned(i: int) -> void:
	var mm: ManaMomentum = hero.combat.momentum if hero.combat != null else null
	if mm != null:
		_hits0 = mm.scarce_hits
		_parries0 = mm.parries_paid
	var ho: R58Hollow = hollows[i] as R58Hollow
	var gp: R58Trainers.GoldPost = piece(i, "gold") as R58Trainers.GoldPost
	_hollow0 = ho.hits if ho != null else 0
	_gold0 = gp.parries if gp != null else 0


## The second exam (before the spar): one blow on the target, a string on the post, an air blow on the sack, a parry of the GoldPost (red first).
func _tick_exam2(i: int) -> void:
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return
	var step: String = String(cs[0])
	var gp: R58Trainers.GoldPost = piece(i, "gold") as R58Trainers.GoldPost
	if gp != null:
		gp.set_active(step == "gold")
		gp.tell_f = 42
		gp.red_first = true
	match step:
		"T":
			_tick_struck(i)
		"post":
			_tick_combo(i)
		"S":
			_tick_air(i)
		"gold":
			if gp != null and _gold_rep(gp):
				_step_done(i, "parried")


## The COURSE (the movement exam, before the exam): the high lamp touched by his head, a landing on the block top that rose >= 88 px,
## the drop through its trapdoor onto the floor, a dash crossing of the pit (under the RedBag).
func _tick_course(i: int) -> void:
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return
	match String(cs[0]):
		"H":
			var hm: R58Trainers.Mark = piece(i, "H") as R58Trainers.Mark
			if hm != null and not hero.is_on_floor() and hero.global_position.y - 48.0 <= hm.global_position.y + 2.0 and absf(hero.global_position.x - hm.global_position.x) <= hm.w * 0.5 + 6.0:
				_step_done(i, "head touched the high lamp")
		"K":
			var m: R58Trainers.Piece = piece(i, "K")
			var top: float = float(m.get_meta(&"top"))
			var hx: float = _hx(i)
			if hero.is_on_floor() and absf(hero.global_position.y - top) <= LAND_EPS and hx >= float(m.get_meta(&"x0")) - 6.0 and hx <= float(m.get_meta(&"x1")) + 6.0:
				if not is_nan(_prev_ground_y) and _prev_ground_y - top >= RISE_MIN:
					_step_done(i, "up the block")
		"D":
			var dm: R58Trainers.Piece = piece(i, "D")
			var lay: float = dm.global_position.y
			if hero.is_on_floor() and absf(hero.global_position.y - lay) <= LAND_EPS:
				_on_layer = true
			if _on_layer and hero.is_on_floor() and absf(hero.global_position.y - floor_of(i)) <= LAND_EPS and _hx(i) > 240.0 and _hx(i) < 400.0:
				_on_layer = false
				_step_done(i, "down the trapdoor")
		"P":
			if hero.state == &"dash" and not hero.is_on_floor():
				_dashed = true
			if hero.is_on_floor():
				var hx2: float = _hx(i)
				var side: int = -1 if hx2 < 400.0 else (1 if hx2 > 580.0 else 0)
				if side != 0:
					var was: int = int(_side.get("course", 0))
					_side["course"] = side
					if was == -1 and side == 1 and _dashed:
						_step_done(i, "dashed across")
				if hero.state != &"dash":
					_dashed = false


## The behind targets (the weapon room's T2, the air room's S2; the lead 15:06): a blow counts when it was aimed with the pointer or the
## stick, OR when he faced the target (turned by the keys: facing follows movement when the mouse is still) and pressed attack ONCE: no
## other attack press in the 20 ticks before the press that struck it. A deliberate player turns and strikes once; a masher strikes every
## 4-8 ticks. A keyboard-only player (J) can always open it.
const DELIBERATE_F: int = 20
var _atk_presses: Array[int] = []


func behind_ok(p: R58Trainers.Struck) -> bool:
	if p.last_aimed:
		return true
	if not p.last_facing:
		return false
	var blow: int = -1
	for f: int in _atk_presses:
		if f <= p.last_hit_frame:
			blow = f
	if blow < 0:
		return true
	for f: int in _atk_presses:
		if f < blow and blow - f <= DELIBERATE_F:
			return false
	return true


# R59T begin: the R59 table's judges (docs/goal59/TUTORIAL_PASS.md): one per step kind, the Run 58 judges reused where they fit.
const HERO_HALF_W: float = 6.0  ## his feet's half width: a plate counts while his feet overlap its DRAWN width (N3)
const STAND_F: int = 2  ## N3: a stop on a plate counts after 2 still ticks (Run 58: 6), so a run-through never lights it (the critic's 10)
var _drop_from: float = NAN  ## the DROP room: the layer y he stood on over the lit trapdoor last tick


func _clear_step_state() -> void:
	_still_f = 0
	_side.clear()
	_string = 0
	_last_blow = -1000
	_dashed = false
	_pair_hits.clear()
	_on_layer = false
	_drop_from = NAN
var _f_presses: Array[int] = []  ## physics frames of the last F presses (the parry room: the first F after the throw is the one judged)
var _ended_seen: Dictionary = {}  ## thrower -> its shots_ended count already judged
var meter: Dictionary = {}  ## the parry room's timing bar: {rel, result, frame, window}


func _tick_judge(i: int) -> void:
	if Input.is_action_just_pressed(&"parry"):
		_f_presses.append(Engine.get_physics_frames())
		if _f_presses.size() > 16:
			_f_presses.pop_front()
	_tick_throwers(i)
	# R63W begin: the readers (round 1, PARRY 0 of 3 sure: "one F sign and one tiny orange dot"): when the gold shot comes within reach the F cap
	# stands by his feet: WHAT to press and WHEN, the moment it matters
	if judge_of(i) == "parry" and bool(R63Yard.on()):
		var th63: R58Trainers.Thrower = piece(i, String(cur_step(i)[0])) as R58Trainers.Thrower if not cur_step(i).is_empty() else null
		if th63 != null and th63.shot != null and is_instance_valid(th63.shot) and not th63.shot.returned and th63.shot.get_instance_id() != _r63_cap_shot:
			if absf(th63.shot.global_position.x - hero.global_position.x) <= 120.0:
				_r63_cap_shot = th63.shot.get_instance_id()
				FootCaps.show_for(hero, "parry")
	# R63W end
	match judge_of(i):
		"stand":
			_tick_stand(i)
		"land", "log":
			_tick_jump(i)
		"cross":
			_tick_across(i)
		"rise":
			_tick_hold(i)
		"drop":
			_tick_drop59(i)
		"strike":
			_tick_struck(i)
		"string":
			_tick_combo(i)
		"air":
			_tick_air(i)
		"dash":
			_tick_dash(i)
		"parry":
			_tick_shot(i)
		"use":
			_tick_touch(i)
		"special":
			_special_judge(i, _specials_before(i) == 0)
		# R60O begin
		"felled":
			_tick_felled(i)
		# R60O end
		# R61O begin
		"tab":
			_tick_tab(i)
		# R61O end


## N3: a plate counts on the tick he stops with his feet on its drawn width (no 6-tick wait; Run 58 asked his CENTRE inside and 6 still ticks).
func _tick_stand(i: int) -> void:
	var cs: Array = cur_step(i)
	if cs.is_empty() or hero.state == &"stagger":
		return
	var m: R58Trainers.Mark = piece(i, String(cs[0])) as R58Trainers.Mark
	if m != null and hero.is_on_floor() and absf(hero.global_position.x - m.global_position.x) <= trigger_half_w(m) and absf(hero.velocity.x) < STILL_SPEED:
		_still_f += 1
		if _still_f >= STAND_F:
			_still_f = 0
			_step_done(i, "stood")
	else:
		_still_f = 0


## Half the width a plate answers to: its drawn width (lane Y's meta drawn_w, else its w) plus his feet's half width.
static func trigger_half_w(m: R58Trainers.Mark) -> float:
	return maxf(m.w, float(m.get_meta(&"drawn_w", m.w))) * 0.5 + HERO_HALF_W


## N3: the DROP room: a landing on the next layer counts on that tick; Down held with his feet on the lit trapdoor's drawn width but his body
## partly on the solid layer beside it steps him onto the trapdoor (<= 12 px), so the hero's own drop answers on the next tick.
func _tick_drop59(i: int) -> void:
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return
	var m: R58Trainers.Mark = piece(i, String(cs[0])) as R58Trainers.Mark
	if m == null:
		return
	var dx: float = hero.global_position.x - m.global_position.x
	var on_door_line: bool = absf(hero.global_position.y - m.global_position.y) <= LAND_EPS
	if not is_nan(_drop_from) and not hero.is_on_floor():
		if hero.global_position.y > _drop_from + 1.0 and absf(dx) <= m.w * 0.5 + HERO_HALF_W:
			_drop_from = NAN
			# R60S begin
			R60Sfx.play(&"plank_drop")  # lane S: Down took him through the lit plank
			# R60S end
			_step_done(i, "dropped through")  # the lamp on the drop's first ticks, not at the landing
		return
	if hero.is_on_floor():
		_drop_from = m.global_position.y if on_door_line and absf(dx) <= m.w * 0.5 + HERO_HALF_W else NAN
	if not hero.is_on_floor() or not on_door_line or not hero.input.down_held():
		return
	var inner: float = m.w * 0.5 - HERO_HALF_W - 2.0  # 2 px inside: touching the solid layer's edge still made it his floor collider
	if absf(dx) > inner and absf(dx) <= m.w * 0.5 + HERO_HALF_W:
		hero.global_position.x = m.global_position.x + clampf(dx, -inner, inner)  # straddling the door's edge: onto the door (<= 12 px)
		_note(i, "drop: stepped onto the trapdoor")


func _specials_before(i: int) -> int:
	var n: int = 0
	var st: Array = steps_of(i)
	for k: int in mini(step_i[i], st.size()):
		if (st[k] as Array).size() > 2 and String((st[k] as Array)[2]) == "special":
			n += 1
	return n


## The throwers of room i: the parry room's throws while its gate is shut (red first on the pressure beat; the first shot the slowest); the
## class room's once `after` lamps are lit (its gold shot is the quick refill: a parry pays +10).
func _tick_throwers(i: int) -> void:
	for p: Variant in (pieces[i] as Dictionary).values():
		if not (p is R58Trainers.Thrower):
			continue
		var th: R58Trainers.Thrower = p as R58Trainers.Thrower
		var on: bool = (th.after > 0 and reps[i] >= th.after) or (th.after <= 0 and judge_of(i) == "parry")
		th.set_active(on and not (gates[i] as R58Gate).is_open())
		th.red_first = th.after <= 0 and pressure(i)
		th.speed = 1.5 if reps[i] == 0 else 2.0


## N5: a rep = he sent the gold shot back with his guard (perfect OR late ticks: the lead 20:37) and pressed F at most twice since the throw
## (one early miss forgiven; a mash never counts). The lamp lights on the tick it goes back. Every judged gold shot is TOLD on the timing bar
## (meter): where his press fell against the moment the shot reached him.
var _returns_seen: Dictionary = {}
var _tell_at: int = -1
const LATE_LOOK_F: int = 24


func _tick_shot(i: int) -> void:
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return
	var th: R58Trainers.Thrower = piece(i, String(cs[0])) as R58Trainers.Thrower
	if th == null:
		return
	if th.returns != int(_returns_seen.get(th, 0)):
		_returns_seen[th] = th.returns
		var pr: Array[int] = _presses_since(th.last_throw_frame, th.last_return_frame)
		var used: int = pr.back() if not pr.is_empty() else th.last_return_frame
		meter = {"rel": used - th.last_return_frame, "result": "back", "frame": Engine.get_physics_frames(), "presses": pr.size()}
		_note(i, "shot back presses %d rel %d" % [pr.size(), used - th.last_return_frame])
		if pr.size() <= 2:
			_step_done(i, "sent the shot back")
		return
	if th.shots_ended != int(_ended_seen.get(th, 0)):
		_ended_seen[th] = th.shots_ended
		if th.last_gold and th.last_result != &"back":
			_tell_at = th.last_contact_frame + LATE_LOOK_F  # a press just after it hit him is shown too: told LATE_LOOK_F ticks later
		return
	if _tell_at >= 0 and Engine.get_physics_frames() >= _tell_at:
		_tell_at = -1
		var pr2: Array[int] = _presses_since(th.last_throw_frame, th.last_contact_frame + LATE_LOOK_F)
		var first: int = pr2[0] if not pr2.is_empty() else -1
		meter = {"rel": (first - th.last_contact_frame) if first >= 0 else 999, "result": String(th.last_result), "frame": Engine.get_physics_frames(), "presses": pr2.size()}
		_note(i, "shot %s presses %d rel %s" % [th.last_result, pr2.size(), str(meter["rel"])])
		# R61O begin
		if pr2.size() >= 1 and pr2.size() <= 2:
			_fs_try(i, "parry pressed, shot %s" % th.last_result)
		# R61O end


## The hero's guard in ticks (the perfect + the late window): any F in these ticks before the shot reaches him sends it back.
static func guard_ticks() -> int:
	if HeroCombat.parry_v10():
		return roundi(F2Tunables.get_f(&"parry_perfect_f", 10.0) + F2Tunables.get_f(&"parry_late_f", 12.0))
	return 14


## N4: a blow counts as deliberate when no other attack press came in the DELIBERATE_F ticks before the press that struck (a person presses
## once a jump; the masher every 4-8 ticks). The slow film (tools/r59t/person_air.gd) presses once a jump at 6 / 14 / 22 ticks: it passes.
func deliberate_ok(p: R58Trainers.Struck) -> bool:
	var blow: int = -1
	for f: int in _atk_presses:
		if f <= p.last_hit_frame:
			blow = f
	if blow < 0:
		return true
	for f: int in _atk_presses:
		if f < blow and blow - f <= DELIBERATE_F:
			return false
	return true


func _presses_since(a: int, b: int) -> Array[int]:
	var out: Array[int] = []
	for f: int in _f_presses:
		if f >= a and f <= b:
			out.append(f)
	return out
# R59T end


# R59T begin: N6 (GG: "touch area things are off screen"): every piece a lesson needs, drawn at lane Y's sizes, inside room i's camera view
# (640 x 360) and clear of the HUD's top-left corner (160 x 40). Returns the offenders ("<id> <rect>"); the test asks it of every room.
const HUD_RECT: Rect2 = Rect2(0.0, 0.0, 160.0, 40.0)


static func drawn_rect(p: Node2D) -> Rect2:
	var at: Vector2 = p.global_position
	if p is R58Trainers.RedBag:
		var b: R58Trainers.RedBag = p as R58Trainers.RedBag
		var lo: Vector2 = b.pivot + Vector2(-sin(b.amp) * b.rope - 11.0, 0.0)
		return Rect2(lo, Vector2(sin(b.amp) * b.rope * 2.0 + 22.0, b.rope + 38.0))  # the whole swing, rope included
	if p is R58Trainers.Sack:
		var s: R58Trainers.Sack = p as R58Trainers.Sack
		return Rect2(at + Vector2(-9.0 - s.swing, 0.0), Vector2(18.0 + s.swing * 2.0, s.rope + s.size.y))
	if p is R58Trainers.Thrower:
		return Rect2(at + Vector2(-16.0, -51.0), Vector2(31.0, 51.0))
	if p is R58Trainers.IronPost:
		return Rect2(at + Vector2(-17.0, -59.0), Vector2(34.0, 59.0))
	if p is R58Trainers.Struck:
		var h: float = 58.0 if String(p.get_meta(&"kind", "")) == "post" else 41.0
		return Rect2(at + Vector2(-16.0, -h), Vector2(32.0, h))
	if p is R58Trainers.UseThing:
		return Rect2(at + Vector2(-21.0, -42.0), Vector2(42.0, 42.0))
	if p is R58Trainers.Mark:
		var w: float = (p as R58Trainers.Mark).w
		return Rect2(at + Vector2(-w * 0.5, -5.0), Vector2(w, 6.0))
	if p is R58Plate:
		return Rect2(at + Vector2(-44.0, -70.0), Vector2(88.0, 70.0))
	return Rect2(at, Vector2.ONE)


func offscreen(i: int) -> Array[String]:
	var out: Array[String] = []
	var view: Rect2 = Rect2(x0(i), 0.0, 640.0, 360.0)
	var hud: Rect2 = Rect2(view.position + HUD_RECT.position, HUD_RECT.size)
	var things: Array[Node2D] = []
	for p: Variant in (pieces[i] as Dictionary).values():
		if p is Node2D and (p as Node2D).visible:
			things.append(p as Node2D)
	for c: Node in (room_nodes[i] as Node2D).get_children():
		if c is R58Plate:
			things.append(c as Node2D)
	for p: Node2D in things:
		var r: Rect2 = drawn_rect(p)
		if p is R58Trainers.Log:
			continue  # it rolls in from the room's edge by design
		if not view.encloses(r) or r.intersects(hud):
			out.append("%s %s" % [p.name, r])
	return out
# R59T end


# R60O begin
## Run 60 O: the R60 table's living foe: the step counts when ITS Thrall has died (a felled one stays felled through a restart).
func _tick_felled(i: int) -> void:
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return
	var ts: R60ThrallStep = piece(i, String(cs[0])) as R60ThrallStep
	if ts != null and ts.felled:
		_step_done(i, "felled")
# R60O end


# R61O begin
## Run 61 O (N4: "a room that has been pressed in for 20 s with every move done opens anyway (a fail-safe) and logs it"): a step of the
## R59 / R60 table that has been lit FAILSAFE_F ticks with at least FAILSAFE_TRIES tries counts anyway, logged ("R61O FAILSAFE" printed,
## the lessons' events, Story.log "r61o_failsafe:<room>:<step>", failsafe_log). A try = the step's move done AT its lit piece by a
## deliberate press and refused by its judge's timing rule: a parry pressed once or twice that did not send the gold shot back; an air blow
## on the lit sack refused as mashed with at most two presses in the last second; a blow on the lit post that started no string. A masher
## (many presses) makes no try, so the lazy bots stay stopped (tools/r58t/check.py a). The tries are TRY_GAP_F apart at least.
const FAILSAFE_F: int = 1200
const FAILSAFE_TRIES: int = 2
const TRY_GAP_F: int = 45
static var failsafe_log: Array[String] = []  ## "<room id> <step> <seconds>" per fail-safe (tests)
var _fs_from: Dictionary = {}  ## room -> the lessons' tick its lit step lit
var _fs_tries: Dictionary = {}  ## room -> tries at the lit step
var _fs_last: Dictionary = {}  ## room -> the tick of the last try


func _presses_in(presses: Array[int], frames: int) -> int:
	var now: int = Engine.get_physics_frames()
	var n: int = 0
	for f: int in presses:
		if now - f <= frames:
			n += 1
	return n


func _fs_try(i: int, why: String) -> void:
	if ticks - int(_fs_last.get(i, -100000)) < TRY_GAP_F:
		return
	_fs_last[i] = ticks
	_fs_tries[i] = int(_fs_tries.get(i, 0)) + 1
	_note(i, "try %d: %s" % [int(_fs_tries[i]), why])


## True when the fail-safe lit the step this tick.
func _fs_tick(i: int) -> bool:
	if not _fs_from.has(i):
		_fs_from[i] = ticks
		return false
	if ticks - int(_fs_from[i]) < FAILSAFE_F or int(_fs_tries.get(i, 0)) < FAILSAFE_TRIES:
		return false
	var cs: Array = cur_step(i)
	if cs.is_empty():
		return false
	var secs: float = float(ticks - int(_fs_from[i])) / 60.0
	var line: String = "R61O FAILSAFE room %d %s step %s after %.1f s tries %d" % [i, room_id(i), String(cs[0]), secs, int(_fs_tries.get(i, 0))]
	print(line)
	failsafe_log.append("%s %s %.1f" % [room_id(i), String(cs[0]), secs])
	Story.log.append("r61o_failsafe:%s:%s" % [room_id(i), String(cs[0])])
	_step_done(i, "failsafe after %.1f s, %d tries" % [secs, int(_fs_tries.get(i, 0))])
	return true
# R61O end


# R61O begin
## N18: the Tab step (tutorial58.gd lays it on THE WEAPON with R61 YARD ON). The book pauses the game while it is open, so the watch reads it
## from both sides of the pause: opened = the book open on a tick, or Tab pressed this tick with Tab owned; closed = open seen, now shut.
## Done in any order of the room (opened and closed before the step is lit counts when it lights). tab_opens / tab_closes: tests.
var _tab_open_seen: Dictionary = {}  ## room -> the book was seen open
var _tab_done: Dictionary = {}  ## room -> opened, then closed
var tab_opens: int = 0
var tab_closes: int = 0


func has_tab_step(i: int) -> bool:
	if not stepped(i):
		return false
	for s: Variant in (rooms[i] as Dictionary).get("steps", []) as Array:
		if (s as Array).size() > 1 and String((s as Array)[1]) == "tab":
			return true
	return false


## The Tab book of his HUD (HeroHud.screen), or null.
func tab_screen() -> Node:
	var hud: Node = hero.get_node_or_null(^"HeroHud") if hero != null else null
	var sc: Variant = hud.get(&"screen") if hud != null else null
	return sc as Node if sc is Node and is_instance_valid(sc as Node) else null


func _tab_watch(i: int) -> void:
	var sc: Node = tab_screen()
	var open_now: bool = sc != null and bool(sc.get(&"is_open"))
	if not bool(_tab_open_seen.get(i, false)):
		if open_now or (Kit.has(&"tab") and Input.is_action_just_pressed(&"skills")):
			_tab_open_seen[i] = true
			tab_opens += 1
			_note(i, "tab: the book opened")
		return
	if not open_now and not bool(_tab_done.get(i, false)) and not Input.is_action_just_pressed(&"skills"):
		_tab_done[i] = true
		tab_closes += 1
		_note(i, "tab: the book closed")


func _tick_tab(i: int) -> void:
	if bool(_tab_done.get(i, false)):
		_step_done(i, "the book opened and closed")
# R61O end


# R61O begin
## The readers' round 2 (THE WEAPON: "which of the three ends the room"): in a room with two or more plates, the plate of the CURRENT step is
## marked (meta r61_lit: lane Y's board draws a pulsing opal rim, never gold) until its gate opens. STORY > R61 YARD ON only.
const R61_JUDGE_CAP: Dictionary = {"strike": "attack", "felled": "attack", "string": "combo", "special": "r58_special", "tab": "grimoire", "land": "jump", "log": "jump", "cross": "r56_jump_gap"}


func _r61_plate_lit(i: int) -> void:
	if scene == null or not R61Scope.yard() or not stepped(i):
		return
	var mine: Array[Node] = []
	for p: Variant in scene.get(&"plates") as Array:
		if p is Node and is_instance_valid(p as Node) and int((p as Node).get_meta(&"room", -1)) == i:
			mine.append(p as Node)
	var want: String = String(R61_JUDGE_CAP.get(judge_of(i), ""))
	var open: bool = (gates[i] as R58Gate).is_open()
	for p: Node in mine:
		p.set_meta(&"r61_lit", mine.size() > 1 and want != "" and not open and String(p.get_meta(&"cap", "")) == want)
# R61O end
