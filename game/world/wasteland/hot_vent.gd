class_name HotVent
extends Node2D
## Run 31 W, Run 41 B: a hot vent over a pipeline leak (docs/goal41/ITER_B.md, THE UPDRAFT). While he is in the air inside the column and holds Jump, the heat lifts him:
## his fall is turned into a rise up to RISE_PX_S. Free (no mana), for any hero: it is the PLACE's rule, never a power (no unlock, no relic; outside a column Jump, the double jump,
## the wings and the glide are untouched: tests/r41_b_vent_test.gd). The column is local (x 0..w, y 0..h, the foot at y = h). Drawn as flat rising tones (no orb), amber and dust only:
## never crimson-magenta (danger) and never gold (parry).
## Steady (period 0): always blowing (Run 31's vents). Breathing (period > 0): a cycle of `period` physics frames: DORMANT, then the TELL (the last `tell` frames: the grate glows
## amber and a short plume rises), then the BLOW (the first `blow` frames, the only time it lifts). `phase` shifts the cycle so a row of vents can run as a travelling wave.

const RISE_PX_S: float = 210.0  ## the column's top speed upward
const LIFT_PX_S2: float = 3000.0  ## how fast a fall turns into the rise (~0.15 s; it works against his gravity each tick)
const SHIMMER: Array[Color] = [Color("8d7578"), Color("a58983"), Color("bd9d8a")]  ## gate 7-9: heat, never gold
const AMBER_DIM: Color = Color("6b4230")  ## the leak's glow (Run 31: dim #6b4230 -> #8a4410, a core <= 2 px #bf5700)
const AMBER: Color = Color("8a4410")
const AMBER_CORE: Color = Color("bf5700")
const ASH: Color = Color("a58983")
const CAP_INK: Color = Color("13121c")
const CAP_LIT: Color = Color("e6cdaa")
const DORMANT: int = 0
const TELL: int = 1
const BLOW: int = 2

static var ridden_once: bool = false  ## he has been carried once this run: the HOLD cap and the shown rag stop (tests reset it)

var column: Rect2 = Rect2(0, 0, 48, 200)
var greybox: bool = false
var hero: Hero = null
var lifting: bool = false  ## tests: the heat is carrying him this tick
var lift_ticks: int = 0  ## tests: ticks carried so far
var period: int = 0  ## 0 = steady; else the cycle length in physics frames
var blow: int = 100
var tell: int = 30
var phase: int = 0
var teach: bool = false  ## the first vent he meets: the HOLD cap and the shown rag
var rich: bool = false  ## Run 41's look (ash flecks, the amber grate, the tell): false = Run 31's vents exactly
var clock_override: int = -1  ## tests: a fixed clock instead of the physics frame count
var _t: int = 0
var _near: bool = false


func _ready() -> void:
	z_index = -8
	add_to_group(&"hot_vent")


## The clock the cycle reads: one for every vent, so a row of them keeps its phases whatever chunk streamed in first.
func clock() -> int:
	return clock_override if clock_override >= 0 else Engine.get_physics_frames()


## DORMANT, TELL or BLOW now.
func state() -> int:
	if period <= 0:
		return BLOW
	var ph: int = (clock() + phase) % period
	if ph < blow:
		return BLOW
	if ph >= period - tell:
		return TELL
	return DORMANT


## Frames until the next blow starts (0 while it blows): the bot waits on this.
func frames_to_blow() -> int:
	if period <= 0:
		return 0
	var ph: int = (clock() + phase) % period
	if ph < blow:
		return 0
	return period - ph


func in_column(local: Vector2) -> bool:
	return local.x >= column.position.x and local.x <= column.end.x and local.y >= column.position.y - 8.0 and local.y <= column.end.y + 2.0


func _physics_process(d: float) -> void:
	_t += 1
	if hero == null or not is_instance_valid(hero):
		hero = get_tree().get_first_node_in_group(&"hero") as Hero
		if hero == null:
			return
	var p: Vector2 = hero.global_position - global_position
	var inside: bool = in_column(p)
	lifting = inside and state() == BLOW and not hero.is_on_floor() and hero.input.held(&"jump")
	if lifting:
		hero.velocity.y = maxf(hero.velocity.y - LIFT_PX_S2 * d, -RISE_PX_S)
		lift_ticks += 1
		ridden_once = true
	var near: bool = rich and teach and not ridden_once and p.x > column.position.x - 120.0 and p.x < column.end.x + 120.0 and p.y > column.position.y
	if near != _near:
		_near = near
		queue_redraw()
	if _t % 3 == 0:
		queue_redraw()


