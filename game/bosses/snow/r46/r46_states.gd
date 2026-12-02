class_name R46States
extends RefCounted
## Run 46 lane F: the states of Rimefang's brain (R46Fsm). PLAN -> POSITION -> TELL -> STRIKE -> RECOVER, OPEN (the stagger: the cyan ring on his back),
## RIDDEN (the hero on it), BREAK (a phase change in lane R's shaft). Each state only asks for the next by name; the move's own motion is R46Moves'.


static func build(b: RimefangR46) -> R46Fsm:
	var m: R46Fsm = R46Fsm.new()
	for s: Base in [Plan.new(), Position.new(), Tell.new(), Strike.new(), Recover.new(), Open.new(), Ridden.new(), Break.new()]:
		s.b = b
		m.add(s)
	return m


class Base:
	extends R46State
	var b: RimefangR46 = null


## PLAN: decide first (Silksong: decide, then move). A new chain waits the chain gap (the breath), a link goes at once (its gap was the last RECOVER).
class Plan:
	extends Base
	var wait: int = 0

	func _init() -> void:
		name = &"plan"

	func enter() -> void:
		b.cur = {}
		wait = b.plan_wait()
		b.plan_wait_next = -1

	func tick() -> void:
		if b.come_into_view():
			wait = maxi(wait, t + 12)  # nothing is thrown from off his screen: he comes to him first
			return
		b.idle_look()
		if t < wait:
			return
		if b.hazards_live() and t < wait + 120:
			return  # never two challenges at once (Keren): the next move waits for the last move's lances and crests to be gone (120 ticks at most)
		# R51 begin: lane Q (AUDIT P2-7 c, T agreed by id; F2 SNOW BOSS > R51 FIXES): a hit in PLAN plays its flinch to the recoil peak before his next move
		# begins (Run 50's next move cut it on any drawing: flinch d7 -> flight d0, 45 px); once per PLAN visit, from its FIRST flinch, at most
		# R51QFixes.FLINCH_PEAK_F ticks (a hero who keeps hitting never holds him here)
		if R51QFixes.on() and R51QFixes.flinch_wait(b, self):
			return
		# R51 end
		var id: StringName = b.decide()
		# R49 begin: the den's tree says "not yet" (its Waiter runs): ask again next tick, no breath
		if id == R49Selector.WAIT:
			return
		# R49 end
		if id == &"":
			wait = t + b.chain_gap()  # the chain ended (no link passed): breathe, then a new chain
			return
		b.begin_move(id)
		fsm.go(&"position")


## POSITION: get into the move's band (a run on the footing, a bound between footings, the wall launch's sprint to a wall). Bounded: 60 ticks, then the tell
## starts where he is if he is in reach, else PLAN again with a closer.
class Position:
	extends Base

	func _init() -> void:
		name = &"position"

	func enter() -> void:
		b.moves_k.position_begin(b.cur)

	func tick() -> void:
		# R50 begin: lane T: a wall launch with no pair on the hero's screen ends here (R46Moves.position_begin)
		if bool(b.cur.get("r50_abort", false)):
			b.chain_left = 0
			fsm.go(&"plan")
			return
		# R50 end
		# R50 begin: lane T: a capped bound under way (begun in PLAN or by the last position; a real one, > 8 px) lands on its own target before the move's position
		# runs; a hop in place (a seam between two footings at one height, N 19:18) is left to Run 49's position and its 60-tick timeout
		var flying50: bool = b.mv.has("lp_f") and b.mv.has("lp_from") and b.mv.has("lp_to") 				and (b.mv["lp_from"] as Vector2).distance_to((b.mv["lp_to"] as Vector2) + Vector2(0.0, -RimefangR46.BODY_CY)) > 8.0
		if flying50:
			b._bound_settle(b.mv["lp_to"] as Vector2, int(b.mv.get("lp_f0", 22)), float(b.mv.get("lp_apex0", 60.0)))
		elif b.moves_k.position_tick(b.cur, t):
			fsm.go(&"tell")
			return
		# R50 end
		# R50 begin: lane T: a capped bound (10 px a tick) begun inside the 60 ticks may outlast them: it lands first (never a tell begun in the air). Not a bound begun
		# after them, nor a hop in place (bound_to_main at a footing's end re-hops forever: Run 49's timeout is what ends it)
		if b.mv.has("lp_f") and b.mv.has("lp_from") and t - int(b.mv.get("lp_t", 0)) < int(RimefangR46.r46_data().get("position_max_f", 60)) 				and (b.mv["lp_from"] as Vector2).distance_to((b.mv.get("lp_to", b._pos) as Vector2) + Vector2(0.0, -RimefangR46.BODY_CY)) > 8.0:
			return
		# R50 end
		# R50 begin: lane T: a wall launch with its on-screen pair runs on to its wall (up to 200 ticks): Run 49's tell would cling_on() from wherever he stood (a teleport)
		if b.cur.has("far50") and t < 200:
			return
		# R50 end
		# R51 begin: lane T (F2 SNOW BOSS > R51 STRINGS): a move that crosses the distance itself (r51_string.start_close_kinds: the charge's run passes through
		# him, a pounce flies to its mark) stops running away from a hero who keeps following: after start_close_f ticks with him nearer than its band, the
		# tell starts where he is (Run 50: 60 ticks of running, then the move was dropped: 14 dropped picks in 4 person fights, dead air)
		if b.r51_start_close(t):
			b.cur["r51_close"] = true
			fsm.go(&"tell")
			return
		# R51 end
		if t >= int(RimefangR46.r46_data().get("position_max_f", 60)):
			if b.in_reach(b.cur):
				fsm.go(&"tell")
			else:
				b.force_next = &"kite"
				b.chain_left = 0
				fsm.go(&"plan")


