extends GdUnitTestSuite
## Run 62 lane H (GG live 16:22 "is the headmaster fully animated??"): the Headmaster's second rig pass (tools/r62h/rig62h.py) changes DRAWINGS
## only. Tick by tick at B's spans (and each loop's holds) the hurtbox (info.body: body_rect() is the hurtbox) and the lantern point (info.lantern:
## the glint mark and the shots leave from it) are exactly Run 60's (tools/r62h/run60_headmaster.json = main's sheet meta before this pass), so the
## three claims read on 24 fights cannot move; every clip keeps its loop flag; the new folds hold no drawing over 12 ticks; the kneel and the death
## are folds (>= 10 drawings) and the crook no longer vanishes in the kneel (crook pixels in every kneel drawing). Reads no row (art only).

const OLD_JSON: String = "res://tools/r62h/run60_headmaster.json"
const SPANS: Dictionary = {&"reap": 46, &"reap_strike": 8, &"sweep_rec": 34, &"raise": 44, &"slam": 8, &"strike": 8, &"slam_rec": 34, &"cast": 42,
	&"cast_red": 42, &"release": 8, &"release_red": 10, &"cast_rec": 30, &"blink": 12, &"kneel": 60, &"parried": 60}
const LOOP_TICKS: int = 120


func before_test() -> void:
	R59RigArt.reset_rig_for_test()


func after_test() -> void:
	R59RigArt.reset_rig_for_test()


func _old() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(OLD_JSON)) as Dictionary


func _cell_at(frames: Array, holds: Array, loop: bool, span: int, t: int) -> int:
	if span > 0:
		return int(frames[clampi(t * frames.size() / span, 0, frames.size() - 1)])
	var hs: Array[int] = []
	for i: int in frames.size():
		hs.append(int(holds[i]) if i < holds.size() else 6)
	var total: int = 0
	for h: int in hs:
		total += h
	var tt: int = posmod(t, total) if loop else mini(t, total - 1)
	var acc: int = 0
	for i: int in hs.size():
		acc += hs[i]
		if tt < acc:
			return int(frames[i])
	return int(frames[frames.size() - 1])


func test_hurtbox_and_lantern_unchanged_per_tick() -> void:
	var old: Dictionary = _old()
	var new_r: Dictionary = R59RigArt.rig()
	assert_bool(new_r.is_empty()).override_failure_message("the rig sheet did not load").is_false()
	var new_clips: Dictionary = new_r["clips"] as Dictionary
	var old_clips: Dictionary = old["clips"] as Dictionary
	var checked: int = 0
	for k: Variant in old_clips.keys():
		var nm: StringName = StringName(String(k))
		if nm.begins_with("death") or nm.begins_with("plea"):
			continue  # the kill and the plea: the hurtbox is off in both states (B's _place_box)
		assert_bool(new_clips.has(nm)).override_failure_message("clip %s lost" % nm).is_true()
		var oc: Dictionary = old_clips[k] as Dictionary
		var nc: Dictionary = new_clips[nm] as Dictionary
		var base: StringName = StringName(String(nm).trim_suffix("_p2"))
		var span: int = int(SPANS.get(base, 0))
		var n_t: int = span if span > 0 else LOOP_TICKS
		for t: int in n_t:
			var oi: Dictionary = (old["info"] as Array)[_cell_at(oc["frames"] as Array, oc.get("holds", []) as Array, bool(oc["loop"]), span, t)] as Dictionary
			var ni: Dictionary = (new_r["info"] as Array)[_cell_at(nc["frames"] as Array, nc["holds"] as Array, bool(nc["loop"]), span, t)] as Dictionary
			assert_str(str(ni.get("body"))).override_failure_message("%s t%d hurtbox %s, was %s" % [nm, t, str(ni.get("body")), str(oi.get("body"))]).is_equal(str(oi.get("body")))
			assert_str(str(ni.get("lantern"))).override_failure_message("%s t%d lantern %s, was %s" % [nm, t, str(ni.get("lantern")), str(oi.get("lantern"))]).is_equal(str(oi.get("lantern")))
			checked += 1
		assert_bool(bool(nc["loop"])).override_failure_message("%s loop flag" % nm).is_equal(bool(oc["loop"]))
	assert_int(checked).is_greater(1000)


func test_folds_and_holds() -> void:
	var clips: Dictionary = R59RigArt.rig()["clips"] as Dictionary
	var kn: Array = (clips[&"kneel"] as Dictionary)["frames"] as Array
	assert_int(kn.size()).override_failure_message("the kneel is %d drawings" % kn.size()).is_greater_equal(10)
	assert_int(int(ceil(60.0 / float(kn.size())))).is_less_equal(12)
	var de: Dictionary = clips[&"death"] as Dictionary
	assert_int((de["frames"] as Array).size()).is_greater_equal(8)
	for h: Variant in de["holds"] as Array:
		assert_int(int(h)).is_less_equal(12)
	for nm: StringName in [&"stand", &"walk"]:
		var c: Dictionary = clips[nm] as Dictionary
		var total: int = 0
		for h: Variant in c["holds"] as Array:
			assert_int(int(h)).is_less_equal(12)
			total += int(h)
		assert_int(total).override_failure_message("%s cycle %d" % [nm, total]).is_equal(40 if nm == &"stand" else 36)


func _is_wood(col: Color) -> bool:  ## the crook's dark warm wood (r > b), never the gown's cool greys
	return col.a > 0.5 and col.r > col.b + 0.03 and col.r < 0.5 and col.g < 0.35


func test_the_crook_never_vanishes_in_the_kneel() -> void:
	var r: Dictionary = R59RigArt.rig()
	var sheet: Image = (load(R59RigArt.RIG_SHEET) as Texture2D).get_image()
	if sheet.is_compressed():
		sheet.decompress()
	var anc: Vector2i = r["anchor"] as Vector2i
	for i: Variant in ((r["clips"] as Dictionary)[&"kneel"] as Dictionary)["frames"]:
		var reg: Rect2 = ((r["tex"] as Array)[int(i)] as AtlasTexture).region
		var img: Image = sheet.get_region(Rect2i(reg))
		var wood: int = 0
		for y: int in img.get_height():
			for x: int in range(anc.x + 8, img.get_width()):
				if _is_wood(img.get_pixel(x, y)):
					wood += 1
		assert_int(wood).override_failure_message("kneel drawing %d: no crook ahead of him" % int(i)).is_greater(20)
