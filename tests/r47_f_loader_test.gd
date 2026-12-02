extends GdUnitTestSuite
## Run 47 lane F: the atlas extension's loader (DesireVisual.r47_refresh) on a synthetic extension (tests/fixtures/r47f/built, made by tools/r47f/make_fixture.py
## + extend_atlas.py): three clips (hall p1_cast_a, cloister m_idle, fall p3_cast_open) whose new drawings are shifted copies of r15's. Rows OFF merge nothing;
## a row merges only its phase's clips; an extension index draws from the extension's body / glow / flash sheets; sockets, tall_only and tick maps follow.

const FIX: String = "res://tests/fixtures/r47f/built/"
const HALL_NEW: int = 910  ## the fixture's first new drawing (hall p1_cast_a: 6 + 2 of its ext loop), cloister m_hurt 918-919 (ext only), m_idle 920-925, fall p3_cast_open 926-931

var _dir0: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	_dir0 = DesireVisual.r47_dir
	DesireVisual.r47_dir = FIX
	DesireVisual.reset_assets()
	DesireVisual.register_f2()
	for r: StringName in [&"r47f_fluid_hall", &"r47f_fluid_cloister", &"r47f_fluid_fall"]:
		F2Tunables.set_value(r, false)  # the three rows are ON by default (the lead's look): every case starts from all three OFF and turns on what it tests


func after_test() -> void:
	DesireVisual.r47_dir = _dir0
	DesireVisual.reset_assets()
	F2Tunables.end_test()


func _on(rows: Array[StringName]) -> void:
	for r: StringName in rows:
		F2Tunables.set_value(r, true)
	DesireVisual.load_assets()
	DesireVisual.r47_refresh()


func _src(m: Dictionary, clip: String) -> String:
	return String(((m.get("animations", {}) as Dictionary).get(clip, {}) as Dictionary).get("source", ""))


func test_rows_off_merge_nothing_and_meta_is_r15s_own() -> void:
	DesireVisual.load_assets()
	DesireVisual.r47_refresh()
	assert_array(DesireVisual.x_phases).is_empty()
	assert_bool(is_same(DesireVisual.meta(), DesireVisual.meta_base())).is_true()
	assert_int((DesireVisual.meta().get("frame_names", []) as Array).size()).is_equal(910)
	var v: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(v)
	v.show_drawing(&"p1_cast_a", 103)
	assert_int(v.drawing).is_equal(103)
	assert_bool(v.body.texture.resource_path.ends_with("desire_r15/desire.png")).is_true()


func test_a_row_replaces_only_its_phase_s_clips_and_keeps_every_tick_count() -> void:
	_on([&"r47f_fluid_hall"])
	assert_array(DesireVisual.x_phases).contains_exactly(["hall"])
	var m: Dictionary = DesireVisual.meta()
	var base: Dictionary = DesireVisual.meta_base()
	assert_bool(_src(m, "p1_cast_a").begins_with("R47")).is_true()
	assert_bool(_src(base, "p1_cast_a").begins_with("R47")).is_false()
	assert_str(_src(m, "p3_cast_open")).is_equal(_src(base, "p3_cast_open"))  # the Fall row is OFF: its clip is r15's
	assert_str(_src(m, "m_idle")).is_equal(_src(base, "m_idle"))
	for clip: String in ["p1_cast_a", "m_idle", "p3_cast_open"]:
		var a: Array = ((m["animations"] as Dictionary)[clip] as Dictionary)["tick_to_frame"] as Array
		var b: Array = ((base["animations"] as Dictionary)[clip] as Dictionary)["tick_to_frame"] as Array
		assert_int(a.size()).override_failure_message("%s: %d ticks, r15 has %d" % [clip, a.size(), b.size()]).is_equal(b.size())
	var hall: Array = ((m["animations"] as Dictionary)["p1_cast_a"] as Dictionary)["tick_to_frame"] as Array
	var r15: Array = ((base["animations"] as Dictionary)["p1_cast_a"] as Dictionary)["tick_to_frame"] as Array
	assert_int(int(hall[0])).is_equal(int(r15[0]))  # a clip still opens on the r15 stance (the CHAIN skip)
	assert_bool(int(hall.max()) >= HALL_NEW).is_true()
	assert_int((m["frame_names"] as Array).size()).is_equal(910 + 23)


