extends GdUnitTestSuite
## Run 10 C3 (GG: "they need to flow and feel very easy to use"; "difficult to tell what's equipped and what's not"). The Grimoire's skill pages
## show the skill nodes (data/skill_nodes.json) in the side column: the specials, then the skills. One click buys (and equips a special), one
## click equips an owned special; every node says owned / equipped / can buy / can't pay / locked; each has a preview effect; nothing overlaps.

var _hero: Hero
var _screen: SkillTreeScreen


func before_test() -> void:
	F2Tunables.clear_for_test()
	SkillTree.reset()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	SkillNodes.reset_for_test()
	HeroHud.enabled = false
	HeroCombat.showcase_only = false


func after_test() -> void:
	if is_instance_valid(_screen):
		_screen.close()
	get_tree().paused = false
	_screen = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	SkillNodes.reset_for_test()
	F2Tunables.end_test()
	SkillTree.reset()


func _open() -> SkillTreeScreen:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_screen = SkillTreeScreen.attach(_hero)
	_screen.open()
	return _screen


func _snodes(s: SkillTreeScreen) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n: Dictionary in s.tree_nodes():
		if n["kind"] == &"snode":
			out.append(n)
	return out


func test_every_skill_page_shows_its_nodes_inside_the_left_half_without_overlap() -> void:
	var s: SkillTreeScreen = _open()
	for p: StringName in [&"ferrum", &"arcanum", &"sagitta", &"movement"]:
		s.set_page(p)
		var ns: Array[Dictionary] = s.tree_nodes()
		var mine: Array[Dictionary] = _snodes(s)
		var page: StringName = TreePages.SN_PAGE[p]
		assert_int(mine.size()).override_failure_message("page %s" % p).is_equal(SkillNodes.nodes(page).filter(func(n: Dictionary) -> bool: return n["kind"] != &"skill").size())  # Run 12 D: the skill key rows live on the ARMS page
		for a: Dictionary in ns:
			var ra: Rect2 = a["rect"]
			assert_float(ra.end.x).is_less_equal(346.0)
			assert_float(ra.end.y).is_less_equal(340.0)
			for b: Dictionary in ns:
				if a["id"] != b["id"]:
					assert_bool(ra.intersects(b["rect"] as Rect2)).override_failure_message("%s overlaps %s" % [a["id"], b["id"]]).is_false()
		for n: Dictionary in mine:
			assert_str(String(TreePages.fx_for(n))).override_failure_message("%s has no preview" % n["id"]).is_not_empty()


func test_one_click_buys_a_special_and_equips_it_then_one_click_equips_the_old_one_back() -> void:
	var s: SkillTreeScreen = _open()
	s.set_page(&"ferrum")
	Loadout.ichor = 3
	var spin: Dictionary = s.node_of(&"sn:sword_spin")
	var base: Dictionary = s.node_of(&"sn:sword_dash_slash")
	assert_str(String(TreePages.state(spin, _hero))).is_equal("ready")
	assert_str(s.status_text(spin, TreePages.state(spin, _hero))).contains("CLICK TO BUY")
	assert_bool(TreePages.is_worn(base)).is_true()
	s.press((spin["rect"] as Rect2).get_center())
	assert_str(String(s.last_result)).is_equal("bought")
	assert_int(Loadout.ichor).is_equal(2)
	assert_bool(TreePages.is_worn(s.node_of(&"sn:sword_spin"))).is_true()
	assert_bool(TreePages.is_worn(s.node_of(&"sn:sword_dash_slash"))).is_false()
	assert_str(String(Loadout.rmb_of(&"ferrum"))).is_equal("spin_slash")
	s.press((base["rect"] as Rect2).get_center())
	assert_str(String(s.last_result)).is_equal("equipped")
	assert_str(String(Loadout.rmb_of(&"ferrum"))).is_equal("")


func test_states_read_at_a_glance_short_and_locked_say_why() -> void:
	var s: SkillTreeScreen = _open()
	s.set_page(&"ferrum")
	Loadout.ichor = 0
	var cleave: Dictionary = s.node_of(&"sn:sword_cleave")
	var wave: Dictionary = s.node_of(&"sn:sword_cleave_wave")
	assert_str(String(TreePages.state(cleave, _hero))).is_equal("short")  # can't pay: the red price
	assert_str(String(TreePages.state(wave, _hero))).is_equal("locked")  # padlock: CHARGED CLEAVE first
	assert_str(s.status_text(wave, &"locked")).is_equal("NEEDS CHARGED CLEAVE")
	assert_str(s.status_text(cleave, &"short")).is_equal("NEEDS 2 ICHOR")
	s.press((wave["rect"] as Rect2).get_center())
	assert_str(String(s.last_result)).is_equal("locked")
	s.press((cleave["rect"] as Rect2).get_center())
	assert_str(String(s.last_result)).is_equal("short")
	assert_int(Loadout.ichor).is_equal(0)
