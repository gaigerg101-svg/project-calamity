class_name UpgradeDemo
extends Control
## Run 13 lane E: the little loop in the Grimoire's info box that shows what an upgrade does: BEFORE (without it), then AFTER (with it), drawn at
## native size from flat rects on whole pixels (no art, no scaling). A figure is him, a red block a foe, a grey block a wall. data/grimoire_help.json says which
## loop each item plays: {"k": kind, "m": mode, "c": colour key} or {"k": "stat", "label": ..., "a": before 0-1, "b": after 0-1}.

const PHASE_F: int = 70  ## ticks of BEFORE, then of AFTER
const FLOOR: int = 62
const COLOURS: Dictionary = {"sword": Color("e0314a"), "magic": Color("8f80f0"), "bow": Color("3fbfa8"), "move": Color("d0c8ff")}
const ELEMENTS: Dictionary = {"fire": Color("ff8a3c"), "frost": Color("7fd8ff"), "storm": Color("b48cff"), "void": Color("a08cff"), "blood": Color("ff4060")}
const HERO: Color = Color("f8f2e0")
const HERO_COAT: Color = Color("5b5a8a")
const FOE: Color = Color("c04040")
const HIT: Color = Color("f8f2e0")
const WALL: Color = Color("4a4166")
const FLOOR_C: Color = Color("2e2742")
const PARRY: Color = Color("ffc934")  ## gold means parry: only the parry loops use it

var spec: Dictionary = {}
var _t: int = 0
var _strip: AnimatedSprite2D = null  ## Run 13 E: a recorded strip plays under this control; only the BEFORE / AFTER words are drawn, from its frame


## Run 13 E: words only, over a recorded strip (frames 0-15 = without the upgrade, 16-31 = with it).
func play_tag(strip: AnimatedSprite2D) -> void:
	spec = {"k": "tag"}
	_strip = strip
	visible = true
	queue_redraw()


func play(d: Dictionary) -> void:
	if d != spec:
		spec = d
		_t = 0
	visible = true
	queue_redraw()


func stop() -> void:
	spec = {}
	_strip = null
	visible = false


func _process(_delta: float) -> void:
	if visible and not spec.is_empty():
		_t = (_t + 1) % (PHASE_F * 2)
		queue_redraw()


func after() -> bool:
	if _strip != null and is_instance_valid(_strip):
		return _strip.frame >= 16
	return _t >= PHASE_F


func _draw() -> void:
	if spec.is_empty():
		return
	var t: int = _t % PHASE_F
	var on: bool = after()
	var kind: String = str(spec.get("k", ""))
	if kind == "tag":
		_draw_tag(on)
		return
	var m: String = str(spec.get("m", ""))
	var c: Color = COLOURS.get(str(spec.get("c", "move")), COLOURS["move"]) as Color
	if kind == "stat":
		_stat(on)
	else:
		_rect(0, FLOOR, 80, 1, FLOOR_C)
		match kind:
			"shot":
				_shot(m, t, on, c)
			"beam":
				_beam(m, t, on, c)
			"melee":
				_melee(m, t, on, c)
			"zone":
				_zone(m, t, on, c)
			"move":
				_move(m, t, on)
			"element":
				_element(m, t, on)
			"skill":
				_skill(m, t, on)
	_draw_tag(on)


## Run 13 E (critic b1: "previews say BEFORE with no visible AFTER"): both words always show; the one playing is lit, with a line under it.
## On an ink band, so the words read over a recorded strip too.
func _draw_tag(on: bool) -> void:
	var dim: Color = Color("5a5478")
	_rect(0, 0, 80, 13, UiStyle.INK)
	UiStyle.text(self, Vector2(2.0, 2.0), "BEFORE", dim if on else UiStyle.CREAM, false)
	UiStyle.text(self, Vector2(44.0, 2.0), "AFTER", TreeLook.GOOD if on else dim, false)
	_rect(44 if on else 2, 11, 28 if on else 34, 1, TreeLook.GOOD if on else UiStyle.CREAM)


# ------------------------------------------------------------------ primitives
func _rect(x: int, y: int, w: int, h: int, col: Color) -> void:
	draw_rect(Rect2(x, y, w, h), col)