func test_all_three_rows_merge_all_three_phases() -> void:
	_on([&"r47f_fluid_hall", &"r47f_fluid_cloister", &"r47f_fluid_fall"])
	assert_array(DesireVisual.x_phases).contains_exactly(["hall", "cloister", "fall"])
	for clip: String in ["p1_cast_a", "m_idle", "p3_cast_open"]:
		assert_bool(_src(DesireVisual.meta(), clip).begins_with("R47")).override_failure_message(clip).is_true()


func test_an_extension_drawing_is_cut_from_the_extension_sheets() -> void:
	_on([&"r47f_fluid_hall", &"r47f_fluid_cloister"])
	var v: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(v)
	v.show_drawing(&"p1_cast_a", HALL_NEW)
	assert_int(v.drawing).is_equal(HALL_NEW)
	assert_vector(v.body.region_rect.position).is_equal(Vector2(0.0, 0.0))
	assert_bool(v.body.texture.resource_path.ends_with("desire_r47.png")).is_true()
	assert_bool(v.glow.texture.resource_path.ends_with("desire_r47_glow.png")).is_true()
	v.show_drawing(&"m_idle", HALL_NEW + 6)  # 6th new drawing: column 6 of the extension's first row
	assert_vector(v.body.region_rect.position).is_equal(Vector2(960.0, 0.0))
	v.flash(2)
	assert_bool(v.body.texture.resource_path.ends_with("desire_r47_flash.png")).is_true()
	assert_bool(v.glow.visible).is_false()
	v.show_drawing(&"p1_cast_a", 103)  # back on r15's sheet, rect from r15's own columns
	assert_int(v.drawing).is_equal(103)
	assert_vector(v.body.region_rect.position).is_equal(Vector2(float((103 % 16) * 160), float((103 / 16) * 128)))
	assert_bool(v.glow.texture.resource_path.ends_with("desire_r15/desire_glow.png")).is_true()


func test_sockets_of_an_extension_drawing_come_from_the_extension() -> void:
	_on([&"r47f_fluid_hall"])
	var v: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(v)
	v.show_drawing(&"p1_cast_a", HALL_NEW)
	var ext: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIX + "desire_r47.json")) as Dictionary
	var want: Array = (((ext["sockets"] as Dictionary)["r47_fx_p1_cast_a_0_0"]) as Dictionary)["hand_r"] as Array
	var an: Vector2i = v.anchor()
	var got: Vector2 = v.socket(&"hand_r") - v.global_position
	assert_vector(got).is_equal(Vector2(float(int(want[0]) - an.x), float(int(want[1]) - an.y)).round())
	v.flipped = true
	v.show_drawing(&"p1_cast_a", HALL_NEW)
	assert_float(v.socket(&"hand_r").x - v.global_position.x).is_equal(-float(int(want[0]) - an.x))


func test_a_drawing_only_tall_clips_use_is_tall_only_when_its_row_is_on() -> void:
	assert_bool(DesireVisual.is_tall_only(HALL_NEW)).is_false()
	_on([&"r47f_fluid_hall"])
	assert_bool(DesireVisual.is_tall_only(HALL_NEW)).is_true()
	assert_bool(DesireVisual.is_tall_only(926)).is_false()  # the Fall's drawings are winged, never tall


func test_the_form_lock_still_refuses_a_hall_drawing_in_the_cloister() -> void:
	_on([&"r47f_fluid_hall"])
	var v: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(v)
	v.form_lock = &"monster"
	v.show_drawing(&"m_idle", HALL_NEW)  # a tall-only extension drawing under the lock shows the locked form's own instead
	assert_bool(v.drawing != HALL_NEW).is_true()
	assert_int(v.lock_swaps).is_greater(0)


