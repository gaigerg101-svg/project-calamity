extends GdUnitTestSuite
## Run 63 lane S (the lead 05:00): W's no-god Wasteland walk logged 30 x "Cannot call method 'randi' on a null value" in SoundCues.pick_file
## (a landing's footstep): the RNG static read as null mid-run. Not reproduced in a run of the same walk (0 errors, and W's own re-run read 0);
## this is the one-command repro of the SYMPTOM: with the static null, a footstep's file pick and its pitch never error and the RNG is made again.
##   python tools/r63/suites.py r63s_static_test        (red before 2026-12-02 05:10: SCRIPT ERROR at sound_cues.gd pick_file)


func after_test() -> void:
	if SoundCues._rng == null:
		SoundCues._rng = RandomNumberGenerator.new()


func test_a_null_rng_never_errors_a_footstep() -> void:
	SoundCues._rng = null
	var files: Array = ["fx_foot_stone_01", "fx_foot_stone_02", "fx_foot_stone_03"]
	var f: String = SoundCues.pick_file(files, "r63s_static_%d" % Time.get_ticks_usec())
	assert_bool(files.has(f)).is_true()
	assert_object(SoundCues._rng).is_not_null()
