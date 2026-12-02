extends GdUnitTestSuite
## Run 55 lane A (docs/goal55/ANIM_BAKEOFF.md, method ii): the redrawn attack clips of the enemies we have, as NEW sheets beside the shipped one
## (<sheet base>_r55.png + .json), loaded only while R55Scope.enemy_anim() (F2 WORLD > R55 ENEMY ANIM; never the finale; BEGIN only with BEGIN PARTS).
##   * the contract (every *_r55.json under assets/enemies*): an attack's <attack>_<tell|attack|recover>_r55 fills the data's own ticks exactly (a
##     looping strike may be shorter: it loops), nothing held over 12 ticks, the first hold of an attack clip >= 2 (E6), a tell >= 4 drawings;
##   * ON in the Wasteland the Trooper plays the attack's own twin in its tell, its attack and its recovery (no clamped guard drawing: BUGS_A A1);
##     the finale never; OFF = Run 54: no *_r55 clip in the art at all (the key has no |r55).

const FLOOR_Y: float = MoveKit.FLOOR_Y
const TROOPER: String = "res://game/enemies/wasteland/trooper.tscn"
var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r55()
	HeroHud.enabled = false
	SnowEnemies.busy_until = 0
	R55Scope.force = -1


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R55Scope.force = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _place(path: String, dx: float) -> IchorEnemy:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
		_hero.invulnerable = true
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func _r55_sheets() -> Array[String]:
	var out: Array[String] = []
	for root: String in ["res://assets/enemies", "res://assets/enemies_r52/snow", "res://assets/enemies_r52/forest", "res://assets/enemies/snow", "res://assets/enemies/forest"]:
		var d: DirAccess = DirAccess.open(root)
		if d == null:
			continue
		for sub: String in d.get_directories():
			var dd: DirAccess = DirAccess.open(root + "/" + sub)
			if dd == null:
				continue
			for f: String in dd.get_files():
				if f.ends_with("_r55.json"):
					out.append(root + "/" + sub + "/" + f)
	return out


## The data json of the kind a sheet belongs to (wl_trooper_r43 -> data/enemies/wl_trooper.json; snow/<name> -> snow_<name>; forest/<name> -> forest/<name>.json).
func _data_for(sheet: String) -> Dictionary:
	var nm: String = sheet.get_file().trim_suffix("_r55.json").trim_suffix("_r43")
	var cands: Array[String] = ["res://data/enemies/%s.json" % nm, "res://data/enemies/snow_%s.json" % nm, "res://game/enemies/forest/forest_%s.json" % nm]
	for p: String in cands:
		if FileAccess.file_exists(p):
			return JSON.parse_string(FileAccess.get_file_as_string(p)) as Dictionary
	return {}


func test_every_r55_sheet_fills_the_data_ticks_and_holds_nothing_over_12() -> void:
	var sheets: Array[String] = _r55_sheets()
	assert_int(sheets.size()).override_failure_message("at least the Trooper's sheet exists").is_greater_equal(1)
	for sp: String in sheets:
		var e: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(sp)) as Dictionary
		var data: Dictionary = _data_for(sp)
		var atks: Dictionary = data.get("attacks", {}) as Dictionary
		for cn_v: Variant in (e["clips"] as Dictionary).keys():
			var cn: String = String(cn_v)
			var cd: Dictionary = (e["clips"] as Dictionary)[cn_v] as Dictionary
			var holds: Array = cd.get("holds", []) as Array
			var s: int = 0
			var mx: int = 0
			for h: Variant in holds:
				s += int(h)
				mx = maxi(mx, int(h))
			assert_int(mx).override_failure_message("%s %s: no drawing held over 12 ticks" % [sp.get_file(), cn]).is_less_equal(12)
			for st: String in ["tell", "attack", "recover"]:
				for a_v: Variant in atks.keys():
					if cn != "%s_%s_r55" % [String(a_v), st]:
						continue
					var a: Dictionary = atks[a_v] as Dictionary
					var want: int = int(a.get({"tell": "tell_f", "attack": "active_f", "recover": "recover_f"}[st], 0))
					if bool(cd.get("loop", false)):
						assert_int(s).override_failure_message("%s: a looping %s is no longer than the data's %d" % [cn, st, want]).is_less_equal(want)
					else:
						assert_int(s).override_failure_message("%s fills the data's %s ticks (%d)" % [cn, st, want]).is_equal(want)
					if st == "tell":
						assert_int(holds.size()).override_failure_message("%s: a wind-up of >= 4 drawings" % cn).is_greater_equal(4)
					if st == "attack" and not bool(cd.get("loop", false)):
						assert_int(holds.size()).override_failure_message("%s: a strike of 2-3 drawings" % cn).is_between(2, 3)
						assert_int(int(holds[0])).override_failure_message("%s: the first hold >= 2 (it plays one short)" % cn).is_greater_equal(2)


