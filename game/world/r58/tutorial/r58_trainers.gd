class_name R58Trainers
extends RefCounted
## Run 58 T: the tutorial's training pieces (docs/goal58/TUTORIAL_DESIGN.md v3 section 2), grey stand-ins lane Y dresses (group
## r58t_trainer, meta kind / id / lit; signal struck). Every piece only REPORTS what happened (a landing, a blow, a crossing, a parry);
## R58Lessons decides what counts and lights the gate's lamps. The hazards never take him below 1 HP (hurt()).

const LIT: Color = Color("ffd38a")  ## the next thing that counts (warm lamp light, never parry gold)
const DARK: Color = Color("6e6a78")
const DONE: Color = Color("8a9a7a")
# R62T begin
const R62_WAITING: Color = Color("b7b1c6")  ## Run 62 T: a pad still to stand on (lighter than DARK, cooler than LIT; never gold)
# R62T end
const RED: Color = Color("e0314a")  ## danger: dodge it (the palette's crimson)
const GOLD: Color = Color("ffc934")  ## parry only
const STRAW: Color = Color("b8a58a")
const WOOD: Color = Color("6b4230")
const IRON: Color = Color("5a6070")
const INK: Color = Color("12081a")


## A hazard's blow on the hero: 1 HP and a knock, never below 1 HP (DESIGN rule: the tutorial's own pieces never kill). Gold = parryable.
static func hurt(tree: SceneTree, hero: Hero, rect: Rect2, owner_node: Node, source: Vector2, gold: bool, shot: Node, marked: Array[Hurtbox]) -> bool:
	if hero == null or tree == null:
		return false
	if hero.hp <= 1 and not hero.invulnerable:
		hero.hp = 2  # the blow lands (stagger, flash) but leaves him at 1
	var knock: Vector2 = Vector2(signf(hero.global_position.x - source.x) * 120.0, -100.0)
	return ForestHazards.hit_hero(tree, rect, owner_node, 1, source, knock, marked, gold, shot)


## The base: a Node2D in group r58t_trainer with its kind / id / lit metas (lane Y's handshake).
class Piece extends Node2D:
	signal struck(by: Node)
	var kind: String = ""
	var id: String = ""
	var lit: bool = false:
		set(v):
			lit = v
			set_meta(&"lit", v)
			queue_redraw()
	var done: bool = false:
		set(v):
			done = v
			set_meta(&"done", v)
			set_meta(&"down", v)  # lane Y: a target that tipped
			queue_redraw()

	func _init(k: String = "", i: String = "") -> void:
		kind = k
		id = i
		set_meta(&"kind", k)
		set_meta(&"id", i)
		set_meta(&"lit", false)

	func _ready() -> void:
		add_to_group(&"r58t_trainer")
		add_to_group(&"r58t_grey")  # the grey drawing is this node's own _draw (lane Y hides it while its art is ON)

	func reset_phase() -> void:
		pass


## A floor plate (lesson 1's Marks, the lit block tops, the lit lips): position = its centre on the surface.
class Mark extends Piece:
	var w: float = 40.0

	func _init(i: String = "", width: float = 40.0) -> void:
		super("mark", i)
		w = width
		set_meta(&"w", width)

	func contains_x(x: float) -> bool:
		return absf(x - global_position.x) <= w * 0.5

	func _draw() -> void:
		var c: Color = R58Trainers.LIT if lit else (R58Trainers.DONE if done else R58Trainers.DARK)
		draw_rect(Rect2(roundf(-w * 0.5), -3.0, w, 3.0), c)
		if lit:
			draw_rect(Rect2(roundf(-w * 0.5), -5.0, 2.0, 2.0), c)
			draw_rect(Rect2(roundf(w * 0.5) - 2.0, -5.0, 2.0, 2.0), c)
		# R62T begin
		elif not done and R63Scope.yard():  # Run 62 T (the readers, round 2: "only one pad is clearly marked"): a pad still to stand on shows its corners too (Run 63 W: behind WORLD > R63 YARD)
			draw_rect(Rect2(roundf(-w * 0.5), -5.0, 2.0, 2.0), R62_WAITING)
			draw_rect(Rect2(roundf(w * 0.5) - 2.0, -5.0, 2.0, 2.0), R62_WAITING)
			draw_rect(Rect2(roundf(-w * 0.5), -3.0, w, 1.0), R62_WAITING)
		# R62T end


