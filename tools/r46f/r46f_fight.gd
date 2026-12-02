extends Node
## Run 46 lane F: the fight runner. Real damage (never god mode), F2 R46 NEW FIGHT pinned ON, lane R's shaft (Arena46) or Run 45's hall with the new boss swapped in.
## One line per fight and a summary:
##   R46F FIGHT <i> {"result": won|lost|timeout, "seconds", "boss_hp_pct", "hero_hits", "phase", "moves": {...}, "stats": {...}, "brain": {state: ticks}}
##   R46F SUMMARY bot=<b> arena=<a> wins=<w>/<n> median_s=<s> ...
## Run (foreground, <= 590 s a call):
##   python tools/godot_slot.py --timeout 590 -- --headless --fixed-fps 60 --path . res://tools/r46f/r46f_fight.tscn -- --bot=masher --fights=3 [--arena=46|49|old] [--max_s=240]
##   (Run 49: --arena=49 = lane A's 1920 x 1080 den with F2 SNOW BOSS > R49 DEN pinned ON; the den's scene missing = one "R46F DEN MISSING" line and no fights, never a crash)
##   [--hero_hp=<n>] [--boss_hp=<n>] [--seed=<n>] [--shots=<res dir> --every=<ticks>] [--debug]
## Bots: none (he stands still: a probe), masher (tools/r46f/masher_bot.gd), precision (tools/r46f/precision_bot.gd).

const ARENA46: String = "res://rooms/snow/boss46/arena46.tscn"
const OLD: String = "res://rooms/snow/boss/rimefang_arena.tscn"
const ARENA49: String = "res://rooms/snow/boss49/arena49.tscn"  ## Run 49 A's den (R49 DEN)
const JUMPS: String = "res://data/test/jumps.json"

