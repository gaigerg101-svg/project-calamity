class_name EnemyArt
extends RefCounted
## Run 11 lane B: one enemy's drawings, built once and shared by every enemy of that id. The sheet is
## assets/enemies/<id>/<id>.png (one row per clip, cells of one size, palette-snapped and alpha 0/255 by
## tools/enemies/build_enemy.py) + <id>.json {cell, anchor (the feet in the cell), clips: {name: {row, frames, fps, loop}}}.
## For every frame it also bakes, at native size (never a scale or a shader):
##   * flash: every body pixel white, the ink outline kept (the 2-tick hit flash);
##   * aura:  a 1 px outline just OUTSIDE the silhouette in the family colour (the Ichor aura glow), drawn behind the body.

const INK: Color = Color("0b0912")
const FLASH: Color = Color("f8f2e0")
static var _cache: Dictionary = {}  ## "<id>|<aura hex>" -> EnemyArt

var id: StringName = &""
var cell: Vector2i = Vector2i(32, 32)
var anchor: Vector2i = Vector2i(16, 32)
var clips: Dictionary = {}  ## name -> {frames: Array[Texture2D], flash: Array[Texture2D], aura: Array[Texture2D], fps, loop}
var ok: bool = false


static func get_for(enemy_id: StringName, aura: Color) -> EnemyArt:
	var key: String = "%s|%s" % [enemy_id, aura.to_html(false)]
	# R52 begin: the lead (Run 52): the rows read once here (main thread); the key gets "|r52" only when an R52 sheet exists for this id and its row is ON
	var r52_rows: int = F2Tunables.r52_enemy_rows()
	key += r52_suffix(enemy_id, r52_rows)
	# R52 end
	# R54 begin: lane E: "|r54" when F2 WORLD > R54 ENEMY ATTACKS is ON and the id's R52 sheet has a <name>_r54.json beside it (the redone attack clips)
	var r54_x: String = r54_extra_for(enemy_id, r52_rows)
	key += "|r54" if r54_x != "" else ""
	# R54 end
	# R55A begin: lane A (Run 55): "|r55" when R55Scope.enemy_anim() and the id's sheet has a <name>_r55.json beside it (the redrawn attack clips)
	var r55_x: String = r55_extra_for(enemy_id, r52_rows)
	key += "|r55" if r55_x != "" else ""
	# R55A end
	# R56A begin: lane A (Run 56): "|r56" when R56Scope.anim() and the id's sheet has a <name>_r56.json beside it (re-timed / new clips of the first enemies)
	var r56_x: String = r56_extra_for(enemy_id, r52_rows)
	key += "|r56" if r56_x != "" else ""
	# R56A end
	# R61D begin: Run 61 D (N20, WORLD > R61 SNOW): "|r61" when the row is ON and the id's sheet has a <name>_r61.json beside it (the Snow kinds' redrawn attacks)
	var r61_x: String = R61SnowKinds.extra_for(r55_base_for(enemy_id, r52_rows))
	key += "|r61" if r61_x != "" else ""
	# R61D end
	if _cache.has(key):
		return _cache[key] as EnemyArt
	if _async.has(key):  # Run 28 F: being built on a thread: wait for it (the rest of the build, never a second one)
		_land(key)
		return _cache[key] as EnemyArt
	var a: EnemyArt = EnemyArt.new()
	# R54 begin
	a._r54_extra = r54_x
	# R54 end
	# R55A begin
	a._r55_extra = r55_x
	# R55A end
	# R56A begin
	a._r56_extra = r56_x
	# R56A end
	# R61D begin
	a._r61_extra = r61_x
	# R61D end
	# R52 begin
	a._load(enemy_id, aura, r52_rows)
	# R52 end
	_cache[key] = a
	return a


# R52 begin: the lead (Run 52). The one enemy art hook: with an enemy's world row ON (F2 WORLD > R52 SNOW ENEMIES / R52 FOREST ENEMIES) and
# <r52_art_root>/<the same sub-path>/<name>.png + .json present, that sheet is the base (its own "extra" sheets beside it). Row OFF or no file = Run 51.
static var r52_art_root: String = "res://assets/enemies_r52"  ## a test points it at res://tests/fixtures/...
static var _r52_has: Dictionary = {}  ## "<root>|<id>" -> the R52 base path ("" = none); never re-checked on disk


