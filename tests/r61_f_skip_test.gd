extends GdUnitTestSuite
## Run 61 F (N9, STORY > R61 MENU: Esc > SKIP ROOM; GG 1 Dec: "a button ... that allow sthe user to go to next room ... it will just open the
## next room no matter what"). The route (data/r61_skip.json) in a player's order, a case per route step: from every beat the skip opens
## the next one; a boss arena's skip records "skipped" (no Kill / Spare) and goes to the beat after its boss; the final boss's arena goes to
## the route's END (R59Route.end); nothing on the route is the Hall, the finale or an ending; his purse, level, kit, bought nodes and results
## survive the jump. Nothing here changes a scene (the handlers catch the jump and the end).

var _jumped: Array[String] = []
var _ended: int = 0
var _results_was: Dictionary = {}
var _purse_was: int = 0


func before_test() -> void:
	F2Tunables.clear_for_test()
	R61Scope.register_f2()
	F2Tunables.set_value(R61Scope.ROW_MENU, true)
	_jumped.clear()
	_ended = 0
	_results_was = GameState.boss_results.duplicate()
	_purse_was = Inventory.ichor()
	R61Skip.jump_handler = func(id: String) -> void: _jumped.append(id)
	R61Skip.end_handler = func() -> void: _ended += 1
	R61Skip.log.clear()
	R61Skip.last_to = ""
	R61Skip.last_scene = ""


func after_test() -> void:
	R61Skip.jump_handler = Callable()
	R61Skip.end_handler = Callable()
	GameState.boss_results = _results_was
	Chain._set_purse(_purse_was)
	Kit.reset_for_test()
	SkillNodes.reset_for_test()
	F2Tunables.end_test()


## The scene a beat really stands in now (a Wasteland place: the hard place when its row is ON; a Rimefang beat: the live arena).
func _live_scene(beat: String) -> String:
	var sc: Array[String] = R61Skip.scenes_of(beat)
	if sc.has(WastelandRoom.PLACE44_SCENE) and sc.has(WastelandRoom.PLACE_SCENE):
		return WastelandRoom.PLACE44_SCENE if WastelandRoom.hard_on() else WastelandRoom.PLACE_SCENE
	if sc.size() == 3 and sc.has(SnowJump.SCENES["boss49"]):
		return SnowPass.boss_scene()
	return sc[0] if not sc.is_empty() else ""


func test_the_route_never_holds_the_hall_and_ends_at_end() -> void:
	var r: Array[Dictionary] = R61Skip.route()
	assert_int(r.size()).is_greater(30)
	assert_str(String(r[r.size() - 1]["beat"])).is_equal(R61Skip.END)
	for e: Dictionary in r:
		var id: String = String(e["beat"])
		assert_bool(id == "hall" or id.begins_with("desire") or id.begins_with("ending")).override_failure_message("%s is on the skip route" % id).is_false()
		if id != R61Skip.END:
			assert_bool(JumpTo.beat(id).is_empty()).override_failure_message("%s is not a JUMP TO beat" % id).is_false()
			assert_bool(R61Skip.scenes_of(id).is_empty()).override_failure_message("%s has no scene" % id).is_false()


func test_every_route_step_opens_the_next_one() -> void:
	var r: Array[Dictionary] = R61Skip.route()
	for i: int in r.size() - 1:
		var id: String = String(r[i]["beat"])
		var scene: String = _live_scene(id)
		var x: float = R61Skip.x_of(id, scene)
		var from: Dictionary = {}
		var to: Dictionary = R61Skip.next_entry(scene, x if x != INF else 0.0, from)
		assert_str(String(from.get("beat", ""))).override_failure_message("at %s the skip thinks he is at %s" % [id, from.get("beat", "")]).is_equal(id)
		assert_str(String(to.get("beat", ""))).override_failure_message("from %s the skip opens %s" % [id, to.get("beat", "")]).is_equal(String(r[i + 1]["beat"]))


