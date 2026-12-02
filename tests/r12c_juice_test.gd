extends GdUnitTestSuite
## Run 12 critic b2: the impact frame cannot strobe. Asking for one on every tick for 300 ticks (far more than any rapid fire) shows at most one per
## Juice.IMPACT_COOLDOWN_F ticks; a held repeat of the same source never shakes twice within Juice.COOLDOWN_F.


func before_test() -> void:
	F2Tunables.clear_for_test()
	Juice.reset()


func after_test() -> void:
	F2Tunables.end_test()


func test_the_impact_frame_cannot_strobe() -> void:
	Juice.register_f2()
	F2Tunables.set_value(&"r12c_impact_frames", true)  # Run 18: the frame is OFF by default (GG); its spam gate is still pinned with the row ON
	var at: Array[int] = []
	for i: int in 300:
		if Juice.impact_frame(0, 1.0, &"spam"):
			at.append(Engine.get_physics_frames())
		await get_tree().physics_frame
	var gap: int = 100000
	for i: int in range(1, at.size()):
		gap = mini(gap, at[i] - at[i - 1])
	print("r12c juice: 300 requests in 300 ticks -> %d impact frames, smallest gap %d ticks (%.1f per second at most)" % [at.size(), gap, 60.0 / float(gap)])
	assert_int(at.size()).is_less_equal(300 / Juice.IMPACT_COOLDOWN_F + 1)
	assert_int(gap).is_greater_equal(Juice.IMPACT_COOLDOWN_F)


func test_one_source_cannot_shake_twice_in_its_cooldown() -> void:
	var n: int = 0
	for i: int in Juice.COOLDOWN_F:
		if Juice.shake(3, 8, 1.0, &"spam"):
			n += 1
		await get_tree().physics_frame
	assert_int(n).is_equal(1)