## The cache-key suffix for this id: "|r52" only when its row is ON and its R52 sheet exists (so Run 51 keys, and the Seren spar's slot, never change).
static func r52_suffix(enemy_id: StringName, rows: int) -> String:
	return "|r52" if _r52_base_for(enemy_id, rows) != "" else ""


## The full cache key get_for and warm_async use (the Seren spar writes its slot with it).
static func key_for(enemy_id: StringName, aura: Color) -> String:
	return "%s|%s" % [enemy_id, aura.to_html(false)] + r52_suffix(enemy_id, F2Tunables.r52_enemy_rows())


static func _r52_base_for(enemy_id: StringName, rows: int) -> String:
	var s: String = String(enemy_id)
	var bit: int = 1 if s.begins_with("snow_") else (2 if s.begins_with("forest_") else 0)
	if bit == 0 or (rows & bit) == 0:
		return ""
	var hk: String = r52_art_root + "|" + s
	if not _r52_has.has(hk):
		var nm: String = s.trim_prefix("snow_").trim_prefix("forest_")
		var p: String = "%s/%s/%s/%s" % [r52_art_root, "snow" if bit == 1 else "forest", nm, nm]
		_r52_has[hk] = p if ResourceLoader.exists(p + ".png") and FileAccess.file_exists(p + ".json") else ""
	return String(_r52_has[hk])


# R52 end
## Run 28 F (the Forest's first Logroller: a 482 ms frame; the Yard's five types ~400 ms at its door): an id's drawings built on a worker
## thread ahead of its first use (the chain starts them at BEGIN). _load touches only its own object, so the thread builds a fresh EnemyArt
## and the main thread puts it in the cache (land_ready, or get_for when it is asked first). None headless: tests build on first use.
static var _async: Dictionary = {}  ## key -> {"task": int, "art": EnemyArt}


static func warm_async(enemy_id: StringName, aura: Color = Color.WHITE) -> void:
	var key: String = "%s|%s" % [enemy_id, aura.to_html(false)]
	# R52 begin
	var r52_rows: int = F2Tunables.r52_enemy_rows()
	key += r52_suffix(enemy_id, r52_rows)
	# R52 end
	# R54 begin
	var r54_x: String = r54_extra_for(enemy_id, r52_rows)
	key += "|r54" if r54_x != "" else ""
	# R54 end
	# R55A begin
	var r55_x: String = r55_extra_for(enemy_id, r52_rows)
	key += "|r55" if r55_x != "" else ""
	# R55A end
	# R56A begin: lane A (Run 56): "|r56" when R56Scope.anim() and the id's sheet has a <name>_r56.json beside it (re-timed / new clips of the first enemies)
	var r56_x: String = r56_extra_for(enemy_id, r52_rows)
	key += "|r56" if r56_x != "" else ""
	# R56A end
	# R61D begin
	var r61_x: String = R61SnowKinds.extra_for(r55_base_for(enemy_id, r52_rows))
	key += "|r61" if r61_x != "" else ""
	# R61D end
	if _cache.has(key) or _async.has(key) or DisplayServer.get_name() == "headless":
		return
	var a: EnemyArt = EnemyArt.new()
	# R54 begin
	a._r54_extra = r54_x
	# R54 end
	# R55A begin
	a._r55_extra = r55_x
	# R55A end
	# R56A begin
	a._r56_extra = r56_x
	# R56A end
	# R61D begin
	a._r61_extra = r61_x
	# R61D end
	# R52 begin
	var task: int = WorkerThreadPool.add_task(a._load.bind(enemy_id, aura, r52_rows), false, "enemy art " + String(enemy_id))
	# R52 end
	_async[key] = {"task": task, "art": a}
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root.get_node_or_null(^"EnemyArtWarm") == null:
		var w: _Warm = _Warm.new()
		w.name = "EnemyArtWarm"
		tree.root.add_child.call_deferred(w)


## Puts every finished build in the cache (main thread). True while some are still building.
static func land_ready() -> bool:
	for key: String in _async.keys():
		if WorkerThreadPool.is_task_completed(int((_async[key] as Dictionary)["task"])):
			_land(key)
	return not _async.is_empty()


