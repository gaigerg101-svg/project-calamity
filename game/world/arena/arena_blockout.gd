class_name ArenaBlockout
extends RefCounted
## Run 16 lane C: the grey BLOCKOUT plates of the arena layers (game/world/arena/arena_stack.gd) and of the Fall's depth timeline
## (game/world/arena/fall_timeline.gd). Placeholders for GG's paintings, never art: one flat grey per layer (further = lighter, the foreground
## darkest), simple rectangles, and ONE small line of text per plate that says what goes there and how big the PNG must be. Each stage (s0 100%,
## s1 66%, s2 33%, s3 won) breaks more of the shapes, so a stage change can be seen and tested before any painting exists. The words are the
## mock-ups' (docs/art_ref/finale_mockups in main: inspiration only, nothing is traced): bone, sky, light and weather lead; buildings are
## low-contrast silhouettes. Whole pixels, alpha 0 or 255.

const FILL: Dictionary[StringName, Color] = {
	&"far": Color("3a3a44"), &"mid_far": Color("30303a"), &"mid_near": Color("25252e"), &"fg": Color("0c0c11"), &"light": Color("17171e"),
}
const SKY_TOP: Color = Color("2c2c35")
const SKY_LOW: Color = Color("4d4d59")
const FOG: Color = Color("5b5b68")
const SPIRE: Color = Color("33333c")
const GOD: Color = Color("25252d")
const BONE: Color = Color("3c3c46")
const BONE_LO: Color = Color("2b2b33")
const BUILT: Color = Color("33333c")  ## buildings on the bone: at most two values from it
const INK: Color = Color("b4b4c0")
const INK_BACK: Color = Color("15151b")
const STAGE_NAME: Array[String] = ["s0", "s1", "s2", "s3"]
const CLOUD_GREY: Array[Color] = [Color("32323b"), Color("3d3d47"), Color("494954")]
const FONT_SIZE: int = 16  ## m5x7 at its native size: capitals 7 px tall
const SPIRES: Array[Vector3i] = [  ## the far spires in the shared sky: x (px from its left), height, shape (0 needle, 1 keep, 2 twins)
	Vector3i(30, 52, 0), Vector3i(92, 96, 1), Vector3i(214, 38, 0), Vector3i(258, 118, 2), Vector3i(392, 66, 1),
	Vector3i(524, 34, 0), Vector3i(560, 90, 0), Vector3i(690, 58, 2), Vector3i(772, 104, 1),
]
const GOD_X: int = 880  ## where the dead god's spine stands in the shared sky picture (px from its left; the horizon is 300 px from its top)
## What goes on each plate, per stage (docs/design/ARENA_BRIEF.md has the full brief). chamber = the Hall, ledge = the Cloister.
const WHAT: Dictionary = {
	&"chamber": {
		&"far": ["SHARED SKY s0 through the glass: night storm, sea of cloud (the dead god still hidden)", "SHARED SKY s0: the storm gathers", "SHARED SKY s0 through the burst rose window: the Cloister's storm", "SHARED SKY s0 through the breach: the Cloister's sky"],
		&"mid_far": ["back wall: rose window, lancets, pale rib buttresses", "rose window cracked, veins wake in the wall", "rose window burst, wall split", "the breach: the east wall open"],
		&"mid_near": ["nave columns, two balcony tiers, statues", "a balcony cracks", "balcony fallen to a ramp, a statue down", "broken columns, fallen balconies"],
		&"fg": ["chandelier chains (top), floor rubble (bottom)", "a chandelier swings, more rubble", "fallen chandeliers, paper, rubble", "rubble"],
		&"light": ["moon shafts from the upper right (added)", "the same shafts, one step dimmer", "a hard storm shaft through the rose window", "the breach's wedge of light"],
	},
	&"ledge": {
		&"far": ["SHARED SKY s0: storm, sea of cloud, far spires (the god hidden)", "SHARED SKY s1: the dead god stands on the lit horizon", "SHARED SKY s2: the storm torn open, the moon behind the god", "SHARED SKY s2: the rent closes to a slit"],
		&"mid_far": ["the tower's outer face (west), ribs as bridges, dim spires", "the same, rain", "cloud tears streaming past the ribs", "the same, wind up"],
		&"mid_near": ["walkway arches, statues, the bell tower", "an arch cracks", "arches down, the bell tower leaning", "broken arcade"],
		&"fg": ["balustrade stubs (bottom), banners (top)", "torn banners", "banners gone, rubble", "rubble"],
		&"light": ["flat storm light, 4 lantern pools", "the same", "the moon from the upper right", "the lanterns gutter out"],
	},
	&"fall": {
		&"far": ["SHARED SKY s0 (east part): storm cloud, the god hidden", "SHARED SKY s1: under the cloud deck, cold steel, the god", "SHARED SKY s3: the sun breaks under the horizon, the god", "SHARED SKY s3: full dawn, the lake's light"],
		&"light": ["rim light from the open east side (added)", "cold sky light from the east", "under-light from below and the east", "the low sun from the east"],
	},
}


