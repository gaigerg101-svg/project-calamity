class_name UnlockClip
extends CanvasLayer
## Run 36 lane K, item 4 (rule K8; GG 19 Nov: "a replay of the hero using it in the lab"): when BEGIN hands him a power and he stops for its 0.9 s (UnlockBeat), the power's CLIP plays in a
## framed window at the top of the screen, the same strip the skill tree's panel loops (assets/ui/r36/clips, data/tree_clips.json): the hero using it in the lab, native pixels, no scaling,
## no words. It is a child of the UnlockBeat, so it ends with the stop (the key pressed early, or the 54 ticks); the icon then flies to its place as before. F2 SKILLS > R36 SKILL TREE V2 ON
## (OFF = Run 35: no clip). Only the powers with a clip (dash, double jump) show one; the Tab's own beat has none.

const LAYER_NUMBER: int = 53  ## over the unlock caps (50), under the icon's flight (55)
const POS: Vector2 = Vector2(276, 26)  ## the window's top-left (the clip is 80 x 80, framed by 4: the tree panel's own frame)
const POWER_CLIP: Dictionary[StringName, StringName] = {&"dash": &"dash", &"double_jump": &"double_jump", &"dash2": &"dash2", &"grapple": &"grapple", &"float": &"float", &"wings": &"wings"}

static var shown: Array[StringName] = []  ## tests: every key whose clip played

var key: StringName = &""
var f: int = 0
var _pic: Control = null
var _tex: Texture2D = null
var _info: Dictionary = {}


## The clip id for the Kit key `k` ("" = none).
static func clip_of(k: StringName) -> StringName:
	return POWER_CLIP.get(k, &"") as StringName


## Attaches the clip window to the stop `beat` (an UnlockBeat) for `k`. True = it will play.
static func attach_to(beat: Node, k: StringName) -> bool:
	if not R38Tree.on() or clip_of(k) == &"":
		return false
	var info: Dictionary = R36Tree.clips().get(String(clip_of(k)), {}) as Dictionary
	var path: String = R36Tree.CLIP_DIR + String(clip_of(k)) + ".png"
	if info.is_empty() or not ResourceLoader.exists(path):
		return false
	var c: UnlockClip = UnlockClip.new()
	c.name = "UnlockClip"
	c.layer = LAYER_NUMBER
	c.key = k
	c._info = info
	c._tex = load(path) as Texture2D
	beat.add_child(c)
	shown.append(k)
	return true


static func reset_for_test() -> void:
	shown.clear()


func _ready() -> void:
	_pic = _Pic.new()
	_pic.name = "Window"
	_pic.position = POS
	_pic.size = Vector2(88, 88)
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	(_pic as _Pic).owner_clip = self
	add_child(_pic)


## The clip frame on screen at tick f of the stop (12 fps, looping).
func frame_at(tick: int) -> int:
	return (tick * int(_info.get("fps", 12)) / 60) % maxi(1, int(_info.get("frames", 1)))


func _physics_process(_d: float) -> void:
	f += 1
	if f % 5 == 1:
		_pic.queue_redraw()


class _Pic extends Control:
	var owner_clip: UnlockClip = null

	func _draw() -> void:
		if owner_clip == null or owner_clip._tex == null:
			return
		draw_rect(Rect2(0, 0, 88, 88), UiStyle.INK)
		R38TreeFace.frame_on(self, Rect2(0, 0, 88, 88), false)
		var w: int = int(owner_clip._info.get("w", 80))
		var fr: int = owner_clip.frame_at(owner_clip.f)
		draw_texture_rect_region(owner_clip._tex, Rect2(4, 4, float(w), float(w)), Rect2(float(fr * w), 0.0, float(w), float(w)))
