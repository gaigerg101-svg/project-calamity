extends Node
## Run 37 lane E: Rimefang's stage. Loads the shaft and plays it with the hero held and unhurtable, so every move can be looked at.
##   python tools/godot_slot.py --timeout 300 -- --headless --fixed-fps 60 --path . res://tools/r37/e_play.tscn -- --script=probe
##   python tools/godot_slot.py --timeout 300 -- --path . --windowed --resolution 1280x720 res://tools/r37/e_play.tscn -- --script=moves --moves=claw_rake,ember_roll_red --out=proofs/r37/e/moves
## Scripts: probe (headless: the whole fight, chips her down, prints the moves, events and the table), moves (one move at a time, a still every --every ticks, notes.txt),
## fight (stills of a stretch), p2 (phase 2's ignition and a few moves).

const SCENE: String = "res://rooms/snow/boss/rimefang_arena.tscn"

var script_name: String = "probe"
var out_dir: String = "proofs/r37/e/moves"
var moves: Array[String] = ["claw_rake", "ember_roll_red", "ember_roll_gold", "frost_breath", "icicle_shake", "flame_pounce", "wall_leap"]
var every: int = 4
var hero_x: float = 300.0
var hero_y: float = 860.0
var zone: String = "hall"
var room: Node2D = null
var boss: Rimefang = null
var hero: Hero = null
var shot_n: int = 0
var notes: Array[String] = []
var invuln: bool = true
var norig: bool = false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--script="):
			script_name = a.trim_prefix("--script=")
		elif a.begins_with("--moves="):
			moves.assign(a.trim_prefix("--moves=").split(","))
		elif a.begins_with("--every="):
			every = int(a.trim_prefix("--every="))
		elif a.begins_with("--hero_x="):
			hero_x = float(a.trim_prefix("--hero_x="))
		elif a.begins_with("--hero_y="):
			hero_y = float(a.trim_prefix("--hero_y="))
		elif a == "--hurt":
			invuln = false
		elif a == "--norig":
			norig = true
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	await get_tree().process_frame
	CheatsPage.register_f2()
	Rimefang.register_f2()
	GameState.reset()
	Rimefang.result_memory = &""
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	hero = room.get(&"hero") as Hero
	boss = room.get(&"boss") as Rimefang
	if norig:
		for nn: String in ["Lighting", "PostGrade"]:
			if room.has_node(NodePath(nn)):
				room.get_node(NodePath(nn)).queue_free()
	hero.invulnerable = invuln
	if script_name != "approach":
		boss.intro_f = 12
		boss.opening_left.clear()
	_run.call_deferred()


func wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func shot(label: String) -> void:
	var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
	var base: String = "%s/%03d_%s" % [out_dir, shot_n, label]
	shot_n += 1
	img.save_png(ProjectSettings.globalize_path("res://" + base + ".png"))
	notes.append("%s tick=%d state=%s attack=%s boss=(%.0f,%.0f) pose=%s hero=(%.0f,%.0f) hp=%d" % [label, boss.tick, String(boss.state), String(boss.attack_id), boss._pos.x, boss._pos.y, boss.pose, hero.global_position.x, hero.global_position.y, boss.health.hp])


func _run() -> void:
	await wait(20)
	hero.global_position = Vector2(hero_x, hero_y)
	match script_name:
		"probe":
			await _probe()
		"moves":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out_dir))
			await _moves()
		"fight":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out_dir))
			await _fight()
		"enemies":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out_dir))
			await _enemies()
		"approach":
			await _approach()
		"rollprobe":
			await _rollprobe()
		"rakeprobe":
			await _rakeprobe()
	if script_name != "probe":
		var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path("res://" + out_dir + "/notes.txt"), FileAccess.WRITE)
		if f != null:
			f.store_string("\n".join(notes))
			f.close()
	get_tree().quit(0)


