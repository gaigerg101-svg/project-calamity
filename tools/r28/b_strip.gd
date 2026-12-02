extends Node
## Run 28 B: a 12 fps strip of one Sapheart moment (the critic's strips: PNG frames + a contact sheet, no MP4/GIF), windowed at 640x360.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r28/b_strip.tscn -- --out=<abs dir> --moment=tear|kill|spare|volley|dash [--seconds=4]
## Writes <out>/<moment>_NN.png (every 5 ticks) and prints "R28B STRIP DONE n".

const SCENE: String = "res://rooms/boss/forest_boss.tscn"

var out: String = ""
var moment: String = "tear"
var seconds: float = 4.0
var every: int = 5  ## ticks between captures (5 = 12 fps; 1 = 60 fps)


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
		elif a.begins_with("--moment="):
			moment = a.substr(9)
		elif a.begins_with("--seconds="):
			seconds = float(a.substr(10))
		elif a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
	if out == "":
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
	await _phys(200)
	hero.global_position = Vector2(300.0, 320.0)
	boss.set_state(&"idle")
	boss.gap_f = 9999
	ForestHazards.clear(get_tree())
	await _phys(10)
	match moment:
		"tear":
			boss.health.hp = int(float(boss.health.max_hp) * 0.5) + 1
			boss._on_hit(_blow(hero, 1))
		"kill", "spare":
			boss.health.hp = 2
			boss._on_hit(_blow(hero, 5))
			await _phys(50)
			if moment == "kill":
				boss._on_hit(_blow(hero, 1))
			else:
				boss._begin_spare()
		_:
			if moment == "dash":
				boss.phase = 2
				boss._pos = boss.home()
			boss.forced_queue = [StringName(moment)]
			boss.gap_f = 0
	var n: int = int(seconds * 60.0 / float(every))
	for i: int in n:
		await _phys(every)
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()
		img.save_png(out.path_join("%s_%03d.png" % [moment, i]))
	print("R28B STRIP DONE %d" % n)
	get_tree().quit(0)


func _blow(h: Hero, dmg: int) -> HitInfo:
	var info: HitInfo = HitInfo.new()
	info.attacker = h
	info.team = &"hero"
	info.damage = dmg
	return info


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
