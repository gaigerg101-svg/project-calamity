class_name Aura
extends Node2D
## Run 12 lane D (contract 5; GG, 10 Nov: "a living aura that radiates and trails as you move: flamey, smoky, in our style; think Blue
## Lock's auras, or the Terraria item that makes your eyes glow with a trail. Not the current outline. Not the sprint trail").
##   Aura.attach(hero, element, strength) -> Aura   one per hero (a second call updates it); Aura.detach(hero)
##   set_elements([..])                            several worn accessories: each tongue takes one of their colours in turn
## What it draws (whole pixels, opaque palette colours, z behind both body layers so his body always covers it):
##   TONGUES   distinct flame shapes, drawn row by row in layers like pixelfx fire (tools/pixelfx/src/fx/fire/_lib.js flameTongue: a rim round
##             a body round a heart, every row's width and centre torn by noise). Each is born at the crown or a shoulder of the drawing on
##             screen, a few px off his edge; it swells, licks upward, bends back with his velocity, curls, lifts off its root and
##             pinches out. Some stand at rest; more when he moves.
##   SMOKE     a few slow rounded puffs behind him in the dark end of the ramp, thinning in an ordered dither.
##   EYE TRAIL from awakening stage EYE_STAGE on: his eye leaves a short gold streak along its last positions.
## Pooled: fixed arrays, no nodes per particle. One node per hero, top_level, world coordinates. F2 FX > AURA (ON). OFF: nothing.

const MAX_WISPS: int = 56
const EYE_STAGE: int = 2  ## the eye trail from this awakening step on (GameState.AWAKEN_MAX_VISIBLE is 3)
const EYE_LEN: int = 14
const EYE_MAX_PX: float = 22.0  ## the streak is never longer than this
const EYE_OFF: Vector2 = Vector2(9.0, -40.0)  ## his eye from his feet, facing right
const F2_ROW: StringName = &"r12d_aura"
const ELEMENT_RAMP: Dictionary[StringName, String] = {
	&"fire": "umbra", &"frost": "sagitta", &"storm": "soul_ink", &"void": "arcanum", &"blood": "ferrum",
	&"holy": "bone", &"wind": "steel", &"ichor": "ichor",  # holy is ivory, never gold: gold only ever means parry (GG)
}
const GLOW_GAIN: float = 1.25
const SMOKE: Color = Color("2e2742")  ## palette outline / dusk
const SMOKE_HI: Color = Color("4a4166")  ## palette cloth_mid
const BAYER4: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## The looks (idle count, moving count, height range, half-width range, life range): the candidates for the lead's pick.
const STYLES: Dictionary = {
	&"crown": {"idle": 11, "move": 14, "h": Vector2(7.0, 15.0), "w": Vector2(1.9, 3.1), "life": Vector2i(13, 24)},
	&"licks": {"idle": 7, "move": 12, "h": Vector2(7.0, 12.0), "w": Vector2(1.2, 1.9), "life": Vector2i(16, 26)},
	&"blaze": {"idle": 2, "move": 4, "h": Vector2(16.0, 24.0), "w": Vector2(3.6, 5.2), "life": Vector2i(34, 50)},
	&"smoke": {"idle": 3, "move": 3, "h": Vector2(4.0, 8.0), "w": Vector2(1.1, 1.8), "life": Vector2i(12, 20)},  ## Run 13: a little flame under the smoke
}
## Run 13 lane D (GG: "it looks like he's literally on fire. He wants a smoky flame aura"): SMOKE-LED. Drawn wisps (Run 12 found particles read as dust): each a
## ribbon of its own last positions, born off his back and crown, rising and curling, left behind in the world as he moves (so it trails), thick and
## element-tinted at the root, thinning to dark smoke and an ordered-dither fade at the tail. Only a few short flame licks remain at the roots.
const WISP_ROW: StringName = &"r13d_aura_smoke"
const WISP_LEN: int = 24
const WISP_SMOKE: Color = Color("766c98")
const WISP_PALE: Color = Color("b5b4d0")  ## palette steel: the body of the smoke  ## pass 2: lit smoke (the dark smoke vanished on the dark rooms)
const WISP_EVERY: int = 1  ## ticks between two points of a wisp's ribbon
const WISP_IDLE: int = 5
const WISP_MOVE: int = 8
const LAYERS: Array[Vector3] = [Vector3(1.0, 1.0, 0.0), Vector3(0.74, 0.86, 1.0), Vector3(0.42, 0.56, 2.0)]  # critic b3: a step dimmer: he stays the clearest thing  ## width share, height share, ramp tone

