extends GdUnitTestSuite
## Run 55 lane N: the Wire Sapper (docs/goal54/ENEMY_ATTACKS.md "Run 55"; game/enemies/r55/wire_sapper_r55.gd, data/enemies/r55/sapper_r55.json;
## art assets/enemies/sapper_r55 from tools/r55n/sapper55.py). Role gap 3: the LOW sweep you jump.
##   * the sweep is red, its tell >= 30, its blow lies along the floor (the rect's top <= 8 px above his feet) and its smear lies on the floor;
##   * a REAL jump over it (jump pressed in the tell's last ticks) takes no hit; standing still takes it;
##   * close in it lunges (red); the Hall: row OFF = no M key, row ON = M spawns it; never in the finale or the showcase route.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SCENE: String = "res://game/enemies/r55/wire_sapper_r55.tscn"
const SHEET: String = "res://assets/enemies/sapper_r55/sapper_r55.json"
const CRIMSON: Array[int] = [0xff3b2f, 0xff5a5a, 0xe0314a]
var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	F2Tunables.register_r55()
	HeroHud.enabled = false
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
	R55Scope.force = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _place(dx: float) -> WireSapper:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	var e: WireSapper = (load(SCENE) as PackedScene).instantiate() as WireSapper
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


## Runs one sweep with the hero at 56 px; jump_at >= 0 presses jump at that tell tick. Returns the hp he lost.
func _one_sweep(jump_at: int) -> int:
	var s: WireSapper = _place(56.0)
	await _wait(3)
	_hero.hp = _hero.max_hp
	_hero.invulnerable = false
	s.cooldown_f = 0
	s.begin_attack(&"sweep")
	var hp0: int = _hero.hp
	var tf: int = int(s.attack_data(&"sweep").get("tell_f", 34))
	for _i: int in tf + 30:
		if s.state == &"tell" and s.state_f == jump_at:
			Input.action_press(&"jump")
		if s.state != &"tell" and Input.is_action_pressed(&"jump") and s.state_f > 8:
			Input.action_release(&"jump")
		await _wait(1)
	Input.action_release(&"jump")
	return hp0 - _hero.hp


func test_the_sweep_is_red_low_and_its_smear_lies_on_the_floor() -> void:
	var d: Dictionary = IchorEnemy.load_data(&"sapper_r55")
	var sw: Dictionary = (d["attacks"] as Dictionary)["sweep"] as Dictionary
	assert_str(String(sw["tell"])).is_equal("red")
	assert_int(int(sw["tell_f"])).is_greater_equal(30)
	var r: Array = sw["rect"] as Array
	assert_float(float(r[1])).override_failure_message("the blow's top <= 8 px above his feet").is_greater_equal(-8.0)
	assert_float(float(r[1]) + float(r[3])).is_less_equal(1.0)
	var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SHEET)) as Dictionary
	var ex: Dictionary = (js["extra"] as Array)[0] as Dictionary
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/enemies/sapper_r55/" + String(ex["png"])))
	img.convert(Image.FORMAT_RGBA8)
	var cw: int = int((ex["cell"] as Array)[0])
	var ch: int = int((ex["cell"] as Array)[1])
	var ay: int = int((ex["anchor"] as Array)[1])
	var c: Dictionary = (ex["clips"] as Dictionary)["sweep_strike"] as Dictionary
	var cell: Image = img.get_region(Rect2i(cw, int(c["row"]) * ch, cw, ch))
	var n: int = 0
	var lowest_up: int = 1000
	for y: int in cell.get_height():
		for x: int in cell.get_width():
			var px: Color = cell.get_pixel(x, y)
			if px.a8 > 0 and CRIMSON.has((px.r8 << 16) | (px.g8 << 8) | px.b8):
				n += 1
				lowest_up = mini(lowest_up, ay - y)
	assert_int(n).override_failure_message("the sweep's strike drawing carries its smear").is_greater_equal(10)
	assert_int(lowest_up).override_failure_message("the smear lies on the floor").is_less_equal(2)


func test_standing_still_takes_the_sweep() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var lost: int = await _one_sweep(-1)
	assert_int(lost).override_failure_message("standing in it costs a hit").is_greater_equal(1)


func test_a_real_jump_over_the_sweep_takes_no_hit() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var tf: int = int(IchorEnemy.load_data(&"sapper_r55")["attacks"]["sweep"]["tell_f"])
	var lost: int = await _one_sweep(tf - 6)
	assert_int(lost).override_failure_message("jumped: no hit").is_equal(0)


func test_close_in_it_lunges_red() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var s: WireSapper = _place(30.0)
	await _wait(3)
	_hero.invulnerable = true
	var first: StringName = &""
	for _i: int in 90:
		_hero.global_position.x = 0.0
		if s.state == &"tell" and first == &"":
			first = s.atk_id
			assert_str(String(s.tell_kind_now())).is_equal("red")
		await _wait(1)
	assert_str(String(first)).is_equal("lunge")


func test_the_hall_row_off_has_no_sapper_row_on_spawns_it_never_the_finale() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, false)
	assert_str(String(R55Hall.kind_for_key(KEY_M))).is_equal("")
	var hall: Node = (load("res://rooms/enemies/enemy_hall.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(hall)
	_made.append(hall)
	await _wait(2)
	assert_bool(hall.call("spawn_enemy", &"sapper_r55", 300.0) == null).is_true()
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	assert_bool(hall.call("spawn_enemy", &"sapper_r55", 300.0) is WireSapper).override_failure_message("ON: M spawns the Wire Sapper").is_true()
	for place: int in [3, 4]:
		R55Scope.force = place
		assert_str(R55Hall.scene(&"sapper_r55")).is_equal("")