func _hero(x: int, y: int = FLOOR) -> void:
	_rect(x - 2, y - 14, 4, 4, HERO)
	_rect(x - 2, y - 10, 4, 7, HERO_COAT)
	_rect(x - 2, y - 3, 1, 3, HERO)
	_rect(x + 1, y - 3, 1, 3, HERO)


func _foe(x: int, hit: bool = false, y: int = FLOOR) -> void:
	_rect(x - 4, y - 12, 8, 12, HIT if hit else FOE)
	if not hit:
		_rect(x - 2, y - 10, 1, 2, HIT)
		_rect(x + 1, y - 10, 1, 2, HIT)


func _dot(p: Vector2, col: Color, s: int = 2) -> void:
	_rect(roundi(p.x), roundi(p.y), s, s, col)


func _k(t: int, a: int, b: int) -> float:
	return clampf(float(t - a) / float(maxi(1, b - a)), 0.0, 1.0)


func _at(a: Vector2, b: Vector2, k: float) -> Vector2:
	return a.lerp(b, k).round()


func _flying(t: int, a: int, b: int) -> bool:
	return t >= a and t < b


func _pips(x: int, y: int, lit: bool, col: Color) -> void:
	_rect(x, y, 5, 5, col if lit else FLOOR_C)


func _bar(x: int, y: int, w: int, fill: float, col: Color) -> void:
	_rect(x, y, w, 4, FLOOR_C)
	_rect(x, y, roundi(float(w) * clampf(fill, 0.0, 1.0)), 4, col)


func _ring(cx: int, cy: int, r: int, col: Color) -> void:
	for i: int in 24:
		var a: float = TAU * float(i) / 24.0
		_rect(cx + roundi(cos(a) * float(r)), cy + roundi(sin(a) * float(r)), 1, 1, col)


func _zig(x: int, y0: int, y1: int, col: Color, t: int) -> void:
	var y: int = y0
	var off: int = 0
	while y < y1:
		_rect(x + off, y, 1, 4, col)
		off = (2 if off <= 0 else -2) if (y + t / 3) % 8 < 4 else off
		y += 3


# ------------------------------------------------------------------ the loops
func _stat(on: bool) -> void:
	var v: float = float(spec.get("b" if on else "a", 0.5))
	UiStyle.text(self, Vector2(2.0, 24.0), str(spec.get("label", "")), UiStyle.CREAM, false)
	_bar(2, 36, 74, v, TreeLook.GOOD if on else Color("9a94b8"))


