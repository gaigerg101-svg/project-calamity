extends Node
## Run 32 lane P: the static dump tools/r32/contact_check.py reads. Each BEGIN room (up to the Sapheart) is launched as the game launches it,
## settles, and (a long or streamed room) is swept by moving the hero + camera across it, so every chunk streams in once. Written per room to
## <out>/<room>/dump.json:
##   room      {x0, x1, floor_y}                       the walkable extent (room_w meta / the Forest's room_w)
##   colliders [{name, pts, one_way, kind}]            every StaticBody2D/AnimatableBody2D shape (tools/r30/collider_dump.gd), world px
##   items     [{name, path, cls, z, tex, src, dst, flip_h, flip_v, alpha, actor, ui, layer, poly, color}]
##             every visible Sprite2D / AnimatedSprite2D / Polygon2D in world space: tex = a res:// PNG (or <out>/<room>/tex/<n>.png for a
##             texture made at run time), src = the drawn part of it [x, y, w, h], dst = its world rect [x0, y0, x1, y1]; z = its effective
##             z_index; actor = under a CharacterBody2D / an enemy / the hero; ui = under a CanvasLayer; layer = a parallax picture (Art_* but
##             play, a Far*/Layer_* holder of the Forest)
## Run it (one Godot, its own user://):
##   python tools/godot_slot.py --timeout 400 -- --headless --path . res://tools/r32/contact_dump.tscn -- --out=<abs dir> [--rooms=road,town]

const ROOMS: Dictionary[String, String] = {
	"home": "res://rooms/story/home28.tscn",
	"town": "res://rooms/story/town.tscn",
	"street": "res://rooms/story/street.tscn",
	"training": "res://rooms/story/training.tscn",
	"evening": "res://rooms/story/evening.tscn",
	"road": "res://rooms/story/road.tscn",
	"cliff": "res://rooms/story/cliff.tscn",
	"awakening": "res://rooms/story/awakening29.tscn",
	"forest": "res://rooms/forest/forest.tscn",
	"deep": "res://rooms/forest/deep.tscn",
	"sapheart": "res://rooms/boss/forest_boss.tscn",
}
const SETTLE_F: int = 40
const SWEEP_F: int = 8

var out: String = ""
var rooms: Array[String] = []
var _room: Node = null
var _acc_cols: Dictionary = {}
var _acc_items: Dictionary = {}
var _tex_n: int = 0
var _tex_saved: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	Story.scene_handler = func(_p: String) -> void: pass  # a room that ends never changes the scene under the dump
	Story.headless_on = true  # the story's own flow (headless keeps Run 26's BEGIN otherwise): the rooms as BEGIN builds them
	Story.active = true
	rooms.assign(ROOMS.keys())
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--rooms="):
			rooms.assign(a.substr(8).split(",", false))
	if out == "":
		push_error("contact_dump: --out=<dir> is required")
		get_tree().quit(2)
		return
	await get_tree().process_frame
	for id: String in rooms:
		if ROOMS.has(id) and ResourceLoader.exists(ROOMS[id]):
			await _dump(id, ROOMS[id])
		else:
			print("R32 DUMP skip %s (no scene)" % id)
	print("R32 DUMP DONE %d" % rooms.size())
	get_tree().quit(0)


