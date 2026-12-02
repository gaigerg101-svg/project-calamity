extends StoryScene
## Run 29 lane D: the awakening rebuilt (the brief's <the_new_awakening>; F2 STORY > R29 AWAKENING; OFF = Run 28's awakening.gd, untouched).
## An opening-only scene (rooms/finale/** and every Desire fight file untouched). Beats:
##   fall   he tumbles down the painted gorge (art/arenas/gorge/r29_*: the far band and the near walls, two depth bands), wind streaks
##          rising past him (pixelfx calamity/dash-wind -90); he steers (drift only). Desire rises into the dark below him. 4-6 s
##   catch  it stands on nothing (about 2.5x his height, drawn natively: assets/story/desire_new) and catches him BY THE WRIST: he hangs
##          from its hand (his own `hang` clip). No giant hand, no bust. 2 s
##   hush   time stops: the gorge drains of colour (a stepped lean to grey) and the wind streaks hang in the air; only it and he
##          move (his cloth sways); a dim 1 px under-rim on it, a cool rim on him; its first line. 4-6 s (take 2: the pixelfx clock read as a dial)
##   offer  it opens its other palm; the three weapons rise out of it one at a time to a low arc over it, each on a dim glow
##          <= 24 px (pixelfx pickups/loot-beam's foot in a dark ramp), as real objects at game size (the weapon layer's own drawings;
##          the focus = pixelfx pickups/crystal-shard in Arcanum's ramp). He picks by pressing TOWARD one (Left / Up / Right), or 1 / 2 / 3, or Attack / Jump / Interact for the lit one; a tape's `class_pick` and a walk's bot too. 4-6 s
##   ignite the chosen one flies to his hand, the others sink back into the palm; his eye ignites (EyeTrail.ignite); time restarts (the
##          clock shatters); it lets go. 2-3 s
##   land   he falls on into the Forest's landing (Story.next -> to_forest, as Run 28).
## Esc skips to the pick. Desire is "it".

const ART: String = "res://assets/story/desire_new/"
const FX: String = "res://assets/story/desire_new/fx/"
const GORGE: String = "res://art/arenas/gorge/"
const BOX: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)
const FALL_F: int = 300  ## the fall (5 s)
const RISE_F: int = 90  ## Desire rises into the dark below him over the fall's last ticks
const GUIDE_F: int = 60  ## the fall's last ticks: he is carried over its hand (input off)
const CATCH_F: int = 120  ## the catch reads in a still (2 s)
const HUSH_S: float = 5.0  ## its first line holds this long
const EMERGE_F: int = 50  ## between one weapon and the next
const RISE_W_F: int = 24  ## a weapon rises out of the palm to its place


## Run 30 (the minute map: the awakening ran 48 s of 60-75): the weapons come slower, one at a time, each given its own moment.
static func _emerge_f() -> int:
	return 120 if Story.route30() else EMERGE_F


## R30: the fall itself is longer (the gorge passes, he tumbles) before it rises to catch him.
static func _fall_f() -> int:
	return 480 if Story.route30() else FALL_F


static func _rise_w_f() -> int:
	return 44 if Story.route30() else RISE_W_F
