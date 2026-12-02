extends GdUnitTestSuite
## Run 62 lane B (the lead's walk 1: Rimefang's entrance held him 27.9 s without control, the route's longest wait): with STORY > R62 NO DIALOGUE
## ON its FIRST play runs data/beats/rimefang_entrance.json `r62_steps` (Entrance46 passes ctx steps_key; Beats honours it on a first play only).
## Pins the list's shape: under 8 s of waits, the room's state marks first (dark, heavy, crack: the ice and the spur hook the fight uses), then the
## eyes, the reveal, the roar, the name, the fight, control back last; and that the full `steps` and the later `short` are unchanged in role.

const PATH: String = "res://data/beats/rimefang_entrance.json"


func _def() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(PATH)) as Dictionary


func _marks(steps: Array) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for v: Variant in steps:
		var s: Dictionary = v as Dictionary
		if String(s.get("op", "")) == "mark":
			out.append(String(s.get("name", "")))
	return out


func _wait_ticks(steps: Array) -> int:
	var n: int = 0
	for v: Variant in steps:
		var s: Dictionary = v as Dictionary
		if String(s.get("op", "")) == "wait":
			n += int(s.get("f", 0))
	return n


func test_the_short_first_entrance_keeps_its_best_seconds() -> void:
	var d: Dictionary = _def()
	assert_bool(d.has("r62_steps")).is_true()
	var st: Array = d["r62_steps"] as Array
	assert_int(_wait_ticks(st)).override_failure_message("r62_steps waits %d ticks (the brief: 6-8 s)" % _wait_ticks(st)).is_less_equal(480)
	assert_array(Array(_marks(st))).contains_exactly(["dark", "heavy", "crack", "eyes", "reveal", "roar", "name", "fight"])
	for v: Variant in st:  # the pan to her never whips: R54's pan peak (a 30-tick pan moved the view 31 px a tick in the den)
		var ps: Dictionary = v as Dictionary
		if String(ps.get("op", "")) == "pan" and String(ps.get("target", "")) == "boss":
			assert_int(int(ps.get("f", 0))).is_greater_equal(90)
	var first: Dictionary = st[0] as Dictionary
	var last: Dictionary = st[st.size() - 1] as Dictionary
	assert_str(String(first.get("op", ""))).is_equal("control")
	assert_bool(bool(first.get("on", true))).is_false()
	assert_str(String(last.get("op", ""))).is_equal("control")
	assert_bool(bool(last.get("on", false))).is_true()


func test_the_full_entrance_and_the_later_short_are_kept() -> void:
	var d: Dictionary = _def()
	assert_int(_wait_ticks(d["steps"] as Array)).override_failure_message("NO DIALOGUE OFF keeps Run 61's full entrance").is_greater(1400)
	assert_array(Array(_marks(d["short"] as Array))).contains_exactly(["short", "fight"])
	assert_str(String(d.get("later", ""))).is_equal("short")
