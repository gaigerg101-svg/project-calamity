extends GdUnitTestSuite
## Run 48 lane F (Run 47 NEXT 11): the ON-side twins of two pinned suites. r16_b_true_form_test and r19b_step0_test pin Run 37's sheets and set
## the R47 FLUID rows OFF; what GG plays has them ON (the default). These cases run with the rows at their defaults (ON) and read the expected
## drawings from the BUILT extension (assets/bosses/desire_r47/desire_r47.json and true/desire_r47_true.json) merged over the base sheet, never
## from the visual's own tables: the true form plays the extension's true clips, the counts and holds hold, and under the form lock no monster
## or winged clip of the MERGED sheet ever shows a tall-only drawing.

const X_JSON: String = "res://assets/bosses/desire_r47/desire_r47.json"
const X_TRUE_JSON: String = "res://assets/bosses/desire_r47/true/desire_r47_true.json"
const R15_JSON: String = "res://assets/bosses/desire_r15/desire.json"
const TRUE_JSON: String = "res://assets/bosses/desire_true/desire.json"

var _v: DesireVisual = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	DesireVisual.register_f2()  # the R47 FLUID rows at their defaults: ON (the lead's look, Run 47)
	DesireVisual.reset_assets()
	_v = auto_free(DesireVisual.new()) as DesireVisual
	add_child(_v)


func after_test() -> void:
	DesireVisual.reset_assets()
	F2Tunables.end_test()


func _json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}


## The merged clip table: the base sheet's animations, the extension's clips of `phases` replacing theirs.
func _merged(base_path: String, ext_path: String, phases: Array) -> Dictionary:
	var anims: Dictionary = (_json(base_path).get("animations", {}) as Dictionary).duplicate()
	var ext: Dictionary = _json(ext_path)
	var ea: Dictionary = ext.get("animations", {}) as Dictionary
	for ph: Variant in phases:
		for c: Variant in ((ext.get("phases", {}) as Dictionary).get(String(ph), []) as Array):
			if ea.has(String(c)):
				anims[String(c)] = ea[String(c)]
	return anims


func _distinct(a: Array) -> Dictionary:
	var d: Dictionary = {}
	for v: Variant in a:
		d[int(v)] = true
	return d


func test_the_rows_are_on_and_the_extension_is_built() -> void:
	for r: StringName in [&"r47f_fluid_hall", &"r47f_fluid_cloister", &"r47f_fluid_fall"]:
		assert_bool(F2Tunables.get_b(r, false)).override_failure_message("%s is not ON by default" % r).is_true()
	assert_bool(FileAccess.file_exists(X_JSON)).override_failure_message("the built extension is missing (the lead's atlas build)").is_true()
	assert_bool(FileAccess.file_exists(X_TRUE_JSON)).is_true()
	assert_array(DesireVisual.x_phases).contains(["hall", "cloister", "fall"])


## The twin of r16_b_true_form_test's first case, ON: the true form swaps in, its clips are the extension's (counts from the built json),
## no drawing is held more than 6 ticks, the catch keeps look C's 30 ticks, a look C name hovers, and it swaps back.
func test_on_the_true_form_plays_the_extensions_true_clips() -> void:
	var look_c_cell: Vector2i = _v.cell()
	assert_bool(_v.set_form(&"true")).is_true()
	assert_vector(Vector2(_v.cell())).is_equal(Vector2(176.0, 168.0))
	var ext: Dictionary = _json(X_TRUE_JSON)
	var true_phase: Array = (ext.get("phases", {}) as Dictionary).get("true", []) as Array
	assert_int(true_phase.size()).override_failure_message("the true extension has no clips").is_greater(0)
	var merged: Dictionary = _merged(TRUE_JSON, X_TRUE_JSON, ["true"])
	for clip: StringName in [&"idle", &"true_hover", &"true_form_shift", &"true_reach", &"true_reach_hold", &"catch", &"broken", &"final_pose", &"set_amber", &"shatter"]:
		assert_bool(_v.has_anim(clip)).override_failure_message("no clip %s on the true form" % clip).is_true()
	for clip2: StringName in [&"true_form_shift", &"idle", &"true_reach", &"set_amber", &"shatter"]:
		var want: Dictionary = _distinct((merged[String(clip2)] as Dictionary)["tick_to_frame"] as Array)
		var m: PackedInt32Array = _v.tickmap(clip2)
		var seen: Dictionary = {}
		var run: int = 0
		for i: int in m.size():
			seen[m[i]] = true
			run = run + 1 if i > 0 and m[i] == m[i - 1] else 1
			assert_int(run).override_failure_message("%s holds a drawing %d ticks" % [clip2, run]).is_less_equal(6)
		assert_int(seen.size()).override_failure_message("%s plays %d drawings, the merged sheet has %d" % [clip2, seen.size(), want.size()]).is_equal(want.size())
		for k: Variant in want.keys():
			assert_bool(seen.has(int(k))).override_failure_message("%s never shows drawing %d" % [clip2, int(k)]).is_true()
		if true_phase.has(String(clip2)):
			var base: int = int(ext.get("base", -1))
			assert_bool(seen.keys().any(func(x: Variant) -> bool: return int(x) >= base)).override_failure_message("%s shows no extension drawing (ON)" % clip2).is_true()
	assert_bool(_v.is_loop(&"idle")).is_true()
	assert_int(_v.anim_ticks(&"catch")).is_equal(30)
	assert_bool(_v.has_anim(&"lunge_windup")).is_false()
	_v.play(&"tumble")
	assert_str(String(_v.anim)).is_equal("idle")
	assert_bool(_v.set_form(&"")).is_true()
	assert_vector(Vector2(_v.cell())).is_equal(Vector2(look_c_cell))
	assert_bool(_v.has_anim(&"lunge_windup")).is_true()


