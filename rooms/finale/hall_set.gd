class_name HallSet
extends Node2D
## Run 17 lane C: the Hall's play layer (brief section 1, mock-ups 15, 02, 03). Every platform is an escape route from a named attack
## (docs/reports/run17/ITERATIONS_c.md, "Platform -> attack map"):
##   the two balcony tiers on the west wall (one-way): T1 top y 232 (72 px over the floor: one jump), T2 top y 160 (one more jump from T1)
##   the east balcony (one-way, top y 232) against the east wall: it falls with the wall when the breach opens
##   three chandeliers on long chains: their hook rings are grapple points (group grapple_ring); the middle one falls at s2 (the set-piece)
##   pews along the floor that break when Desire's body passes through them (and two more at every stage change); the lectern
##   paper: pages fall from the galleries at s1 and blow in from the burst rose window at s2; they settle on the floor
## The pieces are hand-built pixel art (tools/r17c/hall_pieces.py), 1 : 1, alpha 0/255. Nothing hurts; nothing traps him (one-way only).
## F2 DESIRE > HALL SET (default ON): OFF removes the whole set (the Hall as it was before Run 17).

const ROW: StringName = &"r17c_hall_set"
const PIECES: String = "res://art/arenas/chamber/pieces/"
const FLOOR_Y: float = 304.0
const CEIL_Y: float = -176.0
## Walk lines (world px): x0, x1, top y. T1 and T2 on the west wall, R on the east wall.
const T1: Vector3 = Vector3(16.0, 208.0, 232.0)
const T2: Vector3 = Vector3(16.0, 144.0, 160.0)
const TR: Vector3 = Vector3(992.0, 1136.0, 232.0)
const BALUSTRADE_H: int = 24  ## the walk line sits this many px down each balcony picture
const CHANDELIER_X: Array[float] = [384.0, 640.0, 896.0]
const CHANDELIER_TOP: float = 34.0  ## the picture's top (world y); its hook ring is 67 px under it (y 101: 203 px over the floor)
const HOOK_DY: float = 67.0
const FALLER: int = 1  ## the chandelier that falls at s2 (the middle one)
const PEW_X: Array[float] = [272.0, 316.0, 452.0, 496.0, 712.0, 756.0, 820.0]
const LECTERN_X: float = 912.0
const CANDELABRA_X: Array[float] = [236.0, 870.0, 956.0]
const PAPER_S1: int = 14
const PAPER_S2: int = 30

var stage: int = 0
var balconies: Dictionary[StringName, StaticBody2D] = {}
var hooks: Array[Node2D] = []
var chandeliers: Array[Sprite2D] = []
var chains: Array[Sprite2D] = []
var pews: Array[Sprite2D] = []
var pew_broken: Array[bool] = []
var lectern: Sprite2D = null
var papers: Array[Vector4] = []  ## x, y, vx, phase (world px); y >= FLOOR_Y - 1: settled
var splinters: Array[Vector4] = []  ## x, y, vx, vy
var falling: Dictionary[int, float] = {}  ## chandelier index -> its fall speed (px a tick); gone from the dict once down
var dropping: Dictionary[StringName, float] = {}  ## a balcony falling away (T2 at s2, R at the breach) -> its speed
var desire: Node2D = null
var hero: Node2D = null
var arena: ArenaStack = null  ## the Hall's layer stack: the storm's lightning lights its far layer at s2
var rain: Array[Vector2] = []  ## s2: rain blown in through the burst rose window (world px)
var dust: Array[Vector3] = []  ## s3 (won): motes hanging in the still air: x, y, phase (world px)
const DUST_N: int = 170
var strike_in: int = 0  ## ticks to the next lightning stroke in the burst window (s2)
const RAIN_N: int = 44
const RAIN_X: Vector2 = Vector2(760.0, 1136.0)  ## where the blown-in rain falls (the east end, under the window)
const STRIKE_GAP: Vector2i = Vector2i(260, 460)
var floor_sprite: Sprite2D = null  ## the room's floor picture under the walk line: the painted Hall's own floor while ARENA ART is on
var dressing: ChamberDressing = null
var _old_floor: Texture2D = null
var _art: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _fx: FxLayer = null


