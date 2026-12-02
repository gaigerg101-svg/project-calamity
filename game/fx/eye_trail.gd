class_name EyeTrail
extends Node2D
## Run 16 lane D (GG, 11-12 Nov: "Aura: remove it from the body entirely. Keep only an eye aura, a glow trail coming off his eye", opal
## white-silver: near-white, neutral silver, a faint sheen; no blue, no lavender, no grey smoke, no rainbow, no flashing).
## TWO PARTS:
##   * HIS LIT EYE: a 2 x 2 opal core on the eye of the drawing on screen (the `eye` socket of every drawing, data/anim/hero_pl/sockets,
##     tools/r16d/eye_sockets.py, read through the paper doll's socket chain: right on both facings and in every clip), drawn in FRONT of him.
##   * ONE RIBBON that streams from it: a chain of points hung off the eye. It is drawn BEHIND his body, all of it: it comes out from behind his
##     head (never a bar across his cap, never a line across his face or his body). Short at rest, 18 px at most on the ground (about 12 px
##     of it show behind his head), long on a dash or a fall; it trails opposite to his motion, bends when he turns, and it is ALWAYS CURVED
##     (its tail curls up and back like a flame's tip; a straight one read as an antenna).
## Session 3 (the Build 2 critic: 3 of 5; the rules above are its): passes 1-4 drew the first 7 px over his head in front of him.
## Pixel art: whole pixels, opaque colours, the tail thins by an ordered dither. The sheen is a pale rose / pale mint step on the ribbon's edge
## and thin tail (never gold: gold means parry; never blue).
## One node per hero, top_level (world coordinates). Always on, whatever he wears. `lit` false = dark (the opening, before the awakening);
## ignite() lights it in three steps: dark, a spark (one pixel, SPARK_F ticks), the full opal core with one small pulse and a flare.
## F2 FX > EYE TRAIL (ON), EYE TRAIL LENGTH (x0.5 .. x2), EYE TRAIL SHEEN (1-4, default 2).

