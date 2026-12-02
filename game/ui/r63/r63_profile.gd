class_name R63Profile
extends RefCounted
## Run 63 G (G4, STORY > R63 PROFILE; GG 1 Dec ~22:00: "after you end chapter one yuo unlock saved profile where you can go anywhere you
## unlcoekd or refight bosses or when presisng continue it atkes you back to town"). At the chapter's end (Chain.finished, BEFORE its checkpoint
## is cleared and the outside xp / purse come back: lane Z's Chain.r63_before_finished calls snapshot()) the save is kept as FINISHED in its own
## file: the last checkpoint with the arrival's xp, purse, kit (every key, this run's nodes), class, boss results. Then:
##   - the title's CONTINUE is lit and opens the TOWN with that kit and level (continue_finished: the checkpoint written back as the story's
##     "town" step, then Chain.continue_run as any CONTINUE);
##   - the map TRAVELS (travel / refight): ENTER or a click on an emblem = that area's first room; B or a click on a boss icon = that fight again
##     at his kit and level; a travel visit writes no best (R63Grades.no_best) and starts that area's sheet fresh;
##   - NEW GAME (the title) clears the FINISHED save: a new game keeps nothing but the bests (R63Grades.bests_path).
## GG's saves: the file is new (`profile_path`, tests point it at user://tests/); his chain.cfg is only read; a FINISHED profile never exists
## until he finishes the chapter with the row ON.

static var profile_path: String = "user://r63_profile.cfg"  ## tests: user://tests/
static var log: Array[String] = []  ## tests, probes: "snapshot", "continue", "travel <area>", "refight <area>", "clear"
static var continuing: bool = false  ## a FINISHED CONTINUE or a travel is setting up: R63Grades.begin keeps this game's sheets
const SECTION: String = "profile"


static func on() -> bool:
	return R63Scope.profile()


## True when the chapter was finished with the row ON (and the row is ON now).
static func finished() -> bool:
	if not on():
		return false
	var c: ConfigFile = ConfigFile.new()
	return c.load(profile_path) == OK and bool(c.get_value(SECTION, "finished", false))


static func snapshot_cp() -> Dictionary:
	var c: ConfigFile = ConfigFile.new()
	if c.load(profile_path) != OK:
		return {}
	return c.get_value(SECTION, "cp", {}) as Dictionary


static func snapshot_results() -> Dictionary:
	var c: ConfigFile = ConfigFile.new()
	if c.load(profile_path) != OK:
		return {}
	return c.get_value(SECTION, "results", {}) as Dictionary


## Z's hook (top of Chain.finished): the arrival kept as FINISHED. The last checkpoint (its name, class, rewards) with today's xp, purse, kit.
static func snapshot() -> bool:
	if not on():
		return false
	R63Grades._load()
	var played: bool = false
	for k: Variant in R63Grades.sheets.keys():
		played = played or R63Grades.graded(String(k))
	if (R63Grades.on() and not played) or (not R63Grades.on() and Chain.load_checkpoint().is_empty()):
		return false  # a chain run to its end with no area played (a JUMP TO to the ending, a test): no FINISHED save (it would light CONTINUE)
	var cp: Dictionary = Chain.load_checkpoint()
	cp["xp"] = Loadout.xp
	cp["ichor"] = Inventory.ichor()
	var g: Array[String] = []
	for k: Variant in Chain.granted.keys():
		g.append(String(k))
	cp["granted"] = g
	var st: Dictionary = Story.to_checkpoint()
	for k: Variant in st.keys():
		cp[String(k)] = st[k]
	var kt: Dictionary = Kit.to_checkpoint()
	for k: Variant in kt.keys():
		cp[String(k)] = kt[k]
	if not cp.has("kit"):
		cp["kit"] = []
	cp["kit_all"] = true  # the chapter is over: every key (H's Kit.from_checkpoint keeps it a story run)
	cp.erase("step")
	var res: Dictionary = {}
	for k: Variant in GameState.boss_results.keys():
		res[String(k)] = String(GameState.boss_results[k])
	if R63Grades.on() and R63Grades.graded(R63Grades.here) and R63Grades._watcher != null and is_instance_valid(R63Grades._watcher):
		R63Grades._watcher.call(&"close_area", R63Grades.here)
	var c: ConfigFile = ConfigFile.new()
	c.set_value(SECTION, "finished", true)
	c.set_value(SECTION, "chapter", R63Grades.chapter_result())  # the title's line under CONTINUE: the grade, the medal, n / N areas
	c.set_value(SECTION, "cp", cp)
	c.set_value(SECTION, "results", res)
	c.set_value(SECTION, "at", Time.get_datetime_string_from_system())
	var dir: String = profile_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	c.save(profile_path)
	log.append("snapshot")
	print("R63_PROFILE snapshot xp=%d ichor=%d kit=%s results=%s" % [int(cp["xp"]), int(cp["ichor"]), str(cp.get("kit", [])), str(res)])
	return true


## The chapter's result kept at the snapshot ({} with no FINISHED save, or a save from before the grades).
static func chapter() -> Dictionary:
	if not finished():
		return {}
	var c: ConfigFile = ConfigFile.new()
	if c.load(profile_path) != OK:
		return {}
	return c.get_value(SECTION, "chapter", {}) as Dictionary