static func what(phase: StringName, layer: StringName, stage: int) -> String:
	var rows: Array = (WHAT.get(phase, {}) as Dictionary).get(layer, []) as Array
	if rows.is_empty():
		return String(layer)
	return String(rows[clampi(stage, 0, rows.size() - 1)])


## One small line: the layer, the PNG's size, the stage, then what goes there. A far plate also says which crop of the shared sky it is.
static func label(phase: StringName, layer: StringName, stage: int, size: Vector2i, crop: Vector2i = Vector2i.ZERO) -> String:
	var at: String = " (crop at %d,%d of %dx%d)" % [crop.x, crop.y, ArenaStack.SHARED_SIZE.x, ArenaStack.SHARED_SIZE.y] if layer == &"far" else ""
	return "%s %dx%d%s %s: %s" % [String(layer), size.x, size.y, at, STAGE_NAME[clampi(stage, 0, 3)], what(phase, layer, stage)]


## A stable 0..1 number for shape `i` of a layer (which column breaks first).
static func _h(i: int, salt: int) -> float:
	return float(posmod(i * 73 + salt * 31 + 17, 97)) / 97.0


static func draw(ci: CanvasItem, phase: StringName, layer: StringName, stage: int, size: Vector2i, crop: Vector2i = Vector2i.ZERO, sky: Array[Color] = [], god: bool = false) -> void:
	var c: Color = FILL.get(layer, Color("30303a")) as Color
	match layer:
		&"far":
			shared_sky(ci, phase, stage, size, crop, sky, god)
		&"mid_far":
			if phase == &"chamber":
				_back_wall(ci, stage, size, c)
			else:
				_tower_and_ribs(ci, stage, size, c)
		&"mid_near":
			_columns(ci, stage, size, c, 256 if phase == &"chamber" else 232, 44 if phase == &"chamber" else 26, 2)
			_block(ci, stage, size, c, 0.42 if phase == &"chamber" else 0.7)
		&"fg":
			_fringe(ci, stage, size, c)
		&"light":
			_shafts(ci, stage, size, c)


## The plate's one label line. Drawn by the stack on top of every layer (a far plate's label is never hidden by a nearer plate), one row per layer
## near the top of the screen when the camera is on the floor (the plates' bottoms line up there); the foreground's sits on the bottom edge.
const LABEL_ROWS: Array[StringName] = [&"far", &"mid_far", &"mid_near", &"light"]


static func draw_label(ci: CanvasItem, phase: StringName, layer: StringName, stage: int, size: Vector2i, crop: Vector2i = Vector2i.ZERO) -> void:
	var row: int = LABEL_ROWS.find(layer)
	var y: int = size.y - 6 if row < 0 else size.y - 318 + row * 10
	_labels(ci, label(phase, layer, stage, size, crop), size, y)


