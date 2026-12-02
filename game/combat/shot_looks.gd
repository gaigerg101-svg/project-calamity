class_name ShotLooks
extends RefCounted
## Run 38 lane E (rule P1, P2): one LOOK per shooter. GG, 20 Nov: "ALOT OF ENEMIES FIRE THE SAME DOT PROJECTILE, WE NEED SOME TO BE LIKE AN ICE SHARD OR A SLOW MOVING BEAM".
## data/shot_looks.json maps every shooter kind to a look and every look to its behaviour; a look is either a baked sheet (assets/enemies/fx/shots/<look>.png + .json, made by
## tools/r38/e_looks.py from the pixelfx effect picked by eye, key r38e_<look> in data/fx_picks.json) or a code drawing (the beam, the floor wave, the old dart).
## F2 FX > R38 SHOT LOOKS (default per data "default_on"): OFF = every shot is drawn and flies exactly as Run 37 did (the shared dart, the flat needle, the floor-row beam, the comb).

const ROW: StringName = &"r38e_shot_looks"
const DATA_PATH: String = "res://data/shot_looks.json"
const SHEET_DIR: String = "res://assets/enemies/fx/shots/"

static var _data: Dictionary = {}
static var _loaded: bool = false
static var _tex: Dictionary = {}  ## look -> Texture2D
static var _meta: Dictionary = {}  ## look -> Dictionary (the sheet's json)


static func register_f2() -> void:
	F2Tunables.section_of_tab["FX"] = "COMBAT"
	F2Tunables.add_toggle("FX", ROW, "R38 SHOT LOOKS", "ON (Run 38 E, GG 20 Nov: 'a lot of enemies fire the same dot'): every shooter has its own shot: the Rime Wisp a spinning ice shard that flies fast and straight, the Cairn Warden a slow frost beam that sweeps down to the floor, the Prayer Bell a wave of ice spikes along its ledge, the Lantern Bloom a mote with a tail. OFF: Run 37's shared dot, flat beam and comb", default_on())
	F2Tunables.add_toggle("FX", THROWN_ROW, "R39 THROWN LOOKS", "ON (Run 39 E, GG 20 Nov: 'a lot of enemies fire the same dot'): the Burrow Maw spits a knot of root that bursts into thorns, the Gullet Miner throws a chunk of ore that bounces once, the Grenadier lobs a fused bomb that sits in a solid ring until it blows; each shows where it lands in one solid ring from the throw. OFF: Run 11's acid glob for all three", thrown_default_on())


## Run 39 E: F2 FX > R39 THROWN LOOKS: the Burrow Maw's root glob, the Gullet Miner's ore chunk and the Grenadier's bomb (default per data "thrown_default_on").
const THROWN_ROW: StringName = &"r39e_thrown_looks"


static func thrown_default_on() -> bool:
	_load()
	return bool(_data.get("thrown_default_on", false))


static func thrown_on() -> bool:
	return F2Tunables.get_b(THROWN_ROW, thrown_default_on())


static func default_on() -> bool:
	_load()
	return bool(_data.get("default_on", false))


static func enabled() -> bool:
	return F2Tunables.get_b(ROW, default_on())


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		_data = parsed


## The data (tests read it).
static func data() -> Dictionary:
	_load()
	return _data


## The look a shooter kind uses ("" = none). Shooter kinds are the enemy data ids (snow_wisp, forest_lantern_bloom ...).
static func look_of(shooter: StringName) -> StringName:
	_load()
	var s: Dictionary = _data.get("shooters", {}) as Dictionary
	return StringName(String(s.get(String(shooter), "")))


static func behaviour_of(look: StringName) -> String:
	_load()
	var l: Dictionary = (_data.get("looks", {}) as Dictionary).get(String(look), {}) as Dictionary
	return String(l.get("behaviour", ""))


