class_name WingFlightFx
extends Node2D
## Run 35 lane M item 2, second pass (rule M3; GG 19 Nov: "wings need to feel more like Terraria wings and actually have some sort of effect while you're
## holding space, they look a little awkward"; lead 11:27: "the wing holds one pose and the 1 px streaks fall straight down as dotted drips"). The flight
## MECHANICS were already Terraria's (Run 09: hold Jump in the air, an accelerating rise, 1 s of flight, then a free glide at 1/3 of the fall, refilled on
## landing: docs/goal35/MOVE_RULES.md section 2) and stay as they are (GG locked "1 s accelerating rise, free glide"). What the player could not see was the
## flight. The held effect, all behind him, silent, whole pixels:
##   * the wing BEATS: the existing five flap drawings (WingPose) at `wing_beat_ticks` (11, was 8: at 8 ticks a screenshot every 8 ticks caught one pose) and
##     the body bobs 1 px with the downstroke (an offset on the drawing the doll already pins the wing to)
##   * a WAKE on every downbeat: the wing tip's own downstroke, read from the drawing's pixels (the opaque pixel farthest from the wing root in each flap
##     drawing), drawn as one solid curved stroke 2 px thick in the wing's violet ramp, left in the world where he made it (so it trails behind and below as
##     he climbs) and erased from its start over `wing_wake_life` ticks. A stroke, not a dot, not a drip, not an orb
##   * the wing LIGHTS while it lifts him (self_modulate up to 1 + `wing_glow_gain`, HDR), fading with the flight time that is left; a glide dims it to
##     `wing_dim_glide` (open, slack): the time left reads off the wing, never a bar
## F2 AIR > R35 WINGS; OFF = Run 34's wings exactly. One node per hero (meta "r35_wing_trail"), a child of the room next to the hero.

const ROW: StringName = &"r35m_wings"
const SECTION: String = "r35m"
const RAMP: Array[Color] = [Color("5b47c9"), Color("8f80f0"), Color("d0c8ff")]  ## art/palette.json arcanum, dark -> light
const TIP_PIXELS: int = 10  ## the wing tip = the centre of this many farthest opaque pixels
const DOWN_CELLS: int = 2  ## the flap drawings 0..2 are the downstroke (up top, down mid, down low); 3 and 4 recover

static var alive: int = 0  ## wake nodes in the tree (tests)
static var spawned_total: int = 0  ## wakes left since the game started (tests)
static var _tips: Dictionary = {}  ## "texture#cell" -> the wing tip in that drawing's cell px, facing right

var wakes: Array[Dictionary] = []  ## one per downbeat: {pts: Array[Vector2] (world, one per tick), ages: Array[int], shade: int}; the newest point is the tip itself
var _cur: Dictionary = {}  ## the stroke being laid right now (also in wakes)
var _in_down: bool = false
var _last_cell: int = -1
var _idle_f: int = 0


static func num(key: String, fallback: float) -> float:
	return CombatConfig.get_f(SECTION, key, fallback)


## Registered from R34Feel.register_f2 (setup), never lazily per frame.
static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("AIR", ROW, "R35 WINGS",
		"ON (Run 35, GG 19 Nov: \"wings should feel like Terraria wings and have some effect while you hold Jump\"): while the wings lift him they beat every %d ticks (was 8) with his body bobbing 1 px on the downstroke, each downbeat leaves a solid ribbon glued to the wing tip, left behind by his motion, each point gone %d ticks after it was laid (it replaces the shed feathers and the glide's thin wind streaks, which read as dotted drips), and the wing lights up (up to x%.1f, fading as the flight time drains); a glide dims it (x%.1f). The flight itself is unchanged (1 s, an accelerating rise, a free glide at 1/3 of the fall, refilled on landing). Numbers: data/config.json r35m wing_beat_ticks, wing_wake_life, wing_glow_gain, wing_dim_glide. OFF: Run 34's wings" % [beat_ticks(8), wake_life(), 1.0 + glow_gain(), dim_glide()], true)


## ON in the game (registered in setup, default ON); a suite that never registered the row runs today's wings.
static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, true)