static func _land(key: String) -> void:
	var e: Dictionary = _async[key]
	_async.erase(key)
	WorkerThreadPool.wait_for_task_completion(int(e["task"]))
	_cache[key] = e["art"]


## Lands the builds as they finish; a quit while one runs waits for it (a GDScript thread alive at exit crashes).
class _Warm extends Node:
	func _process(_d: float) -> void:
		if not EnemyArt.land_ready():
			queue_free()

	func _exit_tree() -> void:
		for key: String in EnemyArt._async.keys():
			EnemyArt._land(key)


# R52 begin
func _load(enemy_id: StringName, aura: Color, r52_rows: int = 0) -> void:
	# R52 end
	id = enemy_id
	var base: String = "res://assets/enemies/%s/%s" % [enemy_id, enemy_id]
	if String(enemy_id).begins_with("forest_"):  # Run 28 F: assets/enemies/forest/<name>/<name>.png + .json
		var nm: String = String(enemy_id).trim_prefix("forest_")
		base = "res://assets/enemies/forest/%s/%s" % [nm, nm]
	if String(enemy_id).begins_with("snow_"):  # Run 37 E (one-line hook): assets/enemies/snow/<name>/<name>.png + .json
		base = "res://assets/enemies/snow/%s/%s" % [String(enemy_id).trim_prefix("snow_"), String(enemy_id).trim_prefix("snow_")]
	# R52 begin: the lead (Run 52): the R52 sheet when its row is ON (the rows were read on the main thread and passed in; _r52_has is filled there first)
	var r52_s: String = String(enemy_id)
	var r52_bit: int = 1 if r52_s.begins_with("snow_") else (2 if r52_s.begins_with("forest_") else 0)
	var r52_base: String = String(_r52_has.get(r52_art_root + "|" + r52_s, "")) if (r52_rows & r52_bit) != 0 else ""
	if r52_base != "":
		base = r52_base
	# R52 end
	if not ResourceLoader.exists(base + ".png") or not FileAccess.file_exists(base + ".json"):
		return
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	if not (meta is Dictionary):
		return
	var m: Dictionary = meta
	var c: Array = m.get("cell", [32, 32])
	cell = Vector2i(int(c[0]), int(c[1]))
	var an: Array = m.get("anchor", [cell.x / 2, cell.y])
	anchor = Vector2i(int(an[0]), int(an[1]))
	var sheet: Image = (load(base + ".png") as Texture2D).get_image()
	if sheet.is_compressed():
		sheet.decompress()
	sheet.convert(Image.FORMAT_RGBA8)
	var cm: Dictionary = m.get("clips", {})
	for name_var: Variant in cm.keys():
		var cd: Dictionary = cm[name_var]
		var row: int = int(cd.get("row", 0))
		var frames: Array[Texture2D] = []
		var flashes: Array[Texture2D] = []
		var auras: Array[Texture2D] = []
		for i: int in int(cd.get("frames", 1)):
			var img: Image = sheet.get_region(Rect2i(i * cell.x, row * cell.y, cell.x, cell.y))
			frames.append(ImageTexture.create_from_image(img))
			# R52 begin: lane E (Run 52): the byte builders (the same images, 5x faster: tests/r52_e_art_build_test.gd)
			flashes.append(ImageTexture.create_from_image(_r52_flash_of(img)))
			auras.append(ImageTexture.create_from_image(_r52_aura_of(img, aura)))
			# R52 end
		clips[StringName(String(name_var))] = {"frames": frames, "flash": flashes, "aura": auras,
			"fps": int(cd.get("fps", 10)), "loop": bool(cd.get("loop", true))}
	# Run 45 M: EXTRA sheets (the redone attacks): m["extra"] = [{png, cell, anchor, clips: {name: {row, frames, fps, loop, holds}}}], each with its own cell and anchor (the new
	# clips are wider: a slab driven out, a bigger stump). A clip keeps its cell, its anchor and its "holds" (relative ticks per drawing, IchorEnemy stretches them over the state's data ticks).
	for ev: Variant in (m.get("extra", []) as Array):
		var e: Dictionary = ev as Dictionary
		var ep: String = base.get_base_dir() + "/" + String(e.get("png", ""))
		if not ResourceLoader.exists(ep):
			continue
		var ec: Array = e.get("cell", [cell.x, cell.y]) as Array
		var ea: Array = e.get("anchor", [anchor.x, anchor.y]) as Array
		var ecell: Vector2i = Vector2i(int(ec[0]), int(ec[1]))
		var esheet: Image = (load(ep) as Texture2D).get_image()
		if esheet.is_compressed():
			esheet.decompress()
		esheet.convert(Image.FORMAT_RGBA8)
		var ecm: Dictionary = e.get("clips", {}) as Dictionary
		for en_var: Variant in ecm.keys():
			var ecd: Dictionary = ecm[en_var] as Dictionary
			var erow: int = int(ecd.get("row", 0))
			var eframes: Array[Texture2D] = []
			var eflashes: Array[Texture2D] = []
			var eauras: Array[Texture2D] = []
			for i: int in int(ecd.get("frames", 1)):
				var img: Image = esheet.get_region(Rect2i(i * ecell.x, erow * ecell.y, ecell.x, ecell.y))
				eframes.append(ImageTexture.create_from_image(img))
				# R52 begin: lane E (Run 52): the byte builders (see above)
				eflashes.append(ImageTexture.create_from_image(_r52_flash_of(img)))
				eauras.append(ImageTexture.create_from_image(_r52_aura_of(img, aura)))
				# R52 end
			clips[StringName(String(en_var))] = {"frames": eframes, "flash": eflashes, "aura": eauras, "fps": int(ecd.get("fps", 10)), "loop": bool(ecd.get("loop", false)),
				"cell": ecell, "anchor": Vector2i(int(ea[0]), int(ea[1])), "holds": ecd.get("holds", []) as Array, "raw": bool(ecd.get("raw", false)), "loop_from": int(ecd.get("loop_from", -1))}
	# R54 begin: lane E: the redone attack clips (<name>_r54.json: one extra sheet entry {png, cell, anchor, clips}), only when get_for / warm_async passed it (row ON)
	if _r54_extra != "":
		_r54_load_extra(_r54_extra, aura)
	# R54 end
	# R55A begin: lane A (Run 55): the redrawn attack clips (<name>_r55.json: one extra sheet entry {png, cell, anchor, clips}), only when get_for / warm_async passed it (row ON)
	if _r55_extra != "":
		_r54_load_extra(_r55_extra, aura)
		if clips.has(&"hurt_back_r55") and not clips.has(&"hurt_back"):
			clips[&"hurt_back"] = clips[&"hurt_back_r55"]  # a sheet with no hurt_back of its own: IchorEnemy._show asks for one before the twin
		_r55_aliases(_r55_extra)
	# R55A end
	# R56A begin: Run 56 lane A's sheet loads last (its clips replace the same names)
	if _r56_extra != "":
		_r54_load_extra(_r56_extra, aura)
	# R56A end
	# R61D begin: Run 61 D's sheet loads last (its clips replace the same names: the Snow kinds' attacks redrawn), only with WORLD > R61 SNOW ON
	if _r61_extra != "":
		_r54_load_extra(_r61_extra, aura)
	# R61D end
	ok = not clips.is_empty()