## The one small label, repeated only far enough apart that about one is on screen, on a dark strip so it reads on any grey.
static func _labels(ci: CanvasItem, text: String, size: Vector2i, y: int) -> void:
	var font: Font = UiStyle.body()
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var step: int = maxi(roundi(w) + 200, 640)
	for x: int in range(12, maxi(size.x - 100, 13), step):
		ci.draw_rect(Rect2(x - 2, y - 8, roundf(w) + 4.0, 10), INK_BACK)
		ci.draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, INK)


# ------------------------------------------------------------------ the shared far sky
## ONE sky for the whole finale, drawn in the shared picture's own px (ArenaStack.SHARED_SIZE) and cropped: every phase's far plate shows its
## part of the same thing. Bands from the top colour to the horizon colour, a sea of cloud, dim far spires, the dead god on the horizon (the
## Cloister hides it until its 66% stage), the rent with the moon, the fall's sun. `sky` is the colour script's (top, horizon, fog); empty = greys.
static func shared_sky(ci: CanvasItem, phase: StringName, stage: int, size: Vector2i, crop: Vector2i, sky: Array[Color], show_god: bool = false) -> void:
	var top: Color = sky[0] if sky.size() >= 2 else SKY_TOP
	var low: Color = sky[1] if sky.size() >= 2 else SKY_LOW
	var fog: Color = sky[2] if sky.size() >= 3 else FOG
	var src: Vector2i = ArenaStack.SHARED_SIZE
	var o: Vector2 = -Vector2(crop)  # the shared picture's origin, in this plate's px
	var horizon: int = 300  # in the shared picture
	var bands: int = 3  # three flat values from the top colour to the horizon colour: a silhouette plate, not a gradient
	for b: int in bands:
		var y0: int = b * horizon / bands
		ci.draw_rect(Rect2(0.0, o.y + float(y0), float(size.x), float(horizon / bands + 1)), top.lerp(low, float(b) / float(bands - 1)))
	ci.draw_rect(Rect2(0.0, o.y + float(horizon), float(size.x), float(src.y - horizon) + 200.0), low)
	# far spires: dim, low contrast, west of the god
	var spire: Color = top.lerp(low, 0.35)
	var state: int = ArenaStack.sky_state(phase, stage)  # the sky's own picture: 0 the storm (the god hidden), 1 the god revealed, 2 torn open, 3 the dawn
	var spires: int = 0 if (phase == &"fall" and stage == 0) else 9  # the Fall's first stage is inside storm cloud: no far spires before the turn
	# Run 16 C s3 (critic B2: "one shape stamped five or six times"): three spire shapes, uneven gaps and heights (SPIRES: x, height, shape)
	for i: int in mini(spires, SPIRES.size()):
		var sx: float = o.x + float(SPIRES[i].x)
		var sh: float = float(SPIRES[i].y)
		var by: float = o.y + float(horizon)
		match SPIRES[i].z:
			0:  # a needle: a thin shaft, a stepped point
				ci.draw_rect(Rect2(sx, by - sh, 8.0, sh), spire)
				ci.draw_rect(Rect2(sx + 2.0, by - sh - 14.0, 4.0, 14.0), spire)
				ci.draw_rect(Rect2(sx + 3.0, by - sh - 24.0, 2.0, 10.0), spire)
			1:  # a keep: a wide foot, a shoulder, a short cap
				ci.draw_rect(Rect2(sx, by - floorf(sh * 0.55), 22.0, floorf(sh * 0.55)), spire)
				ci.draw_rect(Rect2(sx + 4.0, by - sh, 14.0, sh), spire)
				ci.draw_rect(Rect2(sx + 8.0, by - sh - 8.0, 6.0, 8.0), spire)
			_:  # twins: two shafts of unequal height and the bridge between them
				ci.draw_rect(Rect2(sx, by - sh, 7.0, sh), spire)
				ci.draw_rect(Rect2(sx + 19.0, by - floorf(sh * 0.72), 7.0, floorf(sh * 0.72)), spire)
				ci.draw_rect(Rect2(sx, by - floorf(sh * 0.5), 26.0, 5.0), spire)
				ci.draw_rect(Rect2(sx + 2.0, by - sh - 9.0, 3.0, 9.0), spire)
	# the dead god: a spine and ribs on the horizon, east. Black against the lit sky; the Cloister's s0 hides it in cloud
	if state >= 1 or (show_god and phase != &"chamber"):  # a lightning stroke shows it at any stage (never in the Hall's window)
		var god: Color = top.lerp(Color.BLACK, 0.25)  # darker than the sky by one clear step, never the darkest thing behind the fight
		var gx: float = o.x + float(GOD_X)
		ci.draw_rect(Rect2(gx, o.y + float(horizon) - 150.0, 26.0, 150.0), god)  # the spine
		ci.draw_rect(Rect2(gx - 16.0, o.y + float(horizon) - 176.0, 58.0, 30.0), god)  # the skull
		for r: int in 4:  # ribs, stepped
			ci.draw_rect(Rect2(gx - 70.0 + float(r) * 6.0, o.y + float(horizon) - 120.0 + float(r) * 26.0, 166.0 - float(r) * 12.0, 8.0), god)
			ci.draw_rect(Rect2(gx - 70.0 + float(r) * 6.0, o.y + float(horizon) - 120.0 + float(r) * 26.0, 8.0, 30.0), god)
			ci.draw_rect(Rect2(gx + 88.0 - float(r) * 6.0, o.y + float(horizon) - 120.0 + float(r) * 26.0, 8.0, 30.0), god)
	if state == 2:  # the rent and the moon behind the god (the Cloister's last stage closes the rent to a slit)
		var slit: bool = phase == &"ledge" and stage >= 3
		ci.draw_rect(Rect2(o.x + float(GOD_X) - 120.0, o.y + 90.0, 300.0, 14.0 if slit else 70.0), low.lerp(Color.WHITE, 0.2))
		if not slit:
			ci.draw_rect(Rect2(o.x + float(GOD_X) - 4.0, o.y + 100.0, 34.0, 34.0), low.lerp(Color.WHITE, 0.45))  # the moon, behind the god
	# the sea of cloud: stepped banks under the horizon line, in the fog colour
	for i: int in 12:
		var cx: float = float(i) * 96.0 - 20.0 + float(posmod(i * 29, 40))
		ci.draw_rect(Rect2(o.x + cx, o.y + float(horizon) + 14.0 + float(posmod(i * 17, 24)), 120.0, 12.0), fog)
		ci.draw_rect(Rect2(o.x + cx + 16.0, o.y + float(horizon) + 6.0 + float(posmod(i * 17, 24)), 70.0, 8.0), fog)
	ci.draw_rect(Rect2(0.0, o.y + float(horizon) + 50.0, float(size.x), float(src.y - horizon) + 150.0), fog.lerp(low, 0.5))