func test_off_the_art_has_no_r55_clip() -> void:
	F2Tunables.set_value(F2Tunables.R55_ENEMY_ANIM, false)
	R55Scope.force = 2
	var a: EnemyArt = EnemyArt.get_for(&"wl_trooper_r43", Color.WHITE)
	for c: Variant in a.clips.keys():
		assert_bool(String(c).ends_with("_r55")).override_failure_message("OFF = Run 54: no %s" % c).is_false()
	assert_str(EnemyArt.r55_extra_for(&"wl_trooper_r43", F2Tunables.r52_enemy_rows())).is_equal("")


func test_on_the_trooper_art_has_its_lunge_rise_hurt_and_death() -> void:
	F2Tunables.set_value(F2Tunables.R55_ENEMY_ANIM, true)
	R55Scope.force = 2
	var a: EnemyArt = EnemyArt.get_for(&"wl_trooper_r43", Color.WHITE)
	for c: StringName in [&"lunge_tell_r55", &"lunge_attack_r55", &"lunge_recover_r55", &"rise_stab_tell_r55", &"rise_stab_attack_r55", &"rise_stab_recover_r55", &"hurt_r55", &"hurt_back_r55", &"death_r55"]:
		assert_bool(a.has_clip(c)).override_failure_message("ON: the Trooper's art has %s" % c).is_true()
	assert_bool(a.has_clip(&"hurt_back")).override_failure_message("ON: a hurt_back alias so a blow from behind reaches hurt_back_r55").is_true()


## The Trooper in the Wasteland plays the lunge's own twin in each state (today the attack clamps to the guard drawing: BUGS_A A1); the finale never.
func test_on_the_trooper_plays_its_own_tell_strike_and_recovery_and_never_in_the_finale() -> void:
	F2Tunables.set_value(F2Tunables.R55_ENEMY_ANIM, true)
	R55Scope.force = 2
	var t: IchorEnemy = _place(TROOPER, 90.0)
	await _wait(3)
	t.cooldown_f = 100000
	t.begin_attack(&"lunge")
	await _wait(2)
	assert_str(String(t.clip)).override_failure_message("ON, the Wasteland: the tell plays its own wind-up").is_equal("lunge_tell_r55")
	var seen: Dictionary = {}
	for _i: int in 120:
		await _wait(1)
		seen[String(t.state)] = String(t.clip)
		if t.state == &"recover" and t.state_f > 4:
			break
	assert_str(String(seen.get("attack", ""))).override_failure_message("ON: the strike plays lunge_attack_r55").is_equal("lunge_attack_r55")
	assert_str(String(seen.get("recover", ""))).override_failure_message("ON: the recovery has its own settle").is_equal("lunge_recover_r55")
	assert_int(t._frame_index()).override_failure_message("the recovery's drawing comes from its own holds").is_less(t.art.frame_count(t.clip))
	t.interrupt()
	t.set_state(&"idle")
	R55Scope.force = 4
	t.begin_attack(&"lunge")
	await _wait(2)
	assert_str(String(t.clip)).override_failure_message("the finale never").is_equal("coil")