func test_toggling_a_row_and_asking_again_changes_the_merge() -> void:
	_on([&"r47f_fluid_hall"])
	assert_array(DesireVisual.x_phases).contains_exactly(["hall"])
	F2Tunables.set_value(&"r47f_fluid_hall", false)
	DesireVisual.r47_refresh()
	assert_array(DesireVisual.x_phases).is_empty()
	assert_bool(is_same(DesireVisual.meta(), DesireVisual.meta_base())).is_true()


func _longest_run(m: PackedInt32Array) -> int:
	var best: int = 0
	var run: int = 0
	for i: int in m.size():
		run = run + 1 if i > 0 and m[i] == m[i - 1] else 1
		best = maxi(best, run)
	return best


## The ON-side stretch rule: the drawn clip 1:1, ticks dropped from its hold only, extra ticks on its ext loop; always exactly n ticks, never one held drawing.
func test_r47_fit_keeps_the_contract_ticks_and_never_holds_one_drawing() -> void:
	_on([&"r47f_fluid_hall", &"r47f_fluid_cloister"])
	var v: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(v)
	assert_bool(v.is_r47_clip(&"p1_cast_a")).is_true()
	assert_bool(v.is_r47_clip(&"p3_cast_open")).is_false()  # the Fall row is off
	var src: PackedInt32Array = v.tickmap(&"p1_cast_a")
	assert_int(src.size()).is_equal(40)
	assert_array(v.r47_fit(&"p1_cast_a", 40, 18, 40, false)).is_equal(src)
	for n: int in [41, 49, 60, 100, 137]:
		var m: PackedInt32Array = v.r47_fit(&"p1_cast_a", n, 18, 40, false)
		assert_int(m.size()).override_failure_message("n %d -> %d ticks" % [n, m.size()]).is_equal(n)
		assert_array(m.slice(0, 40)).is_equal(src)  # the clip as drawn first
		assert_int(m[n - 1]).is_equal(src[39])  # and the extra ticks end on the clip's last drawing (the next move part opens on it)
		assert_int(_longest_run(m.slice(40))).override_failure_message("n %d holds one drawing %d ticks past the clip" % [n, _longest_run(m.slice(40))]).is_less_equal(8)
	var cut: PackedInt32Array = v.r47_fit(&"p1_cast_a", 30, 18, 40, false)  # a faster variant: 10 ticks out of the 22-tick hold
	assert_int(cut.size()).is_equal(30)
	assert_int(cut[0]).is_equal(src[0])
	assert_int(cut[29]).is_equal(src[39])
	assert_array(v.r47_fit(&"p1_cast_a", 20, 18, 40, true)).is_equal(src.slice(0, 20))  # a cut clip plays its first ticks
	var idle: PackedInt32Array = v.r47_fit(&"m_idle", 60, -1, -1, false)  # no hold range: dropped evenly, exactly n
	assert_int(idle.size()).is_equal(60)


func test_a_clip_without_an_ext_loop_breathes_on_its_last_two_drawings_ending_on_the_last() -> void:
	_on([&"r47f_fluid_cloister"])
	var v: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(v)
	var src: PackedInt32Array = v.tickmap(&"m_idle")
	var m: PackedInt32Array = v.r47_fit(&"m_idle", 100, 80, 80, false)
	assert_int(m.size()).is_equal(100)
	assert_int(m[99]).is_equal(src[79])
	assert_int(_longest_run(m.slice(80))).is_less_equal(6)


func test_tickmap_ext_continues_on_the_ext_loop() -> void:
	_on([&"r47f_fluid_hall"])
	var v: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(v)
	var m: PackedInt32Array = v.tickmap_ext(&"p1_cast_a")
	assert_int(m.size()).is_equal(40 + 240)
	assert_int(_longest_run(m.slice(40))).is_less_equal(8)  # the loop turns, it is not one held drawing (r15's own would hold six ticks per drawing)
	assert_bool(v.r47_ext(&"p1_cast_a").size() > 3).is_true()


