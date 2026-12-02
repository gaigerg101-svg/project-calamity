extends GdUnitTestSuite
## Run 48 lane F: F2 DESIRE > R48 FLINCH (OFF by default). While a landed hit freezes Desire (Actor.add_hitstop: light 5, heavy 8), its frozen
## drawing shakes by whole pixels, 2 -> 0, side to side on the ground and up and down in the Fall; the body's logic position, the freeze's
## length, the drawing and everything after the freeze match the row OFF exactly. Also: the three R48 rows are registered in setup, default OFF.

const ROOM: String = "res://rooms/finale/finale.tscn"

var _hosts: Array[Node] = []
var _room: FinaleRoom = null


## A stand-in owner: an Actor that walks 10 px a tick and ticks its DesireVisual on its own ticks (as Desire does), so the R47 end settle
## fires when the freeze stops it and the flinch must compose with it.
class Host extends Actor:
	var vis: DesireVisual = null

	func _tick() -> void:
		position.x += 10.0
		vis.tick()


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	DesireVisual.reset_assets()
	DesireVisual.register_f2()
	F2Tunables.set_value(DesireVisual.R48_FLINCH_ROW, false)


func after_test() -> void:
	for h: Node in _hosts:
		if is_instance_valid(h):
			h.get_parent().remove_child(h)
			h.free()
	_hosts = []
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	DesireVisual.reset_assets()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## 44 ticks of the stand-in with a light freeze (5) at tick 10 and a heavy one (8) at tick 24, the row ON or OFF; one row per tick.
func _run(on: bool) -> Array[Dictionary]:
	F2Tunables.set_value(DesireVisual.R48_FLINCH_ROW, on)
	await get_tree().process_frame  # both runs add their host outside the physics step (else one ticks once more before the record)
	var h: Host = Host.new()
	h.position = Vector2(200.0, 180.0)
	var v: DesireVisual = DesireVisual.new()
	h.vis = v
	h.add_child(v)
	get_tree().root.add_child(h)
	_hosts.append(h)
	await _wait(2)
	var out: Array[Dictionary] = []
	var x0: float = h.global_position.x
	var tick0: int = h.tick
	for t: int in 44:
		if t == 10:
			h.add_hitstop(5)
		elif t == 24:
			h.add_hitstop(8)
		await get_tree().physics_frame
		out.append({"x": h.global_position.x - x0, "y": h.global_position.y, "tick": h.tick - tick0, "hs": h.hitstop_f, "i": v.drawing,
			"rect": v.body.region_rect, "off": v.body.offset, "flip": v.body.flip_h, "bp": v.body.position, "gp": v.glow.position,
			"fl": v.flinch_off})
	return out


func test_the_shake_is_drawn_only_while_frozen_and_everything_else_matches_off() -> void:
	var off: Array[Dictionary] = await _run(false)
	var on: Array[Dictionary] = await _run(true)
	assert_int(on.size()).is_equal(off.size())
	var frozen: Array[int] = []
	var shake: Array[int] = []
	for t: int in off.size():
		var a: Dictionary = off[t]
		var b: Dictionary = on[t]
		for k: String in ["x", "y", "tick", "hs", "i", "rect", "off", "flip"]:
			assert_bool(a[k] == b[k]).override_failure_message("tick %d: %s OFF %s ON %s" % [t, k, str(a[k]), str(b[k])]).is_true()
		assert_bool((a["fl"] as Vector2i) == Vector2i.ZERO).override_failure_message("OFF drew a shake at tick %d" % t).is_true()
		var d: Vector2 = (b["bp"] as Vector2) - (a["bp"] as Vector2)
		assert_bool(d == Vector2(b["fl"] as Vector2i)).override_failure_message("tick %d: body ON-OFF %s, flinch %s" % [t, str(d), str(b["fl"])]).is_true()
		assert_bool((b["gp"] as Vector2) - (a["gp"] as Vector2) == d).override_failure_message("tick %d: the glow does not follow the body" % t).is_true()
		assert_float(d.y).is_equal(0.0)  # on the ground: side to side only
		var stalled: bool = t > 0 and int(a["tick"]) == int(off[t - 1]["tick"])
		if stalled:
			frozen.append(t)
			shake.append(roundi(d.x))
		else:
			assert_bool(d == Vector2.ZERO).override_failure_message("tick %d is not frozen but ON drew %s" % [t, str(d)]).is_true()
	# the freeze's length is untouched: 5 + 8 stalled ticks, in both runs
	assert_int(frozen.size()).override_failure_message("frozen ticks %s" % str(frozen)).is_equal(13)
	# whole pixels, 2 decaying to 0, + then -, and 0 on each freeze's last tick (the owner's first tick after it sees the unshaken drawing)
	assert_array(shake).is_equal([2, -2, 1, -1, 0, 2, -2, 1, -1, 1, -1, 0, 0])


