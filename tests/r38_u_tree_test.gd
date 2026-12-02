extends GdUnitTestSuite
## Run 38 lane U (GG 20 Nov: "way better looking UI for skill tree ... a unique icon for each upgrade not just same looking bow ... the other upgrades for movement and other"):
## F2 SKILLS > R38 SKILL TREE and R38 NODES. Every node (21 weapon + 7 found + 10 bought = 38) has its OWN icon (no two files share a picture), a locked icon is DERIVED from its own icon (same
## shape, never a shared silhouette), the ten bought nodes do nothing until bought and then add on top of GG's numbers, the row is registered by the Loadout autoload (so a lab start has it),
## the face opens and turns its five pages, a buy spends Ichor. Each node's line is <= 12 words.

var _hero: Hero = null
var _screen: SkillTreeScreen = null


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	R38Nodes.reset_for_test()
	R38Nodes.save_path = "user://tests/r38_u_nodes.cfg"
	Kit.reset_for_test()
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	R38Nodes.register_f2()  # pins go AFTER clear_for_test
	R38Tree.headless_on = true
	HeroHud.enabled = false
	_r60_pin_rows()  # Run 60 flip proof


func after_test() -> void:
	_r60_unpin_rows()  # Run 60 flip proof
	if is_instance_valid(_screen):
		_screen.close()
	get_tree().paused = false
	_screen = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R38Tree.headless_on = false
	Kit.force_active = -1
	Kit.reset_for_test()
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	R38Nodes.reset_for_test()
	GameSettings.reset_store()
	F2Tunables.end_test()


func _open() -> R38TreeFace:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_screen = SkillTreeScreen.attach(_hero)
	_screen.open()
	return _screen._tree as R38TreeFace


func _key(code: Key) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


# ------------------------------------------------------------------ icons
func test_a_every_node_icon_is_its_own_picture_and_a_locked_icon_comes_from_its_own() -> void:
	var seen: Dictionary = {}
	var seen_locked: Dictionary = {}
	var keys: Array[StringName] = R38Tree.all_keys()
	assert_int(keys.size()).override_failure_message("3 weapons x 7 + 7 found powers + 10 bought nodes + 7 found gear (Run 39)").is_equal(45)
	for k: StringName in keys:
		var path: String = String(R38Tree.node(k)["icon_path"])
		assert_bool(ResourceLoader.exists(path)).override_failure_message("%s: no icon %s" % [k, path]).is_true()
		var img: Image = (load(path) as Texture2D).get_image()
		assert_int(img.get_width()).is_equal(32)
		assert_int(img.get_height()).is_equal(32)
		img.convert(Image.FORMAT_RGBA8)
		var opaque: int = 0
		for y: int in 32:
			for x: int in 32:
				var a: float = img.get_pixel(x, y).a
				assert_bool(a == 0.0 or a == 1.0).override_failure_message("%s: alpha %.2f (rule: 0 or 255)" % [k, a]).is_true()
				opaque += 1 if a == 1.0 else 0
		assert_int(opaque).override_failure_message("%s: an empty icon" % k).is_greater(60)
		var h: int = hash(img.get_data())
		assert_bool(seen.has(h)).override_failure_message("%s reuses the picture of %s" % [k, seen.get(h, "")]).is_false()
		seen[h] = k
		# the locked picture is made from THIS icon: same opaque shape, not a flat silhouette (it still has several values), and unique too
		var lk: Image = R38TreeFace.derived_image(img, "locked")
		var values: Dictionary = {}
		for y2: int in 32:
			for x2: int in 32:
				assert_bool((lk.get_pixel(x2, y2).a > 0.5) == (img.get_pixel(x2, y2).a > 0.5)).override_failure_message("%s: the locked icon changes the shape" % k).is_true()
				if lk.get_pixel(x2, y2).a > 0.5:
					values[lk.get_pixel(x2, y2).to_html(false)] = true
		assert_int(values.size()).override_failure_message("%s: a locked icon of %d colour is a flat silhouette" % [k, values.size()]).is_greater(1)
		var lh: int = hash(lk.get_data())
		assert_bool(seen_locked.has(lh)).override_failure_message("%s locked = the locked icon of %s" % [k, seen_locked.get(lh, "")]).is_false()
		seen_locked[lh] = k
	assert_int(seen.size()).is_equal(keys.size())