const ROW: StringName = &"r16d_eye_trail"
const LEN_ROW: StringName = &"r16d_eye_len"
const SHEEN_ROW: StringName = &"r16d_eye_sheen"
const N: int = 18  ## points in the chain
const REST_PX: float = 12.0  ## its length standing still (about 4 px of it show behind his head)
const RUN_PX: float = 18.0  ## ... at a full run, and its most on the ground (about 12 px show)
const MAX_PX: float = 36.0  ## ... on a dash or a fall
const ROOT_PX: float = 4.0  ## its first px (behind his head anyway): 1 px wide
const CURL: float = 0.9  ## how far the tail turns up and back off the stream's line (0 = straight)
const RUN_SPEED: float = 190.0
const FAST_SPEED: float = 430.0
const FALL_FRAME_SPEED: float = 400.0  ## the Fall scrolls the world instead of him: this is how fast he is "really" falling there
const WHITE_CORE: Color = Color("f4f4f1")  ## near-white, a hair warm so it never reads blue
const SILVER_HI: Color = Color("e2e3e4")
const SILVER: Color = Color("c9cacc")  ## neutral silver (no grey cast, no lavender)
const CORE_WHITE: Color = Color("ffffff")  ## the eye itself: the one pure white on him
const SHEEN: Array[Color] = [Color("ff9ec4"), Color("8ef0c8")]  ## an opal's rose and mint; the ribbon's edge leans toward them, it never takes them
const STRENGTHS: Array[float] = [0.14, 0.28, 0.4, 0.52]  ## SHEEN 1..4: how far the edge leans from silver toward a tint
const BAND_PX: float = 7.0  ## one tint band along the ribbon
const DRIFT: float = 0.02  ## px a tick the bands slide along it (about 1 px a second): a drift, never a cycle you can see
const BAYER4: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const FALLBACK_OFF: Vector2 = Vector2(2.0, -43.0)  ## his eye from his feet, facing right, when a drawing has no socket at all
const FLARE_F: int = 48  ## ticks an ignite() flare lasts
const SPARK_F: int = 8  ## ticks the spark (one white pixel) shows before the full core
const PULSE_F: int = 16  ## ticks the ignite pulse lasts
## The pulse (GG: "one small, sharp pulse is allowed"; no radial burst, no rays): a four-point glint on the eye, its half-width per tick ...
const GLINT: Array[int] = [2, 4, 6, 6, 6, 5, 5, 4, 4, 3, 3, 2, 2, 1, 1, 1]
const PULSE_R: int = 6  ## ... and one thin square-on-its-corner outline that opens to this many px from the eye and thins away (stepped, never round): under 14 px across
## Run 18 B (GG, 12 Nov: "the eye isn't centred, maybe off by a pixel; it needs more colours that are shifting and a real glow"):
##   * CENTRED: the lit eye is a symmetric glyph on ONE pixel, the drawing's eye socket: its brightest pixel there, its four neighbours a step
##     down, a dithered ring round them (the 2 x 2 core of Run 16 sat half a pixel forward and up of the eye);
##   * an OPAL CYCLE: silver-white -> cyan -> violet -> rose, never gold; each hue holds HUE_F ticks and the change steps through the glyph
##     from the centre out (2 ticks a ring), never a blend; the ribbon's tint bands follow the same cycle, a beat behind along its length;
##   * a REAL GLOW: the centre is drawn over 1.0 (HDR 2D: the true glow blooms it 2-3 px) and a small light in the hue touches his face.
## F2 FX > EYE OPAL CYCLE (ON; OFF = Run 16's silver eye), EYE LIGHT (ON).
const OPAL_ROW: StringName = &"r18b_eye_opal"
const LIGHT_ROW: StringName = &"r18b_eye_light"
const HUE_F: int = 48  ## ticks each opal hue holds
const OPAL: Array = [  ## per hue: [centre, arms, ring] (the palette's own colours; the centre is lifted over 1.0 by HDR_K)
	[Color("ffffff"), Color("f8f2e0"), Color("b5b4d0")],  # silver-white
	[Color("e8fff8"), Color("9af5dc"), Color("2ed0be")],  # cyan (sagitta's light end)
	[Color("f4f0ff"), Color("d0c8ff"), Color("8f80f0")],  # violet (arcanum's light end)
	[Color("fff0f6"), Color("ffb8d4"), Color("cdb2c0")],  # rose (pale: never the danger crimson)
]
const HDR_K: float = 2.4  ## Run 18 B (critic B1: the eye must read at 1x): the centre pixel's brightness over 1.0 (HDR 2D on): what the true glow blooms
const ARM_K: float = 1.3  ## its 4 arms glow too (over 1.0: the true glow blooms the eye 2-3 px, in its hue)
const LIGHT_ENERGY: float = 0.8
## Run 19 B (GG's 05_hero_eye_glow.png: "a big banded rectangular glow behind the head: remove it; keep the eye and the trail beside it,
## nothing bigger than the head"). The banded box was the eye's HDR centre (2.4) blooming through the true glow and the eye's light lighting
## the wall behind his head. INSIDE: no light, nothing over 1.0 (nothing for any glow pass to bloom), and the glow is DRAWN: the head's own
## pixels within 3 px of the eye lean toward the opal hue in two stepped rings (the outer one dithered). Only pixels of his drawing take it,
## so the glow can never leave the head's outline. F2 FX > EYE GLOW INSIDE THE HEAD (ON; OFF = Run 18's bloom, light and outer ring).
const INSIDE_ROW: StringName = &"r19b_eye_inside"
const INSIDE_LEAN: Array[float] = [0.0, 0.0, 0.5, 0.28]  ## per ring (0 centre .. 3): how far a head pixel leans toward the hue
const LIGHT_PX: int = 28  ## the face light's texture size (a stepped round of 3 rings)

var hero: Node2D = null
var front: Node2D = null  ## his lit eye (and the ignite pulse): in front of his body
var light: PointLight2D = null  ## Run 18 B: the eye's light on his face
var hue: int = 0  ## Run 18 B: the opal hue now (tests)
var lit: bool = true  ## false: no trail and no lit eye (the opening before the awakening)
var still: bool = false  ## the world holds its breath (the awakening: the rain hangs in the air): it streams back off his eye, long and slow, not up
var length_px: float = REST_PX  ## the eased length (tests)
var drawn_px: int = 0  ## pixels drawn last tick, both layers (tests)
var behind_px: int = 0  ## ... of them behind his body: the whole ribbon (tests)
var front_px: int = 0  ## ... in front of him: the eye's core, and the pulse while it plays (tests)
var face_px: int = 0  ## ribbon pixels refused because they were on his face (tests)
var eye: Vector2 = Vector2.ZERO  ## the eye, world px (tests)
var from_socket: bool = false  ## the eye came from the drawing's own socket (tests)
var step_usec: int = 0
var pulse_px: int = 0  ## pixels of the pulse last tick (tests)

var _pts: PackedVector2Array = PackedVector2Array()
var _wind: Vector2 = Vector2(-1.0, -0.4).normalized()
var _t: int = 0
var _face: int = 1
var _fresh: bool = true
var _flare: int = 0
var _spark: int = 0
var _curl_sign: float = 1.0
var _pulse: int = 0
var _prev_eye: Vector2 = Vector2.INF
var flipping: bool = false  ## Run 18 B: the double jump's flip is on screen (tests)
var _fp: PackedVector2Array = PackedVector2Array()
var _fc: PackedColorArray = PackedColorArray()
var _bp: PackedVector2Array = PackedVector2Array()
var _bc: PackedColorArray = PackedColorArray()


