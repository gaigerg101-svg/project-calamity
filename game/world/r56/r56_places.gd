class_name R56Places
extends RefCounted
## Run 56 lead: the first minutes' hooks, ONE per place, and lane P's room hook. Rows OFF = nothing is read, nothing is added:
## v3-r55-final exactly (tests/r56_off_test.gd).
## (a) twin(id, fallback): R31Places.space_id() asks it. home28 -> home56 and training -> training56 while R56Scope.tutorial() acts AND
##     that scene exists (rooms/story/spaces/<id>.tscn, lane T's); else `fallback` (Run 31's twin), unchanged.
## (b) apply(room, place): called ONCE by rooms/story/home28.gd ("home"), town.gd ("town") and training.gd ("training") when the room has
##     built its space, its hero and its people. In this order: lane B's R56Bands.apply (while R56Scope.backgrounds()), lane T's
##     R56Lessons.apply (while R56Scope.tutorial()), lane A's R56Anim.apply (while R56Scope.anim()). In the Mill Yard (place "training" while
##     R56Scope.millyard()) all three are called whatever R56 BACKGROUNDS and R56 FIRST-MINUTES ANIM say: the rebuilt yard is one place.
## (c) apply_forest(level): called ONCE at the end of ForestLevel._ready (the Forest's main layout only): the same three for the place
##     "forest" (lane T's entry is R56Lessons.apply_forest).
## (d) apply_room(room, area, id): called at the end of R53Overlay.apply (the Snow's, the Wasteland's and the Forest's rooms) beside R54's and
##     R55's calls -> lane P's R56Polish.apply (while R56Scope.assets()). Never the forest boss's arena (frozen: defect fixes only).

const SPACE_PATH: String = "res://rooms/story/spaces/%s.tscn"

static var twins: Dictionary = {"home28": "home56", "training": "training56"}  ## tests swap in a scene that exists
static var log: Array[String] = []  ## tests and probes: "bands:<place>" / "lessons:<place>" / "anim:<place>" / "polish:<area>/<id>" per lane hook called


static func twin(id: String, fallback: String) -> String:
	if not twins.has(id) or not R56Scope.tutorial():
		return fallback
	var t: String = String(twins[id])
	return t if ResourceLoader.exists(SPACE_PATH % t) else fallback


static func _note(what: String) -> void:
	if log.size() < 256:  # a long session never grows it without end
		log.append(what)


static func apply(room: Node2D, place: String) -> void:
	if room == null or R56Scope.finale():
		return
	var yard: bool = place == "training" and R56Scope.millyard()  # the Mill Yard is one new place: its bands and pieces come with the lesson format
	if R56Scope.backgrounds() or yard:
		R56Bands.apply(room, place)
		_note("bands:" + place)
	if R56Scope.tutorial():
		R56Lessons.apply(room, place)
		_note("lessons:" + place)
	if R56Scope.anim() or yard:
		R56Anim.apply(room, place)
		_note("anim:" + place)


static func apply_forest(level: Node2D) -> void:
	if level == null or R56Scope.finale():
		return
	if R56Scope.backgrounds():
		R56Bands.apply(level, "forest")
		_note("bands:forest")
	if R56Scope.tutorial():
		R56Lessons.apply_forest(level)
		_note("lessons:forest")
	if R56Scope.anim():
		R56Anim.apply(level, "forest")
		_note("anim:forest")


static func apply_room(room: Node2D, area: String, id: String) -> void:
	if room == null or area == "sapheart" or not R56Scope.assets():
		return
	R56Polish.apply(room, area, id)
	_note("polish:%s/%s" % [area, id])
