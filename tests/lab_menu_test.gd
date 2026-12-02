extends GdUnitTestSuite
## The F2 lab menu (night doc 9.1 and 8): real key events and action events go through the menu's input handlers (like the
## F3/F4 tests). The menu is self-contained: it finds the hero by group "hero" and calls HeroCombat only when it has the method.
## Day 01 (M2): LabMenu is now a thin subclass of the tabbed PlaytestMenu (tests/playtest_menu_test.gd has the new
## behaviour). Migrated here, with reasons: the menu now PAUSES the game (GG's plan section 3, was "keeps running");
## rows live on tabs, so _select and _row open the row's tab first; planned rows (wings, talons) can be selected to read
## their idea but never toggle; the old _unhandled_key_input calls go through _unhandled_input (one handler now).

var _hero: Hero
var _menu: LabMenu


## Day 02: the showcase hides the bow and the daggers from the menu and starts slot B on Arcanum (tests/playtest_menu_test.gd covers
## that). This suite is the full four-weapon menu, so it runs with the cut off.
func before() -> void:
	HeroCombat.showcase_only = false


func after() -> void:
	HeroCombat.showcase_only = true


func before_test() -> void:
	Loadout.test_mode = true  # Run 59 flip: UI > R59 TITLE is ON by default: F2 / H answer only with TEST MODE; this suite presses them as keys
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	Loadout.test_mode = false  # Run 59 flip: restored (pinned in before_test)
	if is_instance_valid(_menu):
		_menu.set_open(false)
		_menu.queue_free()
	_menu = null
	get_tree().paused = false
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null


