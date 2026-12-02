class_name R55World
extends RefCounted
## Run 55 lane D: the world-art hook for one room. Called by R55Overlay.apply only while R55Scope.world_art() (WORLD > R55 WORLD ART, OFF by
## default: painted scenery waits for GG's word), with data = data/world_r55/<area>/<id>.json ({} when missing). Row OFF = this is never called:
## Run 54 exactly. New layers are `*_r55` files under art/arenas/**; style = our own kept art (never a mock-up).
## data:
##   "hide":   [<sprite name>, ...]  the room's own band sprites to hide while it is ON (a Snow band sprite is named "<sub>_<layer id>", SnowRoom._build_layers)
##   "layers": [{id, path, scroll, x, y, z}]  painted bands, placed as SnowRoom places its own: a holder per scroll factor that the room moves with the
##             camera (SnowRoom._far_layer), the sprite at (x, y) inside it (one picture for the whole room)
##   "props":  [{id, path, x, y, z}]  a painting placed in the WORLD (scroll 1: the play layer's depth, e.g. a rock face over a void), behind the hero
##   "retexture": {<sprite name>: <path>}  a band sprite another overlay made (e.g. R53Look's "mountain_mid_r53") gets a new picture of the same size

static var log: Array[String] = []  ## tests: "<what>:<area>/<id>" per thing added or hidden


static func apply(room: Node2D, area: String, id: String, data: Dictionary) -> void:
	if room == null or data.is_empty():
		return
	for hv: Variant in (data.get("hide", []) as Array):
		for n: Node in room.find_children(String(hv), "Sprite2D", true, false):
			(n as Sprite2D).visible = false
			log.append("hide:%s:%s/%s" % [String(hv), area, id])
	var rt: Dictionary = data.get("retexture", {}) as Dictionary
	for nm: Variant in rt.keys():
		var tp: String = String(rt[nm])
		if not ResourceLoader.exists(tp):
			continue
		for n: Node in room.find_children(String(nm), "Sprite2D", true, false):
			(n as Sprite2D).texture = load(tp) as Texture2D  # the band keeps its holder, place, scroll and its look's haze material: only the picture changes
			log.append("retexture:%s:%s/%s" % [String(nm), area, id])
	for lv: Variant in (data.get("layers", []) as Array):
		var ld: Dictionary = lv as Dictionary
		var path: String = String(ld.get("path", ""))
		if not ResourceLoader.exists(path) or not room.has_method(&"_far_layer"):
			continue
		var f: float = float(ld.get("scroll", 0.1))
		var holder: Node2D = room.call(&"_far_layer", f, int(ld.get("z", -85))) as Node2D
		holder.name = "R55Band_%s" % String(ld.get("id", "band"))
		var sp: Sprite2D = _sprite(path, String(ld.get("id", "band")))
		sp.position = Vector2(float(ld.get("x", 0.0)), float(ld.get("y", 0.0)))
		holder.add_child(sp)
		log.append("layer:%s:%s/%s" % [String(ld.get("id", "")), area, id])
	for pv: Variant in (data.get("props", []) as Array):
		var pd: Dictionary = pv as Dictionary
		var pp: String = String(pd.get("path", ""))
		if not ResourceLoader.exists(pp):
			continue
		var ps: Sprite2D = _sprite(pp, String(pd.get("id", "prop")))
		ps.position = Vector2(float(pd.get("x", 0.0)), float(pd.get("y", 0.0)))
		ps.z_index = int(pd.get("z", -60))
		room.add_child(ps)
		log.append("prop:%s:%s/%s" % [String(pd.get("id", "")), area, id])


static func _sprite(path: String, nm: String) -> Sprite2D:
	var sp: Sprite2D = Sprite2D.new()
	sp.name = "R55_%s" % nm
	sp.texture = load(path) as Texture2D
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return sp
