class_name MenuWidgets
extends RefCounted
## Run 03 B1: the pieces both menus (the Esc pause menu and the F2 test menu) share: where the < slider > controls sit in a
## row, what a mouse position over a row means, the value a slider drag gives and the drawn mouse cursor. Pure functions, no state.
## Everything is whole pixels; the pixel font is used at its native size by the callers.

const INK: Color = Color("0b0912")
const CREAM: Color = Color("f8f2e0")

const ARROW_W: float = 14.0
## Zones inside a row (offsets from the row's right edge): [<] [slider track] [>] [value text].
const LEFT_X: float = 318.0
const TRACK_X: float = 300.0
const TRACK_W: float = 154.0
const RIGHT_X: float = 142.0
## The pixel arrow cursor, one entry per row: [x offset, width]. 13 rows tall.
const CURSOR: Array[Array] = [[0, 1], [0, 2], [0, 3], [0, 4], [0, 5], [0, 6], [0, 7], [0, 8], [0, 9], [0, 5], [2, 3], [2, 3], [3, 2]]


static func left_rect(rr: Rect2) -> Rect2:
	return Rect2(rr.end.x - LEFT_X, rr.position.y, ARROW_W, rr.size.y)


static func track_rect(rr: Rect2) -> Rect2:
	return Rect2(rr.end.x - TRACK_X, rr.position.y + floorf((rr.size.y - 6.0) * 0.5), TRACK_W, 6.0)  # centred: 16 px rows give 5, 18 px rows 6


static func right_rect(rr: Rect2) -> Rect2:
	return Rect2(rr.end.x - RIGHT_X, rr.position.y, ARROW_W, rr.size.y)


## What a position over a row means: &"left" / &"right" (the arrows), &"track" (the slider, a few px of slack above and below),
## else &"body". Only number and choice rows have arrows; only number rows have a track.
static func zone(rr: Rect2, kind: StringName, pos: Vector2) -> StringName:
	if kind != &"number" and kind != &"choice":
		return &"body"
	if left_rect(rr).has_point(pos):
		return &"left"
	if right_rect(rr).has_point(pos):
		return &"right"
	if kind == &"number" and Rect2(track_rect(rr).position.x, rr.position.y, TRACK_W, rr.size.y).has_point(pos):
		return &"track"
	return &"body"


## 0..1 along the track for a mouse x (clamped).
static func ratio_at(rr: Rect2, x: float) -> float:
	var t: Rect2 = track_rect(rr)
	return clampf((x - t.position.x) / t.size.x, 0.0, 1.0)


## The value a slider position gives: lo..hi snapped to step (the end stops are always reachable).
static func slider_value(lo: float, hi: float, step: float, ratio: float) -> float:
	var v: float = lo + (hi - lo) * clampf(ratio, 0.0, 1.0)
	if step > 0.0:
		v = snappedf(v, step)
	return clampf(v, lo, hi)


## The filled part of a track for a value.
static func ratio_of(lo: float, hi: float, v: float) -> float:
	return 0.0 if hi <= lo else clampf((v - lo) / (hi - lo), 0.0, 1.0)


## Draws the < slider > of a number row (or the < > of a choice row) in the row; `ratio` < 0 draws no track.
static func draw_controls(ci: CanvasItem, font: Font, rr: Rect2, ratio: float, size: int, on: Color, off: Color, hot: Color) -> void:
	var l: Rect2 = left_rect(rr)
	var r: Rect2 = right_rect(rr)
	var base_y: float = rr.position.y + floorf((rr.size.y - 16.0) * 0.5) + 12.0
	ci.draw_string(font, Vector2(l.position.x + 3.0, base_y), "<", HORIZONTAL_ALIGNMENT_LEFT, -1, size, hot)
	ci.draw_string(font, Vector2(r.position.x + 3.0, base_y), ">", HORIZONTAL_ALIGNMENT_LEFT, -1, size, hot)
	if ratio < 0.0:
		return
	var t: Rect2 = track_rect(rr)
	ci.draw_rect(t, off)
	var fill: float = floorf(t.size.x * ratio)
	if fill > 0.0:
		ci.draw_rect(Rect2(t.position.x, t.position.y, fill, t.size.y), on)
	ci.draw_rect(Rect2(t.position.x + fill - 1.0, t.position.y - 2.0, 3.0, t.size.y + 4.0), hot)  # the knob


## A pixel arrow cursor with a 1 px outline, drawn at a whole-pixel position (tape captures have no OS cursor).
static func draw_cursor(ci: CanvasItem, pos: Vector2) -> void:
	var p: Vector2 = Vector2(floorf(pos.x), floorf(pos.y))
	for o: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
		for y: int in CURSOR.size():
			var c: Array = CURSOR[y]
			ci.draw_rect(Rect2(p.x + float(c[0]) + o.x, p.y + float(y) + o.y, float(c[1]), 1.0), INK)
	for y: int in CURSOR.size():
		var c2: Array = CURSOR[y]
		ci.draw_rect(Rect2(p.x + float(c2[0]), p.y + float(y), float(c2[1]), 1.0), CREAM)
