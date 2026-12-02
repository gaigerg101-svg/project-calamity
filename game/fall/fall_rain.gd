class_name FallRain
extends RefCounted
## Run 16 lane D (GG: "the rain is uniform vertical lines"): the rain of the opening fall and the finale (FallSky owns one and draws it on its
## Weather child). The old rain was 170 one-pixel lines of one length, one colour, one speed, straight down.
##   * THREE DEPTH LAYERS: far (many, short, dim, slow), mid, near (few, long, pale, fast). A far drop is behind a near one in speed and in tone.
##   * every drop has its own length and its own speed inside its layer (seeded: a tape sees the same rain);
##   * a WIND SLANT: the streaks lean (F2 FALL > RAIN SLANT, plus the Gale's tilt), drawn as stepped pixel lines, never a rotated sprite;
##   * in a fall the streaks BEND WITH HIS FALL: they stream the way the air passes him. He drifts right: they lean left; he dives: they get
##     longer. The leading end of a streak follows him at once, its tail a little later, so a change of direction shows as a bend in every streak;
##   * on the ground (the Cloister, the walk) a drop that reaches a floor ends there in a SPLASH (three small stepped frames), instead of
##     falling through it. The floors are found by a few ray casts a tick (a strip of the screen at a time).
## Whole pixels, opaque colours from the dull end of the palette (the brightest colours are for him, enemies, attacks and pickups).
## F2 FALL > RAIN LAYERS (ON; OFF: the old rain), RAIN SLANT, RAIN SPLASHES.

const ROW: StringName = &"r16d_rain_layers"
const SLANT_ROW: StringName = &"r16d_rain_slant"
const SPLASH_ROW: StringName = &"r16d_rain_splash"
## per layer: count, length min, length max, speed share min, speed share max, colour
const LAYERS: Array[Dictionary] = [
	# pass 2: the far and mid tones were the Cloister's own sky colours (5a5078, 766c98) and vanished on it: one layer was left. The far layer
	# is darker than that sky and lighter than the night; the mid one stands off both.
	# pass 3: under the Cloister's dusk grade the pale near tone (b5b4d0) came out peach, close to gold. The three tones are one step down
	# each; the old rain's own colour (766c98) is the middle one, and it stays a cool lavender there.
	# pass 4: 8f8ab0 still came out straw under that grade (it warms everything lighter than the old rain). The old rain's own colour is the
	# NEAR tone now and the other two step down from it: all three stay a cool lavender on the Cloister. Depth is length, speed and tone.
	{"n": 120, "len": Vector2i(3, 5), "v": Vector2(0.5, 0.65), "col": Color("3a3352")},
	{"n": 84, "len": Vector2i(6, 10), "v": Vector2(0.85, 1.1), "col": Color("5a5078")},
	{"n": 30, "len": Vector2i(12, 20), "v": Vector2(1.35, 1.7), "col": Color("766c98")},
]
const GROUND_V: float = 9.0  ## px a tick a mid drop falls on the ground
const W: int = 640
const H: int = 360
const COLS: int = 80  ## floor columns (8 px each)
const SPLASH_F: int = 7
const MAX_SPLASH: int = 48
const SPLASH: Color = Color("766c98")
const SPLASH_DIM: Color = Color("5a5078")

var x: PackedFloat32Array = PackedFloat32Array()
var y: PackedFloat32Array = PackedFloat32Array()
var len_px: PackedInt32Array = PackedInt32Array()
var v_share: PackedFloat32Array = PackedFloat32Array()
var layer: PackedByteArray = PackedByteArray()
var lean_fast: float = 0.0  ## px sideways per px of length at the streak's leading end (eased quickly to the air's direction)
var lean_slow: float = 0.0  ## ... at its tail (eased slowly): the two differ while he changes direction, and the streak bends
var stretch: float = 1.0  ## the streaks' length share (a dive: longer)
var floor_y: PackedInt32Array = PackedInt32Array()  ## per column: the screen row of the floor's top, or H + 99 (none)
var splashes: Array[Vector3i] = []  ## x, y, age
var splashed: int = 0  ## tests
var drawn: int = 0  ## drops drawn last frame (tests)
var step_usec: int = 0  ## what the last step cost (the performance probe)
var draw_usec: int = 0  ## ... and the last draw
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _col: int = 0


