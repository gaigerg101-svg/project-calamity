class_name R53Overlay
extends RefCounted
## Run 53 lead (REDTEAM 2): ONE R53 loader per room. SnowRoom, ForestRoom and the Sapheart's arena call R53Overlay.apply(room, area, id) once at
## the end of _ready. In this order: lane F (data/flow_r53/<area>/<id>.json -> R53Flow.apply), lane V (data/look_r53/... -> R53Look.apply),
## lane A (data/audio_r53/... -> R53Audio.apply). Each hook gets the room and its overlay (an empty Dictionary when the file is missing) and is
## called only when its row acts here (R53Scope). Rows OFF = nothing is read, nothing is added: Run 52 exactly.
## area: "snow" | "wasteland" | "forest" | "deep" | "sapheart"; id: the room's own id (SnowRoom rd["id"], e.g. "trail", "falls").

static var log: Array[String] = []  ## tests: "<lane>:<area>/<id>" per hook called


static func read(key: String, area: String, id: String) -> Dictionary:
	var p: String = "res://data/%s/%s/%s.json" % [key, area, id]
	if not FileAccess.file_exists(p):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return v as Dictionary if v is Dictionary else {}


static func apply(room: Node2D, area: String, id: String) -> void:
	if room == null:
		return
	if R53Scope.flow():
		R53Flow.apply(room, area, id, read("flow_r53", area, id))
		log.append("flow:%s/%s" % [area, id])
	if R53Scope.look():
		R53Look.apply(room, area, id, read("look_r53", area, id))
		log.append("look:%s/%s" % [area, id])
	if R53Scope.audio() or R53Scope.world_anim():
		R53Audio.apply(room, area, id, read("audio_r53", area, id))
		log.append("audio:%s/%s" % [area, id])
	# R54 begin
	R54Overlay.apply(room, area, id)  # Run 54 lead: lane Q's world fixes for this room, only while R54Scope.fixes()
	# R54 end
	# R55 begin
	R55Overlay.apply(room, area, id)  # Run 55 lead: lane N's placements (R55Scope.new_enemies()) and lane D's world art (R55Scope.world_art()) for this room
	# R55 end
	# R56 begin
	R56Places.apply_room(room, area, id)  # Run 56 lead: lane P's asset polish for this room, only while R56Scope.assets()
	# R56 end
