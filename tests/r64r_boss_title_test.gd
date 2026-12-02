extends GdUnitTestSuite
## Run 64 R (P4, FEEL > R64 POLISH): the BOSS TITLE. Every route boss's bar name (from each boss's own data, as its arena sets bar.title) has
## a title and its lettering file (alpha 0 / 255, at most 600 px wide, the big area titles' 44 px canvas); DESIRE (the last fight) and a lab
## boss have none. Through a real BossBar: with the row OFF nothing ever shows; ON, in an entrance (his input locked, the boss on screen 20
## ticks) it shows before the fight starts; a fight with no entrance shows it on its first tick; a second bar for the same boss (a retry's
## reload) shows nothing; a boss already "done" (the re-entry) shows nothing. The card lasts 96 ticks (1.6 s), leaves at once when he is hurt,
## its rule is the area's colour (never gold). A new game clears the seen list; a story run saves it in seen_path (user://tests/ here).

const ROW: StringName = &"r64_polish"

var _bar: BossBar = null
var _boss: FakeBoss = null
var _hero: FakeHero = null
var _chain_was: bool = false
var _path_was: String = ""


class FakeBoss:
	extends Node2D
	var health: Health = Health.new()
	var started: bool = false
	var state: StringName = &"intro"

	func _init() -> void:
		health.max_hp = 100
		health.hp = 100
		add_child(health)


class FakeHero:
	extends Node2D
	var input: InputSampler = InputSampler.new()
	var hp: int = 5  # the autoloads that read the hero (the sound host's low health) find a whole hero
	var max_hp: int = 5

	func _init() -> void:
		add_to_group(&"hero")


func before_test() -> void:
	F2Tunables.clear_for_test()
	R64Scope.register_f2()
	F2Tunables.set_value(ROW, false)
	HeroHud.death_active = false
	_path_was = R64BossTitle.seen_path
	R64BossTitle.seen_path = "user://tests/r64r_boss_titles_seen.cfg"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	R64BossTitle.reset_for_test()
	R64BossTitle.new_game()
	_chain_was = Chain.active


func after_test() -> void:
	for n: Node in [_bar, _boss, _hero]:
		if is_instance_valid(n):
			n.free()
	_bar = null
	_boss = null
	_hero = null
	if is_instance_valid(R64BossTitle.last_card):
		R64BossTitle.last_card.free()
	R64BossTitle.last_card = null
	Chain.active = _chain_was
	R64BossTitle.new_game()
	R64BossTitle.reset_for_test()
	R64BossTitle.seen_path = _path_was
	F2Tunables.set_value(ROW, false)
	F2Tunables.end_test()


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _make(title: String, started: bool, locked: bool) -> void:
	_hero = FakeHero.new()
	get_tree().root.add_child(_hero)
	_hero.input.set_lock(&"test_entrance", locked)
	_boss = FakeBoss.new()
	_boss.started = started
	_boss.state = &"idle" if started else &"intro"
	_boss.position = Vector2(320.0, 200.0)  # on the 640 x 360 screen (the root viewport, no camera)
	get_tree().root.add_child(_boss)
	_bar = BossBar.new()
	_bar.boss = _boss
	_bar.title = title
	get_tree().root.add_child(_bar)


func _free_bar() -> void:
	for n: Node in [_bar, _boss, _hero]:
		if is_instance_valid(n):
			n.free()
	if is_instance_valid(R64BossTitle.last_card):
		R64BossTitle.last_card.free()


## Each route boss's bar name, read where its arena reads it (rooms/boss/forest_boss.gd, arena46.gd, r57_arena.gd, r59_arena.gd, eye_arena.gd).
func _route_names() -> Array[String]:
	return [String(Sapheart.data().get("name", "THE SAPHEART")), RotSerpent.title(), String(Rimefang.data().get("name", "RIMEFANG")),
		String(R57Boss.data().get("name", "THE IRON PROCESSION")), String(R59Boss.data().get("name", "")), String(WardenEye.data().get("name", "THE WARDEN'S EYE"))]


func test_every_route_boss_has_a_title_and_its_lettering() -> void:
	for n: String in _route_names():
		var spec: Dictionary = R64BossTitle.spec_of(n)
		assert_bool(spec.is_empty()).override_failure_message("no boss title for the bar name %s" % n).is_false()
		var tex: Texture2D = R64BossTitle.art(String(spec["id"]))
		assert_object(tex).override_failure_message("no lettering for %s" % n).is_not_null()
		var im: Image = tex.get_image()
		if im.is_compressed():
			im.decompress()
		assert_int(im.get_width()).is_less_equal(600)
		assert_int(im.get_height()).is_equal(44)  # the BIG area titles' canvas
		for y: int in range(0, im.get_height(), 3):
			for x: int in range(0, im.get_width(), 3):
				var a: float = im.get_pixel(x, y).a
				assert_bool(a == 0.0 or a == 1.0).override_failure_message("%s: alpha %s at %d,%d" % [n, a, x, y]).is_true()
		assert_str(String(spec.get("area", ""))).is_not_empty()