## A hurtbox piece: Target (a straw post, chalk ring), Post (the combo post), Sack (hung), IronPost, Hollow-like stand-ins.
class Struck extends Piece:
	var hurtbox: Hurtbox = Hurtbox.new()
	var hits: int = 0
	var last_hit_tick: int = -1000
	var last_info: HitInfo = null
	var size: Vector2 = Vector2(16.0, 40.0)  ## the body, feet at the node (bottom centre)
	var rock_f: int = 0
	var tick: int = 0

	func _init(k: String = "target", i: String = "", sz: Vector2 = Vector2(16.0, 40.0)) -> void:
		super(k, i)
		size = sz

	func _ready() -> void:
		super()
		hurtbox.name = "Hurtbox"
		hurtbox.team = &"enemy"
		hurtbox.rect = Rect2(-size.x * 0.5, -size.y, size.x, size.y)
		hurtbox.layer_bit = Actor.L_ENEMY_HURT
		hurtbox.actor = self
		hurtbox.on_hit = _on_hit
		add_child(hurtbox)

	var last_air: bool = false  ## the last blow came while he was in the air (lesson 8)
	var last_aimed: bool = false  ## the last blow was aimed with the pointer or the stick (the weapon room's behind target)
	var last_facing: bool = false  ## he faced it when the last blow landed
	var last_hit_frame: int = -1
	var hit_ticks: Array[int] = []  ## the ticks of the last blows (lesson 7's strings)
	var hits_total: int = 0  ## R59T: blows ever landed (never reset)

	func _on_hit(info: HitInfo) -> bool:
		if info.team != &"hero":
			return false
		hits += 1
		hits_total += 1  # R59T: every blow ever (the person probe; the judges reset `hits`)
		last_hit_tick = tick
		last_info = info
		var h: Hero = info.attacker as Hero
		last_air = h != null and not h.is_on_floor()
		last_aimed = h != null and h.input.aim_source in [&"mouse", &"stick"]  # the blow was aimed with the pointer (or the stick)
		last_facing = h != null and float(h.facing) == signf(global_position.x - h.global_position.x)  # he faced it (any way: the pointer, or turned by the keys)
		last_hit_frame = Engine.get_physics_frames()
		hit_ticks.append(tick)
		if hit_ticks.size() > 8:
			hit_ticks.pop_front()
		rock_f = 8
		struck.emit(info.attacker)
		return true

	func _physics_process(_d: float) -> void:
		tick += 1
		if rock_f > 0:
			rock_f -= 1
			queue_redraw()

	func _draw() -> void:
		var lean: float = 1.0 if rock_f > 4 else 0.0
		var c: Color = R58Trainers.STRAW if kind != "post" else R58Trainers.WOOD
		if done and kind == "target":
			draw_rect(Rect2(-size.y * 0.5, -6.0, size.y, 6.0), R58Trainers.DONE)  # tipped over, lying on the floor
			return
		draw_rect(Rect2(-2.0, -size.y, 4.0, size.y), R58Trainers.WOOD)
		draw_rect(Rect2(roundf(-size.x * 0.5 + lean), -size.y, size.x, size.y - 8.0), c)
		if lit:
			draw_rect(Rect2(roundf(-size.x * 0.5 + lean), -size.y - 4.0, size.x, 2.0), R58Trainers.LIT)
			draw_rect(Rect2(roundf(-3.0 + lean), -size.y * 0.6, 6.0, 6.0), R58Trainers.LIT)


## A target on a pulley (lesson 6's T3, lesson 13's moving one): it rides up and down `travel` px.
class Pulley extends Struck:
	var base_y: float = 0.0
	var travel: float = 60.0
	var period: int = 150

	func _ready() -> void:
		super()
		base_y = position.y

	func _physics_process(d: float) -> void:
		super(d)
		position.y = roundf(base_y - (0.5 - 0.5 * cos(TAU * float(tick % period) / float(period))) * travel)

	func reset_phase() -> void:
		tick = 0
		position.y = base_y


