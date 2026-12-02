extends Node
## Run 16 lane D: stills of the eye trail at 1x in a real window: at rest, running, dashing, jumping and falling, in the lab (light), the Pitch
## room (dark) and the opening fall. Windowed:
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16d/eye_stills.tscn
## Writes proofs/r16/d/eye/raw/<room>_<act>_<n>.png (the whole 640x360 frame) and index.json (where he is in each frame);
## tools/r16d/eye_sheet.py crops and builds the 3x contact sheet. Never saves GG's files (godot_slot's own user://; persist off).

const OUT: String = "res://proofs/r16/d/eye/raw/"
const ROOMS: Dictionary = {
	"lab": "res://rooms/test/movement_lab.tscn",
	"pitch": "res://rooms/light/pitch_room.tscn",
	"pitch_off": "res://rooms/light/pitch_room.tscn",  # the same run with EYE TRAIL off: what in a frame is the room's own light and what is the trail
	"fall": "res://rooms/finale/opening.tscn",
}

var _index: Array = []
var _room: Node = null
var _hero: Hero = null


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for key: String in ROOMS:
		await _room_shots(key, String(ROOMS[key]))
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT + "index.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(_index, " "))
	f.close()
	get_tree().quit(0)


func _room_shots(key: String, path: String) -> void:
	if _room != null:
		remove_child(_room)
		_room.queue_free()
		await _ticks(2)
	Beats.reset_for_test()
	EyeTrail.register_f2()
	F2Tunables.set_value(EyeTrail.ROW, key != "pitch_off")
	_room = (load(path) as PackedScene).instantiate()
	_room.name = "World"
	add_child(_room)
	await _ticks(30)
	_hero = _room.get_node(^"Hero") as Hero
	if key == "fall":
		for i: int in 3:  # the tumble while he sleeps: his eye is dark (Run 16: it lights in the awakening)
			await _ticks(12)
			await _save(key, "tumble_dark", i)
		var room: OpeningFall = _room as OpeningFall
		var guard: int = 0
		while not (room.awake and room.stage == &"lesson") and guard < 600:  # pass 3's capture bug: the fall row was taken before his eye was lit
			await _ticks(1)
			guard += 1
		for i2: int in 5:
			await _ticks(5)
			await _save(key, "fall", i2)
		return
	await _ticks(70)
	for i: int in 3:
		await _ticks(9)
		await _save(key, "rest", i)
	Input.action_press(&"move_right")
	await _ticks(26)
	for i2: int in 3:
		await _ticks(5)
		await _save(key, "run", i2)
	Input.action_press(&"dash")
	var waited: int = 0
	while _hero.state != &"dash" and waited < 12:  # pass 1's capture bug: the frames were taken whether he dashed or not
		await _ticks(1)
		waited += 1
	Input.action_release(&"dash")
	print("[r16d-eye] dash state %s after %d ticks, mana %.0f, ready in %d" % [_hero.state, waited, _hero.combat.mana, _hero._dash_ready_tick - _hero.tick])
	for i3: int in 4:
		await _ticks(2)
		await _save(key, "dash", i3)
	Input.action_release(&"move_right")
	await _ticks(40)
	Input.action_press(&"move_left")
	await _ticks(24)
	for i4: int in 2:
		await _ticks(5)
		await _save(key, "run_left", i4)
	Input.action_press(&"jump")
	for i5: int in 4:
		await _ticks(7)
		await _save(key, "jump", i5)
	Input.action_release(&"jump")
	for i6: int in 3:
		await _ticks(7)
		await _save(key, "drop", i6)
	Input.action_release(&"move_left")
	await _ticks(50)
	await _save(key, "rest_left", 0)
	Input.action_press(&"jump")  # a jump straight up: the trail hangs down behind him
	for i7: int in 3:
		await _ticks(5)
		await _save(key, "jump_up", i7)
	Input.action_release(&"jump")


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _to_srgb(src: Image) -> Image:
	var out: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	return out


func _save(room: String, act: String, n: int) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
		img = _to_srgb(img)
	var file: String = "%s_%s_%d.png" % [room, act, n]
	img.save_png(ProjectSettings.globalize_path(OUT + file))
	var at: Vector2 = _hero.get_global_transform_with_canvas().origin
	var e: EyeTrail = EyeTrail.of(_hero)
	_index.append({"file": file, "room": room, "act": act, "x": at.x, "y": at.y, "len": e.length_px if e != null else -1.0, "px": e.drawn_px if e != null else -1,
		"face_px": e.face_px if e != null else -1, "socket": e.from_socket if e != null else false, "anim": String(_hero.visual.sprite.animation) if _hero.visual.sprite != null else ""})
	print("[r16d-eye] %s len %.1f" % [file, e.length_px if e != null else -1.0])
