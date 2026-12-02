extends GdUnitTestSuite
## Run 44 lane E (item 2, docs/goal44/LADDERS.md): the Grenadier's spit was a 22-tick tell, under the 30-tick first-met rule. It is now 32 ticks from the SAME nine drawings:
## data/enemies/wl_grenadier.json "tell_ticks" times drawings 0-4 of the spit clip (the cocked flask 0-2 held 8 ticks each, the swing 3-4 four each: a long wind-up, a snap throw).
## Checks: the spit's and the heat lob's tells are >= 30 ticks in play; during the tell the drawing index only moves forward 0 -> 4 and no drawing is held over 12 ticks; the cocked
## drawings (0-2) fill >= 20 of the tell's ticks; the glob still leaves after the tell.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero = null
var _g: WlGrenadier = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r55()  # Run 55 lead (Build 1, 02:06): this suite proves the older behaviour (its OFF side is a whole system: kept); the R55 rows, ON by default since Build 1, are pinned OFF here; tests/r55_* are their proof
	for r55_id: StringName in [&"r55_attack_sets", &"r55_enemy_anim", &"r55_new_enemies", &"r55_world_art", &"r55_begin"]:
		F2Tunables.set_value(r55_id, false)
	HeroHud.enabled = false
	SnowEnemies.busy_until = 0
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		if is_instance_valid(n):
			n.free()


func after_test() -> void:
	if is_instance_valid(_g):
		_g.free()
	_g = null
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		if is_instance_valid(n):
			n.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func test_the_data_tells_are_30_or_more() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/wl_grenadier.json")) as Dictionary
	for id: String in ["spit", "heat_lob"]:
		var a: Dictionary = (d["attacks"] as Dictionary)[id] as Dictionary
		assert_int(int(a["tell_f"])).override_failure_message("%s tell_f %d < 30" % [id, int(a["tell_f"])]).is_greater_equal(30)
		var tt: Array = a.get("tell_ticks", []) as Array
		var tot: int = 0
		for v: Variant in tt:
			tot += int(v)
		assert_int(tot).override_failure_message("%s tell_ticks sum %d != tell_f %d" % [id, tot, int(a["tell_f"])]).is_equal(int(a["tell_f"]))


func test_the_spit_in_play_holds_the_wind_up_and_throws_after_the_tell() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(60.0, FLOOR_Y), "crisp", false)
	_hero.invulnerable = true
	_g = (load("res://game/enemies/wasteland/grenadier.tscn") as PackedScene).instantiate() as WlGrenadier
	_g.position = Vector2(-120.0, FLOOR_Y)
	_hero.get_parent().add_child(_g)
	var frames: Array[int] = []
	var glob_after: int = -1
	var post: int = 0
	for _i: int in 420:
		await get_tree().physics_frame
		if _g.state == &"tell" and _g.atk_id == &"spit":
			frames.append(_g._frame_index())
		elif not frames.is_empty():
			post += 1
			for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
				if n is AcidGlob:
					glob_after = post
			if glob_after >= 0 or post > 30:
				break
	assert_int(frames.size()).override_failure_message("the spit's tell in play: %d ticks (>= 30)" % frames.size()).is_greater_equal(30)
	var run: int = 0
	var worst: int = 0
	var cocked: int = 0
	for k: int in frames.size():
		if k > 0:
			assert_int(frames[k]).override_failure_message("the drawings go forward: %s" % str(frames)).is_greater_equal(frames[k - 1])
		run = run + 1 if k > 0 and frames[k] == frames[k - 1] else 1
		worst = maxi(worst, run)
		if frames[k] <= 2:
			cocked += 1
	assert_int(worst).override_failure_message("a drawing held %d ticks (> 12): %s" % [worst, str(frames)]).is_less_equal(12)
	assert_int(cocked).override_failure_message("the cocked flask (drawings 0-2) is the wind-up: %d ticks of %s" % [cocked, str(frames)]).is_greater_equal(20)
	assert_int(glob_after).override_failure_message("the glob leaves after the tell").is_greater_equal(0)