const PICK_MIN_F: int = 60  ## the pick listens this long after the last weapon (a person); a bot holds BOT_HOLD_F
const BOT_HOLD_F: int = 300
const PICK_MAX_F: int = 1800
const PICK_HINT_F: int = 240  ## Run 34 U (the flow check: nothing told a person how to choose, and the pick waits for him however long): after 4 s the keys stand by him (1 2 3, CHOOSE)
const IGNITE_F: int = 90
const RESUME_F: int = 54
const IDLE: Array[String] = ["desire_idle0", "desire_idle1", "desire_idle0", "desire_idle2"]
const IDLE_HOLD: int = 12  ## ticks a drawing holds (never > 12)
const DESIRE_AT: Vector2 = Vector2(250.0, 112.0)  ## its drawing's top-left when it holds him (128 canvas: feet at row 125)
const GRIP: Vector2 = Vector2(15.0, 49.0)  ## the catch drawings' gripping hand (its fist's centre)
const GRIP_FRONT_AT: Vector2 = Vector2(13.0, 49.0)  ## its fingers drawn IN FRONT of his forearm only (desire_grip_front.png, 5x6: fingers wrapping his wrist), his hand small above, his head clear
const PALM: Vector2 = Vector2(93.0, 44.0)  ## catch_offer's open palm
const HANG_DY: Vector2 = Vector2(4.0, 22.0)  ## Run 32 S (GG 18 Nov: "we shouldn't be grabbed by the neck"): (0, 36) -> (4, 22): its fist closes on his outstretched hand at his waist, his head clear above its forearm, never under its fist. His origin under the grip: his own grapple_hang_ledge drawing (anchor (32, 59), the raised hand at (32, 16-24): his fingertips show above its fist, his head under his arm)
const SLOTS: Array[Vector2] = [Vector2(2.0, -24.0), Vector2(22.0, -34.0), Vector2(42.0, -24.0)]  ## from the palm, a low arc up and away from its face: left, up, right
const DIRS: Array[StringName] = [&"move_left", &"move_up", &"move_right"]
const FAR_FROM: float = 253.0  ## the far band's first visible row (it ends on its Ichor glow at 328)
const FAR_V: float = 0.25
const NEAR_V: float = 0.5
const NEAR_R_OFF: float = 178.0  ## the right wall shows another stretch of the same rock
const DRAIN_F: int = 40  ## time stops (take 2, the critic: no dial): the world drains of colour over this long; the wind streaks hang still
const DRAIN_K: float = 0.62  ## how far the gorge leans to grey (Desire and he keep their colour: they are outside it)
const DRAIN_GREY: Color = Color("8f8aa0")
const DRAIN_DESAT_R31: float = 0.45  ## Run 31 S (the B1 critic: "the cave greys out"): the stopped world keeps half its colour
const DRAIN_DESAT: float = 0.85  ## Run 30 take 3: how much colour leaves the gorge when time stops
const COOL_RIM: Color = Color("b5b4d0")  ## his 1 px rim (steel): he reads against the dark rock
const WARM_RIM: Color = Color("6b4230")  ## the Ichor's light from below on Desire: dim leather-brown (the critic: the brighter rim read as an orange outline)
const WARM_TINT: Color = Color("e08a14")

var frame: FallFrame = FallFrame.new()
var desire: Sprite2D = null
var stage: StringName = &"fall"
var stage_f: int = 0
var picked: StringName = &""
var beats: Array[String] = []
var done: bool = false
var keys: Array[StringName] = []
var cursor: int = 0
var weapons: Array[Node2D] = []  ## the three objects (tests read them)
var _tex: Dictionary[String, Texture2D] = {}
var _fx: Dictionary = {}
var _far: Sprite2D = null
var _near_l: Sprite2D = null
var _near_r: Sprite2D = null
var _scroll_f: float = 0.0
var _hang_at: Vector2 = Vector2.ZERO
var _desire_from: Vector2 = Vector2.ZERO
var _guide_from: Vector2 = Vector2.ZERO
var _pose: String = "idle"
var _desire_mat: ShaderMaterial = null
var _hero_mat: ShaderMaterial = null
var _emerged: int = 0
var _fall_v: float = 0.0
var _wind_k: int = 0
var _wind_frozen: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _say_at: Node2D = null
var _grip: Sprite2D = null
var _drain_mat: ShaderMaterial = null
var _drain: float = 0.0  ## 0 = colour, 1 = drained
var _drain_to: float = 0.0


func _ready() -> void:
	_rng.seed = 2911
	_load()
	_build_gorge()
	var at: Vector2 = Story.drop_at if Story.drop_at != Vector2.INF else Vector2(300.0, 110.0)
	StoryInk.focus_open = Vector2(320.0, 150.0)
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
	frame.hold_clip(&"fall_tumble", _fall_f())
	if Story.route30() and hero.has_method(&"set_light_material"):  # take 3: lit in the fall too (the cool rim from the first frame, not at the catch)
		_hero_mat = _rim(COOL_RIM)
		_hero_mat.set_shader_parameter(&"light_dir", Vector2(-1.0, -1.0))
		hero.call(&"set_light_material", _hero_mat)
	build_camera(Vector2(320.0, 180.0))
	hero.input.set_lock(LOCK, Story.botting())
	Story.drop_at = Vector2.INF
	Story.drop_v = Vector2.ZERO
	desire = Sprite2D.new()
	desire.name = "DesireNew"
	desire.centered = false
	desire.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	desire.texture = _tex.get("desire_idle0", null)
	desire.visible = false
	_desire_mat = _rim(WARM_RIM)
	_desire_mat.set_shader_parameter(&"rim_on", 0.0)
	desire.material = _desire_mat
	add_child(desire)
	move_child(desire, hero.get_index())  # behind him
	_grip = Sprite2D.new()
	_grip.name = "DesireGrip"
	_grip.centered = false
	_grip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(ART + "desire_grip_front.png"):
		_grip.texture = load(ART + "desire_grip_front.png") as Texture2D
	_grip.position = DESIRE_AT + GRIP_FRONT_AT
	_grip.visible = false
	_grip.z_index = 1
	add_child(_grip)  # in front of him
	_say_at = Node2D.new()  # its words sit low in the frame, over the dark below them (never across its face or his)
	_say_at.name = "DesireSay"
	_say_at.position = Vector2(320.0, 366.0)
	add_child(_say_at)
	keys = ClassPick.order()


