extends Node
## Run 31 F (the lead's B1 walk: stuck on s3's treetop): the Forest room's own bot (ForestRoom.bot_tick, as the walkthrough drives it) from
## s3's floor, walk-first forced ON, god mode; no captures. Prints his position every 30 ticks and where he is after --ticks (default 900).
##   python tools/godot_slot.py --timeout 200 -- --headless --path . res://tools/r31f/climb_probe.tscn -- [--walkfirst=0] [--x=1960]

var r: ForestRoom = null
var _seen: Dictionary = {}


func _ready() -> void:
	var wf: int = 1
	var x0: float = 1960.0
	var ticks: int = 900
	var goal: float = 2340.0
	var scene: String = "res://rooms/forest/forest.tscn"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--walkfirst="):
			wf = int(a.substr(12))
		elif a.begins_with("--x="):
			x0 = float(a.substr(4))
		elif a.begins_with("--scene="):
			scene = a.substr(8)
		elif a.begins_with("--goal="):
			goal = float(a.substr(7))
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
	F2Tunables.persist = false
	await get_tree().process_frame
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	ForestRoom.register_f2()
	ShowcaseRoute.register_f2()
	F2Tunables.set_value(ShowcaseRoute.PROPS_ROW, true)
	WalkFirst.force = wf
	HeroHud.card_seen = true
	Kit.force_active = 1
	Kit.reset_story()
	Kit.unlock(&"weapon")
	if scene != "res://rooms/forest/forest.tscn":
		Kit.unlock(&"dash")  # the Deep comes after the Forest's crossing: the dash is his
	ForestChunk.spawn_on = "--enemies=1" in OS.get_cmdline_user_args()
	r = (load(scene) as PackedScene).instantiate() as ForestRoom
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	for i: int in 200:
		await get_tree().physics_frame
	if r.level != null and r.level.get(&"_maw") != null:
		r.level.set(&"wake_f", 0)
		r.level.call(&"_end_wake")
	for i: int in 60:
		r.hero.global_position = Vector2(x0, 316.0)
		r.hero.velocity = Vector2.ZERO
		r.cam.snap_now()
		await get_tree().physics_frame
	var best: Vector2 = r.hero.global_position
	for t: int in ticks:
		r.bot_tick(null)
		await get_tree().physics_frame
		var p: Vector2 = r.hero.global_position
		for c: Variant in (r.rd.get("chunks", []) as Array):
			var cd: Dictionary = c as Dictionary
			var cid: String = String(cd.get("id", ""))
			if p.x >= float(cd.get("x0", 0.0)) and not _seen.has(cid):
				_seen[cid] = t
				print("CLIMB ENTER %s t%d" % [cid, t])
		if p.x > best.x:
			best = p
		if t % 30 == 0:
			print("CLIMB t%d pos=(%d,%d) floor=%s" % [t, int(p.x), int(p.y), r.hero.is_on_floor()])
		if r.left or p.x > goal:
			print("CLIMB PASSED at t%d pos=(%d,%d) dash=%s" % [t, int(p.x), int(p.y), Kit.has(&"dash")])
			break
	print("CLIMB END wf=%d best=(%d,%d) dash=%s" % [wf, int(best.x), int(best.y), Kit.has(&"dash")])
	get_tree().quit()
