class_name R54Overlay
extends RefCounted
## Run 54 lead: ONE R54 room hook. R53Overlay.apply (called once at the end of _ready in SnowRoom, WastelandRoom, ForestRoom and the Sapheart's
## arena) ends by calling R54Overlay.apply(room, area, id). Lane Q's world fixes: data/fix_r54/<area>/<id>.json -> R54World.apply, only while
## R54Scope.fixes(). Row OFF = nothing is read, nothing is added: Run 53 exactly.
## area: "snow" | "wasteland" | "forest" | "deep" | "sapheart"; id: the room's own id.

static var log: Array[String] = []  ## tests: "world:<area>/<id>" per hook called


static func apply(room: Node2D, area: String, id: String) -> void:
	if room == null or not R54Scope.fixes():
		return
	R54World.apply(room, area, id, R53Overlay.read("fix_r54", area, id))
	log.append("world:%s/%s" % [area, id])