func _load() -> void:
	for n: String in ["desire_idle0", "desire_idle1", "desire_idle2", "desire_catch", "desire_catch_offer", "desire_palm", "desire_cast"]:
		var p: String = ART + n + ".png"
		if ResourceLoader.exists(p):
			_tex[n] = load(p) as Texture2D
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(FX + "fx.json")) if FileAccess.file_exists(FX + "fx.json") else null
	_fx = j as Dictionary if j is Dictionary else {}


## The two painted depth bands: the far gorge (384 wide, centred) and the near walls (160 wide each side); the dark behind them.
func _build_gorge() -> void:
	var gl: CanvasLayer = CanvasLayer.new()
	gl.name = "Gorge29"
	gl.layer = -90
	add_child(gl)
	var dark: ColorRect = ColorRect.new()
	dark.color = Color("0b0912")
	dark.size = Vector2(640.0, 360.0)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gl.add_child(dark)
	_far = _band(gl, "r29_far.png", Vector2(128.0, -FAR_FROM))
	_drain_mat = _rim(DRAIN_GREY)
	_drain_mat.set_shader_parameter(&"rim_on", 0.0)
	_drain_mat.set_shader_parameter(&"tint", DRAIN_GREY)
	_drain_mat.set_shader_parameter(&"tint_k", 0.0)
	_far.material = _drain_mat
	_near_l = _band(gl, "r29_near_l.png", Vector2(0.0, 0.0))
	_near_r = _band(gl, "r29_near_r.png", Vector2(480.0, -NEAR_R_OFF))
	_near_l.material = _drain_mat
	_near_r.material = _drain_mat


func _band(parent: Node, file: String, at: Vector2) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.name = file.get_basename()
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(GORGE + file):
		s.texture = load(GORGE + file) as Texture2D
	s.position = at
	parent.add_child(s)
	return s


## The walls rise past as he falls (whole px): far 0.25, near 0.5 of a px a tick (the wind streaks carry the speed).
func _scroll(k: float) -> void:
	_scroll_f += k
	_far.position.y = -minf(roundf(FAR_FROM + _scroll_f * FAR_V), 688.0 - 360.0)  # never past a band's end (the critic: a black strip)
	_near_l.position.y = -minf(roundf(_scroll_f * NEAR_V), 688.0 - 360.0)
	_near_r.position.y = -minf(roundf(NEAR_R_OFF + _scroll_f * NEAR_V), 688.0 - 360.0)


func _physics_process(d: float) -> void:
	super(d)
	stage_f += 1
	hide_hud(hero)
	if f == 30:
		Story.preload_step(&"forest")
	_desire_idle()
	_tick_drain()
	match stage:
		&"fall":
			_tick_fall()
		&"catch":
			_hang()
			_wind()  # the streaks still rise past them; they hang still when time stops
			if stage_f == 6:
				beats.append("caught")
			if stage_f >= (CATCH_F + 60 if Story.route30() else CATCH_F) or skipping:  # R30: the catch holds a second longer
				_hush()
		&"hush":
			_hang()
		&"offer":
			_hang()
			_tick_offer()
		&"pick":
			_hang()
			_tick_offer()
			_tick_pick()
		&"ignite":
			_hang()
			if stage_f >= IGNITE_F and not (_after_said and StoryLines.busy() and stage_f < IGNITE_F + 240):
				_release()
		&"resume":
			_tick_resume()


func _tick_fall() -> void:
	_scroll(1.0)
	_wind()
	var left: int = _fall_f() - stage_f
	if left == RISE_F:
		desire.visible = true
		_desire_from = DESIRE_AT + Vector2(0.0, 150.0)
		desire.global_position = _desire_from
		beats.append("desire")
	if left < RISE_F and desire.visible:  # it rises out of the dark below, eased, whole px
		var k: float = clampf(float(RISE_F - left) / float(RISE_F), 0.0, 1.0)
		k = 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - k)
		desire.global_position = _desire_from.lerp(DESIRE_AT, k).round()
	_hang_at = (DESIRE_AT + GRIP + HANG_DY).round()
	if left == GUIDE_F:  # carried over its hand: input off, he drifts to the grip as he falls
		hero.input.set_lock(LOCK, true)
		hero.input.scene_move_x = 0.0
		_guide_from = hero.global_position
	if left < GUIDE_F:
		var k2: float = clampf(float(GUIDE_F - left) / float(GUIDE_F), 0.0, 1.0)
		var p: Vector2 = Vector2(lerpf(_guide_from.x, _hang_at.x, k2 * k2 * (3.0 - 2.0 * k2)), lerpf(_guide_from.y, _hang_at.y, k2 * k2))
		hero.velocity = Vector2.ZERO
		hero.global_position = p.round()
	if left <= 0 or skipping:
		_catch()


