extends GdUnitTestSuite
## Run 54 lane B (BUGS S3; R54 BOSS POLISH). Rimefang's entrance in the DEN (rooms/snow/boss49): its last pan home (30 ticks, sized for the shaft) peaked at
## 27 px a tick over ~445 px: 14 of the den's 23 CAMSNAPs a walk. With the row ON the pan's ticks grow with the distance (den only) so no tick of the
## entrance's moving camera passes the walk observer's CAMSNAP line (20 px across, 14 down); the authored `cut` (one jump > 200 px) is not a pan. The beat sheet's step is put back
## after the entrance (the shaft and the data are untouched). Seen red on Run 53's code (27 px a tick).

const SCENE: String = "res://rooms/snow/boss49/arena49.tscn"
const CAP_X: int = 20  ## the walk observer's CAMSNAP line (tools/r52w/room_observer.gd SNAP_X / SNAP_Y): more than this in one tick is a snap
const CAP_Y: int = 14
const CUT_PX: int = 200  ## a step this big is the sheet's authored cut, not a pan

var _room: Arena46 = null
var _bridge_was: bool = false
var _where: String = ""


func before_test() -> void:
	_bridge_was = Bridge.playing
	Bridge.playing = false
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r54()
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	Arena46.fresh_visit()
	Arena46.log.clear()
	Beats.headless_on = true
	Beats.reset_for_test()
	R54Scope.force = 1


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Beats.clear()
	Beats.headless_on = false
	HeroHud.enabled = true
	GameState.reset()
	Arena46.fresh_visit()
	Bridge.playing = _bridge_was
	R54Scope.force = -1
	F2Tunables.end_test()


func _home_step_f() -> int:
	for v: Variant in ((Beats.book.get(&"rimefang_entrance", {}) as Dictionary).get("steps", []) as Array):
		var s: Dictionary = v as Dictionary
		if String(s.get("op", "")) == "pan" and String(s.get("target", "")) == "home":
			return int(s.get("f", -1))
	return -1


## Plays the den's entrance to its end; returns the biggest per-tick move of the view (no shake) past the observer's line (x 20, y 14 px), the authored cut left out.
func _play(polish_on: bool) -> int:
	F2Tunables.set_value(&"r54_boss_polish", polish_on)
	_room = (load(SCENE) as PackedScene).instantiate() as Arena46
	_room.name = "DenPanTest"
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	await get_tree().physics_frame
	assert_bool(_room.entrance_on).override_failure_message("the entrance did not play (log %s)" % str(Arena46.log)).is_true()
	var last: Vector2i = _room.cam.base_pos()
	var worst: int = -99
	for _i: int in 2000:
		await get_tree().physics_frame
		var p: Vector2i = _room.cam.base_pos()
		var dx: int = absi(p.x - last.x)
		var dy: int = absi(p.y - last.y)
		var step: int = maxi(dx - CAP_X, dy - CAP_Y)  # > 0: over the observer's line
		last = p
		if maxi(dx, dy) < CUT_PX and step > worst:
			worst = step
			_where = "tick %d after %s at %s" % [_i, str(_room.entrance.log.back()) if _room.entrance != null and not _room.entrance.log.is_empty() else "?", str(p)]
		if not _room.entrance_on and _i > 60:
			for _j: int in 60:  # the pan may finish just after the hand-back
				await get_tree().physics_frame
				var q: Vector2i = _room.cam.base_pos()
				worst = maxi(worst, maxi(absi(q.x - last.x) - CAP_X, absi(q.y - last.y) - CAP_Y))
				last = q
			break
	return worst


func test_the_dens_entrance_never_pans_faster_than_the_follow() -> void:
	var f0: int = _home_step_f()
	var worst: int = await _play(true)
	assert_int(worst).override_failure_message("the den's entrance moved the view %d px past the observer's line in one tick (%s)" % [worst, _where]).is_less_equal(0)
	assert_int(_home_step_f()).override_failure_message("the beat sheet's home pan was not put back").is_equal(f0)


func test_the_row_off_keeps_the_sheets_30_tick_pan() -> void:
	var f0: int = _home_step_f()
	await _play(false)
	assert_int(_home_step_f()).is_equal(f0)
	assert_bool(_room.entrance.log.any(func(s: String) -> bool: return s.begins_with("r54_home_f"))).is_false()