func test_the_last_fight_and_lab_bosses_have_none() -> void:
	assert_bool(R64BossTitle.spec_of("DESIRE").is_empty()).is_true()  # the finale's bar name (rooms/finale/finale.gd)
	assert_bool(R64BossTitle.spec_of(String(JSON.parse_string(FileAccess.get_file_as_string("res://data/bosses/desire.json")).get("name", "DESIRE"))).is_empty()).is_true()
	assert_bool(R64BossTitle.spec_of("THE VEINWYRM").is_empty()).is_true()  # the lab's worm


func test_rule_colours_are_the_areas_and_never_gold() -> void:
	for n: String in _route_names():
		var c: Color = R63Beacons.colour(String(R64BossTitle.spec_of(n).get("area", "")))
		for g: Color in [UiStyle.GOLD, UiStyle.GOLD_MID, UiStyle.GOLD_HI, Color("ffc934")]:
			assert_bool(c.is_equal_approx(g)).override_failure_message("%s's rule is gold" % n).is_false()
	assert_bool(R63Beacons.colour("forest").is_equal_approx(R63Beacons.COLORS["forest"] as Color)).is_true()


func test_row_off_never_shows() -> void:
	F2Tunables.set_value(ROW, false)
	_make("RIMEFANG", false, true)
	await _ticks(40)
	_boss.started = true
	await _ticks(10)
	assert_array(R64BossTitle.log).is_empty()
	assert_object(R64BossTitle.last_card).is_null()


func test_in_the_entrance_before_the_fight() -> void:
	F2Tunables.set_value(ROW, true)
	_make("RIMEFANG", false, true)
	await _ticks(R64BossTitle.ON_SCREEN_F - 6)
	assert_array(R64BossTitle.log).is_empty()  # not before the boss has stood on screen ON_SCREEN_F ticks
	await _ticks(10)
	assert_array(R64BossTitle.log).is_equal(["rimefang entrance"])
	assert_bool(_boss.started).is_false()  # before control: the fight has not begun
	assert_bool(is_instance_valid(R64BossTitle.last_card)).is_true()


func test_no_title_while_he_has_control_before_the_fight() -> void:
	F2Tunables.set_value(ROW, true)
	_make("THE HEADMASTER", false, false)  # walking up to the seal: input free, the boss waits
	await _ticks(40)
	assert_array(R64BossTitle.log).is_empty()


func test_a_start_with_no_entrance_shows_it_on_the_first_tick() -> void:
	F2Tunables.set_value(ROW, true)
	_make("THE IRON PROCESSION", true, false)
	await _ticks(3)
	assert_array(R64BossTitle.log).is_equal(["iron_procession fight"])


func test_a_retry_shows_nothing() -> void:
	F2Tunables.set_value(ROW, true)
	_make("THE ROT SERPENT", true, false)
	await _ticks(3)
	assert_int(R64BossTitle.log.size()).is_equal(1)
	_free_bar()
	_make("THE ROT SERPENT", false, true)  # the reload after a death: a new bar, the entrance (or R58 FLOW's landed one)
	await _ticks(40)
	_boss.started = true
	await _ticks(10)
	assert_int(R64BossTitle.log.size()).is_equal(1)


func test_a_done_boss_and_desire_show_nothing() -> void:
	F2Tunables.set_value(ROW, true)
	_make("RIMEFANG", true, false)
	_boss.state = &"done"
	await _ticks(10)
	assert_array(R64BossTitle.log).is_empty()
	_free_bar()
	_make("DESIRE", true, false)
	await _ticks(10)
	assert_array(R64BossTitle.log).is_empty()


func test_the_card_lasts_1_6_s_and_leaves_when_hurt() -> void:
	var c: R64BossTitle.Card = R64BossTitle.show(get_tree(), "RIMEFANG")
	assert_object(c).is_not_null()
	assert_int(c.total_f()).is_equal(96)
	await _ticks(30)
	assert_bool(is_instance_valid(c)).is_true()
	assert_int(c.letters_step()).is_equal(3)
	Events.hero_hurt.emit(Vector2.ZERO, 1)
	await _ticks(R64BossTitle.OUT_F + 2)
	assert_bool(is_instance_valid(c)).override_failure_message("the card stayed after he was hurt").is_false()


func test_new_game_clears_and_a_story_run_saves() -> void:
	Chain.active = true
	R64BossTitle.mark_seen("rimefang")
	assert_bool(FileAccess.file_exists(R64BossTitle.seen_path)).is_true()
	R64BossTitle.reset_for_test()
	assert_bool(R64BossTitle.seen("rimefang")).is_true()  # read back from the file (a CONTINUE)
	R64BossTitle.new_game()
	assert_bool(R64BossTitle.seen("rimefang")).is_false()
	assert_bool(FileAccess.file_exists(R64BossTitle.seen_path)).is_false()
	Chain.active = false
	R64BossTitle.mark_seen("headmaster")
	assert_bool(FileAccess.file_exists(R64BossTitle.seen_path)).is_false()  # a JUMP TO fight: memory only
