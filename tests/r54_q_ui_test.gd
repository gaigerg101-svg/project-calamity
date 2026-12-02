extends GdUnitTestSuite
## Run 54 lane Q (UI_AUDIT.md U1-U3, WORLD > R54 UI): the hint text colour reaches 4.5:1 on the menu plates, the F1 tuning panel uses the body font at
## its native 16, and the Tab screen's page names sit inside their tabs. Row OFF = Run 53 exactly.


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	R54Scope.force = 1
	R54Ui.reset_for_test()


func after_test() -> void:
	R54Scope.force = -1
	R54Ui.reset_for_test()
	F2Tunables.end_test()


func _row(on: bool) -> void:
	F2Tunables.set_value(F2Tunables.R54_UI, on)
	R54Ui.reset_for_test()


func test_a_hint_text_reaches_4_5_to_1_on_the_menu_plates() -> void:
	assert_float(R54Ui.contrast(UiStyle.DIM, UiStyle.NIGHT)).override_failure_message("Run 53's DIM on NIGHT is under 4.5:1 (the bug)").is_less(4.5)
	_row(true)
	var c: Color = R54Ui.text_col(UiStyle.DIM)
	assert_float(R54Ui.contrast(c, UiStyle.NIGHT)).is_greater_equal(4.5)
	assert_float(R54Ui.contrast(c, UiStyle.DUSK)).is_greater_equal(4.5)
	assert_float(R54Ui.contrast(c, UiStyle.INK)).is_greater_equal(4.5)
	assert_object(R54Ui.text_col(UiStyle.CREAM)).override_failure_message("only DIM text changes").is_equal(UiStyle.CREAM)
	_row(false)
	assert_object(R54Ui.text_col(UiStyle.DIM)).override_failure_message("OFF = Run 53").is_equal(UiStyle.DIM)
	_row(true)
	R54Scope.force = 4
	R54Ui.reset_for_test()
	assert_object(R54Ui.text_col(UiStyle.DIM)).override_failure_message("never in the finale").is_equal(UiStyle.DIM)


func test_b_the_tuning_panel_uses_the_body_font_at_16() -> void:
	_row(true)
	var p: TuningPanel = TuningPanel.new()
	add_child(p)
	await get_tree().process_frame
	var labels: Array[Node] = p.find_children("*", "Label", true, false)
	assert_int(labels.size()).is_greater(3)
	for n: Node in labels:
		var l: Label = n as Label
		assert_int(l.get_theme_font_size(&"font_size")).override_failure_message("%s: the native 16" % l.text).is_equal(UiStyle.BODY_SIZE)
		assert_bool(l.get_theme_font(&"font") == UiStyle.body()).override_failure_message("%s: the body font (m5x7, no anti-aliasing)" % l.text).is_true()
	p.free()
	_row(false)
	var q: TuningPanel = TuningPanel.new()
	add_child(q)
	await get_tree().process_frame
	assert_int((q.find_children("*", "Label", true, false)[0] as Label).get_theme_font_size(&"font_size")).override_failure_message("OFF = Run 53's 8").is_equal(8)
	q.free()


func test_c_a_page_tabs_name_sits_inside_its_plate() -> void:
	_row(true)
	var top: float = R54Ui.tab_label_y()
	assert_float(top + float(UiStyle.BODY_CAP)).override_failure_message("capitals end inside the plate (TAB_H 48 - 3)").is_less_equal(45.0)
	_row(false)
	assert_float(R54Ui.tab_label_y()).is_equal(40.0)
