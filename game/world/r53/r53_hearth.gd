class_name R53Hearth
extends Node2D
## Run 53 lane V (F2 WORLD > R53 LOOK; the lead's polish: "make each light READ at 1x"): a light SOURCE that reads at game size and lights the play
## layer, drawn here in whole pixels (alpha 255, no scaling): a travellers' fire (`fire`) or an Ichor seep (`seep`) standing on the walk ground at
## (x, floor y):
##   fire  two logs, a flame 10 px tall on 4 drawings (6 ticks each), a warm POOL on the ground's top 4 rows 44 px wide in 3 ordered-dither steps, and a
##         banded light (radius 64) that washes the nearest ledge / wall face (ROOM_MASK: the pictures only, never him or a danger mark), flickering
##         with the flame.
##   seep  a crack `w` px long 2-4 px under the walk line with ember core pixels, the same dithered pool along it, and a flat capsule light.
##   vein  an Ichor fissure running DOWN a rock face `w` px from (x, y), glowing in an ordered dither either side, brightest mid-length (a lit niche that
##         breaks a black rock mass: the lead's ridge note), with a small round wash.
## Colours: the ember ramp under the parry's gold (gold = parry only; crimson = danger): deep 6a2e14, ember 9a4a1e, warm c87038, core d48650.

const ROOM_MASK: int = 8
const DEEP: Color = Color("6a2e14")
const EMBER: Color = Color("9a4a1e")
const WARM: Color = Color("c87038")
const CORE: Color = Color("d48650")  ## g 134: under the walk check's gold (g > 150) and the parry ramp
const LIGHT_COL: Color = Color("a0441c")  ## the wash: deeper than the pool (a lit snow rim must not turn gold: the walk check's g > 150)
const LOG_A: Color = Color("2a1a18")
const LOG_B: Color = Color("4a2e22")
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## 4 flame drawings, 8 x 10, bottom row on the logs: '.' empty, o deep, e ember, w warm, c core.
const FLAMES: Array = [
	["...o....", "..oe....", "..ewe...", ".oewo...", ".ewcwe..", "oewccwo.", "ewccccwe", ".ewccwe.", "..ewwe..", "...oo..."],
	["....o...", "...eo...", "..ewe...", "..owwe..", ".ewcwe..", ".owccwe.", "ewccccwe", ".ewccwe.", "..ewwe..", "...oo..."],
	["........", "..o.....", "..eo.o..", ".oweoe..", ".ewcwe..", "oewccweo", "ewccccwe", ".ewccwe.", "..ewwe..", "...oo..."],
	["........", "....o...", "...ewo..", "..ewwe..", ".oewcwo.", ".ewccwe.", "ewccccwe", ".ewccwe.", "..ewwe..", "...oo..."],
]
const FLICKER: Array[float] = [1.0, 0.86, 0.95, 0.9]

var kind: String = "fire"
var w: int = 100  ## a seep's length
var energy: float = 2.2
var light: PointLight2D = null
var frame: int = 0
var _t: int = 0
var _pool: PackedVector3Array = PackedVector3Array()  ## x, y, colour index (0 ember, 1 warm, 2 deep): baked once
var _crack: PackedVector3Array = PackedVector3Array()


static func make(d: Dictionary) -> R53Hearth:
	var h: R53Hearth = R53Hearth.new()
	h.kind = String(d.get("kind", "fire"))
	h.w = int(d.get("w", 100))
	h.energy = float(d.get("e", 1.1 if h.kind == "fire" else 0.9))  # snow is bright: a stronger warm wash turns lit snow gold (the walk check, the parry's colour)
	h.name = "R53%s_%d" % [h.kind.capitalize(), int(d.get("x", 0))]
	h.position = Vector2(roundf(float(d.get("x", 0.0))), roundf(float(d.get("y", 0.0))))  # y = the walk line under it
	return h


func _ready() -> void:
	add_to_group(&"r53_hearth")
	z_index = -38  # over the play picture (-40), under him and the enemies
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bake()
	var col: Color = LIGHT_COL
	if kind == "vein":
		light = BandedLight.make(40, 3, col, energy)
		light.position = Vector2(0.0, float(w) * 0.5)
	elif kind == "seep":
		light = PointLight2D.new()
		light.texture = BandedLight.capsule_texture(w, 16, 3)
		light.color = col
		light.energy = energy
		light.blend_mode = Light2D.BLEND_MODE_ADD
		light.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		light.position = Vector2(0.0, -4.0)
	else:
		light = BandedLight.make(64, 3, col, energy)
		light.position = Vector2(0.0, -10.0)
	light.name = "Light"
	light.range_item_cull_mask = ROOM_MASK
	light.shadow_enabled = false
	add_child(light)


