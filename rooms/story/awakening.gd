extends StoryScene
## Run 28 O, beat 7 (docs/goal28/OPENING.md): the fall into the gorge = the awakening. An opening-only scene (the finale's opening.gd is
## never touched): the bridge's fall continues (Story.drop_at: the same screen spot), the gorge's walls rise past, he steers (drift only).
## Then time stops IN the fall (the hush: the walls and the rain hold, only Desire and his eye move): Desire, in its old design
## (assets/story/desire_old/, the Night 02 sprite redrawn: white hair, open ivory halo arc, black robe, wine stole, opal eyes; never gold),
## rises under him: first its HAND (a close insert, <= 120 px: assets/story/desire_old/desire_hand.png, pale and slender, never the clawed
## Run 15 hand) rises from the glow below and he comes to rest on its palm; the hand dithers away as the whole of Desire rises behind him.
## Its offer (awaken_1, awaken_2: 4-6 s, readable in one still), the pick (awaken_pick + the three selves, 1/2/3: 4-6 s at
## least), the power ignites (his eye), the fall resumes, and lane W's Forest takes him (Story.to_forest). Esc skips to the pick.

const DESIRE_PNG: String = "res://assets/story/desire_old/desire_old_idle.png"
const BOX: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)
const GORGE: Color = Color("130f1c")
const WALL: Color = Color("1f1a2c")
const WALL_LIT: Color = Color("2e2742")
const STEER_F: int = 210  ## he steers this long before the hush
const RISE_F: int = 70  ## Desire rises into the shot
const OFFER_S: float = 5.0  ## each offer line holds this long (GG: 4-6 s, impossible to miss)
const PICK_MIN_F: int = 300  ## the pick stands at least 5 s
const PICK_MAX_F: int = 1800  ## a person who picks nothing: the one under the cursor after 30 s
const IGNITE_HOLD_F: int = 70
const RESUME_F: int = 70  ## the fall resumes this long before the Forest
const SCROLL_PX: int = 2  ## the walls rise past this many px a tick while he falls (lane W's 1024 px strip, never wrapped: any loop showed its seam)
const HAND_PNG: String = "res://assets/story/desire_old/desire_hand_idle.png"  ## the hand + forearm cropped to 120 px (<= 1/3 of the screen), 3 idle drawings (tools/r28/o_catch.py)
const GIANT_PNG: String = "res://assets/story/desire_old/desire_giant.png"  ## Desire's old design as the GIANT behind him in the haze: the hand's owner, one scale (the critic: never a small Desire rising through a big arm)
const HAND_TOP_Y: float = 262.0  ## the hand's top when it holds him (62 px drawn: ~1.5x him; the Ichor glow band below covers its cut)
const ICHOR: Array[Color] = [Color(0.07, 0.022, 0.012), Color(0.045, 0.014, 0.008), Color(0.025, 0.008, 0.004)]  ## the Forest's Ichor far below: added light, dim (below danger), red-amber, never gold
const UNDER_RIM: Color = Color("8a4632")  ## its warm rim on the undersides of the hand and of him
const HANG_X: Vector2 = Vector2(212.0, 236.0)  ## he is caught left of the shaft's middle: the three selves stand to his right, clear of the walls (x 188-430)
const HAND_IDLE: Array[int] = [0, 1, 0, 2]  ## the hand's idle: A, fingertips relax, A, fingers curl (40 ticks each)
const HAND_PALM: Vector2 = Vector2(54.0, 13.0)  ## the palm's top in the hand drawing: his feet rest here
const HAND_RISE_F: int = 60  ## the hand rises into the hush
const LIE_DY: float = 12.0  ## his origin sits this far under the palm's top: lying in the fall pose, his body rests ON it (the strip: he floated ~12 px above)
const HAND_HOLD_F: int = 180  ## he lies in it, the world still (3 s: the catch reads in a still, the critic)
const HAND_OUT_F: int = 32  ## it dithers away (16 steps) as Desire rises behind
const GORGE_DIR: String = "res://art/arenas/gorge/"
const GORGE_CLEAN: String = "res://assets/cutscenes/opening/gorge_mid_clean.png"  ## lane W's mid walls with their checker bands made solid steps (tools/r28/o_gorge_clean.py)
const LOOP_DIR: String = "res://assets/cutscenes/opening/"  ## lane W's far / mid strips + their vertical mirror below (made offline): a seamless 2048 px loop (the 1024 strips' top and bottom rows differ: a hard seam showed)  ## lane W's gorge: far (0.5 of the fall), mid (1.0), bottom (the Forest far below)