func _key(code: Key, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = pressed
	e.echo = echo
	return e


func _action(name_: StringName, pressed: bool = true) -> InputEventAction:
	var e: InputEventAction = InputEventAction.new()
	e.action = name_
	e.pressed = pressed
	return e


func _setup(set_hero: bool = true) -> LabMenu:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	_menu = LabMenu.new()
	if set_hero:
		_menu.hero = _hero
	_hero.get_parent().add_child(_menu)
	return _menu


func _row(id: StringName) -> Dictionary:
	var t: int = _menu.tab_of(id)
	if t >= 0 and t != _menu.tab:
		_menu.set_tab(t)
	for r: Dictionary in _menu.all_rows():  # Run 03 B1: the rare / planned rows sit under ADVANCED, all_rows() has them too
		if r["id"] == id:
			return r
	return {}


func _select(id: StringName) -> void:
	assert_bool(_menu.goto_row(id)).override_failure_message("row %s not reachable" % id).is_true()  # opens its page and ADVANCED when needed
	assert_bool(_menu.rows()[_menu.row_index]["id"] == id).is_true()


func test_f2_opens_and_closes_and_the_hero_input_is_off_while_open() -> void:
	var m: LabMenu = _setup()
	await get_tree().physics_frame
	assert_bool(m.is_open).is_false()
	assert_bool(_hero.input.enabled).is_true()
	m._unhandled_input(_key(KEY_F2))
	assert_bool(m.is_open).is_true()
	assert_bool(m.visible).is_true()
	assert_bool(_hero.input.enabled).is_false()  # arrows and jump drive the menu, not the hero
	# a release, an OS key repeat and another key do nothing
	m._unhandled_input(_key(KEY_F2, false))
	m._unhandled_input(_key(KEY_F2, true, true))
	m._unhandled_input(_key(KEY_F5))
	assert_bool(m.is_open).is_true()
	m._unhandled_input(_key(KEY_F2))
	assert_bool(m.is_open).is_false()
	assert_bool(_hero.input.enabled).is_true()
	assert_int(LabMenu.OPEN_KEY).is_equal(KEY_F2)
	assert_bool(get_tree().paused).is_false()  # closed: the lab runs again
	m._unhandled_input(_key(KEY_F2))
	assert_bool(get_tree().paused).is_true()  # Day 01: open = paused (was: the lab keeps running)
	m._unhandled_input(_key(KEY_F2))


func test_the_hero_is_found_by_group_when_it_is_not_set() -> void:
	var m: LabMenu = _setup(false)
	await get_tree().physics_frame
	m._unhandled_input(_key(KEY_F2))
	assert_object(m.hero).is_same(_hero)


func test_relic_rows_toggle_with_arrows_jump_and_attack_and_stay_in_the_relic_set() -> void:
	var m: LabMenu = _setup()
	await get_tree().physics_frame
	m._unhandled_input(_key(KEY_F2))
	m.set_tab(2)  # the relics tab
	var ids: Array = m.all_rows().map(func(r: Dictionary) -> StringName: return r["id"])
	for id: StringName in RelicSet.IDS:
		assert_bool(ids.has(id)).is_true()  # all five relic rows are listed
	assert_str(String(_row(&"rampart")["kind"])).is_equal("toggle")
	assert_str(String(_row(&"line")["kind"])).is_equal("toggle")  # Leviathan Line is built (night 01 E2)
	assert_str(String(_row(&"wings")["kind"])).is_equal("toggle")  # Night 02 A2: the glide skill is built
	assert_str(String(_row(&"talons")["kind"])).is_equal("planned")  # greyed: a later block fills it
	_select(&"rampart")
	m._unhandled_input(_action(&"jump"))
	assert_bool(_hero.relics.has(&"rampart")).is_true()
	assert_str(String(_row(&"rampart")["value"])).is_equal("ON")
	m._unhandled_input(_action(&"attack_a"))
	assert_bool(_hero.relics.has(&"rampart")).is_false()
	m._unhandled_input(_action(&"move_right"))
	assert_bool(_hero.relics.has(&"rampart")).is_true()
	_select(&"line")
	m._unhandled_input(_action(&"jump"))
	assert_bool(_hero.relics.has(&"line")).is_true()  # the grapple row toggles like the others
	assert_bool(_hero.grapple.enabled()).is_true()
	m._unhandled_input(_action(&"attack_a"))
	assert_bool(_hero.relics.has(&"line")).is_false()
	_select(&"sigh")
	m._unhandled_input(_action(&"jump"))
	assert_bool(_hero.has_double_jump).is_true()  # Bottled Sigh: the relic set is what the hero reads
	assert_int(_hero.air_jumps_left).is_equal(1)
	# the planned rows show PLANNED and never toggle (Day 01: they can be selected to read their one-line idea)
	for id: StringName in [&"talons"]:  # (Night 02 A2: the wings are built now, the glide skill)
		_select(id)
		assert_str(String(m.rows()[m.row_index]["value"])).is_equal("PLANNED")
		m._unhandled_input(_action(&"jump"))
		m._unhandled_input(_action(&"move_right"))
		assert_bool(_hero.relics.has(id)).is_false()


func test_the_rampart_the_menu_turns_on_is_the_one_the_dash_reads() -> void:
	var m: LabMenu = _setup()
	await get_tree().physics_frame
	m._unhandled_input(_key(KEY_F2))
	_select(&"rampart")
	m._unhandled_input(_action(&"jump"))
	m._unhandled_input(_key(KEY_F2))
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(50, {"dash": [[10, 12]], "move_right": [[10, 50]]}))
	var inv: int = 0
	var dash_rows: int = 0
	for r: Dictionary in rows:
		if r["state"] == "dash":
			dash_rows += 1
			if r["inv"]:
				inv += 1
	# Run 32 S: GG 18 Nov locked the dash at 8 frames (14f99fc8a, was 12): the full-length i-frames = every dash row, more than the base 4
	assert_int(dash_rows).is_greater_equal(8)
	assert_int(inv).is_greater(4)
	assert_int(inv).override_failure_message("%d of %d dash rows invulnerable" % [inv, dash_rows]).is_equal(dash_rows)


func test_the_weapon_row_and_the_tier_row_call_combat() -> void:
	# Night 02 A2: ONE weapon in hand. Keys 1-4 are the weapon_1..4 actions (tests/a2_mana_test.gd); the menu's WEAPON row (slot_a)
	# steps through the shown weapons in key order and there is no second slot row any more.
	var m: LabMenu = _setup()
	await get_tree().physics_frame
	assert_bool(_hero.combat.has_method(&"set_slot")).is_true()
	m._unhandled_input(_key(KEY_F2))
	assert_str(String(_row(&"slot_a")["value"])).is_equal("FERRUM")
	assert_int(m.tab_of(&"slot_b")).is_equal(-1)
	_select(&"slot_a")
	var want: Array[StringName] = [&"arcanum", &"sagitta", &"umbra", &"ferrum"]  # key order, wraps
	for w: StringName in want:
		m._unhandled_input(_action(&"move_right"))
		assert_str(String(_hero.combat.weapon)).is_equal(String(w))
	_select(&"tier")
	m._unhandled_input(_action(&"jump"))
	assert_int(_hero.combat.tier).is_equal(2)
	m._unhandled_input(_action(&"jump"))
	assert_int(_hero.combat.tier).is_equal(1)


