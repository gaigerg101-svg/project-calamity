class_name R46Fx
extends Sprite2D
## Run 46 lane F: lane A's pixelfx effects for the new fight (assets/fx/r46a/<name>.png + <name>.json {fps, cell, frames, pivot}, one row, facing right,
## whole pixels, alpha 0/255; the lead picks the letter by eye on proofs/fx_pick/r46_a_*.html, the letter lives in data/bosses/rimefang_r46.json "fx").
## They replace every Run 45 code trail (GG: "the trails are awful"): the claw smear on each swipe, the slam's shockwave, the roll's trail.
## The pivot goes on the point given (mirrored with flip_h around it). Missing files: nothing is drawn (no fallback to a code ribbon).

const DIR: String = "res://assets/fx/r46a/"

static var _meta: Dictionary = {}

var info: Dictionary = {}
var t: int = 0
var loop: bool = false
var at: Vector2 = Vector2.ZERO


static func meta(fx_name: String) -> Dictionary:
	if _meta.has(fx_name):
		return _meta[fx_name] as Dictionary
	var res: Dictionary = {}
	var png: String = DIR + fx_name + ".png"
	var js: String = DIR + fx_name + ".json"
	if fx_name != "" and ResourceLoader.exists(png) and FileAccess.file_exists(js):
		var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(js))
		if m is Dictionary:
			var d: Dictionary = m as Dictionary
			var c: Array = d.get("cell", [64, 64]) as Array
			var p: Array = d.get("pivot", [0, 0]) as Array
			res = {"tex": load(png) as Texture2D, "cell": Vector2i(int(c[0]), int(c[1])), "frames": int(d.get("frames", 1)), "pivot": Vector2i(int(p[0]), int(p[1])), "fps": float(d.get("fps", 30))}
	_meta[fx_name] = res
	return res


## A one-shot (or looping) effect with its pivot on `pos`. `parent` = where it lives: a top-level world effect (top_level true) or a child that rides along
## (top_level false: `pos` is then local to the parent). Returns null when the effect files are not there.
static func spawn(parent: Node, fx_name: String, pos: Vector2, flip: bool, z: int, world: bool, looping: bool = false) -> R46Fx:
	var m: Dictionary = meta(fx_name)
	if m.is_empty() or parent == null:
		return null
	var s: R46Fx = R46Fx.new()
	s.info = m
	s.loop = looping
	s.texture = m["tex"] as Texture2D
	s.centered = false
	s.region_enabled = true
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.top_level = world
	s.z_as_relative = not world
	s.z_index = z
	s.flip_h = flip
	parent.add_child(s)
	s.place(pos)
	s._frame(0)
	return s


func place(pos: Vector2) -> void:
	at = pos
	var cell: Vector2i = info["cell"] as Vector2i
	var pv: Vector2i = info["pivot"] as Vector2i
	var off: Vector2 = Vector2(float(cell.x - 1 - pv.x) if flip_h else float(pv.x), float(pv.y))
	if top_level:
		global_position = (pos - off).round()
	else:
		position = (pos - off).round()


func _frame(f: int) -> void:
	var cell: Vector2i = info["cell"] as Vector2i
	region_rect = Rect2(float(f * cell.x), 0.0, float(cell.x), float(cell.y))


func _physics_process(_d: float) -> void:
	t += 1
	var n: int = maxi(1, int(info["frames"]))
	var f: int = int(float(t) * float(info["fps"]) / 60.0)
	if f >= n:
		if not loop:
			queue_free()
			return
		f = f % n
	_frame(f)
