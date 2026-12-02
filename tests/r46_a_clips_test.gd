extends GdUnitTestSuite
## Run 46 lane A: RimefangClips, the clip contract (assets/bosses/rimefang_r46/<id>.png + .json).
##   * every shipped clip loads: frames == strip width / cell, one hold per frame (>= 1), events inside the clip and in order
##     (tell_end <= strike_on <= strike_off <= recover_end), the total equals the sum of the holds;
##   * every socket of every frame sits ON a drawn body pixel (alpha > 0) or within 1 px of one (the ride's anchor must stay on
##     the drawn back; red team 6);
##   * frame_at walks the holds; frame_warped puts the tell, strike and recover frames inside their own tick windows at both tempos;
##   * a missing clip is {} (callers fall back to Run 45).


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r49_rig_anim", false)  # R49: this suite reads Run 46 / 47's clips; the rig twins have their own suite (r49_r_*)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, false)  # R50: Run 50's twins (rimefang_r50) have their own suite (r50_r_frames_test); this one pins the clips before them
	RimefangClips.clear_cache()


func after_test() -> void:
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func test_every_clip_loads_with_a_sane_contract() -> void:
	var ids: PackedStringArray = RimefangClips.ids()
	assert_bool(ids.has("pounce")).is_true()
	for id: String in ids:
		var c: Dictionary = RimefangClips.clip(StringName(id))
		assert_bool(c.is_empty()).override_failure_message(id + " failed to load").is_false()
		var tex: Texture2D = c["texture"]
		var cell: Vector2i = c["cell"]
		assert_int(int(c["frames"])).override_failure_message(id + ": frames vs strip").is_equal(tex.get_width() / cell.x)
		var holds: PackedInt32Array = c["holds"]
		assert_int(holds.size()).is_equal(int(c["frames"]))
		var tot: int = 0
		for h: int in holds:
			assert_int(h).is_greater_equal(1)
			tot += h
		assert_int(int(c["total"])).is_equal(tot)
		var ev: Dictionary = c["events"]
		assert_bool(int(ev[&"tell_end"]) <= int(ev[&"strike_on"]) and int(ev[&"strike_on"]) <= int(ev[&"strike_off"]) and int(ev[&"strike_off"]) <= int(ev[&"recover_end"])) \
			.override_failure_message(id + ": events out of order " + str(ev)).is_true()


func test_every_socket_sits_on_the_drawn_body() -> void:
	for id: String in RimefangClips.ids():
		var c: Dictionary = RimefangClips.clip(StringName(id))
		var img: Image = (c["texture"] as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		var cell: Vector2i = c["cell"]
		var socks: Array = c["sockets"]
		for f: int in int(c["frames"]):
			for k: StringName in RimefangClips.SOCKETS:
				var p: Vector2 = (socks[f] as Dictionary)[k]
				var ok: bool = false
				for dy: int in range(-1, 2):
					for dx: int in range(-1, 2):
						var x: int = f * cell.x + int(p.x) + dx
						var y: int = int(p.y) + dy
						if x >= f * cell.x and x < (f + 1) * cell.x and y >= 0 and y < cell.y and img.get_pixel(x, y).a > 0.0:
							ok = true
				assert_bool(ok).override_failure_message("%s frame %d socket %s at %s is off the body" % [id, f, k, p]).is_true()


func test_no_parry_gold_on_the_body() -> void:
	# gold (#ffc934 / #fff08a) is the parry's colour only (GG): no Rimefang strip carries it, except a *_gold variant
	var golds: Array[Color] = [Color8(0xff, 0xc9, 0x34), Color8(0xff, 0xf0, 0x8a)]
	for id: String in RimefangClips.ids():
		if id.ends_with("_gold"):
			continue
		var img: Image = (RimefangClips.clip(StringName(id))["texture"] as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		var n: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.0:
					for g: Color in golds:
						if absf(c.r - g.r) < 0.003 and absf(c.g - g.g) < 0.003 and absf(c.b - g.b) < 0.003:
							n += 1
		assert_int(n).override_failure_message("%s: %d px of the parry gold" % [id, n]).is_equal(0)


func test_frame_at_and_warp() -> void:
	var c: Dictionary = RimefangClips.clip(&"pounce")
	var holds: PackedInt32Array = c["holds"]
	assert_int(RimefangClips.frame_at(c, 0)).is_equal(0)
	assert_int(RimefangClips.frame_at(c, holds[0])).is_equal(1)
	assert_int(RimefangClips.frame_at(c, int(c["total"]) + 50)).is_equal(int(c["frames"]) - 1)
	var ev: Dictionary = c["events"]
	for tempo: Array in [[32, 16, 28], [18, 16, 28]]:
		var tell: int = tempo[0]
		var strike: int = tempo[1]
		var rec: int = tempo[2]
		assert_int(RimefangClips.frame_warped(c, 0, tell, strike, rec)).is_equal(0)
		assert_int(RimefangClips.frame_warped(c, tell - 1, tell, strike, rec)).is_less(int(ev[&"tell_end"]))
		assert_int(RimefangClips.frame_warped(c, tell, tell, strike, rec)).is_equal(int(ev[&"tell_end"]))
		var s_end: int = RimefangClips.frame_warped(c, tell + strike - 1, tell, strike, rec)
		assert_bool(s_end >= int(ev[&"strike_on"]) and s_end < int(ev[&"strike_off"])).is_true()
		assert_int(RimefangClips.frame_warped(c, tell + strike, tell, strike, rec)).is_equal(int(ev[&"strike_off"]))
		assert_int(RimefangClips.frame_warped(c, tell + strike + rec + 10, tell, strike, rec)).is_equal(int(c["frames"]) - 1)


func test_ranges_pass_through() -> void:
	# "hold" / "recock" reach the caller as [a, b] frame indices inside the clip (F loops them)
	var found: int = 0
	for id: String in RimefangClips.ids():
		var c: Dictionary = RimefangClips.clip(StringName(id))
		for k: String in ["hold", "recock"]:
			if c.has(k):
				var r: Array = c[k]
				found += 1
				assert_bool(int(r[0]) <= int(r[1]) and int(r[1]) < int(c["frames"])).override_failure_message(id + " " + k).is_true()
	var roar: Dictionary = RimefangClips.clip(&"roar")
	if not roar.is_empty():
		assert_bool(roar.has("hold")).is_true()
	assert_int(found).is_greater(0)


func test_missing_clip_is_empty() -> void:
	assert_bool(RimefangClips.clip(&"no_such_clip").is_empty()).is_true()
	assert_bool(RimefangClips.has_clip(&"no_such_clip")).is_false()


func test_socket_mirrors_with_the_origin() -> void:
	var c: Dictionary = RimefangClips.clip(&"pounce")
	var r: Vector2 = RimefangClips.socket(c, 0, &"mouth", false)
	var l: Vector2 = RimefangClips.socket(c, 0, &"mouth", true)
	assert_float(r.x).is_greater(0.0)  # the snout is ahead of the body's centre when facing right
	assert_float(l.x).is_equal(-r.x)
	assert_float(l.y).is_equal(r.y)
	assert_float(r.y).is_less(0.0)  # above the feet line