func test_an_ext_only_clip_keeps_r15_s_tick_map_and_gains_the_loop() -> void:
	_on([&"r47f_fluid_cloister"])
	var v: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(v)
	var base: PackedInt32Array = PackedInt32Array(((DesireVisual.meta_base()["animations"] as Dictionary)["m_hurt"] as Dictionary)["tick_to_frame"] as Array)
	assert_array(v.tickmap(&"m_hurt")).is_equal(base)
	assert_bool(v.is_r47_clip(&"m_hurt")).is_true()
	assert_int(v.r47_ext(&"m_hurt").size()).is_greater(3)
	var m: PackedInt32Array = v.r47_fit(&"m_hurt", 64, 14, 14, false)  # the census's m_hurt: a 14-tick clip outlasted by ~50 ticks
	assert_int(m.size()).is_equal(64)
	assert_array(m.slice(0, 14)).is_equal(base)
	assert_int(_longest_run(m.slice(14))).is_less_equal(8)


func test_a_finished_clip_turns_its_ext_loop_while_it_holds() -> void:
	_on([&"r47f_fluid_hall"])
	var v: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(v)
	v.play(&"p1_cast_a")
	var shown: Array[int] = []
	for i: int in 120:
		v.tick()
		shown.append(v.drawing)
	assert_bool(v.finished).is_true()
	var tail: Array[int] = shown.slice(60)
	var ext: PackedInt32Array = PackedInt32Array(v.r47_ext(&"p1_cast_a"))  # JSON gave floats
	for d: int in tail:
		assert_bool(ext.has(d)).override_failure_message("drawing %d is not in the ext loop" % d).is_true()
	assert_int(Array(tail).max()).is_greater_equal(910)  # a new drawing (the loop's own), not the clip's last one held
	var run: int = 1
	var best: int = 1
	for i: int in range(1, tail.size()):
		run = run + 1 if tail[i] == tail[i - 1] else 1
		best = maxi(best, run)
	assert_int(best).is_less_equal(8)