func test_flinch_px_decays_from_two_to_zero_in_whole_pixels() -> void:
	assert_array([DesireVisual.flinch_px(0, 5), DesireVisual.flinch_px(1, 5), DesireVisual.flinch_px(2, 5), DesireVisual.flinch_px(3, 5),
		DesireVisual.flinch_px(4, 5)]).is_equal([2, -2, 1, -1, 0])
	assert_int(DesireVisual.flinch_px(0, 1)).is_equal(0)
	assert_int(DesireVisual.flinch_px(5, 5)).is_equal(0)
	for n: int in range(1, 30):
		for k: int in n:
			assert_bool(absi(DesireVisual.flinch_px(k, n)) <= DesireVisual.R48_FLINCH_PX).is_true()
		assert_int(DesireVisual.flinch_px(n - 1, n)).is_equal(0)


## The Fall, a real landed hit (Desire._on_hit -> HitFeedback: the freeze and the outline flash): the shake goes up and down, the body stays put,
## the existing outline flash is on for the freeze's first two ticks, and after the freeze nothing is left drawn.
func test_in_the_fall_a_real_hit_shakes_it_up_and_down_and_flashes_its_outline() -> void:
	FinaleRoom.start_checkpoint = 3
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "R48FlinchWorld"
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	var d: DesireFinale = _room.desire
	F2Tunables.set_value(&"desire_ai", false)
	await _wait(6)
	# OFF (Run 47): the freeze, HitFeedback's +-1 px jitter of the whole drawing in x, no flinch offset
	var off: Dictionary = await _hit(d)
	assert_int(int(off["n"])).override_failure_message("the hit did not freeze it (state %s)" % d.state).is_greater(1)
	for o: Vector2i in (off["fl"] as Array):
		assert_bool(o == Vector2i.ZERO).override_failure_message("OFF drew a flinch %s" % str(off["fl"])).is_true()
	assert_bool((off["jit"] as Array).any(func(x: float) -> bool: return absf(x) == 1.0)).override_failure_message("Run 47's jitter: %s" % str(off["jit"])).is_true()
	await _wait(40)
	# ON: the same freeze length, the jitter replaced by the decaying shake, up and down
	F2Tunables.set_value(DesireVisual.R48_FLINCH_ROW, true)
	var on: Dictionary = await _hit(d)
	var n: int = int(on["n"])
	assert_int(n).is_equal(int(off["n"]))
	var fl: Array = on["fl"] as Array
	var flash: Array = on["flash"] as Array
	for x: float in (on["jit"] as Array):
		assert_float(x).override_failure_message("ON: the whole drawing still jitters %s" % str(on["jit"])).is_equal(0.0)
	assert_int(fl.size()).is_equal(n)
	assert_bool(fl[0] == Vector2i(0, 2)).override_failure_message("first frozen tick %s (the Fall: up and down)" % str(fl)).is_true()
	assert_bool(fl[1] == Vector2i(0, -2)).override_failure_message("%s" % str(fl)).is_true()
	for o: Vector2i in fl:
		assert_int(o.x).is_equal(0)
	assert_bool(fl[n - 1] == Vector2i.ZERO).override_failure_message("%s" % str(fl)).is_true()
	assert_bool(bool(flash[0]) and bool(flash[1])).override_failure_message("outline flash on the first two frozen ticks: %s" % str(flash)).is_true()
	assert_bool(bool((off["flash"] as Array)[0]) and bool((off["flash"] as Array)[1])).override_failure_message("OFF flash %s" % str(off["flash"])).is_true()
	await get_tree().physics_frame
	assert_bool(d.visual.flinch_off == Vector2i.ZERO).is_true()
	assert_bool(d.visual._fl_applied == Vector2.ZERO).is_true()
	assert_bool(d.visual.position == (on["base"] as Vector2)).is_true()