func test_loadout_rows_say_n_a_without_a_hero_and_show_the_real_values_with_one() -> void:
	var m: LabMenu = _setup()
	await get_tree().physics_frame
	var probe: LabMenu = LabMenu.new()  # no hero: nothing to call, so "n/a" (HeroCombat without set_slot / set_tier gets the same text)
	assert_bool(probe._can_set_slot()).is_false()
	assert_bool(probe._can_set_tier()).is_false()
	assert_str(probe._slot_text(&"a")).is_equal("n/a")
	assert_str(probe._tier_text()).is_equal("n/a")
	var pc: Object = probe.pause_ctl  # Run 32 S: the probe never entered the tree, so its pause controller was the suite's 1 orphan
	probe.free()
	if is_instance_valid(pc) and pc is Node and (pc as Node).get_parent() == null:
		(pc as Node).free()
	m._unhandled_input(_key(KEY_F2))
	assert_str(String(_row(&"slot_a")["value"])).is_equal("FERRUM")
	assert_str(String(_row(&"tier")["value"])).is_equal("1")


func test_h_toggles_awakened_on_the_hero_and_its_visual() -> void:
	var m: LabMenu = _setup()
	await get_tree().physics_frame
	assert_bool(_hero.awakened).is_false()
	m._unhandled_input(_key(KEY_H))
	assert_bool(_hero.awakened).is_true()
	assert_bool(_hero.visual.awakened).is_true()
	m._unhandled_input(_key(KEY_H, true, true))
	assert_bool(_hero.awakened).is_true()  # an OS repeat does nothing
	m._unhandled_input(_key(KEY_H))
	assert_bool(_hero.awakened).is_false()
	m._unhandled_input(_key(KEY_F2))
	_select(&"awakened")
	m._unhandled_input(_action(&"jump"))
	assert_bool(_hero.awakened).is_true()
	assert_str(String(_row(&"awakened")["value"])).is_equal("ON")


func test_the_menu_draws_with_the_pixel_font_at_native_size_and_no_scale() -> void:
	var m: LabMenu = _setup()
	await get_tree().physics_frame
	m._unhandled_input(_key(KEY_F2))
	await get_tree().process_frame
	assert_vector(m.scale).is_equal(Vector2.ONE)
	assert_float(m.rotation).is_equal(0.0)
	var f: FontFile = DamageNumber.pixel_font()
	assert_int(f.antialiasing).is_equal(TextServer.FONT_ANTIALIASING_NONE)
	assert_int(f.subpixel_positioning).is_equal(TextServer.SUBPIXEL_POSITIONING_DISABLED)
	assert_int(LabMenu.SIZE).is_equal(16)  # the font's native pixel size
	assert_bool(LabMenu.PANEL.size.y <= 360.0 and LabMenu.PANEL.end.x <= 640.0).is_true()  # fits the 640x360 screen


func test_a_tape_does_not_drive_the_menu() -> void:
	var m: LabMenu = _setup()
	await get_tree().physics_frame
	m._unhandled_input(_key(KEY_F2))
	var before: int = m.row_index
	_hero.input.set_lock(LabMenu.INPUT_LOCK, false)  # (the test plays a tape through the hero: Input.action_press raises no InputEvent)
	get_tree().paused = false  # (Day 01: the open menu pauses the tape too; unpaused here so the tape's presses happen)
	await MoveKit.play(get_tree(), MoveKit.tape(20, {"move_down": [[2, 10]], "jump": [[4, 8]]}))
	assert_int(m.row_index).is_equal(before)


# ------------------------------------------------------------------ review round 1
## A menu whose combat component has no set_slot / set_tier (the stand-in for an older HeroCombat).
class NoLoadoutMenu:
	extends LabMenu

	func _combat_has(_method: StringName) -> bool:
		return false