## Run 14 C (GG, 11 Nov: "white-silvery, like a specter ... not engulfing the whole body, and not faint little streaks either"): the spectral smoke
## (AuraSpecter). F2 FX > AURA STYLE: 0 SHROUD (default), 1 TATTERS, 2 MIST, 3 = the Run 13 smoky flame in the accessory's colour. GG picks on
## proofs/aura_pick_r14/index.html; the losers and this row are retired then (docs/design/RETIRE_LIST.md).
const STYLE_ROW: StringName = &"r14c_aura_style"
const STYLE_NAMES: Array[String] = ["PLUME", "TALL", "DENSE", "RUN 13 FLAME"]

## Run 15 C (GG, 11 Nov: "the aura is not the colour I wanted": white-silver with an opalescent hint). A NEW row, so GG's saved Run 14 style
## cannot hide it: AURA LOOK 0 = OPAL (AuraOpal, default), 1 = the Run 14 rows above (AURA STYLE). AURA SHEEN 1-4 = how strong the opal sheen is.
const LOOK_ROW: StringName = &"r15c_aura_look"
const SHEEN_ROW: StringName = &"r15c_aura_sheen"
const SHEEN_DEFAULT: float = 2.0

static var style: StringName = &"crown"
var specter: AuraSpecter = AuraSpecter.new()
var opal: AuraOpal = AuraOpal.new()

var hero: Node2D = null
var elements: Array[StringName] = [&"ichor"]
var strength: float = 1.0
var spawned: int = 0  ## tongues born (tests)
var eye_on: bool = false
var step_usec: int = 0  ## the last tick's cost (tests)
var edge_count: int = 0

var _root: PackedVector2Array = PackedVector2Array()
var _off: PackedVector2Array = PackedVector2Array()  ## where the tongue stands on him, from his feet
var _age: PackedInt32Array = PackedInt32Array()
var _life: PackedInt32Array = PackedInt32Array()
var _h: PackedFloat32Array = PackedFloat32Array()
var _w: PackedFloat32Array = PackedFloat32Array()
var _seed: PackedFloat32Array = PackedFloat32Array()
var _kind: PackedByteArray = PackedByteArray()  ## 0 = dead, 1 = tongue, 2 = smoke
var _el: PackedByteArray = PackedByteArray()
var _vel: PackedVector2Array = PackedVector2Array()  ## smoke: its drift
var _ramps: Array = []
var _next: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _eye: PackedVector2Array = PackedVector2Array()
var _t: int = 0
var _eye_ramp: Array[Color] = []
var _hv: Vector2 = Vector2.ZERO
var _smoke_f: int = 0
var _wisp: Array[PackedVector2Array] = []  ## per slot: the ribbon, newest first (kind 4)
var _wvel: PackedVector2Array = PackedVector2Array()


static func register_f2() -> void:
	F2Tunables.add_number("FX", LOOK_ROW, "AURA LOOK", "Run 15 (GG: white-silver with an opalescent hint, like an opal or the edge of a soap bubble): 0 OPAL: a near-white aura that hugs him a few px wide, a faint pink / gold / mint / sky sheen drifting slowly along its outer edge, wisps trailing behind him as he moves, streaming on a dash. 1: the Run 14 smoke (AURA STYLE)", 0.0, 1.0, 1.0, 0.0)
	F2Tunables.add_number("FX", SHEEN_ROW, "AURA SHEEN", "Run 15: how strong the opal sheen on the aura's outer edge is. 1 barely there, 2 soft (default), 3 clear, 4 strongest. It always reads white from a distance", 1.0, 4.0, 1.0, SHEEN_DEFAULT)
	F2Tunables.add_number("FX", STYLE_ROW, "AURA STYLE", "Run 14 (GG: white-silvery, like a specter; smoke, never an outline, never fire): a rising plume of soft wisps off his shoulders, back and head, like breath on a cold night; they lean back and shorten on a run. 0 PLUME: four wisps 12-18 px above him. 1 TALL: three thinner, longer wisps. 2 DENSE: six short thick wisps. 3: the Run 13 smoky flame in the accessory's colour", 0.0, 3.0, 1.0, 0.0)
	F2Tunables.add_toggle("FX", WISP_ROW, "AURA SMOKE", "ON (Run 13, GG: a smoky flame aura): smoke-led wisps that trail as he moves, with a few small flame licks. OFF: the Run 12 flame crown", true)
	F2Tunables.add_toggle("FX", F2_ROW, "AURA", "ON (Run 12, GG: a living aura instead of the equip outline): worn accessories give him flame tongues and smoke in their element's colour that rise off him and bend back as he moves; from awakening 2 his eye leaves a gold trail. Drawn behind him. OFF: none", true)


static func on() -> bool:
	return F2Tunables.get_b(F2_ROW, true)


static func opal_on() -> bool:
	return int(roundf(F2Tunables.get_f(LOOK_ROW, 0.0))) == 0


static func sheen() -> int:
	return clampi(int(roundf(F2Tunables.get_f(SHEEN_ROW, SHEEN_DEFAULT))), 1, 4)


