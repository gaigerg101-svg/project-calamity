extends Node
## Run 36 lane B: the rot-root serpent's stage. Loads the Forest boss arena and plays it with the hero held and unhurtable, so every move can be looked at.
##   python tools/godot_slot.py --timeout 300 -- --headless --fixed-fps 60 --path . res://tools/r36/b_play.tscn -- --script=probe
##   python tools/godot_slot.py --timeout 300 -- --path . --windowed --resolution 1280x720 res://tools/r36/b_play.tscn -- --script=moves --moves=erupt,lunge --out=proofs/r36/b/moves
## Scripts: probe (headless: the whole fight, chips it down, prints the moves, the states and the attack table), moves (one move at a time, a still every --every ticks,
## notes.txt with the tick, sub-state and head position), fight (stills of a person-pace stretch)

const SCENE: String = "res://rooms/boss/forest_boss.tscn"

var script_name: String = "probe"
var out_dir: String = "proofs/r36/b/moves"
var moves: Array[String] = ["erupt", "lunge", "burst", "spears", "arch"]
var every: int = 4
var hero_x: float = 320.0
var room: Node2D = null
var boss: RotSerpent = null
var hero: Hero = null
var shot_n: int = 0
var notes: Array[String] = []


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
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	await get_tree().process_frame
	CheatsPage.register_f2()
	RotSerpent.register_r36()
	F2Tunables.set_value(RotSerpent.R36_ROW, true)
	GameState.reset()
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	hero = room.get(&"hero") as Hero
	boss = room.get(&"boss") as RotSerpent
	hero.invulnerable = true
	if script_name != "moments":
		room.set(&"approach_f", -1)
		hero.input.set_lock(&"sapheart_approach", false)
		boss.intro_f = 12
		boss.opening_left.clear()
	_run.call_deferred()


func wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func shot(label: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	var base: String = "%s/%03d_%s" % [out_dir, shot_n, label]
	shot_n += 1
	img.save_png(ProjectSettings.globalize_path("res://" + base + ".png"))
	notes.append("%s tick=%d state=%s attack=%s sub=%d head=(%.0f,%.0f) hero=(%.0f,%.0f) hp=%d" % [label, boss.tick, String(boss.state), String(boss.attack_id), boss.sub, boss.head.x, boss.head.y, hero.global_position.x, hero.global_position.y, boss.health.hp])


func _run() -> void:
	await wait(20)
	hero.global_position = Vector2(hero_x, 320.0)
	match script_name:
		"probe":
			await _probe()
		"moves":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out_dir))
			await _moves()
		"fight":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out_dir))
			await _fight()
		"moments":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out_dir))
			await _moments()
		"bloom":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out_dir))
			await _bloom()
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path("res://" + out_dir + "/notes.txt"), FileAccess.WRITE) if script_name != "probe" else null
	if f != null:
		f.store_string("\n".join(notes))
		f.close()
	get_tree().quit(0)


func _chip(dmg: int, idx: int = 0) -> void:
	var info: HitInfo = HitInfo.new()
	info.attacker = hero
	info.team = &"hero"
	info.damage = dmg
	info.contact = boss.parts[idx].global_position
	boss.parts[idx].receive(info)


func _probe() -> void:
	var states: Dictionary[StringName, int] = {}
	var chip: int = maxi(1, boss.health.max_hp / 36)
	for f: int in 60 * 160:
		await get_tree().physics_frame
		states[boss.state] = int(states.get(boss.state, 0)) + 1
		hero.global_position = Vector2(hero_x + sin(float(f) * 0.01) * 120.0, 320.0)
		if f % 100 == 50 and boss.started and boss.state in [&"idle", &"attack"] and boss.exposed:
			_chip(chip)
		elif f % 240 == 120 and boss.started and boss.state in [&"idle", &"attack"]:
			_chip(chip, 2)  # a bead: reduced
		if boss.state == &"plea" and boss.state_f > 60:
			_chip(1)
		if boss.state == &"done":
			break
	var ids: Array[String] = []
	for m: Dictionary in boss.table_log:
		ids.append("%s@%d" % [m["id"], int(m["start"])])
	print("R36B PROBE moves: %s" % ", ".join(ids))
	print("R36B PROBE states: %s" % str(states))
	print("R36B PROBE shots=%d spikes=%d hp=%d/%d" % [boss.shots_made, boss.spikes_made, boss.health.hp, boss.health.max_hp])
	print("R36B PROBE DONE moves=%d phase=%d result=%s" % [boss.table_log.size(), boss.phase, String(boss.result)])


func _moves() -> void:
	await wait(30)
	for id: String in moves:
		while boss.state != &"idle" or not boss.started:
			await get_tree().physics_frame
		boss.gap_f = 0
		boss.forced_queue.append(StringName(id))
		boss.last_hit_tick = -9999
		var t0: int = boss.tick
		var n: int = 0
		while boss.tick - t0 < 900:
			await get_tree().physics_frame
			if (boss.tick - t0) % every == 0:
				shot("%s_%03d" % [id, boss.tick - t0])
			if boss.attack_id == &"" and boss.tick - t0 > 10 and boss.state == &"idle":
				n += 1
				if n > 40:
					break
		await wait(10)


## The boss's moments (item 5): the entrance inside the room's approach, phase 2's ignition, the last blow and the death (bead by bead).
func _moments() -> void:
	hero.global_position = Vector2(hero_x - 200.0, 320.0)
	for f: int in 270:
		await get_tree().physics_frame
		if f % 10 == 0:
			shot("a_entrance_%03d" % f)
	while not boss.started:
		await get_tree().physics_frame
	await wait(30)
	boss.gap_f = 9999
	boss.health.hp = int(float(boss.health.max_hp) * 0.52)
	var info: HitInfo = HitInfo.new()
	info.attacker = hero
	info.team = &"hero"
	info.damage = 20
	info.contact = boss.head
	boss._part_hit(info, 0)
	for f2: int in 120:
		await get_tree().physics_frame
		if f2 % 8 == 0:
			shot("b_ignite_%03d" % f2)
	boss.gap_f = 9999
	await wait(30)
	boss.health.hp = 6
	boss._any_gate = -9999
	boss._part_hit(info, 0)
	await wait(100)
	hero.global_position = Vector2(boss.plea_spot().x - 150.0, 320.0)
	await wait(20)
	boss._any_gate = -9999
	boss._part_hit(info, 0)
	for f3: int in 220:
		await get_tree().physics_frame
		if f3 % 10 == 0:
			shot("c_death_%03d" % f3)


## The Lantern Bloom (item 3) in the boss arena's real light: it stands to the right of the hero, who stays still and unhurtable; a still every 6 ticks.
func _bloom() -> void:
	boss.gap_f = 99999
	boss.health.invulnerable = true
	hero.global_position = Vector2(260.0, 320.0)
	var b: LanternBloom = (load("res://game/enemies/forest/lantern_bloom.tscn") as PackedScene).instantiate() as LanternBloom
	b.position = Vector2(470.0, 320.0)
	room.add_child(b)
	for f: int in 220:
		await get_tree().physics_frame
		hero.global_position = Vector2(260.0, 320.0)
		if f % 6 == 0:
			shot("bloom_%03d" % f)


func _fight() -> void:
	for f: int in 60 * 40:
		await get_tree().physics_frame
		hero.global_position = Vector2(hero_x + sin(float(f) * 0.012) * 90.0, 320.0)
		if f % every == 0:
			shot("f%04d" % f)
