class_name BowLayer
extends RefCounted
## Run 09 A1: the bow as its own layer, like the sword (HeroPLVisual._update_sword). ONE bow drawn once in code and pre-rotated OFFLINE
## (tools/pixellab/bow_clip.py: RotSprite, 32 angles, one sheet per draw state: rest and d08..d22, the nock 8..22 px behind the grip). Never rotated
## or scaled here: a cell of a sheet is shown at the bow hand of the drawing on screen, mirrored with flip_h only.
## Every ranger clip (data/anim/hero_pl/bow_*.json, key `bow`) stores per drawing: the bow hand (x, y), the draw state, the angle step that puts the
## string's nock on the back hand, and whether the nocked arrow shows. The arrow is a second layer whose nock sits on the string's nock; it hides when the
## shot leaves (the Projectile flies from the bow hand, socket `bow_string` / `bow_hand`). A third sprite repaints the bow hand's skin over the grip.
## Aim: a press aimed at the mouse turns the bow to the nearest of the 32 angles (11.25 degrees); forward keeps the drawing's own angle (nock on the hand).
## The body is never rotated: other aims show the closest drawing (the forward one).

const INFO_JSON: String = "res://data/anim/hero_pl/bow_layer.json"
const CLIP_DIR: String = "res://data/anim/hero_pl/"
const ART_DIR: String = "res://assets/approved/hero_pl/"
const CLIPS: Array[StringName] = [&"bow_draw", &"bow_loose", &"bow_draw_run", &"bow_loose_run", &"bow_draw_air", &"bow_loose_air",
	&"bow_draw_upfwd", &"bow_loose_upfwd", &"bow_draw_downfwd", &"bow_loose_downfwd"]  ## Run 09 A2: + the running and air versions; A3: + the up-forward and down-forward aims

var bow: Sprite2D
var arrow: Sprite2D
var fist: Sprite2D
var sparks: WeaponSparks = null
var info: Dictionary = {}
var _sheets: Dictionary[String, Texture2D] = {}
var _fists: Dictionary[StringName, Texture2D] = {}
var _keys: Dictionary[StringName, Array] = {}
var shown: bool = false
var flashing: bool = false  ## Run 09 A3: the full-charge flash is on the bow this tick
var pose: Dictionary = {}  ## hero-local: hand, nock, angle_k (screen, mirrored), state, arrow


## Run 09 (aim bands): every ranger clip on disk, data/anim/hero_pl/bow_*.json with a `bow` key list (the bow_layer.json sheet info is not one). Sorted.
static func clips() -> Array[StringName]:
	var out: Array[StringName] = []
	var names: Array[String] = []
	for f: String in DirAccess.get_files_at(CLIP_DIR):
		if f.begins_with("bow_") and f.ends_with(".json") and f != "bow_layer.json":
			names.append(f.get_basename())
	names.sort()
	for n: String in names:
		out.append(StringName(n))
	return out


## Run 24 B (the joins: a room change spent ~100 ms parsing these per hero): parsed once per path, a deep copy handed out.
static var _json_cache: Dictionary = {}


## Run 24 B (the joins): the bow's sheets held once loaded. Nothing else keeps them between heroes, so every new hero (every room) loaded
## them from disk again (~90 ms).
static var _tex_cache: Dictionary = {}


static func _tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex_cache[path] as Texture2D