## 0..2 = a spectral style, 3 = the Run 13 look.
static func spectral_style() -> int:
	return clampi(int(roundf(F2Tunables.get_f(STYLE_ROW, 0.0))), 0, 3)


static func of(h: Node2D) -> Aura:
	if h == null or not is_instance_valid(h):
		return null
	return h.get_node_or_null(^"Aura") as Aura


static func attach(h: Node2D, element: StringName, s: float) -> Aura:
	if h == null or not is_instance_valid(h):
		return null
	var a: Aura = of(h)
	if a == null:
		a = Aura.new()
		a.name = "Aura"
		a.hero = h
		h.add_child(a)
	a.set_elements([element])
	a.strength = clampf(s, 0.0, 2.0)
	return a


static func detach(h: Node2D) -> void:
	var a: Aura = of(h)
	if a != null:
		a.queue_free()
		a.name = "AuraGone"


func set_elements(els: Array) -> void:
	elements.clear()
	_ramps.clear()
	for e: Variant in els:
		var id: StringName = StringName(String(e))
		if not ELEMENT_RAMP.has(id):
			id = &"ichor"
		elements.append(id)
		_ramps.append(_ramp(ELEMENT_RAMP[id]))
	if elements.is_empty():
		elements.append(&"ichor")
		_ramps.append(_ramp("ichor"))


## Four tones, dark .. light (a 3-tone ramp repeats its darkest).
static func _ramp(ramp_name: String) -> Array[Color]:
	if ramp_name == "ichor":  # Run 13 (gold audit, critic b3: gold wisps in the glow room): Ichor is deep amber, never the parry's gold
		return [Color("8a4410"), Color("bf5700"), Color("e08a14"), Color("ffc890")]
	var r: Array[Color] = PaperDoll.ramp(ramp_name)
	if r.is_empty():
		r = [Color("8a4410"), Color("e08a14"), Color("ffc934"), Color("fff08a")]
	while r.size() < 4:
		r.push_front(r[0])
	return r


func _ready() -> void:
	register_f2()
	top_level = true  # world coordinates
	global_position = Vector2.ZERO
	z_index = -3  # behind both body layers and the heel / wing layers (-2): his body always covers it. (Run 14 C tried z 0 as his first child so room
	# props at z 0 could not hide it: it then covered his legs layer, 32% of him. Room backdrops go behind instead: Pitch wall and doors at z -20.)
	material = LightRoom.emissive_material()
	_rng.seed = 1201
	_root.resize(MAX_WISPS)
	_off.resize(MAX_WISPS)
	_age.resize(MAX_WISPS)
	_life.resize(MAX_WISPS)
	_h.resize(MAX_WISPS)
	_w.resize(MAX_WISPS)
	_seed.resize(MAX_WISPS)
	_kind.resize(MAX_WISPS)
	_el.resize(MAX_WISPS)
	_vel.resize(MAX_WISPS)
	_wvel.resize(MAX_WISPS)
	_wisp.resize(MAX_WISPS)
	for k: int in MAX_WISPS:
		_wisp[k] = PackedVector2Array()
	_eye_ramp = _ramp("ichor")
	if _ramps.is_empty():
		set_elements(elements)


func alive() -> int:
	var n: int = 0
	for k: int in _kind:
		if k != 0:
			n += 1
	return n


func tongues() -> int:
	var n: int = 0
	for k: int in _kind:
		if k == 1:
			n += 1
	return n


