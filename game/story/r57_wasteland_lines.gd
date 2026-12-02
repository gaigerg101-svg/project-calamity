class_name R57WastelandLines
extends Node
## Run 57 lane S (STORY > R57 WASTELAND LINES, row r57_lines, through R57Scope.lines(); OFF by default: draft words on GG's screen are his
## call): the Wasteland's eight WRITTEN lines (data/story/wasteland.json, wl_*: Run 31's, never said on today's route) said on the hard
## Wasteland (rooms/wasteland/place44.tscn) where each one belongs. No line is written or changed here: the ids are the file's own.
## Run 31's WastelandBeats placed them on the old layout (its FLASK_X, PIPE_X...); place44's things stand elsewhere, so the spots below are
## place44's own (rooms/wasteland/place44.json: the dead soldier at the picket x 262, the first vent x 1740, the wire field W2 from x 3210,
## the pipe x 8162, the dying soldier in the trench pit x 15571, the rise at W4's end). Each line is said once a visit, when he first passes
## its spot (when no other line is on screen: a waiting line would be replaced unseen), once a run (a death's restart or a second visit says nothing again; a new BEGIN resets: reset()); one line at a time (StoryLines
## queues them). Only on place44 (rd["id"] == "place44": the Eye's arena is a WastelandRoom too); never the finale.

const SPOTS: Array[Dictionary] = [
	{"id": "wl_arrive", "x": 112.0},  ## W1: just in (his first steps from x 96), the warm river
	{"id": "wl_flask", "x": 262.0},  ## W1: the dead soldier at the picket (his flask)
	{"id": "wl_flask_d", "x": 262.0},  ## Desire answers his thought
	{"id": "wl_cloak", "x": 1690.0, "rising": true},  ## W1: the first vent (x 1740) lifts him: the cloak catches the wind
	{"id": "wl_prints", "x": 3260.0, "spared": true},  ## W2: the wire field: her tracks (only when Rimefang was spared)
	{"id": "wl_pipe_d", "x": 8162.0},  ## W3: the pipe running north
	{"id": "wl_salute", "x": 15520.0, "soldier": Vector2(15571.0, 440.0)},  ## W4: the dying soldier in the trench's pit salutes the eye
	{"id": "wl_rail", "x": 17571.0},  ## W4's end, up out of the trench: the rails past the rise
]
const RISE_PX: float = 160.0  ## the vent's line: said while he rises within this many px past its spot

var room: Node = null
var hero: Node2D = null
var said: Array[String] = []  ## ids met this visit (said, or passed by their rule) (tests, the walk)
static var said_run: Array[String] = []  ## ids said this run (once a run)
var _soldier: Node2D = null


## Adds the lines to a place44 room (the room's R57S hunk calls it only while R57Scope.lines() acts).
static func attach(r: Node, h: Node2D) -> R57WastelandLines:
	var n: R57WastelandLines = R57WastelandLines.new()
	n.name = "R57WastelandLines"
	n.room = r
	n.hero = h
	r.add_child(n)
	return n


func _physics_process(_d: float) -> void:
	if hero == null or not is_instance_valid(hero) or not R57Scope.lines():
		return
	var hx: float = hero.global_position.x
	for s: Dictionary in SPOTS:
		var id: String = String(s["id"])
		if said.has(id) or hx < float(s["x"]):
			continue
		if said_run.has(id):
			said.append(id)
			continue
		if bool(s.get("rising", false)):
			if hx > float(s["x"]) + RISE_PX:
				said.append(id)  # passed without the vent's lift: not said
				continue
			if not (hero is CharacterBody2D) or (hero as CharacterBody2D).velocity.y > -60.0:
				continue
		if bool(s.get("spared", false)) and not spared_rimefang():
			said.append(id)  # she was killed (or never met): her tracks are not his to see
			continue
		if StoryLines.busy():
			return  # one line at a time: a line asked for while another waits would replace the waiting one unseen (the flask's, at the walk)
		var at: Node2D = hero
		if s.has("soldier"):
			at = _soldier_at(s["soldier"] as Vector2)
		said.append(id)
		said_run.append(id)
		StoryLines.say(id, at)


## The dying soldier's place (painted into the play art): his words stand over it.
func _soldier_at(p: Vector2) -> Node2D:
	if _soldier == null:
		_soldier = Node2D.new()
		_soldier.name = "R57SoldierSpot"
		add_child(_soldier)
	_soldier.global_position = p
	return _soldier


## Rimefang spared this session (her fight's own memory; &"" when never met).
static func spared_rimefang() -> bool:
	return Rimefang.result_memory == &"spared"


## A new BEGIN (Story.begin) or a test: every line may be said again.
static func reset() -> void:
	said_run.clear()