func _shot(m: String, t: int, on: bool, c: Color) -> void:
	var from: Vector2 = Vector2(14.0, 52.0)
	_hero(10)
	match m:
		"pierce":
			var reach: float = 62.0 if on else 40.0
			var end: int = 34 if on else 22
			_foe(40, t >= 22 and t < 28)
			_foe(62, on and t >= 34 and t < 40)
			if _flying(t, 8, end):
				_dot(_at(from, Vector2(reach, 52.0), _k(t, 8, end)), c)
		"ricochet":
			_rect(72, 16, 8, FLOOR - 16, WALL)
			_foe(40, on and t >= 40 and t < 46)
			var top: Vector2 = Vector2(70.0, 28.0)
			if _flying(t, 8, 24):
				_dot(_at(from, top, _k(t, 8, 24)), c)
			if on and _flying(t, 24, 40):
				_dot(_at(top, Vector2(42.0, 52.0), _k(t, 24, 40)), c)
		"split":
			_foe(44, t >= 22 and t < 28)
			if _flying(t, 8, 22):
				_dot(_at(from, Vector2(40.0, 52.0), _k(t, 8, 22)), c, 3)
			if on and _flying(t, 22, 44):
				for dy: float in [-22.0, 0.0, 22.0]:
					_dot(_at(Vector2(46.0, 52.0), Vector2(78.0, 52.0 + dy), _k(t, 22, 44)), c)
		"triple":
			_foe(62, t >= 28 and t < 34)
			if _flying(t, 8, 28):
				_dot(_at(from, Vector2(58.0, 52.0), _k(t, 8, 28)), c)
				if on:
					_dot(_at(from, Vector2(58.0, 36.0), _k(t, 8, 28)), c)
					_dot(_at(from, Vector2(58.0, 60.0), _k(t, 8, 28)), c)
		"chain":
			_foe(40, t >= 22 and t < 28)
			_foe(64, on and t >= 32 and t < 38)
			if _flying(t, 8, 22):
				_dot(_at(from, Vector2(36.0, 52.0), _k(t, 8, 22)), c)
			if on and t >= 26 and t < 34:
				_zig(52, 44, FLOOR - 4, c, t)
				_rect(42, 48, 20, 1, c)
		"seek":
			var fy: int = 30
			_foe(60, t >= 30 and t < 36 and on, fy + 12)
			if _flying(t, 8, 30):
				var straight: Vector2 = _at(from, Vector2(70.0, 52.0), _k(t, 8, 30))
				var bent: Vector2 = _at(from, Vector2(58.0, float(fy + 6)), _k(t, 8, 30))
				_dot(Vector2(straight.x, lerpf(straight.y, bent.y, _k(t, 12, 30))) if on else straight, c)
		"draw":
			var ready: int = 18 if on else 30
			_foe(62, t >= ready + 16 and t < ready + 22)
			_bar(4, 42, 16, _k(t, 0, ready), c)
			if _flying(t, ready, ready + 16):
				_dot(_at(from, Vector2(58.0, 52.0), _k(t, ready, ready + 16)), c)
		_:
			_foe(62, t >= 26 and t < 32)
			if _flying(t, 8, 26):
				_dot(_at(from, Vector2(58.0, 52.0), _k(t, 8, 26)), c)


func _beam(m: String, t: int, on: bool, c: Color) -> void:
	_hero(10)
	var last: int = 46 if on and m == "linger" else 24
	_foe(56, t >= 10 and t < last and t % 4 < 2)
	if _flying(t, 10, last):
		_rect(14, 51, 66, 2, c)
	if not on:
		return
	match m:
		"shock":
			if t >= 14 and t < 44:
				_zig(56, 46, FLOOR, Color("b48cff"), t)
				_zig(52, 48, FLOOR, Color("b48cff"), t + 5)
		"mark":
			if t >= 24:
				_ring(56, 44, 8, c)
			if _flying(t, 34, 48):
				_dot(_at(Vector2(14.0, 50.0), Vector2(52.0, 50.0), _k(t, 34, 48)), c)
			if t >= 48:
				UiStyle.text(self, Vector2(44.0, 24.0), "X2", UiStyle.GOLD_HI, false)


func _melee(m: String, t: int, on: bool, c: Color) -> void:
	match m:
		"reset":
			var x: int = roundi(lerpf(8.0, 66.0, _k(t, 10, 22)))
			_foe(38, t >= 16 and t < 24)
			_hero(x)
			_pips(4, 18, t < 10 or (on and t >= 18), c)
			if on and t >= 30:
				var x2: int = roundi(lerpf(66.0, 12.0, _k(t, 30, 42)))
				_hero(x2)
		"pull":
			var k: float = _k(t, 14, 30) if on else 0.0
			_foe(roundi(lerpf(10.0, 30.0, k)), t >= 14 and t < 20)
			_foe(roundi(lerpf(70.0, 50.0, k)), t >= 14 and t < 20)
			_hero(40)
			if _flying(t, 10, 22):
				_ring(40, 52, 12, c)
		"wave":
			_hero(10)
			_foe(66, on and t >= 36 and t < 42)
			if _flying(t, 10, 18):
				_rect(16, 42, 3, 20, c)
			if on and _flying(t, 16, 36):
				_rect(roundi(lerpf(18.0, 62.0, _k(t, 16, 36))), 56, 4, 6, c)
		"heal":
			_hero(14)
			_foe(40, t >= 14 and t < 20)
			if _flying(t, 10, 20):
				_rect(18, 52, 18, 2, c)
			_bar(4, 18, 40, (0.5 + 0.2 * _k(t, 20, 30)) if on else 0.5, Color("6fd86f"))
		"echo":
			_hero(26)
			_foe(40, (t >= 14 and t < 20) or (on and t >= 30 and t < 40))
			if _flying(t, 10, 18):
				_rect(30, 46, 8, 2, c)
			if on and _flying(t, 28, 42):
				_rect(34, 44, 12, 2, c)
				_rect(36, 52, 8, 2, c)
		"bleed":
			_hero(26)
			_foe(40, t % 14 < 3 and t < 30)
			if on and t >= 30:
				for i: int in 4:
					_rect(35 + i * 3, 48 + (t + i * 5) % 14, 2, 3, ELEMENTS["blood"] as Color)
		_:
			_hero(26)
			_foe(40, t >= 14 and t < 20)
			if _flying(t, 10, 18):
				_rect(30, 46, 8, 2, c)