var frame: FallFrame = FallFrame.new()
var desire: Sprite2D = null
var pick_view: ClassPickView = null
var stage: StringName = &"steer"
var stage_f: int = 0
var picked: StringName = &""
var beats: Array[String] = []
var done: bool = false
var _walls: Node2D = null
var _scroll: int = 0
var _desire_to: Vector2 = Vector2.ZERO
var _desire_from: Vector2 = Vector2.ZERO
var _hang_at: Vector2 = Vector2.ZERO
var hand: Sprite2D = null
var _hand_from: Vector2 = Vector2.ZERO
var _hand_to: Vector2 = Vector2.ZERO
var _hand_mat: ShaderMaterial = null
var _gorge_tiles: Array[Array] = []  ## [sprite, speed, tile height]
var _fall_px: float = 0.0
var _desire_mat: ShaderMaterial = null
var _pick_fade_f: int = -1
var _bottom: Sprite2D = null  ## lane W's gorge bottom (the dying Forest far below): it rises into view as the fall resumes


func _ready() -> void:
	_warm_forest()
	_build_gorge()
	var at: Vector2 = Story.drop_at if Story.drop_at != Vector2.INF else Vector2(320.0, 150.0)
	StoryInk.focus_open = Vector2(320.0, 150.0)  # the ink opens on the shaft's middle: the gorge reads as it opens (the critic: a blob over black at his drop point)
	build_hero(at, 1)
	hide_hud(hero)
	hero.kill_y = 100000.0
	hero.velocity = Story.drop_v
	hero.set_state(&"air")
	frame.name = "FallFrame"
	add_child(frame)
	frame.attach(hero, BOX)
	frame.infinite_life = true
	for v: StringName in [&"attack", &"parry", &"grapple", &"dash", &"flare", &"skill"]:
		frame.off_verbs[v] = true
	frame.hold_clip(&"fall_tumble", STEER_F)
	build_camera(Vector2(320.0, 180.0))
	hero.input.set_lock(LOCK, Story.botting())  # he steers (drift only); a walk's bot just falls
	Story.drop_at = Vector2.INF
	Story.drop_v = Vector2.ZERO
	if ResourceLoader.exists(HAND_PNG):
		hand = Sprite2D.new()
		hand.name = "DesireHand"
		hand.texture = load(HAND_PNG) as Texture2D
		hand.hframes = 3
		hand.centered = false
		hand.material = _under_rim()
		hand.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hand.visible = false
		add_child(hand)
		move_child(hand, hero.get_index())
		var mist: Node2D = _ichor_mist()
		add_child(mist)
		move_child(mist, hero.get_index())  # over the hand's cut, under him
	if ResourceLoader.exists(GIANT_PNG) or ResourceLoader.exists(DESIRE_PNG):
		desire = Sprite2D.new()
		desire.name = "DesireOld"
		desire.texture = load(GIANT_PNG if ResourceLoader.exists(GIANT_PNG) else DESIRE_PNG) as Texture2D
		desire.centered = false
		desire.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		desire.visible = false
		add_child(desire)
		move_child(desire, hero.get_index())  # behind him: he falls toward it


## Lane W: the Forest's scene, art strips and first chunks are requested on threads now (ForestRoute.warm), so the landing frame is light.
func _warm_forest() -> void:
	var p: String = "res://game/world/forest/forest_route.gd"
	if not ResourceLoader.exists(p):
		return
	var s: Script = load(p) as Script
	for m: Dictionary in s.get_script_method_list():
		if str(m.get("name", "")) == "warm":
			s.call(&"warm")
			return