# ------------------------------------------------------------------ the Hall's back wall
## The Hall's far middle: the back wall as ONE opaque plate with openings cut in it (the rose window in the middle, lancets either side), so
## the shared sky shows through the glass. Each stage the openings grow; at the win the east part is open: the breach.
static func _back_wall(ci: CanvasItem, stage: int, size: Vector2i, c: Color) -> void:
	var n: int = maxi(size.x / 150, 3)
	var gap: int = size.x / n
	var top: int = roundi(float(size.y) * 0.14)
	var h: int = roundi(float(size.y) * 0.5)
	ci.draw_rect(Rect2(0, 0, size.x, top - 30), c)
	ci.draw_rect(Rect2(0, top + h + 30, size.x, size.y - top - h - 30), c)
	for i: int in n:
		var w: int = 44 + 14 * stage
		var x0: int = i * gap
		var hole: Rect2 = Rect2(x0 + (gap - w) / 2, top, w, h)
		if i == n / 2:  # the rose window: wide, and it bursts at s2
			var rw: int = 96 + (60 if stage >= 2 else 0)
			hole = Rect2(x0 + (gap - rw) / 2, top - 24, rw, 96 + (60 if stage >= 2 else 0))
		if stage >= 3 and i >= n - 2:
			hole = Rect2(x0, top - 30, gap, h + 60)  # the east wall is gone
		# the wall round the opening, as four rects
		ci.draw_rect(Rect2(x0, top - 30, gap, hole.position.y - float(top - 30)), c)
		ci.draw_rect(Rect2(x0, hole.end.y, gap, float(top + h + 30) - hole.end.y), c)
		ci.draw_rect(Rect2(x0, hole.position.y, hole.position.x - float(x0), hole.size.y), c)
		ci.draw_rect(Rect2(hole.end.x, hole.position.y, float(x0 + gap) - hole.end.x, hole.size.y), c)
		ci.draw_rect(Rect2(x0, top - 30, 6, h + 60), BONE)  # a pale rib buttress between the windows
		if stage >= 1 and stage < 3:  # a crack from the opening's corner
			for k: int in 6 + stage * 4:
				ci.draw_rect(Rect2(hole.end.x + float(k * 3), hole.position.y + float(k * 5 + posmod(k * 7, 3)), 2, 5), INK_BACK)


