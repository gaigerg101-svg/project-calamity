extends GdUnitTestSuite
## Run 28 lane F: the crunch (F2 FEEL > R28 CRUNCH, game/combat/crunch.gd + game/feedback/crunch_pop.gd; docs/goal28/CRUNCH.md).
##   * ON: light 5, finisher / special 8, kill 10, both sides; a boss's big blow 10; a shot freezes only its target;
##   * the push comes the tick AFTER the freeze, whole pixels (light 10, heavy 24, kill 40, boss 0, heavy weight half);
##   * the squash: the drawing is 1 px down on the contact tick only;
##   * OFF = Run 27 exactly (light 3, a kill = the blow + KillStop.EXTRA_F).

const S1: String = "res://data/attacks/ferrum_slash_1.tres"
const S3: String = "res://data/attacks/ferrum_slash_3.tres"

var _nodes: Array[Node] = []


class Dummy:
	extends Actor
	var w: StringName = &"medium"
	var visual: Node2D = null

	func feedback_weight() -> StringName:
		return w

	func feedback_jitter_target() -> Node2D:
		return visual


func before_test() -> void:
	F2Tunables.persist = false
	Impact.register_f2()
	F2Tunables.set_value(&"imp_new", true)
	F2Tunables.set_value(Crunch.ROW, true)
	F2Tunables.set_value(Crunch.SOUND_ROW, 0.0)
	Crunch.log.clear()
	KillStop.log.clear()


func after_test() -> void:
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	F2Tunables.set_value(Crunch.ROW, true)


func _dummy(w: StringName = &"medium", in_tree: bool = false) -> Dummy:
	var d: Dummy = Dummy.new()
	d.w = w
	d.visual = Node2D.new()
	d.add_child(d.visual)
	_nodes.append(d)
	if in_tree:
		get_tree().root.add_child(d)
	return d


func _hb(a: Actor) -> Hurtbox:
	var hb: Hurtbox = Hurtbox.new()
	hb.actor = a
	_nodes.append(hb)
	return hb


func _info(path: String, held: int = 0) -> HitInfo:
	var d: AttackData = load(path) as AttackData
	var i: HitInfo = HitInfo.from_attack(d, null, 1, Vector2.ZERO, 0, &"hero")
	i.damage = d.damage
	Impact.prepare(i, d, null, float(d.damage), &"", held)
	return i


func test_light_and_finisher_freeze_both_sides() -> void:
	var li: HitInfo = _info(S1)
	assert_int(li.hitstop_f).is_equal(5)
	var v: Dummy = _dummy()
	var hero: Actor = _dummy()
	Impact.land(null, li, _hb(v), hero, true)
	assert_int(v.hitstop_f).is_equal(5)
	assert_int(hero.hitstop_f).is_equal(5)
	var fi: HitInfo = _info(S3)
	assert_int(fi.hitstop_f).is_equal(8)
	print("R28F crunch: light %d, finisher %d" % [li.hitstop_f, fi.hitstop_f])


func test_a_kill_freezes_both_ten() -> void:
	var e: IchorEnemy = IchorEnemy.new()
	e.dead = true
	_nodes.append(e)
	var hero: Actor = _dummy()
	Impact.land(null, _info(S1), _hb(e), hero, true)
	assert_int(e.hitstop_f).is_equal(10)
	assert_int(hero.hitstop_f).is_equal(10)
	assert_int(KillStop.log.size()).is_equal(0)  # the crunch owns the kill; KillStop's +3 is OFF's
	for pr: Dictionary in e.get_property_list():  # an IchorEnemy built outside the tree owns nodes it never parented
		if int(pr["type"]) == TYPE_OBJECT:
			var o: Variant = e.get(String(pr["name"]))
			if typeof(o) == TYPE_OBJECT and is_instance_valid(o) and o is Node and (o as Node).get_parent() == null and o != e:
				(o as Node).free()