var _paint_cache: Dictionary = {}


## A white mask of the pixels a tell paints in frame i of clip n: data tell_paint {rect: [x0, y0, x1, y1] from the feet, facing right,
## colors: ["#rrggbb", ...] (empty = every non-ink pixel in the rect)}. Tinted by modulate with the tell colour. Cached.
## i23c (the critic: the Ox and the Hound went flat solid red, the drawing gone): a REGION paint (no colors) paints a 2 px inner rim of the
## silhouette and a sparse ordered dither (3 of 16) inside, so the warning stays loud and the drawing reads through it; colour paints (a blade)
## stay solid. Data "fill": "solid" keeps the old full fill.
func paint_mask(n: StringName, i: int, tp: Dictionary) -> Texture2D:
	var key: String = "%s|%d|%s" % [n, i, str(tp)]
	if _paint_cache.has(key):
		return _paint_cache[key] as Texture2D
	var src: Image = (tex(n, i) as ImageTexture).get_image()
	var anc: Vector2i = anchor_of(n)  # Run 45 M: a redone clip's own anchor
	var r: Array = tp.get("rect", [-999, -999, 999, 999])
	var cols: Array[Color] = []
	for c: Variant in (tp.get("colors", []) as Array):
		cols.append(Color(String(c)))
	var rim: bool = cols.is_empty() and String(tp.get("fill", "rim")) != "solid"
	var out: Image = Image.create_empty(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var p: Color = src.get_pixel(x, y)
			if p.a < 0.5 or p.is_equal_approx(INK):
				continue
			var lx: int = x - anc.x
			var ly: int = y - anc.y
			if lx < int(r[0]) or ly < int(r[1]) or lx > int(r[2]) or ly > int(r[3]):
				continue
			if rim and not (int((BAYER4[y % 4] as Array)[x % 4]) < 3 or _near_edge(src, x, y)):
				continue
			if not cols.is_empty():
				var hit: bool = false
				for c: Color in cols:
					if p.is_equal_approx(c):
						hit = true
						break
				if not hit:
					continue
			out.set_pixel(x, y, Color.WHITE)
	var t: ImageTexture = ImageTexture.create_from_image(out)
	_paint_cache[key] = t
	return t


const BAYER4: Array[Array] = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


## True when a transparent pixel (or the cell's edge) lies within 2 px (a diamond) of (x, y): the silhouette's inner rim.
static func _near_edge(src: Image, x: int, y: int) -> bool:
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			if absi(dx) + absi(dy) > 2 or (dx == 0 and dy == 0):
				continue
			var xx: int = x + dx
			var yy: int = y + dy
			if xx < 0 or yy < 0 or xx >= src.get_width() or yy >= src.get_height() or src.get_pixel(xx, yy).a < 0.5:
				return true
	return false


func has_clip(n: StringName) -> bool:
	return clips.has(n)


## Run 45 M: the cell and the anchor (the feet in the cell) a clip is drawn in: the sheet's own, or its extra sheet's.
func anchor_of(n: StringName) -> Vector2i:
	if clips.has(n) and (clips[n] as Dictionary).has("anchor"):
		return (clips[n] as Dictionary)["anchor"] as Vector2i
	return anchor


func cell_of(n: StringName) -> Vector2i:
	if clips.has(n) and (clips[n] as Dictionary).has("cell"):
		return (clips[n] as Dictionary)["cell"] as Vector2i
	return cell


## Run 45 M: the drawing of clip `n` at tick `f` of `total`, from the clip's relative holds (weights stretched over `total` ticks); -1 when the clip has no holds.
func hold_index(n: StringName, f: int, total: int) -> int:
	if not clips.has(n):
		return -1
	var holds: Array = (clips[n] as Dictionary).get("holds", []) as Array
	if holds.is_empty():
		return -1
	var sum: int = 0
	for h: Variant in holds:
		sum += maxi(1, int(h))
	if bool((clips[n] as Dictionary).get("raw", false)):  # the holds are ticks: played as drawn, the tail from loop_from looping (a long beam, a long toll)
		var lf: int = int((clips[n] as Dictionary).get("loop_from", -1))
		var t: int = f
		if t >= sum and lf >= 0 and lf < holds.size():
			var pre: int = 0
			for j: int in lf:
				pre += maxi(1, int(holds[j]))
			t = pre + (t - pre) % maxi(1, sum - pre)
		var acc2: int = 0
		for i2: int in holds.size():
			acc2 += maxi(1, int(holds[i2]))
			if t < acc2:
				return i2
		return holds.size() - 1
	var pos: float = float(f) * float(sum) / float(maxi(1, total))
	var acc: int = 0
	for i: int in holds.size():
		acc += maxi(1, int(holds[i]))
		if pos < float(acc):
			return i
	return holds.size() - 1


func frame_count(n: StringName) -> int:
	return (clips[n]["frames"] as Array).size() if clips.has(n) else 0


## The frame index of clip `n` after `t` ticks (60 Hz) at the clip's fps; a one-shot clip holds its last drawing.
func frame_at(n: StringName, t: int) -> int:
	if not clips.has(n):
		return 0
	var cd: Dictionary = clips[n]
	var count: int = (cd["frames"] as Array).size()
	# R53 begin
	var r53_fps: int = R53Flow.clip_fps(id, n, int(cd["fps"]))  # Run 53 lane F (leftover 6): a Wasteland loop's fps where R53 FLOW acts; else the sheet's own
	if r53_fps != int(cd["fps"]):
		var j: int = (t * r53_fps) / 60
		return j % count if bool(cd["loop"]) else mini(j, count - 1)
	# R53 end
	var i: int = (t * int(cd["fps"])) / 60
	return i % count if bool(cd["loop"]) else mini(i, count - 1)


func tex(n: StringName, i: int, layer: String = "frames") -> Texture2D:
	if not clips.has(n):
		return null
	var arr: Array = clips[n][layer]
	return arr[clampi(i, 0, arr.size() - 1)] as Texture2D


# R52 begin: lane E (Run 52): the same two images as _flash_of / _aura_of below (byte for byte: tests/r52_e_art_build_test.gd), from the RGBA8 bytes and the used rect instead of
# get_pixel / set_pixel on every pixel of the cell (and no array of four Vector2i per transparent pixel): the first use of an enemy builds every drawing, so this is the first-use hitch.
static func _r52_bytes_of(c: Color) -> PackedByteArray:
	var one: Image = Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	one.set_pixel(0, 0, c)  # Godot's own colour to byte conversion, whatever it rounds to
	return one.get_data()


static func _r52_flash_of(src: Image) -> Image:
	var w: int = src.get_width()
	var h: int = src.get_height()
	var d: PackedByteArray = src.get_data()
	var out: PackedByteArray = d.duplicate()
	var ink: PackedByteArray = _r52_bytes_of(INK)
	var fl: PackedByteArray = _r52_bytes_of(FLASH)
	var u: Rect2i = src.get_used_rect()
	for y: int in range(u.position.y, u.end.y):
		var o: int = (y * w + u.position.x) * 4
		for x: int in u.size.x:
			if d[o + 3] >= 128 and not (d[o] == ink[0] and d[o + 1] == ink[1] and d[o + 2] == ink[2] and d[o + 3] == ink[3]):
				out[o] = fl[0]
				out[o + 1] = fl[1]
				out[o + 2] = fl[2]
				out[o + 3] = fl[3]
			o += 4
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out)