var fights: int = 3
var bot_name: String = "none"
var arena_kind: String = "46"
var max_s: float = 240.0
var hero_hp: int = 0
var boss_hp: int = 0
var boss_pct: int = 0  ## --boss_pct=<n>: he starts at n % of his health (a phase test without the first phase)
var seed0: int = 1
var shots_dir: String = ""
var every: int = 120
var debug: bool = false
var hero_at: Vector2 = Vector2.INF  ## Run 49: --hero_at=x,y puts the hero there once the fight starts (a perch probe: is there a safe spot? never a balance run)
var force_state: String = ""  ## Run 51 lead: --force_state=stagger|ride|plea|death|break2|break3|entrance: once he is in PLAN he enters that state (lane Q's captures of states --force cannot reach; never a balance run)
var _fs_step: int = 0  ## Run 51: the force_state's own clock (ride: latch the hook a few ticks after the stagger opens; death: the killing blow after the plea)
var force_move: String = ""  ## Run 49: --force=<move id>: once he is in PLAN he begins that move at once (a probe or a capture of one move; never a balance run)
var arena_given: bool = false  ## --arena= was on the command line (else the shipped default: the den when F2 SNOW BOSS > R49 DEN ships ON, Run 49 lead MIGRATIONS[12])
var den_cmd: int = -1  ## Run 49: `--f2.r49_den=on|off` (the lane check's row switch; F2Tunables.clear_for_test wipes the command line, so the runner keeps it): 1 = the den, 0 = the shaft
var rig_cmd: int = -1  ## Run 49: `--f2.r49_rig_anim=on|off`
var f2_flags: Dictionary = {}  ## Run 50 lead: every other `--f2.<id>=on|off` (StringName -> bool), set again after clear_for_test in each fight
# R61B begin
var r61b_xp: int = -1  ## Run 61 B: --xp=<n>: the arrival's level pinned (F2 R22 LEVELS on, xp in headless); printed in R61B ARRIVAL with the hero's HP and bar
var _r61b_arrival_said: bool = false
# R61B end
var jump: bool = false  ## --jump=1: enter the shaft through JUMP TO snow_boss46 (the game's path: its kit, chain and story state), not a bare instance (Run 49: with --arena=49 it goes through the den's own JUMP TO beat, else a bare den)


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--fights="):
			fights = int(a.substr(9))
		elif a.begins_with("--bot="):
			bot_name = a.substr(6)
		elif a.begins_with("--arena="):
			arena_kind = a.substr(8)
			arena_given = true
		elif a.begins_with("--max_s="):
			max_s = float(a.substr(8))
		elif a.begins_with("--hero_hp="):
			hero_hp = int(a.substr(10))
		elif a.begins_with("--boss_hp="):
			boss_hp = int(a.substr(10))
		elif a.begins_with("--boss_pct="):
			boss_pct = int(a.substr(11))
		elif a.begins_with("--seed="):
			seed0 = int(a.substr(7))
		elif a.begins_with("--shots="):
			shots_dir = a.substr(8)
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a == "--debug":
			debug = true
		elif a.begins_with("--hero_at="):
			var xy: PackedStringArray = a.substr(10).split(",")
			hero_at = Vector2(float(xy[0]), float(xy[1]))
		elif a.begins_with("--force="):
			force_move = a.substr(8)
		elif a.begins_with("--force_state="):
			force_state = a.substr(14)
		elif a.begins_with("--jump="):
			jump = a.substr(7) == "1"
		elif a.begins_with("--f2.r49_den="):
			den_cmd = 1 if a.substr(13) in ["on", "true", "1"] else 0
		elif a.begins_with("--f2.r49_rig_anim="):
			rig_cmd = 1 if a.substr(18) in ["on", "true", "1"] else 0
		# R61B begin
		elif a.begins_with("--xp="):
			r61b_xp = int(a.substr(5))  # Run 61 B: the measured arrival level pinned (Run 60 LEARNED 3)
		elif a.begins_with("--level="):
			r61b_xp = Levels.xp_at(int(a.substr(8)))  # the same, by level (the lead's whole-route walk prints levels)
		# R61B end
		elif a.begins_with("--f2.") and a.contains("="):
			var kv: PackedStringArray = a.substr(5).split("=", true, 1)
			f2_flags[StringName(kv[0])] = kv[1] in ["on", "true", "1"]  # Run 50 lead (REDTEAM 4): every --f2.<id>= flag, re-applied after clear_for_test per fight
	if not arena_given and den_cmd == -1 and F2Tunables.R49_DEN_DEFAULT:
		arena_kind = "49"  # no flags: the room the shipped game plays
	if den_cmd == 1 and arena_kind == "46":
		arena_kind = "49"
	elif den_cmd == 0 and arena_kind == "49":
		arena_kind = "46"
	await get_tree().process_frame
	if arena_kind == "49" and not ResourceLoader.exists(ARENA49):
		print("R46F DEN MISSING %s (lane A's den is not merged in this tree): no fights run" % ARENA49)  # fail soft (Run 49 F step 0)
		print("R46F SUMMARY bot=%s arena=%s wins=0/0 median_win_s=-1.0 median_boss_left_pct=-1" % [bot_name, arena_kind])
		get_tree().quit(0)
		return
	var wins: int = 0
	var times: Array[float] = []
	var left: Array[float] = []
	for i: int in fights:
		var res: Dictionary = await _fight(seed0 + i)
		print("R46F FIGHT %d %s" % [i + 1, JSON.stringify(res)])
		if String(res["result"]) == "won":
			wins += 1
			times.append(float(res["seconds"]))
		else:
			left.append(float(res["boss_hp_pct"]))
	times.sort()
	left.sort()
	var med: float = times[times.size() / 2] if not times.is_empty() else -1.0
	var med_left: float = left[left.size() / 2] if not left.is_empty() else -1.0
	print("R46F SUMMARY bot=%s arena=%s wins=%d/%d median_win_s=%.1f median_boss_left_pct=%.0f" % [bot_name, arena_kind, wins, fights, med, med_left])
	get_tree().quit(0)


