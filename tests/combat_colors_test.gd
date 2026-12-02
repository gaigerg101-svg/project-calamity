extends GdUnitTestSuite
## Colour meaning (night doc 4.2): a school's ramp step (ferrum, sagitta, arcanum, umbra) appears only in that
## school's own effects. Enemy code and the shared projectile must never draw with one of those steps, so
## crimson means Ferrum, red means dodge, gold means parry. Scans every Color("hex") and Color(r, g, b) literal.

const PALETTE_PATH: String = "res://art/palette.json"
const SCHOOLS: Array[String] = ["ferrum", "sagitta", "arcanum", "umbra"]
const TOLERANCE: int = 3  ## per 8-bit channel: catches 0.6 / 0.11 / 0.24 as ferrum_2 (#9a1d3c)


## School ramp steps as {"#hex": "ferrum_2"}. The only step a school shares with a neutral ramp is umbra_1 = ichor_1
## (#8a4410), which stays allowed. The palette's tell_dodge ramp deliberately reuses #9a1d3c and #ff7a66 (ferrum_2 and
## _4); enemy code must NOT draw with those (night doc 4.2: crimson is Ferrum only), so tell_dodge is not an excuse.
func _school_steps() -> Dictionary:
	var pal: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PALETTE_PATH)) as Dictionary
	var ramps: Dictionary = pal["ramps"] as Dictionary
	var shared: Dictionary = {}
	for h: Variant in ramps["ichor"] as Array:
		shared[String(h).to_lower()] = true
	var out: Dictionary = {}
	for s: String in SCHOOLS:
		var steps: Array = ramps[s] as Array
		for i: int in steps.size():
			var hex: String = String(steps[i]).to_lower()
			if shared.has(hex):
				continue
			out[hex] = "%s_%d" % [s, i + 1]
	return out


func _hex_to_rgb(hex: String) -> Vector3i:
	var c: Color = Color(hex)
	return Vector3i(int(round(c.r * 255.0)), int(round(c.g * 255.0)), int(round(c.b * 255.0)))


## Every colour literal in `src` as {"text": String, "rgb": Vector3i}. HDR floats above 1.0 are emissive, skipped.
func _literals(src: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var hex_re: RegEx = RegEx.new()
	hex_re.compile("Color\\(\\s*\"#?([0-9a-fA-F]{6})\"\\s*\\)")
	for m: RegExMatch in hex_re.search_all(src):
		out.append({"text": m.get_string(0), "rgb": _hex_to_rgb(m.get_string(1))})
	var num_re: RegEx = RegEx.new()
	num_re.compile("Color\\(\\s*([0-9.]+)\\s*,\\s*([0-9.]+)\\s*,\\s*([0-9.]+)\\s*(?:,\\s*[0-9.]+\\s*)?\\)")
	for m: RegExMatch in num_re.search_all(src):
		var r: float = m.get_string(1).to_float()
		var g: float = m.get_string(2).to_float()
		var b: float = m.get_string(3).to_float()
		if r > 1.0 or g > 1.0 or b > 1.0:
			continue
		out.append({"text": m.get_string(0), "rgb": Vector3i(int(round(r * 255.0)), int(round(g * 255.0)), int(round(b * 255.0)))})
	return out


## "ferrum_2" when rgb is within TOLERANCE of a school step, else "".
func _school_match(rgb: Vector3i, steps: Dictionary) -> String:
	for hex: String in steps.keys():
		var s: Vector3i = _hex_to_rgb(hex)
		if absi(s.x - rgb.x) <= TOLERANCE and absi(s.y - rgb.y) <= TOLERANCE and absi(s.z - rgb.z) <= TOLERANCE:
			return String(steps[hex])
	return ""


func _files() -> Array[String]:
	var out: Array[String] = ["res://game/combat/projectile.gd"]
	for f: String in DirAccess.get_files_at("res://game/enemies/"):
		if f.get_extension() == "gd":
			out.append("res://game/enemies/" + f)
	return out


func _expect_match(rgb: Vector3i, steps: Dictionary, want: String) -> void:
	var got: String = _school_match(rgb, steps)
	assert_bool(got == want).override_failure_message("rgb %s matched '%s' (%d chars), wanted '%s'" % [rgb, got, got.length(), want]).is_true()


func test_the_matcher_is_not_vacuous() -> void:
	var steps: Dictionary = _school_steps()
	assert_int(steps.size()).is_greater_equal(12)
	# the two leaks the reviewer found must be caught by the same code that guards the files
	_expect_match(Vector3i(255, 122, 102), steps, "ferrum_4")  # Color("ff7a66")
	var lits: Array[Dictionary] = _literals("x = Color(0.6, 0.11, 0.24) + Color(\"9a1d3c\") + Color(1.0, 0.23, 0.18)")
	assert_int(lits.size()).is_equal(3)
	_expect_match(lits[0]["rgb"] as Vector3i, steps, "ferrum_2")
	_expect_match(lits[1]["rgb"] as Vector3i, steps, "ferrum_2")
	_expect_match(lits[2]["rgb"] as Vector3i, steps, "")  # the dodge red is not Ferrum
	assert_int(_literals("Color(2.2, 2.0, 1.1)").size()).is_equal(0)  # HDR emissive is skipped


func test_no_school_ramp_step_in_enemy_code_or_the_shared_projectile() -> void:
	var steps: Dictionary = _school_steps()
	var seen: int = 0
	var leaks: Array[String] = []
	for path: String in _files():
		var src: String = FileAccess.get_file_as_string(path)
		assert_bool(src.length() > 0).is_true()
		for lit: Dictionary in _literals(src):
			seen += 1
			var hit: String = _school_match(lit["rgb"] as Vector3i, steps)
			if hit != "":
				leaks.append("%s: %s is %s" % [path, lit["text"], hit])
	assert_int(seen).is_greater(20)  # the scan really read the colour literals
	assert_array(leaks).is_empty()