## Rising wind streaks past him (pixelfx dash-wind -90), a few at a time, in the open shaft only.
func _wind() -> void:
	if _wind_frozen:
		return
	_wind_k += 1
	if _wind_k % 9 != 0 or not _fx.has("wind"):
		return
	var w: _Strip = _strip("wind", false)
	if w == null:
		return
	w.position = Vector2(_rng.randi_range(170, 470), _rng.randi_range(80, 340))
	w.drift = Vector2(0.0, -3.0)
	add_child(w)
	move_child(w, hero.get_index())


func _catch() -> void:
	stage = &"catch"
	stage_f = 0
	beats.append("catch")
	hero.input.set_lock(LOCK, true)
	hero.input.scene_move_x = 0.0
	desire.visible = true
	desire.global_position = DESIRE_AT
	_set_pose("catch")
	frame.hold_clip(&"grapple_hang_ledge", 100000)
	if hero.has_method(&"set_light_material"):  # a cool 1 px rim: he reads against the rock (the critic: greyed, lost)
		_hero_mat = _rim(COOL_RIM)
		_hero_mat.set_shader_parameter(&"light_dir", Vector2(-1.0, -1.0))
		hero.call(&"set_light_material", _hero_mat)  # his own drawing: arm straight up, head under it (the critic: the `hang` clip read as a sack)
	_grip.visible = true
	_hang_at = (DESIRE_AT + GRIP + HANG_DY).round()
	_hang()
	Music.cue(&"awaken_hush")


## He hangs from its hand: a 2 px give on the catch, then still (the hang clip breathes).
## Run 30 take 3 ("the hand never visibly closes at 1x"): its fingers open, half, then shut over his wrist in the catch's first ticks,
## each drawn by hand at 1x (knuckles and the creases between the fingers read at the game's scale).
const GRIP_STEPS: Array = [[1, "desire_grip_open", Vector2(0.0, -2.0)], [5, "desire_grip_half", Vector2(0.0, -1.0)], [10, "desire_grip_r30", Vector2(0.0, -1.0)]]
var _grip_tex: Dictionary = {}


func _grip_frame() -> void:
	if not Story.route30() or _grip == null or stage != &"catch":
		return
	for g: Array in GRIP_STEPS:
		if stage_f == int(g[0]):
			var id: String = String(g[1])
			if not _grip_tex.has(id) and ResourceLoader.exists(ART + id + ".png"):
				_grip_tex[id] = load(ART + id + ".png")
			if _grip_tex.has(id):
				_grip.texture = _grip_tex[id] as Texture2D
				_grip.position = DESIRE_AT + GRIP_FRONT_AT + (g[2] as Vector2)


## Run 30 take 3 ("cloth/hair moving in the hold"): time stands for the world, not for it: its hair's ends breathe 1 px out and back
## (a hand-drawn variant of the pose, every SWAY_F ticks) while it holds him.
const SWAY_F: int = 30


func _sway() -> void:
	if not Story.route30() or desire == null or not (stage in [&"hush", &"offer", &"pick"]) or not (_pose in ["catch", "catch_offer"]):
		return
	var id: String = "desire_" + _pose + ("_sway" if (f / SWAY_F) % 2 == 1 else "")
	if not _tex.has(id) and ResourceLoader.exists(ART + id + ".png"):
		_tex[id] = load(ART + id + ".png") as Texture2D
	var t: Texture2D = _tex.get(id, null)
	if t != null and desire.texture != t:
		desire.texture = t


func _hang() -> void:
	_grip_frame()
	_sway()
	hero.velocity = Vector2.ZERO
	var give: float = 2.0 if stage == &"catch" and stage_f < 5 else (1.0 if stage == &"catch" and stage_f < 9 else 0.0)
	hero.global_position = _hang_at + Vector2(0.0, give)


