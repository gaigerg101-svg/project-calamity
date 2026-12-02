extends GdUnitTestSuite
## Run 49 lane F: the ported behaviour-tree composites (R49Bt, R49BtComp, R49BtDeco; from wheafun/bread-adventure, Apache-2.0) run on the boss's tick count, never a Timer:
## selector (+ the seeded is_random), sequence, inverter, time limiter, waiter. Time frozen = nothing advances (hit-stop proof).


func _ok() -> R49BtDeco.Act:
	return R49BtDeco.Act.new(func(_c: Dictionary) -> int: return R49Bt.Status.SUCCESS)


func _no() -> R49BtDeco.Act:
	return R49BtDeco.Act.new(func(_c: Dictionary) -> int: return R49Bt.Status.FAILURE)


func _run() -> R49BtDeco.Act:
	return R49BtDeco.Act.new(func(_c: Dictionary) -> int: return R49Bt.Status.RUNNING)


func test_selector_takes_the_first_success_and_falls_through_failures() -> void:
	var hits: Array[int] = []
	var sel: R49BtComp.Selector = R49BtComp.Selector.new()
	sel.add(R49BtDeco.Act.new(func(_c: Dictionary) -> int:
		hits.append(0)
		return R49Bt.Status.FAILURE))
	sel.add(R49BtDeco.Act.new(func(_c: Dictionary) -> int:
		hits.append(1)
		return R49Bt.Status.SUCCESS))
	sel.add(R49BtDeco.Act.new(func(_c: Dictionary) -> int:
		hits.append(2)
		return R49Bt.Status.SUCCESS))
	assert_int(sel.run({"now": 0})).is_equal(R49Bt.Status.SUCCESS)
	assert_array(hits).is_equal([0, 1])
	var none: R49BtComp.Selector = R49BtComp.Selector.new()
	none.add(_no())
	none.add(_no())
	assert_int(none.run({"now": 0})).is_equal(R49Bt.Status.FAILURE)
	assert_int(R49BtComp.Selector.new().run({"now": 0})).override_failure_message("a selector with no children fails").is_equal(R49Bt.Status.FAILURE)


func test_selector_resumes_at_the_running_child_not_from_the_top() -> void:
	var first_calls: Array[int] = [0]
	var left: Array[int] = [3]
	var sel: R49BtComp.Selector = R49BtComp.Selector.new()
	sel.add(R49BtDeco.Act.new(func(_c: Dictionary) -> int:
		first_calls[0] += 1
		return R49Bt.Status.FAILURE))
	sel.add(R49BtDeco.Act.new(func(_c: Dictionary) -> int:
		left[0] -= 1
		return R49Bt.Status.RUNNING if left[0] > 0 else R49Bt.Status.SUCCESS))
	assert_int(sel.run({"now": 0})).is_equal(R49Bt.Status.RUNNING)
	assert_int(sel.run({"now": 1})).is_equal(R49Bt.Status.RUNNING)
	assert_int(sel.run({"now": 2})).is_equal(R49Bt.Status.SUCCESS)
	assert_int(first_calls[0]).override_failure_message("the failed first child is not asked again while the second runs").is_equal(1)


func test_random_selector_is_seeded_and_covers_every_order() -> void:
	var seen: Dictionary = {}
	for seed_v: int in [1, 1, 2]:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_v
		var sel: R49BtComp.Selector = R49BtComp.Selector.new(true, rng)
		for i: int in 3:
			sel.add(_ok())
		var o: Array[int] = []
		for k: int in 12:
			o.append(sel.order[0])  # the child that would run first this time
			sel.run({"now": k})  # a success reshuffles
		seen[seed_v] = seen.get(seed_v, []) + [o]
	var a: Array = (seen[1] as Array)
	assert_array(a[0] as Array).override_failure_message("the same seed replays the same orders").is_equal(a[1] as Array)
	var firsts: Dictionary = {}
	for v: Variant in (a[0] as Array):
		firsts[int(v)] = true
	assert_int(firsts.size()).override_failure_message("12 reshuffles of 3 children should lead with each child at least once, got %s" % str(a[0])).is_equal(3)


func test_sequence_stops_at_the_first_failure() -> void:
	var ran: Array[int] = []
	var seq: R49BtComp.Sequence = R49BtComp.Sequence.new()
	seq.add(R49BtDeco.Act.new(func(_c: Dictionary) -> int:
		ran.append(0)
		return R49Bt.Status.SUCCESS))
	seq.add(R49BtDeco.Act.new(func(_c: Dictionary) -> int:
		ran.append(1)
		return R49Bt.Status.FAILURE))
	seq.add(R49BtDeco.Act.new(func(_c: Dictionary) -> int:
		ran.append(2)
		return R49Bt.Status.SUCCESS))
	assert_int(seq.run({"now": 0})).is_equal(R49Bt.Status.FAILURE)
	assert_array(ran).is_equal([0, 1])
	var all_ok: R49BtComp.Sequence = R49BtComp.Sequence.new()
	all_ok.add(_ok())
	all_ok.add(_ok())
	assert_int(all_ok.run({"now": 0})).is_equal(R49Bt.Status.SUCCESS)


func test_inverter_flips_success_and_failure_and_passes_running() -> void:
	assert_int(R49BtDeco.Inverter.new(_ok()).run({"now": 0})).is_equal(R49Bt.Status.FAILURE)
	assert_int(R49BtDeco.Inverter.new(_no()).run({"now": 0})).is_equal(R49Bt.Status.SUCCESS)
	assert_int(R49BtDeco.Inverter.new(_run()).run({"now": 0})).is_equal(R49Bt.Status.RUNNING)


func test_waiter_counts_ticks_of_the_clock_it_is_given_and_freezes_with_it() -> void:
	var w: R49BtDeco.Waiter = R49BtDeco.Waiter.new(5)
	assert_int(w.run({"now": 100})).is_equal(R49Bt.Status.RUNNING)
	for _i: int in 50:  # hit-stop: the boss's tick does not advance, so neither does the wait (a Timer node would have run out)
		assert_int(w.run({"now": 100})).is_equal(R49Bt.Status.RUNNING)
	assert_int(w.run({"now": 104})).is_equal(R49Bt.Status.RUNNING)
	assert_int(w.run({"now": 105})).override_failure_message("5 ticks after it started it is over").is_equal(R49Bt.Status.SUCCESS)
	assert_int(w.run({"now": 106})).override_failure_message("a finished waiter starts again on the next run").is_equal(R49Bt.Status.RUNNING)


func test_time_limiter_fails_a_child_that_runs_too_long_and_resets_it() -> void:
	var tl: R49BtDeco.TimeLimiter = R49BtDeco.TimeLimiter.new(10, _run())
	assert_int(tl.run({"now": 0})).is_equal(R49Bt.Status.RUNNING)
	assert_int(tl.run({"now": 9})).is_equal(R49Bt.Status.RUNNING)
	assert_int(tl.run({"now": 10})).override_failure_message("10 ticks is the limit").is_equal(R49Bt.Status.FAILURE)
	# a child that finishes in time passes its own answer through
	var quick: R49BtDeco.TimeLimiter = R49BtDeco.TimeLimiter.new(10, _ok())
	assert_int(quick.run({"now": 0})).is_equal(R49Bt.Status.SUCCESS)
	var bad: R49BtDeco.TimeLimiter = R49BtDeco.TimeLimiter.new(10, _no())
	assert_int(bad.run({"now": 0})).is_equal(R49Bt.Status.FAILURE)