static func read_json(path: String) -> Dictionary:
	if _json_cache.has(path):
		return (_json_cache[path] as Dictionary).duplicate(true)
	if not FileAccess.file_exists(path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var d: Dictionary = v as Dictionary if v is Dictionary else {}
	_json_cache[path] = d
	return d.duplicate(true)


## The three sprites go beside the body sprite (same parent), in front of it: bow, arrow, then the fist over the grip.
func build(body: AnimatedSprite2D) -> void:
	info = read_json(INFO_JSON)
	if info.is_empty() or body == null:
		return
	for sk: Variant in (info.get("states", {}) as Dictionary).keys():
		var st: Dictionary = (info["states"] as Dictionary)[sk] as Dictionary
		var tex: Texture2D = _tex(ART_DIR + String(st["sheet"]))
		if tex != null:
			_sheets[String(sk)] = tex
	var atex: Texture2D = _tex(ART_DIR + String((info.get("arrow", {}) as Dictionary).get("sheet", "bow/arrow.png")))
	for clip: StringName in clips():
		var cj: Dictionary = read_json(CLIP_DIR + "%s.json" % clip)
		if cj.has("bow"):
			_keys[clip] = cj["bow"] as Array
		var ft: Texture2D = _tex(ART_DIR + "bow/fist_%s.png" % clip)
		if ft != null:
			_fists[clip] = ft
	var par: Node = body.get_parent()
	bow = _sprite("BodyBow", body, null)
	arrow = _sprite("BodyArrow", body, atex)
	fist = _sprite("BodyBowFist", body, null)
	fist.centered = true
	par.add_child(bow)
	par.add_child(arrow)
	par.add_child(fist)
	par.move_child(bow, body.get_index() + 1)
	par.move_child(arrow, bow.get_index() + 1)
	par.move_child(fist, arrow.get_index() + 1)
	sparks = WeaponSparks.new()  # Run 09 A4: the tier-6+ sparks on the bow's edge, behind the body
	sparks.name = "BowSparks"
	sparks.weapon = &"sagitta"
	sparks.source = bow
	par.add_child(sparks)
	par.move_child(sparks, body.get_index())


func _sprite(n: String, body: AnimatedSprite2D, tex: Texture2D) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.name = n
	s.centered = false
	s.region_enabled = true
	s.texture_filter = body.texture_filter
	s.texture = tex
	s.visible = false
	return s


func free_nodes() -> void:
	for s: Node in [bow, arrow, fist, sparks]:
		if s != null and is_instance_valid(s):
			s.queue_free()
	sparks = null
	bow = null
	arrow = null
	fist = null


func has_clip(clip: StringName) -> bool:
	return _keys.has(clip)


func off() -> void:
	if bow != null:
		bow.visible = false
		arrow.visible = false
		fist.visible = false
	shown = false
	pose = {}


## The cell rect of angle step k on a 16 x 2 sheet of 96 px cells.
func _region(k: int) -> Rect2:
	var cell: int = int((info["cell"] as Array)[0])
	var cols: int = int(info.get("columns", 16))
	var kk: int = posmod(k, int(info.get("angles", 32)))
	return Rect2(float((kk % cols) * cell), float(floori(float(kk) / float(cols)) * cell), float(cell), float(cell))


## The nock (string pull point) relative to the grip for `draw` px at angle step k (clockwise on screen, facing right). Same rounding as bow_clip.py.
func nock_offset(draw: int, k: int) -> Vector2i:
	var a: float = deg_to_rad(float(k) * float(info.get("step", 11.25)))
	return Vector2i(roundi(-float(draw) * cos(a)), roundi(-float(draw) * sin(a)))


## The angle step the bow shows on this drawing: the drawing's own (its nock on the back hand) when the aim is forward, else the aim's.
func angle_for(key: Dictionary, aim_k: int) -> int:
	var own: int = int(key["angle_k"])
	if own > 16:
		own -= 32  # signed: negative = up
	if Aim.exact_on():  # Run 11 A1: the bow points where the arrow flies (the nearest of 32 steps to the exact aim); a locked UP / DOWN band turns at most 2 steps off its string
		return clampi(aim_k, own - 2, own + 2) if bool(key.get("lock", false)) else aim_k
	if bool(key.get("lock", false)):
		return own  # Run 09 s3 (UP / DOWN bands): the bow stays at the drawn angle that keeps the string on the hand; the arrow still flies at the mouse
	if aim_k == 0 or absi(aim_k - own) <= 2:
		return own  # Run 09 A3: an aim near the drawing's own arrow line keeps the drawing's angle (the nock stays on the back hand)
	return aim_k


## Puts the layers on drawing `frame` of `clip`. base = body sprite position (the hero origin, hero-local), body = the body sprite (its offset and flip).
## aim_k: the aim in angle steps (0 forward, negative up), facing right.
func update(clip: StringName, frame: int, anchor: Vector2i, body: AnimatedSprite2D, aim_k: int, lag: float, flash: bool = false, state_key: Dictionary = {}) -> void:
	if bow == null or not _keys.has(clip) or _sheets.is_empty():
		off()
		return
	var keys: Array = _keys[clip]
	var key: Dictionary = keys[clampi(frame, 0, keys.size() - 1)] as Dictionary
	if not state_key.is_empty() and int(state_key.get("draw", 0)) < 14:  # Run 12 B: a run-aim drawing shows the rest / half bow of the drawing the move asked for; a full draw keeps its own (the string on this drawing's back hand)
		key = key.duplicate()
		key["state"] = state_key["state"]
		key["draw"] = state_key.get("draw", 0)
		key["arrow"] = state_key.get("arrow", false)
	var state: String = String(key["state"])
	if not _sheets.has(state):
		off()
		return
	var cell: int = int((info["cell"] as Array)[0])
	var grip: Array = info["grip"] as Array
	var left: bool = body.flip_h
	var s: float = -1.0 if left else 1.0
	var k: int = angle_for(key, aim_k)
	var hx: float = float(key["x"]) - float(anchor.x)
	var hy: float = float(key["y"]) - float(anchor.y)
	var base: Vector2 = body.position + Vector2(-lag * s, 0.0)
	bow.texture = WeaponForms.bow_sheet(state, _sheets[state])  # Run 12 D: a bow form: its own drawing, the same cell and grip
	bow.region_rect = _region(k)
	bow.flip_h = left
	bow.position = base + Vector2((-hx - float(cell - int(grip[0]))) if left else (hx - float(int(grip[0]))), hy - float(int(grip[1])))
	bow.use_parent_material = body.use_parent_material
	bow.visible = true
	var draw: int = int(key.get("draw", 0))
	var nk: Vector2i = nock_offset(draw, k)
	var with_arrow: bool = bool(key.get("arrow", false)) and arrow.texture != null
	arrow.visible = with_arrow
	if with_arrow:
		var nx: float = hx + float(nk.x)
		arrow.region_rect = _region(k)
		arrow.flip_h = left
		arrow.position = base + Vector2((-nx - float(cell - int(grip[0]))) if left else (nx - float(int(grip[0]))), hy + float(nk.y) - float(int(grip[1])))
		arrow.use_parent_material = body.use_parent_material
	if _fists.has(clip):
		var ft: Texture2D = _fists[clip]
		var cw: int = ft.get_width() / maxi(1, keys.size())
		fist.texture = ft
		fist.region_rect = Rect2(float(clampi(frame, 0, keys.size() - 1) * cw), 0.0, float(cw), float(ft.get_height()))
		fist.flip_h = left
		fist.position = body.position
		fist.offset = body.offset
		fist.use_parent_material = body.use_parent_material
		fist.visible = true
	var tier: int = WeaponTiers.tier_of(&"sagitta")  # Run 09 A4: the bow's tier look
	if flash:
		WeaponLook.apply_flash(bow, &"sagitta", tier)  # Run 09 A3: the full-charge flash, on the bow only
	else:
		WeaponLook.apply(bow, &"sagitta", tier)
	flashing = flash
	if with_arrow:
		WeaponLook.apply(arrow, &"sagitta", tier)
	shown = true
	var hand: Vector2 = base + Vector2(s * (hx + 0.5), hy + 0.5)
	pose = {"hand": hand, "nock": hand + Vector2(s * float(nk.x), float(nk.y)), "angle_k": k, "state": state, "arrow": with_arrow, "draw": draw,
		"back": key.get("back", null), "lock": bool(key.get("lock", false))}


## Run 12 B: the bow key of drawing `frame` of `clip`, or {}.
func key_of(clip: StringName, frame: int) -> Dictionary:
	if not _keys.has(clip):
		return {}
	var keys: Array = _keys[clip]
	return keys[clampi(frame, 0, keys.size() - 1)] as Dictionary


## Hero-local bow hand, or Vector2.INF when no bow is on screen.
func hand_local() -> Vector2:
	return pose["hand"] as Vector2 if shown and not pose.is_empty() else Vector2.INF