func test_a_boss_arena_skip_records_skipped_and_goes_past_the_boss() -> void:
	GameState.boss_results = {}
	var r: Array[Dictionary] = R61Skip.route()
	for i: int in r.size() - 1:
		if not r[i].has("boss"):
			continue
		_jumped.clear()
		_ended = 0
		var id: String = String(r[i]["beat"])
		R61Skip.skip_route(null, _live_scene(id), 96.0)
		var boss: StringName = StringName(String(r[i]["boss"]))
		assert_str(String(GameState.boss_results.get(boss, ""))).override_failure_message("%s: no 'skipped' for %s" % [id, boss]).is_equal("skipped")
		if String(r[i + 1]["beat"]) == R61Skip.END:
			assert_int(_ended).is_equal(1)
		else:
			assert_array(_jumped).contains_exactly([String(r[i + 1]["beat"])])
	assert_str(GameState.path_lean()).is_equal("")  # "skipped" is neither a kill nor a spare


func test_the_final_boss_skip_is_the_routes_end_and_the_card_needs_the_final_boss() -> void:
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	var ids: Array[String] = []
	for e: Dictionary in R61Skip.route():
		ids.append(String(e["beat"]))
	assert_bool(ids.has("cairnspire_r59")).is_true()
	assert_int(ids.find("cairnspire_r59") + 1).is_equal(ids.find(R61Skip.END))
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, false)
	ids.clear()
	for e2: Dictionary in R61Skip.route():
		ids.append(String(e2["beat"]))
	assert_bool(ids.has("cairnspire")).override_failure_message("the card leads to the Hall with the final boss OFF").is_false()
	assert_bool(ids.has("cairnspire_r59")).is_false()


func test_a_jump_keeps_what_he_has() -> void:
	Kit.force_active = 1
	Kit._owned[&"dash"] = true
	SkillNodes.story_owned[&"ledge"] = true
	Chain._set_purse(37)
	var s: Dictionary = R61Skip.snapshot()
	Chain._set_purse(0)  # what a jump's fresh BEGIN does
	Kit._owned.clear()
	SkillNodes.story_owned.clear()
	R61Skip.restore(s)
	assert_int(Inventory.ichor()).is_equal(37)
	assert_bool(Kit._owned.has(&"dash")).is_true()
	assert_bool(SkillNodes.story_owned.has(&"ledge")).is_true()


func test_a_skip_never_goes_back_in_the_scene_it_opened() -> void:
	# B's skip walk: in the Deep Forest the placer left him short of the beat's x and the pick by x went back (s3 -> s1 -> s3 forever)
	R61Skip.last_to = "deep_mid"
	R61Skip.last_scene = DeepForest.SCENE
	var to: Dictionary = R61Skip.next_entry(DeepForest.SCENE, 0.0)  # he stands at the scene's start
	assert_str(String(to.get("beat", ""))).is_equal("deep_canopy")
	R61Skip.last_scene = ForestRoute.SCENE  # another scene's floor never applies here
	assert_str(String(R61Skip.next_entry(DeepForest.SCENE, 0.0).get("beat", ""))).is_equal("deep_mid")

func test_the_wasteland_boss_on_the_route_is_the_one_the_swap_point_takes() -> void:
	var ids: Array[String] = []
	for e: Dictionary in R61Skip.route():
		ids.append(String(e["beat"]))
	if R57Scope.boss_on():  # BOSSES > R57 WASTELAND BOSS ON (the default): the Iron Procession, not the Eye (the chain probe went to the Eye)
		assert_bool(ids.has("wasteland_r57")).is_true()
		assert_bool(ids.has("wasteland_eye")).is_false()
	else:
		assert_bool(ids.has("wasteland_eye")).is_true()

func test_a_skipped_boss_still_gives_its_power() -> void:
	Kit.reset_for_test()
	Kit.force_active = 1
	F2Tunables.set_value(R61Scope.ROW_ROUTE, false)
	R61Skip.skip_route(null, ForestRoute.BOSS_SCENE, 96.0)
	assert_bool(Kit._owned.has(&"double_jump")).is_true()
	assert_bool(Kit._owned.has(&"grapple")).is_false()  # R61 ROUTE OFF: the Snow's shrine gives it, as before
	Kit._owned.clear()
	F2Tunables.set_value(R61Scope.ROW_ROUTE, true)  # lane B's N17: the grapple at the Forest boss's death
	R61Skip.skip_route(null, ForestRoute.BOSS_SCENE, 96.0)
	assert_bool(Kit._owned.has(&"grapple")).is_true()
	assert_bool(Chain.owns(&"grapple")).is_true()
	Chain.granted.erase(&"grapple")
	Kit.force_active = -1