static func _r52_aura_of(src: Image, col: Color) -> Image:
	var w: int = src.get_width()
	var h: int = src.get_height()
	var d: PackedByteArray = src.get_data()
	var out: PackedByteArray = PackedByteArray()
	out.resize(w * h * 4)
	var cb: PackedByteArray = _r52_bytes_of(Color(col.r, col.g, col.b, 1.0))
	var u: Rect2i = src.get_used_rect().grow(1).intersection(Rect2i(0, 0, w, h))
	var row: int = w * 4
	for y: int in range(u.position.y, u.end.y):
		var o: int = (y * w + u.position.x) * 4
		for x: int in range(u.position.x, u.end.x):
			if d[o + 3] < 128 and ((x < w - 1 and d[o + 7] >= 128) or (x > 0 and d[o - 1] >= 128) or (y < h - 1 and d[o + row + 3] >= 128) or (y > 0 and d[o - row + 3] >= 128)):
				out[o] = cb[0]
				out[o + 1] = cb[1]
				out[o + 2] = cb[2]
				out[o + 3] = cb[3]
			o += 4
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out)


# R52 end
static func _flash_of(src: Image) -> Image:
	var out: Image = src.duplicate() as Image
	for y: int in src.get_height():
		for x: int in src.get_width():
			var p: Color = src.get_pixel(x, y)
			if p.a > 0.5 and not p.is_equal_approx(INK):
				out.set_pixel(x, y, FLASH)
	return out


