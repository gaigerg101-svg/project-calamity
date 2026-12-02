extends GdUnitTestSuite
## Run 14 lane B: look-ahead while aiming must not shorten a beam that goes to the screen edge. The beam is measured against the camera's real screen
## centre when it fires (HeroCombat._view_rect), so with the view leaned toward the aim it still ends at the edge of what the player sees.

var room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	Loadout.persist = false


func after_test() -> void:
	Input.action_release(&"attack_b")
	if room != null and is_instance_valid(room):
		room.queue_free()
	room = null
	F2Tunables.end_test()


func _fire(lean_on: bool) -> Dictionary:
	room = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(room)
	for i: int in 30:
		await get_tree().physics_frame
	var hero: Hero = room.get_node(^"Hero") as Hero
	var cam: PixelCamera = hero.get_viewport().get_camera_2d() as PixelCamera
	F2Tunables.set_value(PixelCamera.AIM_ROW, 1.0 if lean_on else 0.0)
	HeroCombat.showcase_only = false
	hero.combat.set_slot(&"a", &"arcanum")
	hero.combat.select_weapon(&"arcanum")
	Loadout._rmb["arcanum"] = ""  # in memory only: the base special, the beam
	hero.combat.gain_mana(100.0)
	hero.combat.last_beam_node = null
	hero.input.mouse_override = hero.global_position + Vector2(260.0, -120.0)
	Input.action_press(&"attack_b")
	var out: Dictionary = {}
	for t: int in 120:
		await get_tree().physics_frame
		var b: Beam = hero.combat.last_beam_node
		if b != null and is_instance_valid(b) and b.spec != null and b.spec.attack != null:
			var centre: Vector2 = cam.get_screen_center_position()
			var rect: Rect2 = Rect2(centre - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
			out = {"lean": cam.aim_px, "edge": b.edge, "want": Beam.rect_exit(b.origin, b.dir, rect) + b.spec.edge_pad, "tick": t}
			break
	Input.action_release(&"attack_b")
	hero.input.mouse_override = null
	room.queue_free()
	room = null
	await get_tree().physics_frame
	return out


func test_a_beam_still_reaches_the_screen_edge_with_the_view_leaned() -> void:
	var on: Dictionary = await _fire(true)
	assert_bool(on.is_empty()).override_failure_message("no beam fired with the lean on").is_false()
	print("r14b aim: lean on -> %s" % str(on))
	assert_bool((on["lean"] as Vector2i) != Vector2i.ZERO).override_failure_message("the view did not lean before the beam fired: %s" % str(on)).is_true()
	assert_float(float(on["edge"])).override_failure_message("with the lean the beam is measured %.1f px, the screen edge is %.1f px away" % [float(on["edge"]), float(on["want"])]).is_equal_approx(float(on["want"]), 4.0)
	var off: Dictionary = await _fire(false)
	print("r14b aim: lean off -> %s" % str(off))
	assert_bool(off.is_empty()).is_false()
	assert_bool((off["lean"] as Vector2i) == Vector2i.ZERO).is_true()
	assert_float(float(off["edge"])).is_equal_approx(float(off["want"]), 4.0)
