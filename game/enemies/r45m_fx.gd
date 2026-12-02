class_name R45mFx
extends RefCounted
## Run 45 lane M: plays one of this lane's pixelfx sheets (assets/fx/r45m/<name>.png + .json, baked by tools/r45m/shots.py from the pixelfx effect picked by eye: dirt_smoke = impacts/ground-slam in the
## bark ramp, brown smoke + clods; root_spike = nature/earth-spike, bark brown) once at a point, behind the hero, whole pixels, then frees itself. Lane W's rising trees can use `dirt_smoke` the same way
## (GG 22 Nov: "make it brown, smokey, a dirt colour"). The sheet's json = {cell, pivot, pivot_m (the mirrored pivot), frames, fps}; a facing of -1 flips (flip_h only).

static var _frames: Dictionary = {}  ## name -> {"sf": SpriteFrames, "pivot": Vector2, "pivot_m": Vector2}


static func has(name: StringName) -> bool:
	return ResourceLoader.exists("res://assets/fx/r45m/%s.png" % name)


static func _load(name: StringName) -> Dictionary:
	if _frames.has(name):
		return _frames[name] as Dictionary
	var base: String = "res://assets/fx/r45m/%s" % name
	var out: Dictionary = {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json")) if FileAccess.file_exists(base + ".json") else null
	var tex: Texture2D = load(base + ".png") as Texture2D if ResourceLoader.exists(base + ".png") else null
	if v is Dictionary and tex != null:
		var m: Dictionary = v as Dictionary
		var cell: Array = m.get("cell", [0, 0]) as Array
		var pv: Array = m.get("pivot", [0, 0]) as Array
		var pm: Array = m.get("pivot_m", pv) as Array
		var sf: SpriteFrames = SpriteFrames.new()
		sf.add_animation(&"play")
		sf.set_animation_speed(&"play", float(m.get("fps", 15)))
		sf.set_animation_loop(&"play", false)
		for i: int in int(m.get("frames", 1)):
			var at: AtlasTexture = AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(float(i * int(cell[0])), 0.0, float(cell[0]), float(cell[1]))
			sf.add_frame(&"play", at)
		if sf.has_animation(&"default"):
			sf.remove_animation(&"default")
		out = {"sf": sf, "pivot": Vector2(float(pv[0]), float(pv[1])), "pivot_m": Vector2(float(pm[0]), float(pv[1])), "cellx": float(cell[0]), "cell": Vector2(float(cell[0]), float(cell[1])), "tex": tex, "frames": int(m.get("frames", 1)), "fps": int(m.get("fps", 15))}
	_frames[name] = out
	return out


## A looping sheet drawn by a canvas item itself (a flying shot): frame (tick * fps / 60) % frames of `name`, its pivot on the item's origin. False = no such sheet (the caller draws its old picture).
static func draw_loop(ci: CanvasItem, name: StringName, tick: int) -> bool:
	var e: Dictionary = _load(name)
	if e.is_empty() or not e.has("tex"):
		return false
	var cell: Vector2 = e["cell"] as Vector2
	var step: int = maxi(1, int(round(60.0 / float(maxi(1, int(e["fps"]))))))
	var col: int = (tick / step) % maxi(1, int(e["frames"]))
	ci.draw_texture_rect_region(e["tex"] as Texture2D, Rect2(-(e["pivot"] as Vector2), cell), Rect2(Vector2(float(col) * cell.x, 0.0), cell))
	return true


## Plays `name` with its pivot on `at` (world px). Returns the sprite or null (no sheet).
static func play(tree: SceneTree, name: StringName, at: Vector2, facing: int = 1, behind: bool = true) -> AnimatedSprite2D:
	var e: Dictionary = _load(name)
	if tree == null or e.is_empty():
		return null
	var s: AnimatedSprite2D = AnimatedSprite2D.new()
	s.name = "R45mFx_%s" % name
	s.sprite_frames = e["sf"] as SpriteFrames
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.flip_h = facing < 0
	var pv: Vector2 = (e["pivot_m"] as Vector2) if facing < 0 else (e["pivot"] as Vector2)
	s.offset = -pv
	s.z_index = -1 if behind else 2
	IchorDrop.layer(tree).add_child(s)
	s.global_position = at.round()
	s.animation_finished.connect(s.queue_free)
	s.play(&"play")
	return s
