extends Node
## Run 28 B: the Sapheart's judged frames, in game, windowed at the native 640x360 (the Run 26 frames.json format): the boss beside the hero
## idle, in each move's tell or strike, and the kill-or-spare choice. Raw call:
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r28/b_frames.tscn -- --out=<abs dir>
## Writes <out>/sapheart_<stop>.png + <out>/frames.json; prints "R28B FRAMES DONE n".

const SCENE: String = "res://rooms/boss/forest_boss.tscn"
## [stop, move (or "" / "plea"), ticks into it before the shot]
const SHOTS: Array[Array] = [
	["idle", "", 30], ["volley_tell", "volley", 24], ["volley_fly", "volley", 70], ["root_row", "root_row", 46],
	["ring", "ring", 72], ["rain_tell", "rain", 34], ["rain", "rain", 110], ["slam", "slam", 38], ["lance_tell", "lance", 30], ["lance", "lance", 56], ["pod_gold", "pod", 30], ["seedlings", "seedlings", 60],
	["tear", "tear", 44], ["p2_dash_tell", "p2:dash", 30], ["p2_dash", "p2:dash", 46], ["p2_triple", "p2:triple_dash", 100],
	["p2_spiral", "p2:spiral", 100], ["p2_cage", "p2:cage", 90],
	["plea", "plea", 70], ["kill", "kill", 90], ["spare", "spare", 140],
]

var out: String = ""
var index: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	if out == "":
		push_error("b_frames: --out=<dir> is required")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	GameState.reset()
	var r: Node2D = (load(SCENE) as PackedScene).instantiate() as Node2D
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	var hero: Hero = r.get(&"hero") as Hero
	var boss: Sapheart = r.get(&"boss") as Sapheart
	hero.invulnerable = true
	boss.intro_f = 1
	boss.opening_left.clear()
	await _phys(200)  # the title card (its thin gold rules) has gone before the first shot
	for s: Array in SHOTS:
		ForestHazards.clear(get_tree())
		await _phys(2)
		hero.global_position = Vector2(300.0, 320.0)
		hero.velocity = Vector2.ZERO
		hero.facing = 1
		var mv: String = String(s[1])
		boss.phase = 2 if mv.begins_with("p2:") else 1
		boss.health.invulnerable = false
		boss.body.modulate = Color.WHITE
		boss._spare_bind = 0.0
		boss._pool = 0.0
		boss.torn = false
		boss._plea_x = -1.0
		boss.result = &""
		boss.hurtbox.enabled = true
		if mv.begins_with("p2:"):
			mv = mv.substr(3)
		if mv == "tear":
			boss._pos = boss.rest
			boss.set_state(&"idle")
			boss.health.hp = int(float(boss.health.max_hp) * 0.5) + 1
			boss._on_hit(_blow(hero))
		elif mv == "kill" or mv == "spare":
			boss.health.hp = 2
			boss._pos = boss.rest
			boss.set_state(&"idle")
			boss._on_hit(_blow(hero))
			await _phys(60)
			if mv == "kill":
				boss._on_hit(_blow(hero))
			else:
				boss._begin_spare()
		elif mv == "plea":
			boss.health.hp = 2
			boss.set_state(&"idle")
			boss._on_hit(_blow(hero))
		elif mv != "":
			boss._pos = boss.home()
			boss.set_state(&"idle")
			boss.gap_f = 0
			boss.last_hit_tick = -9999
			boss.forced_queue = [StringName(mv)]
		else:
			boss._pos = boss.rest
			boss.set_state(&"idle")
			boss.gap_f = 9999
		await _phys(int(s[2]) + (1 if mv != "" and mv != "plea" and mv != "tear" else 0))
		if mv == "tear":
			boss.health.hp = boss.health.max_hp
		await _shot(r, hero, String(s[0]))
	var f: FileAccess = FileAccess.open(out.path_join("frames.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"frames": index}, " "))
		f.close()
	print("R28B FRAMES DONE %d" % index.size())
	get_tree().quit(0)


func _blow(h: Hero) -> HitInfo:
	var info: HitInfo = HitInfo.new()
	info.attacker = h
	info.damage = 1
	info.team = &"hero"
	return info


func _shot(r: Node2D, hero: Hero, stop: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	var name: String = "sapheart_%s.png" % stop
	img.save_png(out.path_join(name))
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var tl: Vector2 = ct.affine_inverse() * Vector2.ZERO
	var hs: Vector2 = ct * hero.global_position
	index.append({"file": name, "room": "sapheart", "stop": stop, "cam_left": roundi(tl.x), "cam_top": roundi(tl.y),
		"hero_screen": [roundi(hs.x), roundi(hs.y)], "room_w": 640, "floor_y": 320})


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