func _hush() -> void:
	stage = &"hush"
	stage_f = 0
	beats.append("hush")
	_drain_to = 1.0  # time stops: the world drains of colour and the wind hangs in the air (only it and he still move)
	_freeze_wind(true)
	_desire_mat.set_shader_parameter(&"rim_on", 1.0)  # the Ichor's light from below on its underside, dim
	_desire_mat.set_shader_parameter(&"tint", WARM_TINT)
	_desire_mat.set_shader_parameter(&"tint_k", 0.05)
	var e: EyeTrail = EyeTrail.of(hero)
	if e != null:
		e.still = true
	if Story.route30():
		await wait_f(54)  # (the minute map: the beat ran 48 s of 60-75) the world drains in silence first; then the voice
		await line("awaken_hush", _say_at)  # Run 30: the whisper from home, word for word: the player knows this voice
		await wait_f(60)  # the words sit (the minute map: each beat breathes)
		await line("awaken_1", _say_at)
		await wait_f(48)
	else:
		await line("awaken_1", _say_at, HUSH_S)
	if not is_inside_tree() or stage != &"hush":
		return
	_offer()


func _offer() -> void:
	stage = &"offer"
	stage_f = 0
	beats.append("offer")
	_set_pose("catch_offer")
	if Story.route30():
		_r30_offer()
		return
	if StoryLines.text("awaken_2") != "":
		StoryLines.say("awaken_2", _say_at, 4.0)


var offer_hold: bool = false  ## Run 30: the weapons wait in the palm until it has said what it offers


## Run 30 S (GG note 4: "who even is that?", mana never explained): it says what it is offering before the weapons come (the eye for its
## light), then, as they rise, what that light is (mana: it runs low when spent and comes back with a breath); then the pick.
func _r30_offer() -> void:
	offer_hold = true
	await line("awaken_2", _say_at)
	await wait_f(48)
	await line("awaken_offer", _say_at)
	await wait_f(30)
	if not is_inside_tree() or stage != &"offer":
		return
	offer_hold = false
	stage_f = 0
	StoryLines.say("awaken_mana", _say_at)  # read while the three rise out of its palm


func _palm() -> Vector2:
	return (DESIRE_AT + PALM).round()


## The weapons come out of the palm one at a time, each on its own short column of light, and rise to their places.
func _tick_offer() -> void:
	if offer_hold:
		return
	if _emerged < keys.size() and stage_f >= 20 + _emerged * _emerge_f():
		_emerge(_emerged)
		_emerged += 1
		if _emerged == keys.size():
			beats.append("offered")
	for i: int in weapons.size():
		var w: Node2D = weapons[i]
		var t: int = int(w.get_meta(&"t", 0)) + 1
		w.set_meta(&"t", t)
		if not bool(w.get_meta(&"settled", false)):
			var k: float = clampf(float(t) / float(_rise_w_f()), 0.0, 1.0)
			k = 1.0 - (1.0 - k) * (1.0 - k)
			w.global_position = _palm().lerp(_palm() + SLOTS[i], k).round()
			if t >= _rise_w_f():
				w.set_meta(&"settled", true)
		else:  # it floats: 1 px up and back, slowly (whole px)
			w.global_position = (_palm() + SLOTS[i] + Vector2(0.0, -1.0 if ((t + i * 11) / 24) % 2 == 1 else 0.0)).round()
	if stage == &"offer" and _emerged == keys.size() and stage_f >= 20 + (keys.size() - 1) * _emerge_f() + _rise_w_f():
		_open_pick()


func _emerge(i: int) -> void:
	var key: StringName = keys[i]
	var w: Node2D = Node2D.new()
	w.name = "Weapon_" + String(key)
	w.global_position = _palm()
	var wk: String = String(ClassPick.weapon_of(key))
	var glow: _Strip = _strip("glow_" + wk, false)  # a dim glow under it while it rises, at most 24 px (pixelfx loot-beam's foot, dark ramp)
	if glow != null:
		glow.position = Vector2(0.0, 12.0)
		glow.stop_at = 24  # gone once it has risen: the weapons float clean (the critic: dithered blobs read as orbs)
		w.add_child(glow)
	var obj: Node2D = _object(key)
	w.add_child(obj)
	add_child(w)
	weapons.append(w)
	beats.append("emerge:" + String(key))


## The weapon itself: Ferrum's and Sagitta's own drawings, Arcanum's own sigil (it turns), centred on the node.
func _object(key: StringName) -> Node2D:
	var wk: StringName = ClassPick.weapon_of(key)
	if wk == &"arcanum":  # the focus: a cut crystal turning (pixelfx pickups/crystal-shard in Arcanum's ramp), never a round orb
		var cr: _Strip = _strip("focus", true)
		if cr != null:
			cr.ticks = 4
			cr.hold_from = 12  # it turns upright, a point up (frames 12-42); the side-on frames read as a blob
			cr.hold_to = 42
			cr.start_at(12)
			cr.name = "Obj"
			return cr
	var s: Sprite2D = Sprite2D.new()
	s.name = "Obj"
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var f2: String = FX + ("obj_sword.png" if wk == &"ferrum" else "obj_bow.png")
	if ResourceLoader.exists(f2):
		s.texture = load(f2) as Texture2D
		s.offset = Vector2(-floorf(float(s.texture.get_width()) * 0.5), -floorf(float(s.texture.get_height()) * 0.5))
		if Story.route30():
			_ink_outline(s)
	return s