## A hung sack (lesson 8): the node is the ROPE PIVOT (lane Y), the bag hangs `rope` px under it (its bottom at rope + size.y); an
## optional swing (S3) moves the bag whole pixels left and right (`angle` for Y's pre-rotated drawings: never rotated in Godot).
class Sack extends Struck:
	var swing: float = 0.0
	var period: int = 160
	var rope: float = 40.0
	var angle: float = 0.0
	var _dx: float = 0.0

	func _init(i: String = "", sw: float = 0.0) -> void:
		super("sack", i, Vector2(16.0, 24.0))
		swing = sw

	func _ready() -> void:
		set_meta(&"rope", rope)
		super()
		hurtbox.rect = Rect2(-size.x * 0.5, rope, size.x, size.y)

	func bottom_y() -> float:
		return global_position.y + rope + size.y

	func _physics_process(d: float) -> void:
		super(d)
		if swing > 0.0:
			_dx = roundf(sin(TAU * float(tick % period) / float(period)) * swing)
			angle = asin(clampf(_dx / (rope + size.y * 0.5), -1.0, 1.0))
			hurtbox.rect = Rect2(_dx - size.x * 0.5, rope, size.x, size.y)
			queue_redraw()

	func reset_phase() -> void:
		tick = 0
		_dx = 0.0
		angle = 0.0
		hurtbox.rect = Rect2(-size.x * 0.5, rope, size.x, size.y)

	func _draw() -> void:
		draw_line(Vector2.ZERO, Vector2(_dx, rope), R58Trainers.WOOD, 1.0)
		var r: Rect2 = Rect2(_dx - size.x * 0.5, rope, size.x, size.y)
		draw_rect(r, R58Trainers.DONE if done else R58Trainers.STRAW)
		if lit and not done:
			draw_rect(Rect2(r.position.x, r.end.y, size.x, 2.0), R58Trainers.LIT)
			draw_rect(Rect2(_dx - 3.0, rope + size.y * 0.4, 6.0, 6.0), R58Trainers.LIT)


## The RedBag: a sandbag on a rope. Idle it hangs still; armed (the pressure beat) it shows a 40-tick RED tell (it shudders, its rim red),
## then swings ONE pass of `period` ticks (amplitude `amp` rad) and rests REST_F ticks; a touch during the swing = hurt() (red, dodge it).
class RedBag extends Piece:
	const TELL_F: int = 40
	const REST_F: int = 70
	var pivot: Vector2 = Vector2.ZERO  ## world (the node sits on it: lane Y's origin)
	var rope: float = 70.0
	var angle: float = 0.0  ## radians, 0 = hanging straight down (lane Y picks a pre-rotated drawing by it)
	var amp: float = 1.05
	var period: int = 90
	var armed: bool = false
	var phase: StringName = &"idle"  ## idle, tell, swing, rest
	var phase_f: int = 0
	var hero: Hero = null
	var hits_given: int = 0
	var _marked: Array[Hurtbox] = []
	var bag_size: Vector2 = Vector2(28.0, 34.0)  # lane Y draws it ~30 x 40: the hit is a little inside the drawing, never outside

	func _init(i: String = "") -> void:
		super("redbag", i)

	func bag_centre() -> Vector2:
		var th: float = 0.0
		if phase == &"swing":
			th = amp * sin(TAU * float(phase_f) / float(period))
		return (pivot + Vector2(sin(th), cos(th)) * rope).round()

	func bag_rect() -> Rect2:
		return Rect2(bag_centre() - bag_size * 0.5, bag_size)

	func arm(on: bool) -> void:
		if armed == on:
			return
		armed = on
		phase = &"tell" if on else &"idle"
		phase_f = 0
		set_meta(&"phase", String(phase))

	func reset_phase() -> void:
		phase = &"tell" if armed else &"idle"
		phase_f = 0
		_marked.clear()

	func _physics_process(_d: float) -> void:
		phase_f += 1
		match phase:
			&"tell":
				if phase_f >= TELL_F:
					phase = &"swing"
					phase_f = 0
					_marked.clear()
			&"swing":
				if hero != null and is_instance_valid(hero):
					if R58Trainers.hurt(get_tree(), hero, bag_rect(), self, bag_centre(), false, null, _marked):
						hits_given += 1
				if phase_f >= period:
					phase = &"rest"
					phase_f = 0
			&"rest":
				if phase_f >= REST_F:
					phase = &"tell" if armed else &"idle"
					phase_f = 0
		set_meta(&"phase", String(phase))
		set_meta(&"rope", rope)
		global_position = pivot
		angle = amp * sin(TAU * float(phase_f) / float(period)) if phase == &"swing" else 0.0
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = bag_centre() - pivot
		var shake: float = 0.0
		if phase == &"tell":
			shake = 1.0 if (phase_f / 3) % 2 == 0 else -1.0
		draw_line(Vector2.ZERO, c, R58Trainers.WOOD, 1.0)
		var r: Rect2 = Rect2(c - bag_size * 0.5 + Vector2(shake, 0.0), bag_size)
		draw_rect(r, Color("5a4a3a") if not armed else Color("6a3a3a"))
		if phase == &"tell" or phase == &"swing":
			draw_rect(r, R58Trainers.RED, false, 1.0)
			draw_rect(Rect2(r.position + Vector2(2.0, 2.0), Vector2(r.size.x - 4.0, 2.0)), R58Trainers.RED)


