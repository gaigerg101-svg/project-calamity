extends GdUnitTestSuite
## Run 48 M (REDTEAM 3 + 11): every Run 47 clip that replaces a clip of the Run 17 contract (data/bosses/desire_moves.json: a move's windup / strike /
## recovery `clip` with its `starts` and `hold`) starts a NEW drawing on each of the contract's key ticks, is the contract's length, and carries the
## contract's hold range as its r16.hold (the fight inserts a long move's extra ticks at the contract's hold end, DesireMoves._hold_range -> r47_fit,
## and cuts a short one inside the clip's own hold, tickmap_cut: two different ranges made a long grasp breathe on a half-risen drawing).
## Run 47 shipped five Cloister recover clips off it (grasp 8/42, stoop 40, scythe 6, rain 26/31, shed 6/34/39): tools/r48m/retime.py re-timed them.

var _v: DesireVisual


func before_test() -> void:
	F2Tunables.clear_for_test()
	DesireVisual.reset_assets()
	_v = auto_free(DesireVisual.new()) as DesireVisual
	add_child(_v)


func after_test() -> void:
	DesireVisual.reset_assets()
	F2Tunables.end_test()


## clip -> [ticks, starts, [hold from, hold to] or []], from every {"clip", "starts"} entry of the contract.
static func contract() -> Dictionary:
	var out: Dictionary = {}
	var todo: Array = [JSON.parse_string(FileAccess.get_file_as_string("res://data/bosses/desire_moves.json"))]
	while not todo.is_empty():
		var o: Variant = todo.pop_back()
		if o is Dictionary:
			var d: Dictionary = o as Dictionary
			if d.has("clip") and d.has("starts"):
				var st: Array = d["starts"] as Array
				var t: int = int(d.get("ticks", 0))
				var h: int = int(d.get("hold", -1))
				var hr: Array = []
				if h >= 0 and h < st.size():
					hr = [int(st[h]), int(st[h + 1]) if h + 1 < st.size() else t]
				out[String(d["clip"])] = [t, st, hr]
			for v: Variant in d.values():
				todo.append(v)
		elif o is Array:
			todo.append_array(o as Array)
	return out


func test_every_run47_clip_of_the_contract_starts_a_drawing_on_each_key_tick_and_holds_where_the_contract_holds() -> void:
	var con: Dictionary = contract()
	assert_int(con.size()).is_greater(40)
	var anims: Dictionary = DesireVisual.meta().get("animations", {}) as Dictionary
	var checked: int = 0
	for clip: String in con.keys():
		var a: Dictionary = anims.get(clip, {}) as Dictionary
		if not bool(a.get("r47", false)):
			continue
		checked += 1
		var want: Array = con[clip] as Array
		var m: PackedInt32Array = _v.tickmap(StringName(clip))
		assert_int(m.size()).override_failure_message("%s is %d ticks, the contract says %d" % [clip, m.size(), int(want[0])]).is_equal(int(want[0]))
		for s: Variant in want[1] as Array:
			var k: int = int(s)
			if k > 0 and k < m.size():
				assert_bool(m[k] != m[k - 1]).override_failure_message("%s: no new drawing on the contract's key tick %d" % [clip, k]).is_true()
		var hr: Array = want[2] as Array
		if not hr.is_empty():
			var hold: Array = []
			for hv: Variant in (_v.clip_keys(StringName(clip)).get("hold", []) as Array):
				hold.append(int(hv))  # JSON numbers arrive as floats
			assert_str(str(hold)).override_failure_message("%s: r16.hold %s is not the contract's hold range %s" % [clip, str(hold), str(hr)]).is_equal(str(hr))
	assert_int(checked).override_failure_message("no Run 47 clip of the contract is merged (the fluid rows are ON by default)").is_greater_equal(6)