static func register_f2() -> void:
	F2Tunables.add_toggle("FX", ROW, "EYE TRAIL", "ON (Run 16, GG: no aura on the body, only a glow trail coming off his eye): his eye is lit (a small opal core) and a near-white, silver ribbon streams from it behind his head: short at rest, long on a dash or a fall, opposite to his motion, always curved. Always on, whatever he wears. OFF: none", true)
	F2Tunables.add_number("FX", LEN_ROW, "EYE TRAIL LENGTH", "Run 16: how long the eye trail is. x1 = 12 px at rest and 18 px on a run (the first 7 are behind his head), 36 px on a dash or a fall", 0.5, 2.0, 0.25, 1.0)
	F2Tunables.add_toggle("FX", OPAL_ROW, "EYE OPAL CYCLE", "ON (Run 18, GG: more colours that shift, a real glow): his eye is one centred pixel with a stepped ring, cycling silver-white, cyan, violet, rose (never gold); the trail's tint follows; the centre glows (HDR). OFF: Run 16's silver 2 x 2 eye", true)
	F2Tunables.add_toggle("FX", LIGHT_ROW, "EYE LIGHT", "ON (Run 18): a small light in the eye's hue touches his face. OFF: none", true)
	F2Tunables.add_toggle("FX", INSIDE_ROW, "EYE GLOW INSIDE THE HEAD", "ON (Run 19, GG: no big banded glow behind the head): the eye is one centred pixel in the opal hue and its glow is drawn on his own head (the pixels round the eye lean toward the hue), never outside the head's outline; no light on the wall, nothing for the bloom. OFF: Run 18's bloom, face light and outer ring behind him", true)
	F2Tunables.add_number("FX", SHEEN_ROW, "EYE TRAIL SHEEN", "Run 16: how strong the opal sheen on the ribbon's edge is (a pale rose and a pale mint step). 1 barely there, 2 faint (default), 3 clear, 4 strongest. It always reads white", 1.0, 4.0, 1.0, 2.0)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func opal_on() -> bool:
	return F2Tunables.get_b(OPAL_ROW, true)


static func inside_on() -> bool:
	return F2Tunables.get_b(INSIDE_ROW, true)


static var _img_cache: Dictionary = {}  ## atlas texture instance id -> its Image (read once)


## The colour of HIS DRAWING at world pixel `p` (the body sprite on screen), alpha 0 off the drawing. Run 19 B: the eye's glow is only ever
## drawn on these pixels, so it stays inside his head's outline.
func drawing_px(p: Vector2i) -> Color:
	var v: Variant = hero.get(&"visual")
	if not (v is Node):
		return Color(0, 0, 0, 0)
	var spr: Variant = (v as Node).get(&"sprite")
	if not (spr is AnimatedSprite2D):
		return Color(0, 0, 0, 0)
	var s: AnimatedSprite2D = spr as AnimatedSprite2D
	if s.sprite_frames == null or not s.visible or not s.sprite_frames.has_animation(s.animation):
		return Color(0, 0, 0, 0)
	var tex: Texture2D = s.sprite_frames.get_frame_texture(s.animation, s.frame)
	if tex == null:
		return Color(0, 0, 0, 0)
	var region: Rect2 = Rect2(Vector2.ZERO, tex.get_size())
	var src: Texture2D = tex
	if tex is AtlasTexture:
		region = (tex as AtlasTexture).region
		src = (tex as AtlasTexture).atlas
	if src == null:
		return Color(0, 0, 0, 0)
	var key: int = src.get_instance_id()
	if not _img_cache.has(key):
		var im: Image = src.get_image()
		if im != null and im.is_compressed():
			im.decompress()
		_img_cache[key] = im
	var img: Image = _img_cache[key] as Image
	if img == null:
		return Color(0, 0, 0, 0)
	var size: Vector2 = region.size
	var vis_pos: Vector2 = (v as Node2D).global_position if v is Node2D else hero.global_position
	var tl: Vector2 = vis_pos + s.position + s.offset - (size * 0.5 if s.centered else Vector2.ZERO)
	var lx: int = p.x - int(roundf(tl.x))
	var ly: int = p.y - int(roundf(tl.y))
	if lx < 0 or ly < 0 or lx >= int(size.x) or ly >= int(size.y):
		return Color(0, 0, 0, 0)
	if s.flip_h:
		lx = int(size.x) - 1 - lx
	var ix: int = int(region.position.x) + lx
	var iy: int = int(region.position.y) + ly
	if ix < 0 or iy < 0 or ix >= img.get_width() or iy >= img.get_height():
		return Color(0, 0, 0, 0)
	return img.get_pixel(ix, iy)