## The Cloister's far middle: the tower's outer face rising at the west end (with the breach in it), and ribs as bridges across the sky.
static func _tower_and_ribs(ci: CanvasItem, stage: int, size: Vector2i, c: Color) -> void:
	ci.draw_rect(Rect2(0, 0, 150, size.y), c)  # the tower's outer face
	ci.draw_rect(Rect2(150, 60, 24, size.y - 60), c)
	# the breach, seen from outside: the room's ONE rect (FinaleRoom.BREACH), where it sits on this plate when the camera is at the west end
	var hole: Rect2 = Rect2(FinaleRoom.BREACH.position - FinaleRoom.CLOISTER_VIEW.position, FinaleRoom.BREACH.size)
	ci.draw_rect(Rect2(hole.position.x, hole.position.y - float(588 - size.y), hole.size.x + 24.0, hole.size.y), INK_BACK)
	var i: int = 0
	for x: int in range(330, size.x, 250):
		var rise: int = 120 + posmod(i * 47, 80)
		ci.draw_rect(Rect2(x, size.y - rise - 150, 16, rise + 150), BONE_LO)  # a rib's upright
		if _h(i, 4) >= float(stage) * 0.2:
			ci.draw_rect(Rect2(x - 180, size.y - rise - 150, 196, 10), BONE_LO)  # the rib as a bridge
		ci.draw_rect(Rect2(x + 60, size.y - 190 - posmod(i * 31, 50), 12, 60 + posmod(i * 31, 50)), SPIRE)  # a dim spire
		i += 1


## A row of columns `step` px apart; `stage` breaks them (a broken one keeps its lower part and a fallen drum).
static func _columns(ci: CanvasItem, stage: int, size: Vector2i, c: Color, step: int, w: int, salt: int) -> void:
	var i: int = 0
	for x: int in range(step / 2, size.x, step):
		var broken: bool = _h(i, salt) < float(stage) * 0.3
		if stage >= 3 and x > size.x * 2 / 3:
			broken = true
		if broken:
			var keep: int = roundi(float(size.y) * (0.22 + 0.2 * _h(i, salt + 5)))
			ci.draw_rect(Rect2(x, size.y - keep, w, keep), c)
			ci.draw_rect(Rect2(x + 3, size.y - keep - 6, w - 9, 6), c)  # a ragged top
			ci.draw_rect(Rect2(x + w + 10, size.y - w - 60, w + 8, w), c)  # the fallen drum
		else:
			ci.draw_rect(Rect2(x, 0, w, size.y), c)
			ci.draw_rect(Rect2(x - 6, 26, w + 12, 10), c)  # capital
			ci.draw_rect(Rect2(x - 6, size.y - 80, w + 12, 12), c)  # base
			ci.draw_rect(Rect2(x - 40, 120, w + 80, 8), c)  # a balcony tier / an arch's springing
		i += 1


