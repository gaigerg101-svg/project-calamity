extends Node
## Run 16 lane D: the awakening in the opening fall as a 12 fps strip (every 5th tick), from his tumble to the first lesson. Windowed:
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16d/awaken_strip.tscn
## Writes proofs/r16/d/awaken/raw/f_<tick>.png (640x360) and index.json; tools/r16d/strip_sheet.py builds the sheets.
## A second pass presses the skip key in the middle of the beat and checks the fall goes straight on (index.json "skip").

const OUT: String = "res://proofs/r16/d/awaken/raw/"
const FROM: int = 50
const TO: int = 315
const EVERY: int = 5

var _index: Array = []
var _room: OpeningFall = null


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _load()
	for t: int in range(1, TO + 1):
		await get_tree().physics_frame
		if t >= FROM and (t - FROM) % EVERY == 0:
			await _save(t)
	var skip: Dictionary = await _skip_pass()
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT + "index.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"frames": _index, "skip": skip}, " "))
	f.close()
	get_tree().quit(0)


func _load() -> void:
	if _room != null:
		remove_child(_room)
		_room.queue_free()
		await get_tree().physics_frame
	Beats.clear()
	_room = (load("res://rooms/finale/opening.tscn") as PackedScene).instantiate() as OpeningFall
	_room.name = "World"
	add_child(_room)


## Esc / Enter in the middle of the beat: the marks still run (his eye is lit, the rain falls), the bars go, the first lesson starts.
func _skip_pass() -> Dictionary:
	Beats.reset_for_test()  # pass 1's capture bug: the beat's 10 s cooldown refused it on this second load, so nothing was skipped
	await _load()
	var out: Dictionary = {}
	for t: int in 400:
		await get_tree().physics_frame
		if _room.stage == &"awaken" and _room.stage_f == 30:
			out["beat_at_skip"] = String(Beats.current())
			Beats.skip()
			out["skipped_at_tick"] = t
		if _room.stage == &"lesson" and not out.has("lesson_at_tick"):
			out["lesson_at_tick"] = t
			for w: int in 3:  # pass 2's capture bug: the trail node shows itself on its own next tick
				await get_tree().physics_frame
			break
	var e: EyeTrail = EyeTrail.of(_room.hero)
	out["awake"] = _room.awake
	out["eye_lit"] = e != null and e.lit and e.visible
	out["marks"] = _room.awaken_marks.map(func(m: StringName) -> String: return String(m))
	out["rain_paused"] = _room.sky.paused
	out["input_locked"] = not _room.hero.input.enabled
	out["beat_playing"] = Beats.is_playing()
	print("[r16d-awaken] skip pass: %s" % out)
	return out


func _to_srgb(src: Image) -> Image:
	var out: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	return out


func _save(t: int) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
		img = _to_srgb(img)
	var file: String = "f_%03d.png" % t
	img.save_png(ProjectSettings.globalize_path(OUT + file))
	var hero: Hero = _room.hero
	var at: Vector2 = hero.get_global_transform_with_canvas().origin
	var e: EyeTrail = EyeTrail.of(hero)
	var eye: Vector2 = (e.eye_world() - hero.global_position + at) if e != null else at + Vector2(0, -43)  # pass 1's capture bug: `eye` is stale while it is dark
	var body: Vector2 = at + Vector2(-6.0 * float(hero.facing), -24.0)  # session 4: the middle of his body (the coat is behind his head: the eye crop cut it off)
	if Beats.overlay.smash_on:  # the instant 2x: the quarter from smash_origin fills the screen
		eye = (eye - Vector2(Beats.overlay.smash_origin)) * 2.0
		body = (body - Vector2(Beats.overlay.smash_origin)) * 2.0
	_index.append({"file": file, "tick": t, "x": at.x, "y": at.y, "ex": eye.x, "ey": eye.y, "stage": String(_room.stage), "beat": String(Beats.current()),
		"bx": body.x, "by": body.y, "frame": hero.visual.sprite.frame if hero.visual.sprite != null else -1, "hang_f": _room.hang_f,
		"lit": e != null and e.lit, "len": e.length_px if e != null else -1.0, "pulse_px": e.pulse_px if e != null else 0, "rain_paused": _room.sky.paused,
		"anim": String(hero.visual.sprite.animation) if hero.visual.sprite != null else ""})
	print("[r16d-awaken] %s %s beat %s lit %s" % [file, _room.stage, Beats.current(), e != null and e.lit])