## Lane W's gorge (art/arenas/gorge: far + mid tile vertically at 1024 and scroll up at 0.5 / 1.0 of the fall; bottom = the Forest far
## below, at the end), else a dark shaft with two ragged walls.
func _build_gorge() -> void:
	_build_glow()
	if ResourceLoader.exists(GORGE_DIR + "mid.png"):
		var gl: CanvasLayer = CanvasLayer.new()
		gl.name = "Gorge"
		gl.layer = -90
		add_child(gl)
		var dark: ColorRect = ColorRect.new()  # the shaft's depth: one dark tone (the far strip's dither bands and its mirror seam read as mesh)
		dark.color = GORGE
		dark.size = Vector2(640.0, 360.0)
		dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gl.add_child(dark)
		for spec: Array in [["mid", 1.0]]:
			var tex: Texture2D = load(GORGE_CLEAN if ResourceLoader.exists(GORGE_CLEAN) else GORGE_DIR + "%s.png" % String(spec[0])) as Texture2D
			for k: int in 1:
				var sp: Sprite2D = Sprite2D.new()
				sp.name = "%s_%d" % [spec[0], k]
				sp.texture = tex
				sp.centered = false
				sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				sp.position = Vector2(0.0, float(k * tex.get_height()))
				gl.add_child(sp)
				_gorge_tiles.append([sp, float(spec[1]), float(tex.get_height()), k])
		if false and ResourceLoader.exists(GORGE_DIR + "bottom.png"):  # (the critic: a mirrored forest tile on a straight seam: dropped; ink takes him)
			_bottom = Sprite2D.new()
			_bottom.name = "bottom"
			_bottom.texture = load(GORGE_DIR + "bottom.png") as Texture2D
			_bottom.centered = false
			_bottom.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_bottom.position = Vector2(0.0, 360.0)
			gl.add_child(_bottom)
			_bottom.add_child(_ledge())  # a dark ragged ledge over the bottom's straight top edge (the critic: a straight edge onto the forest)
		return
	_build_gorge_placeholder()


