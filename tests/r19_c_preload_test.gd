extends GdUnitTestSuite
## Run 19 lane C: the title's Preloader loads the finale, the arena pictures and Desire's true form in the background, a little each frame.

func before_test() -> void:
	F2Tunables.clear_for_test()
	_r60_pin_rows()  # Run 60 flip proof


func after_test() -> void:
	_r60_unpin_rows()  # Run 60 flip proof
	Preloader.loaded.clear()  # Run 60 flip proof: the statics this suite fills stay set otherwise (r59_off_test after it saw a 66-node title)
	Preloader.warmed_true = false
	Preloader.shaders_warmed = 0
	F2Tunables.end_test()


func test_the_preloader_fills_the_caches() -> void:
	# Run 20 triage: the caches are static; an earlier suite in the full gate already ran the preloader (queue 0). Start clean.
	Preloader.loaded.clear()
	Preloader.warmed_true = false
	Preloader.shaders_warmed = 0
	var host: Node = Node.new()
	add_child(host)
	var p: Preloader = Preloader.attach(host)
	assert_object(p).is_not_null()
	var n0: int = p.queue.size()
	assert_int(n0).is_greater(20)
	var f: int = 0
	while not p.done and f < 3000:
		await get_tree().process_frame
		f += 1
	assert_bool(p.done).override_failure_message("not done after %d frames" % f).is_true()
	assert_bool(Showcase.preloaded.has("res://rooms/finale/finale.tscn")).is_true()
	assert_bool(ArenaStack._tex.has("res://art/arenas/shared/s3/far.png")).is_true()
	assert_bool(Preloader.warmed_true).is_true()
	assert_int(Preloader.shaders_warmed).is_greater(20)
	host.queue_free()


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r60_frame"]
var _r60_saved: Dictionary = {}


func _r60_pin_rows() -> void:
	for id: StringName in _R60_PINNED:
		_r60_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r60_unpin_rows() -> void:
	for id: StringName in _r60_saved:
		var v: Variant = _r60_saved[id]
		F2Tunables.set_value(id, v if v != null else _r60_default(id))
	_r60_saved.clear()


func _r60_default(id: StringName) -> bool:
	match id:
		&"r60_opening": return F2Tunables.R60_OPENING_DEFAULT
		&"r60_frame": return F2Tunables.R60_FRAME_DEFAULT
		&"r60_checkpoints": return F2Tunables.R60_CHECKPOINTS_DEFAULT
		&"r60_upgrades": return F2Tunables.R60_UPGRADES_DEFAULT
		&"r60_sfx": return F2Tunables.R60_SFX_DEFAULT
		&"r60_music": return F2Tunables.R60_MUSIC_DEFAULT
		&"r59_final_boss": return F2Tunables.R59_FINAL_BOSS_DEFAULT
	return false
