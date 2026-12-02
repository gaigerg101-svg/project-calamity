extends GdUnitTestSuite
## Run 45 lane M (GG 22 Nov: "they don't even look like they're attacking"): the redone attacks hold THE BAR as numbers, and the switches work.
##   * THE BAR for every redone attack (data <id>.json r45m.attacks): the tell is >= 4 drawings and >= 30 ticks, the strike 2-3 drawings, the recovery >= 4 drawings, no drawing is held
##     > 12 ticks at the data's own tick counts, neighbouring drawings are never the same picture (a held pose still pulses: >= 0.2 % of their pixels differ), and the silhouette CHANGES between the first wind-up drawing and the strike's last;
##   * the F2 row R45 REAL ATTACKS (ON by default since Run 45, lead 15:25; OFF = Run 44's clips and numbers exactly) and the kind's own "on" flag (false = Run 44 for that kind while the row is ON);
##   * a played attack: the drawn clips follow the states (tell, strike, recovery), and no drawing is on screen for more than 12 ticks.

const REDONE: Array[StringName] = [&"snow_pilgrim", &"snow_warden", &"snow_bell", &"forest_gold_bloom", &"forest_mawroot", &"forest_rot_crow", &"snow_stump", &"snow_wisp", &"snow_ram", &"snow_cub", &"snow_tortoise"]

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	R45mAttacks.register_f2()
	HeroHud.enabled = false
	SnowEnemies.busy_until = 0


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	SnowEnemies.busy_until = 0
	SnowEnemies.reset_overlay_for_test()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _img(art: EnemyArt, clip: StringName, i: int) -> Image:
	return (art.tex(clip, i) as ImageTexture).get_image()


## Percent of the union of opaque pixels (a = silhouette only) or of differing pixels (colour too) between two drawings of cells that share an anchor.
func _diff(a: Image, aa: Vector2i, b: Image, ba: Vector2i, silhouette: bool) -> float:
	var n: int = 0
	var tot: int = 0
	for y: int in range(-maxi(aa.y, ba.y), maxi(a.get_height() - aa.y, b.get_height() - ba.y)):
		for x: int in range(-maxi(aa.x, ba.x), maxi(a.get_width() - aa.x, b.get_width() - ba.x)):
			var ax: int = x + aa.x
			var ay: int = y + aa.y
			var bx: int = x + ba.x
			var by: int = y + ba.y
			var ca: Color = a.get_pixel(ax, ay) if ax >= 0 and ay >= 0 and ax < a.get_width() and ay < a.get_height() else Color(0, 0, 0, 0)
			var cb: Color = b.get_pixel(bx, by) if bx >= 0 and by >= 0 and bx < b.get_width() and by < b.get_height() else Color(0, 0, 0, 0)
			var oa: bool = ca.a > 0.5
			var ob: bool = cb.a > 0.5
			if oa or ob:
				tot += 1
				if (oa != ob) or (not silhouette and ca != cb):
					n += 1
	return 100.0 * float(n) / float(maxi(tot, 1))


func _ticks(art: EnemyArt, clip: StringName, total: int) -> Array[int]:
	var holds: Array = (art.clips[clip] as Dictionary).get("holds", []) as Array
	var sum: int = 0
	for h: Variant in holds:
		sum += maxi(1, int(h))
	var out: Array[int] = []
	if bool((art.clips[clip] as Dictionary).get("raw", false)):  # raw holds are ticks as drawn (a long state loops its tail)
		for h2: Variant in holds:
			out.append(maxi(1, int(h2)))
		return out
	for h: Variant in holds:
		out.append(ceili(float(maxi(1, int(h))) * float(total) / float(sum)))
	return out


func test_every_redone_attack_holds_the_bar() -> void:
	F2Tunables.set_value(F2Tunables.R52_SNOW_ENEMIES, false)  # Run 52 lead: R45's bar reads R45's sheets (the R52 sheets hold the R52 bar: tests/r52_e_*)
	F2Tunables.set_value(F2Tunables.R52_FOREST_ENEMIES, false)
	for id: StringName in REDONE:
		var data: Dictionary = IchorEnemy.load_data(id)
		var r45: Dictionary = data.get("r45m", {}) as Dictionary
		assert_bool(bool(r45.get("on", false))).override_failure_message("%s: data r45m.on" % id).is_true()
		var art: EnemyArt = EnemyArt.get_for(id, Color.WHITE)
		for aid: String in (r45.get("attacks", {}) as Dictionary).keys():
			var base: Dictionary = (data.get("attacks", {}) as Dictionary).get(aid, {}) as Dictionary
			var a: Dictionary = base.duplicate()
			a.merge((r45["attacks"] as Dictionary)[aid] as Dictionary, true)
			var who: String = "%s.%s" % [id, aid]
			var tc: StringName = StringName(String(a["clip_tell"]))
			var sc: StringName = StringName(String(a["clip_attack"]))
			var rc: StringName = StringName(String(a["clip_recover"]))
			for c: StringName in [tc, sc, rc]:
				assert_bool(art.has_clip(c)).override_failure_message("%s: clip %s is in the sheet" % [who, c]).is_true()
			assert_int(art.frame_count(tc)).override_failure_message("%s: the wind-up is >= 4 drawings" % who).is_greater_equal(4)
			assert_int(int(a["tell_f"])).override_failure_message("%s: a first-met tell is >= 30 ticks" % who).is_greater_equal(30)
			assert_int(art.frame_count(sc)).override_failure_message("%s: the strike is 2-3 drawings" % who).is_between(2, 3)
			assert_int(art.frame_count(rc)).override_failure_message("%s: the recovery is >= 4 drawings" % who).is_greater_equal(4)
			for pair: Array in [[tc, int(a["tell_f"])], [sc, int(a["active_f"])], [rc, int(a["recover_f"])]]:
				var ticks: Array[int] = _ticks(art, pair[0] as StringName, pair[1] as int)
				for i: int in ticks.size():
					assert_int(ticks[i]).override_failure_message("%s: drawing %d of %s is held %d ticks (max 12)" % [who, i, pair[0], ticks[i]]).is_less_equal(12)
			for c: StringName in [tc, sc, rc]:
				for i: int in art.frame_count(c) - 1:
					var d: float = _diff(_img(art, c, i), art.anchor_of(c), _img(art, c, i + 1), art.anchor_of(c), false)
					assert_float(d).override_failure_message("%s: %s drawings %d and %d differ by %.1f %% (>= 0.2: no two neighbouring drawings are the same picture)" % [who, c, i, i + 1, d]).is_greater_equal(0.2)
			var sil: float = _diff(_img(art, tc, 0), art.anchor_of(tc), _img(art, sc, art.frame_count(sc) - 1), art.anchor_of(sc), true)
			assert_float(sil).override_failure_message("%s: the silhouette changes between wind-up and strike (%.1f %%, >= 10)" % [who, sil]).is_greater_equal(10.0)


