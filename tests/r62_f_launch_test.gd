extends GdUnitTestSuite
## Run 62 F (D4, a plain fix: no row). GG 1 Dec ~16:00: "remember when you open game up it hsould bring you to mian menu not lab".
## Every launch that names no scene (the Project Manager's Run, the editor's Play, Godot started in the project folder) opens
## project.godot's run/main_scene: it was the movement lab (project.godot:16 until Run 62), so those launches opened the lab on any
## profile. It is the title now; the lab stays reachable by name (init.ps1 -Lab, the title's THE LAB with CHEATS / LAB: ON).
## The launches themselves: `python tools/r62f/launch_paths.py` (each path x a fresh profile and a copy of GG's folder).

const TITLE: String = "res://rooms/showcase/title.tscn"
const LAB: String = "res://rooms/test/movement_lab.tscn"


func test_the_main_scene_is_the_title() -> void:
	var main: String = String(ProjectSettings.get_setting("application/run/main_scene", ""))
	assert_str(main).override_failure_message("run/main_scene is %s: a launch with no scene (Project Manager Run, F5) opens it" % main).is_equal(TITLE)


func test_no_feature_override_sends_a_build_elsewhere() -> void:
	# a run/main_scene.<feature> override (the old .template one) would send an exported build to another scene than the editor's Play
	var cf: ConfigFile = ConfigFile.new()
	assert_int(cf.load("res://project.godot")).is_equal(OK)
	for key: String in cf.get_section_keys("application"):
		if key.begins_with("run/main_scene."):
			assert_str(String(cf.get_value("application", key))).override_failure_message("%s points elsewhere" % key).is_equal(TITLE)


func test_the_title_and_the_lab_both_load() -> void:
	assert_bool(ResourceLoader.exists(TITLE)).is_true()
	assert_bool(ResourceLoader.exists(LAB)).override_failure_message("the lab must stay reachable by name (init.ps1 -Lab, THE LAB)").is_true()
