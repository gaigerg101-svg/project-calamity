extends GdUnitTestSuite
## Run 05 lane A, session 2 (the PixelLab body): jump rise / apex / fall / land, sword hits 2 and 3, the sounds and footsteps on the drawn frames.
##  - every clip strip is clean pixel art inside the master palette, and its JSON holds add up
##  - ferrum_slash_2_pl and ferrum_slash_3_pl are twins of their base moves (frame plan from the holds, arc ids and sound ids of lane B on the smear and
##    contact frames, hit 3 keeps the thorns finisher)
##  - the jump shows jump_rise first, the apex drawing, jump_fall, then jump_land after the landing; cloth_jump and cloth_land are called on the events;
##    Events.hero_footstep fires on the run's contact drawings and on landing
##  - a held attack button plays hit 1, hit 2 and hit 3 in that order, each with its own clip

const FLOOR_Y: float = MoveKit.FLOOR_Y
const CLIPS: Array[String] = ["idle", "run", "sword_hit1", "sword_hit2", "sword_hit3", "jump_rise", "jump_fall", "jump_land", "dash", "hurt", "death"]

var _hero: Hero
var _steps: Array[Dictionary] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	_steps.clear()


func after_test() -> void:
	for a: StringName in [&"jump", &"move_right", &"move_left", &"attack_a"]:
		Input.action_release(a)
	if Events.hero_footstep.is_connected(_on_step):
		Events.hero_footstep.disconnect(_on_step)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _on_step(pos: Vector2, foot: int, kind: StringName) -> void:
	_steps.append({"pos": pos, "foot": foot, "kind": String(kind)})


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _new_body() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 30.0), "crisp")
	_hero.combat.set_slot(&"a", &"ferrum")
	Events.hero_footstep.connect(_on_step)


func _pl() -> HeroPLVisual:
	return _hero.visual as HeroPLVisual


func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary


func _master() -> Dictionary:
	var out: Dictionary = {}
	for m: Variant in ((_json("res://art/palette.json"))["master"] as Array):
		out[Color((m as Dictionary)["hex"] as String).to_html(false)] = true
	return out


func test_every_clip_strip_is_clean_pixel_art_inside_the_master_palette() -> void:
	var master: Dictionary = _master()
	for clip: String in CLIPS:
		var info: Dictionary = _json("res://data/anim/hero_pl/%s.json" % clip)
		var cell: Array = info["cell"]
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/approved/hero_pl/%s.png" % clip))
		assert_object(img).override_failure_message("%s.png did not load" % clip).is_not_null()
		var n: int = (info["holds"] as Array).size()
		assert_int(img.get_width()).is_equal(int(cell[0]) * n)
		assert_int(img.get_height()).is_equal(int(cell[1]))
		var bad: int = 0
		var off: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.0 and c.a < 1.0:
					bad += 1
				if c.a >= 1.0 and not master.has(c.to_html(false)):
					off += 1
		assert_int(bad).override_failure_message("%s: partial alpha pixels" % clip).is_equal(0)
		assert_int(off).override_failure_message("%s: pixels outside the master palette" % clip).is_equal(0)


func _twin_checks(twin_path: String, base_path: String, clip: String, arc: String, whoosh: String, hit: String) -> void:
	var twin: AttackData = load(twin_path) as AttackData
	var base: AttackData = load(base_path) as AttackData
	assert_object(twin).is_not_null()
	assert_str(String(twin.id)).is_equal(String(base.id) + "_pl")
	assert_str(String(twin.next_id)).is_equal(String(base.next_id))
	assert_str(String(twin.body_clip)).is_equal(clip)
	assert_str(String(twin.sprite_anim)).is_equal(clip)
	var info: Dictionary = _json("res://data/anim/hero_pl/%s.json" % clip)
	var holds: Array = info["holds"] as Array
	assert_int(twin.body_holds.size()).is_equal(holds.size())
	for i: int in holds.size():
		assert_int(twin.body_holds[i]).is_equal(int(holds[i]))
	var sum: int = 0
	for h: int in twin.body_holds:
		sum += h
	assert_int(sum).is_equal(twin.startup_f + twin.active_f + twin.recovery_f)
	assert_int(twin.drawing_map.size()).is_equal(sum)
	assert_int(twin.hit_rects.size()).is_equal(twin.active_f)
	assert_str(String(twin.arc_fx)).is_equal(arc)
	assert_int(twin.events.size()).is_equal(2)
	var w: Dictionary = twin.events[0]
	var hh: Dictionary = twin.events[1]
	assert_int(int(w["frame"])).is_equal(twin.arc_f)
	assert_str(String(w["sound"])).is_equal(whoosh)
	assert_float(float(w["db"])).is_equal(-8.0)
	assert_int(int(hh["frame"])).is_equal(twin.startup_f)
	assert_str(String(hh["sound"])).is_equal(hit)
	assert_int(twin.arc_f).is_less(twin.startup_f)
	if clip != "sword_hit3":  # Run 07 A: the PixelLab hit 3 has no thorns finisher (GG, 9 Nov); the rig's hit 3 keeps its own
		assert_str(String(twin.finisher_fx)).is_equal(String(base.finisher_fx))
	assert_int(twin.damage).is_equal(base.damage)
	assert_int(twin.hitstop_tier).is_equal(base.hitstop_tier)


