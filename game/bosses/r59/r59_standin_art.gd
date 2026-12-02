class_name R59StandinArt
extends Node2D
## Run 59 lane H: the grey-box body of the last fight at Cairnspire (docs/goal59/BOSS_DESIGN.md section 4): the Rime Cantor's EXISTING drawings
## (assets/enemies/cantor_r55: the base sheet + its two extra sheets) played by pose, at native size (1 image px = 1 game px, flip_h only, no
## scale, no shader). The real boss is drawn on a rig next run; this node keeps the same small API so the boss never changes when it does:
## set_pose(pose, t), set_facing(f), drawn_pose(), hit_flash(), set_dim(a), set_crimson(on).
## Poses -> clips: stand = idle, walk = walk, raise = hook_tell, strike = hook_strike, sweep_rec = hook_recover, cast = mote_tell (its lantern
## GOLD: the gold question only), cast_red = mote_tell with the lantern's gold recoloured to the danger ramp at load (the crimson motes), release =
## mote_strike, cast_rec = mote_recover, hurt, parried, plea = the death clip's third drawing held, death = the death clip.
## Run 60 lane B (the contract with lane D, docs/goal60/BOSS_FIGHT_PLAN.md section 3): D's rig `R59RigArt extends R59StandinArt` overrides this API;
## the stand-in adds the new poses on the Cantor's drawings: slam = hook_strike, kneel = hurt_back spread over its span, blink = idle dissolved by the
## 4x4 Bayer threshold (game/enemies/death_dither.gdshader: whole pixels drawn or discarded), release (the GOLD release) = the cast's last two
## drawings (no crimson swoosh), and lantern_local() (the lit lantern per drawing, measured on the sheet: data/bosses/r59_boss.json).

const SHEET_JSON: String = "res://assets/enemies/cantor_r55/cantor_r55.json"
const DIR: String = "res://assets/enemies/cantor_r55/"
const POSES: Dictionary = {
	&"stand": &"idle", &"walk": &"walk", &"raise": &"hook_tell", &"strike": &"hook_strike", &"sweep_rec": &"hook_recover",
	&"cast": &"mote_tell", &"cast_red": &"mote_tell_red", &"release": &"release_gold", &"release_red": &"mote_strike_red", &"cast_rec": &"mote_recover",
	&"hurt": &"hurt", &"parried": &"parried", &"plea": &"plea", &"death": &"death",
	&"slam": &"hook_strike", &"kneel": &"hurt_back", &"blink": &"idle", &"release_gold": &"release_gold",
	&"reap": &"hook_tell", &"reap_strike": &"hook_strike", &"slam_rec": &"hook_recover",
}
const DITHER: Shader = preload("res://game/enemies/death_dither.gdshader")
const FLASH_F: int = 2

static var _clips: Dictionary = {}  ## clip -> {frames: Array[Texture2D], holds: Array[int], anchor: Vector2i, cell: Vector2i, loop: bool}

var sprite: Sprite2D = Sprite2D.new()
var pose: StringName = &"stand"
var pose_t: int = 0
var frame_i: int = 0  ## the drawing shown now (the boss places the lantern's glint on it)
var span: int = 0  ## > 0: the clip's drawings are spread EVENLY over this many ticks (a move re-times the Cantor's drawings to its own tell: no drawing held > 12 ticks)
var facing: int = 1
var _flash: int = 0
var _dim: float = 0.0
var _blink_mat: ShaderMaterial = ShaderMaterial.new()  ## only on the sprite while blinking (the shader writes COLOR: no flash / dim through it)


static func clips() -> Dictionary:
	if _clips.is_empty():
		_load()
	return _clips


static func _load() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SHEET_JSON))
	if not (d is Dictionary):
		return
	var base: Dictionary = d as Dictionary
	_sheet(DIR + "cantor_r55.png", base, false)
	for e: Variant in (base.get("extra", []) as Array):
		var ed: Dictionary = e as Dictionary
		_sheet(DIR + String(ed.get("png", "")), ed, false)
		if String(ed.get("png", "")).contains("gold"):
			_sheet(DIR + String(ed.get("png", "")), ed, true)  # the same drawings, the lantern crimson
	if _clips.has(&"death"):
		var dc: Dictionary = _clips[&"death"] as Dictionary
		var fr: Array = dc["frames"] as Array
		var i: int = mini(2, fr.size() - 1)
		_clips[&"plea"] = {"frames": [fr[i]], "holds": [60], "anchor": dc["anchor"], "cell": dc["cell"], "loop": true}
	if _clips.has(&"mote_tell"):  # Run 60 B (B2): the gold release = the gold cast's last two drawings (no crimson swoosh on the gold move)
		var mc: Dictionary = _clips[&"mote_tell"] as Dictionary
		var mf: Array = mc["frames"] as Array
		_clips[&"release_gold"] = {"frames": mf.slice(maxi(0, mf.size() - 2)), "holds": [4, 4], "anchor": mc["anchor"], "cell": mc["cell"], "loop": false}