## The opal hue at tick t: [centre, arms, ring] (silver-white when the cycle is off). `ring` 0 centre .. 2 ring: the outer rings change later.
static func opal_at(t: int, ring: int = 0) -> Array:
	if not opal_on():
		return OPAL[0]
	var k: int = posmod((t - ring * 2) / HUE_F, OPAL.size())
	return OPAL[k]


static func sheen() -> int:
	return clampi(int(roundf(F2Tunables.get_f(SHEEN_ROW, 2.0))), 1, 4)


static func of(h: Node2D) -> EyeTrail:
	if h == null or not is_instance_valid(h):
		return null
	return h.get_node_or_null(^"EyeTrail") as EyeTrail


static func attach(h: Node2D) -> EyeTrail:
	if h == null or not is_instance_valid(h):
		return null
	var e: EyeTrail = of(h)
	if e == null:
		e = EyeTrail.new()
		e.name = "EyeTrail"
		e.hero = h
		h.add_child(e)
	return e


## True while a lit eye trail is on him (the run's violet after-images stand down: GG, J14: "not the sprint trail").
static func burning(h: Node2D) -> bool:
	var e: EyeTrail = of(h)
	return e != null and e.lit and on()


func _ready() -> void:
	# The F2 rows are registered by AccessoryFx with the hero's other FX rows, in the same tick he is made. Registering them here (this node is
	# attached a tick later) put an FX page back after a test had cleared the menu (tests/a1_f2_tabs_test.gd, the lead's full gate on Build 1).
	top_level = true  # world coordinates
	global_position = Vector2.ZERO
	z_index = -3  # this node: the ribbon, behind both body layers and the wing layer (-2)
	material = LightRoom.emissive_material()  # unshaded: no room darkness dims it, it never blooms into a blob
	light_mask = 0
	front = Node2D.new()
	front.name = "Front"
	front.z_index = 5  # relative: +2, in front of his body and his weapon layer: his lit eye
	front.material = material
	front.light_mask = 0
	front.draw.connect(_draw_front)
	add_child(front)
	process_physics_priority = 20  # after the hero and the room have placed him this tick
	_pts.resize(N)
	light = PointLight2D.new()
	light.name = "EyeLight"
	light.texture = _light_texture()
	light.energy = LIGHT_ENERGY
	light.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	light.shadow_enabled = false
	add_child(light)


## A small stepped round (3 rings, whole pixels, no smooth falloff): the eye's light on his face and the wall right behind his head.
static func _light_texture() -> Texture2D:
	var img: Image = Image.create(LIGHT_PX, LIGHT_PX, false, Image.FORMAT_RGBA8)
	var c: float = float(LIGHT_PX) * 0.5 - 0.5
	for y: int in LIGHT_PX:
		for x: int in LIGHT_PX:
			var d: float = Vector2(float(x) - c, float(y) - c).length() / (float(LIGHT_PX) * 0.5)
			var v: float = 1.0 if d < 0.3 else (0.55 if d < 0.6 else (0.22 if d < 0.95 else 0.0))
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, v))
	return ImageTexture.create_from_image(img)


## Lights the eye (the awakening) in three steps: it was dark; a spark (one white pixel, SPARK_F ticks); then the full opal core, with one
## small pulse (`with_pulse`) and a flare of the ribbon (long for FLARE_F ticks, then its usual length).
func ignite(with_pulse: bool = true) -> void:
	lit = true
	_fresh = true
	_spark = SPARK_F
	_flare = FLARE_F + SPARK_F
	_pulse = PULSE_F if with_pulse else 0


## True while only the spark shows (the ribbon and the full core come after it).
func sparking() -> bool:
	return _spark > 0


## The eye of the drawing on screen, world px (the socket pixel's top-left corner).
func eye_world() -> Vector2:
	_face = int(hero.get(&"facing")) if hero.get(&"facing") != null else 1
	var v: Variant = hero.get(&"visual")
	from_socket = false
	if v is Node and (v as Node).has_method(&"gear_socket"):
		var vis: Node = v as Node
		var spr: Variant = vis.get(&"sprite")
		var drawn_face: int = _face
		if spr is AnimatedSprite2D:
			drawn_face = -1 if (spr as AnimatedSprite2D).flip_h else 1  # the way the DRAWING faces (an aimed attack can face the mouse)
		var p: Vector2 = vis.call(&"gear_socket", &"eye") as Vector2
		if p == Vector2.INF:  # a drawing with a head but no eye of its own (the Run 15 tumble, lane B's sockets): 4 px from the crown toward his back
			var head: Vector2 = vis.call(&"gear_socket", &"head") as Vector2
			var back: Vector2 = vis.call(&"gear_socket", &"back") as Vector2
			if head != Vector2.INF and back != Vector2.INF and head.distance_to(back) > 1.0:
				p = (head + (back - head).normalized() * 4.0).round()
		if p != Vector2.INF:
			from_socket = true
			_face = drawn_face
			return (hero.global_position + p).round()
	return (hero.global_position + Vector2(FALLBACK_OFF.x * float(_face), FALLBACK_OFF.y)).round()