## The Log (lesson 2's pressure): rocks RED for TELL_F ticks at its start, then rolls left ROLL_PX a tick along the floor to x_end, waits,
## and comes again. A touch on his feet while he is on the floor = hurt() (red). R58Lessons reads x_prev / position.x to see it pass under him.
class Log extends Piece:
	const TELL_F: int = 40
	const ROLL_PX: float = 3.0
	const WAIT_F: int = 60
	var x_start: float = 0.0  ## world
	var x_end: float = 0.0
	var floor_y: float = 320.0
	var armed: bool = false
	var phase: StringName = &"idle"
	var phase_f: int = 0
	var x_prev: float = 0.0
	var hero: Hero = null
	var angle: float = 0.0  ## its roll (lane Y)
	var _marked: Array[Hurtbox] = []

	func _init(i: String = "") -> void:
		super("log", i)

	func arm(on: bool) -> void:
		armed = on
		reset_phase()

	func reset_phase() -> void:
		phase = &"tell" if armed else &"idle"
		phase_f = 0
		global_position = Vector2(x_start, floor_y - 8.0)
		x_prev = x_start
		angle = 0.0
		_marked.clear()

	func rect() -> Rect2:
		return Rect2(global_position + Vector2(-20.0, -8.0), Vector2(40.0, 16.0))

	func _physics_process(_d: float) -> void:
		phase_f += 1
		x_prev = global_position.x
		match phase:
			&"tell":
				if phase_f >= TELL_F:
					phase = &"roll"
					phase_f = 0
					_marked.clear()
			&"roll":
				global_position.x = roundf(global_position.x - ROLL_PX)
				angle -= ROLL_PX / 8.0
				if hero != null and is_instance_valid(hero):
					R58Trainers.hurt(get_tree(), hero, rect(), self, global_position + Vector2(-20.0, 0.0), false, null, _marked)
				if global_position.x <= x_end:
					phase = &"wait"
					phase_f = 0
					visible = false
			&"wait":
				if phase_f >= WAIT_F:
					visible = true
					reset_phase()
		set_meta(&"phase", String(phase))
		queue_redraw()

	func _draw() -> void:
		var tilt: float = 1.0 if phase == &"tell" and (phase_f / 4) % 2 == 0 else 0.0
		draw_rect(Rect2(-20.0, -8.0 - tilt, 40.0, 16.0), R58Trainers.WOOD)
		if phase == &"tell" or phase == &"roll":
			draw_rect(Rect2(-20.0, -8.0 - tilt, 40.0, 16.0), R58Trainers.RED, false, 1.0)