## Run 30 take 3 ("the weapons readable as they rise"): a 1 px ink outline behind the drawing (its own silhouette, 4 whole-pixel offsets,
## alpha 0/255), so a small sword or bow reads against the drained grey rock.
func _ink_outline(s: Sprite2D) -> void:
	for o: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		var c: Sprite2D = Sprite2D.new()
		c.texture = s.texture
		c.centered = false
		c.offset = s.offset
		c.position = o
		c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		c.self_modulate = Color(0.04, 0.03, 0.07, 1.0)
		c.show_behind_parent = true
		s.add_child(c)


func _open_pick() -> void:
	if Story.route30() and StoryLines.busy() and StoryLines.current != null and StoryLines.current.id == "awaken_mana":
		return  # the mana line finishes first (the pick's line would cut it); _tick_offer asks again next tick
	if stage != &"offer":
		return
	stage = &"pick"
	stage_f = 0
	beats.append("pick")
	cursor = 0
	StoryLines.say("awaken_pick", _say_at, float(BOT_HOLD_F) / 60.0)
	_light(cursor)


## The lit one is drawn whole; the others a step darker (never a rim, never a menu).
func _light(c: int) -> void:
	for i: int in weapons.size():
		var o: CanvasItem = weapons[i].get_node_or_null(^"Obj") as CanvasItem
		if o != null:
			o.self_modulate = Color(1, 1, 1, 1) if i == c else Color(0.62, 0.62, 0.7, 1)


func read_input() -> StringName:
	for act: StringName in [&"weapon_1", &"weapon_2", &"weapon_3", &"move_up", &"move_right", &"move_down", &"attack_a", &"jump", &"interact"]:
		if InputMap.has_action(act) and Input.is_action_just_pressed(act):
			return key_for(act)
	return &""


## The weapon an action picks: 1 / 2 / 3 or pressing toward it (Up, Right, Down from the palm); Attack / Jump / Interact = the lit one.
func key_for(act: StringName) -> StringName:
	for i: int in mini(keys.size(), 3):
		if act == StringName("weapon_%d" % (i + 1)) or act == DIRS[i]:
			return keys[i]
	if act in [&"attack_a", &"jump", &"interact"] and cursor < keys.size():
		return keys[cursor]
	return &""


var _pick_caps: Array[PickCap] = []
var _pick_layer: CanvasLayer = null


## Run 34 U: a person who has not chosen after PICK_HINT_F ticks sees each weapon's key ON the weapon (1 over the first, 2 over the next, 3 over the last):
## F2 FEEL > R34 SHORT HINTS; the keys are data/ui/hints.json "pick".
func _pick_hint() -> void:
	if not _pick_caps.is_empty() or stage_f < PICK_HINT_F or not HintTable.on() or hero == null or weapons.is_empty():
		return
	_pick_layer = CanvasLayer.new()
	_pick_layer.name = "PickKeys"
	_pick_layer.layer = 50
	add_child(_pick_layer)
	var ks: Array[StringName] = HintTable.cap_keys("pick")
	for i: int in mini(mini(weapons.size(), 3), ks.size()):
		var c: PickCap = PickCap.new()
		c.avoid = hero
		_pick_layer.add_child(c)
		c.show_key(ks[i], weapons[i])
		_pick_caps.append(c)


func _tick_pick() -> void:
	var want: StringName = Story.bot_class
	if want == &"" and Bridge.playing and Bridge.tape.has("class_pick"):
		want = StringName(String(Bridge.tape["class_pick"]))
	if want == &"" and Story.botting():
		want = &"sword"
	if want != &"":
		if stage_f < BOT_HOLD_F and not skipping:
			return  # a bot holds the pick its full time (the walk's still must read it)
	elif stage_f >= PICK_MIN_F:
		want = read_input()
		_pick_hint()
		if want == &"" and stage_f >= PICK_MAX_F and not pick_waits():
			want = keys[cursor]  # Run 30: after 30 s the lit one (Run 31 S: with R31 PICK WAITS ON the pick waits for him, however long)
	if want != &"" and ClassPick.has_class(want):
		_choose(want)