## A dark rock ledge, ragged on both edges (a random walk, whole px, two tones), laid over the gorge bottom's straight top edge.
func _ledge() -> Sprite2D:
	var img: Image = Image.create(640, 28, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2828
	var top: int = 8
	var bot: int = 22
	for x: int in 640:
		top = clampi(top + rng.randi_range(-1, 1), 2, 12)
		bot = clampi(bot + rng.randi_range(-1, 1), 16, 27)
		for y: int in range(top, bot):
			img.set_pixel(x, y, Color("1a1526") if y > top + 1 else Color("2e2742"))
	var s: Sprite2D = Sprite2D.new()
	s.name = "Ledge"
	s.texture = ImageTexture.create_from_image(img)
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = Vector2(0.0, -14.0)
	return s


## The gorge lit from below (the critic: a flat black void): the Forest's Ichor far down as three flat bands of ADDED red-amber light
## with ragged tops (whole px, stepped, no dither) over the walls and the shaft's bottom, plus a few bridge splinters falling with him.
func _build_glow() -> void:
	var gl: CanvasLayer = CanvasLayer.new()
	gl.name = "IchorGlow"
	gl.layer = -80
	add_child(gl)
	var add: CanvasItemMaterial = CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1712
	var tops: Array[float] = [322.0, 292.0, 258.0]
	for b: int in 3:
		var pts: PackedVector2Array = PackedVector2Array([Vector2(0.0, 360.0)])
		var y: float = tops[b]
		for x: int in range(0, 648, 8):
			y = clampf(y + float(rng.randi_range(-3, 3)), tops[b] - 10.0, tops[b] + 10.0)
			pts.append(Vector2(float(x), roundf(y)))
		pts.append(Vector2(640.0, 360.0))
		var poly: Polygon2D = Polygon2D.new()
		poly.polygon = pts
		poly.color = ICHOR[b]
		poly.material = add
		gl.add_child(poly)
	var spl: Node2D = _Splinters.new()
	spl.name = "Splinters"
	add_child(spl)


## The Ichor's glow far below as a solid mist at the frame's bottom: two flat red-amber tones, ragged tops (whole px); it hides the
## hand's cut edge (the hand rises out of it).
func _ichor_mist() -> Node2D:
	var top: int = 312
	var img: Image = Image.create(640, 360 - top, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3117
	var e1: int = 6
	var e2: int = 24
	for x: int in 640:
		e1 = clampi(e1 + rng.randi_range(-1, 1), 0, 10)
		e2 = clampi(e2 + rng.randi_range(-1, 1), 18, 28)
		for y: int in range(e1, 360 - top):
			img.set_pixel(x, y, Color("231116") if y < e2 else Color("33171a"))
	for i: int in 26:  # wisps: short runs of a warmer tone drifting in the mist (drawn, whole px)
		var wy: int = rng.randi_range(12, 360 - top - 2)
		var wx: int = rng.randi_range(0, 620)
		for x: int in range(wx, mini(640, wx + rng.randi_range(6, 22))):
			if img.get_pixel(x, wy).a > 0.5:
				img.set_pixel(x, wy, Color("42201d"))
	var sp: Sprite2D = Sprite2D.new()
	sp.name = "IchorMist"
	sp.texture = ImageTexture.create_from_image(img)
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.position = Vector2(0.0, float(top))
	return sp


## A few bridge splinters falling with him (2-4 px boards, whole px, two wood tones), gone off the frame's bottom; only while he falls.
class _Splinters extends Node2D:
	var bits: Array[Vector3] = []
	var k: int = 0
	func _ready() -> void:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 909
		for i: int in 6:
			bits.append(Vector3(rng.randf_range(210.0, 420.0), rng.randf_range(-60.0, 120.0), rng.randf_range(1.2, 2.6)))
	func _physics_process(_d: float) -> void:
		var aw: Node = get_parent()
		visible = aw != null and StringName(aw.get(&"stage")) == &"steer"
		if visible:
			k += 1
			queue_redraw()
	func _draw() -> void:
		for i: int in bits.size():
			var b: Vector3 = bits[i]
			var y: float = roundf(b.y + float(k) * b.z)
			if y > 370.0:
				continue
			var tall: bool = (k / 6 + i) % 2 == 0  # a slow tumble: lying / standing, whole px (never rotated)
			draw_rect(Rect2(Vector2(roundf(b.x), y), Vector2(1.0, 3.0) if tall else Vector2(3.0, 1.0)), Color("5a3a2e") if i % 2 == 0 else Color("3a2620"))


func _build_gorge_placeholder() -> void:
	var l: CanvasLayer = CanvasLayer.new()
	l.name = "Gorge"
	l.layer = -90
	add_child(l)
	var bg: ColorRect = ColorRect.new()
	bg.color = GORGE
	bg.size = Vector2(640.0, 360.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_child(bg)
	_walls = Node2D.new()
	_walls.name = "Walls"
	l.add_child(_walls)
	for side: int in [0, 1]:
		var pts: PackedVector2Array = PackedVector2Array()
		var y: int = -40
		var x0: float = 0.0 if side == 0 else 640.0
		pts.append(Vector2(x0, -40.0))
		var k: int = 0
		while y <= 760:
			var w: float = 70.0 + float((k * 37 + side * 19) % 41)
			pts.append(Vector2(w if side == 0 else 640.0 - w, float(y)))
			y += 24
			k += 1
		pts.append(Vector2(x0, 760.0))
		var p: Polygon2D = Polygon2D.new()
		p.color = WALL
		p.polygon = pts
		_walls.add_child(p)
		var rim: Line2D = Line2D.new()
		rim.width = 1.0
		rim.default_color = WALL_LIT
		var rp: PackedVector2Array = pts.slice(1, pts.size() - 1)
		rim.points = rp
		_walls.add_child(rim)


func _physics_process(d: float) -> void:
	super(d)
	stage_f += 1
	hide_hud(hero)
	if f == 30:
		Story.preload_step(&"forest")
	_hand_idle()
	match stage:
		&"steer":
			_scroll_walls()
			if stage_f >= STEER_F or skipping:
				_hush()
		&"hand":
			_tick_hand()
		&"rise":
			_hang()
			var k: float = clampf(float(stage_f) / float(RISE_F), 0.0, 1.0)
			k = 1.0 - (1.0 - k) * (1.0 - k)
			if desire != null:
				desire.global_position = _desire_from.lerp(_desire_to, k).round()
			if stage_f >= RISE_F:
				_offer()
		&"offer":
			_hang()
		&"pick":
			_hang()
			_tick_pick()
		&"ignite":
			_hang()
			if stage_f >= IGNITE_HOLD_F:
				_resume()
		&"resume":
			_scroll_walls()
			if pick_view != null and _pick_fade_f >= 0:
				_pick_fade_f += 1
				var v: float = clampf(1.0 - float(_pick_fade_f) / 14.0, 0.0, 1.0)
				pick_view.self_modulate = Color(v, v, v, 1.0)
				if v <= 0.0:
					pick_view.visible = false
					_pick_fade_f = -1
			if desire != null and desire.visible:  # he falls away from it: the giant rises out of the frame's top
				desire.global_position.y -= float(SCROLL_PX) + 1.0
				if desire.global_position.y < -260.0:
					desire.visible = false
			if hand != null and hand.visible:  # the hand sinks away below (solid, whole px); he drops past it
				hand.global_position.y += 4.0
				if hand.global_position.y > 380.0:
					hand.visible = false
			if _bottom != null:  # the Forest's canopy rushes up (whole px, eased in)
				var kb: float = clampf(float(stage_f) / float(RESUME_F), 0.0, 1.0)
				_bottom.position.y = roundf(360.0 - kb * kb * float(_bottom.texture.get_height()))

			if stage_f >= RESUME_F:
				_leave()


func _scroll_walls() -> void:
	_fall_px += float(SCROLL_PX)
	for t: Array in _gorge_tiles:  # whole pixels; the strip slides up and stops at its end (280 ticks x 2 px < 1024 - 360)
		var sp: Sprite2D = t[0] as Sprite2D
		var h: float = float(t[2])
		sp.position.y = -minf(roundf(_fall_px * float(t[1])), h - 360.0)
	if _walls == null:
		return
	_scroll = (_scroll + SCROLL_PX) % 48
	_walls.position.y = -float(_scroll)


## Time stops in the fall: the walls hold, he hangs limp; Desire's hand rises under him from the glow below.
func _hush() -> void:
	beats.append("hush")
	stage = &"hand" if hand != null else &"rise"
	stage_f = 0
	hero.input.set_lock(LOCK, true)
	hero.input.scene_move_x = 0.0
	_hang_at = hero.global_position.round()
	frame.hold_clip(&"fall_idle", 6000)
	Music.cue(&"awaken_hush")
	if hero.has_method(&"set_light_material") and Story.scale28():
		hero.call(&"set_light_material", _under_rim())  # the Ichor's warm rim on his underside
	if hand != null:
		_hang_at.x = clampf(_hang_at.x, HANG_X.x, HANG_X.y)
		_hand_to = Vector2(_hang_at.x - HAND_PALM.x, HAND_TOP_Y).round()  # its 120 px run to the frame's bottom edge (no sleeve column)
		_hang_at = (_hand_to + HAND_PALM + Vector2(0.0, LIE_DY)).round()
		_hand_from = _hand_to + Vector2(0.0, 110.0)
		hand.global_position = _hand_from
		hand.visible = true
		return
	_rise_desire()


func _tick_hand() -> void:
	var k: float = clampf(float(stage_f) / float(HAND_RISE_F), 0.0, 1.0)
	k = 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - k)
	hand.global_position = _hand_from.lerp(_hand_to, k).round()
	if stage_f < HAND_RISE_F:
		hero.velocity = Vector2.ZERO
		hero.global_position = hero.global_position.lerp(_hang_at, 0.12).round()  # he settles as it comes up under him
	else:
		_hang()
	if stage_f == HAND_RISE_F:
		beats.append("caught")
	if stage_f >= HAND_RISE_F + HAND_HOLD_F or (skipping and stage_f >= 2):
		stage = &"rise"
		stage_f = 0
		_rise_desire()


## The hand lowers away out of the frame (solid, whole px: the critic called any dither on a figure dotted) while Desire rises behind him.
func _tick_hand_out() -> void:
	if hand == null or not hand.visible:
		return
	hand.global_position.y += minf(1.0 + float(stage_f) * 0.25, 6.0)
	hand.global_position = hand.global_position.round()
	if hand.global_position.y > 380.0:
		hand.visible = false


func _rise_desire() -> void:
	if desire != null:
		var w: float = float(desire.texture.get_width())  # (_rise_desire)
		_desire_to = Vector2(roundf(_hang_at.x + 100.0 - w * 0.5), 14.0)  # the giant behind, in the haze, looking down at him in its palm
		_desire_from = _desire_to + Vector2(0.0, 70.0)
		desire.global_position = _desire_from
		desire.flip_h = true  # it looks down-left, at him in its palm
		desire.visible = true


## He hangs where the hush caught him: on the palm (still: the hand breathes), else a 1 px breath every 24 ticks.
func _hang() -> void:
	hero.velocity = Vector2.ZERO
	hero.global_position = _hang_at + Vector2(0.0, -1.0 if hand == null and (stage_f / 24) % 2 == 1 else 0.0)


## A 1 px warm rim on the drawing's underside (rim_light.gdshader: whole pixels; light from below).
func _under_rim() -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://game/story/rim_light.gdshader") as Shader
	m.set_shader_parameter(&"rim_col", UNDER_RIM)
	m.set_shader_parameter(&"light_dir", Vector2(0.0, 1.0))
	return m


## The hand's idle (3 drawings, 40 ticks each) while it holds him.
func _hand_idle() -> void:
	if hand != null and hand.visible:
		hand.frame = HAND_IDLE[(f / 40) % HAND_IDLE.size()]


func _offer() -> void:
	stage = &"offer"
	stage_f = 0
	beats.append("offer")
	await line("awaken_1", hero, OFFER_S)  # Desire's lines stand by his eye (StoryLines)
	await line("awaken_2", hero, OFFER_S)  # Desire's lines stand by his eye (StoryLines)
	if not is_inside_tree():
		return
	_open_pick()


func _open_pick() -> void:
	if stage == &"pick" or stage == &"ignite" or stage == &"resume":
		return
	stage = &"pick"
	stage_f = 0
	beats.append("pick")
	pick_view = ClassPickView.new()
	pick_view.name = "ClassPick"
	pick_view.anchor_hero = hero
	pick_view.away_from = hand if hand != null else desire  # they stand on his right, away from the hand's arm
	pick_view.ground_y = _hang_at.y + 36.0
	pick_view.min_x = 192.0  # inside the shaft (lane W's walls: x 188-430): "3 BOW" never on the cliff edge
	pick_view.max_x = 426.0
	pick_view.ignite_fx = true
	pick_view.dim_override = Color("b5b4d0")  # a light rim on dark rock (the critic: black on black)
	add_child(pick_view)
	move_child(pick_view, hero.get_index())
	if hand != null and pick_view.centres.size() == 3:  # clear of the hand's fingertips (they reach ~36 px past him), inside the shaft
		var hx: float = hero.global_position.x
		for i: int in 3:
			pick_view.centres[i] = roundf(minf(hx + 60.0 + 58.0 * float(i), 404.0 - 58.0 * float(2 - i)))
	StoryLines.say("awaken_pick", hero, float(PICK_MIN_F) / 60.0)


func _tick_pick() -> void:
	if stage_f < PICK_MIN_F / 3:
		return
	var want: StringName = Story.bot_class
	if want == &"" and Bridge.playing and Bridge.tape.has("class_pick"):
		want = StringName(String(Bridge.tape["class_pick"]))
	if want == &"" and Story.botting():
		want = &"sword"
	if want != &"" and stage_f < PICK_MIN_F:
		return  # a bot holds the pick its full time (the walk's still must read it)
	if want == &"":
		want = pick_view.read_input() if pick_view != null else &""
	if want == &"" and stage_f >= PICK_MAX_F:
		want = pick_view.chosen() if pick_view != null else &"sword"
	if want != &"" and ClassPick.has_class(want):
		_choose(want)


func _choose(key: StringName) -> void:
	if picked != &"":
		return
	picked = key
	beats.append("picked:" + String(key))
	ClassPick.pick(key)
	Story.pick(key)
	if pick_view != null:
		pick_view.confirm(key)
	stage = &"ignite"
	stage_f = 0
	var e: EyeTrail = EyeTrail.of(hero)
	if e != null:
		e.lit = true
		e.still = true
		e.ignite()
	Music.cue(&"awaken_ignite")


func _resume() -> void:
	stage = &"resume"
	stage_f = 0
	_desire_mat = null  # Desire stays where time stopped: he falls away from it (it rises out of the frame's top, solid; the critic: no dotted fade)
	beats.append("resume")
	_pick_fade_f = 0  # the figures fade whole (darkening, solid; the critic: the wipe left foot fragments that read as glyphs)
	var e: EyeTrail = EyeTrail.of(hero)
	if e != null:
		e.still = false
	frame.hold_clip(&"fall_idle", 1)


func _leave() -> void:
	if done:
		return
	done = true
	beats.append("leave")
	frame.detach()
	if hero.has_method(&"set_light_material"):
		hero.call(&"set_light_material", null)
	var tree: SceneTree = get_tree()
	var hs: Vector2 = hero.get_global_transform_with_canvas().origin
	StoryInk.focus_close = Vector2(clampf(hs.x, 60.0, 580.0), clampf(hs.y - 20.0, 60.0, 300.0)).round()  # the ink closes on him falling (not on an empty patch of dark)
	StoryInk.close(tree, 24, func() -> void: Story.next(tree, &"awakening"), 30)