func _zone(m: String, t: int, on: bool, c: Color) -> void:
	_hero(10)
	match m:
		"pillar":
			_foe(52, (t >= 12 and t < 18) or (on and t >= 40 and t < 46))
			if _flying(t, 10, 26):
				_rect(50, 16, 5, FLOOR - 16, c)
			if on and _flying(t, 38, 54):
				_rect(50, 16, 5, FLOOR - 16, c)
		"stars":
			var fx: int = roundi(lerpf(30.0, 68.0, _k(t, 0, 50)))
			_foe(fx, t % 12 < 3 and on)
			var cx: int = fx if on else 30
			for i: int in 3:
				var y: int = 16 + (t * 2 + i * 15) % (FLOOR - 16)
				_rect(cx - 6 + i * 6, y, 2, 2, c)
		"void":
			var x: int = roundi(lerpf(18.0, 56.0, _k(t, 6, 40)))
			_foe(62)
			if t < 40:
				_ring(x, 50, 5, c)
			if on and _flying(t, 40, 54):
				_ring(56, 50, 4 + (t - 40), c)


func _move(m: String, t: int, on: bool) -> void:
	var c: Color = COLOURS["move"] as Color
	match m:
		"dash1", "dash2":
			var first: float = lerpf(6.0, 34.0, _k(t, 10, 20))
			var x: float = first + (lerpf(0.0, 30.0, _k(t, 26, 36)) if on and m == "dash2" else 0.0)
			_hero(roundi(x))
			if _flying(t, 10, 20):
				_rect(roundi(x) - 14, 52, 12, 1, c)
		"flow":
			_foe(44, t >= 16 and t < 22)
			_hero(32)
			if _flying(t, 12, 20):
				_rect(36, 50, 8, 2, c)
			_pips(4, 18, on and t >= 18, c)
		"echo":
			_foe(32, on and t >= 36 and t < 42)
			var after_warp: bool = t >= 14
			_hero(62 if after_warp else 10)
			if on and after_warp and t < 44:
				_ring(10, 50, 6, c)
				_rect(11, 50, 19, 1, c)
		"calm":
			_hero(20)
			_foe(50)
			_bar(4, 18, 40, (0.3 + 0.4 * _k(t, 24, 34)) if on else 0.3, Color("8f80f0"))
			if _flying(t, 20, 30):
				_ring(30, 50, 6, PARRY)
		"cut":
			var x2: int = roundi(lerpf(8.0, 66.0, _k(t, 10, 24)))
			_foe(38, on and t >= 16 and t < 34)
			_hero(x2)
			if on and t >= 16 and t < 40:
				_rect(30, 46, 16, 2, c)
		"reel":
			_hero(10)
			var fx: int = roundi(lerpf(66.0, 22.0, _k(t, 20, 36))) if on else 66
			_foe(fx, false, 42)
			if _flying(t, 6, 20):
				_rect(14, 36, roundi(lerpf(0.0, 50.0, _k(t, 6, 20))), 1, c)
			elif on and t < 36:
				_rect(14, 36, maxi(0, fx - 18), 1, c)
		"jump2":
			var h1: float = sin(_k(t, 4, 30) * PI) * 22.0
			var h2: float = sin(_k(t, 20, 54) * PI) * 22.0 if on else 0.0
			_hero(20 + t / 2, FLOOR - roundi(maxf(h1, h1 * 0.5 + h2)))
		"grapple":
			_rect(50, 14, 22, 4, WALL)
			var k: float = _k(t, 14, 28)
			var p: Vector2 = _at(Vector2(12.0, float(FLOOR)), Vector2(56.0, 40.0), k)
			if on and t >= 28:
				p = _at(Vector2(56.0, 40.0), Vector2(78.0, 24.0), _k(t, 28, 42))
			_hero(roundi(p.x), roundi(p.y))
			if t >= 6 and (not on or t < 28):
				_rect(roundi(p.x), 18, 1, maxi(1, roundi(p.y) - 32), c)
		"glide":
			var y: float = lerpf(20.0, float(FLOOR), _k(t, 0, 60 if on else 24))
			_hero(20 + (t / 2 if on else t / 6), roundi(y))
		"ram":
			_rect(50, FLOOR - 24, 8, 24, WALL if not (on and t >= 20) else FLOOR_C)
			var stop_x: float = 76.0 if on else 44.0
			_hero(roundi(lerpf(8.0, stop_x, _k(t, 8, 30 if on else 20))))
		"blink":
			_foe(40)
			_hero(62 if t >= 20 and on else (10 if t < 20 or on else 30))
			if t >= 16 and t < 24 and on:
				_ring(10, 50, 5, c)
				_ring(62, 50, 5, c)
		"hookdash":
			_ring(62, 30, 4, c)
			var q: Vector2 = _at(Vector2(10.0, float(FLOOR)), Vector2(58.0, 44.0), _k(t, 10, 24)) if on else Vector2(roundi(lerpf(10.0, 36.0, _k(t, 10, 22))), FLOOR)
			_hero(roundi(q.x), roundi(q.y))
		"run":
			var speed: float = 1.8 if on else 0.8
			var rx: int = 4 + roundi(float(t) * speed) % 72
			_hero(rx)
			if on:
				_rect(rx - 16, 52, 12, 1, ELEMENTS["fire"] as Color)
				_rect(rx - 12, 57, 8, 1, ELEMENTS["fire"] as Color)
		"fly":
			var fy: float = lerpf(float(FLOOR), 20.0, _k(t, 6, 34)) if on else float(FLOOR) - sin(_k(t, 6, 30) * PI) * 16.0
			_hero(20 + t / 2, roundi(fy))
			if on and t >= 6 and t < 34:
				_rect(14 + t / 2, roundi(fy) - 10, 4, 1, c)
				_rect(24 + t / 2, roundi(fy) - 10, 4, 1, c)
		"clap":
			_hero(38)
			_foe(16, on and t >= 22 and t < 30)
			_foe(60, on and t >= 22 and t < 30)
			if _flying(t, 18, 26):
				_ring(38, 50, 7, PARRY)
			if on and _flying(t, 20, 34):
				_ring(38, 50, 8 + (t - 20) * 2, Color("b48cff"))
		"galedash":  # Run 15 D, Gale Boots: jump, dash, hit, and the hit gives the dash back for a second one
			var gy: int = FLOOR - roundi(sin(_k(t, 0, 56) * PI) * 26.0)
			var gx: float = lerpf(6.0, 30.0, _k(t, 8, 18)) + (lerpf(0.0, 34.0, _k(t, 30, 40)) if on else 0.0)
			_foe(44, t >= 22 and t < 28)
			_hero(roundi(gx), gy)
			if _flying(t, 8, 18) or (on and _flying(t, 30, 40)):
				_rect(roundi(gx) - 14, gy - 6, 12, 1, c)
			if on and t >= 22 and t < 30:
				_ring(roundi(gx) - 4, gy - 2, 3, c)
		"slam":  # Run 15 D, Anchor Greaves: up, a hitch, straight down, the shockwave both ways, bounce
			var sy: float = float(FLOOR) - sin(_k(t, 0, 16) * PI * 0.5) * 30.0
			if t >= 16 and t < 20:
				sy = float(FLOOR) - 30.0
			elif t >= 20:
				sy = lerpf(float(FLOOR) - 30.0, float(FLOOR), _k(t, 20, 26))
				if on and t >= 26:
					sy = float(FLOOR) - sin(_k(t, 26, 50) * PI) * 22.0
			_foe(16, on and t >= 26 and t < 32)
			_foe(60, on and t >= 26 and t < 32)
			_hero(38, roundi(sy))
			if on and t >= 26 and t < 34:
				var w: int = 4 + (t - 26) * 3
				_rect(38 - w, FLOOR - 1, w * 2, 1, c)
		"airwalk":  # Run 15 D, Veilwalkers: off the ledge, still running on air, jump at the end; a dash goes through the foe
			_rect(0, FLOOR, 30, 2, WALL)
			var ax: int = 4 + t
			var ay: float = float(FLOOR)
			if ax > 30:
				ay = float(FLOOR) + (0.0 if on and ax < 52 else minf(30.0, float(ax - (52 if on else 30)) * 1.5))
			_hero(mini(ax, 76), roundi(ay))
			if on and ax > 30 and ax < 52 and t % 6 < 2:
				_rect(ax - 2, FLOOR + 1, 4, 1, c)
		"wall":
			_rect(62, 14, 10, FLOOR - 14, WALL)
			var fall_end: int = 60 if on else 18
			_hero(58, roundi(lerpf(24.0, float(FLOOR), _k(t, 0, fall_end))))


