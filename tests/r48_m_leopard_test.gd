extends GdUnitTestSuite
## Run 48 M reserve (docs/goal47/NEXT.md 8): F2 SNOW BOSS > R48 STAGGER IN-BETWEENS (r48m_leopard_stagger, OFF by default). ON: Rimefang's stagger
## reads its twin in assets/bosses/rimefang_r48m/ (the buckle and its rise each staged through one drawn in-between, tools/r48m/leopard.py): two more
## drawings, the same ticks in each part (tell / strike / recover = the clip's "tempo"), the events shifted to the same drawings. OFF: Run 47's clip exactly.


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r49_rig_anim", false)  # R49: this suite pins Run 47 / 48's clips (the rig twins have their own suite, r49_r_*)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, false)  # R50: Run 50's twins (rimefang_r50) have their own suite (r50_r_frames_test); this one pins the clips before them
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, false)  # R51: lane R's rimefang_r51 clips (twins, bridges, one-row re-bakes) have their own suites (r51_r_*); this one pins the clips before them
	RimefangClips.clear_cache()


func after_test() -> void:
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func _parts(c: Dictionary) -> Array[int]:
	var ev: Dictionary = c["events"] as Dictionary
	var h: PackedInt32Array = c["holds"] as PackedInt32Array
	var out: Array[int] = [0, 0, 0]
	for i: int in h.size():
		var p: int = 0 if i < int(ev[&"tell_end"]) else (1 if i < int(ev[&"strike_off"]) else 2)
		out[p] += h[i]
	return out


func test_off_is_run_47_and_on_stages_the_buckle_and_the_rise() -> void:
	F2Tunables.set_value(&"r48m_leopard_stagger", false)
	var off: Dictionary = RimefangClips.clip(&"stagger")
	assert_int(int(off["frames"])).is_equal(36)
	assert_int(int(off["total"])).is_equal(108)
	F2Tunables.set_value(&"r48m_leopard_stagger", true)
	RimefangClips.clear_cache()
	var on: Dictionary = RimefangClips.clip(&"stagger")
	assert_int(int(on["frames"])).is_equal(38)
	assert_int(int(on["total"])).is_equal(int(off["total"]))
	assert_array(_parts(on)).is_equal(_parts(off))
	var ev0: Dictionary = off["events"] as Dictionary
	var ev1: Dictionary = on["events"] as Dictionary
	assert_int(int(ev1[&"tell_end"])).is_equal(int(ev0[&"tell_end"]) + 1)
	assert_int(int(ev1[&"strike_off"])).is_equal(int(ev0[&"strike_off"]) + 1)
	assert_int(int(ev1[&"recover_end"])).is_equal(int(ev0[&"recover_end"]) + 2)
	var other: Dictionary = RimefangClips.clip(&"death")
	assert_int(int(other["frames"])).override_failure_message("a clip with no twin in rimefang_r48m reads Run 47's").is_equal(18)
