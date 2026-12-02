extends GdUnitTestSuite
## Run 24 lane B (item 4): the chain's own progression. While BEGIN's chain runs, FREE MODE (default ON), test mode and SHOWCASE OPEN are
## ignored: the hero starts with the sword, jump, dash, parry, double jump and float; the Yard's shrine gives the grapple, the Gallery's magic,
## the Cistern's the bow (Progression.grant: Events.step_granted once per key). Outside the chain everything stays open as before, and FREE
## MODE's own value is never touched. Desire's health: one level multiplier in data, read at every stage-health site.

const TEMP: String = "user://tests/r24_b_unlocks_test.cfg"

var _seen: Array[String] = []
var _granted: Array[StringName] = []
var _xp0: int = 0


func before_test() -> void:
	F2Tunables.clear_for_test()
	# R63K begin: the flip's old-default pin (this suite proves Run 62's pace / hook keep / class gates; FEEL > R63 COMBAT and SKILLS > R63 THREE
	# WEAPONS ON turn it red: K's flip scans, 05:14 / 05:49), value-only
	R63Scope.register_f2()  # the rows exist first: a later register (the lab's Loadout setup) would set an unregistered row to its default
	F2Tunables.set_value(&"r63_combat", false)
	F2Tunables.set_value(&"r63_three_weapons", false)
	# R63K end
	R59Scope.register_f2()  # R59F: Run 59 F pins STORY > R59 TALK KEY OFF (this suite presses Space / attack through lines and cards as in Run 58)
	F2Tunables.set_value(R59Scope.ROW_TALK_KEY, false)
	Progression.register_f2()
	GameState.reset()
	_xp0 = Loadout.xp
	Chain.chain_path = TEMP
	DirAccess.remove_absolute(TEMP)
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	_seen.clear()
	_granted.clear()
	var h: Callable = func(p: String) -> void: _seen.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h
	Events.step_granted.connect(_on_granted)


func after_test() -> void:
	Events.step_granted.disconnect(_on_granted)
	Chain.leave()
	Chain.scene_handler = Callable()
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Showcase.begin_run = false
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	DirAccess.remove_absolute(TEMP)
	Chain.chain_path = "user://chain.cfg"
	Loadout.xp = _xp0
	Loadout.xp_in_headless = false
	F2Tunables.end_test()


func _on_granted(k: StringName) -> void:
	_granted.append(k)


func test_free_mode_on_the_chain_still_gates() -> void:
	assert_bool(Progression.free_mode()).is_true()
	assert_bool(Progression.unlocked(&"grapple")).is_true()  # outside the chain: everything open (FREE MODE)
	Showcase.start_chain(get_tree())
	for k: StringName in [&"ferrum", &"jump", &"dash", &"parry", &"double_jump", &"float"]:
		assert_bool(Progression.unlocked(k)).override_failure_message("start set: %s" % k).is_true()
	for k: StringName in [&"grapple", &"arcanum", &"sagitta", &"wings", &"dash_warp"]:
		assert_bool(Progression.unlocked(k)).override_failure_message("gated: %s" % k).is_false()
	assert_bool(Progression.unlocked(&"bow")).is_false()  # aliases follow
	assert_bool(Progression.free_mode()).is_true()  # FREE MODE's own value is never changed


func test_test_mode_and_showcase_open_are_ignored_in_the_chain() -> void:
	F2Tunables.set_value(Progression.SHOWCASE_ID, true)
	var tm: bool = Loadout.test_mode
	Loadout.test_mode = true
	Showcase.start_chain(get_tree())
	assert_bool(Progression.unlocked(&"grapple")).is_false()
	Loadout.test_mode = tm


func test_the_shrines_grant_in_order() -> void:
	Showcase.start_chain(get_tree())
	Chain.after_opening(get_tree())
	assert_str(Chain.room_id(Trials.room_index)).is_equal("yard")
	assert_bool(Trials.on_shrine_used(null)).is_true()  # the first Q: the grapple (the Grimoire waits)
	assert_bool(Trials.on_shrine_used(null)).is_false()  # the next Q: the Grimoire
	assert_bool(Progression.unlocked(&"grapple")).is_true()
	assert_bool(Progression.unlocked(&"arcanum")).is_false()
	Trials.room_done(get_tree())
	assert_str(Chain.room_id(Trials.room_index)).is_equal("gallery")
	Trials.room_done(get_tree())  # walked past the Gallery's shrine: the magic at the door
	assert_bool(Progression.unlocked(&"arcanum")).is_true()
	assert_str(Chain.room_id(Trials.room_index)).is_equal("cistern")
	assert_bool(Progression.unlocked(&"sagitta")).is_false()
	assert_bool(Trials.on_shrine_used(null)).is_true()
	assert_bool(Progression.unlocked(&"sagitta")).is_true()
	assert_array(_granted).is_equal([&"grapple", &"arcanum", &"sagitta"])  # each moment once
	Progression.grant(&"grapple")  # a re-grant of an owned key: no second moment
	assert_array(_granted).is_equal([&"grapple", &"arcanum", &"sagitta"])
	assert_bool(F2Tunables.get_b(Progression.row_id(&"grapple"), false)).is_false()  # the chain's grants never write the F2 rows


