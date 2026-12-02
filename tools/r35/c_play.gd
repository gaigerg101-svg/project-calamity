extends Node
## Run 35 lane C: the "play it like GG" stage (copy of tools/r34/p_play.gd). Loads a room (--room=res://...), acts a named script with the same
## Input.action_press path as the keyboard, writes full-frame 640x360 stills to --out=<dir> at the ticks the script marks, plus notes.txt (tick, state, x).
##   python tools/godot_slot.py --timeout 150 -- --path . --windowed --resolution 1280x720 res://tools/r35/c_play.tscn -- --script=hold --out=proofs/r35/c/gg6_x
## Scripts: hold (item 1: hold attack 3 s at a dummy), face (item 2: the mouse behind him), hit (item 3: blow on a Thrall, then he is hit)

var out_dir: String = "proofs/r35/c/still"
var room_path: String = "res://rooms/combat/combat_lab.tscn"
var script_name: String = "hold"
var weapon: StringName = &"ferrum"
var room: Node = null
var hero: Hero = null
var shot_n: int = 0
var notes: Array[String] = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--room="):
			room_path = a.trim_prefix("--room=")
		elif a.begins_with("--script="):
			script_name = a.trim_prefix("--script=")
		elif a.begins_with("--weapon="):
			weapon = StringName(a.trim_prefix("--weapon="))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out_dir) if not out_dir.is_absolute_path() else out_dir)
	Kit.force_active = 0
	Loadout.persist = false
	HeroHud.card_seen = true  # the KEYS card sat over the hero in the lab's first stills
	room = (load(room_path) as PackedScene).instantiate()
	add_child(room)
	hero = room.get_node_or_null(^"Hero") as Hero
	_run.call_deferred()


func wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func press(action: StringName, ticks: int = 1) -> void:
	Input.action_press(action)
	await wait(ticks)
	Input.action_release(action)