func _physics_process(delta: float) -> void:
	var t0: int = Time.get_ticks_usec()
	_t += 1
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
		queue_free()
		return
	global_position = Vector2.ZERO
	# Run 14 C: his blink dash hides him for a few ticks; the spectral smoke stays (and sheds its puffs along the dash) instead of vanishing with him
	var showing: bool = on() and (hero.visible or (hero.get(&"state") == &"dash" and (opal_on() or spectral_style() < 3)))
	visible = showing
	if not showing:
		_kind.fill(0)
		_eye.clear()
		specter.clear()
		opal.clear()
		return
	_hv = (hero as CharacterBody2D).velocity if hero is CharacterBody2D else Vector2.ZERO
	var face: int = int(hero.get(&"facing")) if hero.get(&"facing") != null else 1
	if opal_on():  # Run 15: the opal aura (unshaded like the Run 14 smoke: no room darkness dims it, it never blooms)
		_kind.fill(0)
		specter.clear()
		opal.sheen = sheen()
		opal.contour = Mood.in_force() == &"wasteland"  # Run 15 C: on the pale wasteland the white needs a darker silver edge to read
		opal.step(self, _hv, face, delta)
		self_modulate = Color.WHITE
		light_mask = 0
		eye_on = GameState.awakening >= EYE_STAGE
		if eye_on:
			_eye.append(hero.global_position + Vector2(EYE_OFF.x * float(face), EYE_OFF.y))
			while _eye.size() > EYE_LEN:
				_eye.remove_at(0)
		else:
			_eye.clear()
		queue_redraw()
		step_usec = Time.get_ticks_usec() - t0
		return
	opal.clear()
	var sp: int = spectral_style()
	if sp < 3:
		if specter.style != sp:
			specter.clear()
			specter.style = sp
		_kind.fill(0)
		specter.step(self, _hv, face, delta)
		# The smoke is drawn unshaded (emissive_material): no room darkness dims it and no lamp adds to it. Its brightest tone stays far under the glow
		# line (1.15), so it never blooms: in the dark it is its own pale silver pixels, and he is no lamp (GG K8). A lift here bloomed it into blobs.
		self_modulate = Color.WHITE
		light_mask = 0
		eye_on = GameState.awakening >= EYE_STAGE
		if eye_on:
			_eye.append(hero.global_position + Vector2(EYE_OFF.x * float(face), EYE_OFF.y))
			while _eye.size() > EYE_LEN:
				_eye.remove_at(0)
		else:
			_eye.clear()
		queue_redraw()
		step_usec = Time.get_ticks_usec() - t0
		return
	specter.clear()
	self_modulate = Color.WHITE
	light_mask = 1
	var smoke_led: bool = F2Tunables.get_b(WISP_ROW, true)
	var st: Dictionary = (STYLES[&"smoke"] as Dictionary) if smoke_led else (STYLES.get(style, STYLES[&"crown"]) as Dictionary)
	var moving: bool = _hv.length() > 40.0
	var want: int = int(float(int(st["move"] if moving else st["idle"])) * clampf(strength + 0.1, 0.6, 1.3))
	var missing: int = want - tongues()
	for _b: int in mini(missing, 2):
		_birth_tongue(st)
	if smoke_led:
		var wn: int = 0
		for k2: int in _kind:
			if k2 == 4:
				wn += 1
		if wn < (WISP_MOVE if moving else WISP_IDLE) and _t % 5 == 0:
			_birth_wisp(face)
		if _t % 23 == 0:
			_birth_ember(face)
	else:
		if _t % (9 if moving else 17) == 0:
			_birth_ember(face)
		_smoke_f += 1
		if _smoke_f >= (7 if moving else 13):
			_smoke_f = 0
			_birth_smoke(face)
	for i: int in MAX_WISPS:
		if _kind[i] == 0:
			continue
		_age[i] += 1
		if _age[i] >= _life[i]:
			_kind[i] = 0
			continue
		if _kind[i] == 4:
			_step_wisp(i, delta)
			continue
		if _kind[i] == 1:
			var q: float = float(_age[i]) / float(_life[i])
			var held: Vector2 = hero.global_position + Vector2(_off[i].x * float(face), _off[i].y)
			_root[i] = held if q < 0.85 else _root[i] + Vector2(0.0, -18.0 * delta)  # rooted on him; only its last moments lift off
		else:
			_vel[i] = _vel[i] * 0.97
			_root[i] = _root[i] + _vel[i] * delta  # smoke and embers live in the world
	eye_on = GameState.awakening >= EYE_STAGE
	if eye_on:
		_eye.append(hero.global_position + Vector2(EYE_OFF.x * float(face), EYE_OFF.y))
		while _eye.size() > EYE_LEN:
			_eye.remove_at(0)
	else:
		_eye.clear()
	queue_redraw()
	step_usec = Time.get_ticks_usec() - t0


func _free_slot() -> int:
	for k: int in MAX_WISPS:
		var i: int = (_next + k) % MAX_WISPS
		if _kind[i] == 0:
			_next = (i + 1) % MAX_WISPS
			return i
	var j: int = _next
	_next = (_next + 1) % MAX_WISPS
	return j


func _birth_tongue(st: Dictionary) -> void:
	var pick: Vector3 = _crown_pick()
	var at: Vector2 = Vector2(pick.x, pick.y)
	var i: int = _free_slot()
	var feet: Vector2 = hero.global_position
	var face: int = int(hero.get(&"facing")) if hero.get(&"facing") != null else 1
	_kind[i] = 1
	_el[i] = _rng.randi_range(0, _ramps.size() - 1)
	_age[i] = 0
	var lf: Vector2i = st["life"]
	_life[i] = _rng.randi_range(lf.x, lf.y)
	var hr: Vector2 = st["h"]
	var wr: Vector2 = st["w"]
	_h[i] = _rng.randf_range(hr.x, hr.y) * clampf(0.75 + 0.3 * strength, 0.8, 1.2) * (0.7 if pick.z > 0.5 else 1.0)  # short on the crown: no ears
	_w[i] = _rng.randf_range(wr.x, wr.y)
	_seed[i] = _rng.randf_range(0.0, 100.0)
	_root[i] = at
	_off[i] = Vector2((at.x - feet.x) * float(face), at.y - feet.y)
	spawned += 1