## The pool (and a seep's crack), once: whole pixels on the ground's top rows, density falling with distance in 3 Bayer steps.
func _bake() -> void:
	var half: float = 22.0 if kind == "fire" else float(w) * 0.5 + 8.0
	for row: int in 4:
		var rw: float = half * [1.0, 0.92, 0.78, 0.6][row]
		var x0: int = -int(rw)
		for x: int in range(x0, int(rw) + 1):
			var f: float = 1.0 - absf(float(x)) / maxf(rw, 1.0)  # 1 at the centre -> 0 at the edge
			var dens: float = 0.75 if f > 0.66 else (0.5 if f > 0.33 else 0.25)
			var ci: float = 1.0 if f > 0.66 else (0.0 if f > 0.33 else 2.0)
			if row == 0:  # the walk line's own row: SOLID in the middle, never a 1 px on/off row (the walk check reads a regular dotted row as a drawn line)
				dens = 1.0 if f > 0.4 else (0.5 if f > 0.2 else 0.0)
				ci = 0.0 if f > 0.4 else 2.0
			var th: float = (float(BAYER[(row & 3) * 4 + (x & 3)]) + 0.5) / 16.0
			if dens > th:
				_pool.append(Vector3(float(x), float(row), ci))
	if kind == "vein":
		_pool.clear()
		var vr: RandomNumberGenerator = RandomNumberGenerator.new()
		vr.seed = int(position.x) * 13 + int(position.y)
		var vx: int = 0
		for y2: int in w:
			if vr.randf() < 0.3:
				vx = clampi(vx + vr.randi_range(-1, 1), -4, 4)
			var fade: float = 1.0 - absf(float(y2) - float(w) * 0.5) / (float(w) * 0.5)  # brightest in the middle of its length
			_crack.append(Vector3(float(vx), float(y2), 2.0 if (fade > 0.5 and vr.randf() < 0.18) else (0.0 if fade > 0.25 else 1.0)))
			for side: int in [-1, 1]:  # the glow either side, an ordered dither thinning to the ends
				var th2: float = (float(BAYER[(y2 & 3) * 4 + ((vx + side) & 3)]) + 0.5) / 16.0
				if fade * 0.7 > th2:
					_crack.append(Vector3(float(vx + side), float(y2), 1.0 if fade > 0.6 else 3.0))
		return
	if kind == "seep":
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = int(position.x) * 7 + int(position.y)
		var y: int = 2
		for x: int in range(-w / 2, w / 2):
			if rng.randf() < 0.25:
				y = clampi(y + rng.randi_range(-1, 1), 1, 4)
			_crack.append(Vector3(float(x), float(y), 2.0 if rng.randf() < 0.1 else 0.0))  # a hot core pixel here and there, never a regular dotted row
			if rng.randf() < 0.35:
				_crack.append(Vector3(float(x), float(y + 1), 3.0))


func _physics_process(_d: float) -> void:
	_t += 1
	if _t % 10 == 1 and light != null:  # a light far off screen is off (SnowLights' rule: only what is in view lights)
		var cam: Camera2D = get_viewport().get_camera_2d()
		if cam != null:
			var on: bool = Rect2(cam.get_screen_center_position() - Vector2(320.0, 180.0), Vector2(640.0, 360.0)).grow(160.0).has_point(global_position)
			if light.enabled != on:
				light.enabled = on
	if _t % 6 == 0:
		frame = (frame + 1) % FLAMES.size()
		if light != null:
			light.energy = energy * FLICKER[frame]
		queue_redraw()


func _draw() -> void:
	var cols: Array[Color] = [EMBER, WARM, DEEP, LOG_A]
	for p: Vector3 in _pool:
		draw_rect(Rect2(p.x, p.y, 1.0, 1.0), cols[int(p.z)])
	if kind == "seep" or kind == "vein":
		for c: Vector3 in _crack:
			draw_rect(Rect2(c.x, c.y, 1.0, 1.0), [WARM, EMBER, CORE, DEEP][int(c.z)])
		return
	draw_rect(Rect2(-7.0, -2.0, 14.0, 2.0), LOG_A)  # the logs, on the walk line
	draw_rect(Rect2(-6.0, -3.0, 12.0, 1.0), LOG_B)
	var fr: Array = FLAMES[frame] as Array
	for ry: int in fr.size():
		var s: String = String(fr[ry])
		for rx: int in s.length():
			var ch: String = s[rx]
			if ch == ".":
				continue
			var c2: Color = DEEP if ch == "o" else (EMBER if ch == "e" else (WARM if ch == "w" else CORE))
			draw_rect(Rect2(float(rx - 4), float(ry - 13), 1.0, 1.0), c2)
