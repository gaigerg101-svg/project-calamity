extends Node
## Run 58 T, checks (b) and (c) (docs/goal58/TUTORIAL_DESIGN.md v3 section 5): a bot plays the tutorial from room --from to the gate of room
## --to (default: every lesson before the spar, 0-10; the spar and the class rooms need the story's chain: the walk plays those). The novice
## bot by default; --skilled=1 the skilled one (the walk's tutorial player). Prints each lesson's `R58T lesson n id s`, the restarts, HP at
## the exit, and exits 1 when it does not finish in --max seconds of game time, a restart left its room, or HP at the exit is not full.

const T58: GDScript = preload("res://rooms/story/tutorial58/tutorial58.gd")
const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"

var room: Node2D = null
var bot: RefCounted = null
var f: int = 0
var max_f: int = 20 * 60 * 60
var from_room: int = 0
var to_room: int = 10
var skilled: bool = false
var out_path: String = ""
var cls: String = "sword"
var trace: bool = false
var bot_path: String = ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--from="):
			from_room = int(a.trim_prefix("--from="))
		elif a.begins_with("--to="):
			to_room = int(a.trim_prefix("--to="))
		elif a.begins_with("--skilled="):
			skilled = a.trim_prefix("--skilled=") == "1"
		elif a.begins_with("--max="):
			max_f = int(float(a.trim_prefix("--max=")) * 60.0)
		elif a.begins_with("--out="):
			out_path = a.trim_prefix("--out=")
		elif a == "--trace=1":
			trace = true
		elif a.begins_with("--class="):
			cls = a.trim_prefix("--class=")
		elif a.begins_with("--bot="):  # R59T: another player by path (the person-paced probes: tools/r59t/person_*.gd)
			bot_path = a.trim_prefix("--bot=")
		elif a.begins_with("--r59="):  # R59T: WORLD > R59 TUTORIAL PASS pinned ON / OFF for this run (the 11-room table)
			R58Lessons.pass59_pin = int(a.trim_prefix("--r59="))
	F2Tunables.persist = false
	Story.bot_class = StringName(cls)  # the waking's pick (the walk's --class)
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	T58.set_jump_lesson(from_room)
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	add_child(room)
	var path: String = "res://tools/r58t/skilled_bot.gd" if skilled else "res://tools/r58t/novice_bot.gd"
	if bot_path != "":
		path = bot_path
		skilled = false
	bot = (load(path) as GDScript).new() as RefCounted
	bot.call(&"attach", room)
	if not skilled and from_room > 0 and bot.has_method(&"seed_known"):
		bot.call(&"seed_known", from_room)


func _physics_process(_d: float) -> void:
	if room == null:
		return
	f += 1
	if f < 3:
		return
	if bot_path == "" and (skilled or String(room.get(&"t58")) in ["spar", "greet"]):  # R59T: a --bot= player plays the spar itself
		room.call(&"bot_tick", null)  # the walk's own seam: the scene's skilled bot by path, the inherited spar bot in the ring (the novice too: the spar is a fight)
	else:
		bot.call(&"tick")
	if trace and f % 30 == 0:
		var h: Hero = room.get(&"hero") as Hero
		var ci: int = int(room.get(&"cur_room"))
		var ls: R58Lessons = room.get(&"lessons") as R58Lessons
		var ph: Array[String] = []
		for pid: String in (ls.pieces[ci] as Dictionary).keys():
			var pc: Node = (ls.pieces[ci] as Dictionary)[pid] as Node
			if pc.has_meta(&"phase"):
				ph.append("%s:%s" % [pid, pc.get_meta(&"phase")])
			if pc is R58Trainers.GoldPost:
				var gq: R58Trainers.GoldPost = pc as R58Trainers.GoldPost
				ph.append("parries=%d parried=%s beat=%d seen=%d pre=%s first=%d strike=%d perfect=%d" % [gq.parries, gq.parried, gq.beat_n, ls._beat_seen, ls._pre_ok, ls._first_f, gq.strike_tick, h.combat.perfect_parries])
		var col: String = "-"
		var kc: KinematicCollision2D = h.get_last_slide_collision()
		if kc != null and kc.get_collider() != null:
			col = String((kc.get_collider() as Node).get_path())
		print("SPECIAL specials=%d refused=%d mana=%.0f weapon=%s" % [h.combat.specials, h.combat.refused, h.combat.mana, h.combat.weapon])
		var sr: SerenSpar = room.get(&"seren") as SerenSpar  # R59T: the spar's state
		if sr != null:
			print("SEREN mode=%s state=%s pos=%s r59=%s hp=%d/%d third=%d blows=%d/%d attacks=%d tstage=%s" % [sr.mode, sr.state, sr.global_position.round(), sr.r59, sr.r59_hp, sr.r59_max, sr.r59_third_n, sr.r59_open_blows, sr.r59_guard_blows, sr.r59_attacks, room.get(&"tstage")])
		print("TRACE f=%d room=%d step=%s pos=%s vel=%s floor=%s hp=%d state=%s %s col=%s locked=%s rf=%d t58=%s" % [f, ci, ls.cur_step(ci), h.global_position.round(), h.velocity.round(), h.is_on_floor(), h.hp, h.state, ph, col, h.input.is_locked(), int(room.get(&"_restart_f")), room.get(&"t58")])
	var gates: Array = room.get(&"gates") as Array
	var done: bool = (gates[to_room] as R58Gate).is_open()
	if done or f >= max_f:
		_finish(done)