func test_a_combat_without_set_slot_and_set_tier_gets_n_a_rows_and_nothing_is_called() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	var m: NoLoadoutMenu = NoLoadoutMenu.new()
	m.hero = _hero
	_menu = m
	_hero.get_parent().add_child(m)
	await get_tree().physics_frame
	var slots_before: Dictionary = _hero.combat.slots.duplicate()
	var tier_before: int = _hero.combat.tier
	m._unhandled_input(_key(KEY_F2))
	for id: StringName in [&"slot_a", &"tier"]:
		assert_str(String(_row(id)["value"])).override_failure_message("%s should say n/a" % id).is_equal("n/a")
		assert_str(String(_row(id)["kind"])).is_equal("choice")  # (Day 01: no "avail" field; the value text says n/a)
	assert_object(m.value_color(_row(&"slot_a"))).is_equal(LabMenu.DIM)  # a row that cannot be used is dim
	# the quick keys, the arrows, jump and the direct calls change nothing
	m._unhandled_input(_key(KEY_F2))  # (Day 01: 1-6 pick tabs while open, so the quick keys go in closed)
	m._unhandled_input(_key(KEY_2))
	m._unhandled_input(_key(KEY_4))
	m._unhandled_input(_key(KEY_F2))
	_select(&"slot_a")
	m._unhandled_input(_action(&"move_right"))
	m._unhandled_input(_action(&"jump"))
	_select(&"tier")
	m._unhandled_input(_action(&"jump"))
	m.set_slot(&"a", &"umbra")
	m.set_tier(2)
	assert_dict(_hero.combat.slots).is_equal(slots_before)
	assert_int(_hero.combat.tier).is_equal(tier_before)


func test_rampart_and_sigh_on_together_the_dash_keeps_full_iframes_and_the_air_jump_works() -> void:
	var m: LabMenu = _setup()
	await get_tree().physics_frame
	m._unhandled_input(_key(KEY_F2))
	_select(&"rampart")
	m._unhandled_input(_action(&"jump"))
	_select(&"sigh")
	m._unhandled_input(_action(&"jump"))
	assert_array(_hero.relics.ids_on()).is_equal([&"rampart", &"sigh"])
	m._unhandled_input(_key(KEY_F2))
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(160, {
		"dash": [[10, 12]], "move_right": [[10, 40]], "jump": [[60, 84], [88, 130]]}))
	var inv: int = 0
	var dash_rows: int = 0
	for r: Dictionary in rows:
		if r["state"] == "dash":
			dash_rows += 1
			if r["inv"]:
				inv += 1
	assert_int(dash_rows).is_greater_equal(8)  # Run 32 S: the locked 8-frame dash (GG 18 Nov, 14f99fc8a; was > 8 with 12)
	assert_int(inv).override_failure_message("%d of %d dash rows invulnerable" % [inv, dash_rows]).is_equal(dash_rows)
	assert_int(int(rows[rows.size() - 1]["dj"])).is_equal(1)  # the air jump happened
	assert_str(String(rows[rows.size() - 1]["rel"])).is_equal("rampart,sigh")


func test_the_menu_lock_is_its_own_and_never_switches_on_input_another_system_holds() -> void:
	var m: LabMenu = _setup()
	await get_tree().physics_frame
	_hero.input.set_lock(&"ceremony", true)  # a name card is up
	m.set_open(true)
	m.set_open(false)
	assert_bool(_hero.input.enabled).is_false()
	assert_bool(_hero.input.is_locked(&"ceremony")).is_true()
	assert_bool(_hero.input.is_locked(LabMenu.INPUT_LOCK)).is_false()
	_hero.input.set_lock(&"ceremony", false)
	assert_bool(_hero.input.enabled).is_true()
	_hero.input.enabled = false  # the old switch still works, as the lock "legacy"
	assert_bool(_hero.input.is_locked(&"legacy")).is_true()
	_hero.input.enabled = true
	assert_bool(_hero.input.enabled).is_true()


func _master_palette() -> Array[String]:
	var out: Array[String] = []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json"))
	for e: Dictionary in ((parsed as Dictionary)["master"] as Array):
		out.append(String(e["hex"]).trim_prefix("#").to_lower())
	return out