func test_twin_2_is_the_rising_cut_with_lane_b_arc_and_sound_ids() -> void:
	_twin_checks("res://data/attacks/ferrum_slash_2_pl.tres", "res://data/attacks/ferrum_slash_2.tres", "sword_hit2", "arc_r7_sword_hit2", "whoosh_ferrum_slash_2", "hit_ferrum_slash_2")


func test_twin_3_is_the_heavy_steel_hit_without_the_thorns() -> void:  # Run 07 A (GG, 9 Nov: stop the final melee attack)
	_twin_checks("res://data/attacks/ferrum_slash_3_pl.tres", "res://data/attacks/ferrum_slash_3.tres", "sword_hit3", "arc_r7_sword_hit3", "whoosh_ferrum_slash_3", "hit_ferrum_slash_3")
	var twin: AttackData = load("res://data/attacks/ferrum_slash_3_pl.tres") as AttackData
	assert_str(String(twin.finisher_fx)).is_empty()
	assert_bool(twin.crit).is_true()


func test_a_jump_shows_rise_apex_fall_then_the_landing_and_the_cloth_sounds() -> void:
	_new_body()
	await _wait(40)
	SoundCues.id_log.clear()
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	var seen: Array[String] = []
	for i: int in 90:
		await _wait(1)
		var a: String = String(_pl().debug_state()["anim"])
		if seen.is_empty() or seen[seen.size() - 1] != a:
			seen.append(a)
	assert_bool(seen.has("jump_rise")).override_failure_message("the jump showed %s" % str(seen)).is_true()
	assert_bool(seen.has("jump_fall")).override_failure_message("no fall in %s" % str(seen)).is_true()
	assert_bool(seen.has("jump_land")).override_failure_message("no landing in %s" % str(seen)).is_true()
	assert_bool(seen.find("jump_rise") < seen.find("jump_fall")).is_true()
	assert_bool(seen.find("jump_fall") < seen.find("jump_land")).is_true()
	var ids: Array[String] = []
	for e: Dictionary in SoundCues.id_log:
		ids.append(String(e["id"]))
	assert_bool(ids.has("cloth_jump")).override_failure_message("sounds called: %s" % str(ids)).is_true()
	assert_bool(ids.has("cloth_land")).override_failure_message("sounds called: %s" % str(ids)).is_true()
	var land_steps: int = 0
	for s: Dictionary in _steps:
		if s["kind"] == "land":
			land_steps += 1
	assert_int(land_steps).is_greater_equal(1)


func test_the_run_fires_footsteps_on_its_contact_drawings_one_boot_after_the_other() -> void:
	_new_body()
	await _wait(40)
	_steps.clear()
	Input.action_press(&"move_right")
	await _wait(60)
	var run_steps: Array[Dictionary] = []
	for s: Dictionary in _steps:
		if s["kind"] == "run":
			run_steps.append(s)
	assert_int(run_steps.size()).override_failure_message("run footsteps: %d" % run_steps.size()).is_greater_equal(4)
	for i: int in range(1, run_steps.size()):
		assert_int(int(run_steps[i]["foot"])).override_failure_message("the same boot twice in a row at step %d" % i).is_not_equal(int(run_steps[i - 1]["foot"]))


func test_a_held_attack_plays_hit_1_then_hit_2_then_hit_3_each_with_its_own_clip() -> void:
	_new_body()
	await _wait(40)
	var order: Array[String] = []
	Input.action_press(&"attack_a")
	for i: int in 150:
		await _wait(1)
		var a: String = String(_pl().debug_state()["anim"])
		if a.begins_with("sword_hit") and (order.is_empty() or order[order.size() - 1] != a):
			order.append(a)
	Input.action_release(&"attack_a")
	assert_bool(order.size() >= 3).override_failure_message("the held button played %s" % str(order)).is_true()
	assert_array(order.slice(0, 3)).is_equal(["sword_hit1", "sword_hit2", "sword_hit3"])


func test_death_shows_the_death_clip_until_the_respawn() -> void:
	_new_body()
	await _wait(40)
	Events.hero_died.emit(_hero.global_position)
	await _wait(4)
	assert_str(String(_pl().debug_state()["anim"])).is_equal("death")
	await _wait(40)
	assert_str(String(_pl().debug_state()["anim"])).is_equal("death")
	assert_int(int(_pl().debug_state()["frame"])).is_equal(6)  # the last drawing, lying, holds
	Events.hero_respawned.emit(_hero.global_position)
	await _wait(3)
	assert_str(String(_pl().debug_state()["anim"])).is_not_equal("death")