func rooms_n() -> int:
	return (room.get(&"rooms") as Array).size()


func _finish(done: bool) -> void:
	set_physics_process(false)
	var enter: Array = room.get(&"room_enter_f") as Array
	var open: Array = room.get(&"room_open_f") as Array
	var restarts: Array = room.get(&"restarts") as Array
	var log: Array = room.get(&"restart_log") as Array
	var hero: Hero = room.get(&"hero") as Hero
	var total: float = 0.0
	var lines: Array[Dictionary] = []
	var red: Array[String] = []
	for i: int in range(from_room, to_room + 1):
		var e: int = int(enter[i])
		var o: int = int(open[i])
		var s: float = float(o - e) / 60.0 if e >= 0 and o >= 0 else -1.0
		var gap: float = 0.0
		if i > from_room and int(open[i - 1]) >= 0 and e >= 0:
			gap = float(e - int(open[i - 1])) / 60.0
		total += maxf(s, 0.0) + gap
		lines.append({"room": i, "id": String(room.call(&"room_id", i)), "s": snappedf(s, 0.1), "to_next": snappedf(gap, 0.1), "restarts": int(restarts[i])})
		print("R58T lesson %d %s %.1f (+%.1f) restarts %d" % [i + 1, String(room.call(&"room_id", i)), s, gap, int(restarts[i])])
	for r: Variant in log:
		var d: Dictionary = r as Dictionary
		if int(d.get("back_at", -1)) < 0 or int(d["back_at"]) - int(d["tick"]) > 120:
			red.append("restart over 120 ticks: %s" % [d])
	if not done:
		red.append("did not finish: stopped in room %d" % int(room.get(&"cur_room")))
	# R59T begin: WORLD > R59 TUTORIAL PASS: GG "way too long": the bands of N2 (the whole yard: skilled 105-150 s, novice 210-300 s); no
	# per-lesson floor (Run 58's 12 s bar is retired by his word)
	if R58Lessons.pass59():
		var full: bool = from_room == 0 and to_room >= rooms_n() - 1
		# R63W begin: WORLD > R63 YARD (GG 1 Dec: "remove 2 unessisary tutorial rooms that take too long"): nine rooms, novice under 2:45
		var sk_lo: float = 40.0 if R63Scope.yard() else 105.0
		var nov_lo: float = 90.0 if R63Scope.yard() else 210.0
		var nov_hi: float = 165.0 if R63Scope.yard() else 300.0
		# R63W end
		if full and skilled and (total < sk_lo or total > 150.0):
			red.append("skilled total %.1f s outside %d-150 s" % [total, int(sk_lo)])
		if full and not skilled and (total < nov_lo or total > nov_hi):
			red.append("novice total %.1f s outside %d-%d s" % [total, int(nov_lo), int(nov_hi)])
	# R59T end
	elif skilled:  # the paper's bar (ANSWERS 3): no lesson under 12 s for the skilled bot; the whole yard >= 210 s (a full run only)
		for d: Dictionary in lines:
			if float(d["s"]) >= 0.0 and float(d["s"]) < 12.0 and String(d["id"]) != "spar":
				red.append("lesson %d %s %.1f s < 12 s" % [int(d["room"]) + 1, d["id"], float(d["s"])])
		if from_room == 0 and to_room >= rooms_n() - 1 and total < 210.0:
			red.append("total %.1f s < 210 s" % total)
	elif true:
		if from_room == 0 and to_room >= rooms_n() - 1 and total < 480.0:
			red.append("novice total %.1f s < 480 s" % total)
	if hero.hp < hero.max_hp:
		red.append("HP at the exit %d/%d" % [hero.hp, hero.max_hp])
	var bot_name: String = "SKILLED" if skilled else "NOVICE"
	print("CHECK_B %s %s total %.1f s red=%d %s" % [bot_name, "GREEN" if red.is_empty() else "RED", total, red.size(), red])
	if out_path != "":
		var fa: FileAccess = FileAccess.open(out_path.replace(".json", "_%s.json" % bot_name.to_lower()), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify({"bot": bot_name, "total_s": total, "lessons": lines, "red": red, "events": (room.get(&"lessons") as R58Lessons).events}, "  "))
			fa.close()
	if bot != null:
		bot.call(&"release")
	var sb: Variant = room.get(&"bot")
	if sb is RefCounted and (sb as RefCounted).has_method(&"release"):
		(sb as RefCounted).call(&"release")
	Kit.force_active = -1
	get_tree().quit(0 if red.is_empty() else 1)