func test_every_menu_and_card_colour_is_in_the_master_palette_and_values_use_the_colour_rules() -> void:
	var pal: Array[String] = _master_palette()
	var used: Array[Color] = [LabMenu.INK, LabMenu.BG, LabMenu.GOLD, LabMenu.GOLD_LOW, LabMenu.CREAM, LabMenu.SOFT, LabMenu.DIM]
	for school: StringName in LabMenu.SCHOOL_COLOR:
		used.append(LabMenu.SCHOOL_COLOR[school])
	used.append_array([UnlockCeremony._CardView.INK, UnlockCeremony._CardView.BAND, UnlockCeremony._CardView.GOLD,
		UnlockCeremony._CardView.GOLD_LOW, UnlockCeremony._CardView.CREAM, UnlockCeremony._CardView.SOFT])
	for c: Color in used:
		assert_bool(pal.has(c.to_html(false).to_lower())).override_failure_message("#%s is not in art/palette.json master" % c.to_html(false)).is_true()
	var m: LabMenu = _setup()
	await get_tree().physics_frame
	m._unhandled_input(_key(KEY_F2))
	# relic ON = Ichor gold, OFF = soft grey; awakened ON = gold; tier = cream (neutral); a weapon = its own school colour
	assert_object(m.value_color({"id": &"rampart", "kind": &"toggle", "value": "ON"})).is_equal(LabMenu.GOLD)
	assert_object(m.value_color({"id": &"rampart", "kind": &"toggle", "value": "OFF"})).is_equal(LabMenu.SOFT)
	assert_object(m.value_color({"id": &"wings", "kind": &"planned", "value": "PLANNED"})).is_equal(LabMenu.DIM)
	assert_object(m.value_color(_row(&"tier"))).is_equal(LabMenu.CREAM)
	assert_object(m.value_color(_row(&"awakened"))).is_equal(LabMenu.SOFT)  # OFF
	m.toggle_awakened()  # (G and 3-4 are quick keys only while closed; open, 1-6 pick tabs)
	assert_object(m.value_color(_row(&"awakened"))).is_equal(LabMenu.GOLD)  # ON
	assert_object(m.value_color(_row(&"slot_a"))).is_equal(Color("e0314a"))  # FERRUM: crimson
	m.set_slot_a(&"sagitta")
	assert_object(m.value_color(_row(&"slot_a"))).is_equal(Color("2ed0be"))  # SAGITTA: teal
	m.set_slot_a(&"arcanum")
	assert_object(m.value_color(_row(&"slot_a"))).is_equal(Color("8f80f0"))  # ARCANUM: violet
	m.set_slot_a(&"umbra")
	assert_object(m.value_color(_row(&"slot_a"))).is_equal(Color("e8823a"))  # UMBRA: orange


## Day 01 (GG): grapple = E (+ middle mouse + right trigger), parry = F (+ LB), interact = Q (+ RB); U and I are gone.
func test_day01_keys_e_grapple_f_parry_q_interact() -> void:
	var want: Dictionary = {&"grapple": KEY_E, &"parry": KEY_F, &"interact": KEY_Q}
	for action: StringName in want:
		var keys: Array[int] = []
		for e: InputEvent in InputMap.action_get_events(action):
			if e is InputEventKey:
				keys.append(int((e as InputEventKey).physical_keycode))
		assert_array(keys).override_failure_message("%s keys %s" % [action, keys]).is_equal([int(want[action])])
	var grapple_other: Array[String] = []
	for e: InputEvent in InputMap.action_get_events(&"grapple"):
		if e is InputEventMouseButton:
			grapple_other.append("mouse%d" % (e as InputEventMouseButton).button_index)
		elif e is InputEventJoypadMotion:
			grapple_other.append("axis%d" % (e as InputEventJoypadMotion).axis)
	assert_array(grapple_other).contains_exactly(["mouse%d" % MOUSE_BUTTON_MIDDLE, "axis%d" % JOY_AXIS_TRIGGER_RIGHT])
	# Run 11 D: the bumpers cycle the specials, so parry moved to LT (an axis) and interact to d-pad down
	for pair: Array in [[&"special_prev", JOY_BUTTON_LEFT_SHOULDER], [&"special_next", JOY_BUTTON_RIGHT_SHOULDER], [&"interact", JOY_BUTTON_DPAD_DOWN]]:
		var pads: Array[int] = []
		for e: InputEvent in InputMap.action_get_events(pair[0] as StringName):
			if e is InputEventJoypadButton:
				pads.append(int((e as InputEventJoypadButton).button_index))
		assert_array(pads).is_equal([int(pair[1])])
	var parry_axes: Array[int] = []
	for e2: InputEvent in InputMap.action_get_events(&"parry"):
		if e2 is InputEventJoypadMotion:
			parry_axes.append(int((e2 as InputEventJoypadMotion).axis))
	assert_array(parry_axes).is_equal([int(JOY_AXIS_TRIGGER_LEFT)])
	# no other action uses E, F or Q
	for action: StringName in InputMap.get_actions():
		if action in want or String(action).begins_with("ui_"):
			continue
		for e: InputEvent in InputMap.action_get_events(action):
			if e is InputEventKey:
				assert_int(int((e as InputEventKey).physical_keycode)).override_failure_message("%s uses E/F/Q" % action).is_not_in([KEY_E, KEY_F, KEY_Q])


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_menu"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
	return false
