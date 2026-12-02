extends GdUnitTestSuite
## Run 55 lane N, P0: the Rime Fencer finished (docs/goal54/ENEMY_ATTACKS.md "Part 3 design"; game/enemies/r54/rime_fencer_r54.gd, data/enemies/r54/
## fencer_r54.json; art assets/enemies/fencer_r54 from tools/r55n/fencer55.py: a jointed rig). In the Enemy Hall (key B) behind F2 WORLD > R55 NEW ENEMIES.
##   * the string: thrust1 red -> thrust2 red -> finisher GOLD, the gold blow >= 14 ticks after thrust 2's (RULES_E E3), first tells >= 30;
##   * a REAL perfect parry (F) of the gold finisher staggers it and opens it (RULES_E E1);
##   * every strike carries its smear (the crimson ramp: the finisher's turns gold through EnemyArt.r54_gold_tex), and the sweep's smear lies on the FLOOR
##     (the thing he jumps), read from the sheet's own PNG;
##   * row OFF = no Hall entry, no key, no legend line (Run 54's Hall); the finale and the showcase route never, even with the row ON.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SCENE: String = "res://game/enemies/r54/rime_fencer_r54.tscn"
const SHEET: String = "res://assets/enemies/fencer_r54/fencer_r54.json"
const CRIMSON: Array[int] = [0xff3b2f, 0xff5a5a, 0xe0314a]
var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	F2Tunables.register_r55()
	HeroHud.enabled = false
	R54Scope.force = -1
	R55Scope.force = 0


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R54Scope.force = -1
	R55Scope.force = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _place(dx: float) -> RimeFencer:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	var e: RimeFencer = (load(SCENE) as PackedScene).instantiate() as RimeFencer
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


## The string as played, the hero in reach: [atk id, tell kind, the tick its blow window opened].
func _string(f: RimeFencer, press_at_finisher_tell: int) -> Array:
	var seq: Array = []
	var last_id: StringName = &""
	var t: int = 0
	f.begin_attack(&"thrust1")
	for _i: int in 220:
		if f.state == &"tell" and f.atk_id != last_id:
			last_id = f.atk_id
			seq.append([String(f.atk_id), String(f.tell_kind_now()), -1])
			if f.atk_id == &"finisher" and press_at_finisher_tell >= 0:  # the red thrusts knocked him back: he steps in again, guard-ready, for the gold one
				_hero.invulnerable = false
				_hero.global_position = Vector2(f.global_position.x + float(f.facing) * 30.0, FLOOR_Y)
				_hero.velocity = Vector2.ZERO
		if f.state == &"tell" and f.atk_id == &"finisher" and f.state_f == press_at_finisher_tell:
			Input.action_press(&"parry")
		elif Input.is_action_pressed(&"parry"):
			Input.action_release(&"parry")
		if f.state == &"attack" and not seq.is_empty() and int((seq.back() as Array)[2]) < 0:
			(seq.back() as Array)[2] = t
		if f.state == &"stagger" or (f.state == &"idle" and seq.size() >= 3):
			break
		await _wait(1)
		t += 1
	Input.action_release(&"parry")
	return seq


func test_the_string_is_red_red_gold_and_the_gold_is_spaced() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var f: RimeFencer = _place(40.0)
	await _wait(3)
	f.cooldown_f = 100000
	_hero.invulnerable = true
	var seq: Array = await _string(f, -1)
	assert_int(seq.size()).override_failure_message("three tells: %s" % [seq]).is_equal(3)
	assert_str(String((seq[0] as Array)[0]) + "/" + String((seq[0] as Array)[1])).is_equal("thrust1/red")
	assert_str(String((seq[1] as Array)[0]) + "/" + String((seq[1] as Array)[1])).is_equal("thrust2/red")
	assert_str(String((seq[2] as Array)[0]) + "/" + String((seq[2] as Array)[1])).is_equal("finisher/gold")
	assert_int(int((seq[2] as Array)[2]) - int((seq[1] as Array)[2])).override_failure_message("the gold blow >= 14 ticks after thrust 2's (RULES_E E3)").is_greater_equal(14)
	assert_int(int(f.attack_data(&"thrust1").get("tell_f", 0))).is_greater_equal(30)
	assert_int(int(f.attack_data(&"finisher").get("tell_f", 0))).is_greater_equal(30)
	assert_int(int(f.attack_data(&"sweep").get("tell_f", 0))).is_greater_equal(30)