func _birth_wisp(face: int) -> void:
	var pick: Vector3 = _crown_pick()
	var i: int = _free_slot()
	var away: float = -signf(_hv.x) if absf(_hv.x) > 20.0 else -float(face)
	_kind[i] = 4
	_el[i] = _rng.randi_range(0, _ramps.size() - 1)
	_age[i] = 0
	_life[i] = _rng.randi_range(60, 90)
	_seed[i] = _rng.randf_range(0.0, 100.0)
	_w[i] = _rng.randf_range(3.0, 4.6)
	var feet: Vector2 = hero.global_position
	_root[i] = Vector2(pick.x + away * 2.0, pick.y)
	_off[i] = Vector2((_root[i].x - feet.x) * float(face), _root[i].y - feet.y)  # the plume's source, in his own frame: it moves with him
	_wvel[i] = Vector2(away * _rng.randf_range(6.0, 12.0), -_rng.randf_range(30.0, 42.0))  # how the smoke it gives off drifts (out, up)
	_wisp[i] = PackedVector2Array([_root[i]])


## A wisp's head rises and curls in the world (he leaves it behind as he moves: it trails); its ribbon is its own last positions.
func _step_wisp(i: int, delta: float) -> void:
	var a: float = float(_age[i])
	var q: float = a / float(_life[i])
	var face: int = int(hero.get(&"facing")) if hero.get(&"facing") != null else 1
	var r: PackedVector2Array = _wisp[i]
	for j: int in r.size():
		var k: float = float(j) / float(WISP_LEN)
		var curl: float = sin(a * 0.07 + float(j) * 0.45 + _seed[i]) * 26.0 * k
		r[j] = r[j] + (Vector2(_wvel[i].x * (0.4 + k) + curl, _wvel[i].y * (1.1 + 0.6 * k)) + _hv * 0.55 * (1.0 - k)) * delta  # pass 7: the young smoke is dragged with him, so a run leaves a plume, not speed lines
	var src: Vector2 = hero.global_position + Vector2(_off[i].x * float(face), _off[i].y)
	if r.size() > 0 and src.distance_to(r[0]) > 24.0:  # he was moved (a door, a respawn): the plume does not draw a line across the room
		r.clear()
	if q < 0.7 and _age[i] % 2 == 0:  # the source still burns: a new point at his back every 2 ticks (pass 6: every tick drew his path as a speed line)
		r.insert(0, src)
	if r.size() > WISP_LEN:
		r.resize(WISP_LEN)
	_wisp[i] = r
	if r.size() > 0:
		_root[i] = r[0]


func _birth_ember(face: int) -> void:
	var pick: Vector3 = _crown_pick()
	var at: Vector2 = Vector2(pick.x, pick.y)
	var i: int = _free_slot()
	var away: float = -signf(_hv.x) if absf(_hv.x) > 20.0 else -float(face)
	_kind[i] = 3
	_el[i] = _rng.randi_range(0, _ramps.size() - 1)
	_age[i] = 0
	_life[i] = _rng.randi_range(22, 36)
	_seed[i] = _rng.randf_range(0.0, 100.0)
	_root[i] = at
	_vel[i] = _hv * 0.3 + Vector2(away * _rng.randf_range(2.0, 10.0), -_rng.randf_range(26.0, 48.0))


func _birth_smoke(face: int) -> void:
	var i: int = _free_slot()
	var away: float = -signf(_hv.x) if absf(_hv.x) > 20.0 else -float(face)
	_kind[i] = 2
	_el[i] = _rng.randi_range(0, _ramps.size() - 1)
	_age[i] = 0
	_life[i] = _rng.randi_range(34, 58)
	_seed[i] = _rng.randf_range(0.0, 100.0)
	_w[i] = _rng.randf_range(2.2, 4.0)
	_root[i] = hero.global_position + Vector2(away * _rng.randf_range(5.0, 13.0), -_rng.randf_range(10.0, 42.0))
	_vel[i] = _hv * 0.25 + Vector2(away * _rng.randf_range(3.0, 9.0), -_rng.randf_range(14.0, 26.0))


# ---------------------------------------------------------------- where a tongue stands
static var _edge_cache: Dictionary = {}  ## "<frames id>|<anim>|<frame>" -> Array[Vector2i]: top-facing outline pixels (image pixels)


func _layers() -> Array[AnimatedSprite2D]:
	var out: Array[AnimatedSprite2D] = []
	var v: Variant = hero.get(&"visual")
	if not (v is Node):
		return out
	for key: StringName in [&"sprite", &"legs"]:
		var spr: Variant = (v as Node).get(key)
		if spr is AnimatedSprite2D and (spr as AnimatedSprite2D).is_visible_in_tree() and (spr as AnimatedSprite2D).sprite_frames != null:
			out.append(spr as AnimatedSprite2D)
	return out