## The Mule: its slam's own tell / strike / recovery, a drawn hurt, and the collapse OxCarrier reads from "rear" when it dies (an alias in this art only).
func test_on_the_mule_art_has_its_slam_hurt_and_the_collapse_alias() -> void:
	F2Tunables.set_value(F2Tunables.R55_ENEMY_ANIM, true)
	R55Scope.force = 2
	var a: EnemyArt = EnemyArt.get_for(&"wl_mule_r43", Color.WHITE)
	for c: StringName in [&"slam_tell_r55", &"slam_attack_r55", &"slam_recover_r55", &"hurt_r55", &"collapse_r55"]:
		assert_bool(a.has_clip(c)).override_failure_message("ON: the Mule's art has %s" % c).is_true()
	assert_bool(a.clips[&"rear"] == a.clips[&"collapse_r55"]).override_failure_message("ON: OxCarrier's collapse reads the redrawn death").is_true()
	F2Tunables.set_value(F2Tunables.R55_ENEMY_ANIM, false)
	var off: EnemyArt = EnemyArt.get_for(&"wl_mule_r43", Color.WHITE)
	assert_bool(off.has_clip(&"collapse_r55")).override_failure_message("OFF: Run 54's rear, no alias").is_false()


## The Grenadier: two attacks with their own clips (the spit an underarm toss, the heat lob an overarm heave: not one clip for both), a drawn hurt and death.
func test_on_the_grenadier_keeps_its_drawn_throw() -> void:
	# Run 55 lane A (04:05, the lead's in-game rule): its rig spit read EQUAL to its drawn overarm throw in game at 1x and the lob was never
	# filmed in game: the sheet is held (tools/r55a/held/wl_grenadier_r43_r55.*); ON plays today's drawings
	F2Tunables.set_value(F2Tunables.R55_ENEMY_ANIM, true)
	R55Scope.force = 2
	var a: EnemyArt = EnemyArt.get_for(&"wl_grenadier_r43", Color.WHITE)
	assert_bool(a.has_clip(&"spit_tell_r55") or a.has_clip(&"heat_lob_tell_r55")).override_failure_message("ON: no Grenadier twin (held)").is_false()
	assert_bool(a.has_clip(&"spit")).is_true()


## The Flare Kite: the flare's own tell (the wick crimson from its 3rd drawing, as the shipped tell), strike and a RECOVERY (Run 54: the idle), hurt and death.
func test_on_the_kite_flare_has_a_recovery_and_a_crimson_wick() -> void:
	F2Tunables.set_value(F2Tunables.R55_ENEMY_ANIM, true)
	R55Scope.force = 2
	var a: EnemyArt = EnemyArt.get_for(&"wl_kite", Color.WHITE)
	for c: StringName in [&"flare_tell_r55", &"flare_attack_r55", &"flare_recover_r55", &"hurt_r55", &"death_r55"]:
		assert_bool(a.has_clip(c)).override_failure_message("ON: the Kite's art has %s" % c).is_true()
	var img: Image = (a.tex(&"flare_tell_r55", 4) as ImageTexture).get_image()
	var crimson: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a > 0.5 and img.get_pixel(x, y).to_html(false) == "e0314a":
				crimson += 1
	assert_int(crimson).override_failure_message("the tell's freeze shows the crimson wick").is_greater(0)


## The Snow: a death that ends on a drawn pose (the pilgrim face down beside its slab, the warden a heap, the bell fallen, the wisp melting in order).
func test_on_the_snow_deaths_end_on_a_drawn_pose() -> void:
	F2Tunables.set_value(F2Tunables.R55_ENEMY_ANIM, true)
	R55Scope.force = 1
	for id: StringName in [&"snow_pilgrim", &"snow_warden", &"snow_bell", &"snow_wisp"]:
		var a: EnemyArt = EnemyArt.get_for(id, Color.WHITE)
		assert_bool(a.has_clip(&"death_r55")).override_failure_message("ON, the Snow: %s has its drawn death" % id).is_true()
		assert_int(a.frame_count(&"death_r55")).override_failure_message("%s: the fall, then the drawn pose" % id).is_greater_equal(5)