## The GoldPost (lesson 10 PARRY, the exam, lesson 14's quick refill): a post with a padded arm and a GOLD lamp. Its beat: a GOLD tell
## (`tell_f` ticks, the lamp lit: `tell` meta for lane Y), then the arm swings at `reach` px in front of it (the swing is a parryable gold
## blow through ForestHazards.hit_hero: shot = this node, so the hero's perfect parry calls on_parried()). With `red_first` the beat opens with
## a RED sweep (dodge it) and the GOLD beat comes `red_gap` ticks after it. Not in group `turrets` (finding 3: a parry pays its +10).
class GoldPost extends Piece:
	const GAP_F: int = 70
	const SWING_F: int = 8
	const RECOVER_F: int = 40
	const RED_TELL_F: int = 40
	var tell_f: int = 60
	var reach: float = 60.0
	var red_first: bool = false
	var red_gap: int = 30
	var active: bool = false
	var phase: StringName = &"idle"  ## idle, gap, red_tell, red_swing, red_gap, tell, swing, recover
	var phase_f: int = 0
	var hero: Hero = null
	var parried: bool = false  ## read by ForestHazards.hit_hero (a parried swing does no harm)
	var parries: int = 0
	var beat_n: int = 0  ## gold beats started
	var lamp_tick: int = -1  ## the tick the gold lamp lit (this beat)
	var strike_tick: int = -1
	var tick: int = 0
	var arm_angle: float = 0.0
	var tell: bool = false
	var _marked: Array[Hurtbox] = []

	func _init(i: String = "") -> void:
		super("gold", i)

	func reset_phase() -> void:
		phase = &"gap" if active else &"idle"
		phase_f = 0
		tell = false
		parried = false
		_marked.clear()

	func set_active(on: bool) -> void:
		if active == on:
			return
		active = on
		reset_phase()

	func swing_rect() -> Rect2:
		return Rect2(global_position + Vector2(-reach, -40.0), Vector2(reach - 4.0, 30.0))

	func on_parried(_by: Node) -> void:
		if parried:
			return
		parried = true
		parries += 1
		struck.emit(_by)

	func _physics_process(_d: float) -> void:
		tick += 1
		phase_f += 1
		match phase:
			&"gap":
				if phase_f >= GAP_F:
					_go(&"red_tell" if red_first else &"tell")
			&"red_tell":
				if phase_f >= RED_TELL_F:
					_go(&"red_swing")
			&"red_swing":
				if hero != null and is_instance_valid(hero):
					R58Trainers.hurt(get_tree(), hero, swing_rect(), self, global_position + Vector2(-8.0, -28.0), false, null, _marked)
				if phase_f >= SWING_F:
					_go(&"red_gap")
			&"red_gap":
				if phase_f >= red_gap:
					_go(&"tell")
			&"tell":
				if phase_f >= tell_f:
					_go(&"swing")
					strike_tick = tick
			&"swing":
				if hero != null and is_instance_valid(hero) and not parried:
					R58Trainers.hurt(get_tree(), hero, swing_rect(), self, global_position + Vector2(-8.0, -28.0), true, self, _marked)
				if phase_f >= SWING_F:
					_go(&"recover")
			&"recover":
				if phase_f >= RECOVER_F:
					_go(&"gap" if active else &"idle")
		tell = phase == &"tell"
		set_meta(&"tell", tell)
		set_meta(&"phase", String(phase))
		arm_angle = -1.2 if phase in [&"tell", &"red_tell"] else (0.0 if phase in [&"swing", &"red_swing"] else -0.6)
		queue_redraw()

	func _go(p: StringName) -> void:
		phase = p
		phase_f = 0
		_marked.clear()
		if p == &"tell":
			parried = false
			beat_n += 1
			lamp_tick = tick

	func _draw() -> void:
		draw_rect(Rect2(-5.0, -64.0, 10.0, 64.0), R58Trainers.WOOD)
		var lamp: Color = R58Trainers.GOLD if phase == &"tell" else (R58Trainers.RED if phase in [&"red_tell", &"red_swing"] else R58Trainers.DARK)
		draw_rect(Rect2(-4.0, -72.0, 8.0, 8.0), lamp)
		var arm_y: float = -30.0 if phase in [&"swing", &"red_swing"] else -50.0
		var arm_c: Color = R58Trainers.GOLD if phase in [&"tell", &"swing"] else (R58Trainers.RED if phase in [&"red_tell", &"red_swing"] else R58Trainers.STRAW)
		draw_rect(Rect2(-reach, arm_y, reach - 4.0, 6.0), arm_c)


