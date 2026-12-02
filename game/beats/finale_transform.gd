class_name FinaleTransform
extends Node2D
## Run 18 lane B: THE TRANSFORMATION (docs/design/TRANSFORMATION.md), the Hall's end: he parries the Last Snatch, the rose window bursts
## INWARD (glass spins into the nave and falls), and the tall form convulses, its halo cracks, it folds in on itself and unfolds into the
## Hunger, which screams; then FinaleMarks' throw sends it head first out through the window/breach (its `t_crash` flight) and Run 16's C2
## tail carries the view through the hole into the Cloister. It replaces the old "blown through the wall" flight and the 33% window burst.
## Drawn, never faded: Desire's clip `p1_transform` (tools/r18b/desire_r18.py), the glass is whole pixels in the window's own colours.
## The beat (data/beats/finale_t1.json) says when: mark "shatter" -> begin(); its hook `fin_storm_in` is lane C's cue for the storm light.
## F2 FINALE > TRANSFORMATION (ON). OFF: Run 16's flight (the beat's waits stay; nothing is drawn).

const ROW: StringName = &"r18b_transform"
const CLIP: StringName = &"p1_transform"
const CRASH_CLIP: StringName = &"t_crash"
const SHARDS: int = 220
const BURST_AT: int = 26  ## the parry knocks it back toward the east end first; the window bursts as it arrives in front of it
const KNOCK_F: int = 30  ## ticks of that knock-back (eased out)
const KNOCK_GAP: float = 210.0  ## it stops this far west of the window: both in frame
const EMIT_F: int = 12  ## the burst throws its glass over this many ticks
const GRAVITY: float = 0.22
const REST_F: int = 120  ## a shard lies on the floor this long, then dithers out over FADE_F
const FADE_F: int = 16
## Run 19 B (the B2 critic: "confetti-coloured shards"): the rose window's OWN glass (art/kit/src/pl_rose128.png): its deep blues, its violet,
## its wine, a peach glint (index 4) and a lit blue pane (index 2)
const GLASS: Array[Color] = [Color("19057b"), Color("223c9e"), Color("3574f7"), Color("a86eed"), Color("fad6c1"), Color("6a1f3a")]
const BAYER4: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

var room: FinaleRoom = null
var t: int = -1  ## ticks since the window burst (-1: not begun)
var begun: bool = false
var window_at: Vector2 = Vector2.ZERO  ## the burst's centre, world px (tests)
var shards_landed: int = 0  ## tests
var _p: PackedVector2Array = PackedVector2Array()
var _v: PackedVector2Array = PackedVector2Array()
var _c: PackedInt32Array = PackedInt32Array()
var _born: PackedInt32Array = PackedInt32Array()
var _rest: PackedInt32Array = PackedInt32Array()  ## tick it landed (-1: flying)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Run 19 B (the B1 critic: "the window break is a thin white ring with a few shards: draw the shatter with mass"): every 7th piece is a
## HEAVY one: a broken pane in its lead came (8-18 px, 5 corners) or a lump of the tracery's stone, outlined in ink, tumbling (its corners
## turn a step every 3 ticks), falling faster and landing with weight. Whole pixels, opaque.
const HEAVY_EVERY: int = 4
const LEAD: Color = Color("1a1526")
const STONE_C: Array[Color] = [Color("4b4357"), Color("5f5465"), Color("75646f")]
var _shape: Dictionary = {}  ## piece index -> PackedVector2Array (the heavy ones)
var _from: Vector2 = Vector2.ZERO
var _to: Vector2 = Vector2.ZERO


static func register_f2() -> void:
	F2Tunables.add_toggle("FINALE", ROW, "TRANSFORMATION", "ON (Run 18): the Hall ends with the transformation: the rose window bursts inward, the tall form convulses, its halo cracks, it folds and unfolds into the Hunger, screams, and crashes out through the window. OFF: Run 16's flight into the wall", true)
	F2Tunables.add_toggle("FINALE", &"r18b_ride", "RIDE SHOT ON IT", "ON (Run 18, GG's 11_cutscene_ride.png): when the dive connects he stands ON its back (boots on its drawn top, the landing crouch), at 1x. OFF: placed above it (the beat's 2x is gone either way)", true)
	F2Tunables.add_toggle("FINALE", GRAB_ROW, "CLOISTER TO FALL: GRAB", "ON (Run 18, GG: no hooks in phase 2): at the Cloister's end its claw closes on him and it hauls him backward over the Edge. OFF: Run 16's hand on his line", true)


const GRAB_ROW: StringName = &"r18b_c3_grab"