static func _aura_of(src: Image, col: Color) -> Image:
	var w: int = src.get_width()
	var h: int = src.get_height()
	var out: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y: int in h:
		for x: int in w:
			if src.get_pixel(x, y).a > 0.5:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and src.get_pixel(q.x, q.y).a > 0.5:
					out.set_pixel(x, y, Color(col.r, col.g, col.b, 1.0))
					break
	return out
# R54 begin: lane E (Run 54, R54EnemyGold): a gold beat's drawing. The crimson tell pixels a sheet bakes in (the pilgrim's slab seams, the tortoise's eyes and
# cracks, the mule's rear) are swapped for the parry gold ramp (IchorEnemy.TELL_COLORS gold), every other pixel byte for byte the same. Cached per drawing.
const R54_GOLD_SWAP: Dictionary[int, int] = {0xff3b2f: 0xffc934, 0xff5a5a: 0xfff08a, 0xe0314a: 0xe08a14}
var _r54_gold_cache: Dictionary = {}


func r54_gold_tex(n: StringName, i: int) -> Texture2D:
	var key: String = "%s|%d" % [n, i]
	if _r54_gold_cache.has(key):
		return _r54_gold_cache[key] as Texture2D
	var t0: Texture2D = tex(n, i)
	if not (t0 is ImageTexture):
		return t0
	var src: Image = (t0 as ImageTexture).get_image()
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	var b: PackedByteArray = src.get_data()
	var swapped: int = 0
	for o: int in range(0, b.size(), 4):
		if b[o + 3] == 0:
			continue
		var rgb: int = (b[o] << 16) | (b[o + 1] << 8) | b[o + 2]
		if R54_GOLD_SWAP.has(rgb):
			var g: int = R54_GOLD_SWAP[rgb]
			b[o] = (g >> 16) & 0xff
			b[o + 1] = (g >> 8) & 0xff
			b[o + 2] = g & 0xff
			swapped += 1
	var out: Texture2D = t0
	if swapped > 0:
		out = ImageTexture.create_from_image(Image.create_from_data(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8, b))
	_r54_gold_cache[key] = out
	return out


