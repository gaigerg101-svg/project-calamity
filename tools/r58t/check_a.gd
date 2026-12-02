extends Node
## Run 58 T, check (a) (docs/goal58/TUTORIAL_DESIGN.md v3 section 5): every lazy bot at every room's entry (with that room's Kit), for
## --secs seconds; prints `ROOM n <id> BOT b LAMPS k OPEN 0|1 MUST 0|1` and exits 1 when a bot that must be stopped opened a gate.
## Run by `python tools/r58t/check.py a` (godot_slot, headless, --fixed-fps 60). User args: --rooms=0-5 --bots=rt,tap,mash,ma --secs=40
## --seed=58 --break=<room> (a deliberately broken gate: its counter counts any input; it must turn the check RED: seen red once).

const T58: GDScript = preload("res://rooms/story/tutorial58/tutorial58.gd")
const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"
const BOTS: GDScript = preload("res://tools/r58t/lazy_bots.gd")
## Where the masher (random keys) must be stopped too (section 5); elsewhere its openings are printed and listed, never hidden.
const MASH_MUST: Array[String] = ["hold_jump", "dash", "parry", "touch", "course", "exam", "exam2", "weapon", "special"]
## R59T (the critic's 6): with WORLD > R59 TUTORIAL PASS ON the masher must be stopped in the AIR ATTACK room too (and the merged rooms')
const MASH_MUST59: Array[String] = ["hold_jump", "dash", "parry", "touch", "weapon", "air_attack"]

var jobs: Array[Dictionary] = []
var job: int = -1
var room: Node2D = null
var bot: RefCounted = null
var f: int = 0
var frames: int = 2400
var break_room: int = -1
var results: Array[Dictionary] = []
var red: int = 0
var out_path: String = ""


func _ready() -> void:
	var rooms_a: int = 0
	var rooms_b: int = 5
	var bots: PackedStringArray = PackedStringArray(["rt", "tap", "mash", "ma"])
	var seed_v: int = 58
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--rooms="):
			var r: PackedStringArray = a.trim_prefix("--rooms=").split("-")
			rooms_a = int(r[0])
			rooms_b = int(r[r.size() - 1])
		elif a.begins_with("--bots="):
			bots = a.trim_prefix("--bots=").split(",")
		elif a.begins_with("--secs="):
			frames = int(float(a.trim_prefix("--secs=")) * 60.0)
		elif a.begins_with("--seed="):
			seed_v = int(a.trim_prefix("--seed="))
		elif a.begins_with("--r59="):  # R59T: WORLD > R59 TUTORIAL PASS pinned ON / OFF (the 11-room table)
			R58Lessons.pass59_pin = int(a.trim_prefix("--r59="))
		elif a.begins_with("--break="):
			break_room = int(a.trim_prefix("--break="))
		elif a.begins_with("--out="):
			out_path = a.trim_prefix("--out=")
		# R61O begin: STORY > R61 YARD set for the run (in memory: a headless run never writes the saved F2 file)
		elif a.begins_with("--yard="):
			F2Tunables.persist = false
			F2Tunables.set_value(R61Scope.ROW_YARD, a.trim_prefix("--yard=") == "1")
		# R61O end
	for i: int in range(rooms_a, rooms_b + 1):
		for b: String in bots:
			jobs.append({"room": i, "bot": b, "seed": seed_v + i})
	F2Tunables.persist = false
	_next()


func _next() -> void:
	if room != null:
		room.queue_free()
		room = null
	if bot != null:
		bot.call(&"release")
		bot = null
	job += 1
	if job >= jobs.size():
		_finish()
		return
	var j: Dictionary = jobs[job]
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	T58.set_jump_lesson(int(j["room"]))
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	add_child(room)
	bot = BOTS.new(String(j["bot"]), int(j["seed"]))
	f = 0


func _physics_process(_d: float) -> void:
	if room == null or bot == null:
		return
	f += 1
	if f < 3:
		return  # the room settles (its jump, the camera cut)
	bot.call(&"tick")
	var j: Dictionary = jobs[job]
	var i: int = int(j["room"])
	if i == break_room and f % 30 == 0:
		var g0: R58Gate = (room.get(&"gates") as Array)[i] as R58Gate
		g0.add_rep()  # the deliberately broken counter: any input counts
	if f >= frames:
		var g: R58Gate = (room.get(&"gates") as Array)[i] as R58Gate
		var id: String = String(room.call(&"room_id", i))
		var b: String = String(j["bot"])
		var must: bool = b in ["rt", "tap"] or (b in ["ma", "ma2"] and id != "spar") or (b == "mash" and (MASH_MUST59 if R58Lessons.pass59() else MASH_MUST).has(id))
		var opened: bool = g.is_open()
		if opened and must:
			red += 1
		var line: String = "ROOM %d %s BOT %s LAMPS %d/%d OPEN %d MUST %d" % [i, id, b, g.reps_done, g.reps_needed, 1 if opened else 0, 1 if must else 0]
		print(line)
		results.append({"room": i, "id": id, "bot": b, "lamps": g.reps_done, "need": g.reps_needed, "open": opened, "must": must,
				"restarts": (room.get(&"restarts") as Array)[i]})
		_next()


func _finish() -> void:
	print("CHECK_A %s red=%d cases=%d" % ["GREEN" if red == 0 else "RED", red, results.size()])
	if out_path != "":
		var fa: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify({"red": red, "results": results}, "  "))
			fa.close()
	Kit.force_active = -1
	get_tree().quit(0 if red == 0 else 1)