static func glow_gain() -> float:
	return maxf(0.0, num("wing_glow_gain", 0.8))


static func dim_glide() -> float:
	return clampf(num("wing_dim_glide", 0.7), 0.2, 1.0)


static func wake_life() -> int:
	return clampi(roundi(num("wing_wake_life", 7.0)), 3, 30)


## Ticks per wing beat while he flies: the config's with R35 WINGS ON, else the tuning's (Run 34).
static func beat_ticks(tuning_beat: int) -> int:
	return clampi(roundi(num("wing_beat_ticks", 11.0)), 6, 20) if on() else tuning_beat


## 0..1: how much wing flight is left (1 on take-off, 0 when drained).
static func left_frac(h: Hero) -> float:
	var total: float = h.wing_flight_time()
	return clampf(h.flight_left / total, 0.0, 1.0) if total > 0.0 else 0.0


## The wing layer's self_modulate this tick: lit while it lifts him, today's colour when drained, dim in a glide, plain otherwise.
static func tint(h: Hero) -> Color:
	if h != null and R36Kit.wings_on():  # Run 36 K: the redrawn wing carries its own light colours; a small lift while it climbs, a small dim in the glide
		if h.is_flying():
			var g36: float = 1.0 + R36Kit.glow_gain() * left_frac(h)
			return Color(g36, g36, g36 * 1.05, 1.0)
		return Color(R36Kit.dim_glide(), R36Kit.dim_glide(), R36Kit.dim_glide(), 1.0) if h.is_gliding() else Color.WHITE
	if h == null or not on():
		return Color.WHITE
	if h.is_flying():
		var g: float = 1.0 + glow_gain() * left_frac(h)
		return Color(g, g * 0.97, g * 1.1, 1.0)  # a lilac lean, never gold
	if h.is_gliding():
		var d: float = dim_glide()
		return Color(d, d, d, 1.0)
	return Color.WHITE


## The body's offset in whole px this frame: 1 px up on the downstroke of a beat while the wings lift him, else 0 (the paper doll adds it to the drawing).
static func bob_px(h: Hero, cell: int, pose: String) -> int:
	if h == null or not on() or not h.is_flying() or pose != "flap":
		return 0
	return -1 if cell == 1 or cell == 2 else 0


## The wing tip of flap drawing `cell_i` in its cell's px, facing right: the opaque pixel farthest from the wing root (cached). Without pixels (a
## headless renderer) a fixed guess up and back from the root, so the wake still has a shape.
static func tip_of(tex: Texture2D, cell_i: int, cell: Vector2i, root: Vector2i) -> Vector2:
	var key: String = "%s#%d" % [tex.resource_path if tex != null else "", cell_i]
	if _tips.has(key):
		return _tips[key] as Vector2
	var best: Vector2 = Vector2(root) + Vector2(-18.0 + 5.0 * float(cell_i), -12.0 + 7.0 * float(cell_i))  # fallback: up-left, sweeping down with the stroke
	var img: Image = tex.get_image() if tex != null else null
	if img != null and not img.is_empty() and img.get_width() >= (cell_i + 1) * cell.x:
		var top: Array[Vector3] = []  # the TIP_PIXELS farthest opaque pixels (d2, x, y): their centre is the tip, a stray feather pixel does not move it
		for y: int in cell.y:
			for x: int in cell.x:
				if img.get_pixel(cell_i * cell.x + x, y).a > 0.5:
					var d: float = Vector2(float(x), float(y)).distance_squared_to(Vector2(root))
					if top.size() < TIP_PIXELS or d > top[top.size() - 1].x:
						top.append(Vector3(d, float(x), float(y)))
						top.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x > b.x)
						if top.size() > TIP_PIXELS:
							top.resize(TIP_PIXELS)
		if not top.is_empty():
			var sum: Vector2 = Vector2.ZERO
			for v: Vector3 in top:
				sum += Vector2(v.y, v.z)
			best = (sum / float(top.size())).round()
	_tips[key] = best
	return best