## The one big set piece in the near middle (the Hall's lectern and chair under the rose window; the Cloister's bell tower): a block that splits
## and sinks with the stages.
static func _block(ci: CanvasItem, stage: int, size: Vector2i, c: Color, at: float) -> void:
	var w: int = 150
	var h: int = roundi(float(size.y) * (0.5 - 0.1 * float(stage)))
	var x: int = roundi(float(size.x) * at)
	var base_y: int = size.y - 62
	if stage < 2:
		ci.draw_rect(Rect2(x, base_y - h, w, h), c)
		for p: int in 5:
			ci.draw_rect(Rect2(x + 12 + p * 28, base_y - h - 20 - posmod(p * 13, 24), 14, 20 + posmod(p * 13, 24)), c)
	else:
		ci.draw_rect(Rect2(x, base_y - h, w / 2 - 10, h), c)
		ci.draw_rect(Rect2(x + w / 2 + 14, base_y - h * 2 / 3, w / 2 - 14, h * 2 / 3), c)
	if stage >= 1:
		for k: int in 8:
			ci.draw_rect(Rect2(x + w / 2 - 4 + posmod(k * 5, 7), base_y - h + k * (h / 8), 3, h / 8), INK_BACK)  # the split


## The foreground: a fringe along the top (chains, banners) and heaps along the bottom (rubble). Nothing in between: it never covers the fight.
static func _fringe(ci: CanvasItem, stage: int, size: Vector2i, c: Color) -> void:
	var i: int = 0
	for x: int in range(60, size.x, 176):
		var drop: int = 24 + posmod(i * 37, 34)
		if _h(i, 9) >= float(stage) * 0.3:
			ci.draw_rect(Rect2(x, 0, 6, drop), c)
			ci.draw_rect(Rect2(x - 4, drop, 14, 8), c)
		i += 1
	i = 0
	for x: int in range(20, size.x, 208):
		var mh: int = 12 + posmod(i * 11, 10) + stage * 5
		var mw: int = 64 + stage * 16
		ci.draw_rect(Rect2(x, size.y - mh, mw, mh), c)
		ci.draw_rect(Rect2(x + 12, size.y - mh - 6, mw - 30, 6), c)
		i += 1


## The light plate: slanted shafts from the upper right as stepped bands (added over the play layer). Later stages widen one and add the gap's light.
static func _shafts(ci: CanvasItem, stage: int, size: Vector2i, c: Color) -> void:
	var n: int = maxi(size.x / 380, 2)
	for i: int in n:
		var x0: float = float(size.x) * (float(i) + 0.7) / float(n)
		var w: float = 40.0 + (36.0 * float(stage) if i == n - 1 else 0.0)
		for y: int in range(0, size.y - 60, 8):
			ci.draw_rect(Rect2(roundf(x0 - float(y) * 0.35), y, w + float(y) * 0.06, 8), c)
	if stage >= 2:
		for y: int in range(0, size.y - 60, 8):
			ci.draw_rect(Rect2(float(size.x) - 220.0 - float(y) * 0.5, y, 150.0 + float(y) * 0.2, 8), c)


