extends SceneTree
## Run 52 R: what RimefangClips.resolve answers (python tools/godot_slot.py --timeout 120 -- --headless --path . -s tools/r52r/probe_resolve.gd)


func _init() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.register_r52()
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, true)
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, true)
	F2Tunables.set_value(&"r49_rig_anim", true)
	RimefangClips.clear_cache()
	print("PROBE index clips: ", RimefangClips.r51_index().get("clips", {}).keys())
	for prev: String in ["plea", "plea_in", "idle"]:
		print("PROBE resolve(death, 0, ", prev, ") = ", RimefangClips.resolve("death", 0, prev))
	var c: Dictionary = RimefangClips.clip(&"x_plea_death")
	print("PROBE x_plea_death clip empty=", c.is_empty(), " id=", c.get("id", ""), " frames=", c.get("frames", 0))
	F2Tunables.end_test()
	quit()