## The heat: three thin wavering strokes per vent (1 px wide, unbroken: never a dotted line), rising and fading out by getting shorter near the top quarter (no alpha); dust and amber
## tones. The tell: a glowing grate (two amber rows) and a plume a third of the column high; dormant: the grate's cold ember and a mote or two. Whole pixels.
func _draw() -> void:
	var w: int = int(column.size.x)
	var h: int = int(column.size.y)
	var st: int = state()
	var tk: int = clock() / 2 if period > 0 else _t / 2
	if st == BLOW:
		var strokes: int = 5 if rich else 3
		for s: int in strokes:
			var bx: int = w * (s + 1) / (strokes + 1)
			var head: int = h - ((tk + s * 71) % h)
			var top_cut: int = h / 4
			var length: int = (18 + (s * 4)) if not rich else (22 + (s % 3) * 7)
			if head < top_cut:
				length = maxi(0, length - (top_cut - head))
			var c: Color = SHIMMER[s % 3]
			var wide: float = 2.0 if (rich and s == strokes / 2) else 1.0
			for k: int in length:
				var y: int = head + k
				if y >= h:
					break
				var jx: int = int(roundf(sin(float(y + tk / 2 + s * 9) / 7.0) * 2.0))
				draw_rect(Rect2(float(bx + jx), float(y), wide, 1.0), c)
		if rich:
			for m: int in 9:  # ash flecks lifted by it: 1 px, a slower rise than the strokes
				var fy: int = h - ((tk * 2 + m * 53) % h)
				var fx: int = 4 + ((m * 37 + (h - fy) / 6) % maxi(8, w - 8))
				draw_rect(Rect2(float(fx), float(fy), 1.0, 1.0), ASH)
			draw_rect(Rect2(float(w / 8), float(h - 3), float(w * 3 / 4), 3.0), AMBER)
			draw_rect(Rect2(float(w / 4), float(h - 3), float(w / 2), 1.0), AMBER_CORE)
			draw_rect(Rect2(float(w / 6), float(h - 4), float(w * 2 / 3), 1.0), AMBER_DIM)
	elif st == TELL:
		var ph: int = (clock() + phase) % period
		var k: float = float(ph - (period - tell)) / float(maxi(1, tell))  # 0..1 over the tell
		var rows: int = 1 + int(k * 3.0)
		draw_rect(Rect2(float(w / 6), float(h - rows), float(w * 2 / 3), float(rows)), AMBER if k > 0.4 else AMBER_DIM)
		draw_rect(Rect2(float(w / 3), float(h - rows), float(w / 3), 1.0), AMBER_CORE)
		var plume: int = int(float(h) * 0.32 * k)
		for s: int in 3:
			var bx: int = w * (s + 1) / 4
			var head2: int = h - plume + ((tk + s * 17) % 6)
			for kk: int in mini(10, plume):
				var y2: int = head2 + kk
				if y2 < h:
					draw_rect(Rect2(float(bx + int(roundf(sin(float(y2 + tk) / 6.0) * 1.5))), float(y2), 1.0, 1.0), SHIMMER[s % 3])
	else:
		draw_rect(Rect2(float(w / 6), float(h - 1), float(w * 2 / 3), 1.0), AMBER_DIM)
		var mote: int = h - 4 - ((tk / 3 + 17) % 14)
		draw_rect(Rect2(float(w / 2 + int(roundf(sin(float(tk) / 9.0) * 2.0))), float(mote), 1.0, 1.0), ASH)
	if greybox:
		draw_rect(Rect2(0.0, float(h - 4), float(w), 4.0), Color("5f5465"))
	if rich and teach and not ridden_once:
		_draw_teach(w, h, tk)


## The show (a dark rag lifted up the column and drifting off) and the HOLD cap, only until he has ridden a vent once.
func _draw_teach(w: int, h: int, tk: int) -> void:
	var k: int = (tk * 2) % 240
	var cx: int = w / 2 - 6 + int(float(k) * 0.12)
	var cy: int = h - 10 - int(minf(float(k) * 0.9, float(h) - 30.0))
	var flap: int = (tk / 6) % 2
	# a rag: ragged rows (x offset, width), a dark outline row round it, lit top, two folds; it flaps by a pixel
	var rows: Array[Vector2i] = [Vector2i(3, 9), Vector2i(1, 13), Vector2i(0, 14), Vector2i(1, 13), Vector2i(2, 11), Vector2i(3, 9), Vector2i(5, 5), Vector2i(6, 3)]
	for i: int in rows.size():
		var o: int = rows[i].x + (flap if i % 2 == 0 else 0)
		var rw: int = rows[i].y
		draw_rect(Rect2(float(cx + o - 1), float(cy + i), float(rw + 2), 1.0), Color("1d1b29"))
	for i: int in rows.size():
		var o2: int = rows[i].x + (flap if i % 2 == 0 else 0)
		var rw2: int = rows[i].y
		var col: Color = Color("8a7a58") if i < 2 else (Color("6b5a44") if i < 5 else Color("4a3c30"))
		draw_rect(Rect2(float(cx + o2), float(cy + i), float(rw2), 1.0), col)
	draw_rect(Rect2(float(cx + 3), float(cy), 8.0, 1.0), ASH)
	draw_rect(Rect2(float(cx + 4), float(cy + 3), 1.0, 3.0), Color("4a3c30"))
	draw_rect(Rect2(float(cx + 8), float(cy + 2), 1.0, 3.0), Color("4a3c30"))
	if _near:
		var label: String = "HOLD " + InputPrompts.cap("SPACE")
		var tw: float = float(UiStyle.width(label))
		var x0: float = roundf(float(w) * 0.5 - tw * 0.5 - 4.0)
		var y0: float = float(h) * 0.5
		draw_rect(Rect2(x0, y0, tw + 8.0, 12.0), CAP_LIT)
		draw_rect(Rect2(x0 + 1.0, y0 + 1.0, tw + 6.0, 10.0), CAP_INK)
		UiStyle.text(self, Vector2(x0 + 4.0, y0 + 2.0), label, CAP_LIT)