func _chip(dmg: int) -> void:
	var info: HitInfo = HitInfo.new()
	info.attacker = hero
	info.team = &"hero"
	info.damage = dmg
	info.contact = boss.global_position
	boss.hurtbox.receive(info)


## The whole fight headless: the hero walks to and fro on the hall floor (held, unhurtable), she is chipped down; prints the moves, the events and the states.
func _probe() -> void:
	var states: Dictionary[StringName, int] = {}
	var chip: int = maxi(1, boss.health.max_hp / 30)
	for f: int in 60 * 240:
		await get_tree().physics_frame
		states[boss.state] = int(states.get(boss.state, 0)) + 1
		hero.global_position = Vector2(hero_x + sin(float(f) * 0.012) * 200.0, hero_y)
		hero.velocity = Vector2.ZERO
		if f % 90 == 45 and boss.started and boss.state in [&"idle", &"attack", &"pant"]:
			_chip(chip)
		if boss.state == &"plea" and boss.state_f > 60:
			_chip(1)
		if boss.state == &"done":
			break
	var ids: Array[String] = []
	for m: Dictionary in boss.move_log:
		ids.append("%s@%d" % [m["id"], int(m["start"])])
	print("R37E PROBE moves: %s" % ", ".join(ids))
	print("R37E PROBE events: %s" % ",".join(boss.log_ev))
	print("R37E PROBE states: %s" % str(states))
	print("R37E PROBE DONE moves=%d phase=%d result=%s hp=%d/%d" % [boss.move_log.size(), boss.phase, String(boss.result), boss.health.hp, boss.health.max_hp])


func _moves() -> void:
	await wait(30)
	for id: String in moves:
		while boss.state != &"idle" or not boss.started:
			await get_tree().physics_frame
		boss.gap_f = 0
		boss.forced_queue.append(StringName(id))
		var t0: int = boss.tick
		var n: int = 0
		var started_move: bool = false
		while boss.tick - t0 < 900:
			await get_tree().physics_frame
			hero.global_position = Vector2(hero_x, hero_y)
			hero.velocity = Vector2.ZERO
			if (boss.tick - t0) % every == 0:
				shot("%s_%03d" % [id, boss.tick - t0])
			if boss.state == &"attack":
				started_move = true
			if started_move and boss.state == &"idle":
				n += 1
				if n > 20:
					break
		await wait(10)


func _fight() -> void:
	for f: int in 60 * 40:
		await get_tree().physics_frame
		hero.global_position = Vector2(hero_x + sin(float(f) * 0.012) * 90.0, hero_y)
		hero.velocity = Vector2.ZERO
		if f % every == 0:
			shot("f%04d" % f)


## One snow enemy at a time next to the held hero in the shaft's hall: a still every `every` ticks (the hero is unhurtable; the boss is held still).
func _enemies() -> void:
	boss.gap_f = 99999
	boss.health.invulnerable = true
	boss._pos = Vector2(900.0, 860.0)
	var kinds: Array[String] = ["pilgrim", "warden", "bell", "wisp", "cub"]
	var scenes: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/enemies.json")) as Dictionary)
	for k: String in kinds:
		var e: Node2D = (load(String(scenes[k])) as PackedScene).instantiate() as Node2D
		e.position = Vector2(hero_x + (150.0 if k != "wisp" else 140.0), 860.0)
		room.add_child(e)
		for f: int in 150:
			await get_tree().physics_frame
			hero.global_position = Vector2(hero_x, hero_y)
			hero.velocity = Vector2.ZERO
			if f % every == 0:
				shot("%s_%03d" % [k, f])
		e.queue_free()
		await wait(4)


