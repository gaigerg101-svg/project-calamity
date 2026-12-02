extends GdUnitTestSuite
## Night 02 A3 (Run 03 B1: now the PAGE strip under the section strip): with many pages in one section the strip wraps onto a second
## row, every page keeps its full name at the native pixel size, nothing overlaps, the rows and the description sit below the strips,
## the mouse finds the right page on either row and Tab still cycles the pages.

var _hero: Hero
var _menu: PlaytestMenu
## Names the section table does not know land in CHEATS (F2Tunables.section_of), next to the built-in CHEATS page.
const PAGE_NAME: String = "PAGE %02d"


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()


func after_test() -> void:
	if is_instance_valid(_menu):
		_menu.set_open(false)
		_menu.queue_free()
	_menu = null
	get_tree().paused = false
	GameSettings.reset_to_default_inputs()
	GameSettings.reset_store()
	Bridge.playtest = {}
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	F2Tunables.end_test()


func _setup(n: int) -> PlaytestMenu:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), Hero.DEFAULT_PRESET)
	F2Tunables.clear_for_test()
	for i: int in n:
		F2Tunables.add_number(PAGE_NAME % i, StringName("t_strip_%d" % i), "ROW %d" % i, "a row", 0.0, 10.0, 1.0, 1.0)
	_menu = PlaytestMenu.new()
	_hero.get_parent().add_child(_menu)
	return _menu


func test_a_few_pages_stay_on_one_row() -> void:
	var m: PlaytestMenu = _setup(2)
	await get_tree().physics_frame
	m.set_open(true)
	m.set_section("CHEATS")
	assert_int(m.pages_in("CHEATS").size()).is_equal(3)  # the built-in CHEATS page and the two extra ones
	assert_int(m.tab_rows()).is_equal(1)
	assert_float(m.strip_extra()).is_equal(0.0)


func test_fourteen_pages_make_two_rows_that_fit_the_panel_and_do_not_overlap() -> void:
	var m: PlaytestMenu = _setup(14)
	await get_tree().physics_frame
	m.set_open(true)
	m.set_section("CHEATS")
	var pages: Array[int] = m.pages_in("CHEATS")
	assert_int(pages.size()).is_equal(15)
	assert_int(m.tab_rows()).is_equal(2)
	var rects: Array[Rect2] = []
	for t: int in pages:
		var r: Rect2 = m.tab_rect(t)
		assert_bool(PlaytestMenu.PANEL.encloses(r)).override_failure_message("page %d leaves the panel: %s" % [t, str(r)]).is_true()
		for o: Rect2 in rects:
			assert_bool(o.intersects(r)).override_failure_message("page %d overlaps another" % t).is_false()
		rects.append(r)
	# the rows and the description are below both strips and inside the panel
	var strip_end: float = 0.0
	for r: Rect2 in rects:
		strip_end = maxf(strip_end, r.end.y)
	assert_float(m.row_rect(0).position.y).is_greater(strip_end)
	assert_float(m.desc_top() + 34.0).is_less(PlaytestMenu.PANEL.end.y - 12.0)  # two description lines fit above the footer line
	var last_row_end: float = 0.0
	for i: int in range(m.scroll, mini(m.rows().size(), m.scroll + PlaytestMenu.VIEW_ROWS)):
		last_row_end = maxf(last_row_end, m.row_rect(i).end.y)
	assert_float(last_row_end).is_less_equal(m.desc_top())


func test_every_page_shows_its_full_name_at_the_native_font_size() -> void:
	var m: PlaytestMenu = _setup(14)
	await get_tree().physics_frame
	m.set_open(true)
	m.set_section("CHEATS")
	var font: Font = DamageNumber.pixel_font()
	for t: int in m.pages_in("CHEATS"):
		var label: String = m.tab_label(t, font)
		assert_str(label).is_equal(m.tab_name(t))
		var w: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, PlaytestMenu.SIZE).x
		assert_float(w).is_less_equal(m.tab_rect(t).size.x)


func test_the_mouse_finds_pages_on_both_rows_and_tab_still_cycles() -> void:
	var m: PlaytestMenu = _setup(14)
	await get_tree().physics_frame
	m.set_open(true)
	m.set_section("CHEATS")
	var pages: Array[int] = m.pages_in("CHEATS")
	for t: int in pages:
		assert_int(m.tab_at(m.tab_rect(t).get_center())).is_equal(t)
	assert_float(m.tab_rect(pages[pages.size() - 1]).position.y).is_greater(m.tab_rect(pages[0]).end.y)  # the last page is on row two
	m.set_tab(pages[0])
	m.next_tab(1)
	assert_int(m.tab).is_equal(pages[1])
	m.set_tab(pages[pages.size() - 1])
	m.next_tab(1)
	assert_int(m.tab).is_equal(pages[0])  # wraps from the last page to the first
	m.click(m.tab_rect(pages[10]).get_center())
	assert_int(m.tab).is_equal(pages[10])
