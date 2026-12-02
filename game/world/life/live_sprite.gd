class_name LiveSprite
extends Node2D
## Run 43 lane L (docs/goal43/ITER_L.md): one DRAWN loop of the world (a flame, a steam plume, cloth, a drip) played on whole pixels. The art is a PixelLab animate_object clip baked by
## tools/r43l/bake.py into assets/fx/r43/<kind>/<kind>.png (one horizontal strip of native frames, alpha 0 or 255, palette colours only) + <kind>.json {frames, w, h, fps, anchor}.
## It is drawn with draw_texture_rect_region: no scaling, no rotation, the origin is the strip's anchor (a flame's foot, a plume's base). The clock is the physics frame count, so every
## sprite of a kind keeps its phase whatever chunk streamed in first; `phase` shifts one instance. A SEQUENCE of frame indices (a set: low / high / a burst) can replace the whole strip.
## Timing is a number of physics ticks per frame (60 / fps), never a smooth wobble; no drawing is held longer than 12 ticks unless the data says so.

const DIR: String = "res://assets/fx/r43/%s/%s"
const DIR_R44: String = "res://assets/fx/r44/%s/%s"  ## Run 44 A: a kind baked this run lives here (tools/r44a/recipes); looked up first, then r43

static var _cache: Dictionary[String, Dictionary] = {}  ## kind -> {tex, meta}
static var clock_override: int = -1  ## tests / stills: every sprite reads this tick instead of the physics frame count

var kind: String = ""
var tex: Texture2D = null
var meta: Dictionary = {}
var fw: int = 0
var fh: int = 0
var count: int = 0
var tpf: int = 5  ## physics ticks per drawn frame
var anchor: Vector2i = Vector2i.ZERO
var phase: int = 0
var seq: Array[int] = []  ## frame indices played in order (empty = the whole strip)
var once: bool = false  ## play `seq` once from `t0` and hold its last frame (a burst, a splash)
var t0: int = 0
var hold_hidden: bool = false  ## draws nothing (a vent that is cold)
var frame_now: int = -1
var drawn_frames: int = 0  ## tests: how many times the picture changed


## The strip and its meta of a kind (cached), or {} when the sheet is not imported / not there.
static func load_kind(k: String) -> Dictionary:
	if _cache.has(k):
		return _cache[k]
	var d: Dictionary = {}
	var png: String = DIR_R44 % [k, k + ".png"]
	var js: String = DIR_R44 % [k, k + ".json"]
	if not FileAccess.file_exists(js):
		png = DIR % [k, k + ".png"]
		js = DIR % [k, k + ".json"]
	if ResourceLoader.exists(png) and FileAccess.file_exists(js):
		var t: Texture2D = load(png) as Texture2D
		var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(js))
		if t != null and m is Dictionary:
			d = {"tex": t, "meta": m as Dictionary}
	_cache[k] = d
	return d


static func make(k: String, fps_override: float = 0.0) -> LiveSprite:
	var d: Dictionary = load_kind(k)
	if d.is_empty():
		return null
	var s: LiveSprite = LiveSprite.new()
	s.kind = k
	s.tex = d["tex"] as Texture2D
	s.meta = d["meta"] as Dictionary
	s.fw = int(s.meta["w"])
	s.fh = int(s.meta["h"])
	s.count = int(s.meta["frames"])
	var an: Array = s.meta["anchor"] as Array
	s.anchor = Vector2i(int(an[0]), int(an[1]))
	var fps: float = fps_override if fps_override > 0.0 else float(s.meta.get("fps", 12))
	s.tpf = clampi(roundi(60.0 / maxf(1.0, fps)), 1, 12)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.name = "Live_%s" % k
	return s


func clock() -> int:
	return clock_override if clock_override >= 0 else Engine.get_physics_frames()


## The strip index drawn at this tick.
func frame_at(tick: int) -> int:
	var n: int = seq.size() if not seq.is_empty() else count
	if n <= 0:
		return 0
	var step: int
	if once:
		step = mini((tick - t0) / maxi(1, tpf), n - 1)
		step = maxi(step, 0)
	else:
		step = ((tick + phase) / maxi(1, tpf)) % n
	return seq[step] if not seq.is_empty() else step


func _physics_process(_d: float) -> void:
	step_now()


func step_now() -> void:
	var f: int = frame_at(clock())
	if f != frame_now:
		frame_now = f
		drawn_frames += 1
		queue_redraw()


func _draw() -> void:
	if tex == null or hold_hidden or frame_now < 0:
		return
	var src: Rect2 = Rect2(float(frame_now * fw), 0.0, float(fw), float(fh))
	draw_texture_rect_region(tex, Rect2(float(-anchor.x), float(-anchor.y), float(fw), float(fh)), src)