## Run 20 C (GG live 13 Nov, R10: "the transformation from phase one to phase two should happen AFTER the window breaks and the character
## walks into the next arena"): the window still bursts in the Hall, but the tall form only reels; it goes out through the wall ahead of him,
## he walks out onto the Cloister's deck, and THEN it transforms there (transform_now, the beat's mark "transform_out").
## Run 21 lead (RETIRE_LIST R21-2): its F2 row (TRANSFORMS ON THE CLOISTER) and Run 18-19's order (transform in the Hall, crash out) are
## gone: GG 13 Nov "you did not listen ... should happen after the window breaks and the boss is outside".
var deferred: bool = false  ## the window has burst, the transformation waits for the deck (tests)
var transformed_at: Vector2 = Vector2.INF  ## where it transformed (tests)


## The beat's "transform_out" mark (the outside order): it transforms where it stands on the deck.
func transform_now() -> void:
	if not deferred or room == null or not is_instance_valid(room.desire):
		return
	deferred = false
	var d: DesireFinale = room.desire
	d.hold()
	d.visible = true
	d.facing = -1 if room.hero.global_position.x < d.global_position.x else 1
	d.visual.set_flipped(d.facing < 0)
	if d.visual.has_anim(CLIP):
		d.visual.play(CLIP)
	transformed_at = d.global_position


static func grab_on() -> bool:
	return F2Tunables.get_b(GRAB_ROW, true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func of(r: FinaleRoom) -> FinaleTransform:
	var n: FinaleTransform = r.get_node_or_null(^"FinaleTransform") as FinaleTransform
	if n == null:
		register_f2()
		n = FinaleTransform.new()
		n.name = "FinaleTransform"
		n.room = r
		n.z_index = -1  # over the Hall's plates and walls, under Desire's body and his
		r.add_child(n)
	return n


## The beat's "shatter" mark: its fight stops, it reels where it was parried and the clip runs; the window bursts inward.
func begin() -> void:
	if begun or not on() or room == null or not is_instance_valid(room.desire):
		return
	begun = true
	var d: DesireFinale = room.desire
	d.thrown_out()  # its brain, hurtbox and shots stop
	d.hold()  # nothing of its own moves it
	d.visible = true
	deferred = true  # Run 20 C (R10): it only reels here; it transforms on the deck
	d.visual.play(&"parried_reel" if d.visual.has_anim(&"parried_reel") else &"p1_stagger")  # its quick reel (p1_stagger held one drawing 40 ticks under the beat's freeze: the walk's hold log)
	var br: Rect2 = FinaleRoom.BREACH
	window_at = Vector2(br.position.x, br.position.y + 36.0)
	_rng.seed = 1802
	_from = d.global_position
	_to = Vector2(maxf(_from.x, window_at.x - KNOCK_GAP), clampf(_from.y, FinaleRoom.FLOOR_Y - 150.0, FinaleRoom.FLOOR_Y - 40.0))
	t = 0


## True while its clip is still playing (the throw waits for the scream to end on a skipped beat).
func playing() -> bool:
	return begun and is_instance_valid(room.desire) and (room.desire.visual.anim == CLIP or deferred)


func _physics_process(_delta: float) -> void:
	if t < 0:
		return
	t += 1
	if t <= KNOCK_F and is_instance_valid(room.desire):
		var u: float = float(t) / float(KNOCK_F)
		FinaleMarks.of(room)._place_her(_from.lerp(_to, 1.0 - (1.0 - u) * (1.0 - u)))
	if t >= BURST_AT and t < BURST_AT + EMIT_F:
		for i: int in SHARDS / EMIT_F + 1:
			_emit()
	for i: int in _p.size():
		if _rest[i] >= 0:
			continue
		_v[i] = Vector2(_v[i].x * 0.985, _v[i].y + GRAVITY * (1.6 if _shape.has(i) else 1.0))
		_p[i] += _v[i]
		if _p[i].y >= FinaleRoom.FLOOR_Y - 1.0:
			_p[i].y = FinaleRoom.FLOOR_Y - 1.0
			if absf(_v[i].x) > 2.0 and _v[i].y > 1.5:  # a fast piece skids on along the floor once before it lies still
				_v[i] = Vector2(_v[i].x * 0.5, -absf(_v[i].y) * 0.25)
				continue
			_rest[i] = t
			shards_landed += 1
	if t > BURST_AT + EMIT_F + 300:
		t = -1
		_p.clear()
	queue_redraw()


func _emit() -> void:
	if _p.size() >= SHARDS:
		return
	# inward: west into the nave and down; the window's height spread over its tracery
	_p.append(window_at + Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-30.0, 30.0)))
	_v.append(Vector2(-_rng.randf_range(1.5, 7.0), _rng.randf_range(-2.6, 0.8)))
	_c.append(_rng.randi_range(0, GLASS.size() - 1) if _p.size() % 2 != 0 else 2 + _rng.randi_range(0, 1) * 2)  # every other: a lit piece (steel, cream)
	_born.append(t)
	_rest.append(-1)
	var i: int = _p.size() - 1
	if i % HEAVY_EVERY == 0:
		var sz: float = _rng.randf_range(10.0, 22.0)
		var shape: PackedVector2Array = PackedVector2Array()
		var a0: float = _rng.randf_range(0.0, TAU)
		for k: int in 5:
			var a: float = a0 + TAU * float(k) / 5.0 + _rng.randf_range(-0.35, 0.35)
			shape.append(Vector2(cos(a), sin(a)) * sz * 0.5 * _rng.randf_range(0.5, 1.0))
		_shape[i] = shape
		_v[i] = Vector2(_v[i].x * 0.7, _v[i].y - 1.0)  # heavier: it leaves slower, then drops hard
		_p[i] += Vector2(0.0, _rng.randf_range(-24.0, 24.0))  # over the whole rose, not one ring