## The baked sheet of a look: {"tex": Texture2D, "cell": Vector2i, "pivot": Vector2i, "frames": int, "rows": int, "fps": int, "mode": String, "angles": Array, "mirrored": bool}; {} when the look is drawn in code.
static func sheet(look: StringName) -> Dictionary:
	var key: String = String(look)
	if _meta.has(key):
		return _meta[key] as Dictionary
	var jp: String = SHEET_DIR + key + ".json"
	if not FileAccess.file_exists(jp):
		_meta[key] = {}
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(jp))
	var tex: Texture2D = load(SHEET_DIR + key + ".png") as Texture2D
	if not (parsed is Dictionary) or tex == null:
		_meta[key] = {}
		return {}
	var m: Dictionary = parsed
	var cell: Array = m.get("cell", [0, 0]) as Array
	var pv: Array = m.get("pivot", [0, 0]) as Array
	var pvm: Array = m.get("pivot_m", pv) as Array
	var out: Dictionary = {"tex": tex, "cell": Vector2i(int(cell[0]), int(cell[1])), "pivot": Vector2i(int(pv[0]), int(pv[1])), "pivot_m": Vector2i(int(pvm[0]), int(pv[1])), "frames": int(m.get("frames", 1)), "rows": int(m.get("rows", 1)),
		"fps": int(m.get("fps", 15)), "mode": String(m.get("mode", "aim")), "angles": m.get("angles", []), "mirrored": bool(m.get("mirrored", false))}
	_meta[key] = out
	return out


## Draws one frame of a baked look on `ci` (a CanvasItem inside its own _draw) with its pivot on `at` (whole pixels, nothing scaled or rotated).
## `tick` drives the loop; a spin look steps its rows, an aim look picks the row nearest to the flight angle (degrees, 0 = right, clockwise on screen) and the mirrored half when flying left.
static func draw_frame(ci: CanvasItem, look: StringName, at: Vector2, tick: int, vel: Vector2) -> bool:
	var s: Dictionary = sheet(look)
	if s.is_empty():
		return false
	var cell: Vector2i = s["cell"] as Vector2i
	var pv: Vector2i = s["pivot"] as Vector2i
	var frames: int = int(s["frames"])
	var step: int = maxi(1, int(round(60.0 / float(maxi(1, int(s["fps"]))))))
	var col: int = (tick / step) % maxi(1, frames)
	var row: int = 0
	if String(s["mode"]) == "spin":
		col = (tick / step) % maxi(1, frames)
	else:
		var angs: Array = s["angles"] as Array
		var left: bool = vel.x < 0.0
		var a: float = rad_to_deg(atan2(vel.y, absf(vel.x)))
		var best: int = 0
		var err: float = INF
		for i: int in angs.size():
			var e: float = absf(float(angs[i]) - a)
			if e < err:
				err = e
				best = i
		row = best + (angs.size() if (left and bool(s["mirrored"])) else 0)
	var src: Rect2 = Rect2(Vector2(col * cell.x, row * cell.y), Vector2(cell))
	var px: int = pv.x if not (String(s["mode"]) == "aim" and vel.x < 0.0 and bool(s["mirrored"])) else (s["pivot_m"] as Vector2i).x
	ci.draw_texture_rect_region(s["tex"] as Texture2D, Rect2(at.round() - Vector2(px, pv.y), Vector2(cell)), src)
	return true


## A wave look (floor_wave): frame `col` of row 0 (flying right) or row 1 (the mirrored half, left), its pivot on `at`, only the part the front has reached so far (`reach` px from the pivot, plus the
## blades just behind it): the sheet draws its whole row of spikes at once, the clip is what makes it crawl along the ledge and stop at the ledge's end.
static func draw_wave(ci: CanvasItem, look: StringName, at: Vector2, col: int, left: bool, reach: float) -> bool:
	var s: Dictionary = sheet(look)
	if s.is_empty():
		return false
	var cell: Vector2i = s["cell"] as Vector2i
	var pv: Vector2i = (s["pivot_m"] as Vector2i) if left else (s["pivot"] as Vector2i)
	var c: int = clampi(col, 0, int(s["frames"]) - 1)
	var row: int = 1 if (left and int(s["rows"]) > 1) else 0
	var r: int = int(ceil(reach)) + 3
	var sx0: int = 0
	var sw: int = mini(cell.x, pv.x + r) if not left else cell.x
	if left:
		sx0 = maxi(0, pv.x - r)
		sw = cell.x - sx0
	else:
		sw = clampi(pv.x + r, 0, cell.x)
	if sw <= 0:
		return true
	var src: Rect2 = Rect2(Vector2(c * cell.x + sx0, row * cell.y), Vector2(sw, cell.y))
	ci.draw_texture_rect_region(s["tex"] as Texture2D, Rect2(at.round() + Vector2(sx0 - pv.x, -pv.y), Vector2(sw, cell.y)), src)
	return true
