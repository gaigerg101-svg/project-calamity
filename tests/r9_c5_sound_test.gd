extends GdUnitTestSuite
## Run 09 C5: the picked sounds are wired. data/sfx_map.json events with files win over the old registry; an old id the event
## "replaces" plays the event at the same call (so on the same tick); big hits dip the music 3 dB for 150 ms; every file exists.


func before_test() -> void:
	SoundCues.reload_registry()
	SoundCues.id_log.clear()
	SoundCues.duck_log.clear()


func _map() -> Dictionary:
	return (JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_map.json")) as Dictionary)["events"] as Dictionary


func test_every_wired_event_has_4_takes_that_the_game_can_find() -> void:
	var evs: Dictionary = _map()
	var wired: int = 0
	for ev: Variant in evs.keys():
		var layers: Array = (evs[ev] as Dictionary).get("layers", []) as Array
		if layers.is_empty() or ((layers[0] as Dictionary)["files"] as Array).is_empty():
			continue  # Run 10 step 0: a silent event (bow draw, the wings, the greaves' step) has no takes on purpose
		wired += 1
		var files: Array = (layers[0] as Dictionary)["files"] as Array
		assert_int(files.size()).override_failure_message("%s has %d takes" % [ev, files.size()]).is_between(3, 6)  # Run 10 D: foot_stone keeps its 5
		for f: Variant in files:
			assert_str(MoveRunner.sfx_path(StringName(String(f)))).override_failure_message("no file for %s" % f).is_not_empty()
	assert_int(wired).is_greater(0)


func test_an_old_id_plays_the_new_event_on_the_same_tick() -> void:
	var evs: Dictionary = _map()
	for ev: Variant in evs.keys():
		var e: Dictionary = evs[ev] as Dictionary
		if (e.get("layers", []) as Array).is_empty():
			continue
		for old: Variant in (e.get("replaces", []) as Array):
			var t: int = Engine.get_physics_frames()
			SoundCues.play_id(get_tree(), StringName(String(old)))
			var last: Dictionary = SoundCues.id_log[SoundCues.id_log.size() - 1]
			assert_str(String(last["id"])).override_failure_message("%s still plays the old set" % old).is_equal(String(ev))
			assert_int(int(last["tick"]) - t).is_between(-1, 1)
			assert_int((last["files"] as Array).size()).is_equal(1)


func test_the_parry_cue_and_a_heavy_hit_use_the_new_sounds_and_the_heavy_hit_dips_the_music() -> void:
	SoundCues.play(get_tree(), &"parry_gold")
	assert_str(String(SoundCues.id_log[SoundCues.id_log.size() - 1]["id"])).is_equal("parry")
	SoundCues.play_id(get_tree(), &"hit_ferrum_slash_3")
	assert_str(String(SoundCues.id_log[SoundCues.id_log.size() - 1]["id"])).is_equal("hit_heavy")
	assert_int(SoundCues.duck_log.size()).is_equal(1)
	assert_float(float(SoundCues.duck_log[0]["db"])).is_equal(-3.0)
	assert_int(int(SoundCues.duck_log[0]["ms"])).is_equal(150)
	var p: float = (SoundCues.id_log[SoundCues.id_log.size() - 1]["pitches"] as Array)[0]
	assert_float(p).is_between(0.95, 1.05)


## Brief A4 / C5: the tier-up grows with the tier, by measurement of the files: tier 8's takes are louder (loudest 100 ms RMS) and
## longer than tier 2's, and the upgrade picks the band of the new tier.
func test_tier_8_is_louder_and_longer_than_tier_2() -> void:
	assert_str(String(SoundCues.tier_up_event(2))).is_equal("tier_up_b1")
	assert_str(String(SoundCues.tier_up_event(5))).is_equal("tier_up_b2")
	assert_str(String(SoundCues.tier_up_event(6))).is_equal("tier_up_b3")
	assert_str(String(SoundCues.tier_up_event(8))).is_equal("tier_up_b4")
	var lo: Array[float] = _measure(&"tier_up_b1")
	var hi: Array[float] = _measure(&"tier_up_b4")
	print("TIER-UP: tier 2 band %.4f RMS peak-window, %.0f ms; tier 8 band %.4f, %.0f ms" % [lo[0], lo[1], hi[0], hi[1]])
	assert_float(hi[0]).override_failure_message("tier 8 is not louder").is_greater(lo[0] * 1.2)
	assert_float(hi[1]).override_failure_message("tier 8 is not longer").is_greater(lo[1] + 300.0)


## [mean of the takes' loudest 100 ms RMS, mean length ms] of an event's files (16-bit PCM wavs read straight from disk).
func _measure(ev: StringName) -> Array[float]:
	var files: Array = (SoundCues.id_layers(ev)[0] as Dictionary)["files"] as Array
	var rms_sum: float = 0.0
	var ms_sum: float = 0.0
	for f: Variant in files:
		var b: PackedByteArray = FileAccess.get_file_as_bytes(MoveRunner.sfx_path(StringName(String(f))))
		var at: int = 12
		var rate: int = 48000
		var data_at: int = -1
		var size: int = 0
		while at + 8 <= b.size():
			var tag: String = b.slice(at, at + 4).get_string_from_ascii()
			var n: int = b.decode_u32(at + 4)
			if tag == "fmt ":
				rate = b.decode_u32(at + 12)
			elif tag == "data":
				data_at = at + 8
				size = n
				break
			at += 8 + n + (n % 2)
		var count: int = size >> 1
		var win: int = int(float(rate) / 10.0)
		var best: float = 0.0
		var acc: float = 0.0
		for i: int in count:
			var v: float = float(b.decode_s16(data_at + i * 2)) / 32768.0
			acc += v * v
			if i >= win:
				var o: float = float(b.decode_s16(data_at + (i - win) * 2)) / 32768.0
				acc -= o * o
			if i >= win - 1:
				best = maxf(best, acc)
		rms_sum += sqrt(best / float(win))
		ms_sum += 1000.0 * float(count) / float(rate)
	return [rms_sum / float(files.size()), ms_sum / float(files.size())]
