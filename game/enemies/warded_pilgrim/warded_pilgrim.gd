class_name WardedPilgrim
extends IchorEnemy
## ENEMIES.md row 1, the Warded Pilgrim (human: a pilgrim fused to a reliquary door). One verb: he WALKS AT YOU behind a front ward
## that blocks every frontal blow and shot (a steel spark and a "tink", no damage), and at shove_range_px SHOVES with it (red tell,
## 20 ticks: dodge it).
## The answer: GRAPPLE (E) the ward. The ward carries a hook point (group grapple_ring): the hook latches it, the ward is yanked
## aside and falls, he is stunned yank_stun_f ticks with his front open, and the rope pulls you in to him. Or get behind him: he
## turns slowly (turn_delay_f), so a dash through or a jump over leaves his back open.

const WOOD: Array[Color] = [Color("3b221f"), Color("6b4230"), Color("9c6a42")]
const IRON: Array[Color] = [Color("2e2742"), Color("4a4166"), Color("766c98")]
const INK_C: Color = Color("0b0912")
const STUD: Color = Color("e08a14")
const WARD_W: int = 11
const WARD_H: int = 34

var ward_up: bool = true
var ward_down_f: int = 0
var yanks: int = 0  ## tests
var ward: WardArt = null
var hook: WardHook = null
var _turn_wait: int = 0


func _setup() -> void:
	ward = WardArt.new()
	ward.name = "Ward"
	ward.pilgrim = self
	add_child(ward)
	hook = WardHook.new()
	hook.name = "WardHook"
	hook.anchor_radius = float(data.get("ward_hook_radius", 12))
	add_child(hook)
	_place_hook()


func _place_hook() -> void:
	hook.position = Vector2(float(facing) * 15.0, -26.0)


func _think() -> void:
	if hero == null:
		return
	# he turns slowly: the hero who got behind him has turn_delay_f ticks on his back
	var want: int = 1 if hero_dx() > 0.0 else -1
	if want != facing:
		_turn_wait += 1
		velocity.x = 0.0
		if _turn_wait >= int(data.get("turn_delay_f", 40)):
			facing = want
			_turn_wait = 0
		return
	_turn_wait = 0
	if cooldown_f <= 0 and ward_up and hero_dist() <= float(data.get("shove_range_px", 46)) and absf(hero.global_position.y - global_position.y) < 40.0:
		begin_attack(&"shove")
		return
	if hero_dist() > 30.0:
		walk_to_x(hero.global_position.x, 30.0)
		if state != &"move":
			set_state(&"move")
	else:
		velocity.x = 0.0


func _tick() -> void:
	super._tick()
	if dead:
		return
	_place_hook()
	_stop_pull_short()
	if not ward_up:
		ward_down_f -= 1
		if ward_down_f <= 0 and state != &"stagger":
			_raise_ward()
	elif _hooked():
		yank()


## Lead (b1 critic): the rope pulls him in, but never into the Pilgrim: it lets go STOP_PX in front of the body.
const STOP_PX: float = 22.0


func _stop_pull_short() -> void:
	if hero == null or hero.grapple == null or hero.grapple.anchor_node != hook:
		return
	if hero.grapple.phase in [Grapple.PHASE_PULL, Grapple.PHASE_HOLD] and hero_dist() <= STOP_PX + 8.0:
		hero.grapple.cancel(&"drop")


## The hero's hook is in the ward and the rope is pulling.
func _hooked() -> bool:
	if hero == null or hero.grapple == null:
		return false
	var g: Grapple = hero.grapple
	return g.anchor_node == hook and g.phase in [Grapple.PHASE_PULL, Grapple.PHASE_HOLD]


## The ward is torn aside: it falls in front of him, he is stunned with his front open, the hook point is gone until he lifts it again.
func yank() -> void:
	if not ward_up:
		return
	yanks += 1
	ward_up = false
	ward_down_f = int(data.get("ward_down_f", 180))
	hook.remove_from_group(Grapple.RING_GROUP)
	hook.visible = false
	ward.fall()
	play_sound(&"yank")
	Events.camera_shake.emit(2, 6)
	stagger(int(data.get("yank_stun_f", 90)))
	# b2 critic: he reels back AWAY from the hero (never ends up inside his legs): a 220 px/s slide that decays
	_kb = -signf(hero_dx()) * 220.0 if hero != null else -float(facing) * 220.0


func _raise_ward() -> void:
	ward_up = true
	hook.add_to_group(Grapple.RING_GROUP)
	hook.visible = true
	ward.raise()


## The ward blocks every frontal blow and shot while it is up (a hit from behind lands in full).
func _modify_damage(info: HitInfo) -> int:
	if ward_up and from_front(info):
		return -1
	return info.damage


func _on_died() -> void:
	ward.fall()
	hook.remove_from_group(Grapple.RING_GROUP)


## The shove clip: frames 0-3 lean back (the tell), 4-6 the push, 7-8 the recovery; the walk and idle as drawn.
func _frame_index() -> int:
	if clip == &"shove":
		var tell_f: int = maxi(int(atk.get("tell_f", 20)), IchorEnemy.MIN_TELL_F)
		match state:
			&"tell":
				return mini(3, (state_f * 4) / tell_f)
			&"attack":
				return 4 + mini(2, (state_f * 3) / maxi(int(atk.get("active_f", 8)), 1))
			_:
				return 7 + (state_f / 8) % 2  # i23c: the recovery's two drawings trade every 8 ticks (each was held 15)
	return super._frame_index()


## The point the grapple hook latches: the middle of the ward. Same shape as GrappleRing (group + anchor_radius), drawn by WardArt.
class WardHook extends Node2D:
	var anchor_radius: float = 12.0

	func _ready() -> void:
		add_to_group(Grapple.RING_GROUP)