## One still of the frame drawn last (no wait: the tick the script marks is the tick the picture shows, give or take one render frame).
func shot(label: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	var base: String = "%s/%02d_%s" % [out_dir, shot_n, label]
	shot_n += 1
	img.save_png(ProjectSettings.globalize_path("res://" + base + ".png") if not base.is_absolute_path() else base + ".png")
	notes.append("%s tick=%d state=%s facing=%d x=%.2f vx=%.1f hp=%d" % [label, hero.tick, String(hero.state), hero.facing, hero.global_position.x, hero.velocity.x, hero.hp])


func _run() -> void:
	await wait(40)
	match script_name:
		"hold":
			await _hold()
		"face":
			await _face()
		"hit":
			await _hit_feel()
		"crow":
			await _crow()
		"rain":
			await _rain()
		"mash":
			await _mash()
		"moment":
			await _moment()
		_:
			notes.append("unknown script " + script_name)
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path("res://" + out_dir + "/notes.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(notes) + "\n")
		f.close()
	print("C_PLAY_DONE ", "\n".join(notes))
	get_tree().quit()


## Item 1 (rule C1): he stands in front of a straw dummy and holds attack for 3 s with no stick; six stills, x must not change.
func _hold() -> void:
	hero.position = Vector2(300.0, 320.0)
	hero.facing = 1
	hero.combat.set_slot(&"a", weapon)
	var dummy: Node2D = room.get("straw_a") as Node2D
	if dummy != null:
		dummy.position.x = 336.0
	(room.get("turret") as TurretDummy).enabled = false
	await wait(20)
	await shot("standing_before")
	Input.action_press(&"attack_a")
	for i: int in 5:
		await wait(12 if i == 0 else 36)
		await shot("holding_%d" % shot_n)
	Input.action_release(&"attack_a")


## Item 2 (rule C2): he runs right with the mouse behind him and taps attack three times; six stills show the turn, the shot leaving the FRONT of the aim side,
## the kept side after the move and the turn back. The mouse stays 120 px behind his chest.
func _face() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	hero.position = Vector2(200.0, 320.0)
	hero.facing = 1
	hero.combat.set_slot(&"a", weapon)
	(room.get("turret") as TurretDummy).enabled = false
	await wait(20)
	hero.input.mouse_override = hero.global_position + InputSampler.CHEST + Vector2(-120.0, 0.0)
	await wait(4)
	Input.action_press(&"move_right")
	for i: int in 24:
		hero.input.mouse_override = hero.global_position + InputSampler.CHEST + Vector2(-120.0, 0.0)
		await wait(1)
	await shot("running_right")
	for tap: int in 3:
		hero.input.mouse_override = hero.global_position + InputSampler.CHEST + Vector2(-120.0, 0.0)
		Input.action_press(&"attack_a")
		await wait(1)
		Input.action_release(&"attack_a")
		await wait(5)
		hero.input.mouse_override = hero.global_position + InputSampler.CHEST + Vector2(-120.0, 0.0)
		if tap == 0:
			await shot("tap1_turned_to_the_mouse")
		await wait(14)
		hero.input.mouse_override = hero.global_position + InputSampler.CHEST + Vector2(-120.0, 0.0)
		if tap == 1:
			await shot("tap2_still_turned")
		if tap == 2:
			await shot("tap3_still_turned")
	await wait(8)
	await shot("after_the_last_move_side_kept")
	await wait(24)
	await shot("facing_his_movement_again")
	Input.action_release(&"move_right")


## Item 3 (rules C3, C4): the sword hits a hollow acolyte (a light enemy) that stands 44 px ahead: before, the blow (it recoils), the next blow inside the lockout (it does not),
## then the acolyte hits HIM (take_hit): the freeze and the shake. Six stills.
func _hit_feel() -> void:
	hero.position = Vector2(300.0, 320.0)
	hero.facing = 1
	hero.combat.set_slot(&"a", &"ferrum")
	(room.get("turret") as TurretDummy).enabled = false
	for d: Variant in [room.get("straw_a"), room.get("straw_b"), room.get("walker")]:
		if d is Node2D:
			(d as Node2D).position.x = 1500.0
	var e: IchorEnemy = (load("res://game/enemies/hollow_acolyte/hollow_acolyte.tscn") as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(344.0, 320.0)
	room.add_child(e)
	await wait(20)
	e.poise.max_value = 99.0
	e.speed_px_s = 0.0
	e.position.x = 344.0
	await shot("before")
	Input.action_press(&"attack_a")
	await wait(7)
	await shot("blow_lands_enemy_recoils")
	await wait(8)
	await shot("recoil_reels_%s" % String(e.state))
	Input.action_release(&"attack_a")
	await wait(30)
	hero.take_hit(1, e.global_position)
	await wait(1)
	await shot("hit_freeze_scene_holds")
	await wait(5)
	await shot("hit_shake_stagger")
	await wait(30)
	await shot("recovered")


## The Rot Crow as a vulture (R35 FAIR FIGHTS): perched, takeoff, flight, the wind-up (wings up, crimson eye), the swoop (a strip of 8 stills 4 ticks apart), the pull-up.
func _crow() -> void:
	hero.position = Vector2(80.0, 320.0)
	hero.facing = 1
	hero.max_hp = 99
	hero.hp = 99
	(room.get("turret") as TurretDummy).enabled = false
	for d: Variant in [room.get("straw_a"), room.get("straw_b"), room.get("walker")]:
		if d is Node2D:
			(d as Node2D).position.x = 1500.0
	var c: RotCrow = (load("res://game/enemies/forest/rot_crow.tscn") as PackedScene).instantiate() as RotCrow
	c.position = Vector2(400.0, 232.0)
	room.add_child(c)
	await wait(30)
	await shot("1_perched_he_is_far")
	hero.position = Vector2(300.0, 320.0)
	var took: bool = false
	var wind: bool = false
	var swoop_n: int = 0
	var pulled: bool = false
	var flew: bool = false
	for i: int in 900:
		await wait(1)
		if not took and c.r35_ph == 1 and c.tick - c.r35_t0 >= 8:
			took = true
			await shot("2_takeoff_flapping")
		if not flew and c.r35_ph == 2 and c.r35_side_f >= 60:
			flew = true
			await shot("3_flying_in_arcs")
		if not wind and c.state == &"tell" and c.state_f >= 30:
			wind = true
			await shot("4_wind_up_wings_up")
		if c.state == &"attack" and swoop_n < 8 and c.state_f % 4 == 0:
			swoop_n += 1
			await shot("strip_swoop_%d" % swoop_n)
		if not pulled and c.state == &"recover" and c.state_f >= 14:
			pulled = true
			await shot("5_pull_up_and_away")
		if pulled and swoop_n >= 8:
			break
	await wait(60)
	await shot("6_flying_again_gap")


## The Sapheart's rain (R35 FAIR FIGHTS holds the cast pose until the last drop lands): the real room at 1x. Six stills: the tell, the first drops, the move's own end tick (the
## old gap would start here), the pose still held with drops falling, the last drop, the gap. notes.txt also counts the drops that were outside the camera's view.
func _rain() -> void:
	var boss: Sapheart = room.get("boss") as Sapheart
	hero = room.get("hero") as Hero
	room.set("approach_f", -1)
	boss.intro_f = 1
	boss.opening_left.clear()
	await wait(30)
	hero.input.enabled = true
	hero.hp = 99
	hero.max_hp = 99
	boss.gap_f = 0
	boss.last_hit_tick = -9999
	boss.forced_queue = [&"rain"]
	var cam: Camera2D = get_viewport().get_camera_2d()
	var end_f: int = boss._move_end_f(&"rain")
	var seen: Dictionary = {}
	var outside: int = 0
	var total: int = 0
	var started: bool = false
	for i: int in 700:
		await wait(1)
		if boss.state == &"attack" and boss.attack_id == &"rain":
			started = true
			var t: int = boss.state_f
			var drops: int = ForestHazards.count(get_tree(), "spore")
			if t == 20 and not seen.has("tell"):
				seen["tell"] = true
				await shot("1_tell_pose_t%d" % t)
			if t == int(boss.move(&"rain")["tell"] if boss.move(&"rain").has("tell") else boss.move(&"rain")["tell_f"]) + 30 and not seen.has("first"):
				seen["first"] = true
				await shot("2_drops_falling_t%d_n%d" % [t, drops])
			if t == end_f and not seen.has("end"):
				seen["end"] = true
				await shot("3_move_own_end_t%d_drops%d" % [t, drops])
			if t == end_f + 50 and not seen.has("held"):
				seen["held"] = true
				await shot("4_still_held_t%d_drops%d_pose%s" % [t, drops, String(boss.pose)])
			if t > end_f + 90 and drops > 0 and drops <= 3 and not seen.has("last"):
				seen["last"] = true
				await shot("5_last_drops_t%d_drops%d" % [t, drops])
			if cam != null:
				var cx: float = cam.get_screen_center_position().x
				for n: Node in get_tree().get_nodes_in_group(ForestHazards.GROUP):
					if n.get(&"kind") == "spore" and n is Node2D:
						total += 1
						if absf((n as Node2D).global_position.x - cx) > 330.0:
							outside += 1
		elif started and boss.state == &"idle" and not seen.has("gap"):
			seen["gap"] = true
			await wait(20)
			await shot("6_gap_shown_drops%d" % ForestHazards.count(get_tree(), "spore"))
			break
	notes.append("rain: spore samples %d, outside the camera's view %d, move end tick %d, state now %s" % [total, outside, end_f, String(boss.state)])


## Item 6 (rule C8): in the REAL Forest (--room=res://rooms/forest/forest.tscn at 1x) he walks up to the first Mawroot and the first Root Thrall and mashes (no dodge): the tell
## runs out under his blows and lands (R35 FAIR FIGHTS), the punish follows. `--enemy=mawroot|root_thrall`. Stills: far, tell with blows, the strike, after.
func _mash() -> void:
	hero = room.get("hero") as Hero if room.get("hero") != null else hero
	if hero == null:
		hero = room.find_child("Hero", true, false) as Hero
	var want: String = "mawroot"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--enemy="):
			want = a.trim_prefix("--enemy=")
	hero.hp = 5
	await wait(120)
	var target: IchorEnemy = (load("res://game/enemies/forest/%s.tscn" % want) as PackedScene).instantiate() as IchorEnemy
	room.add_child(target)  # the Forest streams its own enemies in later: this one stands where the hero starts, on the real background
	target.global_position = hero.global_position + Vector2(170.0, 0.0)
	hero.facing = 1
	hero.combat.set_slot(&"a", &"ferrum")
	await wait(60)
	await shot("1_%s_far" % want)
	Input.action_press(&"move_right")
	Input.action_press(&"attack_a")
	var seen: Dictionary = {}
	for i: int in 260:
		await wait(1)
		if not is_instance_valid(target):
			break
		if absf(target.global_position.x - hero.global_position.x) <= 46.0:
			Input.action_release(&"move_right")
		if target.state == &"tell" and target.state_f == 22 and not seen.has("tell"):
			seen["tell"] = true
			await shot("2_tell_under_his_blows_hp%d" % target.health.hp)
		if target.state == &"attack" and target.state_f == 4 and not seen.has("hit"):
			seen["hit"] = true
			await shot("3_the_strike_lands_hero_hp%d" % hero.hp)
		if target.state == &"recover" and target.state_f == 14 and not seen.has("rec"):
			seen["rec"] = true
			await shot("4_recover_punish_hp%d" % target.health.hp)
		if target.dead and not seen.has("dead"):
			seen["dead"] = true
			await shot("5_dead_hero_hp%d" % hero.hp)
			break
	Input.action_release(&"move_right")
	Input.action_release(&"attack_a")
	await wait(20)
	await shot("6_after_hero_hp%d" % hero.hp)


## Item 8 (rule C7): the Sapheart's last blow in the real arena at 1x: the blow, the freeze + burst + 2 px shake, the beat of stillness, then it moves and the choice opens.
func _moment() -> void:
	var boss: Sapheart = room.get("boss") as Sapheart
	hero = room.get("hero") as Hero
	room.set("approach_f", -1)
	boss.intro_f = 1
	boss.opening_left.clear()
	await wait(40)
	hero.input.enabled = true
	hero.hp = 99
	hero.max_hp = 99
	boss.gap_f = 9999
	await wait(20)
	await shot("1_before_the_last_blow")
	boss.health.hp = 1
	var info: HitInfo = HitInfo.new()
	info.damage = 1
	info.attacker = hero
	info.team = &"hero"
	boss._on_hit(info)
	await shot("2_the_blow_frozen_burst_t0_boss%d_hero%d" % [boss.hitstop_f, hero.hitstop_f])
	var p0: Vector2 = boss.global_position
	var n: int = 0
	for i: int in 140:
		await wait(1)
		n += 1
		if n == 14:
			await shot("3_stillness_begins_after_the_freeze_t%d" % n)
		if n == 36:
			await shot("4_still_held_t%d_moved%.0f" % [n, boss.global_position.distance_to(p0)])
		if n == 60:
			await shot("5_it_moves_t%d_moved%.0f" % [n, boss.global_position.distance_to(p0)])
		if n == 130:
			await shot("6_the_choice_is_open_t%d_state%s" % [n, String(boss.state)])