# R59T begin: the parry trainer rebuilt (GG 30 Nov 18:20: "the f parry needs to send slow projectile this one is buggy ad and doenst work").
## The THROWER (WORLD > R59 TUTORIAL PASS only: data/story/r59_tutorial.json kind "thrower"): a timber post with a sling arm. Its beat: GAP_F
## ticks idle, a GOLD tell (TELL_F ticks: the sling glows, meta tell), the throw (THROW_F ticks; the shot leaves on tick THROW_AT), then it waits
## for its shot. A SHOT flies at him SLOWLY (speed px/tick) at chest height: gold = parry it (F); a perfect parry sends it back into the
## thrower (state hit). With red_first (the pressure beat) a RED shot rolls along the floor first (jump it) and the gold one follows red_gap
## ticks later. lane Y draws both (group r58t_trainer: kind thrower / shot; metas state, tell, gold, returned).
class Thrower extends Piece:
	const GAP_F: int = 50
	const TELL_F: int = 40
	const THROW_F: int = 10
	const THROW_AT: int = 4
	const HIT_F: int = 24
	const RED_GAP_F: int = 46
	var active: bool = false
	var state: StringName = &"idle"  ## idle, gap, tell, throw, wait, hit
	var state_f: int = 0
	var hero: Hero = null
	var speed: float = 1.5  ## px/tick the gold shot comes at (90 px/s: GG "slow")
	var red_first: bool = false
	var shot: Shot = null
	var red_shot: Shot = null
	var throws: int = 0  ## gold shots thrown
	var hits_back: int = 0  ## gold shots that came back into it (a perfect parry)
	var after: int = 0  ## kind thrower "after": active once this many lamps are lit (the class room's refill)
	# R60O begin
	var first_gap_f: int = GAP_F  ## Run 60 O (the readers: "nothing to parry is on screen at entry"): the gap before its FIRST throw (the R60 table: 10)
	# R60O end
	# R61O begin
	var first_tell_f: int = TELL_F  ## Run 61 O: the FIRST wind-up's length (R61 YARD's parry room: 16; the shot is slow: 1.5 px a tick)
	# R61O end
	var tick: int = 0
	var throw_tick: int = -1  ## the tick the last gold shot left the sling
	var _red_done: bool = false
	var shots_ended: int = 0  ## shots (gold or red) that ended: the room's judge reads the last one's numbers below
	var last_gold: bool = false
	var last_result: StringName = &""
	var last_throw_frame: int = -1  ## physics frame the last gold shot left
	var last_contact_frame: int = -1  ## physics frame it reached him (parried, blocked or hit), or ended

	var returns: int = 0  ## gold shots he sent back (perfect or late guard): the room's judge lights the lamp on this tick
	var last_return_frame: int = -1

	func on_return(s: Shot) -> void:
		returns += 1
		last_return_frame = s.contact_frame
		last_contact_frame = s.contact_frame

	func shot_ended(s: Shot) -> void:
		shots_ended += 1
		last_gold = s.gold
		last_result = s.result
		if s.gold:
			last_contact_frame = s.contact_frame if s.contact_frame >= 0 else Engine.get_physics_frames()

	func _init(i: String = "") -> void:
		super("thrower", i)

	func set_active(on: bool) -> void:
		if active == on:
			return
		active = on
		reset_phase()

	func reset_phase() -> void:
		state = &"gap" if active else &"idle"
		state_f = 0
		_red_done = false
		# R61O begin: a shot already freed (it ended, or its room was skipped) never goes into a typed loop variable (lane B's SKIP ROOM walk: a SCRIPT ERROR)
		for v: Variant in [shot, red_shot]:
			if v != null and is_instance_valid(v):
				(v as Node).queue_free()
		# R61O end
		shot = null
		red_shot = null
		set_meta(&"state", String(state))

	func hand() -> Vector2:
		return global_position + Vector2(-18.0, -29.0)  # lane Y's sling cup (the drawn thrower, 31 x 51, faces left)

	func _go(s: StringName) -> void:
		state = s
		state_f = 0
		set_meta(&"state", String(s))

	func _physics_process(_d: float) -> void:
		tick += 1
		state_f += 1
		match state:
			&"gap":
				# R60O begin
				if throws == 0 and first_gap_f < GAP_F and state_f >= first_gap_f and not red_first:
					_go(&"tell")  # its gold tell starts at once: the thing to parry is on screen as he enters
					return
				# R60O end
				if state_f >= GAP_F:
					if red_first and not _red_done:
						_red_done = true
						red_shot = _spawn(false, 2.0)
						state_f = GAP_F - RED_GAP_F  # the gold beat follows RED_GAP_F ticks after the red one leaves
					else:
						_go(&"tell")
			&"tell":
				# R61O begin: the readers' round 1: the FIRST wind-up may be shorter (first_tell_f), so its slow shot is in the air in the room's first second
				if state_f >= (first_tell_f if throws == 0 else TELL_F):
					_go(&"throw")
				# R61O end
			&"throw":
				if state_f == THROW_AT:
					shot = _spawn(true, speed)
					# R60S begin
					R60Sfx.play(&"parry_throw")  # lane S: the slow gold shot leaves the sling
					# R60S end
					throws += 1
					throw_tick = tick
					last_throw_frame = Engine.get_physics_frames()
				if state_f >= THROW_F:
					_go(&"wait")
			&"wait":
				if shot == null or not is_instance_valid(shot) or shot.gone:
					shot = null
					_red_done = false
					_go(&"gap" if active else &"idle")
			&"hit":
				if state_f >= HIT_F:
					_red_done = false
					_go(&"gap" if active else &"idle")
		set_meta(&"tell", state == &"tell")
		queue_redraw()

	func _spawn(gold: bool, spd: float) -> Shot:
		var s: Shot = Shot.new()
		s.gold = gold
		s.thrower = self
		s.hero = hero
		s.vel = Vector2(-spd, 0.0)
		s.name = "Shot_%s_%d" % ["gold" if gold else "red", tick]
		get_parent().add_child(s)
		s.global_position = hand() if gold else global_position + Vector2(-14.0, -8.0)  # red: low along the floor (jump it); gold: chest high
		s.x_min = global_position.x - 600.0
		return s

	## Its own shot came back (a perfect parry): it rocks; the room's judge counts it.
	func take_back(_s: Shot) -> void:
		hits_back += 1
		_go(&"hit")
		struck.emit(_s)

	func _draw() -> void:
		draw_rect(Rect2(-5.0, -56.0, 10.0, 56.0), R58Trainers.WOOD)
		var c: Color = R58Trainers.GOLD if state == &"tell" else R58Trainers.STRAW
		var arm: Vector2 = Vector2(-14.0, -30.0) if state in [&"throw", &"wait"] else Vector2(6.0, -52.0)
		draw_line(Vector2(0.0, -44.0), arm, R58Trainers.WOOD, 2.0)
		draw_rect(Rect2(arm - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), c)
		if state == &"hit":
			draw_rect(Rect2(-7.0, -58.0, 14.0, 2.0), R58Trainers.DONE)


