extends GdUnitTestSuite
## Run 11 A1 (GG 10 Nov: "with the mouse straight out to the right the arrow points and flies downward"; magic: "slight downward angles are
## impossible"). Contract 1 (docs/design/R11_CONTRACTS.md): a bot aims at 36 angles (every 10 degrees round the shot's own origin); the shot
## leaves Aim.origin and its flight angle must be within 2 degrees of the cursor's, for the bow arrow, the magic bolt and the bow laser.
## The flight angle is measured from where the shot really is a few ticks later (so an arrow drop or a swoop would show), the laser from its end point.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0
const R_PX: float = 150.0
const TOL_DEG: float = 2.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroCombat.showcase_only = true
	Inventory.reset_to_defaults()
	if Loadout.has_method(&"reset_to_defaults"):
		Loadout.call(&"reset_to_defaults")
	WeaponTiers.clear_forced()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		_hero.input.mouse_override = null
	F2Tunables.end_test()
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup(weapon: StringName) -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	for n: Node in _lab.find_children("*", "", true, false):  # nothing in the way: dummies and walls would stop the shots early
		if n is StrawDummy or n is TurretDummy:
			(n as Node).process_mode = Node.PROCESS_MODE_DISABLED
			if n is Node2D:
				(n as Node2D).position = Vector2(-5000.0, -5000.0)
	_hero.position = Vector2(320.0, FLOOR_Y - 120.0)  # in the air, high in the room: every angle, down too, has room to fly
	_hero.facing = 1
	_hero.combat.set_option(&"infinite_mana", true)
	_hero.combat.select_weapon(weapon)
	await _wait(6)


## Holds him still in the air (a test rig: gravity off for him) so the 36 shots leave from the same place.
func _pin() -> void:
	_hero.global_position = Vector2(320.0, FLOOR_Y - 120.0)
	_hero.velocity = Vector2.ZERO


func _shot_after(shots0: int) -> Projectile:
	if _hero.combat.shots <= shots0:
		return null
	var best: Projectile = null
	for q: Variant in Projectile._pool:
		if is_instance_valid(q) and (q as Projectile).active and (q as Projectile).team == &"hero" and (q as Projectile).data != null:
			if best == null or (q as Projectile).age < best.age:
				best = q as Projectile
	return best


## One aimed press per angle; returns [worst error, report lines].
func _sweep(weapon: StringName, action: StringName) -> Array:
	var worst: float = 0.0
	var lines: Array[String] = []
	for i: int in 36:
		var ang: float = float(i) * 10.0  # + up, 0 = right
		Projectile.clear_pool()
		_pin()
		var o: Vector2 = Aim.origin(_hero, weapon)
		var cursor: Vector2 = o + Vector2(cos(deg_to_rad(ang)), -sin(deg_to_rad(ang))) * R_PX
		_hero.input.mouse_override = cursor
		await _wait(2)
		_pin()
		var shots0: int = _hero.combat.shots
		Input.action_press(action)
		var p: Projectile = null
		var start: Vector2 = Vector2.ZERO
		var cur_at_fire: Vector2 = cursor
		for t: int in 40:
			_pin()
			_hero.input.mouse_override = cursor
			await _wait(1)
			if t == 2:
				Input.action_release(action)
			p = _shot_after(shots0)
			if p != null:
				start = p.start_pos
				break
		Input.action_release(action)
		if p == null:
			lines.append("%s %3d deg: NO SHOT" % [weapon, int(ang)])
			worst = 999.0
			await _wait(20)
			continue
		var want: float = rad_to_deg((cur_at_fire - start).angle())
		await _wait(4)
		var travelled: Vector2 = p.exact_pos() - start
		var got: float = rad_to_deg(travelled.angle()) if travelled.length() > 4.0 else rad_to_deg(p.vel.angle())
		var err: float = absf(angle_difference(deg_to_rad(want), deg_to_rad(got))) * 180.0 / PI
		worst = maxf(worst, err)
		lines.append("%s %3d deg: want %.1f got %.1f err %.2f (origin %s)" % [weapon, int(ang), -want, -got, err, str(start.round())])
		await _wait(22)
	return [worst, lines]


func test_the_arrow_flies_exactly_at_the_mouse_at_36_angles() -> void:
	await _setup(&"sagitta")
	var r: Array = await _sweep(&"sagitta", &"attack_a")
	print("r11_aim bow arrow: worst error %.2f deg" % float(r[0]))
	assert_float(float(r[0])).override_failure_message("bow arrow off the mouse:\n%s" % "\n".join(r[1] as Array[String])).is_less_equal(TOL_DEG)


func test_the_magic_bolt_flies_exactly_at_the_mouse_at_36_angles() -> void:
	await _setup(&"arcanum")
	var r: Array = await _sweep(&"arcanum", &"attack_a")
	print("r11_aim magic bolt: worst error %.2f deg" % float(r[0]))
	assert_float(float(r[0])).override_failure_message("magic bolt off the mouse:\n%s" % "\n".join(r[1] as Array[String])).is_less_equal(TOL_DEG)


