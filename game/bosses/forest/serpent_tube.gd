class_name SerpentTube
extends Polygon2D
## Run 45 lane B (F2 R45 SERPENT NEW BODY): the Rot Serpent's body drawn as one continuous tube along its head's path by serpent_tube.gdshader: no beads, so no gap or overlap at any bend,
## low contrast (the head's own grey-violet ramp), moss on the shoulders, the wounds hot seams across the body, a tapering tail. The boss keeps its parts (hurtboxes, lights, trail); this
## node only draws. It is a top-level Polygon2D at the world origin covering the body's box, drawn BEHIND the boss's own drawing (the head).

const SHADER_PATH: String = "res://game/bosses/forest/serpent_tube.gdshader"
const STEP: float = 8.0
const MAXP: int = 48
const TAIL_EXTRA: float = 54.0  ## the body runs this far past the last wound bead, tapering to the tip
const PROFILE: Array[Vector2] = [Vector2(0.0, 20.0), Vector2(40.0, 22.5), Vector2(90.0, 23.0), Vector2(160.0, 21.0), Vector2(230.0, 17.0), Vector2(290.0, 11.0), Vector2(336.0, 2.5)]
const JOIN_BACK: float = 10.0  ## the tube starts this far behind the head's pivot, inside the head's drawing: the Run 36 head's rear edge is 20 px behind the pivot at every one of the 13 angles, 38-43 px wide (tools/r45b/body_join_check.py)
const JOIN_BACK_DEATH: float = -2.0  ## the beaten / slack / dead / hurt heads (heads_death.png) have their neck cut: the rear edge is 5-7 px behind the pivot, so the tube starts 2 px AHEAD of the pivot
const R_ADD_ROWS: Array[float] = [7.0, -3.0, -3.0, -3.0]  ## ... and takes the cut's width: the beaten head is 55 px wide there (+7 px of radius), the slack / dead / hurt ones 34 (-3 px); fading out over 50 px
const NECK_BLEND: Array[float] = [1.0, 0.8, 0.5, 0.2]  ## the first path points are pulled onto the head's own axis so the neck leaves the head straight

static var _shader: Shader = null

var boss: RotSerpent = null
var mat: ShaderMaterial = null
var pts: PackedVector2Array = PackedVector2Array()  ## the smoothed path, tests and the join check read it
var length: float = 0.0
var join_back: float = JOIN_BACK


static func make(b: RotSerpent) -> SerpentTube:
	var t: SerpentTube = SerpentTube.new()
	t.boss = b
	t.name = "SerpentTube"
	t.top_level = true
	t.show_behind_parent = true
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _shader == null:
		_shader = load(SHADER_PATH) as Shader
	t.mat = ShaderMaterial.new()
	t.mat.shader = _shader
	t.material = t.mat
	t.set_profile(b.seg_d[b.n_seg - 1] + TAIL_EXTRA - JOIN_BACK)
	t.polygon = PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	return t


## A tube with no boss (tools/r45b/boss_look.gd draws bends of known radius on a transparent background to measure the body).
static func standalone(total_length: float) -> SerpentTube:
	var t: SerpentTube = SerpentTube.new()
	t.top_level = true
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _shader == null:
		_shader = load(SHADER_PATH) as Shader
	t.mat = ShaderMaterial.new()
	t.mat.shader = _shader
	t.material = t.mat
	t.set_profile(total_length)
	t.polygon = PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	return t


func set_profile(total_length: float) -> void:
	length = total_length
	var rk: PackedVector2Array = PackedVector2Array()
	var scale_to: float = total_length / PROFILE[PROFILE.size() - 1].x
	for v: Vector2 in PROFILE:
		rk.append(Vector2(v.x * scale_to, v.y))
	mat.set_shader_parameter(&"rad_k", rk)
	mat.set_shader_parameter(&"step_len", STEP)


## The radius of the body at an arc position (the same profile the shader draws).
func radius_at(s: float) -> float:
	var scale_to: float = length / PROFILE[PROFILE.size() - 1].x
	var r: float = PROFILE[0].y
	for i: int in PROFILE.size() - 1:
		var a: Vector2 = Vector2(PROFILE[i].x * scale_to, PROFILE[i].y)
		var c: Vector2 = Vector2(PROFILE[i + 1].x * scale_to, PROFILE[i + 1].y)
		if s >= a.x:
			r = lerpf(a.y, c.y, clampf((s - a.x) / maxf(c.x - a.x, 0.001), 0.0, 1.0))
	return r


