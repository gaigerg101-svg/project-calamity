extends GdUnitTestSuite
## Run 23 lane A, item 2: kills that land (the hero's side) and the blocked read.
##   * the killing blow: Impact.land freezes the victim and (on a melee blow) the hero KillStop.EXTRA_F (2-4) ticks longer than the blow's own
##     freeze, per entity (Actor.add_hitstop), never Engine.time_scale; a blow that does not kill is unchanged; a shot never stops him;
##   * a guarded front (lane C's meta "guarded" on the HitInfo): the hero's hit look is the steel spark, not the weapon's burst; OFF = Run 22.

var _actors: Array[Node] = []


func before_test() -> void:
	HitVariety.force_old_for_test = true  # Run 41 E: this suite pins Run 21-23's hit looks; the lead's Run 41 picks (data/config.json r41e hit_picks) are OFF here and tested in r41_e_hit_picks_test
	F2Tunables.persist = false
	if not F2Tunables.has(HitVariety.R23_BLOCK_ROW):
		HitVariety.register_f2()
	F2Tunables.set_value(HitVariety.R23_BLOCK_ROW, true)
	KillStop.log.clear()
	F2Tunables.set_value(&"r28_crunch", false)  # Run 28 F: this suite pins Run 27's hits (F2 FEEL > R28 CRUNCH OFF); the crunch is tests/r28_f_crunch_test.gd


func after_test() -> void:
	HitVariety.force_old_for_test = false
	for n: Node in _actors:
		if is_instance_valid(n):
			for pr: Dictionary in n.get_property_list():  # an IchorEnemy built outside the tree owns nodes it never parented (sprites, boxes)
				if int(pr["type"]) != TYPE_OBJECT:
					continue
				var v: Variant = n.get(String(pr["name"]))
				if typeof(v) != TYPE_OBJECT or not is_instance_valid(v):
					continue
				var o: Object = v
				if o is Node and o != n and not _actors.has(o) and (o as Node).get_parent() == null:
					(o as Node).free()
			n.free()
	_actors.clear()
	F2Tunables.set_value(HitVariety.R23_BLOCK_ROW, true)
	F2Tunables.set_value(&"r28_crunch", true)


func _enemy(dead: bool) -> Hurtbox:
	var e: IchorEnemy = IchorEnemy.new()
	e.dead = dead
	var hb: Hurtbox = Hurtbox.new()
	hb.actor = e
	_actors.append(e)
	_actors.append(hb)
	return hb


func _hero() -> Actor:
	var a: Actor = Actor.new()
	_actors.append(a)
	return a


func _info(freeze: int) -> HitInfo:
	var i: HitInfo = HitInfo.new()
	i.hitstop_f = freeze
	i.team = &"hero"
	return i


func test_the_killing_blow_freezes_both_sides_longer() -> void:
	var hb: Hurtbox = _enemy(true)
	var hero: Actor = _hero()
	Impact.land(get_tree(), _info(3), hb, hero, true)
	var v: int = (hb.actor as Actor).hitstop_f
	print("R23A kill: blow 3 -> victim %d, hero %d (EXTRA %d)" % [v, hero.hitstop_f, KillStop.EXTRA_F])
	assert_int(KillStop.EXTRA_F).is_between(2, 4)
	assert_int(v).is_equal(3 + KillStop.EXTRA_F)
	assert_int(hero.hitstop_f).is_equal(3 + KillStop.EXTRA_F)
	assert_int(KillStop.log.size()).is_equal(1)


## One swing that kills two enemies (the Gallery probe: hero 7 then 10) freezes him base + EXTRA once, never stacked.
func test_a_double_kill_never_stacks_his_freeze() -> void:
	var hero: Actor = _hero()
	Impact.land(get_tree(), _info(4), _enemy(true), hero, true)
	Impact.land(get_tree(), _info(4), _enemy(true), hero, true)
	Impact.land(get_tree(), _info(4), _enemy(true), hero, true)
	print("R23A triple kill: hero freeze %d" % hero.hitstop_f)
	assert_int(hero.hitstop_f).is_equal(4 + KillStop.EXTRA_F)


func test_a_blow_that_does_not_kill_is_unchanged() -> void:
	var hb: Hurtbox = _enemy(false)
	var hero: Actor = _hero()
	Impact.land(get_tree(), _info(3), hb, hero, true)
	assert_int((hb.actor as Actor).hitstop_f).is_equal(3)
	assert_int(hero.hitstop_f).is_equal(3)
	assert_int(KillStop.log.size()).is_equal(0)


func test_a_shot_that_kills_never_stops_him() -> void:
	var hb: Hurtbox = _enemy(true)
	var hero: Actor = _hero()
	Impact.land(get_tree(), _info(2), hb, null, false)  # Projectile._hero_hit: no attacker freeze
	KillStop.land(_info(2), hb, hero, false)
	assert_int((hb.actor as Actor).hitstop_f).is_greater_equal(2 + KillStop.EXTRA_F)
	assert_int(hero.hitstop_f).is_equal(0)


func test_never_time_scale() -> void:
	var src: String = FileAccess.get_file_as_string("res://game/feedback/kill_stop.gd")
	assert_bool(src.contains("Engine.time_scale =")).is_false()
	assert_float(Engine.time_scale).is_equal(1.0)


func test_a_guarded_front_shows_the_steel_spark() -> void:
	assert_bool(FxSpawner.has_fx(HitVariety.BLOCK_FX)).override_failure_message("the steel spark sheet is not in a catalog").is_true()
	assert_bool(FxSpawner.draws_behind_hero(HitVariety.BLOCK_FX)).is_true()
	var i: HitInfo = _info(3)
	i.set_meta(&"guarded", true)
	assert_str(String(HitVariety.blocked_look(&"hit_impact", i))).is_equal(String(HitVariety.BLOCK_FX))
	assert_str(String(HitVariety.blocked_look(&"hit_impact", _info(3)))).is_equal("hit_impact")  # a clean hit keeps its burst
	F2Tunables.set_value(HitVariety.R23_BLOCK_ROW, false)
	assert_str(String(HitVariety.blocked_look(&"hit_impact", i))).is_equal("hit_impact")  # OFF = Run 22


func test_the_steel_spark_has_no_gold_and_no_crimson() -> void:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/approved/fx/hit_r23a_block_steel/hit_r23a_block_steel.png"))
	var gold: int = 0
	var warm: int = 0
	var lit: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			assert_float(c.a).is_equal(1.0)
			lit += 1
			if c.r > 0.8 and c.g > 0.6 and c.b < 0.4:
				gold += 1
			if c.r > c.b + 0.15 and c.r > c.g + 0.15:
				warm += 1
	print("R23A steel spark: %d lit px, %d gold, %d warm" % [lit, gold, warm])
	assert_int(gold).is_equal(0)
	assert_int(warm).is_equal(0)


func test_the_row_is_registered_on_setup() -> void:
	assert_bool(F2Tunables.has(HitVariety.R23_BLOCK_ROW)).is_true()
	assert_bool(HitVariety.blocked_on()).is_true()


## Seam with lane C: on a full block the enemy no longer adds the crimson crit star while the hero side draws the steel spark.
func test_the_enemy_block_spark_steps_aside() -> void:
	var src: String = FileAccess.get_file_as_string("res://game/enemies/ichor_enemy.gd")
	var at: int = src.find("func _on_blocked")
	assert_int(at).is_greater(0)
	var body: String = src.substr(at, 400)
	assert_bool(body.contains("HitVariety.blocked_on()")).is_true()
