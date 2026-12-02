extends Node
## Run 31 B: "play it like GG" for the rebuilt Sapheart: the bot plays one fight at REAL damage as a story run (scarce mana, the earned kit,
## walk first when present) and a still is saved at the moments a player would screenshot: on a ledge in stage 1, a root spike's tell, the
## gold pod, the sag (66 %), a withering ledge, a seeker bud, the tear, a canopy drop, the plea. At most --max stills (default 9).
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r28/b_gg6.tscn -- --out=<abs dir> [--seed=3] [--hp=0] [--god=0]

const SCENE: String = "res://rooms/boss/forest_boss.tscn"
const MAX_F: int = 60 * 200

var out: String = ""
var seed_v: int = 3
var god: bool = false
var taken: Dictionary = {}
var story_mode: bool = false  ## --mode=story: GG's 2 minutes (the approach, the first 30 s, the phase change, the death, the after-moment)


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
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--mode="):
			story_mode = a.substr(7) == "story"
		elif a.begins_with("--god="):
			god = a.substr(6) == "1"
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	GameState.reset()
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash"]:
		Kit.unlock(k)
	WalkFirst.force = 1
	var r: Node2D = (load(SCENE) as PackedScene).instantiate() as Node2D
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	var hero: Hero = r.get(&"hero") as Hero
	var boss: Sapheart = r.get(&"boss") as Sapheart
	boss.rng.seed = seed_v * 13 + 5
	if god:
		hero.invulnerable = true
	var bot: Node = (load("res://tools/r28/b_bot.gd") as GDScript).new()
	bot.name = "Bot"
	r.add_child(bot)
	bot.call(&"setup", hero, boss, seed_v)
	var f: int = 0
	var t0: Dictionary = {}
	var fight_f: int = -1
	var over_f: int = -1
	while f < MAX_F and taken.size() < 9:
		await get_tree().physics_frame
		f += 1
		if story_mode:
			if f in [70, 140, 200]:
				await _shot(StringName("s%d_approach_%d" % [1 if f == 70 else (2 if f == 140 else 3), f]))
			if boss.started and fight_f < 0:
				fight_f = f
			if fight_f >= 0 and f - fight_f == 600:
				await _shot(&"s4_first_10s")
			if fight_f >= 0 and f - fight_f == 1800:
				await _shot(&"s5_first_30s")
			if boss.state == &"sag" and boss.state_f == 20:
				await _shot(&"s6_phase_change")
			if boss.state == &"kill" and boss.state_f == 40:
				await _shot(&"s7_death")
			if boss.state in [&"done", &"kill", &"spare"] and over_f < 0:
				over_f = f
			if over_f >= 0 and f - over_f in [130, 330, 560]:
				await _shot(StringName("s8_after_%d" % (f - over_f)))
			if over_f >= 0 and f - over_f > 700:
				break
			continue
		if bool(bot.get(&"died")) or boss.state in [&"done"]:
			break
		var t: int = boss.state_f
		if boss.started and boss.stage == 1 and boss.state == &"idle" and bot.call(&"_on_ledge") >= 0 and not hero.is_on_floor():
			await _shot(&"01_ledge_jump")
		if boss.state == &"attack":
			match boss.attack_id:
				&"root_row":
					if t == 30:
						await _shot(&"02_root_tell")
				&"pod":
					if t == 30:
						await _shot(&"03_pod_gold")
				&"wither":
					if t == 60:
						await _shot(&"05_wither_tell")
				&"canopy_drop":
					var j: Dictionary = Sapheart.move(&"canopy_drop")
					if t == 40:
						await _shot(&"08_drop_tell")
					if t == int(j["tell_f"]) + int(j["fall_f"]) + 30:
						await _shot(&"09_drop_ring")
				&"swing":
					if t == 60:
						await _shot(&"07_lash")
		for n: Node in get_tree().get_nodes_in_group(ForestHazards.GROUP):
			if n is ForestHazards.Bud and (n as ForestHazards.Bud).age == 50:
				await _shot(&"06_seeker_bud")
		if boss.state == &"sag" and t == 40:
			await _shot(&"04_sag")
		if boss.state == &"tear" and t == 60:
			await _shot(&"07_tear")
		if boss.state == &"plea" and t == 60:
			await _shot(&"10_plea")
	print("R31B GG6 DONE shots=%d f=%d result=%s stage=%d" % [taken.size(), f, "died" if bool(bot.get(&"died")) else String(boss.state), boss.stage])
	bot.call(&"release_all")
	Kit.force_active = -1
	get_tree().quit(0)


func _shot(id: StringName) -> void:
	if taken.has(id):
		return
	taken[id] = true
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.save_png(out.path_join(String(id) + ".png"))