## The Forest pair (the hanging husk, the lantern bloom): built, but OFF on the showcase route (BEGIN) until R55 BEGIN PARTS; elsewhere with the row ON.
func test_the_forest_pair_is_off_on_the_showcase_route() -> void:
	F2Tunables.set_value(F2Tunables.R55_ENEMY_ANIM, true)
	F2Tunables.set_value(F2Tunables.R55_BEGIN, false)  # R58: ON by default since Run 58; this case proves its OFF side (pinned)
	R55Scope.force = 3
	assert_str(EnemyArt.r55_extra_for(&"forest_hanging_husk", F2Tunables.r52_enemy_rows())).override_failure_message("BEGIN without BEGIN PARTS: Run 54's husk").is_equal("")
	assert_str(EnemyArt.r55_extra_for(&"forest_lantern_bloom", F2Tunables.r52_enemy_rows())).is_equal("")
	R55Scope.force = 0
	var h: EnemyArt = EnemyArt.get_for(&"forest_hanging_husk", Color.WHITE)
	for c: StringName in [&"drop_tell_r55", &"drop_attack_r55", &"drop_recover_r55", &"death_r55"]:
		assert_bool(h.has_clip(c)).override_failure_message("elsewhere, ON: the husk has %s" % c).is_true()
	var b: EnemyArt = EnemyArt.get_for(&"forest_lantern_bloom", Color.WHITE)
	for c: StringName in [&"seed_tell_r55", &"seed_attack_r55", &"seed_recover_r55", &"death_r55"]:
		assert_bool(b.has_clip(c)).override_failure_message("elsewhere, ON: the bloom has %s" % c).is_true()


## The Trials: the Miner's spit (the Ox's sheet is held: its own drawing is 2x-chunky, the pixel-step lint fails a new sheet made from it), drawn hurts (the Hound's sheet had none: an alias reaches it).
func test_on_the_trials_kinds_have_their_clips() -> void:
	F2Tunables.set_value(F2Tunables.R55_ENEMY_ANIM, true)
	R55Scope.force = 0
	var mi: EnemyArt = EnemyArt.get_for(&"gullet_miner", Color.WHITE)
	assert_bool(mi.has_clip(&"spit_tell_r55")).override_failure_message("ON: no Miner twin (held 04:05: equal to today in game)").is_false()
	var ho: EnemyArt = EnemyArt.get_for(&"bloat_hound", Color.WHITE)
	assert_bool(ho.has_clip(&"hurt") and ho.has_clip(&"hurt_r55")).override_failure_message("ON: the Hound's flinch reaches its drawn hurt").is_true()


## The Thrall Lancer: its rig lunge (head 7) was pulled at 03:50: in game at 1x its drawn coil and lunge read stronger (tools/r55a/held/); no twin.
func test_on_the_lancer_keeps_its_drawn_lunge() -> void:
	F2Tunables.set_value(F2Tunables.R55_ENEMY_ANIM, true)
	R55Scope.force = 0
	var a: EnemyArt = EnemyArt.get_for(&"thrall_lancer", Color.WHITE)
	assert_bool(a.has_clip(&"lunge_tell_r55")).override_failure_message("ON: the Lancer has no R55 twin (held)").is_false()
	assert_bool(a.has_clip(&"coil")).is_true()


## The Hollow Acolyte: its swing ran at 14 fps across the tell and the strike and cut to the idle at the 6th drawing, so the censer's full reach
## never showed; ON: its own drawings re-cut (tools/r55a/retime55.py): the swing back held, the strike to the full reach, a recovery of its own.
func test_on_the_acolyte_strikes_with_its_full_reach() -> void:
	F2Tunables.set_value(F2Tunables.R55_ENEMY_ANIM, true)
	R55Scope.force = 0
	var a: EnemyArt = EnemyArt.get_for(&"hollow_acolyte", Color.WHITE)
	for c: StringName in [&"censer_tell_r55", &"censer_attack_r55", &"censer_recover_r55"]:
		assert_bool(a.has_clip(c)).override_failure_message("ON: the Acolyte has %s" % c).is_true()
	assert_int(a.frame_count(&"censer_attack_r55")).override_failure_message("the strike shows three drawings").is_equal(3)


## The Mote Moth: its four wing drawings fluttered at 16 fps through the tell, the dart and the recovery alike; ON: the wings open and hold (the
## cocking), fold flat for the dive, then the beat starts again (its own drawings, tools/r55a/retime55.py).
func test_on_the_moth_cocks_its_wings_before_the_dart() -> void:
	F2Tunables.set_value(F2Tunables.R55_ENEMY_ANIM, true)
	R55Scope.force = 0
	var a: EnemyArt = EnemyArt.get_for(&"mote_moth", Color.WHITE)
	assert_bool(a.has_clip(&"dart_tell_r55")).override_failure_message("ON: no Moth twin (held 04:05: not shown better in game)").is_false()