static func _top_edges(s: AnimatedSprite2D) -> Array[Vector2i]:
	var key: String = "%d|%s|%d" % [s.sprite_frames.get_instance_id(), String(s.animation), s.frame]
	if _edge_cache.has(key):
		return _edge_cache[key] as Array[Vector2i]
	var out: Array[Vector2i] = []
	var tex: Texture2D = s.sprite_frames.get_frame_texture(s.animation, s.frame)
	var img: Image = HeroWarmup.frame_image(tex)
	if img != null:
		var at: AtlasTexture = tex as AtlasTexture
		var r: Rect2i = Rect2i(at.region) if at != null and at.atlas != null and Vector2(img.get_size()) == at.atlas.get_size() else Rect2i(Vector2i.ZERO, img.get_size())
		for x: int in r.size.x:  # the topmost pixel of each column
			for y: int in r.size.y:
				if img.get_pixel(r.position.x + x, r.position.y + y).a > 0.5:
					out.append(Vector2i(x, y))
					break
	if _edge_cache.size() > 600:
		_edge_cache.clear()
	_edge_cache[key] = out
	return out


## A point just off him: critic b3: the whole back of him, not only the crown ("quills or bunny ears"). A quarter of the tongues come off the crown and
## shoulders, the rest off the backmost pixel of the rows from the shoulders down the coat. Never the face or the chest. z of the result = 1 on the crown, 0 on the back.
func _crown_pick() -> Vector3:
	var tops: Array[Vector2] = []
	var top: float = INF
	var bottom: float = -INF
	var face: int = int(hero.get(&"facing")) if hero.get(&"facing") != null else 1
	var feet: Vector2 = hero.global_position
	var rows: Dictionary = {}  ## y -> the backmost x of that row
	for s2: AnimatedSprite2D in _layers():
		var tex: Texture2D = s2.sprite_frames.get_frame_texture(s2.animation, s2.frame)
		if tex == null:
			continue
		var sz: Vector2 = tex.get_size()
		var tl: Vector2 = s2.global_position + s2.offset - (sz * 0.5 if s2.centered else Vector2.ZERO)
		for e: Vector2i in _top_edges(s2):
			var p: Vector2 = tl + Vector2(float(int(sz.x) - 1 - e.x if s2.flip_h else e.x), float(e.y))
			tops.append(p)
			top = minf(top, p.y)
		for e2: Vector2i in _back_edges(s2):
			var x: float = tl.x + float(int(sz.x) - 1 - e2.x if s2.flip_h else e2.x)
			var y: float = tl.y + float(e2.y)
			bottom = maxf(bottom, y)
			if not rows.has(y) or (x < float(rows[y])) == (face > 0):
				rows[y] = x
	edge_count = tops.size()
	if _rng.randf() < 0.25:
		var near: Array[Vector2] = []
		for p2: Vector2 in tops:
			if p2.y <= top + 14.0 and (p2.x - feet.x) * float(face) <= 5.0:
				near.append(p2 + Vector2(0.0, -2.0))
		if not near.is_empty():
			var c: Vector2 = near[_rng.randi_range(0, near.size() - 1)]
			return Vector3(c.x, c.y, 1.0)
	var ys: Array = []
	for y2: Variant in rows.keys():
		if float(y2) > top + 10.0 and float(y2) < top + 38.0:
			ys.append(y2)
	if ys.is_empty():
		return Vector3(feet.x, feet.y - 40.0, 0.0)
	var pick: Variant = ys[_rng.randi_range(0, ys.size() - 1)]
	return Vector3(float(rows[pick]) - 2.0 * float(face), float(pick), 0.0)


static var _back_cache: Dictionary = {}


## The leftmost opaque pixel of every row of a drawing (the art faces right, so its back).
static func _back_edges(s: AnimatedSprite2D) -> Array[Vector2i]:
	var key: String = "%d|%s|%d" % [s.sprite_frames.get_instance_id(), String(s.animation), s.frame]
	if _back_cache.has(key):
		return _back_cache[key] as Array[Vector2i]
	var out: Array[Vector2i] = []
	var tex: Texture2D = s.sprite_frames.get_frame_texture(s.animation, s.frame)
	var img: Image = HeroWarmup.frame_image(tex)
	if img != null:
		var at: AtlasTexture = tex as AtlasTexture
		var r: Rect2i = Rect2i(at.region) if at != null and at.atlas != null and Vector2(img.get_size()) == at.atlas.get_size() else Rect2i(Vector2i.ZERO, img.get_size())
		for y: int in r.size.y:
			for x: int in r.size.x:
				if img.get_pixel(r.position.x + x, r.position.y + y).a > 0.5:
					out.append(Vector2i(x, y))
					break
	if _back_cache.size() > 600:
		_back_cache.clear()
	_back_cache[key] = out
	return out


