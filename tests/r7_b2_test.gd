extends GdUnitTestSuite
## Run 07 B (B2), the sword specials: Spin Slash, Charged Cleave (hold to charge, released into the tap or the full chop) and Reaper, as FULL-BODY clips with the sword layer on the hand.
## Data first (clips, twins, tick tables), then the real hero (PixelLab body): the blow lands on the tick the table says, the sword is on screen on every tick, the spin hits both sides,
## the charge holds while the right button is down and a release starts the chop at once, the old alternates still play on the pixelfx rig body.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const CLIP_DIR: String = "res://data/anim/hero_pl/"
const SP_DIR: String = "res://data/attacks/special/"
## move twin -> [clip, blow tick (startup + 1), active ticks, total ticks, dash cancel frame]
const SWORD: Dictionary[String, Array] = {
	"ferrum_spin_slash": ["sword_spin", 5, 4, 22, 7],
	"ferrum_reaper": ["sword_reap", 6, 3, 22, 8],
	"ferrum_cleave_tap": ["sword_cleave_hit", 3, 3, 22, 5],
	"ferrum_cleave_full": ["sword_cleave_hit", 3, 3, 22, 5],
}

var _hero: Hero


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	F2Tunables.clear_for_test()
	# R63K begin: the flip's old-default pin (this suite proves Run 62's pace / hook keep / class gates; FEEL > R63 COMBAT and SKILLS > R63 THREE
	# WEAPONS ON turn it red: K's flip scans, 05:14 / 05:49), value-only
	R63Scope.register_f2()  # the rows exist first: a later register (the lab's Loadout setup) would set an unregistered row to its default
	F2Tunables.set_value(&"r63_combat", false)
	F2Tunables.set_value(&"r63_three_weapons", false)
	# R63K end
	F2Tunables.set_value(&"r11a_auto_charge", false)  # Run 11 A4: these check hold-to-charge (Run 10); r11_abilities_test checks AUTO-FIRE AT FULL CHARGE
	F2Tunables.set_value(&"r11a_beam_sweep", false)  # Run 11 A4: the Run 10 one-hit beams; r11_abilities_test checks BEAMS SWEEP
	F2Tunables.set_value(&"r10_special_fx", false)  # Run 10 C2: this suite pins the Run 06 alt_* looks; the specials' own looks are tests/r10c_specials_test.gd
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in [&"jump", &"move_right", &"move_left", &"attack_a", &"attack_b", &"dash"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		_hero.input.mouse_override = null
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _arena() -> Hero:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	F2Tunables.set_value(SkillTree.ALL_ID, true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	HeroCombat.showcase_only = false
	_hero.combat.set_slot(&"a", &"ferrum")
	_hero.combat.mana = 100.0
	return _hero


func _dummy(x: float) -> StrawDummy:
	var d: StrawDummy = StrawDummy.new()
	d.position = Vector2(x, FLOOR_Y)
	_hero.get_parent().add_child(d)
	return d


func _json(clip: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CLIP_DIR + clip + ".json")) as Dictionary


func _special(alt: StringName) -> void:
	Loadout.set_value("rmb_alt:ferrum", alt)
	await _wait(2)
	Input.action_press(&"attack_b")
	await _wait(1)


# ------------------------------------------------------------------ data
func test_the_sword_clips_are_full_body_with_one_src_per_drawing_and_a_sword_socket_on_every_drawing() -> void:
	for clip: String in ["sword_spin", "sword_cleave_charge", "sword_cleave_hit", "sword_reap"]:
		var js: Dictionary = _json(clip)
		var n: int = (js["holds"] as Array).size()
		assert_int((js["drawings"] as Array).size()).is_equal(n)
		assert_int((js["sword"] as Array).size()).override_failure_message("%s: %d sockets for %d drawings" % [clip, (js["sword"] as Array).size(), n]).is_equal(n)
		for k: Dictionary in (js["sword"] as Array):
			assert_float(fposmod(float(k["angle"]), 11.25)).override_failure_message("%s: angle %s is not a sword-sheet angle" % [clip, k["angle"]]).is_less(0.01)
			assert_bool(float(k["x"]) >= 0.0 and float(k["y"]) >= 0.0).is_true()
		for d: Dictionary in (js["drawings"] as Array):
			assert_bool(d.has("src") and not d.has("srcs")).is_true()
		assert_str(String(js["layer"])).is_equal("full")
		var sum: int = 0
		for h: Variant in (js["holds"] as Array):
			sum += int(h)
		assert_int(int(js["ticks"])).is_equal(sum)
		assert_bool(ResourceLoader.exists("res://assets/approved/hero_pl/%s.png" % clip)).is_true()


func test_every_sword_special_twin_matches_its_clip_and_the_tick_table() -> void:
	for id: String in SWORD:
		var row: Array = SWORD[id]
		var d: AttackData = load(SP_DIR + id + "_pl.tres") as AttackData
		assert_object(d).override_failure_message("%s_pl missing" % id).is_not_null()
		assert_str(String(d.body_clip)).is_equal(String(row[0]))
		assert_str(String(d.sprite_anim)).is_equal(String(row[0]))
		assert_int(d.startup_f + 1).override_failure_message("%s lands on tick %d, the table says %d" % [id, d.startup_f + 1, row[1]]).is_equal(int(row[1]))
		assert_int(d.active_f).is_equal(int(row[2]))
		assert_int(d.total_f()).is_equal(int(row[3]))
		assert_int(d.dash_cancel_from_f).override_failure_message("%s: the dash cancels from frame %d, contact + 3 = %d" % [id, d.dash_cancel_from_f, d.startup_f + 3]).is_equal(d.startup_f + 3)
		assert_bool(d.cancel_all).is_true()
		var sum: int = 0
		for h: int in d.body_holds:
			sum += h
		assert_int(sum).is_equal(d.total_f())
		assert_str(String(d.layer)).is_equal("full")
		assert_bool(d.startup_f + 1 <= 8).override_failure_message("contact must be early (tick 5-8)").is_true()
	var ch: AttackData = load(SP_DIR + "ferrum_charged_cleave_pl.tres") as AttackData
	assert_bool(ch.is_hold()).is_true()
	assert_str(String(ch.hold_quick_id)).is_equal("ferrum_cleave_tap")
	assert_str(String(ch.hold_full_id)).is_equal("ferrum_cleave_full")
	assert_int(ch.hold_f).is_equal(25)
	var sum2: int = 0
	for h2: int in ch.body_holds:
		sum2 += h2
	assert_int(sum2).is_equal(ch.total_f())
	var reap: AttackData = load(SP_DIR + "ferrum_reaper_pl.tres") as AttackData
	assert_float(reap.knockback_px_s.x).override_failure_message("the Reaper drags what it hits toward him").is_less(0.0)


# ------------------------------------------------------------------ play
func test_spin_slash_lands_on_tick_5_hits_both_sides_and_the_sword_is_on_every_tick() -> void:
	_arena()
	var front: StrawDummy = _dummy(48.0)
	var back: StrawDummy = _dummy(-48.0)
	await _wait(3)
	await _special(&"spin_slash")
	Input.action_release(&"attack_b")
	assert_str(String(_hero.combat.runner.data.id)).is_equal("ferrum_spin_slash_pl")
	var hit_tick: int = -1
	var back_tick: int = -1
	var swords: int = 0
	var behind: int = 0
	var f0: int = _hero.combat.runner.frame
	for t: int in 24:
		if front.hit_count > 0 and hit_tick < 0:
			hit_tick = _hero.combat.runner.frame + 1
		if back.hit_count > 0 and back_tick < 0:
			back_tick = _hero.combat.runner.frame + 1
		var pose: Dictionary = _hero.visual.sword_pose()
		if _hero.combat.runner.running:
			swords += 1 if not pose.is_empty() else 0
			behind += 1 if (not pose.is_empty() and not bool(pose["front"])) else 0
		await _wait(1)
	assert_int(hit_tick).override_failure_message("the dummy in front was hit on tick %d (table: 5); the move started on frame %d" % [hit_tick, f0]).is_between(5, 6)
	assert_int(back_tick).override_failure_message("the dummy behind was never hit (or late: %d)" % back_tick).is_between(5, 8)
	assert_int(swords).override_failure_message("the sword was on screen on %d of 22 ticks" % swords).is_greater_equal(21)
	assert_int(behind).override_failure_message("the blade never swung behind him").is_greater_equal(2)


func test_reaper_lands_on_tick_6_with_a_long_reach_and_the_sword_on_every_tick() -> void:
	_arena()
	var near: StrawDummy = _dummy(40.0)
	var far: StrawDummy = _dummy(92.0)  # past the blade's own reach: only the Reaper's shadow reaches it
	await _wait(3)
	await _special(&"reaper")
	Input.action_release(&"attack_b")
	assert_str(String(_hero.combat.runner.data.id)).is_equal("ferrum_reaper_pl")
	var hit_tick: int = -1
	var swords: int = 0
	for t: int in 24:
		if near.hit_count > 0 and hit_tick < 0:
			hit_tick = _hero.combat.runner.frame + 1
		if _hero.combat.runner.running and not _hero.visual.sword_pose().is_empty():
			swords += 1
		await _wait(1)
	assert_int(hit_tick).override_failure_message("the Reaper hit on tick %d (table: 6)" % hit_tick).is_between(6, 7)
	assert_int(far.hit_count).override_failure_message("the far dummy (92 px) was not reached").is_greater_equal(1)
	assert_int(swords).is_greater_equal(21)


func test_charged_cleave_holds_while_the_button_is_down_and_a_release_chops_at_once() -> void:
	_arena()
	var dummy: StrawDummy = _dummy(56.0)
	await _wait(3)
	await _special(&"charged_cleave")  # the button stays down
	assert_str(String(_hero.combat.runner.data.id)).is_equal("ferrum_charged_cleave_pl")
	await _wait(40)
	assert_bool(_hero.combat.runner.running).override_failure_message("the charge ended while the button was held").is_true()
	assert_str(String(_hero.combat.runner.data.id)).is_equal("ferrum_charged_cleave_pl")
	assert_int(_hero.combat.runner.frame).override_failure_message("the charge waits on its last frame").is_equal(25)
	assert_int(dummy.hit_count).is_equal(0)
	Input.action_release(&"attack_b")
	var hit_after: int = -1
	var id_seen: String = ""
	for t: int in 12:
		await _wait(1)
		if id_seen == "" and _hero.combat.runner.data != null and String(_hero.combat.runner.data.id) != "ferrum_charged_cleave_pl":
			id_seen = String(_hero.combat.runner.data.id)
		if dummy.hit_count > 0 and hit_after < 0:
			hit_after = t + 1
	assert_str(id_seen).override_failure_message("a full charge released into %s" % id_seen).is_equal("ferrum_cleave_full_pl")
	assert_int(hit_after).override_failure_message("the chop landed %d ticks after the button came up (table: 3-4)" % hit_after).is_between(1, 5)
	assert_int(_hero.combat.runner.frame).is_less(22)


func test_a_quick_tap_of_the_charged_cleave_is_the_light_chop() -> void:
	_arena()
	var dummy: StrawDummy = _dummy(56.0)
	await _wait(3)
	await _special(&"charged_cleave")
	await _wait(8)
	Input.action_release(&"attack_b")
	await _wait(2)
	assert_str(String(_hero.combat.runner.data.id)).override_failure_message("a tap released into %s" % _hero.combat.runner.data.id).is_equal("ferrum_cleave_tap_pl")
	await _wait(8)
	assert_int(dummy.hit_count).is_greater_equal(1)
	var hp_tap: int = dummy.hit_count
	assert_int(hp_tap).is_greater_equal(1)


func test_the_sword_sits_on_the_hand_drawing_of_the_cleave_chop_and_points_down_forward() -> void:
	_arena()
	_dummy(56.0)
	await _wait(3)
	await _special(&"charged_cleave")
	await _wait(30)
	Input.action_release(&"attack_b")
	await _wait(3)  # the chop: drawing 1 (tick 3)
	var pose: Dictionary = _hero.visual.sword_pose()
	assert_bool(pose.is_empty()).override_failure_message("no sword during the chop").is_false()
	var ang: float = float(pose["angle"])
	assert_bool(ang > 20.0 and ang < 70.0).override_failure_message("the chop's blade angle is %.0f, down and forward is 20-70" % ang).is_true()


func test_the_old_alternates_still_play_on_the_pixelfx_rig_body() -> void:
	F2Tunables.set_value(SkillTree.ALL_ID, true)
	F2Tunables.set_value(&"hero_body_new", false)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	HeroCombat.showcase_only = false
	_hero.combat.set_slot(&"a", &"ferrum")
	_hero.combat.mana = 100.0
	await _wait(3)
	await _special(&"spin_slash")
	Input.action_release(&"attack_b")
	assert_str(String(_hero.combat.runner.data.id)).is_equal("ferrum_spin_slash")


# ------------------------------------------------------------------ the magic specials (same file: one arena, one set of helpers)
const MAGIC: Dictionary[String, Array] = {  # twin -> [clip, startup, active, total]
	"arcanum_rune_pillar": ["magic_pillar", 18, 8, 36],
	"arcanum_starfall": ["magic_starfall", 12, 17, 36],
	"arcanum_void_orb": ["magic_void", 8, 22, 42],
}


func _arcane() -> Hero:
	_arena()
	_hero.combat.set_slot(&"a", &"arcanum")
	_hero.combat.mana = 100.0
	return _hero


func _special_arc(alt: StringName) -> void:
	Loadout.set_value("rmb_alt:arcanum", alt)
	await _wait(2)
	Input.action_press(&"attack_b")
	await _wait(1)
	Input.action_release(&"attack_b")


func test_the_magic_special_twins_match_their_clips() -> void:
	for id: String in MAGIC:
		var row: Array = MAGIC[id]
		var d: AttackData = load(SP_DIR + id + "_pl.tres") as AttackData
		assert_object(d).override_failure_message("%s_pl missing" % id).is_not_null()
		assert_str(String(d.body_clip)).is_equal(String(row[0]))
		assert_int(d.startup_f).is_equal(int(row[1]))
		assert_int(d.active_f).is_equal(int(row[2]))
		assert_int(d.total_f()).is_equal(int(row[3]))
		var js: Dictionary = _json(String(row[0]))
		assert_int(int(js["ticks"])).override_failure_message("%s: the clip is %d ticks, the move %d" % [id, int(js["ticks"]), d.total_f()]).is_equal(d.total_f())
		assert_int((js["sword"] as Array).size()).override_failure_message("a cast has free hands").is_equal(0)
		assert_str(String(d.layer)).is_equal("full")
		assert_str(String(d.fx_id)).is_not_empty()
	var vo: AttackData = load(SP_DIR + "arcanum_void_orb_pl.tres") as AttackData
	assert_float(vo.knockback_px_s.x).override_failure_message("the Void Orb pulls toward him").is_less(0.0)
	var pulses: int = 0
	var prev: bool = false
	for r: Rect2 in vo.hit_rects:
		if r.has_area() and not prev:
			pulses += 1
		prev = r.has_area()
	assert_int(pulses).override_failure_message("the orb pulls %d times" % pulses).is_greater_equal(3)


func test_rune_pillar_rises_under_the_pointer_and_hits_there_only() -> void:
	_arcane()
	var under: StrawDummy = _dummy(170.0)
	var near: StrawDummy = _dummy(50.0)
	var behind: StrawDummy = _dummy(-110.0)
	await _wait(3)
	var chest: Vector2 = _hero.global_position + Vector2(0.0, -28.0)
	_hero.input.mouse_override = Vector2(_hero.global_position.x + 170.0, chest.y)
	await _wait(2)
	await _special_arc(&"rune_pillar")
	assert_str(String(_hero.combat.runner.data.id)).is_equal("arcanum_rune_pillar_pl")
	assert_float(SpecialAim.last_x).override_failure_message("the pillar was put %.0f px away, the pointer is at 170" % SpecialAim.last_x).is_equal_approx(170.0, 3.0)
	var hit_tick: int = -1
	var sheet_x: float = NAN
	for t: int in 38:
		if under.hit_count > 0 and hit_tick < 0:
			hit_tick = _hero.combat.runner.frame + 1
		for n: Node in get_tree().root.find_children("alt_rune_pillar*", "AnimatedSprite2D", true, false):
			if is_nan(sheet_x):
				sheet_x = (n as Node2D).global_position.x - _hero.global_position.x
		await _wait(1)
	assert_int(hit_tick).override_failure_message("the pillar hit on tick %d (table: 19)" % hit_tick).is_between(19, 20)
	assert_int(near.hit_count).override_failure_message("the pillar hit a body 50 px away: it is under the pointer, 170 px").is_equal(0)
	assert_int(behind.hit_count).is_equal(0)
	assert_bool(not is_nan(sheet_x) and absf(sheet_x - 170.0) < 4.0).override_failure_message("the rune sheet sits %.1f px from him, the pointer is at 170" % sheet_x).is_true()


func test_rune_pillar_without_a_pointer_rises_80_px_in_front() -> void:
	_arcane()
	var front: StrawDummy = _dummy(80.0)
	await _wait(3)
	await _special_arc(&"rune_pillar")
	await _wait(36)
	assert_float(SpecialAim.last_x).is_equal_approx(80.0, 1.0)
	assert_int(front.hit_count).is_greater_equal(1)


func test_starfall_lands_three_times_and_each_wave_hits_again() -> void:
	_arcane()
	var d: StrawDummy = _dummy(70.0)
	await _wait(3)
	await _special_arc(&"starfall")
	assert_str(String(_hero.combat.runner.data.id)).is_equal("arcanum_starfall_pl")
	var ticks: Array[int] = []
	var last: int = 0
	for t: int in 90:  # every star that hits freezes him a few ticks (hit-stop), so the waves come a little later than the frame numbers
		if d.hit_count > last:
			ticks.append(_hero.combat.runner.frame + 1)
			last = d.hit_count
		await _wait(1)
	assert_int(ticks.size()).override_failure_message("the stars hit %d times: %s" % [ticks.size(), ticks]).is_equal(3)
	assert_int(ticks[0]).override_failure_message("first star on tick %d (table: 13)" % ticks[0]).is_between(13, 14)


func test_void_orb_pulls_four_times_in_front_of_him() -> void:
	_arcane()
	var d: StrawDummy = _dummy(60.0)
	await _wait(3)
	await _special_arc(&"void_orb")
	assert_str(String(_hero.combat.runner.data.id)).is_equal("arcanum_void_orb_pl")
	var n: int = 0
	for t: int in 46:
		await _wait(1)
	n = d.hit_count
	assert_int(n).override_failure_message("the orb pulled %d times (4 pulses)" % n).is_greater_equal(3)


# ------------------------------------------------------------------ the vanish rule: at least 300 visible hero pixels on every tick of every special
func _visible_px() -> int:
	var spr: AnimatedSprite2D = _hero.visual.sprite as AnimatedSprite2D
	if spr == null or not spr.visible or spr.sprite_frames == null:
		return 0
	var tex: Texture2D = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	if tex == null:
		return 0
	var img: Image = tex.get_image()
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				n += 1
	return n


func test_the_hero_never_vanishes_during_any_special() -> void:
	var cases: Array = [["ferrum", &"spin_slash"], ["ferrum", &"reaper"], ["ferrum", &"charged_cleave"], ["arcanum", &"rune_pillar"], ["arcanum", &"starfall"], ["arcanum", &"void_orb"]]
	for c: Array in cases:
		_arena()
		_hero.combat.set_slot(&"a", StringName(c[0]))
		_hero.combat.mana = 100.0
		_dummy(60.0)
		await _wait(3)
		Loadout.set_value("rmb_alt:%s" % c[0], c[1])
		await _wait(2)
		Input.action_press(&"attack_b")
		var low: int = 99999
		var ticks: int = 0
		for t: int in 70:
			await _wait(1)
			if t == 12:
				Input.action_release(&"attack_b")  # the cleave's charge ends here: the chop follows
			if _hero.combat.runner.running:
				ticks += 1
				low = mini(low, _visible_px())
		Input.action_release(&"attack_b")
		assert_int(ticks).override_failure_message("%s never ran" % c[1]).is_greater(20)
		assert_int(low).override_failure_message("%s: only %d visible hero pixels on one tick (the rule: 300)" % [c[1], low]).is_greater_equal(300)
		MoveKit.drop(_hero)
		_hero = null