static func register_f2() -> void:
	if not F2Tunables.has(ROW):
		F2Tunables.add_toggle("DESIRE", ROW, "HALL SET", "ON (Run 17): the Hall's balcony tiers (one-way, escape routes from the Grasp and the Snatch), the chandeliers (grapple points; one falls at 33%), breakable pews, the lectern and the paper. OFF: the bare Hall floor of Run 16", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


## The painted Hall shows: F2 ARENA ART is on AND a far picture for the Hall exists (a scratch art folder in a test has none).
static func painted() -> bool:
	return ArenaStack.art_on() and ArenaStack.find_art(&"chamber", 0, &"far") != null


static func tex(id: String) -> Texture2D:
	var path: String = PIECES + id + ".png"
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	return ImageTexture.create_from_image(img) if img != null and not img.is_empty() else null


func _ready() -> void:
	_rng.seed = 1717
	z_index = -9  # with the room's dressing: behind Desire (z -1) and him
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_balcony(&"t1", T1, "balcony_t1")
	_balcony(&"t2", T2, "balcony_t2")
	_balcony(&"r", TR, "balcony_r")
	for i: int in CHANDELIER_X.size():
		var x: float = CHANDELIER_X[i]
		var ch: Sprite2D = _sprite("chain", Vector2(x - 1.0, CEIL_Y))
		ch.region_enabled = true
		ch.region_rect = Rect2(0.0, 0.0, 3.0, CHANDELIER_TOP - CEIL_Y)
		chains.append(ch)
		chandeliers.append(_sprite("chandelier", Vector2(x - 36.0, CHANDELIER_TOP)))
		var hook: HookPoint = HookPoint.new()
		hook.name = "Hook%d" % i
		hook.position = Vector2(x, CHANDELIER_TOP + HOOK_DY)
		add_child(hook)
		hooks.append(hook)
	for x: float in PEW_X:
		pews.append(_sprite("pew", Vector2(x - 18.0, FLOOR_Y - 22.0)))
		pew_broken.append(false)
	lectern = _sprite("lectern", Vector2(LECTERN_X - 10.0, FLOOR_Y - 34.0))
	for cx: float in CANDELABRA_X:  # 15: standing candelabra flank the lectern and the chair's steps
		_sprite("candelabrum", Vector2(cx - 8.0, FLOOR_Y - 44.0))
	_fx = FxLayer.new()
	_fx.name = "Paper"
	_fx.set_owner_set(self)
	_fx.z_as_relative = false
	_fx.z_index = -2  # paper and splinters fly in front of the walls, behind Desire and him
	add_child(_fx)
	_apply_on()
	_apply_art()


func _sprite(id: String, at: Vector2) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.texture = HallSet.tex(id)
	s.position = at
	add_child(s)
	return s


func _balcony(id: StringName, w: Vector3, pic: String) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.name = "Balcony_%s" % String(id)
	body.collision_layer = Actor.L_ONEWAY
	body.collision_mask = 0
	body.add_to_group(&"oneway")
	body.position = Vector2(w.x, w.z)
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = Vector2(w.y - w.x, 8.0)
	cs.shape = rs
	cs.position = Vector2((w.y - w.x) * 0.5, 4.0)
	cs.one_way_collision = true
	body.add_child(cs)
	var s: Sprite2D = Sprite2D.new()
	s.name = "Art"
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.texture = HallSet.tex(pic)
	s.position = Vector2(0.0, -float(BALUSTRADE_H))
	body.add_child(s)
	# 15: a crimson banner hangs under each balcony, between its corbels (it goes with the balcony when that falls)
	var bn: Sprite2D = Sprite2D.new()
	bn.name = "Banner"
	bn.centered = false
	bn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bn.texture = HallSet.tex("banner")
	bn.position = Vector2(roundf((w.y - w.x) * 0.5) - 8.0, 10.0)
	body.add_child(bn)
	add_child(body)
	balconies[id] = body


## The walk line of a balcony (x0, x1, y), or a zero vector when it is gone.
func walk_line(id: StringName) -> Vector3:
	var b: StaticBody2D = balconies.get(id) as StaticBody2D
	if b == null or dropping.has(id) or not b.visible or b.process_mode == Node.PROCESS_MODE_DISABLED:
		return Vector3.ZERO
	var w: Vector3 = {&"t1": T1, &"t2": T2, &"r": TR}[id] as Vector3
	return w


## ARENA ART on: the Hall's own floor (hall_floor.png: dark polished stone, the windows' reflections, the dim brass sigil) and the old dressing
## gives way to the painting; off: the Run 16 floor and dressing.
func _apply_art() -> void:
	_art = HallSet.painted()
	if floor_sprite != null and is_instance_valid(floor_sprite):
		if _old_floor == null:
			_old_floor = floor_sprite.texture
		floor_sprite.texture = HallSet.tex("hall_floor") if _art else _old_floor
	if dressing != null and is_instance_valid(dressing):
		dressing.art = _art
	var st: Variant = get_parent().get(&"stone") if get_parent() != null else null
	if st is ChamberDressing.StoneShell:
		(st as ChamberDressing.StoneShell).skip = Rect2(16.0, FLOOR_Y, 1120.0, 64.0) if _art else Rect2()  # Run 19 C: the floor picture shows whole
	if st is CanvasItem:
		(st as CanvasItem).queue_redraw()  # the Lip and the steps outside take the Cloister's stone with the art


func _apply_on() -> void:
	var o: bool = HallSet.on()
	visible = o
	for id: StringName in balconies:
		var b: StaticBody2D = balconies[id]
		b.process_mode = Node.PROCESS_MODE_INHERIT if (o and not dropping.has(id) and b.visible) else Node.PROCESS_MODE_DISABLED
	for h: Node2D in hooks:
		if not o:
			h.visible = false


## The Hall's stage (ArenaStack.stage_set). `instant`: a checkpoint or a restart lands straight on the stage's state.
func set_stage(n: int, instant: bool = false) -> void:
	if n <= stage and not instant:
		return
	var was: int = stage
	stage = n
	if n >= 1 and was < 1:
		_paper(PAPER_S1, false, instant)
		_break_some(2)
	if n >= 3 and was < 3:
		rain.clear()  # session 6 (the Hall won): stillness: the storm through the window stops, the paper settles, dust hangs in the light
		for k: int in papers.size():
			papers[k] = Vector4(papers[k].x, FLOOR_Y - 1.0, 0.0, papers[k].w)
		for k: int in DUST_N:
			dust.append(Vector3(_rng.randf_range(80.0, 1100.0), _rng.randf_range(-120.0, 280.0), _rng.randf_range(0.0, 6.28)))
	if n >= 2 and was < 2:
		for k: int in RAIN_N:
			rain.append(Vector2(_rng.randf_range(RAIN_X.x, RAIN_X.y + 120.0), _rng.randf_range(CEIL_Y, FLOOR_Y)))
		strike_in = 90
		_paper(PAPER_S2, true, instant)
		_break_some(3)
		_drop_chandelier(FALLER, instant)
		_drop_balcony(&"t2", instant)


## The east wall bursts (FinaleRoom._break_wall): the east balcony goes with it.
func breach(instant: bool = false) -> void:
	_drop_balcony(&"r", instant)


func _drop_balcony(id: StringName, instant: bool) -> void:
	var b: StaticBody2D = balconies.get(id) as StaticBody2D
	if b == null or dropping.has(id) or not b.visible:
		return
	b.process_mode = Node.PROCESS_MODE_DISABLED  # no floor from the first tick it goes
	if instant:
		b.visible = false
		return
	dropping[id] = 0.0
	Events.camera_shake.emit(2, 10)
	var w: Vector3 = {&"t1": T1, &"t2": T2, &"r": TR}[id] as Vector3
	_splinter(Vector2((w.x + w.y) * 0.5, w.z), 14, Color("4b4357"))


func _drop_chandelier(i: int, instant: bool) -> void:
	if i < 0 or i >= chandeliers.size() or falling.has(i):
		return
	var hook: Node2D = hooks[i]
	hook.visible = false  # it is no grapple point any more
	if hero != null and is_instance_valid(hero):
		var g: Variant = hero.get(&"grapple")
		if g != null and (g as Object).get(&"anchor_node") == hook:
			(g as Object).call(&"cancel", &"chandelier")
	chains[i].region_rect = Rect2(0.0, 0.0, 3.0, FLOOR_Y - 24.0 - CEIL_Y)  # session 4 (03): the chain still hangs, down into the wreck
	if instant:
		_land_chandelier(i)
		return
	falling[i] = 0.0


func _land_chandelier(i: int) -> void:
	falling.erase(i)
	var s: Sprite2D = chandeliers[i]
	s.texture = HallSet.tex("chandelier_down")
	s.position = Vector2(CHANDELIER_X[i] - 44.0, FLOOR_Y - 32.0)
	s.z_as_relative = false
	s.z_index = -2  # session 4 (the critic could not see it): in front of the walls and the pews, behind Desire and him


const BREAK_ORDER: Array[int] = [3, 0, 5, 1, 6, 2, 4]  ## the pews a stage change breaks, in this order (the rest break under Desire)


func _break_some(n: int) -> void:
	var done: int = 0
	for i: int in BREAK_ORDER:
		if done >= n:
			return
		if i < pews.size() and not pew_broken[i]:
			_break_pew(i)
			done += 1


func _break_pew(i: int) -> void:
	if i < 0 or i >= pews.size() or pew_broken[i]:
		return
	pew_broken[i] = true
	pews[i].texture = HallSet.tex("pew_broken")
	_splinter(pews[i].position + Vector2(18.0, 8.0), 8, Color("6b4230"))


func _splinter(at: Vector2, n: int, _c: Color) -> void:
	for k: int in n:
		splinters.append(Vector4(at.x + _rng.randf_range(-12.0, 12.0), at.y, _rng.randf_range(-2.0, 2.0), _rng.randf_range(-4.0, -1.5)))


func _paper(n: int, from_window: bool, instant: bool) -> void:
	for k: int in n:
		var x: float = _rng.randf_range(1000.0, 1130.0) if from_window else _rng.randf_range(40.0, 1100.0)
		var y: float = _rng.randf_range(-40.0, 120.0) if from_window else _rng.randf_range(-170.0, 40.0)
		var vx: float = _rng.randf_range(-1.6, -0.6) if from_window else _rng.randf_range(-0.3, 0.3)
		if instant:
			x = _rng.randf_range(40.0, 1100.0)
			y = FLOOR_Y - 1.0
		papers.append(Vector4(x, y, vx, _rng.randf_range(0.0, 6.28)))


func _physics_process(_delta: float) -> void:
	if HallSet.painted() != _art:
		_apply_art()
	var o: bool = HallSet.on()
	if o != visible:
		_apply_on()
	if not o:
		return
	# the pews break where Desire's body passes low through them
	if desire != null and is_instance_valid(desire) and desire.visible and desire.has_method(&"body_rect"):
		var br: Rect2 = desire.call(&"body_rect") as Rect2
		for i: int in pews.size():
			if not pew_broken[i] and br.intersects(Rect2(pews[i].position + Vector2(4.0, 6.0), Vector2(28.0, 16.0))):
				_break_pew(i)
	for i: int in falling.keys():
		var v: float = minf(falling[i] + 0.45, 11.0)
		falling[i] = v
		var s: Sprite2D = chandeliers[i]
		s.position.y += roundf(v)
		if s.position.y + 60.0 >= FLOOR_Y:
			_land_chandelier(i)
			Events.camera_shake.emit(4, 14)
			_splinter(Vector2(CHANDELIER_X[i], FLOOR_Y - 4.0), 16, Color("9c6a42"))
	for id: StringName in dropping.keys():
		var v2: float = minf(dropping[id] + 0.5, 12.0)
		dropping[id] = v2
		var b: StaticBody2D = balconies[id]
		b.position.y += roundf(v2)
		if b.position.y > FLOOR_Y + 80.0:
			dropping.erase(id)
			b.visible = false
	for k: int in dust.size():
		var m: Vector3 = dust[k]
		m.z += 0.01
		dust[k] = Vector3(m.x + sin(m.z * 0.7) * 0.08, m.y - 0.06 + cos(m.z) * 0.05, m.z)  # drifting up, very slowly
	# s2: the storm through the burst rose window: rain blown west, a lightning stroke in the far layer now and then (never the screen)
	for k: int in rain.size():
		var r: Vector2 = rain[k] + Vector2(-2.0, 7.0)
		if r.y > FLOOR_Y or r.x < RAIN_X.x - 60.0:
			r = Vector2(_rng.randf_range(RAIN_X.x + 40.0, RAIN_X.y + 120.0), CEIL_Y + _rng.randf_range(0.0, 60.0))
		rain[k] = r
	if stage == 2 and arena != null and is_instance_valid(arena) and rain.size() > 0:
		strike_in -= 1
		if strike_in <= 0:
			arena.strike(3)
			strike_in = _rng.randi_range(STRIKE_GAP.x, STRIKE_GAP.y)
	for k: int in papers.size():
		var p: Vector4 = papers[k]
		if p.y < FLOOR_Y - 1.0:
			p.w += 0.07
			p.x += p.z + sin(p.w) * 0.6
			p.y = minf(p.y + 0.55 + 0.35 * absf(sin(p.w)), FLOOR_Y - 1.0)
			p.z *= 0.995
			papers[k] = p
	var keep: Array[Vector4] = []
	for sp: Vector4 in splinters:
		var q: Vector4 = sp
		q.x += q.z
		q.y += q.w
		q.w += 0.3
		if q.y < FLOOR_Y:
			keep.append(q)
	splinters = keep
	_fx.queue_redraw()


## A hook ring under a chandelier: the grapple holds here (GrappleRing's contract: group grapple_ring + anchor_radius). Drawn by the picture.
class HookPoint:
	extends Node2D
	var anchor_radius: float = 10.0

	func _ready() -> void:
		add_to_group(&"grapple_ring")


## The paper and the splinters, whole pixels, the background's own colours (never brighter than the play band allows).
class FxLayer:
	extends Node2D
	const PAGE: Color = Color("8f8aa0")
	const PAGE_LO: Color = Color("5e6a90")
	const WOOD: Color = Color("6b4230")
	const RAIN: Color = Color("767f9e")
	const DUST: Color = Color("b3a2c4")  ## dream_08: motes in the still light (1 px, never a glow)
	var _set: HallSet = null

	func set_owner_set(s: HallSet) -> void:
		_set = s

	func _draw() -> void:
		if _set == null:
			return
		for p: Vector4 in _set.papers:
			var x: float = roundf(p.x)
			var y: float = roundf(p.y)
			if p.y >= HallSet.FLOOR_Y - 1.0:
				draw_rect(Rect2(x, y, 3.0, 1.0), PAGE_LO)
			elif sin(p.w * 2.0) > 0.0:
				draw_rect(Rect2(x, y, 3.0, 2.0), PAGE)
				draw_rect(Rect2(x, y + 1.0, 3.0, 1.0), PAGE_LO)
			else:
				draw_rect(Rect2(x + 1.0, y - 1.0, 1.0, 3.0), PAGE)
		for r: Vector2 in _set.rain:
			var x: float = roundf(r.x)
			var y: float = roundf(r.y)
			draw_rect(Rect2(x, y, 1.0, 3.0), RAIN)
			draw_rect(Rect2(x - 1.0, y + 3.0, 1.0, 3.0), RAIN)
		for m: Vector3 in _set.dust:
			if posmod(int(m.z * 10.0), 9) != 0:  # a mote now and then catches the light and goes dark: they twinkle
				draw_rect(Rect2(roundf(m.x), roundf(m.y), 1.0, 1.0), DUST)
		for s: Vector4 in _set.splinters:
			draw_rect(Rect2(roundf(s.x), roundf(s.y), 2.0, 1.0), WOOD)