static func register_f2() -> void:
	F2Tunables.add_toggle("FALL", ROW, "RAIN LAYERS", "ON (Run 16, GG: the rain was uniform vertical lines): three depth layers (far: short, dim, slow; near: long, pale, fast), every drop its own length and speed, a wind slant, streaks that bend with his fall, splashes on floors. OFF: the old rain", true)
	F2Tunables.add_number("FALL", SLANT_ROW, "RAIN SLANT", "Run 16: how far the rain leans with the wind, in px sideways per 10 px of fall (negative = to the left). The Gale adds its own", -6.0, 6.0, 1.0, -2.0)
	F2Tunables.add_toggle("FALL", SPLASH_ROW, "RAIN SPLASHES", "ON (Run 16): on the ground a drop that reaches a floor ends in a small splash instead of falling through it. OFF: none", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


func _init() -> void:
	_rng.seed = 1616
	for li: int in LAYERS.size():
		var d: Dictionary = LAYERS[li]
		var lr: Vector2i = d["len"]
		var vr: Vector2 = d["v"]
		for i: int in int(d["n"]):
			x.append(float(_rng.randi_range(0, W + 60)))
			y.append(float(_rng.randi_range(0, H - 1)))
			len_px.append(_rng.randi_range(lr.x, lr.y))
			v_share.append(_rng.randf_range(vr.x, vr.y))
			layer.append(li)
	floor_y.resize(COLS)
	floor_y.fill(H + 99)


func count() -> int:
	return x.size()


## One tick. `ground`: the rain falls down (the Cloister); else it rises past him (a fall) at `rain_px` px a tick for a mid drop.
## `tilt`: the Gale's lean (px a tick). `hero_vel`: his velocity in px/s (a fall only: the streaks bend with it). `sky`: for the floor rays.
func step(ground: bool, rain_px: int, speed: float, tilt: int, hero_vel: Vector2, sky: Node2D) -> void:
	var t0: int = Time.get_ticks_usec()
	var slant: float = F2Tunables.get_f(SLANT_ROW, -2.0) / 10.0 + float(tilt) * 0.2
	var want_lean: float = slant
	var want_stretch: float = 1.0
	if not ground:
		# the air passes him the other way: he drifts right, the streaks lean left; he dives, they lengthen; he climbs (a flare), they shorten
		want_lean = slant - clampf(hero_vel.x / 60.0, -4.0, 4.0) * 0.16
		want_stretch = clampf(1.0 + hero_vel.y / 60.0 * 0.12 + speed * 0.5, 0.6, 2.0)
	lean_fast = lerpf(lean_fast, want_lean, 0.3)
	lean_slow = lerpf(lean_slow, want_lean, 0.1)  # pass 2: 0.06 held the bend too long (the streaks read as brackets)
	lean_slow = clampf(lean_slow, lean_fast - 0.3, lean_fast + 0.3)  # ... and it is never a hook
	stretch = lerpf(stretch, want_stretch, 0.15)
	var base_v: float = GROUND_V if ground else float(rain_px) * (1.0 + speed * 0.5)
	var do_splash: bool = ground and F2Tunables.get_b(SPLASH_ROW, true)
	if ground:
		_scan_floors(sky)
	for i: int in x.size():
		var v: float = base_v * v_share[i]
		if ground:
			y[i] += v
			x[i] += v * lean_fast
			var c: int = clampi(int(x[i]) / 8, 0, COLS - 1)
			var fy: int = floor_y[c]
			if y[i] >= float(fy):  # it reached a floor: a splash (the two nearer layers), and a new drop from the top
				if do_splash and layer[i] > 0 and x[i] >= 0.0 and x[i] < float(W) and fy < H and splashes.size() < MAX_SPLASH and (layer[i] == 2 or i % 3 == 0):
					splashes.append(Vector3i(int(x[i]), fy, 0))
					splashed += 1
				_respawn(i, true, lean_fast)
			elif y[i] > float(H + 24) or x[i] < -40.0 or x[i] > float(W + 80):
				_respawn(i, true, lean_fast)
		else:
			y[i] -= v
			x[i] -= v * lean_fast  # it rises on screen, so the lean runs the other way along its path
			if y[i] < -40.0 or x[i] < -40.0 or x[i] > float(W + 80):
				_respawn(i, false, lean_fast)
	var keep: Array[Vector3i] = []
	for s: Vector3i in splashes:
		if s.z + 1 < SPLASH_F:
			keep.append(Vector3i(s.x, s.y, s.z + 1))
	splashes = keep
	step_usec = Time.get_ticks_usec() - t0


func _respawn(i: int, ground: bool, lean: float) -> void:
	var span: float = float(H) * absf(lean)  # start far enough upwind that the slanted rain still covers the whole screen
	x[i] = _rng.randf_range(-span if lean > 0.0 else 0.0, float(W) + (span if lean < 0.0 else 0.0)) if ground else _rng.randf_range(-span if lean < 0.0 else 0.0, float(W) + (span if lean > 0.0 else 0.0))
	y[i] = float(-_rng.randi_range(4, 30)) if ground else float(H + _rng.randi_range(4, 30))


## The floor's top row under a strip of the screen, by ray casts against the world (8 columns a tick: the whole screen every 10 ticks).
func _scan_floors(sky: Node2D) -> void:
	if sky == null or not sky.is_inside_tree():
		return
	var cam: Camera2D = sky.get_viewport().get_camera_2d()
	var space: PhysicsDirectSpaceState2D = sky.get_world_2d().direct_space_state
	if cam == null or space == null:
		return
	var origin: Vector2 = cam.get_screen_center_position() - Vector2(W * 0.5, H * 0.5)
	for k: int in 8:
		var c: int = (_col + k) % COLS
		var wx: float = origin.x + float(c * 8 + 4)
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(wx, origin.y - 8.0), Vector2(wx, origin.y + float(H) + 8.0), Actor.L_WORLD)
		var hit: Dictionary = space.intersect_ray(q)
		floor_y[c] = int(roundf((hit["position"] as Vector2).y - origin.y)) if not hit.is_empty() else H + 99
	_col = (_col + 8) % COLS