func test_b_every_line_is_twelve_words_and_a_name_two() -> void:
	for k: StringName in R38Tree.all_keys():
		var n: Dictionary = R38Tree.node(k)
		assert_int(R36Tree.count_words(String(n["name"]))).override_failure_message("%s name '%s'" % [k, n["name"]]).is_between(1, 2)
		assert_int(R36Tree.count_words(String(n["line"]))).override_failure_message("%s line '%s'" % [k, n["line"]]).is_between(1, 12)
		assert_int(String(n["name"]).length()).is_less_equal(14)


func test_b2_every_new_node_has_a_looping_clip() -> void:  # Run 39 U: HEART's clip is the HUD gaining a pip, so no node is without one now (Run 38 named HEART as the exception)
	var with_clip: int = 0
	for n: Dictionary in R38Nodes.all():
		var info: Dictionary = R38Nodes.clip_info(n["id"])
		assert_bool(info.is_empty()).override_failure_message("%s has no lab clip" % n["id"]).is_false()
		with_clip += 1
		var secs: float = float(int(info["frames"])) / float(int(info["fps"]))
		assert_float(secs).override_failure_message("%s: a %.2f s clip (rule K6: 1-2 s)" % [n["id"], secs]).is_between(1.0, 2.0)
		assert_int(int(info["w"])).is_between(R38TreeFace.CLIP_PX, 185)
		assert_int(int(info["h"])).is_between(R38TreeFace.CLIP_PX, 100)
		var tex: Texture2D = load(R38Nodes.clip_path(n["id"])) as Texture2D
		assert_object(tex).override_failure_message("%s: no strip" % n["id"]).is_not_null()
		assert_int(tex.get_width()).is_equal(int(info["frames"]) * int(info["w"]))
		assert_int(tex.get_height()).is_equal(int(info["h"]))
	assert_int(with_clip).is_equal(10)


# ------------------------------------------------------------------ the row is registered everywhere
func test_c_the_loadout_registers_the_rows_so_a_lab_start_has_them() -> void:
	F2Tunables.clear_for_test()  # a start that never ran the title: no row yet
	Loadout.register_f2()
	assert_bool(F2Tunables.has(&"r38u_tree")).override_failure_message("the tree has no F2 row any more").is_false()
	assert_bool(F2Tunables.has(R38Nodes.ROW)).is_true()
	# a saved file that holds none of the tree rows opens the row's own default (no migration is needed): ON, and the book that opens is the R38 one
	assert_bool(R38Tree.on()).override_failure_message("an empty F2 file must open the R38 tree (GG's lab start)").is_true()
	assert_bool(R38Nodes.on()).is_true()
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_screen = SkillTreeScreen.attach(_hero)
	_screen.open()
	assert_bool(_screen._tree is R38TreeFace).override_failure_message("no row set by hand: the R38 face opens").is_true()