## How fast he is going as the player sees it (px/s): his own velocity, plus the Fall's scroll while he is in the air there.
func apparent_velocity() -> Vector2:
	var vel: Vector2 = (hero as CharacterBody2D).velocity if hero is CharacterBody2D else Vector2.ZERO
	if hero.get(&"fall_frame") != null and hero is CharacterBody2D and not (hero as CharacterBody2D).is_on_floor():
		vel.y += FALL_FRAME_SPEED
	return vel


## Its length at `speed` px/s. On the ground (and not dashing) it is never longer than RUN_PX.
func target_length(speed: float, dashing: bool, grounded: bool = false) -> float:
	var l: float = REST_PX + (RUN_PX - REST_PX) * clampf(speed / RUN_SPEED, 0.0, 1.0)
	l += (MAX_PX - RUN_PX) * smoothstep(RUN_SPEED, FAST_SPEED, speed)
	if dashing:
		l = MAX_PX
	elif grounded:
		l = minf(l, RUN_PX)
	return l * clampf(F2Tunables.get_f(LEN_ROW, 1.0), 0.5, 2.0)


func _physics_process(_delta: float) -> void:
	var t0: int = Time.get_ticks_usec()
	_t += 1
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
		queue_free()
		return
	global_position = Vector2.ZERO
	var dashing: bool = hero.get(&"state") == &"dash"
	var showing: bool = lit and on() and Kit.has(&"glow") and (hero.visible or dashing)  # Run 30 S: no glow before the awakening  # a blink dash hides him for a few ticks: the trail stays
	visible = showing
	if not showing:
		_fresh = true
		if light != null:
			light.visible = false
		drawn_px = 0
		behind_px = 0
		front_px = 0
		return
	eye = eye_world()
	var grounded: bool = hero is CharacterBody2D and (hero as CharacterBody2D).is_on_floor() and not dashing
	var vel: Vector2 = Vector2.ZERO if still else apparent_velocity()
	var rising: bool = vel.y < -30.0
	if rising:
		vel.y = 0.0  # pass 3: a rising jump is not a fall: its length and lean come from his run alone (it was a long slash down his back)
	var speed: float = vel.length()
	var falling: bool = hero.get(&"fall_frame") != null and vel.y > 200.0
	var want: float = target_length(speed, dashing, grounded or rising)
	if _spark > 0:
		_spark -= 1
		want = 0.0
	elif _flare > 0:
		_flare -= 1
		want = maxf(want, MAX_PX * (0.6 + 0.4 * float(_flare) / float(FLARE_F)))
	if still and _spark <= 0:
		want = maxf(want, MAX_PX * 0.7)  # the awakening: a long ribbon that waves behind his head while nothing else moves
	length_px = lerpf(length_px, want, 0.3 if want > length_px else 0.1)
	# which way it streams: against his motion; at rest back and up, like a flame's tip
	var dir: Vector2 = -vel / speed if speed > 30.0 else Vector2(-float(_face), -0.8).normalized()
	if dir.x * float(_face) > 0.0:  # he backs away from where he looks: straight up off his head, never out in front of his face
		dir = Vector2(0.0, minf(dir.y, -0.4)).normalized()
	elif dir.y > 0.3:  # he is carried up (a slab, an updraft): it hangs down BEHIND his head
		dir = Vector2(minf(dir.x * float(_face), -0.8) * float(_face), dir.y * 0.6).normalized()
	if rising:  # a jump: back from the eye with a slight droop, behind his head and neck
		dir = Vector2(dir.x if absf(dir.x) > 0.2 else -float(_face), 0.3).normalized()
	elif falling:  # the Fall: straight up read as a rope; it leans back off his eye. (Pass 7: 0.55 laid it down behind his level body, where
		# little of it showed; 0.3 is pass 4's, the one the lead called the look. In a head-down dive it then runs up behind his torso.)
		dir = Vector2(dir.x - 0.3 * float(_face), dir.y).normalized()
	# Run 18 B (the lead's Run 17 double-jump check: "the weapon layer keeps its angle while the body turns" was this ribbon: during the flip it
	# stuck straight back off his eye like a blade). In the flip it trails the EYE's own path (the eye circles with the body), it is never longer
	# than a run's, and it lags (not stiff), so it curls round with the turn.
	flipping = _in_flip()
	var eye_v: Vector2 = (eye - _prev_eye) if _prev_eye != Vector2.INF else Vector2.ZERO
	_prev_eye = eye
	if flipping:
		length_px = minf(length_px, RUN_PX)
		if eye_v.length() > 0.5:
			dir = -eye_v.normalized()
	var blend: Vector2 = _wind.lerp(dir, 0.6 if flipping else 0.3)
	_wind = blend.normalized() if blend.length() > 0.01 else dir
	if _fresh or eye.distance_to(_pts[0]) > 56.0:  # a door, a respawn: no line across the room
		_fresh = false
		for i: int in N:
			_pts[i] = eye
	var seg: float = maxf(0.3, length_px / float(N - 1))
	var perp: Vector2 = Vector2(-_wind.y, _wind.x)
	# always curved: the tail turns off the stream's line toward "up and back" (a flame's tip), more the further along it is
	# (pass 6: picked by "up and back" it flipped to the FRONT on a drop, where the two sides tie: it turns toward his back whenever the stream
	# has a side that is his back, and up only when the stream runs level)
	# Which side it curls to. At rest (and in the awakening's close-up) UP: it stays above him. Moving: the side nearer "back and a little up",
	# with a dead band, so it keeps its side while the stream turns through the tie (pass 9: picked afresh each tick it flipped sides in the
	# middle of a drop, and went straight for a tick or two on the way).
	if speed < 30.0:
		_curl_sign = 1.0 if perp.y < 0.0 else -1.0
	else:
		var pref: float = perp.dot(Vector2(-float(_face), -0.6))
		if pref > 0.25:
			_curl_sign = 1.0
		elif pref < -0.25:
			_curl_sign = -1.0
	var curl_dir: Vector2 = perp * _curl_sign
	var sway: float = (0.5 if still else 0.34) if speed < 30.0 else (0.45 if falling else 0.22)
	var stiff: bool = (rising or grounded) and not flipping  # on the ground and in a jump it follows him closely: never longer than its length
	_pts[0] = eye
	for i: int in range(1, N):
		var k: float = float(i) / float(N - 1)
		# In the Fall his body lies level behind his head: a strong curl took the ribbon back down behind it (pass 6: 12 px showed of 36). There it
		# rises off his head and leans back only a little; in a room's drop it curls more (a straight one read as an antenna).
		var curl_k: float = CURL * (1.0 if stiff else (0.55 if falling else 1.5))
		var d: Vector2 = (_wind + curl_dir * curl_k * k * k + perp * sin(float(_t) * 0.085 - float(i) * 0.5) * sway * k).normalized()
		var to: Vector2 = _pts[i - 1] + d * seg
		# pass 5: in the air it lagged so far behind him that the lag pulled it straight (a 20 px antenna on a drop): it follows closer and curls more there
		var p: Vector2 = _pts[i].lerp(to, 0.9 if stiff else 0.92)  # pass 6: 0.75 still let a fast drop pull it straight (1.3 px off its chord at 27 px)
		var off: Vector2 = p - _pts[i - 1]
		var far: float = seg * (1.05 if stiff else 1.1)
		if off.length() > far:  # never longer than about 1.1 x its length, however fast he goes: a streak, not a laser
			p = _pts[i - 1] + off / off.length() * far
		_pts[i] = p
	_build()
	if _pulse > 0 and _spark <= 0:
		_pulse -= 1
	queue_redraw()
	front.queue_redraw()
	step_usec = Time.get_ticks_usec() - t0