## The R54 extra sheet json for this id ("" = none): the R52 base (its row ON) + "_r54.json", only while F2 WORLD > R54 ENEMY ATTACKS is ON (main thread).
var _r54_extra: String = ""
static var _r54_has: Dictionary = {}


static func r54_extra_for(enemy_id: StringName, r52_rows: int) -> String:
	if not F2Tunables.r54_row(F2Tunables.R54_ENEMIES):
		return ""
	var b: String = _r52_base_for(enemy_id, r52_rows)
	if b == "":
		return ""
	if not _r54_has.has(b):
		_r54_has[b] = (b + "_r54.json") if FileAccess.file_exists(b + "_r54.json") and ResourceLoader.exists(b + "_r54.png") else ""
	return String(_r54_has[b])


func _r54_load_extra(js_path: String, aura: Color) -> void:
	var e: Variant = JSON.parse_string(FileAccess.get_file_as_string(js_path))
	if not (e is Dictionary):
		return
	var ed: Dictionary = e as Dictionary
	var ep: String = js_path.get_base_dir() + "/" + String(ed.get("png", ""))
	if not ResourceLoader.exists(ep):
		return
	var ec: Array = ed.get("cell", [cell.x, cell.y]) as Array
	var ea: Array = ed.get("anchor", [anchor.x, anchor.y]) as Array
	var ecell: Vector2i = Vector2i(int(ec[0]), int(ec[1]))
	var esheet: Image = (load(ep) as Texture2D).get_image()
	if esheet.is_compressed():
		esheet.decompress()
	esheet.convert(Image.FORMAT_RGBA8)
	var ecm: Dictionary = ed.get("clips", {}) as Dictionary
	for en_var: Variant in ecm.keys():
		var ecd: Dictionary = ecm[en_var] as Dictionary
		var erow: int = int(ecd.get("row", 0))
		var eframes: Array[Texture2D] = []
		var eflashes: Array[Texture2D] = []
		var eauras: Array[Texture2D] = []
		for i: int in int(ecd.get("frames", 1)):
			var img: Image = esheet.get_region(Rect2i(i * ecell.x, erow * ecell.y, ecell.x, ecell.y))
			eframes.append(ImageTexture.create_from_image(img))
			eflashes.append(ImageTexture.create_from_image(_r52_flash_of(img)))
			eauras.append(ImageTexture.create_from_image(_r52_aura_of(img, aura)))
		clips[StringName(String(en_var))] = {"frames": eframes, "flash": eflashes, "aura": eauras, "fps": int(ecd.get("fps", 10)), "loop": bool(ecd.get("loop", false)),
			"cell": ecell, "anchor": Vector2i(int(ea[0]), int(ea[1])), "holds": ecd.get("holds", []) as Array, "raw": bool(ecd.get("raw", false)), "loop_from": int(ecd.get("loop_from", -1))}