# ------------------------------------------------------------------ the ten bought nodes
func test_d_the_ten_nodes_do_nothing_until_bought_then_add_on_top() -> void:
	assert_int(R38Nodes.all().size()).is_equal(10)
	assert_int(R38Nodes.coyote_bonus()).is_equal(0)
	assert_float(R38Nodes.jump_mult()).is_equal(1.0)
	assert_float(R38Nodes.reach_mult()).is_equal(1.0)
	assert_float(R38Nodes.pull_mult()).is_equal(1.0)
	assert_float(R38Nodes.glide_mana_mult()).is_equal(1.0)
	assert_float(R38Nodes.glide_fall_mult()).is_equal(1.0)
	assert_int(R38Nodes.dash_iframe_bonus()).is_equal(0)
	assert_int(R38Nodes.parry_bonus()).is_equal(0)
	assert_int(R38Nodes.magnet_hang(24)).is_equal(24)
	assert_float(R38Nodes.stat_add(&"max_hp")).is_equal(0.0)
	assert_float(R38Nodes.stat_add(&"mana_regen")).is_equal(0.0)
	var base_hp: float = Inventory.stat(&"max_hp", 0.0)
	var base_regen: float = Inventory.stat(&"mana_regen", 0.0)
	for id: StringName in [&"ledge", &"leap", &"reach", &"pull", &"drift", &"heart", &"ward", &"parry", &"well", &"magnet"]:
		R38Nodes.forced[id] = true
	assert_int(R38Nodes.coyote_bonus()).is_equal(4)
	assert_float(R38Nodes.jump_mult()).is_equal_approx(1.04, 0.0001)
	assert_float(R38Nodes.reach_mult()).is_equal_approx(1.3, 0.0001)
	assert_float(R38Nodes.pull_mult()).is_equal_approx(1.35, 0.0001)
	assert_float(R38Nodes.glide_mana_mult()).is_equal_approx(0.67, 0.0001)
	assert_float(R38Nodes.glide_fall_mult()).is_equal_approx(0.8, 0.0001)
	assert_int(R38Nodes.dash_iframe_bonus()).is_equal(3)
	assert_int(R38Nodes.parry_bonus()).is_equal(2)
	assert_int(R38Nodes.magnet_hang(24)).is_equal(12)
	assert_float(Inventory.stat(&"max_hp", 0.0)).is_equal(base_hp + 1.0)
	assert_float(Inventory.stat(&"mana_regen", 0.0)).is_equal_approx(base_regen + 4.0, 0.0001)
	assert_int(R35Move.new().coyote_extra()).override_failure_message("LEDGE adds 4 coyote ticks to GG's number").is_greater_equal(4)
	F2Tunables.set_value(R38Nodes.ROW, false)  # OFF = Run 37 exactly
	assert_int(R38Nodes.coyote_bonus()).is_equal(0)
	assert_float(Inventory.stat(&"max_hp", 0.0)).is_equal(base_hp)
	assert_float(R38Nodes.reach_mult()).is_equal(1.0)


func test_e_a_hero_with_heart_has_one_more_health_and_ledge_one_longer_grace() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	var hp0: int = _hero.max_hp
	R38Nodes.forced[&"heart"] = true
	_hero._apply_gear_stats()
	assert_int(_hero.max_hp).is_equal(hp0 + 1)
	assert_float(R38Nodes.num("heart_hp", 0.0)).is_equal(1.0)
	var grapple_range0: float = _hero.grapple.range_px()
	R38Nodes.forced[&"reach"] = true
	assert_float(_hero.grapple.range_px()).override_failure_message("REACH x1.3 on top of the hook's own range").is_equal_approx(grapple_range0 * 1.3, 0.01)
	var start0: float = _hero.grapple.num(&"start")
	R38Nodes.forced[&"pull"] = true
	assert_float(_hero.grapple.num(&"start")).is_equal_approx(start0 * 1.35, 0.01)
	assert_float(_hero.grapple.num(&"throw")).override_failure_message("PULL leaves the throw speed alone").is_greater(0.0)


# ------------------------------------------------------------------ buying, saving, story gating
func test_f_buying_pays_ichor_needs_its_prerequisite_and_the_story_run_owns_only_what_it_bought() -> void:
	Loadout.ichor = 10
	assert_str(String(R38Nodes.state(&"leap"))).override_failure_message("HIGH LEAP needs LEDGE first").is_equal("locked")
	assert_str(String(R38Nodes.buy(&"leap"))).is_equal("locked")
	assert_str(String(R38Nodes.state(&"ledge"))).is_equal("buyable")
	assert_str(String(R38Nodes.buy(&"ledge"))).is_equal("bought")
	assert_int(Loadout.ichor).is_equal(10 - R38Nodes.cost(&"ledge"))
	assert_str(String(R38Nodes.state(&"ledge"))).is_equal("owned")
	assert_str(String(R38Nodes.buy(&"ledge"))).is_equal("none")
	assert_str(String(R38Nodes.state(&"leap"))).is_equal("buyable")
	Loadout.ichor = 0
	assert_str(String(R38Nodes.state(&"leap"))).is_equal("short")
	assert_str(String(R38Nodes.buy(&"leap"))).is_equal("short")
	# a BEGIN run owns what it bought in this run (Kit.reset_story clears it)
	Kit.force_active = 1
	Kit.reset_story()
	assert_bool(R38Nodes.is_owned(&"ledge")).override_failure_message("a fresh BEGIN owns no bought node").is_false()
	Loadout.ichor = 5
	assert_str(String(R38Nodes.buy(&"ledge"))).is_equal("bought")
	assert_bool(R38Nodes.is_owned(&"ledge")).is_true()
	Kit.force_active = -1


