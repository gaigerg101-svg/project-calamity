extends Node
## Run 58 lane B: the Rot Serpent filmed IN GAME, one PNG a tick, one forced move (start_attack) from a fixed start (the head under the floor at
## --bx, the hero at --hx, the clocks at 0), BOSSES > R58 BOSS STANDARD pinned --on=0|1: the per-tick "before" and "after" of the same move.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r58b/serpent_film.tscn -- --out=<abs dir> --move=lunge --on=1 [--ticks=240] [--bx=420] [--hx=200] [--hit=N]
## --hit=N: a sword-sized blow on the head on tick N (the hit flash). Writes <out>/<move>_<on|off>/NNNN.png and prints "R58B SERPENT FILM ... crop=x,y,w,h".

const SCENE: String = "res://rooms/boss/forest_boss.tscn"
var out: String = ""
var move: StringName = &"lunge"
var on: bool = true
var ticks: int = 240
var bx: float = 420.0
var hx: float = 200.0
var hit_at: int = -1
var kill: bool = false  ## --kill=1: the plea, then the killing blow on tick 30 (the drawn death; with the row ON its husk stays)


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	HeroHud.enabled = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--move="):
			move = StringName(a.substr(7))
		elif a.begins_with("--on="):
			on = a.substr(5) == "1"
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
		elif a.begins_with("--bx="):
			bx = float(a.substr(5))
		elif a.begins_with("--hx="):
			hx = float(a.substr(5))
		elif a.begins_with("--hit="):
			hit_at = int(a.substr(6))
		elif a == "--kill=1":
			kill = true
	await get_tree().process_frame
	F2Tunables.clear_for_test()
	Sapheart.register_f2()
	RotSerpent.register_r36()
	R58Scope.register_f2()
	F2Tunables.set_value(RotSerpent.R36_ROW, true)
	F2Tunables.set_value(RotSerpent.TUBE_ROW, true)
	F2Tunables.set_value(R58Scope.ROW_BOSS_STD, on)
	var room: Node2D = (load(SCENE) as PackedScene).instantiate() as Node2D
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	var boss: RotSerpent = room.get(&"boss") as RotSerpent
	var hero: Hero = room.get(&"hero") as Hero
	room.set(&"approach_f", -1)
	hero.input.set_lock(&"sapheart_approach", false)
	boss.intro_f = 1
	boss.opening_left.clear()
	for i: int in 6:
		await get_tree().physics_frame
	boss.gap_f = 9999
	hero.max_hp = 99
	hero.hp = 99
	boss._reset_trail(Vector2(bx, boss.under_y()), Vector2.LEFT)
	boss.tick = 0
	hero.global_position = Vector2(hx, hero.global_position.y)
	hero.velocity = Vector2.ZERO
	for i: int in 20:
		await get_tree().physics_frame
		boss.gap_f = 9999
	boss.rng.seed = 58
	if kill:
		boss.health.hp = int(RotSerpent.cfg().get("plea_hp", 1))
		boss._begin_plea()
		move = &"death"
	else:
		boss.start_attack(move)
	var dir: String = out.path_join("%s_%s" % [String(move), "on" if on else "off"])
	DirAccess.make_dir_recursive_absolute(dir)
	var n: int = 0
	for t: int in ticks:
		if kill and t == 30:
			var kinfo: HitInfo = HitInfo.new()
			kinfo.team = &"hero"
			kinfo.damage = 1
			kinfo.attacker = hero
			kinfo.contact = boss.head
			boss._part_hit(kinfo, 0)
		if t == hit_at:
			var info: HitInfo = HitInfo.new()
			info.team = &"hero"
			info.damage = 1
			info.attacker = hero
			info.hitstop_f = 4
			info.contact = boss.head
			boss.parts[0].receive(info)
		await get_tree().physics_frame
		hero.hp = 99
		await RenderingServer.frame_post_draw
		var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
		img.save_png(dir.path_join("%04d.png" % n))
		n += 1
		if not kill and boss.state != &"attack" and t > 30:
			break
	var sp: Vector2 = boss.get_global_transform_with_canvas().origin
	print("R58B SERPENT FILM %s %s %d frames boss_screen=%d,%d" % [String(move), "on" if on else "off", n, int(sp.x), int(sp.y)])
	get_tree().quit(0)