## Run 18 B: true while the double jump's flip drawing is on screen.
func _in_flip() -> bool:
	var v: Variant = hero.get(&"visual")
	if v is Node:
		var spr: Variant = (v as Node).get(&"sprite")
		if spr is AnimatedSprite2D:
			var a: StringName = (spr as AnimatedSprite2D).animation
			return a == &"double_jump" and (spr as AnimatedSprite2D).frame < 6
	return false


## A pixel on his face: the cheek below and in front of the eye, and the brow pixels straight in front of it.
func _on_face(p: Vector2i) -> bool:
	var fx: int = (p.x - int(eye.x)) * _face
	var dy: int = p.y - int(eye.y)
	return fx >= 0 and fx <= 4 and dy >= 1 and dy <= 5 or (fx >= 1 and fx <= 3 and dy == 0)


## How wide the ribbon is `s` px along it, when it is `total` px long: thin at its root, swelling behind his head, a thin tail.
## `bold` (the awakening's close-up, an ignite flare): 2 px from its root.
static func width_at(s: float, total: float, bold: bool = false) -> int:
	if s < (2.0 if bold else ROOT_PX):
		return 1
	if total >= 24.0 and s >= 8.0 and s < total * 0.5:
		return 3
	if total >= 9.0 and s < total * 0.7:
		return 2
	return 1