# ------------------------------------------------------------------ the face
func test_g_the_face_opens_turns_five_pages_and_a_buy_spends_ichor() -> void:
	Loadout.ichor = 8
	var face: R38TreeFace = _open()
	assert_object(face).override_failure_message("R38 SKILL TREE ON must open the R38 face").is_not_null()
	assert_int(R38Tree.PAGES.size()).override_failure_message("five pages + the GEAR page (Run 39)").is_equal(6)
	var seen: Array[StringName] = [face.page]
	for i: int in 4:
		assert_bool(face.handle(_key(KEY_E))).is_true()
		seen.append(face.page)
	assert_int(seen.size()).is_equal(5)
	assert_array(seen).contains_exactly([&"ferrum", &"arcanum", &"sagitta", &"move", &"other"])
	assert_str(String(face.page)).is_equal("other")
	assert_bool(R38Tree.keys(&"other").has(face.ckey)).override_failure_message("the cursor is on the page it turned to").is_true()
	face.ckey = R38Tree.key_of(&"other", &"heart")
	var before: int = Inventory.ichor()
	assert_str(String(face.buy())).is_equal("bought")
	assert_int(Inventory.ichor()).is_equal(before - R38Nodes.cost(&"heart"))
	# every node of every page has a screen position inside its page and none sits on another
	for p: StringName in R38Tree.PAGES:
		var spots: Dictionary = {}
		for k: StringName in R38Tree.keys(p):
			var c: Vector2 = face.node_screen(k)
			assert_bool(R38TreeFace.PG.grow(-20.0).has_point(c)).override_failure_message("%s at %s is off the page" % [k, c]).is_true()
			assert_bool(spots.has(c)).override_failure_message("%s shares a place" % k).is_false()
			spots[c] = k


func test_h_there_is_no_off_side_the_one_tree_opens() -> void:
	# Run 45 W: there is no OFF row any more (docs/goal45/ITER_W.md row 7): the one tree opens, whatever F2 holds
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_screen = SkillTreeScreen.attach(_hero)
	_screen.open()
	assert_bool(_screen._tree is R38TreeFace).override_failure_message("the one tree must open").is_true()


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r60_upgrades"]
var _r60_saved: Dictionary = {}


func _r60_pin_rows() -> void:
	for id: StringName in _R60_PINNED:
		_r60_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r60_unpin_rows() -> void:
	for id: StringName in _r60_saved:
		var v: Variant = _r60_saved[id]
		F2Tunables.set_value(id, v if v != null else _r60_default(id))
	_r60_saved.clear()


func _r60_default(id: StringName) -> bool:
	match id:
		&"r60_opening": return F2Tunables.R60_OPENING_DEFAULT
		&"r60_frame": return F2Tunables.R60_FRAME_DEFAULT
		&"r60_checkpoints": return F2Tunables.R60_CHECKPOINTS_DEFAULT
		&"r60_upgrades": return F2Tunables.R60_UPGRADES_DEFAULT
		&"r60_sfx": return F2Tunables.R60_SFX_DEFAULT
		&"r60_music": return F2Tunables.R60_MUSIC_DEFAULT
		&"r59_final_boss": return F2Tunables.R59_FINAL_BOSS_DEFAULT
	return false