## Called once per physics tick by the paper doll for a wing layer: `tip` is the wing tip in world px now, `cell` the flap drawing, `pose` the wing pose.
static func tick(h: Hero, tip: Vector2, cell: int, pose: String) -> void:
	if h == null or not h.is_inside_tree():
		return
	var t: WingFlightFx = null
	if h.has_meta(&"r35_wing_trail"):
		var held: Variant = h.get_meta(&"r35_wing_trail")
		if is_instance_valid(held):  # a freed node is not cast (that is an error): checked first
			t = held as WingFlightFx
	if not on() or not h.is_flying() or R36Kit.wings_on():  # Run 36 K: the wake is gone with the redrawn wing
		if t != null:
			t.track(h, tip, -1, "")  # ends a stroke in progress
		return
	if t == null:
		t = WingFlightFx.new()
		t.name = "R35WingWake"
		t.z_index = -1
		t.self_modulate = Color(1.25, 1.2, 1.45, 1.0)  # HDR: the wake is a light, the room's glow takes it
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var parent: Node = h.get_parent()
		if parent == null:
			return
		parent.add_child(t)
		h.set_meta(&"r35_wing_trail", t)
	t.track(h, tip, cell, pose)


func _enter_tree() -> void:
	alive += 1
	global_position = Vector2.ZERO  # wakes are world px: the node sits at the origin
	process_physics_priority = 1000


func _exit_tree() -> void:
	alive -= 1


## The ribbon is GLUED to the wing: on every tick of a downstroke (flap drawings 0..2) the tip's current world position is added to the stroke, so
## its newest end is the tip pixel itself and the rest is left behind only by his motion (a climbing hero leaves 2-4 px a tick); each point dies
## `wake_life` ticks after it was laid. Nothing floats free of the wing.
func track(h: Hero, tip: Vector2, cell: int, pose: String) -> void:
	var down: bool = pose == "flap" and cell >= 0 and cell <= DOWN_CELLS
	if not down:
		_in_down = false
		return
	if not _in_down or cell < _last_cell:
		_cur = {"pts": [] as Array[Vector2], "ages": [] as Array[int], "shade": 2 if left_frac(h) > 0.35 else 1}
		wakes.append(_cur)
		spawned_total += 1
	_in_down = true
	_last_cell = cell
	(_cur["pts"] as Array[Vector2]).append(tip.round())
	(_cur["ages"] as Array[int]).append(0)


func _physics_process(_d: float) -> void:
	var life: int = wake_life()
	for i: int in range(wakes.size() - 1, -1, -1):
		var w: Dictionary = wakes[i]
		var ages: Array[int] = w["ages"] as Array[int]
		var pts: Array[Vector2] = w["pts"] as Array[Vector2]
		for k: int in ages.size():
			ages[k] += 1
		while not ages.is_empty() and ages[0] >= life:
			ages.remove_at(0)
			pts.remove_at(0)
		if ages.is_empty() and not (_in_down and w == _cur):
			wakes.remove_at(i)
	queue_redraw()
	if wakes.is_empty() and not _in_down:
		_idle_f += 1
		if _idle_f > 20:
			queue_free()
	else:
		_idle_f = 0


func _draw() -> void:
	var life: float = float(wake_life())
	for w: Dictionary in wakes:
		var pts: Array[Vector2] = w["pts"] as Array[Vector2]
		var ages: Array[int] = w["ages"] as Array[int]
		var shade0: int = int(w["shade"])
		for i: int in pts.size():
			var k: float = float(ages[i]) / life
			var thick: float = 3.0 if k < 0.25 else (2.0 if k < 0.6 else 1.0)
			var col: Color = RAMP[clampi(shade0 - (0 if k < 0.45 else 1), 0, 2)]
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i - 1] if i > 0 else pts[i]  # the segment back to the previous tick's tip: one unbroken ribbon
			var steps: int = maxi(1, ceili(a.distance_to(b)))
			for s: int in steps + 1:
				var p: Vector2 = a.lerp(b, float(s) / float(steps)).round()
				draw_rect(Rect2(p.x, p.y, thick, thick), col)