## Run 31 S (the Build 1 critic: the cave greys out after its first frames; stray white tick marks hang mid-air): time stopping keeps half
## the colour, and no streaks hang. F2 STORY > R31 AWAKENING CALM (ON). OFF = Run 30 (0.85 drain, the 7 hanging streaks).
static func calm31() -> bool:
	if not F2Tunables.has(&"r31s_awake_calm"):
		F2Tunables.add_toggle("STORY", &"r31s_awake_calm", "R31 AWAKENING CALM", "ON (Run 31, the Build 1 critic): when time stops at the awakening the gorge keeps half its colour and no wind streaks hang in the air. OFF: Run 30 (the colour drains to 85 %, seven solid streaks hang)", true)
	return F2Tunables.get_b(&"r31s_awake_calm", true)


## Run 31 S (the brief's leftover: "the awakening's pick waits for the player"): no pick is ever made for a person.
static func pick_waits() -> bool:
	if not F2Tunables.has(&"r31s_pick_waits"):
		F2Tunables.add_toggle("STORY", &"r31s_pick_waits", "R31 PICK WAITS", "ON (Run 31): at the awakening the weapons wait in its palm until he chooses (no pick is made for him). OFF: Run 30 (the lit one after 30 s)", true)
	return F2Tunables.get_b(&"r31s_pick_waits", true)


func _choose(key: StringName) -> void:
	if picked != &"":
		return
	picked = key
	if is_instance_valid(_pick_layer):  # Run 34 U: the keys go with the choice
		_pick_layer.queue_free()
	_pick_layer = null
	_pick_caps.clear()
	beats.append("picked:" + String(key))
	ClassPick.pick(key)
	Story.pick(key)
	cursor = maxi(keys.find(key), 0)
	_light(cursor)
	stage = &"ignite"
	stage_f = 0
	var tw_to: Vector2 = hero.global_position + Vector2(6.0, -30.0)
	for i: int in weapons.size():
		var w: Node2D = weapons[i]
		var target: Vector2 = tw_to if i == cursor else _palm()
		var tw: Tween = create_tween()
		tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tw.tween_method(func(k: float) -> void: w.global_position = w.global_position.lerp(target, k).round(), 0.0, 1.0, 16.0 / 60.0)
		tw.tween_callback(func() -> void: w.visible = false)
	var e: EyeTrail = EyeTrail.of(hero)
	if e != null:
		e.lit = true
		e.still = true
		e.ignite()
	_set_pose("catch")
	_drain_to = 0.0  # time starts again: the colour comes back, the wind moves
	_freeze_wind(false)
	Music.cue(&"awaken_ignite")
	if Story.route30():
		_after_said = true
		StoryLines.say("awaken_after", _say_at)  # "Now we can both see.": the first "we", as the eye lights


var _after_said: bool = false


## It lets go: he falls on; the walls rise again; it stays where it stood, looking down after him.
func _release() -> void:
	stage = &"resume"
	stage_f = 0
	beats.append("resume")
	_set_pose("idle")
	_grip.visible = false
	frame.hold_clip(&"fall_idle", 100000)
	_fall_v = 0.5
	var e: EyeTrail = EyeTrail.of(hero)
	if e != null:
		e.still = false
	if hero.has_method(&"set_light_material"):
		hero.call(&"set_light_material", null)


func _tick_resume() -> void:
	_fall_v = minf(_fall_v + 0.25, 7.0)
	hero.velocity = Vector2.ZERO
	hero.global_position = (hero.global_position + Vector2(0.0, _fall_v)).round()
	_scroll(minf(_fall_v * 0.5, 2.0))
	desire.global_position.y = roundf(desire.global_position.y - minf(_fall_v * 0.5, 2.0))  # he falls away from it
	_wind()
	if stage_f >= (RESUME_F + 30 if Story.route30() else RESUME_F):
		_leave()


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
	StoryInk.focus_close = Vector2(clampf(hs.x, 60.0, 580.0), clampf(hs.y - 20.0, 60.0, 300.0)).round()
	StoryInk.close(tree, 24, func() -> void: Story.next(tree, &"awakening"), 30)


## The drain: the gorge leans to grey (whole colours, one flat lean: rim_light's tint), eased; Desire and he keep theirs.
func _tick_drain() -> void:
	if _drain_mat == null or is_equal_approx(_drain, _drain_to):
		return
	_drain = move_toward(_drain, _drain_to, 1.0 / float(DRAIN_F))
	var k: float = _drain * _drain * (3.0 - 2.0 * _drain)
	if Story.route30():  # take 3: the colour leaves (its own grey, same brightness), it never darkens
		var dd: float = DRAIN_DESAT_R31 if calm31() else DRAIN_DESAT
		_drain_mat.set_shader_parameter(&"desat", roundf(k * dd * 16.0) / 16.0)
		return
	_drain_mat.set_shader_parameter(&"tint_k", roundf(k * DRAIN_K * 16.0) / 16.0)  # 16 steps, never a smooth fade


