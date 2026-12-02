extends Node
## Run 29 W: a strip of the Sapheart's arena (rooms/boss/forest_boss.tscn) with F2 WORLD > R29 SAPHEART ARENA --arena=1|0, GOD + DAMAGE
## --dmg (default 1: the fight lasts; real damage never matters here, god mode is on), the room's own bot_tick every tick. A still every
## --every ticks for --secs seconds; frames.json (Run 26 format + hero_hist) for tools/r29/checks.py and tools/r26/detect.py.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy --fixed-fps 60 res://tools/r29/w_arena_strip.tscn -- --out=<abs dir> --arena=1 --secs=20

const SCENE: String = "res://rooms/boss/forest_boss.tscn"
var out: String = ""
var every: int = 5
var secs: float = 20.0
var arena: bool = true
var dmg: float = 1.0
var r: Node2D = null
var hero: Hero = null
var f: int = 0
var n: int = 0
var done: bool = false
var frames: Array[Dictionary] = []
var _hist: Array[Vector2] = []


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
		elif a.begins_with("--arena="):
			arena = a.substr(8) == "1"
		elif a.begins_with("--dmg="):
			dmg = float(a.substr(6))
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	CheatsPage.register_f2()
	Sapheart.register_f2()
	ShowcaseRoute.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	F2Tunables.set_value(CheatsPage.DAMAGE_X, dmg)
	F2Tunables.set_value(Sapheart.SWITCH_ROW, true)
	F2Tunables.set_value(ShowcaseRoute.ARENA_ROW, arena)
	GameState.reset()
	GameState.last_room = ""
	ForestRoute.scene_handler = func(_p: String) -> void: pass
	r = (load(SCENE) as PackedScene).instantiate() as Node2D
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	hero = r.get(&"hero") as Hero


func _physics_process(_d: float) -> void:
	if r == null or done or not is_instance_valid(r):
		return
	f += 1
	r.call(&"bot_tick", null)
	_hist.append(hero.global_position)
	if _hist.size() > 12:
		_hist.pop_front()
	if f > 30 and f % every == 0:
		_shot()
	if f > int(secs * 60.0):
		_finish()


func _shot() -> void:
	await RenderingServer.frame_post_draw
	var tl: Vector2 = -get_viewport().get_canvas_transform().origin
	var hist: Array = []
	for i: int in range(_hist.size() - 1, -1, -1):
		var q: Vector2 = (_hist[i] - tl).round()
		hist.append([int(q.x), int(q.y)])
	var dr: Dictionary = WHeroPx.drawn(hero, tl)  # his drawing on screen (not his origin)
	var file: String = "f_%03d.png" % n
	n += 1
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.save_png(out.path_join(file))
	frames.append({"file": file, "hero_screen": dr.get("feet", hist[0] if not hist.is_empty() else [320, 320]), "hero_rect": dr.get("rect", []), "hero_hist": hist, "hero": true,
		"stop": "w_arena", "room": "forest_boss", "floor_y": 320, "cam_top": int(tl.y), "cam_left": int(tl.x), "sprites": []})


func _finish() -> void:
	done = true
	var fa: FileAccess = FileAccess.open(out.path_join("frames.json"), FileAccess.WRITE)
	fa.store_string(JSON.stringify({"frames": frames, "scene": SCENE, "arena29": arena}, " "))
	fa.close()
	print("R29W ARENA STRIP %d arena=%s" % [n, str(arena)])
	get_tree().quit(0)