static func _sheet(path: String, spec: Dictionary, red: bool) -> void:
	if not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path) as Texture2D
	if red:
		var img: Image = tex.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		_recolour_gold(img)
		tex = ImageTexture.create_from_image(img)
	var cell: Array = spec.get("cell", [32, 32]) as Array
	var anc: Array = spec.get("anchor", [16, 32]) as Array
	var cw: int = int(cell[0])
	var ch: int = int(cell[1])
	for k: Variant in (spec.get("clips", {}) as Dictionary).keys():
		var c: Dictionary = (spec["clips"] as Dictionary)[k] as Dictionary
		var row: int = int(c.get("row", 0))
		var n: int = int(c.get("frames", 1))
		var frames: Array[Texture2D] = []
		for i: int in n:
			var at: AtlasTexture = AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(float(i * cw), float(row * ch), float(cw), float(ch))
			frames.append(at)
		var holds: Array[int] = []
		var hv: Array = c.get("holds", []) as Array
		for i: int in n:
			holds.append(int(hv[i]) if i < hv.size() else maxi(1, int(round(60.0 / float(c.get("fps", 10))))))
		var nm: StringName = StringName(String(k) + ("_red" if red else ""))
		_clips[nm] = {"frames": frames, "holds": holds, "anchor": Vector2i(int(anc[0]), int(anc[1])), "cell": Vector2i(cw, ch), "loop": bool(c.get("loop", false))}


## The lantern's gold (the ichor ramp: warm, saturated) becomes the shared danger ramp (WarnedShot RED_LO / MID / HOT) by brightness.
static func _recolour_gold(img: Image) -> void:
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			if c.r > 0.45 and c.r > c.b + 0.3 and c.g > c.b + 0.12 and c.s > 0.45:
				var v: float = c.v
				var to: Color = WarnedShot.RED_HOT if v > 0.9 and c.g > 0.7 else (WarnedShot.RED_MID if v > 0.6 else WarnedShot.RED_LO)
				img.set_pixel(x, y, Color(to.r, to.g, to.b, 1.0))


func _ready() -> void:
	sprite.name = "Body"
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_blink_mat.shader = DITHER
	add_child(sprite)
	_show()


## The lit lantern's centre in px from his feet, facing right, at the drawing shown now (the glint mark and the shots leave from it): per drawing
## of the cast tell (data "lantern_px_tell", measured on cantor_gold_r55.png), else the strike drawing's ("lantern_px").
func lantern_local() -> Vector2:
	var d: Dictionary = R59Boss.data()
	var l: Array = d.get("lantern_px", [25, -53]) as Array
	if pose in [&"cast", &"cast_red"]:
		var tl: Array = d.get("lantern_px_tell", []) as Array
		if not tl.is_empty():
			l = tl[clampi(frame_i, 0, tl.size() - 1)] as Array
	return Vector2(float(l[0]), float(l[1]))


func set_pose(p: StringName, t: int, over: int = 0) -> void:
	pose = p if POSES.has(p) else &"stand"
	pose_t = t
	span = over
	_show()


func set_facing(f: int) -> void:
	if f != 0 and f != facing:
		facing = f
		_show()


func drawn_pose() -> StringName:
	return pose


func hit_flash(_part: StringName = &"") -> void:
	_flash = FLASH_F


func set_dim(a: float) -> void:
	_dim = clampf(a, 0.0, 1.0)


func _physics_process(_d: float) -> void:
	if _flash > 0:
		_flash -= 1
	var k: float = 1.0 - _dim * 0.6
	sprite.self_modulate = Color(1.7, 1.7, 1.7) if _flash > 0 else Color(k, k, k)


## The clip's drawing at the pose's tick (holds in ticks; a non-loop clip holds its last drawing).
func frame_index(clip: Dictionary, t: int) -> int:
	var holds: Array = clip["holds"] as Array
	var total: int = 0
	for h: Variant in holds:
		total += int(h)
	if total <= 0:
		return 0
	var tt: int = posmod(t, total) if bool(clip.get("loop", false)) else mini(t, total - 1)
	var acc: int = 0
	for i: int in holds.size():
		acc += int(holds[i])
		if tt < acc:
			return i
	return holds.size() - 1


func _show() -> void:
	var c: Dictionary = clips().get(POSES.get(pose, &"idle"), clips().get(&"idle", {})) as Dictionary
	if c.is_empty():
		return
	var fr: Array = c["frames"] as Array
	var i: int = frame_index(c, pose_t) if span <= 0 else clampi(pose_t * fr.size() / span, 0, fr.size() - 1)
	frame_i = i
	sprite.texture = fr[i] as Texture2D
	var anc: Vector2i = c["anchor"] as Vector2i
	var cell: Vector2i = c["cell"] as Vector2i
	sprite.flip_h = facing < 0
	sprite.offset = Vector2(float(-anc.x), float(-anc.y)) if facing >= 0 else Vector2(float(-(cell.x - anc.x)), float(-anc.y))
	if pose == &"blink":
		sprite.material = _blink_mat
		_blink_mat.set_shader_parameter(&"cut", float(pose_t + 1) / float(maxi(1, span)))  # the blink: dissolved by whole pixels
	elif sprite.material != null:
		sprite.material = null


## The drawn body's box (world), at this tick: the hurtbox and the overlap reader use it (hurtboxes = drawn boxes).
func body_rect() -> Rect2:
	if sprite.texture == null:
		return Rect2(global_position + Vector2(-12.0, -60.0), Vector2(24.0, 60.0))
	return Rect2(global_position + sprite.offset, sprite.texture.get_size())