## The largest distance (px) of a chain point from the straight line eye -> tip: how curved it is (tests).
func curve_px() -> float:
	var a: Vector2 = _pts[0]
	var b: Vector2 = _pts[N - 1]
	var ab: Vector2 = b - a
	if ab.length() < 1.0:
		return 0.0
	var worst: float = 0.0
	for i: int in range(1, N - 1):
		worst = maxf(worst, absf(ab.cross(_pts[i] - a)) / ab.length())
	return worst


## Run 19 B: the lit eye with its glow drawn on his head. The centre pixel and its 4 arms in the hue (never over 1.0); rings 2 and 3 (out
## to 3 px) are HIS OWN head pixels leaned toward the hue (ring 3 dithered, breathing). A pixel off his drawing is never touched: no light.
func _build_inside(eye_i: Vector2i, seen: Dictionary) -> void:
	hue = posmod(_t / HUE_F, OPAL.size())
	if light != null:
		light.visible = false
	for oy: int in range(-3, 4):
		for ox: int in range(-3, 4):
			var r: int = absi(ox) + absi(oy)
			if r > 3:
				continue
			var pp: Vector2i = eye_i + Vector2i(ox, oy)
			var hc: Array = opal_at(_t, mini(r, 2))
			var col: Color
			var under: Color = drawing_px(pp) if r > 0 else Color.WHITE
			if under.a < 0.5:
				continue  # off his drawing: the glow never leaves the head
			if r == 0:
				col = hc[0] as Color
			elif r == 1:
				col = hc[1] as Color
			else:
				if r == 3 and BAYER4[(pp.y & 3) * 4 + (pp.x & 3)] >= 8 + ((_t / 6) % 2) * 2:
					continue  # the outer ring: an ordered dither that breathes a step
				col = under.lerp(hc[1] as Color, INSIDE_LEAN[r])
			col = Color(minf(col.r, 1.0), minf(col.g, 1.0), minf(col.b, 1.0), 1.0)
			seen[pp] = true
			_fp.append(Vector2(pp))
			_fc.append(col)


