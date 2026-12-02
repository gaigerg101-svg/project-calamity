class_name R31Places
extends RefCounted
## Run 31 lane A (GG notes 3-4): the first act's new places. F2 WORLD > R31 FIRST ACT PLACES (ON) swaps two story spaces for their Run 31
## twins: the home (home28 -> home31: one cottage under one roof, a door at both ends) and the yard (training -> training31: S's seven-step
## course). OFF = Run 30 exactly (home28, training). Lane S's scenes ask `space_id()` / `space_path()` at the three places they build a space.

const ROW: StringName = &"r31_places"
const SWAPS: Dictionary = {"home28": "home31", "training": "training31"}
const SPACE_PATH: String = "res://rooms/story/spaces/%s.tscn"


static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", ROW, "R31 FIRST ACT PLACES", "ON (Run 31 A, GG notes 3-4): the home is one cottage (one roof, a door at both ends) and the yard is Seren's seven-step course. OFF = Run 30's home28 and yard", true)


static func enabled() -> bool:
	return F2Tunables.get_b(ROW, true)


## The space to build for `id`: its Run 31 twin when the row is ON and the twin's scene exists, else `id` unchanged.
static func space_id(id: String) -> String:
	if not enabled() or not SWAPS.has(id):
		return id
	var twin: String = String(SWAPS[id])
	# R56 begin
	twin = R56Places.twin(id, twin)  # Run 56 lead: the lesson-format twin (home28 -> home56, training -> training56) while R56 TUTORIAL acts and that scene exists; else Run 31's twin, unchanged
	# R56 end
	return twin if ResourceLoader.exists(SPACE_PATH % twin) else id


static func space_path(id: String) -> String:
	return SPACE_PATH % space_id(id)