func test_a_real_perfect_parry_of_the_gold_finisher_staggers_and_opens_it() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var f: RimeFencer = _place(40.0)
	await _wait(3)
	f.cooldown_f = 100000
	_hero.global_position = Vector2(f.global_position.x + 30.0, FLOOR_Y)
	_hero.hp = _hero.max_hp
	_hero.invulnerable = true
	f.facing = 1
	var tf: int = int(f.attack_data(&"finisher").get("tell_f", 30))
	var seq: Array = await _string(f, tf - 4)
	assert_int(f.parried_count).override_failure_message("the gold finisher is parried with F: %s" % [seq]).is_equal(1)
	assert_str(String(f.state)).is_equal("stagger")
	assert_bool(R54EnemyGold.is_open(f)).override_failure_message("open x3 (RULES_E E1)").is_true()


## The extra sheet's clip -> its drawings, read from the PNG on disk (not the import cache), so a re-bake is read as it is.
func _clip_cells(clip: String) -> Array[Image]:
	var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SHEET)) as Dictionary
	var ex: Dictionary = (js["extra"] as Array)[0] as Dictionary
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/enemies/fencer_r54/" + String(ex["png"])))
	img.convert(Image.FORMAT_RGBA8)
	var cw: int = int((ex["cell"] as Array)[0])
	var ch: int = int((ex["cell"] as Array)[1])
	var c: Dictionary = (ex["clips"] as Dictionary)[clip] as Dictionary
	var out: Array[Image] = []
	for i: int in int(c["frames"]):
		out.append(img.get_region(Rect2i(i * cw, int(c["row"]) * ch, cw, ch)))
	return out


## Crimson-ramp pixels of a drawing: [count, the lowest-lying row of them measured up from the anchor (feet) row].
func _crimson(im: Image, anchor_y: int) -> Array:
	var n: int = 0
	var best_up: int = 1000
	for y: int in im.get_height():
		for x: int in im.get_width():
			var c: Color = im.get_pixel(x, y)
			if c.a8 == 0:
				continue
			var rgb: int = (c.r8 << 16) | (c.g8 << 8) | c.b8
			if CRIMSON.has(rgb):
				n += 1
				best_up = mini(best_up, anchor_y - y)
	return [n, best_up]


func test_every_strike_carries_a_smear_and_the_sweeps_lies_on_the_floor() -> void:
	var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SHEET)) as Dictionary
	var ay: int = int((((js["extra"] as Array)[0] as Dictionary)["anchor"] as Array)[1])
	for clip: String in ["thrust_strike", "finisher_strike", "sweep_strike"]:
		var cells: Array[Image] = _clip_cells(clip)
		var a0: Array = _crimson(cells[0], ay)
		var a1: Array = _crimson(cells[1], ay)
		assert_int(int(a0[0])).override_failure_message("%s drawing 0 has its smear" % clip).is_greater_equal(8)
		assert_int(int(a1[0])).override_failure_message("%s drawing 1 has its smear" % clip).is_greater_equal(12)
		if clip == "sweep_strike":
			assert_int(int(a1[1])).override_failure_message("the sweep's smear lies on the floor (<= 3 px above the feet)").is_less_equal(3)
	for clip: String in ["thrust_tell", "finisher_tell", "sweep_tell", "idle"]:
		if clip == "idle":
			continue
		for im: Image in _clip_cells(clip):
			assert_int(int(_crimson(im, ay)[0])).override_failure_message("%s: no smear in a tell (crimson = the blow)" % clip).is_equal(0)


func test_row_off_the_hall_has_no_fencer_no_key_no_legend_line() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, false)
	assert_bool(R55Scope.new_enemies()).is_false()
	assert_str(R55Hall.scene(&"fencer_r54")).is_equal("")
	assert_str(String(R55Hall.kind_for_key(KEY_B))).is_equal("")
	assert_str(R55Hall.legend()).is_equal("")
	var hall: Node = (load("res://rooms/enemies/enemy_hall.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(hall)
	_made.append(hall)
	await _wait(2)
	var e: Variant = hall.call("spawn_enemy", &"fencer_r54", 300.0)
	assert_bool(e == null).override_failure_message("OFF: the hall spawns no fencer (Run 54's Hall)").is_true()


func test_row_on_the_hall_spawns_it_and_never_in_the_finale_or_the_showcase() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	assert_str(String(R55Hall.kind_for_key(KEY_B))).is_equal("fencer_r54")
	assert_bool(R55Hall.legend().contains("FENCER")).is_true()
	var hall: Node = (load("res://rooms/enemies/enemy_hall.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(hall)
	_made.append(hall)
	await _wait(2)
	var e: Variant = hall.call("spawn_enemy", &"fencer_r54", 300.0)
	assert_bool(e is RimeFencer).override_failure_message("ON: B spawns the Rime Fencer").is_true()
	for place: int in [3, 4]:
		R55Scope.force = place
		assert_str(R55Hall.scene(&"fencer_r54")).override_failure_message("place %d: never" % place).is_equal("")
		assert_str(String(R55Hall.kind_for_key(KEY_B))).is_equal("")
