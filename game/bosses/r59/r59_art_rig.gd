class_name R59RigArt
extends R59StandinArt
## Run 60 lane D: the last fight's body DRAWN ON THE RIG (X2; the working look "the Headmaster": the final design is GG's and his partner's).
## Look A (the lead's pick, 00:59) drawn in context by PixelLab and cut into rigid parts once (body, fist, B's curled crook, the hanging lantern),
## posed by eased curves and baked offline (tools/r60d/rig60.py: RotSprite 8x, alpha 0/255, 1 image px = 1 game px). Here it only PLAYS the sheet:
## flip_h only, no scale, no rotation, no shader. Same API as R59StandinArt (B's fight code never changes): set_pose(pose, t, span), set_facing(f),
## drawn_pose(), hit_flash(), set_dim(a), frame_i, body_rect(), lantern_local(); and set_crimson(on): phase 2, the lantern crimson at rest.
## A pose the sheet lacks plays the rig's own stand (never the stand-in's drawings).

const RIG_SHEET: String = "res://assets/bosses/r59/headmaster.png"
const RIG_JSON: String = "res://assets/bosses/r59/headmaster.json"
const DEFAULT_HOLD: int = 6
const LANTERN_REST: Vector2 = Vector2(24.0, -62.0)

static var _rig: Dictionary = {}  ## {"cell": Vector2i, "anchor": Vector2i, "clips": {StringName: {frames, holds, loop}}, "info": Array, "tex": Array[Texture2D]}

var crimson: bool = false  ## phase 2 (Desire's power let through): the lantern stays crimson in every pose but the gold question's
var clip_name: StringName = &"stand"
var _cell: int = 0  ## the sheet's drawing shown now
var _lantern: Vector2 = LANTERN_REST


static func rig() -> Dictionary:
	if _rig.is_empty():
		_load_rig()
	return _rig


static func reset_rig_for_test() -> void:
	_rig = {}


static func _load_rig() -> void:
	if not ResourceLoader.exists(RIG_SHEET) or not FileAccess.file_exists(RIG_JSON):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RIG_JSON))
	if not (d is Dictionary):
		return
	var meta: Dictionary = d as Dictionary
	var sheet: Texture2D = load(RIG_SHEET) as Texture2D
	var cell: Array = meta.get("cell", [208, 168]) as Array
	var anc: Array = meta.get("anchor", [72, 164]) as Array
	var cols: int = int(meta.get("cols", 12))
	var cw: int = int(cell[0])
	var ch: int = int(cell[1])
	var info: Array = meta.get("info", []) as Array
	var tex: Array[Texture2D] = []
	for i: int in info.size():
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(float((i % cols) * cw), float((i / cols) * ch), float(cw), float(ch))
		tex.append(at)
	var clips: Dictionary = {}
	var cd: Dictionary = meta.get("clips", {}) as Dictionary
	for k: Variant in cd.keys():
		var c: Dictionary = cd[k] as Dictionary
		var fr: Array[int] = []
		for v: Variant in (c.get("frames", []) as Array):
			fr.append(int(v))
		var holds: Array[int] = []
		var hv: Array = c.get("holds", []) as Array
		for i: int in fr.size():
			holds.append(int(hv[i]) if i < hv.size() else DEFAULT_HOLD)
		clips[StringName(String(k))] = {"frames": fr, "holds": holds, "loop": bool(c.get("loop", false))}
	_rig = {"cell": Vector2i(cw, ch), "anchor": Vector2i(int(anc[0]), int(anc[1])), "clips": clips, "info": info, "tex": tex}


func has_rig() -> bool:
	return not rig().is_empty()


func set_pose(p: StringName, t: int, over: int = 0) -> void:
	pose = p
	pose_t = t
	span = over
	_show()


func set_crimson(on: bool) -> void:
	if on != crimson:
		crimson = on
		_show()


func _clip_for(p: StringName) -> StringName:
	var clips: Dictionary = rig().get("clips", {}) as Dictionary
	if crimson and clips.has(StringName(String(p) + "_p2")):
		return StringName(String(p) + "_p2")
	if clips.has(p):
		return p
	return &"stand_p2" if crimson and clips.has(&"stand_p2") else &"stand"


func _show() -> void:
	if not has_rig():
		super._show()
		return
	var r: Dictionary = rig()
	clip_name = _clip_for(pose)
	var c: Dictionary = (r["clips"] as Dictionary).get(clip_name, {}) as Dictionary
	if c.is_empty():
		return
	var fr: Array = c["frames"] as Array
	var i: int = frame_index(c, pose_t) if span <= 0 else clampi(pose_t * fr.size() / maxi(1, span), 0, fr.size() - 1)
	frame_i = i
	_cell = int(fr[i])
	var tex: Array = r["tex"] as Array
	if _cell < 0 or _cell >= tex.size():
		return
	sprite.texture = tex[_cell] as Texture2D
	var anc: Vector2i = r["anchor"] as Vector2i
	var cell: Vector2i = r["cell"] as Vector2i
	sprite.flip_h = facing < 0
	sprite.offset = Vector2(float(-anc.x), float(-anc.y)) if facing >= 0 else Vector2(float(-(cell.x - anc.x)), float(-anc.y))
	var inf: Dictionary = (r["info"] as Array)[_cell] as Dictionary
	var l: Variant = inf.get("lantern", null)
	if l is Array:
		_lantern = Vector2(float((l as Array)[0]), float((l as Array)[1]))


## The lit lantern's centre in px from his feet, facing right, at the drawing shown now (the glint mark and the shots leave from it).
func lantern_local() -> Vector2:
	return _lantern


## The drawn body's box (world) at this drawing: the robe and the head, never the crook (hurtboxes = drawn boxes).
func body_rect() -> Rect2:
	if not has_rig():
		return super.body_rect()
	var inf: Dictionary = (rig()["info"] as Array)[_cell] as Dictionary
	var b: Array = inf.get("body", [-19, -79, 31, 80]) as Array
	var x: float = float(b[0]) if facing >= 0 else -float(b[0]) - float(b[2])
	return Rect2(global_position + Vector2(x, float(b[1])), Vector2(float(b[2]), float(b[3])))
