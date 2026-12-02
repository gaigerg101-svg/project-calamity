class_name FinaleCloudCover
extends Node2D
## The cloud bank the cut into the fall hides in (FINALE.md 15.3, T4 panel 6). Lane B drives it: FinaleRoom.cloud_bank(k), `k` 0 = nothing,
## 1 = the frame is inside the cloud.
## Run 15 (critic B1: "flat wavy cloud bands", "a full-screen pale grey flash"): rebuilt as real moving cloud. We are falling, so every shape streams
## UP past the frame every tick: a mass with a billowed top made of puffs that roll and drift, ragged wisps running ahead of it, three values from
## the fall's night palette (mid-dark, never pale, never a flash). Whole pixels, flat colours, no alpha.

const MID: Color = Color("2e2742")
const HI: Color = Color("4a4166")
const RIM: Color = Color("5e5680")
const LO: Color = Color("1f1a2e")
const PUFFS: int = 14
const WISPS: int = 18

var k: float = 0.0:
	set(v):
		v = clampf(v, 0.0, 1.0)
		if v != k:
			k = v
			visible = k > 0.0
			if k <= 0.0:
				leaving = false
			queue_redraw()
var leaving: bool = false  ## Run 15: on the way out the mass is mirrored, so it leaves through the TOP of the frame (we fall out of its underside)
var t: int = 0  ## ticks while visible: everything streams with it (tests read it)
var _puff: Array[Vector3] = []  ## x, radius, phase
var _wisp: Array[Vector3] = []  ## x, length, speed


func _ready() -> void:
	visible = false
	if get_parent() is CanvasLayer:
		get_parent().add_to_group(&"beat_keep")  # Run 15: the beat runner puts HUD layers (40+) aside during a scene; this one is the shot, not HUD
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 404
	for i: int in PUFFS:
		_puff.append(Vector3(-24.0 + float(i) * 52.0 + rng.randf_range(-10.0, 10.0), rng.randf_range(20.0, 38.0), rng.randf_range(0.0, TAU)))
	for i: int in WISPS:
		_wisp.append(Vector3(rng.randf_range(0.0, 640.0), rng.randf_range(16.0, 60.0), rng.randf_range(5.0, 9.0)))


func _physics_process(_delta: float) -> void:
	if not visible:
		return
	t += 1
	queue_redraw()


## The mass's top edge on screen: below the frame at k 0, above it at k 1.
func top_y() -> int:
	return roundi(lerpf(420.0, -90.0, k))


func _disk(c: Vector2i, r: int, col: Color, rim: bool) -> void:
	for dy: int in range(-r, r + 1):
		var w: int = int(sqrt(float(r * r - dy * dy)))
		_r(Rect2(c.x - w, c.y + dy, w * 2 + 1, 1), col)
		if rim and dy < -r / 3 and dy > -r:
			_r(Rect2(c.x - w, c.y + dy, 2, 1), RIM)  # the moonlit upper-left edge
			if posmod(dy, 2) == 0:
				_r(Rect2(c.x - w + 2, c.y + dy, maxi(w - 2, 0), 1), HI)


## Every rect goes through here: mirrored top to bottom while leaving (whole pixels either way).
func _r(r: Rect2, col: Color) -> void:
	if leaving:
		r.position.y = 360.0 - r.position.y - r.size.y
	draw_rect(r, col)


## A flat cloud layer seen from inside: a wide lens, lit along its upper edge, dark along its lower edge.
func _lens(c: Vector2i, hw: int, hh: int) -> void:
	for dy: int in range(-hh, hh + 1):
		var w: int = int(float(hw) * sqrt(1.0 - float(dy * dy) / float(hh * hh + 1)))
		var col: Color = RIM if dy == -hh else (HI if dy <= -hh + 2 else (LO if dy >= hh - 1 else MID))
		_r(Rect2(c.x - w, c.y + dy, w * 2 + 1, 1), col)
	_r(Rect2(c.x - hw / 2, c.y - hh, hw / 3, 1), RIM)


## A dark gap between two cloud layers (the depth of the cloud): a flat lens of the darkest value.
func _gap(c: Vector2i, hw: int, hh: int) -> void:
	for dy: int in range(-hh, hh + 1):
		var w: int = int(float(hw) * sqrt(1.0 - float(dy * dy) / float(hh * hh + 1)))
		_r(Rect2(c.x - w, c.y + dy, w * 2 + 1, 1), LO)


func _draw() -> void:
	var top: int = top_y()
	var rise: int = (t * 3) % 48  # the billows roll up through the mass as we fall
	# wisps run ahead of the mass, fast, streaking up past the frame
	for i: int in _wisp.size():
		var w: Vector3 = _wisp[i]
		var y: int = top - 30 - posmod(int(float(t) * w.z) + i * 61, 420) + 40
		if y < top - 8 and y > -80:
			var x: int = int(w.x) + int(sin(float(t) / 30.0 + float(i)) * 6.0)
			_r(Rect2(x, y, 2, int(w.y)), HI if i % 3 == 0 else MID)
			_r(Rect2(x + 3, y + 6, 1, int(w.y * 0.6)), MID)
	# the mass
	_r(Rect2(-16, top + 18, 672, 520), MID)
	# inside it, lower cloud layers keep rising past us (we fall through the cloud): wide flat lenses with a lit top edge, never balls or stripes
	for row: int in 7:
		var ry: int = top + 60 + posmod(row * 76 - t * 5, 532)
		for j: int in 4:
			var px: int = posmod(j * 197 + row * 71 + int(sin(float(t + row * 20) / 35.0) * 10.0), 840) - 100
			var hw: int = 46 + (j * 23 + row * 17) % 50
			if (j + row) % 3 == 0:
				_gap(Vector2i(px + 60, ry + 14), hw - 10, 4 + row % 3)  # Run 15 (critic B2: "a flat card"): dark gaps between the layers
			_lens(Vector2i(px, ry), hw, 6 + (j + row) % 5)
	# the billowed top: two offset rows of puffs of uneven size, so the edge never repeats like a row of domes
	for i: int in _puff.size():
		var p: Vector3 = _puff[i]
		var r: int = int(p.y) + int(sin(float(t) / 18.0 + p.z) * 3.0)
		var cx: int = int(p.x) + int(sin(float(t) / 40.0 + p.z) * 5.0)
		var cy: int = top + 18 + int(sin(float(t) / 14.0 + p.z) * 4.0) - (rise if i % 2 == 0 else (rise + 24) % 48) / 4
		_disk(Vector2i(cx + r / 2, cy + r / 2 + 6), r - 6, MID, false)
		_disk(Vector2i(cx, cy), r, MID, true)
		if i % 3 != 1:
			_disk(Vector2i(cx + r - 4, cy - r / 2 + 4), r / 2 + 2, MID, true)  # a smaller head on some puffs: a ragged top