func _element(m: String, t: int, on: bool) -> void:
	var c: Color = ELEMENTS.get(m, Color.WHITE) as Color
	_hero(12)
	var x: int = 50
	match m:
		"void":
			var pull: float = _k(t, 10, 40) if on else 0.0
			_foe(roundi(lerpf(66.0, 40.0, pull)))
			if on:
				for i: int in 5:
					var a: float = float(t) * 0.2 + float(i) * TAU / 5.0
					var r: float = 14.0 - float(t % 14)
					_rect(40 + roundi(cos(a) * r), 50 + roundi(sin(a) * r), 2, 2, c)
			return
		"frost":
			_foe(x, on and t < 6)
			if on and t >= 8:
				_rect(x - 6, FLOOR - 14, 12, 14, c)
				_foe(x)
				_rect(x - 4, FLOOR - 12, 8, 4, c)
		"storm":
			_foe(x, on and t % 12 < 3)
			if on:
				_zig(x, 18, FLOOR, c, t)
		"fire":
			_foe(x)
			if on:
				for i: int in 4:
					_rect(x - 6 + i * 4, FLOOR - 4 - (t * 2 + i * 7) % 18, 2, 3, c)
		"blood":
			_foe(x)
			if on:
				for i: int in 4:
					_rect(x - 6 + i * 4, FLOOR - 18 + (t + i * 6) % 18, 2, 3, c)
	if not on and t >= 8 and t < 20:
		_rect(18, 51, 28, 1, COLOURS["move"] as Color)


