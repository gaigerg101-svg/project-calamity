extends GdUnitTestSuite
## Run 60 F (U1, UI > R60 FRAME): the credits card. Every bold name of CREDITS.md and every credit-asking row of docs/LICENSES.md ("In the repo
## now", attribution Yes) has its line in data/credits.json; the names line for GG and his partner is the EMPTY hook hook_r60_credits_names
## (nothing written); the card scrolls 25-40 s and skips on Esc or a 0.5 s hold of Enter, never on the opening press. Pins r60_frame ON and OFF.

## A bold phrase in CREDITS.md that is a heading word or our own work, not a name to credit.
const NOT_NAMES: Array[String] = ["Music:", "Sound effects", "Demo 2", "Kenney \"Impact Sounds\""]
## Each credit-asking LICENSES.md row (in its order) -> the name the card must show. A new Yes row fails here until it is added.
const LICENCE_NAMES: Array[String] = ["Godot Engine", "Patch and Hugo Duprez", "Suno", "ElevenLabs", "Helton Yan", "Helton Yan", "jeti", "Hewett Tsoi",
	"Daniel Linssen", "Marek Belski", "CodingQuests", "Wheafun Studio", "Adalberto Pereira", "derkork"]

var _card: R60Credits = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	R60Credits.log.clear()
	R60Credits.then = Callable()
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	if is_instance_valid(_card):
		_card.free()
	_card = null
	R60Credits.showing = false
	R60Credits.then = Callable()
	Input.action_release(&"ui_accept")
	F2Tunables.end_test()


func _all_text() -> String:
	return "\n".join(R60Credits.lines()).to_lower()


func test_every_bold_name_of_credits_md_is_on_the_card() -> void:
	var md: String = FileAccess.get_file_as_string("res://CREDITS.md")
	var re: RegEx = RegEx.create_from_string("\\*\\*(.+?)\\*\\*")
	var all: String = _all_text()
	var missing: Array[String] = []
	for m: RegExMatch in re.search_all(md):
		var name: String = m.get_string(1)
		if NOT_NAMES.has(name):
			continue
		name = name.replace("\"", "")
		var paren: int = name.find(" (Optional")
		if paren > 0:
			name = name.substr(0, paren)
		if not all.contains(name.to_lower()):
			missing.append(name)
	assert_array(missing).override_failure_message("not on the credits card: %s" % str(missing)).is_empty()


func test_every_credit_asking_licence_row_is_on_the_card() -> void:
	var lic: String = FileAccess.get_file_as_string("res://docs/LICENSES.md").get_slice("## Planned from Demo 2", 0)
	var yes: int = 0
	for row: String in lic.split("\n"):
		if not row.begins_with("| ") or row.begins_with("| Item") or row.begins_with("|---"):
			continue
		var cols: PackedStringArray = row.trim_suffix("|").split("|")
		var last: String = cols[cols.size() - 1].strip_edges()
		if last.begins_with("Yes") or last.begins_with("**Yes**"):
			yes += 1
	assert_int(yes).override_failure_message("LICENSES.md has %d credit-asking rows; LICENCE_NAMES maps %d" % [yes, LICENCE_NAMES.size()]).is_equal(LICENCE_NAMES.size())
	var all: String = _all_text()
	for n: String in LICENCE_NAMES:
		assert_bool(all.contains(n.to_lower())).override_failure_message("%s is not on the card" % n).is_true()


func test_the_names_line_is_an_empty_hook() -> void:
	var hooks: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/story/hooks.json")) as Dictionary).get("hooks", {}) as Dictionary
	assert_bool(hooks.has("hook_r60_credits_names")).is_true()
	assert_str(StoryLines.text("hook_r60_credits_names")).is_empty()  # no words written for GG and his partner
	assert_str(String(R60Credits.data().get("hook_names", ""))).is_equal("hook_r60_credits_names")


func test_the_card_runs_25_to_40_seconds_and_scrolls_everything_off() -> void:
	assert_float(R60Credits.secs()).is_between(25.0, 40.0)
	_card = R60Credits.new()
	add_child(_card)
	assert_bool(R60Credits.showing).is_true()
	assert_bool(_card.is_in_group(R60Credits.GROUP)).is_true()
	assert_int(_card.total_f).is_between(25 * 60, 40 * 60)
	assert_int(_card.content_h).is_greater(360)
	_card.f = _card.total_f
	assert_int(_card.scroll_px()).is_equal(360 + _card.content_h)  # the last line has left the top


func test_esc_skips_and_the_opening_press_does_not() -> void:
	var ran: Array[int] = [0]
	R60Credits.then = func() -> void: ran[0] += 1
	_card = R60Credits.new()
	add_child(_card)
	var esc: InputEventAction = InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	_card._unhandled_input(esc)  # tick 0: the press that opened the card
	assert_bool(_card.done).is_false()
	_card.f = R60Credits.GUARD_F + 1
	_card._unhandled_input(esc)
	assert_bool(_card.done).is_true()
	assert_int(ran[0]).is_equal(1)
	assert_bool(R60Credits.showing).is_false()


func test_a_held_enter_skips_a_tap_does_not() -> void:
	_card = R60Credits.new()
	R60Credits.then = func() -> void: pass
	add_child(_card)
	_card.f = R60Credits.GUARD_F + 1
	Input.action_press(&"ui_accept")
	for _i: int in 5:
		_card._physics_process(1.0 / 60.0)
	Input.action_release(&"ui_accept")
	_card._physics_process(1.0 / 60.0)
	assert_bool(_card.done).is_false()  # a tap
	Input.action_press(&"ui_accept")
	for _i: int in R60Credits.HOLD_SKIP_F + 1:
		_card._physics_process(1.0 / 60.0)
	Input.action_release(&"ui_accept")
	assert_bool(_card.done).is_true()


func test_the_title_offers_credits_between_settings_and_the_lab_with_the_row_on() -> void:
	F2Tunables.set_value(R60Scope.ROW_FRAME, true)
	var e: Array[String] = ShowcaseTitle.r59_entries()
	assert_int(e.find("CREDITS")).is_equal(e.find("SETTINGS") + 1)
	assert_int(e.find("THE LAB")).is_equal(e.find("CREDITS") + 1)
	F2Tunables.set_value(R60Scope.ROW_FRAME, false)
	assert_bool(ShowcaseTitle.r59_entries().has("CREDITS")).is_false()


func test_the_end_runs_end_of_chapter_then_the_credits_with_the_row_on() -> void:
	var went: Array[String] = []
	var begin_was: bool = Showcase.begin_run
	var active_was: bool = Chain.active
	Chain.active = false
	Showcase.scene_handler = func(p: String) -> void: went.append(p)
	ChapterCard.in_tests = true
	ChapterCard.scene_handler = func(p: String) -> void: went.append(p)
	R60Credits.scene_handler = func(p: String) -> void: went.append(p)
	for on: bool in [true, false]:
		went.clear()
		F2Tunables.set_value(R60Scope.ROW_FRAME, on)
		Showcase.begin_run = true
		Showcase.ending_done(get_tree(), &"spared")
		assert_array(went).is_equal([ChapterCard.SCENE])
		ChapterCard.then.call()
		assert_array(went).is_equal([ChapterCard.SCENE, R60Credits.SCENE] if on else [ChapterCard.SCENE, Showcase.TITLE_SCENE])
	Showcase.scene_handler = Callable()
	R60Credits.scene_handler = Callable()
	ChapterCard.reset_for_test()
	Showcase.begin_run = begin_was
	Chain.active = active_was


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