## The shot (8 x 8): flies `vel` px/tick; a touch on him = hurt() (gold: parryable, shot = this node, so his perfect parry calls on_parried();
## a late guard calls block()). Parried, it flies back into its thrower. `gone` once it hit him, was blocked, came home, or left the room.
class Shot extends Piece:
	var vel: Vector2 = Vector2.ZERO
	var gold: bool = true
	var parried: bool = false
	var returned: bool = false
	var gone: bool = false
	var thrower: Thrower = null
	var hero: Hero = null
	var result: StringName = &""  ## hit (he took it), block (a late guard), back (a perfect parry, home), out
	var _marked: Array[Hurtbox] = []
	var _life: int = 0
	var x_min: float = -INF  ## world x past which it left its room (set by the thrower)
	var contact_frame: int = -1  ## the physics frame it reached him (a parry, a block or a hit)
	var _px: Vector2 = Vector2(NAN, NAN)  ## its exact position (drawn at whole pixels)
	var late: bool = false  ## sent back by the guard's late ticks (not the perfect ones)

	func _init() -> void:
		super("shot", "shot")

	func _ready() -> void:
		super()
		set_meta(&"gold", gold)

	func rect() -> Rect2:
		return Rect2(global_position - Vector2(4.0, 4.0), Vector2(8.0, 8.0))

	func on_parried(_by: Node) -> void:
		if parried:
			return
		parried = true
		_send_back()
		vel = -vel  # straight back (the hero's combat then sets the speed)

	## A LATE guard (the guard's last ticks): in the lesson it sends the shot back too (the lead 20:37: "any press inside the guard sends the
	## shot back and lights the lamp"; GG: "buggy and doesn't work": a correct-looking press never fails).
	func block(_by: Node) -> void:
		if parried:
			return
		parried = true
		late = true
		_send_back()
		vel = Vector2(absf(vel.x) + 4.0, 0.0)

	func _send_back() -> void:
		returned = true
		contact_frame = Engine.get_physics_frames()
		set_meta(&"returned", true)
		if thrower != null and is_instance_valid(thrower):
			thrower.on_return(self)

	func _end(why: StringName) -> void:
		if gone:
			return
		gone = true
		result = why
		visible = false
		if thrower != null and is_instance_valid(thrower) and thrower.has_method(&"shot_ended"):
			thrower.call(&"shot_ended", self)
		queue_free()

	func _physics_process(_d: float) -> void:
		if gone:
			return
		_life += 1
		if returned and thrower != null and is_instance_valid(thrower):
			var to: Vector2 = thrower.global_position + Vector2(0.0, -30.0) - global_position
			if to.length() <= maxf(vel.length(), 4.0):
				# R60S begin
				R60Sfx.play(&"parry_return")  # lane S: the sent-back shot reaches its thrower
				# R60S end
				thrower.take_back(self)
				_end(&"back")
				return
			vel = to.normalized() * maxf(vel.length(), 6.0)
		if is_nan(_px.x):
			_px = global_position
		_px += vel  # the exact path (a rounded position each tick turned 1.5 px/tick into 1: the shot came late)
		global_position = _px.round()
		if not returned and hero != null and is_instance_valid(hero):
			if R58Trainers.hurt(get_tree(), hero, rect(), self, global_position, gold, self if gold else null, _marked):
				if not parried and not gone:
					contact_frame = Engine.get_physics_frames()
					_end(&"hit")
					return
		if _life > 900 or global_position.x < x_min or global_position.y > 420.0:
			_end(&"out")

	func _draw() -> void:
		var c: Color = R58Trainers.GOLD if gold else R58Trainers.RED
		draw_rect(Rect2(-4.0, -4.0, 8.0, 8.0), c)
		draw_rect(Rect2(-2.0, -2.0, 4.0, 4.0), Color("fff4c8") if gold else Color("ff9aa8"))