func _dump(id: String, path: String) -> void:
	_acc_cols = {}
	_acc_items = {}
	_tex_saved = {}
	var dir: String = out.path_join(id)
	DirAccess.make_dir_recursive_absolute(dir.path_join("tex"))
	var ps: PackedScene = load(path) as PackedScene
	_room = ps.instantiate()
	get_tree().root.add_child(_room)
	get_tree().current_scene = _room
	for i: int in SETTLE_F:
		await get_tree().physics_frame
	var x0: float = 0.0
	var x1: float = float(_meta_w())
	var fy: float = float(_meta_floor())
	_collect(dir)
	var hero: Node2D = _find_hero()
	if hero != null and x1 > 700.0:
		if hero.has_method(&"set") and "invulnerable" in hero:
			hero.set(&"invulnerable", true)
		var x: float = 160.0
		var y: float = hero.global_position.y
		var scene0: Node = get_tree().current_scene
		while x < x1 - 40.0:  # never into the exit (the Forest's far edge leads on to the Deep: L's note)
			if not is_instance_valid(hero) or not hero.is_inside_tree() or get_tree().current_scene != scene0:
				break
			hero.global_position = Vector2(x, y)
			if hero is CharacterBody2D:
				(hero as CharacterBody2D).velocity = Vector2.ZERO
			var cam: Camera2D = get_viewport().get_camera_2d()
			if cam != null:
				cam.global_position = Vector2(x, cam.global_position.y)
			for i: int in SWEEP_F:
				await get_tree().physics_frame
			_collect(dir)
			x += 240.0
	var f: FileAccess = FileAccess.open(dir.path_join("dump.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"room": {"id": id, "scene": path, "x0": x0, "x1": x1, "floor_y": fy},
		"colliders": _acc_cols.values(), "items": _acc_items.values()}, " "))
	f.close()
	print("R32 DUMP %s: %d colliders, %d items, w %d" % [id, _acc_cols.size(), _acc_items.size(), int(x1)])
	for c: Node in get_tree().root.get_children():
		if c != self and not (String(c.name) in _autoloads()):
			c.queue_free()
	_room = null
	for i: int in 4:
		await get_tree().process_frame


func _autoloads() -> Array[String]:
	var out: Array[String] = []
	for prop: Dictionary in ProjectSettings.get_property_list():
		var nm: String = String(prop["name"])
		if nm.begins_with("autoload/"):
			out.append(nm.substr(9))
	return out


func _meta_w() -> int:
	if not is_instance_valid(_room):
		_room = get_tree().current_scene
	for n: Node in [_room] + _room.find_children("*", "Node2D", true, false):
		if n.has_meta(&"room_w"):
			return int(n.get_meta(&"room_w"))
	if "room_w" in _room:
		return int(_room.get(&"room_w"))
	return 640


func _meta_floor() -> int:
	for n: Node in [_room] + _room.find_children("*", "Node2D", true, false):
		if n.has_meta(&"floor_y"):
			return int(n.get_meta(&"floor_y"))
	if "floor_y" in _room:
		return int(_room.get(&"floor_y"))
	return 320


func _find_hero() -> Node2D:
	for n: Node in get_tree().root.find_children("*", "Hero", true, false):
		return n as Node2D
	var h: Node = _room.get_node_or_null(^"Hero")
	return h as Node2D


func _collect(dir: String) -> void:
	var root: Node = get_tree().root  # a room may replace itself (the Deep, the Sapheart's wide arena): everything under the root but this node
	for c: Node in root.get_children():
		if c != self and not c.is_queued_for_deletion():
			ColliderDump.collect(c, _acc_cols)
	for n: Node in root.find_children("*", "CanvasItem", true, false):
		if n is Sprite2D or n is AnimatedSprite2D or n is Polygon2D:
			var key: String = str(n.get_path())
			if _acc_items.has(key):
				continue
			var d: Dictionary = _item(n as Node2D, dir)
			if not d.is_empty():
				_acc_items[key] = d


func _flags(n: Node) -> Dictionary:
	var actor: bool = false
	var ui: bool = false
	var layer: bool = false
	var p: Node = n
	while p != null and p != get_tree().root:
		if p is CharacterBody2D or p is RigidBody2D or p.is_in_group(&"enemies") or p is Hero or p.scene_file_path.begins_with("res://game/npc/") \
				or p.scene_file_path.begins_with("res://game/enemies/") or p.get_class() == "Node2D" and p.get_script() != null and String((p.get_script() as Script).resource_path).contains("story_scene"):
			actor = true
		if p is CanvasLayer or p is Control:
			ui = true
		var nm: String = String(p.name)
		if (nm.begins_with("Art_") and not nm.contains("play")) or nm.begins_with("Layer_") or (nm.begins_with("Far") and p.get_parent() == _room) or nm.begins_with("Sky"):
			layer = true
		if p.is_in_group(&"fx_layer") or nm == "Effects":
			actor = true
		p = p.get_parent()
	return {"actor": actor, "ui": ui, "layer": layer}


func _eff_z(n: CanvasItem) -> int:
	var z: int = 0
	var p: Node = n
	while p is CanvasItem:
		z += (p as CanvasItem).z_index
		if not (p as CanvasItem).z_as_relative:
			break
		p = p.get_parent()
	return z