## Time stopped: the wind streaks hang where they are (whole frames, no drift).
func _freeze_wind(on: bool) -> void:
	for c: Node in get_children():
		if c is _Strip and String(c.name).begins_with("FX_wind"):
			(c as _Strip).frozen = on
			if Story.route30():
				_solid_streak(c as _Strip, on)
	if Story.route30() and not calm31():
		_frozen_streaks(on)  # (Run 31 calm: none: the B1 critic read them as stray white tick marks)
	_wind_frozen = on


## Run 30 take 3 ("solid hanging streaks, no dashes"; the B1 critic: one lone white line beside it read as a glitch): while time stands,
## the dashed wind is hidden and a few solid streaks hang in the shaft instead (fixed places, dim drained grey, 1 px wide, 10-26 px long);
## they go when time moves again.
const STREAKS: Array = [[196, 92, 18], [228, 250, 12], [402, 120, 24], [436, 286, 16], [176, 206, 22], [452, 196, 10], [214, 316, 26]]


func _solid_streak(s: _Strip, on: bool) -> void:
	s.self_modulate.a = 0.0 if on else 1.0  # the dashed drawing hidden while time stands (alpha 0/255)


func _frozen_streaks(on: bool) -> void:
	var hold: Node = get_node_or_null(^"FrozenStreaks")
	if not on:
		if hold != null:
			hold.queue_free()
		return
	if hold != null:
		return
	var n: Node2D = Node2D.new()
	n.name = "FrozenStreaks"
	add_child(n)
	move_child(n, hero.get_index())
	for st: Array in STREAKS:
		var line: ColorRect = ColorRect.new()
		line.color = STREAK_COL
		line.position = Vector2(float(st[0]), float(st[1]))
		line.size = Vector2(1.0, float(st[2]))
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.add_child(line)


const STREAK_COL: Color = Color("8f8aa0")  ## the drained grey (DRAIN_GREY): it hangs in the stopped world, never the brightest thing


func _set_pose(p: String) -> void:
	_pose = p
	if p != "idle":
		var t: Texture2D = _tex.get("desire_" + p, null)
		if t != null:
			desire.texture = t


## The idle hover: 3 drawings, 12 ticks each (A, B, A, C), and a 1 px bob every 24 ticks, only while it floats free.
func _desire_idle() -> void:
	if desire == null or not desire.visible or _pose != "idle":
		return
	var t: Texture2D = _tex.get(IDLE[(f / IDLE_HOLD) % IDLE.size()], null)
	if t != null:
		desire.texture = t


func _rim(col: Color) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://game/story/rim_light.gdshader") as Shader
	m.set_shader_parameter(&"rim_col", col)
	m.set_shader_parameter(&"light_dir", Vector2(0.0, 1.0))
	return m


## A pixelfx strip from fx.json, placed by its pivot.
func _strip(id: String, loop: bool) -> _Strip:
	var m: Dictionary = _fx.get(id, {}) as Dictionary
	var p: String = FX + id + ".png"
	if m.is_empty() or not ResourceLoader.exists(p):
		return null
	var s: _Strip = _Strip.new()
	s.name = "FX_" + id
	s.texture = load(p) as Texture2D
	s.hframes = int(m.get("n", 1))
	s.ticks = maxi(1, 60 / int(m.get("fps", 30)))
	s.loop = loop
	var piv: Array = m.get("pivot", [0, 0]) as Array
	s.offset = Vector2(-float(piv[0]), -float(piv[1]))
	return s


## One pixelfx strip: whole frames, `ticks` ticks each; `hold_from..hold_to` loops (a deliberate hold, e.g. the frozen clock) until
## hold_from < 0; `stop_at` ends it early; frees itself at its end (unless it loops).
class _Strip extends Sprite2D:
	var ticks: int = 2
	var loop: bool = false
	var hold_from: int = -1
	var hold_to: int = -1
	var stop_at: int = -1
	var drift: Vector2 = Vector2.ZERO
	var frozen: bool = false
	var _k: int = 0
	var _i: int = 0

	func start_at(i: int) -> void:
		_i = i
		frame = i

	func _init() -> void:
		centered = false
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _physics_process(_d: float) -> void:
		if frozen:
			return
		_k += 1
		if drift != Vector2.ZERO:
			position = (position + drift).round()
		if _k % ticks != 0:
			return
		_i += 1
		if hold_from >= 0 and _i > hold_to:
			_i = hold_from
		var end: int = hframes if stop_at < 0 else mini(stop_at, hframes)
		if _i >= end:
			if loop:
				_i = 0
			else:
				queue_free()
				return
		frame = _i