func _fight(seed_v: int) -> Dictionary:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")
	Rimefang.register_f2()
	RimefangR46.register_r46()
	F2Tunables.set_value(RimefangR46.NEW_FIGHT_ROW, true)
	F2Tunables.set_value(RimefangR45.NEW_ROW, true)
	F2Tunables.register_r49()  # Run 49: the two SNOW BOSS rows (OFF by default); the den row is pinned per run kind just below
	F2Tunables.set_value(F2Tunables.R49_DEN, arena_kind == "49")
	F2Tunables.set_value(F2Tunables.R49_RIG_ANIM, rig_cmd == 1 or (rig_cmd == -1 and F2Tunables.R49_RIG_ANIM_DEFAULT))  # the shipped clips (the rig set when it ships ON); --f2.r49_rig_anim=on|off overrides
	F2Tunables.register_r50()  # Run 50 lead: the three R50 rows (OFF by default)
	F2Tunables.register_r51()  # Run 51 lead: the three R51 rows (OFF by default)
	F2Tunables.register_r52()  # Run 52 lead: R52 RIMEFANG + the four WORLD rows (OFF by default)
	for k: StringName in f2_flags.keys():
		if k != F2Tunables.R49_DEN and k != F2Tunables.R49_RIG_ANIM:
			F2Tunables.set_value(k, bool(f2_flags[k]))
	print("R46F ROWS r50_telegraphs=%s r50_frames=%s r50_new_attacks=%s r51_transitions=%s r51_strings=%s r51_fixes=%s r52_rimefang=%s r52_snow_enemies=%s r52_snow_rooms=%s" % [F2Tunables.get_b(F2Tunables.R50_TELEGRAPHS, false), F2Tunables.get_b(F2Tunables.R50_FRAMES, false), F2Tunables.get_b(F2Tunables.R50_NEW_ATTACKS, false),
		F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT), F2Tunables.get_b(F2Tunables.R51_STRINGS, F2Tunables.R51_STRINGS_DEFAULT), F2Tunables.get_b(F2Tunables.R51_FIXES, F2Tunables.R51_FIXES_DEFAULT),
		F2Tunables.get_b(F2Tunables.R52_RIMEFANG, F2Tunables.R52_RIMEFANG_DEFAULT), F2Tunables.get_b(F2Tunables.R52_SNOW_ENEMIES, F2Tunables.R52_SNOW_ENEMIES_DEFAULT), F2Tunables.get_b(F2Tunables.R52_SNOW_ROOMS, F2Tunables.R52_SNOW_ROOMS_DEFAULT)])
	F2Tunables.set_value(BossDeath.ROW, true)
	# R61B begin
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 1.0)  # real damage, printed with the arrival
	R61Scope.register_f2()
	F2Tunables.set_value(R61Scope.ROW_DEATH, false)  # F's death card pauses the tree for a press: a reading counts the death and moves on
	F2Tunables.set_value(CheatsPage.GOD, false)
	if r61b_xp >= 0:
		F2Tunables.set_value(Loadout.F2_LEVELS, true)
		Loadout.xp_in_headless = true
		Loadout.xp = r61b_xp
	# R61B end
	Rimefang.result_memory = &""
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	WalkFirst.force = -1
	var r: Node2D = null
	var boss: RimefangR46 = null
	if (arena_kind == "46" and ResourceLoader.exists(ARENA46)) or (arena_kind == "49" and ResourceLoader.exists(ARENA49)):
		var den: bool = arena_kind == "49"
		var sc: GDScript = load("res://rooms/snow/boss46/arena46.gd") as GDScript
		sc.call(&"fresh_visit")
		var den_beat: String = _den_beat_id() if den else ""
		if jump and (not den or den_beat != ""):
			# the game's own path: JUMP TO snow_boss46 (JumpTo._begin: the kit, the story-over state, the chain setup, then the scene), with the scene change
			# handed to this runner (JumpTo.scene_handler) so the runner is not the scene that gets freed
			var holder: Array[Node2D] = [null]
			JumpTo.scene_handler = func(path: String) -> void:
				var w: Node2D = (load(path) as PackedScene).instantiate() as Node2D
				w.name = "World"
				get_tree().root.add_child(w)
				get_tree().current_scene = w
				holder[0] = w
			JumpTo.go(get_tree(), den_beat if den else "snow_boss46")
			JumpTo.scene_handler = Callable()
			r = holder[0]
		else:
			r = (load(ARENA49 if den else ARENA46) as PackedScene).instantiate() as Node2D
			r.name = "World"
			get_tree().root.add_child(r)
			get_tree().current_scene = r
		boss = r.get(&"boss") as RimefangR46
		if Beats.is_playing():
			Beats.skip()
	else:
		r = (load(OLD) as PackedScene).instantiate() as Node2D
		r.name = "World"
		get_tree().root.add_child(r)
		get_tree().current_scene = r
		var old: Node = r.get(&"boss") as Node
		boss = RimefangR46.make_for(null) as RimefangR46
		boss.name = "Rimefang46"
		r.add_child(boss)
		if old != null:
			old.queue_free()
		r.set(&"boss", boss)
		var bar: Node = r.get(&"bar") as Node
		if bar != null:
			bar.set(&"boss", boss)
		var cam: PixelCamera = r.get(&"cam") as PixelCamera
		if cam != null:
			cam.set_boss_focus(boss, 0.4)
		boss.intro_f = 30
	var hero: Hero = r.get(&"hero") as Hero
	if boss == null or hero == null:
		r.queue_free()
		await get_tree().process_frame
		return {"result": "error", "seconds": 0, "boss_hp_pct": 100, "why": "no boss or hero"}
	boss.rng.seed = seed_v * 13 + 5
	boss.sel.rng.seed = seed_v * 31 + 7
	hero.relics.set_on(&"line", true)  # the hook (a person's game turns it on; headless runs start with no relic: RelicSet.live_default)
	if hero_hp > 0:
		hero.max_hp = hero_hp
		hero.hp = hero_hp
	if boss_hp > 0:
		boss.health.max_hp = boss_hp
		boss.health.hp = boss_hp
	if boss_pct > 0:
		boss.health.hp = clampi(roundi(float(boss.health.max_hp) * float(boss_pct) / 100.0), 1, boss.health.max_hp)
	var bot: Node = null
	if bot_name != "none":
		bot = (load("res://tools/r46f/%s_bot.gd" % bot_name) as GDScript).new()
		bot.name = "Bot"
		r.add_child(bot)
		bot.call(&"setup", hero, boss, seed_v)
		if debug:
			bot.set(&"debug", true)
	var died: Array[bool] = [false]
	var on_died: Callable = func(_p: Vector2) -> void: died[0] = true
	Events.hero_died.connect(on_died)
	var on_hurt: Callable = func(_p: Vector2, dmg: int) -> void:
		if debug:
			var haz: String = "-"
			for hz: Node in boss._hazards_root.get_children():
				var hp2: Vector2 = (hz.get(&"_pos") as Vector2) if hz.get(&"_pos") != null else Vector2((hz.get(&"x") as float) if hz.get(&"x") != null else -999.0, hero.global_position.y)
				if hp2.distance_to(hero.global_position + Vector2(0.0, -20.0)) < 48.0:
					haz = String(hz.get(&"kind"))
			print("R46F HAZ %s" % haz)
			print("R46F HURT t=%d dmg=%d brain=%s move=%s pose=%s hero=(%.0f,%.0f) floor=%s boss=(%.0f,%.0f) facing=%d" % [boss.tick, dmg, String(boss.brain_state()), String(boss.cur.get("id", "")), boss.pose, hero.global_position.x, hero.global_position.y, str(hero.is_on_floor()), boss.global_position.x, boss.global_position.y, boss.facing_f] + ((" ball=%s" % str({"hop": (boss.cur["ball"] as Dictionary).get("hop"), "ht": (boss.cur["ball"] as Dictionary).get("hop_t"), "win": (boss.cur["ball"] as Dictionary).get("in_window"), "tx": (boss.cur["ball"] as Dictionary).get("tx")})) if boss.cur.has("ball") else "") + (" bot=%s" % String(bot.get(&"last_act")) if bot != null else ""))
	Events.hero_hurt.connect(on_hurt)
	var hits0: int = int(hero.hp)
	var brain: Dictionary = {}
	var f: int = 0
	var start: int = -1
	var max_f: int = int(max_s * 60.0)
	var result: String = "timeout"
	var errors_seen: int = 0
	var fight_t: int = 0  # Run 49: the camera rule's numbers: ticks of the fight, ticks he is off the screen (no part of him in the view), ticks of a tell / strike off the screen, ticks beyond view + 300 px
	var off_t: int = 0
	var off_act_t: int = 0
	var act_t: int = 0
	var far_t: int = 0
	var off_by: Dictionary = {}  # brain state -> ticks off the screen
	var break_t: int = 0
	while f < max_f + 900:
		await get_tree().physics_frame
		f += 1
		if not is_instance_valid(boss):
			break
		if boss.started and start < 0:
			start = f
		# R61B begin
		if not _r61b_arrival_said and start >= 0 and f - start == 30:
			_r61b_arrival_said = true
			print("R61B ARRIVAL %s" % JSON.stringify({"level": Loadout.level(), "xp": Loadout.xp, "max_hp": hero.max_hp, "hp": hero.hp, "mana_max": hero.combat.mana_max,
				"scarce": ManaMomentum.scarce(), "feel": R61Scope.feel(), "story_hit": ManaMomentum.story_hit(), "damage_x": F2Tunables.get_f(CheatsPage.DAMAGE_X, 1.0),
				"god": F2Tunables.get_b(CheatsPage.GOD, false), "weapon": String(hero.combat.weapon), "boss_hp": boss.health.max_hp, "bot": bot_name, "arena": arena_kind}))
		# R61B end
		var bs: String = String(boss.brain_state())
		brain[bs] = int(brain.get(bs, 0)) + 1
		if hero_at != Vector2.INF and start >= 0 and f - start == 5:
			hero.global_position = hero_at
			hero.velocity = Vector2.ZERO
		if force_move != "" and start >= 0 and f - start > 40 and boss.state == &"fight" and boss.fsm != null and boss.fsm.is_in(&"plan") and boss.sel.moves.has(force_move):
			boss.begin_move(StringName(force_move))
			boss.fsm.change_state(&"position")
			force_move = ""
		if force_state != "" and start >= 0 and f - start > 40:
			_force_state_tick(boss, hero)
		if start >= 0 and boss.state == &"fight":
			var cam: Camera2D = r.get(&"cam") as Camera2D
			if cam != null:
				var cc: Vector2 = cam.get_screen_center_position()
				var view: Rect2 = Rect2(cc - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
				var mid: Vector2 = boss.global_position + (Vector2.ZERO if boss.on_wall else Vector2(0.0, -44.0))
				var off: bool = not view.grow(40.0).has_point(mid)
				fight_t += 1
				off_t += 1 if off else 0
				if bs == "break":
					break_t += 1
				if off:
					off_by[bs] = int(off_by.get(bs, 0)) + 1
				far_t += 1 if not view.grow(300.0).has_point(mid) else 0
				if bs == "tell" or bs == "strike":
					act_t += 1
					off_act_t += 1 if off else 0
		if debug and f % 60 == 0:
			print("R46F POS f=%d hero=(%.0f,%.0f) st=%s grap=%s anchor=(%.0f,%.0f) hp=%d boss=(%.0f,%.0f) brain=%s phase=%d reached=%s en=%s relics=%s kit=%s" % [f, hero.global_position.x, hero.global_position.y, String(hero.state), String(hero.grapple.phase), hero.grapple.anchor.x, hero.grapple.anchor.y, hero.hp, boss.global_position.x, boss.global_position.y, bs, boss.phase, str(r.get(&"reached")), str(hero.grapple.enabled()), str(hero.relics), str(Kit.has(&"grapple"))])
		if shots_dir != "" and start >= 0 and (f - start) % every == 0:
			var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())  # the viewport is linear HDR: every still tool converts it (R's note: the frames read near-black without)
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + shots_dir))
			img.save_png(ProjectSettings.globalize_path("res://%s/s%d_f%05d_%s.png" % [shots_dir, seed_v, f - start, bs]))
		if died[0] or hero.hp <= 0:
			result = "lost"
			break
		if boss.state == &"plea" and not force_state in ["plea", "death"]:  # Run 51: a forced plea / death plays on to max_s (lane Q's capture)
			result = "won"
			break
		if force_state in ["plea", "death"] and boss.state in [&"done", &"spare"] and result == "timeout":
			result = "won"
		if start >= 0 and f - start >= max_f:
			break
	var secs: float = float(f - maxi(0, start)) / 60.0
	var mv: Dictionary = {}
	for e: Dictionary in boss.fight_log:
		var id: String = String(e["id"])
		var row: Dictionary = mv.get(id, {"n": 0, "hit_him": 0, "learned_tells": []}) as Dictionary
		row["n"] = int(row["n"]) + 1
		row["hit_him"] = int(row["hit_him"]) + int(e["hits_on_hero"])
		mv[id] = row
	var out: Dictionary = {"result": result, "seconds": snappedf(secs, 0.1), "boss_hp_pct": roundi(100.0 * boss.hp_ratio()), "hero_hp_left": hero.hp, "hero_hp_lost": hits0 - hero.hp,
		"phase": boss.phase, "boss_hits": boss.hits_taken, "boss_dmg": boss.health.max_hp - boss.health.hp, "moves": mv, "stats": boss.stats.duplicate(), "brain": brain, "chains": boss.chains, "events": boss.log_ev.slice(maxi(0, boss.log_ev.size() - 12)),
		"offscreen_pct": snappedf(100.0 * float(off_t) / float(maxi(1, fight_t)), 0.1),
		"offscreen_play_pct": snappedf(100.0 * float(off_t - int(off_by.get("break", 0))) / float(maxi(1, fight_t - break_t)), 0.1), "offscreen_by_state": off_by, "offscreen_act_pct": snappedf(100.0 * float(off_act_t) / float(maxi(1, act_t)), 0.1), "beyond300_pct": snappedf(100.0 * float(far_t) / float(maxi(1, fight_t)), 0.1)}
	if bot != null and bot.has_method(&"report"):
		out["bot"] = bot.call(&"report")
	Events.hero_died.disconnect(on_died)
	Events.hero_hurt.disconnect(on_hurt)
	if bot != null:
		bot.call(&"release_all")
	r.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return out