## The title (the lead 03:40, GG: "find more ways to encorage players to play and tsick with game"): beside CONTINUE, the FINISHED chapter's
## medal pip, its grade and "5 / 5 AREAS" (data: the areas he finished of the graded ones). Nothing with no FINISHED save or no grades in it.
static func draw_title_line(ci: CanvasItem, at: Vector2, t: int) -> void:
	var ch: Dictionary = chapter()
	if ch.is_empty() or not ch.has("grade"):
		return
	var m: int = clampi(int(ch.get("medal", 0)), 0, 2)
	R63Grades.draw_pip(ci, at + Vector2(0, -1), m, t)
	var g: String = String(ch.get("grade", "C"))
	UiStyle.text(ci, at + Vector2(12, 0), g, R63Grades.ramp(m)[3] if m != 2 else UiStyle.CREAM)
	UiStyle.text(ci, at + Vector2(12 + UiStyle.width(g) + 6, 0), "%d / %d AREAS" % [int(ch.get("done", 0)), int(ch.get("n", 0))], UiStyle.SOFT)


## NEW GAME: the FINISHED save goes (the bests stay).
static func clear() -> void:
	if FileAccess.file_exists(profile_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_path))
		log.append("clear")


## The title's CONTINUE with no checkpoint but a FINISHED save: the snapshot written back as the story's town step, then the usual CONTINUE.
static func write_town_checkpoint() -> bool:
	if not finished():
		return false
	var cp: Dictionary = snapshot_cp()
	var cf: ConfigFile = ConfigFile.new()
	cf.load(Chain.chain_path)  # keeps [outside]
	if cf.has_section(Chain.SECTION):
		cf.erase_section(Chain.SECTION)
	for k: Variant in cp.keys():
		cf.set_value(Chain.SECTION, String(k), cp[k])
	cf.set_value(Chain.SECTION, "step", R60Checkpoint.STEP_STORY)
	cf.set_value(Chain.SECTION, "story", "town")
	cf.set_value(Chain.SECTION, "v", R60Checkpoint.VERSION)
	cf.set_value(Chain.SECTION, "finished", true)
	if cf.has_section(Chain.R59_PATH_SECTION):
		cf.erase_section(Chain.R59_PATH_SECTION)
	var res: Dictionary = snapshot_results()
	for k: Variant in res.keys():
		cf.set_value(Chain.R59_PATH_SECTION, String(k), String(res[k]))
	var dir: String = Chain.chain_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	cf.save(Chain.chain_path)
	log.append("continue")
	return true


## CONTINUE of a FINISHED save: the town, his kit and level.
static func continue_finished(tree: SceneTree) -> bool:
	if not write_town_checkpoint():
		return false
	continuing = true
	var ok: bool = Chain.continue_run(tree)
	_apply_snapshot()
	continuing = false
	return ok


## His FINISHED kit, level, purse, class and boss results on top of whatever a beat set (a travel, a refight).
static func _apply_snapshot() -> void:
	var cp: Dictionary = snapshot_cp()
	if cp.is_empty():
		return
	Loadout.xp = int(cp.get("xp", Loadout.xp))
	Chain._set_purse(int(cp.get("ichor", Inventory.ichor())))
	Story.from_checkpoint(cp)
	Story.awake = true
	Kit.from_checkpoint(cp)
	for k: Variant in (cp.get("granted", []) as Array):
		Chain.granted[StringName(String(k))] = true
	var res: Dictionary = snapshot_results()
	for k: Variant in res.keys():
		GameState.boss_results[StringName(String(k))] = StringName(String(res[k]))


## The map's travel is on: the row and a FINISHED save.
static func travel_on() -> bool:
	return finished()


## Run 63 G fix 1 (the lead 07:00: a FINISHED profile's travel from the town to THE SNOW froze the game 3 of 3 on d8e4422d6, a race not
## reproduced on a copy of that profile on 1b381b629): a destination listed in data "travel_off" / "refight_off" is NOT YET (no beat; the
## map's ENTER / B does nothing there and its panel says GO: NOT YET). Every other destination, CONTINUE -> the town and the bests stay.
static func blocked(area: String, boss: bool) -> bool:
	return area in (R63Grades.data().get("refight_off" if boss else "travel_off", []) as Array)


static func beat_of(area: String, boss: bool) -> String:
	if blocked(area, boss):
		return ""
	var d: Dictionary = R63Grades.data().get("refight" if boss else "travel", {}) as Dictionary
	var b: String = String(d.get(area, ""))
	if b == "@den":  # Rimefang's room is the one the route uses today (SnowPass.boss_scene: the big den, Run 46's shaft or Run 45's)
		var s: String = SnowPass.boss_scene()
		return "snow_boss49" if s.ends_with("arena49.tscn") else ("snow_boss46" if s.ends_with("arena46.tscn") else "snow_boss")
	return b


## ENTER / a click on an emblem: the area's first room (boss = false); B / a click on a boss icon: that fight again (boss = true).
static func travel(tree: SceneTree, area: String, boss: bool) -> bool:
	if not travel_on() or tree == null:
		return false
	var beat: String = beat_of(area, boss)
	if beat == "" or JumpTo.beat(beat).is_empty():
		return false
	continuing = true
	R63Grades.no_best = true  # a travel visit or a refight shows its score and writes no best
	if R63Grades.graded(area):
		R63Grades.sheets.erase(area)  # that area's sheet starts fresh for this visit
	var ok: bool = JumpTo.go(tree, beat)
	if boss:
		R35Move.approach_played()  # a refight starts as a retry does (R58 FLOW: no entrance replay): the serpent's 3 s approach gave control at 3.1 s
	_apply_snapshot()
	if boss:
		for id: Variant in R63Grades.BOSS_AREAS.keys():
			if String(R63Grades.BOSS_AREAS[id]) == area:
				GameState.boss_results.erase(StringName(String(id)))  # the fight again: the arena sees a living boss
	continuing = false
	log.append("%s %s" % ["refight" if boss else "travel", area])
	print("R63_PROFILE %s %s beat=%s ok=%s" % ["refight" if boss else "travel", area, beat, str(ok)])
	return ok