## Draws a path (equal steps of STEP, the neck first) as the tube; `box` = the world rectangle to cover.
func apply_path(raw: PackedVector2Array, floor_y: float) -> void:
	global_position = Vector2.ZERO
	var n: int = mini(MAXP, raw.size())
	pts = raw
	var padded: PackedVector2Array = raw.duplicate()
	while padded.size() < MAXP:
		padded.append(raw[n - 1])
	mat.set_shader_parameter(&"pts", padded)
	mat.set_shader_parameter(&"n_pts", n)
	mat.set_shader_parameter(&"floor_y", floor_y)
	var lo: Vector2 = raw[0]
	var hi: Vector2 = raw[0]
	for v: Vector2 in raw:
		lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.y))
		hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.y))
	lo -= Vector2(30.0, 30.0)
	hi += Vector2(30.0, 30.0)
	hi.y = minf(hi.y, floor_y + 1.0)
	lo.y = minf(lo.y, hi.y - 1.0)
	polygon = PackedVector2Array([lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)])


## The path: the head's trail at equal steps, smoothed (3 passes of 1-2-1, the ends fixed) so a tick's small turn never snaps a pixel; the wounds at their own arc positions.
func refresh() -> void:
	var b: RotSerpent = boss
	if b == null or b.trail.size() < 2:
		return
	var death_head: bool = b.face_row().x == 1
	join_back = JOIN_BACK_DEATH if death_head else JOIN_BACK
	mat.set_shader_parameter(&"r_add", R_ADD_ROWS[clampi(b.face_row().y, 0, 3)] if death_head else 0.0)
	set_profile(b.seg_d[b.n_seg - 1] + TAIL_EXTRA - join_back)  # the arc length from the tube's own start (join_back behind the pivot)
	var n: int = mini(MAXP, int(ceilf(length / STEP)) + 1)
	var raw: PackedVector2Array = PackedVector2Array()
	var p0: Vector2 = b.head - b.hdir * join_back
	var fwd: Vector2 = (b.head - b.at_back(24.0)).normalized()  # which way the body really arrives at the head
	var agree: float = clampf(b.hdir.dot(fwd) * 1.6, 0.0, 1.0)  # the neck is pulled onto the head's axis only as far as the head and the body agree (a head turned > 60 degrees off its body keeps the body's own line: no crossing samples)
	for k: int in n:
		var q: Vector2 = b.at_back(maxf(minf(float(k) * STEP, length) + join_back, 0.0))
		if k < NECK_BLEND.size():
			q = q.lerp(p0 - b.hdir * (float(k) * STEP), NECK_BLEND[k] * agree)
		raw.append(q)
	for _pass: int in 3:
		var nxt: PackedVector2Array = raw.duplicate()
		for k: int in range(1, n - 1):
			nxt[k] = raw[k - 1] * 0.25 + raw[k] * 0.5 + raw[k + 1] * 0.25
		raw = nxt
	apply_path(raw, b.floor_y)
	var ws: PackedFloat32Array = PackedFloat32Array()
	var wm: PackedInt32Array = PackedInt32Array()
	var dead_from: float = 99999.0
	for i: int in b.n_seg:
		if b.has_wound[i]:
			ws.append(b.seg_d[i] - join_back)
			wm.append(3 if b.dead[i] else (2 if b.wounds_lit else 1))
		if b.dead[i]:
			dead_from = minf(dead_from, b.seg_d[i] - join_back - 12.0)
	var nw: int = ws.size()
	while ws.size() < 12:
		ws.append(0.0)
		wm.append(0)
	mat.set_shader_parameter(&"wound_s", ws)
	mat.set_shader_parameter(&"wound_mode", wm)
	mat.set_shader_parameter(&"n_wounds", nw)
	mat.set_shader_parameter(&"swell", b.swell)
	mat.set_shader_parameter(&"pulse", 1.0 if (b.tick / 6) % 2 == 0 else 0.0)
	mat.set_shader_parameter(&"dead_from_s", dead_from)
	mat.set_shader_parameter(&"flash", 1.0 if b.flash_f > 0 else 0.0)
	var tint: Color = Color.WHITE
	if b._spare_t > 0.0:
		tint = Color.WHITE.lerp(Color(0.72, 0.95, 0.95, 1.0), b._spare_t)
	mat.set_shader_parameter(&"tint", tint)
	var beaten: bool = b.state in [&"plea", &"spare", &"kill", &"done"]
	mat.set_shader_parameter(&"cool", 1.0 if beaten else 0.0)
	var diss: float = 0.0
	if b._death != null:
		diss = b._death.dissolve()
	mat.set_shader_parameter(&"diss", diss)
	mat.set_shader_parameter(&"diss_feet", b.floor_y)
	_r58b_refresh(b, wm, nw)  # R58B
	# R63B begin: B1's edge on the armed beads (n 0 with the row OFF: today's tube exactly)
	var arm_s: PackedFloat32Array = PackedFloat32Array()
	var arm_m: PackedInt32Array = PackedInt32Array()
	var n_arm: int = 0
	if R63BBoss.serpent_on():
		for i: int in mini(b.n_seg, 16):
			arm_s.append(b.seg_d[i] - join_back)
			arm_m.append(b.r63_edge(i))  # 1 dithered (its hump's clock runs), 2 solid (it hurts)
		n_arm = arm_s.size()
	while arm_s.size() < 16:
		arm_s.append(0.0)
		arm_m.append(0)
	mat.set_shader_parameter(&"r63_arm_s", arm_s)
	mat.set_shader_parameter(&"r63_arm", arm_m)
	mat.set_shader_parameter(&"r63_n_arm", n_arm)
	# R63B end