func test_a_boss_big_blow_is_ten_and_never_pushed() -> void:
	var b: Dummy = _dummy(&"boss")
	var hero: Actor = _dummy()
	Impact.land(null, _info(S3), _hb(b), hero, true)
	assert_int(b.hitstop_f).is_equal(10)
	assert_int(Crunch.push_px("finisher", b)).is_equal(0)
	assert_int(Crunch.push_px("light", _dummy())).is_equal(10)
	assert_int(Crunch.push_px("finisher", _dummy())).is_equal(24)
	assert_int(Crunch.push_px("kill", _dummy())).is_equal(40)
	assert_int(Crunch.push_px("finisher", _dummy(&"heavy"))).is_equal(12)


func test_a_non_hero_attacker_that_did_not_ask_never_freezes() -> void:
	var li: HitInfo = _info(S1)
	assert_bool(Crunch.hero_freezes(li, _dummy(), false)).is_false()
	assert_bool(Crunch.hero_freezes(li, _dummy(), true)).is_true()


func test_push_starts_after_the_freeze_in_whole_pixels_and_the_squash_lasts_one_tick() -> void:
	var v: Dummy = _dummy(&"medium", true)
	v.global_position = Vector2(100.0, 0.0)
	await get_tree().physics_frame
	v.add_hitstop(5)
	var c: CrunchPop = CrunchPop.start(v, 1, 10, 6, 1)
	assert_object(c).is_not_null()
	assert_float(v.visual.position.y).is_equal(1.0)
	var xs: Array[float] = []
	var ys: Array[float] = []
	var hs: Array[int] = []
	for i: int in 16:  # (physics_frame is emitted before the nodes' own tick: each sample is the state the last tick left)
		await get_tree().physics_frame
		xs.append(v.global_position.x)
		ys.append(v.visual.position.y)
		hs.append(v.hitstop_f)
	print("R28F push xs ", xs, " squash ys ", ys, " hitstop ", hs)
	assert_float(ys[1]).is_equal(0.0)  # the squash is one drawn tick
	for k: int in range(1, 16):
		if xs[k] != 100.0:
			assert_int(hs[k - 1]).is_equal(0)  # it moves only once the freeze is over
	assert_float(xs[0]).is_equal(100.0)
	assert_float(xs[15]).is_equal(110.0)
	for x: float in xs:
		assert_float(x).is_equal(roundf(x))


func test_off_is_run_27() -> void:
	F2Tunables.set_value(Crunch.ROW, false)
	var li: HitInfo = _info(S1)
	assert_int(li.hitstop_f).is_equal(3)
	var e: IchorEnemy = IchorEnemy.new()
	e.dead = true
	_nodes.append(e)
	var hero: Actor = _dummy()
	Impact.land(null, li, _hb(e), hero, true)
	assert_int(e.hitstop_f).is_equal(3 + KillStop.EXTRA_F)
	assert_int(Crunch.log.size()).is_equal(0)
	for pr: Dictionary in e.get_property_list():
		if int(pr["type"]) == TYPE_OBJECT:
			var o: Variant = e.get(String(pr["name"]))
			if typeof(o) == TYPE_OBJECT and is_instance_valid(o) and o is Node and (o as Node).get_parent() == null and o != e:
				(o as Node).free()


## The lead (Run 28): mashing a warded enemy must not cost nothing. A blow the victim blocked or guarded (meta "guarded") or one doing no
## damage gets no crunch: the Run 27 freeze (light 3), no push, no crunch log row.
func test_a_blocked_or_no_damage_blow_gets_no_crunch() -> void:
	for kind: String in ["guarded", "zero"]:
		Crunch.log.clear()
		var li: HitInfo = _info(S1)
		assert_int(li.hitstop_f).is_equal(5)
		if kind == "guarded":
			li.set_meta(&"guarded", true)
		else:
			li.damage = 0
		var v: Dummy = _dummy()
		Impact.land(null, li, _hb(v), _dummy(), true)
		assert_int(v.hitstop_f).override_failure_message("%s: the Run 27 freeze" % kind).is_equal(3)
		assert_int(Crunch.log.size()).override_failure_message("%s: no crunch" % kind).is_equal(0)
		assert_bool(Crunch.skips(li, v)).is_true()
	var hit: HitInfo = _info(S1)
	assert_bool(Crunch.skips(hit, _dummy())).is_false()
