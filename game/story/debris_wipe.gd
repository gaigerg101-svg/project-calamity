class_name DebrisWipe
extends CanvasLayer
## Run 19 lane B (the brief, the transformation: "the camera follows through the hole. No picture edges in the pan"; the walkthrough's
## pan from the Hall out to the Cloister showed the Hall's end wall as a hard seam): as the view follows it out through the broken wall, a
## burst of the wall's own rubble and the window's glass flies past the camera toward the storm for `life` ticks: chunks of whole pixels
## (stone, mortar, lit glass), each with a 1 px dark outline, thick in the middle of the burst and thinning out, so the seam is never seen.
## Never a flash, never a fade. F2 FINALE > DEBRIS THROUGH THE HOLE (ON).

const ROW: StringName = &"r19b_debris_wipe"
const LAYER: int = 49
const STONE: Array[Color] = [Color("383345"), Color("4b4357"), Color("5f5465"), Color("292636"), Color("75646f")]
const GLASS: Array[Color] = [Color("223c9e"), Color("3574f7"), Color("a86eed"), Color("19057b")]  ## the rose window's own glass (B2 critic: no confetti teal / orange)
const INK: Color = Color("0b0912")
const CHUNKS: int = 820

var life: int = 30
var t: int = 0
var dir: int = 1  ## the way the chunks fly (1 = right)
var covered: float = 0.0  ## tests: the share of the screen the chunks covered at the burst's peak
var _chunks: Array[Vector4] = []  ## x, y, size, speed
var _cols: Array[Color] = []
var _shapes: Array[PackedVector2Array] = []
var _canvas: Control = null


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func register_f2() -> void:
	F2Tunables.add_toggle("FINALE", ROW, "DEBRIS THROUGH THE HOLE", "ON (Run 19): as the view follows it out through the broken wall, the wall's rubble and the window's glass fly past the camera (no seam of the Hall's end wall in the pan). OFF: the bare pan", true)


static func burst(tree: SceneTree, ticks: int = 36, direction: int = 1) -> DebrisWipe:
	if tree == null or not on():
		return null
	var w: DebrisWipe = DebrisWipe.new()
	w.life = ticks
	w.dir = direction
	tree.root.add_child(w)
	return w


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1977
	# Run 19 B (B2 critic, hard fail: the Hall picture's edge showed in the pan between 8 and 24 ticks after the break): a THICK wall of
	# rubble in the middle of the burst (the pan crosses the seam behind it), thinning at both ends
	for i: int in CHUNKS:
		var sz: float = float(rng.randi_range(8, 30))
		var x: float = rng.randf_range(-900.0, 0.0) if dir > 0 else rng.randf_range(640.0, 1540.0)
		if i % 3 == 1:  # tr18: the pan's first ticks: a third of it over the whole frame from the first tick (it bursts at the camera)
			x = rng.randf_range(-60.0, 700.0)
		elif i % 3 == 2:  # a third gathers in the burst's middle
			x = rng.randf_range(-260.0, 100.0) if dir > 0 else rng.randf_range(540.0, 900.0)  # thick from the first ticks (tr16: the seam showed 6 ticks before the wall of rubble arrived)
		var y: float = rng.randf_range(-10.0, 370.0)
		_chunks.append(Vector4(x, y, sz, rng.randf_range(26.0, 44.0)))
		_cols.append(GLASS[i % GLASS.size()] if i % 7 == 0 else STONE[rng.randi_range(0, STONE.size() - 1)])
		# tr11 sheet: square chunks read as placeholder blocks; every chunk is its own broken shape (5 corners, each at its own reach)
		var shape: PackedVector2Array = PackedVector2Array()
		var a0: float = rng.randf_range(0.0, TAU)
		for k: int in 5:
			var a: float = a0 + TAU * float(k) / 5.0 + rng.randf_range(-0.3, 0.3)
			var r: float = sz * 0.5 * rng.randf_range(0.55, 1.0)
			shape.append(Vector2(cos(a) * r, sin(a) * r * 0.75).round())
		_shapes.append(shape)
	_canvas = Control.new()
	_canvas.size = Vector2(640, 360)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw)
	add_child(_canvas)


func _physics_process(_delta: float) -> void:
	t += 1
	_canvas.queue_redraw()
	if t >= life:
		queue_free()


func _draw() -> void:
	var area: float = 0.0
	for i: int in _chunks.size():
		var c: Vector4 = _chunks[i]
		var x: float = roundf(c.x + float(dir) * c.w * float(t))
		var y: float = roundf(c.y + 0.4 * float(t) * (1.0 if i % 2 == 0 else -1.0))
		var s: float = c.z
		if x + s < 0.0 or x > 640.0:
			continue
		var ctr: Vector2 = Vector2(x + s * 0.5, y + s * 0.35)
		var outer: PackedVector2Array = PackedVector2Array()
		var inner: PackedVector2Array = PackedVector2Array()
		for v: Vector2 in _shapes[i]:
			outer.append(ctr + v + v.sign())  # 1 px of ink all round
			inner.append(ctr + v)
		_canvas.draw_colored_polygon(outer, INK)
		_canvas.draw_colored_polygon(inner, _cols[i])
		_canvas.draw_line(inner[0], inner[1], _cols[i].lightened(0.25))  # one lit broken edge
		area += s * s * 0.7
	covered = maxf(covered, minf(1.0, area / (640.0 * 360.0)))