## The twin of r19b_step0_test's form check, ON: every clip of the MERGED sheet has a form tag and no monster or winged clip uses a tall-only
## drawing (the extension's own tall list included), outside the listed upright drawings.
func test_on_no_monster_or_winged_clip_of_the_merged_sheet_uses_a_tall_drawing() -> void:
	var merged: Dictionary = _merged(R15_JSON, X_JSON, ["hall", "cloister", "fall"])
	var ext: Dictionary = _json(X_JSON)
	var x_tall: Dictionary = _distinct(ext.get("tall_only", []) as Array)
	var upright: Dictionary = _distinct(DesireVisual.form_data().get("upright_in_monster", []) as Array)
	var bad: Array[String] = []
	var n_ext: int = 0
	for k: Variant in merged.keys():
		var c: StringName = StringName(String(k))
		var f: String = DesireVisual.form_of(c)
		if not f in ["tall", "transition", "monster", "winged"]:
			bad.append("%s: '%s'" % [c, f])
		if f in ["monster", "winged"]:
			for v: Variant in ((merged[k] as Dictionary)["tick_to_frame"] as Array):
				var i: int = int(v)
				if i >= int(ext.get("base", 1 << 30)):
					n_ext += 1
				if (DesireVisual.is_tall_only(i) or x_tall.has(i)) and not upright.has(i):
					bad.append("%s uses tall drawing %d" % [c, i])
	assert_int(n_ext).override_failure_message("no monster or winged clip plays an extension drawing: the merge did not happen").is_greater(0)
	assert_int(bad.size()).override_failure_message("%s" % [bad.slice(0, 10)]).is_equal(0)


## The twin of r19b_step0_test's locked-visual case, ON: under the monster lock every tall clip is swapped and no tall drawing shows,
## tick by tick, with the extension merged.
func test_on_a_locked_visual_swaps_every_tall_clip_and_drawing() -> void:
	await get_tree().physics_frame
	assert_bool(DesireVisual.x_phases.is_empty()).override_failure_message("rows ON but nothing merged").is_false()
	_v.transformed = true
	_v.form_lock = &"monster"
	var ext_seen: int = 0
	var base: int = int(_json(X_JSON).get("base", 1 << 30))
	for c: StringName in [&"idle", &"p1_idle", &"hurt", &"drift", &"stalk", &"p1_stagger", &"turn", &"m_hurt", &"crawl", &"m_windup"]:
		_v.play(c)
		assert_str(DesireVisual.form_of(_v.anim)).override_failure_message("%s played as %s" % [c, _v.anim]).is_equal("monster")
		for i: int in 30:
			_v.tick()
			if _v.drawing >= base:
				ext_seen += 1
			assert_bool(DesireVisual.is_tall_only(_v.drawing)).override_failure_message("%s showed tall drawing %d" % [c, _v.drawing]).is_false()
	assert_int(ext_seen).override_failure_message("the monster never showed an extension drawing (ON)").is_greater(0)
	_v.show_drawing(&"p1_idle", _v.tickmap(&"p1_idle")[0])
	assert_bool(DesireVisual.is_tall_only(_v.drawing)).is_false()
