class_name R57ProbeKit
extends RefCounted
## Run 57 lane W: the per-move probes' kit (tests/r57_w_probe_<move>_test.gd; Run 21 lesson 2: a deterministic repro of the bot's input rhythm, never one green walk).
## make() brings the arena up the stage's way (statics first, the row pinned ON by the suite); start() puts the hero at `dx` px from the boss's centre on the side it
## faces, gives him 50 health (he never dies in a probe), and begins ONE move at once; run() steps `ticks` physics frames, pressing the scripted inputs on their ticks
## (`script`: tick -> [[action, frames], ...]; an action &"aim:x,y" sets the aim), and returns {hits, marked, parries, state, log}.

const SCENE: String = "res://rooms/boss/wasteland_r57.tscn"


static func make(tree: SceneTree) -> R57Arena:
	R57Arena.reset_for_test()
	R57Boss.reset_for_test()
	R57Arena.skip_entrance = true
	R57Arena.hero_spawn = Vector2(600.0, 296.0)
	R57Arena.no_auto_reload = true
	R57Arena.seed = 1
	R57Scope.force_arena = 1
	var room: R57Arena = (load(SCENE) as PackedScene).instantiate() as R57Arena
	tree.root.add_child(room)
	return room


## Boss at `bx`, the hero `dx` px in FRONT of it (dx < 0: behind it; 0: under the belly), the move begun on the next tick.
static func start(room: R57Arena, move: StringName, bx: float, dx: float, phase: int = 1) -> void:
	var b: R57Boss = room.boss
	b.global_position = Vector2(bx, b.floor_y)
	b.facing = -1  # it faces left: "in front" is x < bx
	b.phase = phase
	if phase >= 3:
		for k: Variant in b.parts.keys():
			(b.parts[k] as Dictionary)["broken"] = true
	var h: Hero = room.hero
	h.max_hp = 50
	h.hp = 50
	h.global_position = Vector2(bx - dx, 296.0)
	h.velocity = Vector2.ZERO
	b.only_moves = [move]
	b.since_hero_hit = 999
	b._begin_move(move)


static func run(tree: SceneTree, room: R57Arena, ticks: int, script: Dictionary = {}) -> Dictionary:
	var b: R57Boss = room.boss
	var hits: Array[int] = [0]
	var cb: Callable = func(_p: Vector2, _d: int) -> void: hits[0] += 1
	Events.hero_hurt.connect(cb)
	var held: Dictionary = {}
	var log: Array[String] = []
	var rows0: int = b.hits_log.size()
	var parries0: int = b.parries
	for t: int in ticks:
		if script.has(t):
			for step: Variant in (script[t] as Array):
				var a: String = String((step as Array)[0])
				if a.begins_with("aim:"):
					var xy: PackedStringArray = a.substr(4).split(",")
					room.hero.input.mouse_override = Vector2(float(xy[0]), float(xy[1]))
				else:
					held[StringName(a)] = int((step as Array)[1])
		for k: Variant in held.keys():
			if int(held[k]) > 0:
				Input.action_press(k as StringName)
				held[k] = int(held[k]) - 1
			else:
				Input.action_release(k as StringName)
		await tree.physics_frame
		if b.state != &"move" and b.state != &"kneel":
			b.gap_f = 9999  # one move only: it stands after it
		log.append("%d %s %s pose=%s hero=%d" % [t, String(b.state), String(b.move_id), String(b.drawn_pose()), int(room.hero.global_position.x)])
	for k2: Variant in held.keys():
		Input.action_release(k2 as StringName)
	if Events.hero_hurt.is_connected(cb):
		Events.hero_hurt.disconnect(cb)
	var marked: int = 0
	for i: int in range(rows0, b.hits_log.size()):
		if bool(b.hits_log[i]["marked"]):
			marked += 1
	return {"hits": hits[0], "marked": marked, "rows": b.hits_log.size() - rows0, "parries": b.parries - parries0, "state": b.state, "log": log}


static func release_all() -> void:
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"interact", &"grapple"]:
		Input.action_release(a)