# ------------------------------------------------------------------ the Fall's depth timeline (game/world/arena/fall_timeline.gd)
## One piece of the cliff strip: bone first (vertebra joints every 192 px, a rib), then the band's own marks, at most two values off the bone.
## A landmark is one big distinct shape; a filler variant differs in where its ledges and windows sit.
static func strip_piece(ci: CanvasItem, seg: Dictionary, r: Rect2, tint: Color) -> void:
	var band: int = int(seg["band"])
	var bone: Color = BONE * tint
	var lo: Color = BONE_LO * tint
	var built: Color = BUILT * tint
	ci.draw_rect(r, bone)
	for y: int in range(0, int(r.size.y), 192):  # the vertebrae
		ci.draw_rect(Rect2(r.position.x, r.position.y + float(y), r.size.x, 3.0), lo)
		ci.draw_rect(Rect2(r.end.x - 40.0, r.position.y + float(y) + 70.0, 40.0, 14.0), lo)  # a rib stub on the open side
	if seg["kind"] == &"landmark":
		var w: float = minf(r.size.x - 24.0, 240.0)
		ci.draw_rect(Rect2(r.end.x - w - 8.0, r.position.y + 60.0, w, r.size.y * 0.5), built)  # the landmark's mass
		ci.draw_rect(Rect2(r.end.x - w * 0.5, r.position.y + 30.0, 22.0, r.size.y * 0.6), lo)
		for k: int in band:  # as many marks as the band's number: each landmark looks different
			ci.draw_rect(Rect2(r.end.x - 20.0 - float(k) * 11.0, r.position.y + r.size.y * 0.62, 7.0, 26.0), lo)
		if r.size.x > 600.0:  # band 1, under the whole Cloister: arcade footings and rib buttresses along it
			for x: int in range(60, int(r.size.x) - 300, 232):
				ci.draw_rect(Rect2(r.position.x + float(x), r.position.y, 26.0, 150.0), built)
				ci.draw_rect(Rect2(r.position.x + float(x) + 100.0, r.position.y + 30.0, 12.0, 260.0), lo)
	else:
		var v: int = int(seg["variant"])
		for k: int in 3:
			var y: float = r.position.y + 30.0 + float(k) * 54.0 + float(v) * 14.0
			var w: float = 50.0 + float(posmod(k * 31 + v * 47 + band * 13, 70))
			ci.draw_rect(Rect2(r.end.x - w - float(v * 12), y, w, 10.0 + float(v) * 4.0), built)
			if band >= 2 and band <= 5:
				ci.draw_rect(Rect2(r.end.x - w + 6.0, y - 16.0 - float(band), 8.0, 16.0 + float(band)), built)


