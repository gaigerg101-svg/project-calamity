extends GdUnitTestSuite
## Run 10 lane D (rule 2, contract 6): every sound id has a limits row (max_voices <= 2, a minimum gap); the gate drops a second
## start inside the gap and a third voice; layers of one play in the same tick pass as one; the master bus has a limiter; the
## locked bow ids still play at the bow's fastest pace (14 ticks); footsteps that may repeat fast are -12 dB or quieter.


func before_test() -> void:
	SoundCues.reset_voices()
	SoundCues.gate_on = true
	SoundCues.reload_registry()


func after_test() -> void:
	SoundCues.reset_voices()
	SoundCues.gate_on = true


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_every_registered_id_has_a_limits_row_within_the_rule() -> void:
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_map.json"))
	var limits: Dictionary = (m as Dictionary).get("limits", {}) as Dictionary
	assert_bool(limits.has("_default")).is_true()
	for id: Variant in SoundCues.registered_ids():
		assert_bool(limits.has(String(id))).override_failure_message("no limits row for %s" % id).is_true()
		var row: Dictionary = limits.get(String(id), {}) as Dictionary
		assert_int(int(row.get("max_voices", 9))).override_failure_message(String(id)).is_less_equal(2)
		assert_int(int(row.get("min_gap_ms", 0))).override_failure_message(String(id)).is_greater_equal(90)
	for id2: Variant in SoundCues.EVENTS.keys():
		assert_bool(limits.has(String(id2))).override_failure_message("no limits row for cue %s" % id2).is_true()


func test_a_second_start_inside_the_gap_is_dropped_and_layers_pass() -> void:
	await _wait(1)
	assert_bool(SoundCues.voice_gate("equip", 0.5)).is_true()
	assert_bool(SoundCues.voice_gate("equip", 0.5)).override_failure_message("a layer in the same tick").is_true()
	await _wait(2)
	assert_bool(SoundCues.voice_gate("equip", 0.5)).override_failure_message("2 ticks later: inside the 300 ms gap").is_false()
	assert_str(String(SoundCues.dropped[-1]["why"])).is_equal("gap")
	await _wait(32)  # past the gap AND past the first voice (equip: one voice at a time)
	assert_bool(SoundCues.voice_gate("equip", 0.5)).is_true()


func test_no_more_than_two_voices() -> void:
	# whoosh: a 200 ms gap; three long sounds 13 ticks apart: the third finds two still sounding
	assert_bool(SoundCues.voice_gate("whoosh_ferrum_slash_1", 3.0)).is_true()
	await _wait(13)
	assert_bool(SoundCues.voice_gate("whoosh_ferrum_slash_1", 3.0)).is_true()
	await _wait(13)
	assert_bool(SoundCues.voice_gate("whoosh_ferrum_slash_1", 3.0)).is_false()
	assert_str(String(SoundCues.dropped[-1]["why"])).is_equal("voices")


func test_the_locked_bow_shot_keeps_every_sound_at_its_fastest_pace() -> void:
	for i: int in 4:  # the quick shot repeats every 14 ticks at most; each release is ~0.3 s long
		assert_bool(SoundCues.voice_gate("cast_sagitta_quick", 0.2)).override_failure_message("shot %d lost its sound" % i).is_true()
		await _wait(14)


func test_the_master_bus_has_a_limiter_and_the_mix_row_turns_it_off() -> void:
	var m: int = AudioServer.get_bus_index(&"Master")
	assert_int(AudioServer.get_bus_effect_count(m)).is_greater_equal(1)
	assert_bool(AudioServer.get_bus_effect(m, 0) is AudioEffectHardLimiter).is_true()
	assert_int(AudioServer.get_bus_index(&"SFX")).is_greater(0)
	assert_int(AudioServer.get_bus_index(&"Music")).is_greater(0)
	SoundCues.apply_mix(false)
	assert_bool(AudioServer.is_bus_effect_enabled(m, 0)).is_false()
	assert_bool(SoundCues.voice_gate("equip", 0.5) and SoundCues.voice_gate("equip", 0.5)).is_true()
	SoundCues.apply_mix(true)
	assert_bool(AudioServer.is_bus_effect_enabled(m, 0)).is_true()


func test_fast_footsteps_are_quiet() -> void:
	for id: Variant in SoundCues.registered_ids():
		var s: String = String(id)
		if not s.begins_with("foot_"):
			continue
		var lim: Dictionary = SoundCues.limits_for(s)
		if int(lim["min_gap_ms"]) < 300:
			for layer: Variant in SoundCues.id_layers(StringName(s)):
				assert_float(float((layer as Dictionary).get("db", 0.0))).override_failure_message("%s louder than -12 dB" % s).is_less_equal(-12.0)