## The PARRY room's timing bar (the lead 20:37: "the told why bar is for a press outside the guard"; no words): 64 x 5 px, time runs left to
## right up to the moment the shot reached him (the right end); the guard's span is the pale part; his first F after the throw is a 2 px
## tick: opal-white inside the guard, crimson outside (too early: left of the pale part; too late or none: at the right edge). Shown
## SHOW_F ticks after each gold shot is judged; it reads R58Lessons.meter.
class ParryMeter extends Node2D:
	const W: int = 64
	const SPAN_F: int = 60  ## ticks the bar spans, ending at the contact
	const SHOW_F: int = 150
	var lessons: RefCounted = null
	var guard_f: int = 22

	func _ready() -> void:
		add_to_group(&"r58t_trainer")
		set_meta(&"kind", "meter")
		z_index = 2

	func _physics_process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if lessons == null:
			return
		var m: Dictionary = lessons.get(&"meter") as Dictionary
		if m.is_empty() or Engine.get_physics_frames() - int(m.get("frame", 0)) > SHOW_F:
			return
		var x0: float = -float(W) * 0.5
		draw_rect(Rect2(x0 - 1.0, -1.0, float(W) + 2.0, 7.0), R58Trainers.INK)
		draw_rect(Rect2(x0, 0.0, float(W), 5.0), R58Trainers.DARK)
		var gw: float = float(W) * float(guard_f) / float(SPAN_F)
		draw_rect(Rect2(x0 + float(W) - gw, 0.0, gw, 5.0), Color("c8d4e8"))  # the guard's span (opal white, never gold)
		var rel: int = int(m.get("rel", 999))
		var ok: bool = String(m.get("result", "")) == "back"
		var px: float = x0 + float(W) - 2.0 if rel > 0 or rel == 999 else x0 + float(W) + float(rel) * float(W) / float(SPAN_F)
		px = clampf(roundf(px), x0, x0 + float(W) - 2.0)
		draw_rect(Rect2(px, -3.0, 2.0, 11.0), Color("f4f0ff") if ok else R58Trainers.RED)
# R59T end


## The IronPost (lesson 14): an iron-banded post only a SPECIAL breaks. A blow that is not a special leaves a dull spark and nothing else.
## R58Lessons decides what a special is (a hit within SPECIAL_F ticks after HeroCombat started a special) and calls break_band().
class IronPost extends Struck:
	var bands: int = 3

	func _init(i: String = "", n: int = 3) -> void:
		super("iron", i, Vector2(24.0, 64.0))
		bands = n
		set_meta(&"bands", n)

	func break_band() -> void:
		bands = maxi(0, bands - 1)
		set_meta(&"bands", bands)
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(-size.x * 0.5, -size.y, size.x, size.y), R58Trainers.IRON)
		for b: int in 3:
			var c: Color = R58Trainers.DARK if b >= bands else Color("9aa0b0")
			draw_rect(Rect2(-size.x * 0.5, -size.y + 10.0 + float(b) * 18.0, size.x, 4.0), c)
		if lit:
			draw_rect(Rect2(-size.x * 0.5, -size.y - 4.0, size.x, 2.0), R58Trainers.LIT)


## Lesson 11 TOUCH (Q / interact): a thing he uses by standing at it and pressing the interact key: a LEVER (it flips), a CRANK (it turns a
## quarter), a BELL ROPE (the bell swings). R58Lessons reads `used` (set by use()); lane Y draws kind lever / crank / bell by `done`.
class UseThing extends Piece:
	var used: int = 0
	var reach: float = 20.0

	func _init(k: String = "lever", i: String = "") -> void:
		super(k, i)

	func near(x: float, y: float) -> bool:
		return absf(x - global_position.x) <= reach and absf(y - global_position.y) <= 6.0

	func use(by: Node) -> void:
		used += 1
		struck.emit(by)
		queue_redraw()

	func _draw() -> void:
		var c: Color = R58Trainers.LIT if lit else (R58Trainers.DONE if done else R58Trainers.DARK)
		match kind:
			"lever":
				draw_rect(Rect2(-6.0, -6.0, 12.0, 6.0), R58Trainers.IRON)
				var tip: Vector2 = Vector2(8.0, -22.0) if done else Vector2(-8.0, -22.0)
				draw_line(Vector2(0.0, -6.0), tip, c, 2.0)
			"crank":
				draw_rect(Rect2(-8.0, -16.0, 16.0, 16.0), R58Trainers.WOOD)
				draw_rect(Rect2(-2.0, -24.0 if not done else -10.0, 4.0, 8.0), c)
			"bell":
				draw_line(Vector2(0.0, -48.0), Vector2(0.0, -4.0), R58Trainers.STRAW, 1.0)
				draw_rect(Rect2(-6.0, -60.0, 12.0, 12.0), c)