## The laser (the bow's full charge): fired through the same _fire the runner calls, from the bow socket, at 36 cursor angles.
func test_the_laser_goes_exactly_at_the_mouse_at_36_angles() -> void:
	await _setup(&"sagitta")
	var d: AttackData = _hero.combat.attacks.get(&"sagitta_laser") as AttackData
	assert_object(d).is_not_null()
	var worst: float = 0.0
	var lines: Array[String] = []
	for i: int in 36:
		var ang: float = float(i) * 10.0
		_pin()
		var o: Vector2 = Aim.origin(_hero, &"sagitta")
		var cursor: Vector2 = o + Vector2(cos(deg_to_rad(ang)), -sin(deg_to_rad(ang))) * R_PX
		_hero.input.mouse_override = cursor
		await _wait(1)
		_hero.facing = _hero.input.aim_facing()
		o = Aim.origin(_hero, &"sagitta")
		_hero.combat.call(&"_fire", d, o, _hero.facing)
		var b: Beam = _hero.combat.last_beam_node
		var want: float = rad_to_deg((cursor - o).angle())
		var got: float = rad_to_deg((b.end_point - b.origin).angle())
		var err: float = absf(angle_difference(deg_to_rad(want), deg_to_rad(got))) * 180.0 / PI
		worst = maxf(worst, err)
		lines.append("laser %3d deg: err %.2f len %.0f" % [int(ang), err, b.length])
		await _wait(2)
	print("r11_aim laser: worst error %.2f deg" % worst)
	assert_float(worst).override_failure_message("laser off the mouse:\n%s" % "\n".join(lines)).is_less_equal(TOL_DEG)


## The bow layer shows the nearest of its 32 angles to the exact aim: a level mouse shows a level bow (Run 10: the drawing's own step 1, 11 deg down).
func test_a_level_mouse_shows_a_level_bow_and_a_level_arrow() -> void:
	await _setup(&"sagitta")
	_hero.position = Vector2(200.0, FLOOR_Y)
	await _wait(10)
	var o: Vector2 = Aim.origin(_hero, &"sagitta")
	_hero.input.mouse_override = o + Vector2(160.0, 0.0)
	await _wait(2)
	Input.action_press(&"attack_a")
	await _wait(4)
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	assert_bool(v.bow_layer.shown).is_true()
	print("r11_aim origin before the press %s, bow hand %s (hero-local)" % [str(o - _hero.global_position), str(Aim.origin(_hero, &"sagitta") - _hero.global_position)])
	var k: int = int(v.bow_layer.pose["angle_k"])
	assert_int(k - 32 if k > 16 else k).override_failure_message("the bow shows step %d for a level mouse" % k).is_equal(0)
	Input.action_release(&"attack_a")
	await _wait(8)
	var a: Dictionary = _hero.combat.last_aim
	assert_bool(a.is_empty()).is_false()
	var d: Vector2 = a["dir"] as Vector2
	assert_float(absf(rad_to_deg(atan2(-d.y, d.x)))).override_failure_message("level shot flew at %.1f deg" % rad_to_deg(atan2(-d.y, d.x))).is_less(2.0)


func test_aim_fired_is_emitted_with_the_exact_direction() -> void:
	await _setup(&"arcanum")
	var got: Array = []
	var cb: Callable = func(w: StringName, o: Vector2, d: Vector2) -> void: got.append([w, o, d])
	Events.aim_fired.connect(cb)
	_pin()
	var o: Vector2 = Aim.origin(_hero, &"arcanum")
	_hero.input.mouse_override = o + Vector2(150.0, 20.0)  # a slight downward angle (7.6 deg): Run 10 flew it level
	await _wait(2)
	Input.action_press(&"attack_a")
	for t: int in 20:
		_pin()
		await _wait(1)
		if t == 2:
			Input.action_release(&"attack_a")
		if not got.is_empty():
			break
	Events.aim_fired.disconnect(cb)
	assert_bool(got.is_empty()).override_failure_message("no aim_fired").is_false()
	var d: Vector2 = got[0][2] as Vector2
	var elev: float = rad_to_deg(atan2(-d.y, d.x))
	assert_float(elev).override_failure_message("slight down aim flew at %.1f deg" % elev).is_between(-12.0, -3.0)


## Critic b1: "the arrow drawn ON the bow points level while the shot goes down": the nocked arrow and the bow show the nearest of the 32 steps
## to the EXACT aim from the bow hand (at most 5.6 deg off), on every drawing of the draw, at a clearly downward aim (about 20 deg).
func test_the_nocked_arrow_follows_the_exact_aim() -> void:
	await _setup(&"sagitta")
	_hero.position = Vector2(200.0, FLOOR_Y)
	await _wait(10)
	var o: Vector2 = Aim.origin(_hero, &"sagitta")
	_hero.input.mouse_override = o + Vector2(160.0, 58.0)
	await _wait(2)
	Input.action_press(&"attack_a")
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	var seen: int = 0
	for t: int in 6:
		await _wait(1)
		if v.bow_layer.shown and v.bow_layer.arrow.visible:
			seen += 1
			var k: int = int(v.bow_layer.pose["angle_k"])
			k = k - 32 if k > 16 else k
			var want: float = Aim.elev_of(Aim.dir(_hero, &"sagitta"))
			var err: float = absf(-float(k) * 11.25 - want)
			assert_float(err).override_failure_message("nocked arrow step %d (%.1f deg) vs aim %.1f deg" % [k, -float(k) * 11.25, want]).is_less_equal(5.7)
			assert_bool(v.bow_layer.arrow.region_rect == v.bow_layer.bow.region_rect).override_failure_message("arrow and bow on different steps").is_true()
	Input.action_release(&"attack_a")
	assert_int(seen).is_greater(0)