func _draw() -> void:
	for i: int in _p.size():
		var q: Vector2 = _p[i].round()
		var age: int = t - _born[i]
		if _rest[i] >= 0:
			var lying: int = t - _rest[i]
			if lying > REST_F + FADE_F:
				continue
			if lying > REST_F and BAYER4[(int(q.y) % 4) * 4 + (int(q.x) % 4)] < int(16.0 * float(lying - REST_F) / float(FADE_F)):
				continue  # it dithers out on the floor
			if _shape.has(i):
				_draw_heavy(i, q, _rest[i] - _born[i])  # it lies where it fell, in its last tumble
				continue
			draw_rect(Rect2(q, Vector2(4.0 if i % 6 == 0 else (2.0 if i % 3 == 0 else 1.0), 1.0)), GLASS[_c[i]])
			if i % 6 == 0 and (t / 6 + i) % 5 == 0:
				draw_rect(Rect2(q + Vector2(1, 0), Vector2.ONE), GLASS[4])  # a lying pane catches the light now and then
			continue
		if _shape.has(i):
			_draw_heavy(i, q, age)
			continue
		# a tumbling shard: its outline changes every few ticks (a flat pane, an edge, a corner), whole pixels, opaque
		var s: Vector2 = [Vector2(3, 1), Vector2(1, 3), Vector2(2, 2), Vector2(2, 1)][(age / 3 + i) % 4] as Vector2
		if i % 4 == 0:
			s += Vector2(1, 1)
		if i % 6 == 0:  # the big pieces: 4-5 px panes catching the storm light, tumbling
			s = [Vector2(5, 2), Vector2(3, 4), Vector2(2, 5), Vector2(4, 3)][(age / 3 + i) % 4] as Vector2
		draw_rect(Rect2(q, s.round()), GLASS[_c[i]])
		if s.x >= 2.0 and s.y >= 2.0:
			draw_rect(Rect2(q, Vector2.ONE), GLASS[4])  # the glint on its corner


## A heavy piece: its 5 corners turned a step (PI / 5) every 3 ticks of its flight; ink all round, its colour, one lit edge.
func _draw_heavy(i: int, q: Vector2, age: int) -> void:
	var shape: PackedVector2Array = _shape[i] as PackedVector2Array
	var ang: float = float((age / 3) % 10) * PI / 5.0 * (1.0 if i % 2 == 0 else -1.0)
	var low: float = 0.0
	var outer: PackedVector2Array = PackedVector2Array()
	var inner: PackedVector2Array = PackedVector2Array()
	for v: Vector2 in shape:
		var r: Vector2 = v.rotated(ang).round()
		low = maxf(low, r.y)
		inner.append(q + r)
	var drop: Vector2 = Vector2(0.0, low if _rest[i] >= 0 else 0.0)  # lying: its lowest corner on the floor, not sunk into it
	for k: int in inner.size():
		var p2: Vector2 = inner[k] - drop
		inner.set(k, p2)
		outer.append(p2 + (p2 - q).sign())
	var col: Color = STONE_C[i % STONE_C.size()] if (i / HEAVY_EVERY) % 3 == 0 else GLASS[_c[i]]
	draw_colored_polygon(outer, LEAD)
	draw_colored_polygon(inner, col)
	draw_line(inner[0], inner[1], GLASS[4] if col != STONE_C[i % STONE_C.size()] else col.lightened(0.3))