func _skill(m: String, t: int, on: bool) -> void:
	match m:
		"sword":
			var c: Color = COLOURS["sword"] as Color
			var y: float = float(FLOOR) - sin(_k(t, 8, 44) * PI) * 34.0
			if on:
				y = lerpf(20.0, float(FLOOR), _k(t, 8, 22))
			_hero(36, roundi(y))
			_foe(56, t >= 14 and t < 22)
			if on and t >= 22 and t < 34:
				_rect(26, FLOOR - 8, 22, 8, c)
		"magic":
			var c2: Color = COLOURS["magic"] as Color
			var x: int = roundi(lerpf(22.0, 58.0, _k(t, 6, 56)))
			_hero(10)
			_foe(maxi(x, 44) if on else 62, false)
			if on:
				_ring(x, 48, 8 - t % 4, c2)
				_ring(x, 48, 12 - t % 4, c2)
			else:
				_ring(x, 48, 6, c2)
		"bow":
			var c3: Color = COLOURS["bow"] as Color
			_hero(10)
			_foe(56, t >= 28 and t % 6 < 2)
			if _flying(t, 6, 18):
				_dot(_at(Vector2(14.0, 46.0), Vector2(14.0, 12.0), _k(t, 6, 18)), c3)
			if t >= 22:
				for i: int in (5 if on else 2):
					_rect(44 + i * 6, 14 + (t * 3 + i * 9) % (FLOOR - 14), 1, 3, c3)