## The pixels of this tick: the ribbon (all of it behind him) and his lit eye (in front).
func _build() -> void:
	_fp.clear()
	_fc.clear()
	_bp.clear()
	_bc.clear()
	face_px = 0
	pulse_px = 0
	var amt: float = STRENGTHS[sheen() - 1]
	var seen: Dictionary = {}
	var eye_i: Vector2i = Vector2i(int(eye.x), int(eye.y))
	if _spark > 0:  # step 2 of the ignition: a spark, one pure white pixel on his eye
		if light != null:
			light.visible = false
		_fp.append(Vector2(eye_i))
		_fc.append(CORE_WHITE)
		front_px = 1
		behind_px = 0
		drawn_px = 1
		return
	if opal_on() and inside_on():
		_build_inside(eye_i, seen)
	elif opal_on():
		# Run 18 B: centred on the eye pixel: the centre (HDR, the glow blooms it), its 4 neighbours, the 4 diagonals and a 2 px plus as a
		# dithered ring, each ring in its own step of the hue (the change runs from the centre out)
		hue = posmod(_t / HUE_F, OPAL.size())
		var rings: Array = [[Vector2i(0, 0)], [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)],
			[Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]]
		for r: int in rings.size():
			var hc: Array = opal_at(_t, r)
			for q: Variant in rings[r]:
				var o: Vector2i = q as Vector2i
				if r == 2 and (o.x + o.y + _t / 4) % 2 != 0 and absi(o.x) + absi(o.y) == 2 and o.x != 0 and o.y != 0:
					continue  # the diagonals flicker in a 2-step dither: the glow breathes, it never blinks
				var pp: Vector2i = eye_i + o
				seen[pp] = true
				var col: Color = (hc[0] as Color) * HDR_K if r == 0 else ((hc[1] as Color) * ARM_K if r == 1 else hc[2] as Color)
				col.a = 1.0
				if r == 2:  # the outer ring glows BEHIND him: round his head's edge, never a bar across his cap or face
					_bp.append(Vector2(pp))
					_bc.append(col)
				else:
					_fp.append(Vector2(pp))
					_fc.append(col)
		if light != null:
			light.visible = F2Tunables.get_b(LIGHT_ROW, true)
			light.global_position = Vector2(eye_i) + Vector2(0.5, 0.5)
			light.color = opal_at(_t, 1)[1] as Color
	else:
		if light != null:
			light.visible = false
		# his lit eye: 2 x 2, ON his eye in the dark band over his cheek (never the cheek row below): the eye and the pixel in front of it pure
		# white, the two above them a pale opal (rose, mint)
		var core: Array[Vector2i] = [Vector2i(0, 0), Vector2i(_face, 0), Vector2i(0, -1), Vector2i(_face, -1)]
		var core_col: Array[Color] = [CORE_WHITE, CORE_WHITE, WHITE_CORE.lerp(SHEEN[0], amt * 0.7), WHITE_CORE.lerp(SHEEN[1], amt * 0.7)]
		for ci: int in core.size():
			seen[eye_i + core[ci]] = true
			_fp.append(Vector2(eye_i + core[ci]))
			_fc.append(core_col[ci])
	if _pulse > 0:
		var k: int = PULSE_F - _pulse
		var hx: int = GLINT[clampi(k, 0, GLINT.size() - 1)]
		var vy: int = hx / 2
		for dx: int in range(-hx, hx + 1):  # the glint: a thin bar through the eye ...
			_pulse_px(eye_i + Vector2i(dx, 0), WHITE_CORE if absi(dx) * 5 <= hx * 3 else SILVER_HI, seen)
		for dy: int in range(-vy, vy + 1):  # ... and a shorter one across it
			_pulse_px(eye_i + Vector2i(0, dy), WHITE_CORE if absi(dy) * 5 <= vy * 3 else SILVER_HI, seen)
		var r: int = 2 + (k * 2) / 5
		if k >= 1 and r <= PULSE_R:  # the outline: 1 px, a square on its corner, a checker in its last third
			for dx2: int in range(-r, r + 1):
				for sy: int in [-1, 1]:
					var q: Vector2i = eye_i + Vector2i(dx2, sy * (r - absi(dx2)))
					if r > PULSE_R * 2 / 3 and (q.x + q.y) % 2 == 0:
						continue
					_pulse_px(q, SILVER_HI if r <= PULSE_R * 2 / 3 else SILVER, seen)
	front_px = _fp.size()
	var total: float = 0.0
	for i: int in N - 1:
		total += _pts[i].round().distance_to(_pts[i + 1].round())
	if total < 2.0:
		behind_px = 0
		drawn_px = front_px
		return
	var bold: bool = still or _flare > 0
	var s: float = 0.0
	for i: int in N - 1:
		var a: Vector2 = _pts[i].round()
		var b: Vector2 = _pts[i + 1].round()
		var seg_len: float = a.distance_to(b)
		var steps: int = maxi(1, int(maxf(absf(b.x - a.x), absf(b.y - a.y))))
		var flat: bool = absf(b.x - a.x) >= absf(b.y - a.y)
		for st: int in steps:
			var here: float = s + seg_len * float(st) / float(steps)
			var u: float = here / total  # 0 at the eye .. 1 at the tip
			var c: Vector2 = (a + (b - a) * (float(st) / float(steps))).round()
			var wide: int = width_at(here, total, bold)
			for w: int in wide:
				# the extra rows sit on the ribbon's upper / back side first, then the other side
				var o2: int = 0 if w == 0 else (-1 if w == 1 else 1)
				var p: Vector2i = Vector2i(int(c.x), int(c.y) + o2) if flat else Vector2i(int(c.x) - o2 * _face, int(c.y))
				if seen.has(p):
					continue
				seen[p] = true
				if _on_face(p):
					face_px += 1
					continue
				var bay: int = BAYER4[(p.y & 3) * 4 + (p.x & 3)]
				if u > 0.9 and bay >= 5:  # the tip: about a third of the pixels
					continue
				if u > 0.75 and u <= 0.9 and (p.x + p.y) % 2 == 0:  # before it: a checker
					continue
				var col: Color = WHITE_CORE if u < 0.4 else (SILVER_HI if u < 0.68 else SILVER)
				# the opal sheen: on the ribbon's edge rows and on its thin tail, never on its white middle
				var tinted: bool = (w > 0) or (wide == 1 and here >= ROOT_PX and u > 0.5)
				if tinted:
					var band: int = int(floorf((here + float(_t) * DRIFT) / BAND_PX)) % 2
					if opal_on():  # Run 18 B: the edge takes the eye's hue, a beat behind along the ribbon (the far end changes last)
						var hc2: Array = opal_at(_t - int(u * 24.0), 1)
						col = SILVER_HI.lerp((hc2[1] as Color) if band == 0 else (hc2[2] as Color), clampf(amt * 1.6, 0.0, 0.85))
					else:
						col = SILVER_HI.lerp(SHEEN[band], amt)
				_bp.append(Vector2(p))
				_bc.append(col)
		s += seg_len
	behind_px = _bp.size()
	drawn_px = _fp.size() + _bp.size()


func _pulse_px(p: Vector2i, c: Color, seen: Dictionary) -> void:
	if seen.has(p):
		return
	seen[p] = true
	_fp.append(Vector2(p))
	_fc.append(c)
	pulse_px += 1


func _draw() -> void:
	for i: int in _bp.size():
		draw_rect(Rect2(_bp[i], Vector2.ONE), _bc[i])


func _draw_front() -> void:
	for i: int in _fp.size():
		front.draw_rect(Rect2(_fp[i], Vector2.ONE), _fc[i])