func _place(path: String, dx: float) -> IchorEnemy:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hero.invulnerable = true
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(dx, MoveKit.FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func test_off_is_run_44_exactly_and_the_kind_flag_switches_one_kind() -> void:
	F2Tunables.set_value(R45mAttacks.ROW, false)  # Run 45: the row is ON by default now; this test pins the OFF side
	var off: IchorEnemy = _place("res://game/enemies/snow/frozen_pilgrim.tscn", 40.0)
	assert_bool(off.r45_on).is_false()
	assert_int(int(off.attack_data(&"shove")["tell_f"])).is_equal(30)
	assert_str(String(off.attack_data(&"shove")["clip_tell"])).is_equal("tell")
	off.free()
	_made.clear()
	F2Tunables.set_value(R45mAttacks.ROW, true)
	var on: IchorEnemy = (load("res://game/enemies/snow/frozen_pilgrim.tscn") as PackedScene).instantiate() as IchorEnemy
	on.position = Vector2(40.0, MoveKit.FLOOR_Y)
	_hero.get_parent().add_child(on)
	_made.append(on)
	assert_bool(on.r45_on).is_true()
	assert_int(int(on.attack_data(&"shove")["tell_f"])).is_greater_equal(30)
	assert_str(String(on.attack_data(&"shove")["clip_tell"])).is_equal("shove_tell")
	assert_bool(on.art.has_clip(&"shove_tell")).is_true()
	assert_array(IchorEnemy.load_data(&"snow_pilgrim")["r45m"].keys()).contains(["on"])
	var flagged: Dictionary = IchorEnemy.load_data(&"snow_pilgrim").duplicate(true)
	(flagged["r45m"] as Dictionary)["on"] = false
	assert_bool(R45mAttacks.kind_on(flagged)).override_failure_message("the kind's own flag false = Run 44 for that kind with the row ON").is_false()
	assert_bool(R45mAttacks.kind_on(IchorEnemy.load_data(&"snow_pilgrim"))).is_true()


func _play(e: IchorEnemy, attack: StringName) -> Dictionary:
	e.facing = -1
	SnowEnemies.busy_until = 0
	e.begin_attack(attack)
	var clips: Dictionary = {}
	var held: int = 0
	var worst: int = 0
	var last: Texture2D = null
	var drawn: Dictionary = {}
	var states: Dictionary = {}
	for _i: int in 160:
		await get_tree().physics_frame
		_hero.global_position = Vector2(0.0, MoveKit.FLOOR_Y)
		_hero.velocity = Vector2.ZERO
		if e.state == &"idle":
			break
		clips[e.clip] = true
		states[e.state] = true
		var t: Texture2D = e.body_sprite.texture
		drawn[t] = true
		if t == last:
			held += 1
		else:
			held = 1
			last = t
		worst = maxi(worst, held)
	return {"clips": clips.keys(), "worst_hold": worst, "drawings": drawn.size(), "states": states.keys()}


func test_a_played_shove_walks_through_its_drawn_clips_and_holds_no_drawing_over_12_ticks() -> void:
	F2Tunables.set_value(R45mAttacks.ROW, true)
	var e: IchorEnemy = _place("res://game/enemies/snow/frozen_pilgrim.tscn", 40.0)
	await get_tree().physics_frame
	var r: Dictionary = await _play(e, &"shove")
	assert_array(r["clips"] as Array).contains([&"shove_tell", &"shove_strike", &"shove_recover"])
	assert_int(int(r["worst_hold"])).override_failure_message("a drawing was on screen %d ticks in a row (max 12)" % int(r["worst_hold"])).is_less_equal(12)
	assert_int(int(r["drawings"])).override_failure_message("the attack shows %d different drawings (6 + 3 + 5 = 14)" % int(r["drawings"])).is_greater_equal(12)


func test_off_a_played_shove_uses_the_shipped_clips() -> void:
	F2Tunables.set_value(R45mAttacks.ROW, false)  # Run 45: the row is ON by default now; this test pins the OFF side
	var e: IchorEnemy = _place("res://game/enemies/snow/frozen_pilgrim.tscn", 40.0)
	await get_tree().physics_frame
	var r: Dictionary = await _play(e, &"shove")
	assert_array(r["clips"] as Array).contains([&"tell", &"attack"])
	assert_bool((r["clips"] as Array).has(&"shove_tell")).is_false()