## The reliquary ward, drawn in code at native size (lead, b1 critic: it must read as a warded reliquary, not a door): a steel casket
## face with a darker frame, three rune glyphs and two glow lines in the family Ichor colour, and the hook stud in the middle (where to
## grapple). During the shove's tell the runes, the glow lines and the frame burn RED (bright / mid every 2 ticks) for the whole tell.
## Yanked: it lies flat on the floor in front of him until he lifts it.
class WardArt extends Node2D:
	const STEEL: Array[Color] = [Color("2e2742"), Color("4a4166"), Color("766c98"), Color("b5b4d0")]
	const RUNES: Array[Array] = [  ## 3 x 3 glyphs (1 = lit)
		[1, 0, 1, 0, 1, 0, 1, 0, 1], [0, 1, 0, 1, 1, 1, 0, 1, 0], [1, 1, 1, 0, 0, 1, 1, 1, 1]]
	var pilgrim: WardedPilgrim = null
	var down: bool = false
	var _t: int = 0

	func fall() -> void:
		down = true
		queue_redraw()

	func raise() -> void:
		down = false
		queue_redraw()

	func _physics_process(_delta: float) -> void:
		_t += 1
		if _t % 4 == 0 or pilgrim.state in [&"tell", &"attack"]:
			queue_redraw()

	func _draw() -> void:
		if pilgrim == null:
			return
		var f: int = pilgrim.facing
		var glow: Color = pilgrim.aura_color
		var glow_hi: Color = (IchorEnemy.AURA.get(pilgrim.family, IchorEnemy.AURA[&"human"]) as Array)[1] as Color
		var red: bool = pilgrim.state == &"tell" and pilgrim.tell_mark.kind == &"red"
		if red:
			var tc: Array = IchorEnemy.TELL_COLORS[&"red"]
			var bright: bool = (pilgrim.tell_mark.t / 2) % 2 == 0
			glow = tc[1] as Color
			glow_hi = (tc[0] if bright else tc[2]) as Color
		if down:
			if pilgrim.dead and IchorEnemy.deaths_on():
				if pilgrim.death_cut() >= 0.5:  # Run 31 F: the dropped ward goes halfway through the body's dissolve (no blink)
					return
			elif pilgrim.dead and pilgrim.state_f > IchorEnemy.DIE_F - 16 and (pilgrim.state_f / 2) % 2 == 1:
				return
			var x0: float = 10.0 if f > 0 else -44.0
			draw_rect(Rect2(x0 - 1, -5, WARD_H + 2, 5), INK_C)
			draw_rect(Rect2(x0, -4, WARD_H, 3), STEEL[1])
			draw_rect(Rect2(x0, -4, WARD_H, 1), STEEL[2])
			for k: int in 3:
				draw_rect(Rect2(x0 + 6.0 + float(k) * 9.0, -3, 3, 1), STEEL[0])  # the runes have gone dark
			return
		var push: float = 0.0
		if pilgrim.state == &"attack":
			push = 6.0
		elif pilgrim.state == &"tell":
			push = -2.0
		var lx: float = 9.0 + push
		var top: float = -42.0
		var r: Rect2 = Rect2(Vector2(lx if f > 0 else -lx - WARD_W, top), Vector2(WARD_W, WARD_H))
		# the casket: ink rim, a dark steel frame, a lighter face, a lit outer edge (light from the top left)
		draw_rect(r.grow(1.0), INK_C)
		draw_rect(r, STEEL[0] if not red else glow)
		var face: Rect2 = r.grow(-1.0)
		draw_rect(face, STEEL[1])
		draw_rect(Rect2(face.position, Vector2(face.size.x, 1)), STEEL[2])
		draw_rect(Rect2(face.position.x, face.position.y, 1, face.size.y), STEEL[2])
		# a pointed cap: the reliquary's roof
		var cx: float = r.get_center().x
		draw_rect(Rect2(cx - 3.0, top - 3.0, 7, 2), INK_C)
		draw_rect(Rect2(cx - 1.0, top - 5.0, 3, 2), INK_C)
		draw_rect(Rect2(cx - 2.0, top - 2.0, 5, 1), STEEL[2])
		draw_rect(Rect2(cx, top - 4.0, 1, 2), STEEL[3])
		# two Ichor glow lines down the face
		for gx: float in [face.position.x + 1.0, face.end.x - 2.0]:
			draw_rect(Rect2(gx, face.position.y + 2.0, 1, face.size.y - 4.0), glow)
		# three rune glyphs (top, under the stud, bottom), lit in the bright family colour
		var ys: Array[float] = [face.position.y + 3.0, face.position.y + 20.0, face.end.y - 6.0]
		for k: int in 3:
			var g: Array = RUNES[k]
			for i: int in 9:
				if int(g[i]) == 1:
					draw_rect(Rect2(Vector2(cx - 1.0 + float(i % 3), ys[k] + float(i / 3)), Vector2.ONE), glow_hi)
		# the hook point: a steel ring with an Ichor stud (pulses every 30 ticks like the lab's grapple rings): grapple here
		var c: Vector2 = Vector2(cx, -26.0).round()
		var gold: Color = WardedPilgrim.STUD if (_t / 30) % 2 == 0 else Color("ffc934")
		draw_rect(Rect2(c + Vector2(-2, -2), Vector2(5, 5)), INK_C)
		draw_rect(Rect2(c + Vector2(-1, -1), Vector2(3, 3)), STEEL[3])
		draw_rect(Rect2(c, Vector2.ONE), gold)