## A strip piece's tag: short enough to read in the 96 px of cliff the fall's camera shows ("B4 LANDMARK", "b4 filler b"), and for a landmark the
## long line to its left (seen under the Cloister and on the pan over the Edge).
static func strip_tag(ci: CanvasItem, seg: Dictionary, r: Rect2) -> void:
	var font: Font = UiStyle.body()
	var band: int = int(seg["band"])
	var is_mark: bool = seg["kind"] == &"landmark"
	var short: String = "B%d ONCE" % band if is_mark else "b%d fill %s" % [band, "abc"[int(seg["variant"])]]
	var sw: float = font.get_string_size(short, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var at: Vector2 = Vector2(r.end.x - sw - 4.0, r.position.y + 14.0)
	ci.draw_rect(Rect2(at.x - 2.0, at.y - 8.0, sw + 4.0, 10.0), INK_BACK)
	ci.draw_string(font, at, short, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, INK)
	if is_mark:
		var row: Dictionary = FallTimeline.BANDS[band - 1]
		var long: String = "band %d landmark %dx%d, enters once: %s" % [band, int(r.size.x), int(r.size.y), String(row["landmark"])]
		var lw: float = font.get_string_size(long, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var lat: Vector2 = Vector2(r.end.x - lw - 6.0 - (sw + 10.0), r.position.y + 14.0)
		ci.draw_rect(Rect2(lat.x - 2.0, lat.y - 8.0, lw + 4.0, 10.0), INK_BACK)
		ci.draw_string(font, lat, long, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, INK)


## One tile of a looping cloud layer (back 0 .. front 2): stepped bars, three variants.
static func cloud_tile(ci: CanvasItem, layer: int, variant: int, r: Rect2, drift: int) -> void:
	var c: Color = CLOUD_GREY[clampi(layer, 0, 2)]
	for k: int in 2 + layer:
		var w: float = 150.0 + float(posmod(k * 61 + variant * 97 + layer * 23, 160))
		var x: float = r.position.x + float(posmod(k * 311 + variant * 173 + layer * 59 + drift, int(r.size.x)))
		var y: float = r.position.y + 20.0 + float(posmod(k * 83 + variant * 41, int(r.size.y) - 60))
		ci.draw_rect(Rect2(x, y, w, 10.0 + float(layer) * 3.0), c)
		ci.draw_rect(Rect2(x + 18.0, y - 6.0, w - 60.0, 6.0), c)
		ci.draw_rect(Rect2(x + 30.0, y + 10.0 + float(layer) * 3.0, w - 80.0, 5.0), c)


## One tile of the foreground wisps (150% of the scroll): thin, sparse, never a bank.
static func wisp_tile(ci: CanvasItem, variant: int, r: Rect2) -> void:
	for k: int in 2:
		var x: float = r.position.x + float(posmod(k * 401 + variant * 233, int(r.size.x) - 200))
		var y: float = r.position.y + 40.0 + float(posmod(k * 157 + variant * 71, int(r.size.y) - 80))
		ci.draw_rect(Rect2(x, y, 120.0 + float(variant) * 30.0, 3.0), Color("5b5b68"))
		ci.draw_rect(Rect2(x + 30.0, y + 3.0, 60.0, 2.0), Color("5b5b68"))


## One tile of the receded cliff (after the turn): a far-left silhouette, two values only.
static func receded_tile(ci: CanvasItem, band: int, variant: int, r: Rect2) -> void:
	ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x - 30.0 - float(variant) * 12.0, r.size.y), GOD)
	ci.draw_rect(Rect2(r.position.x, r.position.y + 40.0 + float(variant) * 30.0, r.size.x - 8.0, 22.0), GOD)
	if band == 5:  # the slag slums: scaffold marks on the silhouette
		for k: int in 3:
			ci.draw_rect(Rect2(r.position.x + 20.0 + float(k) * 26.0, r.position.y + 90.0, 4.0, 60.0), BONE_LO)


## The sun: a stepped block disc (nothing round and smooth), ringed one value down.
static func sun(ci: CanvasItem, at: Vector2) -> void:
	# Run 16 C s3 (critic B2: "the sun is a grey disc"): the dawn's own colours from the colour script's last row (the disc dream_11, ringed
	# yard_09), and a low wide shape: a sun half up through mist, three stepped slabs, wider at the bottom, with two bars of light under it
	var disc: Color = ColourScript.named("dream_11")
	var ring: Color = ColourScript.named("yard_09")
	for row: Array in [[46.0, 10.0, 8.0], [36.0, 20.0, 0.0], [22.0, 30.0, -6.0]]:  # width, height, the slab's middle under the sun's middle
		ci.draw_rect(Rect2(at.x - float(row[0]) * 0.5 - 3.0, at.y + float(row[2]) - float(row[1]) * 0.5 - 3.0, float(row[0]) + 6.0, float(row[1]) + 6.0), ring)
	for row: Array in [[46.0, 10.0, 8.0], [36.0, 20.0, 0.0], [22.0, 30.0, -6.0]]:
		ci.draw_rect(Rect2(at.x - float(row[0]) * 0.5, at.y + float(row[2]) - float(row[1]) * 0.5, float(row[0]), float(row[1])), disc)
	ci.draw_rect(Rect2(at.x - 40.0, at.y + 20.0, 80.0, 3.0), ring)
	ci.draw_rect(Rect2(at.x - 26.0, at.y + 27.0, 52.0, 2.0), ring)