## Does a jump clear the ball? The hero (hurtable) stands at hero_x; the red roll comes; he presses jump when it is `lead` px away (--lead=); prints his height at the pass and the damage.
func _rollprobe() -> void:
	hero.invulnerable = false
	Kit.force_active = 1
	for k: StringName in [&"weapon", &"parry", &"dash", &"double_jump"]:
		Kit.unlock(k)
	await wait(30)
	for lead: int in [200, 170, 140, 110]:
		boss.set_state(&"idle")
		boss.mv = {"on_wall": false}
		boss._pos = Vector2(880.0, 860.0)
		boss.gap_f = 0
		boss.forced_queue.append(&"ember_roll_red")
		boss.moves_by_group.clear()
		hero.global_position = Vector2(hero_x, hero_y)
		hero.hp = 5
		var jumped: bool = false
		var min_y: float = 9999.0
		var f: int = 0
		while f < 500 and boss.state != &"pant":
			await get_tree().physics_frame
			f += 1
			if boss.pose.begins_with("ball_") and not jumped and absf(boss._pos.x - hero.global_position.x) < float(lead) and boss.state == &"attack" and int(boss.mv.get("seg", -1)) >= 0 and boss.mv.has("roll_pos"):
				Input.action_press(&"jump")
				jumped = true
			if jumped and f % 1 == 0:
				min_y = minf(min_y, hero.global_position.y)
				if absf(boss._pos.x - hero.global_position.x) < 40.0:
					print("R37E ROLLPROBE lead %d pass: hero y %.0f (floor %.0f) ball y %.0f hp %d" % [lead, hero.global_position.y, hero_y, boss._pos.y, hero.hp])
		Input.action_release(&"jump")
		print("R37E ROLLPROBE lead %d: hp after %d, apex %.0f px up" % [lead, hero.hp, hero_y - min_y])
		await wait(200)


## Does the parry land on the gold swipe? The hero (hurtable) stands `stand` px in front of her and presses parry at the move's tick s2 - `lead` (--lead= and --stand=).
func _rakeprobe() -> void:
	hero.invulnerable = false
	Kit.force_active = 1
	for k: StringName in [&"weapon", &"parry", &"dash"]:
		Kit.unlock(k)
	await wait(30)
	var j: Dictionary = Rimefang.move(&"claw_rake")
	var s2: int = int(j["swipe2_f"])
	for lead: int in [12, 9, 6, 3]:
		for stand: int in [34, 48]:
			boss.set_state(&"idle")
			boss.mv = {"on_wall": false}
			boss._pos = Vector2(600.0, 860.0)
			boss.gap_f = 0
			boss.forced_queue.append(&"claw_rake")
			hero.hp = 5
			var perfect0: int = hero.combat.perfect_parries
			var parries0: int = hero.combat.parries
			var pressed: bool = false
			var f: int = 0
			while f < 400 and boss.state != &"pant":
				await get_tree().physics_frame
				f += 1
				var mt: int = int(boss.mv.get("t", -1))
				if boss.state == &"attack" and mt >= 0:
					hero.global_position = Vector2(boss._pos.x - float(stand), 860.0)
					hero.velocity = Vector2.ZERO
					hero.facing = 1
					hero.input.mouse_override = boss.global_position + Vector2(0.0, -30.0)
					if mt == s2 - lead and not pressed:
						Input.action_press(&"parry")
						pressed = true
					elif mt == s2 - lead + 3:
						Input.action_release(&"parry")
			Input.action_release(&"parry")
			print("R37E RAKEPROBE lead %d stand %d: perfect %d late/any %d hp %d parried %s" % [lead, stand, hero.combat.perfect_parries - perfect0, hero.combat.parries - parries0, hero.hp, str(boss.parries)])
			await wait(150)


## The approach as a person meets it: stills every `every` ticks from the room's first tick until the fight starts (the hero is held by the room, the camera pans along the tracks).
func _approach() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out_dir))
	var f: int = 0
	while f < 300 and not boss.started:
		await get_tree().physics_frame
		f += 1
		if f % every == 0:
			shot("a_%03d" % f)
	await wait(20)
	shot("go")
