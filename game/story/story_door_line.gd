class_name StoryDoorLine
extends Node
## Run 27 T, beat 8: at each Trials room's door in BEGIN, Desire speaks once (data/story/lines.json "trials_doors": room id -> line id;
## helpful, credit, contradiction, contempt, hunger): opal words by his eye (StoryLines), after the room's name card has gone (no UI on UI).
## Once a room a chain: a death's restart does not say it again (Chain passes no line on a restart; `said_rooms` keeps the rest).

const DELAY_F: int = 150  ## after the room card (about 2.3 s), so the two never stand together

static var said_rooms: Dictionary = {}  ## room id -> true, this chain (Chain.start clears it through Story.begin)

var hero: Node2D = null
var line_id: String = ""
var room_id: String = ""
var f: int = 0


static func line_for(id: String) -> String:
	return str((StoryLines.data().get("trials_doors", {}) as Dictionary).get(id, ""))


static func attach(room: Node, h: Node2D, id: String) -> StoryDoorLine:
	var l: String = line_for(id)
	if l == "" or room == null or h == null or said_rooms.has(id):
		return null
	var d: StoryDoorLine = StoryDoorLine.new()
	d.name = "StoryDoorLine"
	d.hero = h
	d.line_id = l
	d.room_id = id
	room.add_child(d)
	return d


func _physics_process(_d: float) -> void:
	f += 1
	if f < DELAY_F or ChainRoomCard.up():
		return
	if hero != null and is_instance_valid(hero) and hero.is_inside_tree():
		StoryLines.say(line_id, hero)
		said_rooms[room_id] = true
	queue_free()