# R54 end
# R55A begin: lane A (Run 55). The redrawn attack clips: <the sheet's base>_r55.png + .json (one extra sheet entry) beside the sheet the enemy reads today (its R52 sheet
# when that row is ON, else assets/enemies/...), loaded only while R55Scope.enemy_anim() (F2 WORLD > R55 ENEMY ANIM; never the finale; the BEGIN route only with BEGIN PARTS).
# Row OFF or no file = Run 54's art byte for byte (no key change, nothing loaded). IchorEnemy._show asks r55_twin for the clip; _frame_index plays an _r55 clip's raw holds.
var _r55_extra: String = ""
static var _r55_has: Dictionary = {}  ## "<base>" -> "<base>_r55.json" or "" (never re-checked on disk)


## The base path (no extension) _load reads for this id with these R52 rows (main thread: _r52_has is filled by _r52_base_for).
static func r55_base_for(enemy_id: StringName, r52_rows: int) -> String:
	var b: String = _r52_base_for(enemy_id, r52_rows)
	if b != "":
		return b
	var s: String = String(enemy_id)
	if s.begins_with("forest_"):
		return "res://assets/enemies/forest/%s/%s" % [s.trim_prefix("forest_"), s.trim_prefix("forest_")]
	if s.begins_with("snow_"):
		return "res://assets/enemies/snow/%s/%s" % [s.trim_prefix("snow_"), s.trim_prefix("snow_")]
	return "res://assets/enemies/%s/%s" % [s, s]


## The R55 extra sheet json for this id ("" = none), only while R55Scope.enemy_anim() (main thread).
# R56A begin: lane A (Run 56): <base>_r56.json (one extra sheet entry {png, cell, anchor, clips}; its "png" may name a sheet already beside it),
# only while R56Scope.anim() acts (WORLD > R56 FIRST-MINUTES ANIM in a first-minutes place; never the finale). OFF = Run 55 exactly.
var _r56_extra: String = ""
# R61D begin
var _r61_extra: String = ""  ## Run 61 D: the <name>_r61.json beside the sheet ("" = none or WORLD > R61 SNOW OFF)
# R61D end
static var _r56_has: Dictionary = {}


static func r56_extra_for(enemy_id: StringName, r52_rows: int) -> String:
	if not R56Scope.anim():
		return ""
	var b: String = r55_base_for(enemy_id, r52_rows)
	if not _r56_has.has(b):
		_r56_has[b] = (b + "_r56.json") if FileAccess.file_exists(b + "_r56.json") else ""
	return String(_r56_has[b])
# R56A end


static func r55_extra_for(enemy_id: StringName, r52_rows: int) -> String:
	if not R55Scope.enemy_anim():
		return ""
	var b: String = r55_base_for(enemy_id, r52_rows)
	if not _r55_has.has(b):
		_r55_has[b] = (b + "_r55.json") if FileAccess.file_exists(b + "_r55.json") and ResourceLoader.exists(b + "_r55.png") else ""
	return String(_r55_has[b])


## The R55 sheet's "aliases": {name: target}: a subclass that draws a FIXED clip name (OxCarrier's collapse reads drawings of "rear" when it dies)
## gets the redrawn one under that name, in this art only (the row ON; the twins play the attack itself, so the alias is only that subclass's reader).
func _r55_aliases(js_path: String) -> void:
	var e: Variant = JSON.parse_string(FileAccess.get_file_as_string(js_path))
	if not (e is Dictionary):
		return
	var al: Dictionary = (e as Dictionary).get("aliases", {}) as Dictionary
	for k: Variant in al.keys():
		var tgt: StringName = StringName(String(al[k]))
		if clips.has(tgt):
			clips[StringName(String(k))] = clips[tgt]


## The clip IchorEnemy._show plays: in a tell / attack / recover the attack's own <attack id>_<state>_r55, else the clip's twin <clip>_r55, else `c` unchanged.
static func r55_twin(art: EnemyArt, c: StringName, st: StringName, aid: StringName) -> StringName:
	if art == null or art._r55_extra == "":
		return c
	if st == &"tell" or st == &"attack" or st == &"recover":
		var by: StringName = StringName("%s_%s_r55" % [aid, st])
		if art.clips.has(by) and R55Scope.enemy_anim():
			return by
	var tw: StringName = StringName(String(c) + "_r55")
	if art.clips.has(tw) and R55Scope.enemy_anim():
		return tw
	return c
# R55A end
