extends Node
## Run 41 lane E (brief item 3): Rimefang's attack tells at 1x, one still per move at ticks 2, 8, 20 and the last tick of the tell, cropped round her (180 x 150), written for tools/r38/e_tells_sheet.py to put on a 3x contact sheet.
## He stands invulnerable; her moves are forced in order. Windowed (it needs the drawn frame):
##   python tools/godot_slot.py --timeout 200 -- --path . res://tools/r38/e_tells.tscn -- --out=proofs/r41/e/rimefang_tells/live

const SCENE: String = "res://rooms/snow/boss/rimefang_arena.tscn"
const MOVES: Array[StringName] = [&"claw_rake", &"ember_roll_red", &"ember_roll_gold", &"frost_breath", &"icicle_shake", &"flame_pounce", &"wall_leap"]

var out_dir: String = "proofs/r41/e/rimefang_tells/live"


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	await get_tree().process_frame
	HeroHud.card_seen = true  # no keys card over the stills
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")
	Rimefang.register_f2()
	Rimefang.result_memory = &""
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	WalkFirst.force = -1
	var r: Node2D = (load(SCENE) as PackedScene).instantiate() as Node2D
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	var hero: Hero = r.get(&"hero") as Hero
	var boss: Rimefang = r.get(&"boss") as Rimefang
	boss.intro_f = 30
	hero.invulnerable = true
	boss.forced_queue.append_array(MOVES)
	var dir_abs: String = ProjectSettings.globalize_path("res://" + out_dir)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var cur: StringName = &""
	var t0: int = -1
	var got: Dictionary = {}
	var seen_moves: Array[StringName] = []
	var f: int = 0
	while f < 60 * 120 and seen_moves.size() < MOVES.size() + 1:
		await get_tree().physics_frame
		f += 1
		if boss.state == &"attack" and boss.attack_id != cur:
			cur = boss.attack_id
			seen_moves.append(cur)
		if cur == &"" or boss.state != &"attack" or boss.mv.is_empty() or bool(boss.mv.get("pre", true)):
			continue
		var j: Dictionary = (Rimefang.data()["moves"] as Dictionary).get(String(cur), {}) as Dictionary
		var tell: int = int(j.get("tell_f", 40))
		var dt: int = int(boss.mv.get("t", -1))  # the move's own tick: 0 = the tell begins (after her approach)
		for want: int in [2, 8, 20, tell - 2]:
			var key: String = "%s_t%02d" % [String(cur), want]
			if dt == want and not got.has(key):
				got[key] = true
				await RenderingServer.frame_post_draw
				var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
				var c: Vector2 = boss.get_global_transform_with_canvas().origin
				var rect: Rect2i = Rect2i(int(c.x) - 90, int(c.y) - 110, 180, 150).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
				if rect.size.x > 0 and rect.size.y > 0:
					img.get_region(rect).save_png(dir_abs.path_join(key + ".png"))
	print("R41E TELLS moves=%s stills=%d" % [str(seen_moves), got.size()])
	get_tree().quit(0)