## The END settle (motion audit STOP): a fast move that stops dead is drawn a few px behind and closes the gap over ~4 ticks; rows OFF never touch the sprites;
## its logic position never moves; a teleport is never settled.
func _drive(parent: Node2D, v: DesireVisual, steps: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for dx: float in steps:
		parent.global_position += Vector2(dx, 0.0)
		v._settle_step()
		out.append(v.body.position)
	return out


func test_the_end_settle_eases_a_dead_stop_and_never_touches_the_start() -> void:
	_on([&"r47f_fluid_hall"])
	var parent: Node2D = auto_free(Node2D.new()) as Node2D
	add_child(parent)
	var v: DesireVisual = DesireVisual.new()
	parent.add_child(v)
	var seen: Array[Vector2] = _drive(parent, v, [0.0, 0.0, 20.0, 20.0, 20.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	assert_vector(seen[0]).is_equal(Vector2.ZERO)
	assert_vector(seen[2]).is_equal(Vector2.ZERO)  # the start: no lag at all
	assert_vector(seen[4]).is_equal(Vector2.ZERO)  # during the travel: exactly the logic position
	assert_vector(seen[5]).is_equal(Vector2(-8.0, 0.0))  # the stop: 8 px behind (half of 20, capped)
	assert_vector(seen[6]).is_equal(Vector2(-4.0, 0.0))
	assert_vector(seen[7]).is_equal(Vector2(-2.0, 0.0))
	assert_vector(seen[8]).is_equal(Vector2(-1.0, 0.0))
	assert_vector(seen[9]).is_equal(Vector2.ZERO)
	assert_int(v.settle_count).is_equal(1)
	assert_vector(parent.global_position).is_equal(Vector2(60.0, 0.0))  # the logic position is the caller's, untouched
	assert_vector(v.glow.position).is_equal(v.body.position)
	parent.global_position = Vector2.ZERO
	var jumps: Array[Vector2] = _drive(parent, v, [0.0, 300.0, 0.0, 0.0])  # a blink: 300 px in one tick, never settled
	for j: Vector2 in jumps:
		assert_vector(j).is_equal(Vector2.ZERO)
	v.free()


func test_rows_off_the_end_settle_does_nothing() -> void:
	DesireVisual.load_assets()
	DesireVisual.r47_refresh()
	var parent: Node2D = auto_free(Node2D.new()) as Node2D
	add_child(parent)
	var v: DesireVisual = DesireVisual.new()
	parent.add_child(v)
	for p: Vector2 in _drive(parent, v, [0.0, 20.0, 20.0, 0.0, 0.0, 0.0]):
		assert_vector(p).is_equal(Vector2.ZERO)
	assert_int(v.settle_count).is_equal(0)
	v.free()


## The first-use read-back of a sheet (25-29 ms each for the extension's two sheets, measured windowed by tools/r47f/warm_probe.gd) happens at the room's load.
func test_the_extension_sheets_are_pre_read_into_the_image_caches_and_dropped_with_them() -> void:
	_on([&"r47f_fluid_hall"])
	var rid: RID = (DesireVisual._x_tex["body"] as Texture2D).get_rid()
	var rid_f: RID = (DesireVisual._x_tex["flash"] as Texture2D).get_rid()
	assert_bool(DrawnOverlap._img_cache.has(rid)).is_true()
	assert_bool(DrawnOverlap._img_cache.has(rid_f)).is_true()
	assert_bool(DesireFinale._span_img.has(rid.get_id())).is_true()
	assert_bool(DesireFinale._span_img.has(rid_f.get_id())).is_true()
	DesireVisual.reset_assets()  # a dropped sheet leaves nothing under a RID the engine may hand to another texture
	assert_bool(DrawnOverlap._img_cache.has(rid)).is_false()
	assert_bool(DesireFinale._span_img.has(rid.get_id())).is_false()


func test_with_the_warm_off_nothing_is_pre_read() -> void:
	DesireVisual.r47_warm = false
	_on([&"r47f_fluid_hall"])
	var rid: RID = (DesireVisual._x_tex["body"] as Texture2D).get_rid()
	var read: bool = DrawnOverlap._img_cache.has(rid)
	DesireVisual.r47_warm = true
	assert_bool(read).is_false()


func test_defaults_all_three_rows_are_on_after_the_lead_s_look() -> void:
	F2Tunables.clear_for_test()
	DesireVisual.reset_assets()
	DesireVisual.register_f2()
	assert_bool(F2Tunables.get_b(&"r47f_fluid_hall", false)).is_true()
	assert_bool(F2Tunables.get_b(&"r47f_fluid_cloister", false)).is_true()
	assert_bool(F2Tunables.get_b(&"r47f_fluid_fall", false)).is_true()
	DesireVisual.load_assets()
	DesireVisual.r47_dir = FIX
	DesireVisual.r47_refresh()
	assert_array(DesireVisual.x_phases).contains_exactly(["hall", "cloister", "fall"])
	# and OFF is Run 37: with all three off nothing is merged
	for r: StringName in [&"r47f_fluid_hall", &"r47f_fluid_cloister", &"r47f_fluid_fall"]:
		F2Tunables.set_value(r, false)
	DesireVisual.r47_refresh()
	assert_array(DesireVisual.x_phases).is_empty()
	assert_bool(is_same(DesireVisual.meta(), DesireVisual.meta_base())).is_true()


## The TRUE FORM's own extension (desire_true: cell 176x168, anchor [73, 156], 8 columns, 72 drawings): merged at set_form(&"true") when the Fall's row is ON.
func test_the_true_form_merges_its_extension_behind_the_fall_row() -> void:
	_on([&"r47f_fluid_fall"])
	var v: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(v)
	assert_bool(v.set_form(&"true")).is_true()
	assert_bool(v.is_r47_clip(&"true_hover")).is_true()
	assert_bool(v.is_r47_clip(&"idle")).is_false()  # only the clips the extension names are replaced
	var base: PackedInt32Array = PackedInt32Array(((DesireVisual._forms[&"true"] as Dictionary)["meta"] as Dictionary)["animations"]["true_hover"]["tick_to_frame"] as Array)
	var m: PackedInt32Array = v.tickmap(&"true_hover")
	assert_int(m.size()).is_equal(base.size())  # the contract's ticks
	assert_int(int(Array(m).max())).is_greater_equal(72)
	v.show_drawing(&"true_hover", 72)  # the first new drawing: column 0 of the extension's first row, a 176x168 cell
	assert_bool(v.body.region_rect == Rect2(0.0, 0.0, 176.0, 168.0)).is_true()
	assert_bool(v.body.texture.resource_path.ends_with("true/desire_r47_true.png")).is_true()
	assert_bool(v.glow.texture.resource_path.ends_with("true/desire_r47_true_glow.png")).is_true()
	v.show_drawing(&"true_hover", 74)
	assert_vector(v.body.region_rect.position).is_equal(Vector2(352.0, 0.0))
	v.show_drawing(&"true_hover", 5)  # one of desire_true's own: its own sheet and columns again
	assert_vector(v.body.region_rect.position).is_equal(Vector2(float((5 % 8) * 176), float((5 / 8) * 168)))
	assert_bool(v.body.texture.resource_path.ends_with("desire_true/desire.png")).is_true()
	assert_bool(v.socket(&"cradle") != v.global_position).is_true()
	v.set_form(&"")  # back to look C: its own sheet, nothing of the true form's extension
	v.show_drawing(&"idle", 103)
	assert_bool(v.body.texture.resource_path.ends_with("desire_r15/desire.png")).is_true()


func test_the_true_form_extension_waits_for_the_fall_row() -> void:
	DesireVisual.load_assets()
	DesireVisual.r47_refresh()  # all three rows OFF (before_test)
	var v: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(v)
	assert_bool(v.set_form(&"true")).is_true()
	assert_bool(v.is_r47_clip(&"true_hover")).is_false()
	F2Tunables.set_value(&"r47f_fluid_fall", true)
	v.set_form(&"")
	assert_bool(v.set_form(&"true")).is_true()  # the row is read at set_form
	assert_bool(v.is_r47_clip(&"true_hover")).is_true()


## A's finding: the ground set is look C's drawing numbers; Run 37 refused the true form's drawings that share a number with an r15 ground drawing (64, 69, 70, 76, 77, 82 ...)
## and showed the previous drawing instead. With the Fall row ON the true form is never grounded; OFF it is exactly Run 37 (the golden's side).
func _ground_number_below_72() -> int:
	for k: Variant in DesireVisual._ground_set.keys():
		if int(k) >= 0 and int(k) < 72 and bool(DesireVisual._ground_set[k]):
			return int(k)
	return -1


func test_the_true_form_is_never_grounded_with_the_fall_row_on() -> void:
	_on([&"r47f_fluid_fall"])
	var look: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(look)
	look.is_ground_drawing(0)  # builds the static ground set from look C, as the Fall does
	var g: int = _ground_number_below_72()
	assert_int(g).is_greater_equal(0)
	var v: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(v)
	v.air_only = true
	assert_bool(v.set_form(&"true")).is_true()
	v.show_drawing(&"true_hover", g)
	assert_int(v.drawing).override_failure_message("true drawing %d was replaced by %d" % [g, v.drawing]).is_equal(g)
	assert_int(v.air_swaps).is_equal(0)
	# the look C body in the air still refuses its own ground drawings
	v.set_form(&"")
	v.show_drawing(&"idle", g)
	assert_int(v.air_swaps).is_greater(0)


func test_with_the_fall_row_off_the_true_form_is_grounded_as_in_run_37() -> void:
	DesireVisual.load_assets()
	DesireVisual.r47_refresh()  # all rows OFF
	var look: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(look)
	look.is_ground_drawing(0)
	var g: int = _ground_number_below_72()
	assert_int(g).is_greater_equal(0)
	var v: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(v)
	v.air_only = true
	assert_bool(v.set_form(&"true")).is_true()
	v.show_drawing(&"true_hover", g)
	assert_int(v.air_swaps).is_greater(0)