# ---------------------------------------------------------------- drawing
func _n(a: float, b: float) -> float:  ## smooth noise in about -1 .. 1
	return sin(a * 1.7 + b) * 0.6 + sin(a * 0.73 - b * 1.31 + 2.1) * 0.4


func _draw() -> void:
	if opal_on():
		opal.draw(self)
		if _eye.size() >= 2:
			_eye_ramp = [AuraOpal.SILVER, AuraOpal.SILVER_HI, AuraOpal.WHITE_CORE, AuraOpal.WHITE_CORE]
			_eye_trail()
		return
	if spectral_style() < 3:
		specter.draw(self)
		if _eye.size() >= 2:
			_eye_ramp = [AuraSpecter.TONES[0], AuraSpecter.TONES[1], AuraSpecter.TONES[2], AuraSpecter.TONES[3]]  # silver, like the smoke
			_eye_trail()
		return
	_eye_ramp = _ramp("ichor")
	for i: int in MAX_WISPS:
		if _kind[i] == 2:
			_puff(i)
		elif _kind[i] == 4:
			_draw_wisp(i)
	for i2: int in MAX_WISPS:
		if _kind[i2] == 1:
			_tongue(i2)
		elif _kind[i2] == 3:
			_ember(i2)
	if _eye.size() >= 2:
		_eye_trail()


## A flame tongue, row by row, layer by layer, its tip swept against his motion and its centre line curling.
func _tongue(i: int) -> void:
	var q: float = float(_age[i]) / float(_life[i])
	var swell: float = smoothstep(0.0, 0.22, q)
	var pinch: float = 1.0 - smoothstep(0.5, 1.0, q)
	var h: float = _h[i] * swell * (0.45 + 0.55 * pinch) * (1.0 + clampf(_hv.y / 500.0, -0.25, 0.5))
	var w: float = _w[i] * swell * pinch
	if h < 1.5 or w < 0.3:
		return
	var r: Array = _ramps[clampi(_el[i], 0, _ramps.size() - 1)] as Array
	var sweep: float = clampf(-_hv.x * 0.045, -14.0, 14.0)
	var t: float = float(_t) * 0.21 + _seed[i]
	h *= 0.82 + 0.18 * sin(float(_t) * 0.9 + _seed[i] * 3.0)
	var base: Vector2 = _root[i].round()
	var lift: int = int(floorf(smoothstep(0.5, 1.0, q) * h * 0.5))  # the root lets go: the bottom of the flame rises
	for layer: Vector3 in LAYERS:
		var ln: float = h * layer.y
		var tone: int = clampi(int(layer.z) - (1 if q > 0.75 else 0), 0, 3)
		var c: Color = r[tone] as Color
		if tone >= 2 and PostGrade.glow_on():
			c = Color(c.r * GLOW_GAIN, c.g * GLOW_GAIN, c.b * GLOW_GAIN, 1.0)  # Run 13: a flame's body is a light; its rim and the smoke are not
		var prev: float = INF
		for row: int in range(lift, int(ln) + 1):
			var u: float = float(row) / maxf(1.0, ln)
			var half: float = w * layer.x * pow(1.0 - u, 0.85) * minf(1.0, (float(row) + 1.5) / 3.5) + _n(t * 1.6, float(row) * 0.45) * 0.4 * u
			if half < 0.3:
				continue
			var curl: float = sin(float(row) * 0.55 - t * 1.4) * 2.2 * u * u  # the wave climbing it
			var cx: float = sweep * u * u * layer.y + curl
			var x0: float = floorf(cx - half + 0.5)
			var x1: float = floorf(cx + half + 0.5)
			if prev != INF:  # a steep lean: join this row to the last so the shape stays one piece
				x0 = minf(x0, prev)
				x1 = maxf(x1, prev)
			draw_rect(Rect2(base.x + x0, base.y - float(row), x1 - x0 + 1.0, 1.0), c)
			prev = floorf(cx + 0.5)


## A wisp: thick and tinted at its head (the newest point, near him), dark smoke along the ribbon, an ordered-dither fade at the tail and with age.
func _draw_wisp(i: int) -> void:
	var r: PackedVector2Array = _wisp[i]
	if r.size() < 2:
		return
	var q: float = float(_age[i]) / float(_life[i])
	var ramp: Array = _ramps[clampi(_el[i], 0, _ramps.size() - 1)] as Array
	var root_c: Color = ramp[3] as Color  # pass 4: the ribbons were there (probe: 19 px) but dark on dark rooms: lit smoke, the element at the root
	var mid_c: Color = ramp[2] as Color
	var n: int = r.size()
	for j: int in n - 1:
		var u: float = float(j) / float(n - 1)  # 0 at the head, 1 at the tail
		var keep: float = (1.0 - u * 0.65) * (1.0 - smoothstep(0.75, 1.0, q))
		var wid: float = maxf(1.0, _w[i] * (0.45 + u * 0.95))  # smoke spreads as it rises
		var c: Color = (root_c if u < 0.05 else mid_c) if u < 0.14 and q < 0.7 else (WISP_PALE if u < 0.3 else (WISP_SMOKE if u < 0.75 else SMOKE_HI))
		var a: Vector2 = r[j].round()
		var b: Vector2 = r[j + 1].round()
		var steps: int = maxi(1, int(maxf(absf(b.x - a.x), absf(b.y - a.y))))
		for s: int in steps:
			var p: Vector2 = (a + (b - a) * (float(s) / float(steps))).round()
			var hw: int = int(wid * 0.5)
			for oy: int in range(-hw, hw + 1):
				for ox: int in range(-hw, hw + 1):
					var px: int = int(p.x) + ox
					var py: int = int(p.y) + oy
					if float(BAYER4[(py & 3) * 4 + (px & 3)]) / 16.0 >= keep:
						continue
					draw_rect(Rect2(px, py, 1, 1), c)