func _vis(n: CanvasItem) -> bool:
	return n.is_visible_in_tree() and n.modulate.a > 0.01 and n.self_modulate.a > 0.01


func _tex_ref(t: Texture2D, src: Rect2, dir: String) -> Array:
	## [path, src rect]: a PNG on disk when the texture has one (an AtlasTexture: its atlas + region), else the image saved under tex/.
	if t is AtlasTexture:
		var at: AtlasTexture = t as AtlasTexture
		var r: Rect2 = at.region
		return _tex_ref(at.atlas, Rect2(src.position + r.position, src.size), dir)
	var rp: String = t.resource_path
	if rp != "" and not rp.contains("::") and rp.get_extension() == "png":
		return [rp, src]
	var k: int = t.get_instance_id()
	if not _tex_saved.has(k):
		var img: Image = t.get_image()
		if img == null or img.is_empty():
			return ["", src]
		img.decompress()
		var fn: String = dir.path_join("tex/t%d.png" % _tex_n)
		_tex_n += 1
		img.save_png(fn)
		_tex_saved[k] = fn
	return [_tex_saved[k], src]


func _item(n: Node2D, dir: String) -> Dictionary:
	var ci: CanvasItem = n as CanvasItem
	if not _vis(ci):
		return {}
	var fl: Dictionary = _flags(n)
	var d: Dictionary = {"name": str(n.get_path()).replace("/root", ""), "cls": n.get_class(), "z": _eff_z(ci),
		"alpha": ci.modulate.a * ci.self_modulate.a, "actor": fl["actor"], "ui": fl["ui"], "layer": fl["layer"]}
	var t: Transform2D = n.global_transform
	if n is Polygon2D:
		var pg: Polygon2D = n as Polygon2D
		if pg.texture != null or pg.polygon.size() < 3:
			return {}
		var pts: Array = []
		for c: Vector2 in pg.polygon:
			var q: Vector2 = t * (c + pg.offset)
			pts.append([roundf(q.x), roundf(q.y)])
		d["poly"] = pts
		d["color"] = [pg.color.r, pg.color.g, pg.color.b, pg.color.a * d["alpha"]]
		return d
	var tex: Texture2D = null
	var lr: Rect2 = Rect2()
	var src: Rect2 = Rect2()
	var fh: bool = false
	var fv: bool = false
	if n is Sprite2D:
		var s: Sprite2D = n as Sprite2D
		tex = s.texture
		if tex == null:
			return {}
		lr = s.get_rect()
		var full: Rect2 = Rect2(Vector2.ZERO, tex.get_size())
		if s.region_enabled:
			full = s.region_rect
		var fw: float = full.size.x / float(s.hframes)
		var fhh: float = full.size.y / float(s.vframes)
		src = Rect2(full.position + Vector2(float(s.frame_coords.x) * fw, float(s.frame_coords.y) * fhh), Vector2(fw, fhh))
		fh = s.flip_h
		fv = s.flip_v
	elif n is AnimatedSprite2D:
		var a: AnimatedSprite2D = n as AnimatedSprite2D
		if a.sprite_frames == null or not a.sprite_frames.has_animation(a.animation):
			return {}
		tex = a.sprite_frames.get_frame_texture(a.animation, a.frame)
		if tex == null:
			return {}
		var sz: Vector2 = tex.get_size()
		lr = Rect2((-sz * 0.5 if a.centered else Vector2.ZERO) + a.offset, sz)
		src = Rect2(Vector2.ZERO, sz)
		fh = a.flip_h
		fv = a.flip_v
	var ref: Array = _tex_ref(tex, src, dir)
	if String(ref[0]) == "":
		return {}
	var c0: Vector2 = t * lr.position
	var c1: Vector2 = t * lr.end
	if t.x.x < 0.0:
		fh = not fh
	if t.y.y < 0.0:
		fv = not fv
	d["tex"] = ref[0]
	var sr: Rect2 = ref[1]
	d["src"] = [sr.position.x, sr.position.y, sr.size.x, sr.size.y]
	d["dst"] = [roundf(minf(c0.x, c1.x)), roundf(minf(c0.y, c1.y)), roundf(maxf(c0.x, c1.x)), roundf(maxf(c0.y, c1.y))]
	d["flip_h"] = fh
	d["flip_v"] = fv
	return d