func test_outside_the_chain_everything_stays_open() -> void:
	Showcase.start_chain(get_tree())
	assert_bool(Progression.unlocked(&"sagitta")).is_false()
	Chain.leave()
	assert_bool(Progression.unlocked(&"sagitta")).is_true()
	assert_bool(Progression.unlocked(&"wings")).is_true()
	Trials.start(get_tree())  # TRIALS: open as before
	assert_bool(Trials.on_shrine_used(null)).is_false()  # its shrine opens the Grimoire
	assert_bool(Progression.unlocked(&"grapple")).is_true()
	assert_array(_granted).is_empty()


## The stage-health sites: every one reads Chain.desire_hp (the one multiplier, data/bosses/desire.json "level_hp_pct").
const HP_SITES: Array[String] = [
	"res://game/bosses/desire_tall.gd",  # the Hall (tall_hp)
	"res://game/bosses/desire_crawl.gd",  # the Cloister (crawl_hp)
	"res://game/bosses/desire_sky.gd",  # the Fall (sky_hp)
	"res://game/bosses/desire_finale.gd",  # the finale's stage rows (finale_<stage>_hp)
	"res://game/bosses/desire.gd",  # the base fight (desire_hp)
]


func test_desire_health_one_multiplier_at_every_site() -> void:
	for p: String in HP_SITES:
		var src: String = FileAccess.get_file_as_string(p)
		var sets: int = src.count("health.max_hp = ")
		var reads: int = src.count("Chain.desire_hp(")
		assert_int(reads).override_failure_message("%s: %d health sites, %d read the level multiplier" % [p, sets, reads]).is_greater_equal(1)
	assert_int(Chain.desire_hp(300)).is_equal(300)  # outside the chain: unchanged
	Loadout.xp_in_headless = true
	Showcase.start_chain(get_tree())
	Loadout.xp = Levels.xp_at(9)
	var pct: float = Chain.level_hp_pct()
	assert_float(pct).is_greater(0.0)
	assert_int(Chain.desire_level()).is_equal(9)
	assert_int(Chain.desire_hp(300)).is_equal(roundi(300.0 * (1.0 + pct / 100.0 * 8.0)))
	assert_int(Chain.desire_hp(260, &"sky")).is_equal(478)  # the Fall's own percent (10.5): the level-9 ranged bot won it 3/3 at the common 2.5, 1/3 at 7.5
	assert_int(Chain.desire_hp(290, &"crawl")).is_equal(Chain.desire_hp(290))  # a stage without its own percent: the common one


## The arrival level in the finale: its stats on him (Loadout.level_stat), but no xp and no level card in any finale scene (story_off stays).
func test_the_finale_carries_the_stats_but_no_card() -> void:
	Loadout.xp_in_headless = true
	Showcase.start_chain(get_tree())
	Loadout.xp = Levels.xp_at(9)
	var was: Node = get_tree().current_scene
	var fin: Node2D = Node2D.new()
	fin.scene_file_path = "res://rooms/finale/finale.tscn"
	get_tree().root.add_child(fin)
	get_tree().current_scene = fin
	var cards: Array[int] = []
	var on_card: Callable = func(lv: int, _t: String) -> void: cards.append(lv)
	Loadout.leveled_up.connect(on_card)
	assert_bool(Loadout.in_story()).is_true()
	assert_bool(Loadout.levels_on()).is_false()  # no bar, no xp, no card in the finale
	assert_float(Loadout.level_stat(&"max_hp")).is_equal(Levels.stat_sum(9, &"max_hp"))  # the arrival level's stats
	assert_float(Loadout.level_stat(&"damage_pct")).is_equal(Levels.stat_sum(9, &"damage_pct"))
	Loadout.add_xp(60)
	assert_int(Loadout.xp).is_equal(Levels.xp_at(9))
	assert_array(cards).is_empty()
	Chain.leave()
	assert_float(Loadout.level_stat(&"max_hp")).is_equal(0.0)  # THE HALL (no chain): base stats as before
	Loadout.leveled_up.disconnect(on_card)
	get_tree().current_scene = was
	fin.queue_free()


func test_the_chain_starts_with_the_sword_in_hand() -> void:
	var w0: StringName = Loadout.weapon
	Loadout.set_value("weapon", &"sagitta")
	Showcase.start_chain(get_tree())
	assert_str(String(Loadout.weapon)).is_equal("ferrum")
	Loadout.set_value("weapon", w0)
