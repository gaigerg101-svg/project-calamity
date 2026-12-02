extends Node
## Run 59 lane H: the grey box's soak: N fights in a row in the arena at Cairnspire (rooms/boss/cairnspire_r59.tscn), the hero invulnerable,
## played by tools/r59h/fight_bot.gd (by path); odd fights end in a KILL, even in a SPARE; each fight restarts in place (restart_fight) after the
## end, the east seal, the side door and the far edge have run. Prints one line a fight and a summary; the wrapper greps SCRIPT ERROR.
##   python tools/r59h/soak.py [--fights=10] [--damage=10]      (one command: the scene through godot_slot, the log, the verdict)

const SCENE: String = "res://rooms/boss/cairnspire_r59.tscn"
const BOT: String = "res://tools/r59h/fight_bot.gd"
var fights: int = 10
var damage: int = 10
var max_fight_s: float = 90.0
var _room: Node = null


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--fights="):
			fights = int(a.substr(9))
		elif a.begins_with("--damage="):
			damage = int(a.substr(9))
	await get_tree().process_frame
	HeroHud.card_seen = true
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", true)
	R59Scope.register_f2()
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.DAMAGE_X, float(damage))  # the walk's DAMAGE x10 (CLAUDE.md Run 19 lesson 6); the soak is a script-error check, not a balance read
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	R59Arena.reset_for_test()
	R59Arena.no_auto_reload = true
	R59Arena.skip_entrance = true
	R59Arena.seed = 59  # restart_fight advances it: each fight its own draw
	R59Arena.hero_spawn = Vector2(700.0, 296.0)
	R59Route.scene_handler = func(p: String) -> void: print("R59H SOAK scene -> %s" % p)
	_room = (load(SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	get_tree().current_scene = _room
	var room: R59Arena = _room as R59Arena
	var results: Dictionary = {}
	for i: int in fights:
		var spare: bool = i % 2 == 1
		var bot: Node = (load(BOT) as GDScript).new() as Node
		bot.name = "SoakBot"
		room.add_child(bot)
		await get_tree().physics_frame
		bot.call(&"setup", room.hero, room.boss, room, spare)
		bot.set(&"far_f", 900 if i % 3 == 2 else 0)  # every third fight starts at range for 15 s: the motes and the gold seed (and its parry)
		var t: int = 0
		var moves: Dictionary = {}
		var last_move: StringName = &""
		while t < int(max_fight_s * 60.0):
			await get_tree().physics_frame
			t += 1
			room.hero.invulnerable = true
			if room.boss == null or not is_instance_valid(room.boss):
				break
			bot.call(&"tick")
			var mv: StringName = room.boss.move_id
			if mv != &"" and mv != last_move:
				moves[String(mv)] = int(moves.get(String(mv), 0)) + 1
			last_move = mv
			if room.result != &"" and room.east_open and room.seal_open_f >= R59Arena.SEAL_SINK_F and room.left:
				break
		var res: String = String(room.result) if room.result != &"" else "none"
		results[res] = int(results.get(res, 0)) + 1
		print("R59H SOAK fight %d: %s in %.1f s (want %s), moves %s, parries %d, hero hits taken %d, boss hp %d/%d, door %s, far edge %s" % [i + 1, res, float(t) / 60.0, "spared" if spare else "killed", str(moves), int(room.boss.parries) if is_instance_valid(room.boss) else -1, room.boss.hits_log.size() if is_instance_valid(room.boss) else -1, room.boss.health.hp if is_instance_valid(room.boss) else -1, room.boss.health.max_hp if is_instance_valid(room.boss) else -1, str(room.door_shown), str(room.left)])
		bot.call(&"release_all")
		bot.queue_free()
		await get_tree().physics_frame
		R59Route.reset_for_test()
		R59Route.scene_handler = func(p: String) -> void: print("R59H SOAK scene -> %s" % p)
		room.left = false
		room.east_open = false
		room.seal_open_f = -1
		room.door_shown = false
		room.door.visible = false
		room.east_seal.collision_layer = Actor.L_WORLD
		room.east_seal.visible = true
		room.east_seal.position.y = 0.0
		room.restart_fight()
	print("R59H SOAK DONE fights=%d results=%s" % [fights, str(results)])
	get_tree().quit(0)