## Run 49: the id of the den's JUMP TO beat (lane A's entry in data/test/jumps.json whose scene key is "boss49"), "" when it is not there yet.
func _den_beat_id() -> String:
	if not FileAccess.file_exists(JUMPS):
		return ""
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(JUMPS))
	if not d is Dictionary:
		return ""
	for v: Variant in ((d as Dictionary).get("beats", []) as Array):
		var b: Dictionary = v as Dictionary
		if String(b.get("scene", "")) == "boss49":
			return String(b.get("id", ""))
	return ""


## Run 51 lead (RED TEAM 8): put the boss into a state --force cannot reach, once it is in PLAN. Prints "R46F FORCE_STATE <state> at <tick>".
func _force_state_tick(boss: RimefangR46, hero: Hero) -> void:
	if _fs_step == 0:
		if boss.state != &"fight" or boss.fsm == null or not boss.fsm.is_in(&"plan"):
			return
		print("R46F FORCE_STATE %s at %d" % [force_state, boss.tick])
		match force_state:
			"stagger", "ride":
				boss.fsm.change_state(&"open")
			"plea", "death":
				boss.health.hp = maxi(1, int(boss.data().get("plea_hp", 1)))
				boss._end_brain()
				boss._begin_plea()
			"break2", "break3":
				var ph: Array = RimefangR46.r46_data().get("phases", []) as Array
				if force_state == "break3":
					boss.phase = mini(2, maxi(0, ph.size() - 1))  # phase 1 = P1 (begin_break makes it phase + 1): break3 starts from P2
				var from: float = float((ph[boss.phase] as Dictionary).get("from", 0.5)) if boss.phase < ph.size() else 0.5
				boss.health.hp = clampi(int(float(boss.health.max_hp) * from) - 1, 1, boss.health.max_hp)
				boss.fsm.change_state(&"break")
			"entrance":
				boss.entrance_roar()
			_:
				print("R46F FORCE_STATE unknown: " + force_state)
				force_state = ""
				return
		_fs_step = 1
		return
	_fs_step += 1
	if force_state == "ride" and _fs_step == 6 and boss.ring != null and hero != null and hero.grapple != null:
		hero.global_position = boss.ring.global_position + Vector2(0.0, 24.0)
		hero.velocity = Vector2.ZERO
		hero.grapple._latch(boss.ring.global_position.round(), &"ring", boss.ring)
		print("R46F FORCE_STATE ride latched=%s" % boss.hero_on_ring())
	if force_state == "death" and _fs_step == 90 and boss.state == &"plea":
		boss._begin_kill()
		print("R46F FORCE_STATE death: the killing blow at %d" % boss.tick)
	if _fs_step > 100000:
		force_state = ""