## TELL: the readable wind-up (>= 30 ticks the first time, >= 14 learned); crimson from tick 8; the aim locks `lock_f` before the strike and the lock is shown.
class Tell:
	extends Base

	func _init() -> void:
		name = &"tell"

	func enter() -> void:
		b.seen_move(b.cur)
		b.moves_k.tell_begin(b.cur)

	func tick() -> void:
		var tf: int = int(b.cur.get("tell_f", 30))
		b.moves_k.tell_tick(b.cur, t, tf)
		b.r49_edge_mark()  # R49: a tell from outside the view marks the view's edge (den only; a no-op elsewhere)
		# R51 begin: lane T: the string's cue runs into_tell_f ticks into the next link's tell, then the tell's own reads carry it
		if b.r51_cue and t >= int((b.r51_str().get("cue", {}) as Dictionary).get("into_tell_f", 10)):
			b.r51_cue = false
		# R51 end
		if t >= tf:
			fsm.go(&"strike")


## STRIKE: the short active part; the move says when it is over.
class Strike:
	extends Base

	func _init() -> void:
		name = &"strike"

	func enter() -> void:
		b.moves_k.strike_begin(b.cur)

	func tick() -> void:
		if b.moves_k.strike_tick(b.cur, t):
			fsm.go(&"open" if b.take_pending_open() else &"recover")  # the gold swipe parried: he staggers at once


## RECOVER: a link's gap (12-18 ticks) or a finisher's punish window (>= 24): hits in a finisher's window count toward the stagger.
class Recover:
	extends Base
	var n: int = 0
	# R51 begin: lane T: the recovery drawing's own length (a string's link ends sooner than its drawing: only its first part shows)
	var dn: int = 0
	# R51 end

	func _init() -> void:
		name = &"recover"

	func enter() -> void:
		n = b.recover_ticks()
		b.window_open = bool(b.cur.get("finisher", false)) and bool(b.cur_row().get("attack", true))
		b.window_hits = 0
		b.window_dmg = 0
		b.moves_k.recover_begin(b.cur)
		# R50 begin: lane T: a capped landing drop (10 px a tick) lands before the recovery ends
		n = maxi(n, int(b.cur.get("land_f", 0)) + 2)
		# R50 end
		# R51 begin: lane T (F2 SNOW BOSS > R51 STRINGS): a linked move raises the string's second read (RimefangR46.r51_cue_tick); the chain's last move drops it
		dn = maxi(n, int(b.cur.get("r51_draw_n", n)))
		if b.r51_hand_f() >= 0 and bool(b.cur_row().get("attack", true)):
			if bool(b.cur.get("finisher", false)):
				b.r51_cue = false
			else:
				b.r51_cue_up()
		# R51 end

	func tick() -> void:
		# R51 begin: lane T: dn = n with the row OFF (Run 50 exactly)
		b.moves_k.recover_tick(b.cur, t, dn)
		# R51 end
		if t >= n:
			b.window_open = false
			fsm.go(&"plan")

	func exit() -> void:
		b.window_open = false
		b.end_move()


## OPEN: punished: he buckles; the cyan ring shows on his back (the back_anchor) and moves with every drawing. Hook it = RIDDEN. No attacks.
class Open:
	extends Base

	func _init() -> void:
		name = &"open"

	func enter() -> void:
		b.begin_open()
		# R51 begin: lane T (R's per-tick find, the lead 03:31; behind R51 FIXES): a capped bound in flight when he is staggered is dropped, so the next
		# bound after the stagger or the ride's throw starts from its own first tick (it resumed mid-way: throw d22 -> flight d6, 56 px sideways and 81 up)
		if R51QFixes.on():
			for r51_k: Variant in b.mv.keys():
				if String(r51_k).begins_with("lp_"):
					b.mv.erase(r51_k)
		# R51 end

	func tick() -> void:
		b.open_tick(t)
		if b.hero_on_ring():
			fsm.go(&"ridden")
			return
		if t >= int((RimefangR46.r46_data()["ride"] as Dictionary).get("open_f", 90)):
			b.end_open()
			fsm.go(&"plan")


## RIDDEN: he thrashes with the hero on his back (carried with the ring); hits land x2; at the end he throws him off (no damage).
class Ridden:
	extends Base

	func _init() -> void:
		name = &"ridden"

	func enter() -> void:
		b.begin_ride()
		# R51 begin: lane T: a new ride, a new hit-stop budget (RimefangR46.add_hitstop)
		b.r51_ride_freeze = 0
		# R51 end

	func tick() -> void:
		var rf: int = int((RimefangR46.r46_data()["ride"] as Dictionary).get("ride_f", 120))
		if t < rf:
			if not b.hero_on_ring():
				b.throw_off(false)  # he let go himself (a jump, a dash)
				fsm.go(&"plan")
				return
			b.ride_tick(t)
			return
		# the throw: a dip, the buck (he flies off on the buck), the landing (lane A's `throw` clip, 24 ticks)
		var k: int = t - rf
		b.throw_tick(k)
		if k >= 24:
			fsm.go(&"plan")


## BREAK: a phase change: the next segment opens (Arena46.set_phase), he leaps up to it and roars, the old footing breaks (collapse) once the hero has left it;
## a calm beat with no attack until the hero arrives (or 300 ticks).
class Break:
	extends Base

	func _init() -> void:
		name = &"break"

	func enter() -> void:
		b.begin_break()

	func tick() -> void:
		if b.break_tick(t):
			b.end_break()
			fsm.go(&"plan")