# R58B begin
## Run 58 lane B (the review's #2 and #6): the tube MOVES in a tell and its wounds tell the phase, by shader only (no path, no hurtbox): with
## BOSSES > R58 BOSS STANDARD ON, a radius wave (a gulp) runs from the tail to the head through every tell; the wounds heat bead by bead (tail first) as
## the tell's countdown; in phase 1 the lit wounds are a DULL ember (mode 4) and the ignite heats them bead by bead into the bright phase-2 seams; a
## blow on a bead flashes only round that bead. Row OFF: every r58 uniform stays 0 and the wound modes are today's.
func _r58b_refresh(b: RotSerpent, wm: PackedInt32Array, nw: int) -> void:
	if not RotSerpent.r58b_on():
		mat.set_shader_parameter(&"r58_wave_amp", 0.0)
		mat.set_shader_parameter(&"r58_flash_r", 0.0)
		return
	if b.state in [&"kill", &"done"]:
		mat.set_shader_parameter(&"diss", 0.0)  # the husk stays: the body is never eaten into Ichor
	var p: float = b.r58b_tell()
	mat.set_shader_parameter(&"r58_wave_amp", 3.0 if p >= 0.0 else 0.0)
	mat.set_shader_parameter(&"r58_wave_s", (1.0 - maxf(p, 0.0)) * length)
	var hot_n: int = -1  ## wounds lit bright from the tail (-1: as the phase says)
	if p >= 0.0:
		hot_n = ceili(p * float(nw))
	elif b.state == &"ignite":
		hot_n = ceili(clampf(float(b.ignite_f - 44) / 52.0, 0.0, 1.0) * float(nw))
	var wm2: PackedInt32Array = wm.duplicate()
	for k: int in nw:
		if wm2[k] == 3:
			continue
		var from_tail: int = nw - 1 - k
		if hot_n >= 0:
			wm2[k] = 2 if from_tail < hot_n else (4 if b.phase == 1 else 2)
		elif b.phase == 1 and wm2[k] == 2:
			wm2[k] = 4  # phase 1: a dull ember (the ignite is the change that reads)
	mat.set_shader_parameter(&"wound_mode", wm2)
	var part: int = b._r58b_flash_part
	if b.flash_f > 0:
		mat.set_shader_parameter(&"flash", 0.0)  # only the struck part flashes
		mat.set_shader_parameter(&"r58_flash_r", 14.0 if part >= 1 else 0.0)
		if part >= 1 and part - 1 < b.n_seg:
			mat.set_shader_parameter(&"r58_flash_s", b.seg_d[part - 1] - join_back)
	else:
		mat.set_shader_parameter(&"r58_flash_r", 0.0)
# R58B end
