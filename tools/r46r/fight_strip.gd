extends Node
## Run 46 lane R: a windowed strip of F's fight IN the shaft as the player sees it (sRGB stills: ColliderDump.to_srgb8, unlike a raw viewport grab),
## to judge the camera (the lead, 09:35: the climb put both fighters at the top edge). The entrance is off, F's precision bot plays (by path), the hero is
## invulnerable; a still every --every ticks from --from to --to (fight ticks), then quit.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r46r/fight_strip.tscn -- --out=<abs dir> [--seed=22] [--every=10] [--from=0] [--to=900] [--boss_pct=100]

var out: String = ""
var seed_v: int = 22
var every: int = 10
var from_t: int = 0
var to_t: int = 900
var boss_pct: int = 100
var _room: Node = null
var _t: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--from="):
			from_t = int(a.substr(7))
		elif a.begins_with("--to="):
			to_t = int(a.substr(5))
		elif a.begins_with("--boss_pct="):
			boss_pct = int(a.substr(11))
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	HeroHud.card_seen = true
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	F2Tunables.set_value(&"beat_rimefang_entrance", false)
	Arena46.fresh_visit()
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	get_tree().change_scene_to_packed(load(Arena46.SCENE) as PackedScene)
	await get_tree().process_frame
	await get_tree().process_frame
	_room = get_tree().current_scene
	var hero: Hero = _room.get(&"hero") as Hero
	var boss: Node = _room.get(&"boss") as Node
	SkillTree.unlock_relic(&"line")
	hero.relics.set_on(&"line", true)
	hero.invulnerable = true
	if boss != null and boss_pct < 100:
		var hp: Object = boss.get(&"health") as Object
		var mx: int = int(hp.get(&"max_hp"))
		hp.set(&"hp", clampi(roundi(float(mx) * float(boss_pct) / 100.0), 1, mx))
	if boss != null and ResourceLoader.exists("res://tools/r46f/precision_bot.gd"):
		var bot: Node = (load("res://tools/r46f/precision_bot.gd") as GDScript).new() as Node
		bot.name = "Bot"
		_room.add_child(bot)
		bot.call(&"setup", hero, boss, seed_v)
		var rng: Variant = boss.get(&"rng")
		if rng is RandomNumberGenerator:
			(rng as RandomNumberGenerator).seed = seed_v * 13 + 5


func _physics_process(_d: float) -> void:
	if _room == null or not is_instance_valid(_room):
		return
	_t += 1
	var h: Variant = _room.get(&"hero")
	if h is Hero:
		(h as Hero).invulnerable = true
	if _t >= from_t and _t < to_t and (_t - from_t) % every == 0:
		_shot("f%05d" % _t)
		if "--cam=1" in OS.get_cmdline_user_args():
			var cam: PixelCamera = _room.get(&"cam") as PixelCamera
			var b: Node2D = _room.get(&"boss") as Node2D
			print("CAM t=%d hero=(%.0f,%.0f) boss=(%.0f,%.0f) cam_y=%.0f anchor=%.0f base=%.0f lim=[%d,%d] room=%s frame=%s reached=%s phase=%s" % [_t, (h as Node2D).global_position.x, (h as Node2D).global_position.y, b.global_position.x if b else 0.0, b.global_position.y if b else 0.0, cam.get_screen_center_position().y, float(cam.get(&"_anchor_y")), float(cam.get(&"_boss_base_y")), cam.limit_top, cam.limit_bottom, str(cam.room_rect), str(cam.frame_boss_y), str(_room.get(&"reached")), str(_room.get(&"phase"))])
	if _t >= to_t + 2:
		for a: StringName in [&"move_left", &"move_right", &"jump", &"grapple", &"dash", &"attack_a", &"parry"]:
			if InputMap.has_action(a):
				Input.action_release(a)
		get_tree().quit(0)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % tag))