## The x offset of row `r` (0 = the leading end) of a streak `n` px long: the lean runs from lean_fast at its head to lean_slow at its tail.
func bend_x(r: int, n: int) -> int:
	var k: float = float(r) / float(maxi(1, n - 1))
	return roundi(float(r) * lerpf(lean_fast, lean_slow, k))


## Draws the rain on `ci` at `o`. `share` thins it (the rain dies away after the last blow). In a fall the leading end is the top.
## Run 19 C (brief: "rain streaks lit by danger"): drops within DANGER_R px of a crimson shot take a dim danger colour (never brighter than
## the shot: the danger stays the brightest thing). The shots are binned on a 32 px grid once a frame. F2 WORLD > RAIN LIT BY DANGER.
const DANGER_R: float = 22.0
const DANGER_RAIN: Color = Color("7a2e3a")
var lit_drops: int = 0  ## tests: drops drawn in the danger colour last frame


func _danger_cells(o: Vector2) -> Dictionary:
	var cells: Dictionary = {}
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return cells
	for sh: Node in tree.get_nodes_in_group(&"desire_shots"):
		if not (sh is Node2D) or sh.get(&"gold") == true or sh.get(&"cuttable") == true:
			continue
		var p: Vector2 = (sh as Node2D).global_position - o
		var k: Vector2i = Vector2i(floori(p.x / 32.0), floori(p.y / 32.0))
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var kk: Vector2i = k + Vector2i(dx, dy)
				if not cells.has(kk):
					cells[kk] = []
				(cells[kk] as Array).append(p)
	return cells


func draw(ci: CanvasItem, o: Vector2, share: float, ground: bool) -> void:
	var t0: int = Time.get_ticks_usec()
	drawn = 0
	lit_drops = 0
	var danger: Dictionary = _danger_cells(o)
	var n_all: int = x.size()
	for i: int in n_all:
		if float(i % 20) >= share * 20.0:
			continue
		var n: int = maxi(2, roundi(float(len_px[i]) * stretch))
		var col: Color = LAYERS[layer[i]]["col"]
		if not danger.is_empty():
			var key: Vector2i = Vector2i(floori(x[i] / 32.0), floori(y[i] / 32.0))
			if danger.has(key):
				for dp: Variant in (danger[key] as Array):
					if absf((dp as Vector2).x - x[i]) < DANGER_R and absf((dp as Vector2).y - y[i]) < DANGER_R:
						col = DANGER_RAIN
						lit_drops += 1
						break
		var px: int = int(x[i])
		var py: int = int(y[i])
		if absf(lean_fast) < 0.04 and absf(lean_slow) < 0.04:  # straight down: one rect
			ci.draw_rect(Rect2(o.x + float(px), o.y + float(py - n + 1 if ground else py), 1.0, float(n)), col)
			drawn += 1
			continue
		# a stepped pixel line: runs of rows that share one x are one rect
		var run_from: int = 0
		var run_x: int = bend_x(0, n)
		for r: int in range(1, n + 1):
			var bx: int = bend_x(r, n) if r < n else 99999
			if bx != run_x:
				# on the ground the leading end is the bottom (it falls): rows count upward from the head
				var top: int = py - (r - 1) if ground else py + run_from
				var xx: int = px - run_x if ground else px + run_x
				ci.draw_rect(Rect2(o.x + float(xx), o.y + float(top), 1.0, float(r - run_from)), col)
				run_from = r
				run_x = bx
		drawn += 1
	for s: Vector3i in splashes:  # three stepped frames: a flat dash, two drops lifting out, two dots falling back
		var f: int = s.z
		var sx: float = o.x + float(s.x)
		var sy: float = o.y + float(s.y)
		if f < 2:
			ci.draw_rect(Rect2(sx - 1.0, sy - 1.0, 3.0, 1.0), SPLASH)
		elif f < 5:
			ci.draw_rect(Rect2(sx - 2.0, sy - 2.0, 1.0, 1.0), SPLASH)
			ci.draw_rect(Rect2(sx + 2.0, sy - 2.0, 1.0, 1.0), SPLASH)
			ci.draw_rect(Rect2(sx, sy - 1.0, 1.0, 1.0), SPLASH_DIM)
		else:
			ci.draw_rect(Rect2(sx - 3.0, sy - 1.0, 1.0, 1.0), SPLASH_DIM)
			ci.draw_rect(Rect2(sx + 3.0, sy - 1.0, 1.0, 1.0), SPLASH_DIM)
	draw_usec = Time.get_ticks_usec() - t0