## One real landed hit (5-tick freeze asked): per frozen tick the flinch offset, the whole drawing's jitter (its node off its base) and the
## outline flash; Desire's logic position must not move while frozen.
func _hit(d: DesireFinale) -> Dictionary:
	var info: HitInfo = HitInfo.new()
	info.attacker = _room.hero
	info.team = &"hero"
	info.damage = 1
	info.hitstop_f = 5
	var p0: Vector2 = d.global_position
	var base: Vector2 = d.visual.position
	d._on_hit(info)
	var n: int = d.hitstop_f
	var fl: Array = []
	var jit: Array = []
	var flash: Array = []
	for t: int in n:
		await get_tree().physics_frame
		assert_bool(d.global_position == p0).override_failure_message("frozen tick %d: it moved to %s" % [t, str(d.global_position)]).is_true()
		fl.append(d.visual.flinch_off)
		jit.append(d.visual.position.x - base.x)
		flash.append(HitReaction.is_flash_material(d.visual.body.material))
	return {"n": n, "fl": fl, "jit": jit, "flash": flash, "base": base}


func test_the_three_r48_rows_register_in_setup_default_off() -> void:
	# at startup (Loadout's setup, every entry path: the title screen's F2 shows them before any Desire room or camera exists)
	F2Tunables.clear_for_test()
	Loadout.register_f2()
	for id: StringName in [&"r48_lying_breath", &"r48_flinch", &"r48_settle", &"r48m_leopard_stagger"]:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s not registered at startup" % id).is_true()
	# lane M's SNOW BOSS > R48 STAGGER IN-BETWEENS: at startup too, OFF until the lead's look
	assert_bool(bool(F2Tunables.row(&"r48m_leopard_stagger").get("default", true))).is_false()
	assert_bool(F2Tunables.get_b(&"r48m_leopard_stagger", true)).is_false()
	# and by their owners' own setups (a test that clears the table and builds Desire or a camera)
	F2Tunables.clear_for_test()
	DesireVisual.register_f2()
	var cam: PixelCamera = PixelCamera.new()
	var holder: Node2D = Node2D.new()
	holder.add_child(cam)
	get_tree().root.add_child(holder)
	_hosts.append(holder)
	# Run 48 lead: LYING and SETTLE default ON after the lead's look (MIGRATIONS[10]); FLINCH stays OFF (GG keeps the freeze).
	var want: Dictionary = {&"r48_lying_breath": true, &"r48_flinch": false, &"r48_settle": true}
	for id: StringName in want:
		var r: Dictionary = F2Tunables.row(id)
		assert_bool(r.is_empty()).override_failure_message("%s not registered" % id).is_false()
		assert_bool(bool(r.get("default", not want[id]))).override_failure_message("%s default" % id).is_equal(want[id])
		assert_bool(F2Tunables.get_b(id, not want[id])).is_equal(want[id])
	assert_bool(F2Tunables.rows("DESIRE").any(func(x: Dictionary) -> bool: return x["id"] == &"r48_lying_breath")).is_true()
	assert_bool(F2Tunables.rows("DESIRE").any(func(x: Dictionary) -> bool: return x["id"] == &"r48_flinch")).is_true()
	assert_bool(F2Tunables.rows("CAMERA").any(func(x: Dictionary) -> bool: return x["id"] == &"r48_settle")).is_true()
	assert_bool(DesireVisual.lying_breath_on()).is_true()
	assert_bool(DesireVisual.flinch_on()).is_false()
