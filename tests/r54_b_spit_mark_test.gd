extends GdUnitTestSuite
## Run 54 lane B (BUGS_B B4; R54 BOSS FIXES; the lead's ruling: fix the mark, never the glob). Desire's Ichor Spit (the Cloister, desire_crawl.gd `_spit`):
## each glob is aimed to land on its target in 40 + 4i ticks, then R21 INFERNAL multiplies its velocity by 1.4 on its first tick with the same gravity, so it
## lands ~1.7x as far from the mouth: past the glow mark drawn at t == 10 (a tell that lies). Here a REAL DesireShot is fired with _spit's own launch numbers
## and stepped until it splashes; its puddle's x must be where DesireCrawl.spit_mark_x() puts the glow. No fight is played or captured (GG, Run 29).
## Seen red with the row OFF (Run 53's mark = the target: 30-90 px short of the splash).

const FLOOR_Y: float = 452.0
const G: float = 0.22  ## _spit's glob gravity
const NEAR_PX: float = 2.0

var _owner: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	F2Tunables.set_value(&"r54_boss_fixes", true)
	R54Scope.force = 4  # the finale: R54 BOSS FIXES is the only R54 row that acts there
	DesireShot.clear_all(get_tree())
	_owner = Node2D.new()
	_owner.name = "SpitOwner"
	get_tree().root.add_child(_owner)


func after_test() -> void:
	DesireShot.clear_all(get_tree())
	if is_instance_valid(_owner):
		_owner.free()
	_owner = null
	R54Scope.force = -1
	F2Tunables.end_test()


## Fires one glob exactly as `_spit` does at t == 40 and returns the x where it became a puddle (INF if it never did).
func _real_land_x(mouth: Vector2, target_x: float, i: int) -> float:
	var n: float = 40.0 + float(i) * 4.0
	var v: Vector2 = Vector2((target_x - mouth.x) / n, ((FLOOR_Y - 2.0 - mouth.y) - 0.5 * G * n * n) / n)
	var s: DesireShot = DesireShot.fire(get_tree(), _owner, mouth, v, &"glob", false, 2)
	assert_object(s).is_not_null()
	if s == null:
		return INF
	s.gravity = G
	s.land_y = FLOOR_Y - 2.0
	s.puddle_f = 50
	s.puddle_w = 12.0
	s.life = int(n) + 80
	s.half = Vector2(4.0, 4.0)
	for _k: int in 240:
		await get_tree().physics_frame
		if not is_instance_valid(s):
			return INF
		if s.look == &"puddle":
			var x: float = s._pos.x
			s.pop(false)
			return x
	return INF


func test_b4_the_spit_glow_is_where_the_glob_lands() -> void:
	assert_float(DesireInfernal.speed_x(false)).override_failure_message("R21 INFERNAL is ON by default: crimson shots x1.4").is_greater(1.0)
	var worst: float = 0.0
	var seen: String = ""
	for mouth: Vector2 in [Vector2(600.0, FLOOR_Y - 50.0), Vector2(900.0, FLOOR_Y - 70.0)]:
		for i: int in 3:
			for off: float in [-120.0, -56.0, 0.0, 56.0, 120.0]:
				var target: float = mouth.x + off + float(i) * 7.0
				var real: float = await _real_land_x(mouth, target, i)
				var mark: float = DesireCrawl.spit_mark_x(mouth, target, i, FLOOR_Y)
				var e: float = absf(real - mark)
				if e > worst:
					worst = e
					seen = "mouth %s glob %d target %.0f: mark %.1f, splash %.1f" % [str(mouth), i, target, mark, real]
	assert_float(worst).override_failure_message("the glow is %.1f px from the splash (%s)" % [worst, seen]).is_less_equal(NEAR_PX)


func test_the_row_off_marks_the_target_as_run_53() -> void:
	F2Tunables.set_value(&"r54_boss_fixes", false)
	assert_float(DesireCrawl.spit_mark_x(Vector2(600.0, 400.0), 656.0, 0, FLOOR_Y)).is_equal(656.0)
