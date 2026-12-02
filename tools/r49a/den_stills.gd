extends Node
## Run 49 lane A: the whole rect of a boss room as 1x stills (640 x 360 tiles, the camera over the room's full rect), joined by tools/r49a/mosaic.py into ONE picture:
## the den (1920 x 1080) beside the R46 shaft (768 x 1776) at the same scale. The hero is hidden, the HUD and boss bar off, the entrance off; the room comes back at the phase
## as a death reload would (collapses done, rings live). A tile's own camera centre is written to tiles.json so the join never guesses.
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r49a/den_stills.tscn -- --scene=den|shaft --phase=1 --out=<abs dir>

var out: String = ""
var phase: int = 1
var which: String = "den"
var _room: Arena46 = null
var _tiles: Array[Vector2] = []
var _i: int = 0
var _f: int = 0
var _meta: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--phase="):
			phase = int(a.substr(8))
		elif a.begins_with("--scene="):
			which = a.substr(8)
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	HeroHud.card_seen = true
	HeroHud.enabled = false
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in ["weapon", "parry", "dash", "double_jump", "grapple"]:
		Kit.unlock(StringName(k))
	F2Tunables.set_value(&"beat_rimefang_entrance", false)
	Arena46.resume_phase = phase
	Arena46.resume_cp = phase
	Arena46._from_death = phase > 1
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	var path: String = Arena49.SCENE_DEN if which == "den" else Arena46.SCENE
	get_tree().change_scene_to_packed(load(path) as PackedScene)
	await get_tree().process_frame
	await get_tree().process_frame
	_room = get_tree().current_scene as Arena46
	if _room == null:
		get_tree().quit(1)
		return
	if which == "den":
		for y: int in [180, 540, 900]:
			for x: int in [320, 960, 1600]:
				_tiles.append(Vector2(x, y))
	else:
		for y: int in [180, 540, 900, 1260, 1596]:
			for x: int in [320, 448]:
				_tiles.append(Vector2(x, y))


func _physics_process(_d: float) -> void:
	if _room == null or not is_instance_valid(_room):
		return
	var h: Hero = _room.hero
	h.invulnerable = true
	if _f == 3:
		_room.entrance_on = false
		_room.set_physics_process(false)  # the room's camera tick would re-window every frame: the stills own the view
		_room.ui.visible = false
		if _room.boss != null and is_instance_valid(_room.boss):
			_room.boss.process_mode = Node.PROCESS_MODE_DISABLED  # frozen where it stands: one leopard in the picture, not one per tile
		_room.cam.set_physics_process(false)  # the stills drive the camera: no follow, no boss focus
	if _i >= _tiles.size():
		var f: FileAccess = FileAccess.open(out.path_join("tiles.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({"scene": which, "phase": phase, "rect": [_room.rect.position.x, _room.rect.position.y, _room.rect.size.x, _room.rect.size.y], "tiles": _meta}))
		f.close()
		get_tree().quit(0)
		return
	_f += 1
	var cam: PixelCamera = _room.cam
	cam.room_rect = _room.rect
	cam.limit_left = int(_room.rect.position.x)
	cam.limit_top = int(_room.rect.position.y)
	cam.limit_right = int(_room.rect.end.x)
	cam.limit_bottom = int(_room.rect.end.y)
	var t: Vector2 = _tiles[_i]
	h.global_position = Vector2(-900.0, -900.0)  # out of every tile
	h.velocity = Vector2.ZERO
	cam.global_position = t
	if _room.get(&"far_sky") != null and which == "den":  # the room's own tick is off: place the deep band as _far_tick would for a camera at this tile's centre
		var fs: Sprite2D = _room.get(&"far_sky") as Sprite2D
		var rc: Vector2 = _room.rect.position + _room.rect.size * 0.5
		fs.position = (rc + (t - rc) * (1.0 - Arena49.FAR_PAR) - fs.texture.get_size() * 0.5).round()
	if _f == 40:
		var c: Vector2 = cam.get_screen_center_position()
		_shot("t%02d" % _i, c)
	elif _f > 44:
		_f = 4
		_i += 1


func _shot(tag: String, centre: Vector2) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % tag))
	_meta.append({"file": "%s.png" % tag, "x": int(roundf(centre.x - 320.0)), "y": int(roundf(centre.y - 180.0))})