## An ember: one or two bright pixels, wandering as they rise.
func _ember(i: int) -> void:
	var q: float = float(_age[i]) / float(_life[i])
	var r: Array = _ramps[clampi(_el[i], 0, _ramps.size() - 1)] as Array
	var p: Vector2 = (_root[i] + Vector2(sin(float(_t) * 0.3 + _seed[i]) * 1.5, 0.0)).round()
	draw_rect(Rect2(p, Vector2.ONE), r[3 if q < 0.5 else 2] as Color)
	if q < 0.3:
		draw_rect(Rect2(p + Vector2(0.0, 1.0), Vector2.ONE), r[2] as Color)


## Smoke: a soft blob in the darkest tones, always a dither (never a solid ball), thinning as it rises and widening.
func _puff(i: int) -> void:
	var q: float = float(_age[i]) / float(_life[i])
	var rad: float = _w[i] * (0.6 + 0.9 * smoothstep(0.0, 0.7, q))
	var keep: int = int((1.0 - smoothstep(0.1, 1.0, q)) * 9.0) + 1
	var p: Vector2 = _root[i].round()
	var n: int = int(ceilf(rad))
	for dy: int in range(-n, n + 1):
		for dx: int in range(-n, n + 1):
			var lump: float = 0.68 + 0.32 * sin(atan2(float(dy), float(dx)) * 3.0 + _seed[i] + q * 4.0)  # pass 2: a torn edge: the even discs read as balls
			var ty: float = float(dy) / 1.35  # taller than wide: it rises
			if float(dx * dx) + ty * ty > rad * rad * lump * lump:
				continue
			if BAYER4[((int(p.y) + dy) & 3) * 4 + ((int(p.x) + dx) & 3)] >= keep:
				continue
			draw_rect(Rect2(p.x + float(dx), p.y + float(dy), 1.0, 1.0), SMOKE_HI if float(dy) < -rad * 0.3 else SMOKE)


## The eye's streak: 1 px lines between its last positions, the newest light, older ones a ramp step darker each third.
func _eye_trail() -> void:
	var n: int = _eye.size()
	var total: float = 0.0
	for k: int in range(n - 1, 0, -1):
		var ci: int = clampi(_eye_ramp.size() - 1 - int(total / 9.0), 0, _eye_ramp.size() - 1)  # a tone darker every 9 px
		var a: Vector2 = _eye[k].round()
		var b: Vector2 = _eye[k - 1].round()
		var seg: float = a.distance_to(b)
		if total + seg > EYE_MAX_PX:  # a streak, not a laser, however fast he goes
			if seg > 0.0:
				_line(a, a.lerp(b, (EYE_MAX_PX - total) / seg).round(), _eye_ramp[ci])
			return
		_line(a, b, _eye_ramp[ci])
		total += seg


func _line(a: Vector2, b: Vector2, c: Color) -> void:
	var d: Vector2 = b - a
	var steps: int = int(maxf(absf(d.x), absf(d.y)))
	if steps == 0:
		draw_rect(Rect2(a, Vector2.ONE), c)
		return
	for s: int in steps + 1:
		var p: Vector2 = (a + d * (float(s) / float(steps))).round()
		draw_rect(Rect2(p, Vector2.ONE), c)


## The dash's after-images while an aura burns (critic b3: the red bars looked like a glitch): the aura's own colours.
static func trail_shades(h: Node2D) -> Array[Color]:
	var a: Aura = of(h)
	if a == null or not on() or a._ramps.is_empty():
		return []
	if opal_on():
		return [AuraOpal.WHITE_CORE, AuraOpal.SILVER_HI, AuraOpal.SILVER]
	if spectral_style() < 3:
		return [AuraSpecter.TONES[2], AuraSpecter.TONES[1], AuraSpecter.TONES[0]]
	var r: Array = a._ramps[0] as Array
	return [r[2] as Color, r[1] as Color, r[0] as Color]
