class_name WastelandItems
extends RefCounted
## Run 41 B: the factory for the Wasteland chunk's `items` ([{k, x, y, ...}], chunk-local px, world y), the Snow's idea in the Wasteland's own classes:
##   vent (HotVent: x, y = the column's top-left, w, h; period/blow/tell/phase/teach)   ring (WlRing)   lantern (WlLantern)   spawn (an enemy scene by kind)
## Enemy scenes: data/wasteland/enemies.json maps a kind ("trooper") to its scene (lane E's file); without it the three Run 31 scenes.

const ENEMIES_PATH: String = "res://data/wasteland/enemies.json"
const DEFAULT_SCENES: Dictionary[String, String] = {
	"trooper": "res://game/enemies/wasteland/trooper.tscn",
	"grenadier": "res://game/enemies/wasteland/grenadier.tscn",
	"mule": "res://game/enemies/wasteland/mule.tscn",
}

static var _map: Dictionary = {}
static var _map_loaded: bool = false


static func reset_for_test() -> void:
	_map = {}
	_map_loaded = false


static func scene_path(kind: String) -> String:
	if not _map_loaded:
		_map_loaded = true
		if FileAccess.file_exists(ENEMIES_PATH):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(ENEMIES_PATH))
			_map = v as Dictionary if v is Dictionary else {}
	var p: String = String(_map.get(kind, ""))
	if p == "" or not ResourceLoader.exists(p):
		p = String(DEFAULT_SCENES.get(kind, ""))
	return p


static func make(it: Dictionary, chunk: Node2D, room: WastelandRoom) -> Node2D:
	var k: String = String(it.get("k", ""))
	var n: Node2D = null
	match k:
		"vent":
			var v: HotVent = HotVent.new()
			v.name = "Vent%d" % chunk.get_child_count()
			v.column = Rect2(Vector2.ZERO, Vector2(float(it.get("w", 48.0)), float(it.get("h", 200.0))))
			v.period = int(it.get("period", 0))
			v.blow = int(it.get("blow", 100))
			v.tell = int(it.get("tell", 30))
			v.phase = int(it.get("phase", 0))
			v.teach = bool(it.get("teach", false))
			v.rich = true
			v.greybox = bool(chunk.get("greybox")) and room != null and room.needs_plates()
			n = v
			if chunk is WastelandChunk:
				(chunk as WastelandChunk).vent_nodes.append(v)
		"ring":
			n = WlRing.new()
		"lantern":
			var l: WlLantern = WlLantern.new()
			l.lantern_id = String(it.get("id", ""))
			n = l
		"spawn":
			n = _spawn(it, chunk)
		"cache":  # Run 44 D: a small Ichor cache on a second route (the Forest's IchorCache: touched, it breaks into Ichor; taken stays taken)
			var c: IchorCache = IchorCache.new()
			c.cache_id = String(it.get("id", ""))
			c.ichor = int(it.get("ichor", 6))
			n = c
	if n == null:
		return null
	n.position = Vector2(float(it.get("x", 0.0)), float(it.get("y", 0.0)))
	chunk.add_child(n)
	return n


## An enemy: its scene by kind (a put-down one stays down while the place lasts), else nothing.
static func _spawn(it: Dictionary, chunk: Node2D) -> Node2D:
	if not WastelandChunk.spawn_on:
		return null
	var kind: String = String(it.get("kind", ""))
	var key: String = "%s:%s" % [chunk.name, String(it.get("id", kind))]
	if WastelandRoom.killed.has(key):
		return null
	var path: String = scene_path(kind)
	if path == "":
		return null
	var ps: PackedScene = WastelandRoom.enemy_cache.get(path, null) as PackedScene
	if ps == null:
		ps = load(path) as PackedScene
		WastelandRoom.enemy_cache[path] = ps
	var e: Node2D = ps.instantiate() as Node2D
	if e == null:
		return null
	e.set_meta(&"wl_key", key)
	if it.has("wake"):
		e.set(&"wake_px", float(it["wake"]))
	if it.has("props"):  # Run 44 D for E: a spawn row's per-spawn props (spawns44.json: first_tell_f, wake_cd_f, lob_any_foot; the enemy scripts default them off, so place41 is untouched)
		for pk: String in (it["props"] as Dictionary):
			e.set(StringName(pk), (it["props"] as Dictionary)[pk])
	return e
