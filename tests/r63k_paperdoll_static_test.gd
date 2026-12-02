extends GdUnitTestSuite
## Run 63 lane K (a plain defect fix, no row; S's finding in W's no-god Wasteland walk, 04:14: 125 x "Cannot call method 'lock' on a null value" at
## paper_doll.gd prebake_step: the static Mutex's initializer read null mid-run, intermittently). Every lock now goes through PaperDoll._mx(), which
## makes the mutex when it is missing. Red before: with `_bake_mx` null, prebake_step called `.lock()` on null.

var _saved: Mutex = null


func before_test() -> void:
	_saved = PaperDoll._bake_mx


func after_test() -> void:
	if PaperDoll._bake_mx == null:
		PaperDoll._bake_mx = _saved if _saved != null else Mutex.new()


func test_a_null_mutex_is_made_again_by_the_getter() -> void:
	PaperDoll._bake_mx = null
	var m: Mutex = PaperDoll._mx()
	assert_object(m).is_not_null()
	assert_object(PaperDoll._bake_mx).is_same(m)


func test_prebake_step_runs_with_the_mutex_gone() -> void:
	PaperDoll._bake_mx = null
	PaperDoll.prebake_step({"boots": "dye_none"}, {})  # the walk's call (Chain.prebake_rewards_step): no lock on null
	assert_object(PaperDoll._bake_mx).override_failure_message("the getter made the mutex").is_not_null()
