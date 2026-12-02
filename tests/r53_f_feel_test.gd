extends GdUnitTestSuite
## Run 53 lane F (ANSWERS 2, FLOW_AUDIT F-04): WORLD > R53 FLOW in the Snow scope (final table after the S2 balance, 02:20: live enemies Run 52, kills by weight 48 / 40 / 32). Was: the push by the victim's weight (light 14 / 36 / 48, medium
## 10 / 24 / 40 = Run 52, heavy 5 / 12 / 32: Run 52 halved heavy to 5 / 12 / 20; the light and heavy blows keep Run 52 for the S2 balance, the kill flies 32), the victim's freeze raised on weighty blows (medium blow on a
## medium or heavy enemy 6, a heavy blow on a heavy enemy 10; a light blow never changes), a boss never pushed. Row OFF or outside the Snow
## scope: Run 52 exactly (Crunch.push_px, the freeze f passed in).

const S1: String = "res://data/attacks/ferrum_slash_1.tres"
const S3: String = "res://data/attacks/ferrum_slash_3.tres"

var _nodes: Array[Node] = []
var _force0: int = -1


class Dummy:
	extends Actor
	var w: StringName = &"medium"

	func feedback_weight() -> StringName:
		return w


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r53()
	Impact.register_f2()
	F2Tunables.set_value(Crunch.ROW, true)
	_force0 = R53Scope.force
	R53Scope.force = 1  # the Snow
	R53Feel.log.clear()


func after_test() -> void:
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	R53Scope.force = _force0
	R53Feel.log.clear()
	F2Tunables.end_test()


func _dummy(w: StringName) -> Dummy:
	var d: Dummy = Dummy.new()
	d.w = w
	_nodes.append(d)
	return d


func _info(path: String, tier: StringName) -> HitInfo:
	var d: AttackData = load(path) as AttackData
	var h: HitInfo = HitInfo.from_attack(d, null, 1, Vector2.ZERO, 5, &"hero")
	h.tier = tier
	return h


func test_push_by_weight_on() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	# a live enemy keeps Run 52's push (the S2 balance, 02:20); a kill flies by weight
	assert_int(Crunch.push_px("light", _dummy(&"light"))).is_equal(10)
	assert_int(Crunch.push_px("finisher", _dummy(&"light"))).is_equal(24)
	assert_int(Crunch.push_px("kill", _dummy(&"light"))).is_equal(48)
	assert_int(Crunch.push_px("light", _dummy(&"medium"))).is_equal(10)
	assert_int(Crunch.push_px("finisher", _dummy(&"medium"))).is_equal(24)
	assert_int(Crunch.push_px("kill", _dummy(&"medium"))).is_equal(40)
	assert_int(Crunch.push_px("light", _dummy(&"heavy"))).is_equal(5)
	assert_int(Crunch.push_px("finisher", _dummy(&"heavy"))).is_equal(12)
	assert_int(Crunch.push_px("kill", _dummy(&"heavy"))).is_equal(32)
	assert_int(Crunch.push_px("finisher", _dummy(&"boss"))).is_equal(0)


func test_push_is_run_52_off_or_outside_the_snow() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, false)
	assert_int(Crunch.push_px("kill", _dummy(&"heavy"))).is_equal(20)
	assert_int(Crunch.push_px("kill", _dummy(&"light"))).is_equal(40)
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	R53Scope.force = 0
	assert_int(Crunch.push_px("kill", _dummy(&"heavy"))).is_equal(20)
	F2Tunables.set_value(F2Tunables.R53_FLOW_BEGIN, false)  # R58: ON by default since Run 58; this case proves its OFF side (pinned)
	R53Scope.force = 2  # the BEGIN route: R53 FLOW BEGIN is OFF
	assert_int(Crunch.push_px("kill", _dummy(&"heavy"))).is_equal(20)


func test_victim_freeze_is_run_52_on_live_enemies() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	var med: HitInfo = _info(S1, Impact.MEDIUM)
	var fin: HitInfo = _info(S3, Impact.FINISHER)
	assert_int(R53Feel.freeze(5, 3, &"medium", med, _dummy(&"medium"))).is_equal(5)
	assert_int(R53Feel.freeze(8, 6, &"heavy", fin, _dummy(&"heavy"))).is_equal(8)
	assert_int(R53Feel.freeze(9, 6, &"heavy", fin, _dummy(&"heavy"))).is_equal(9)  # raise-only: a larger freeze stands
	assert_int(R53Feel.freeze(8, 6, &"boss", fin, _dummy(&"boss"))).is_equal(8)
