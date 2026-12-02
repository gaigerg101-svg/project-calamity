class_name ManaMomentum
extends RefCounted
## Run 13 lane E (GG, 10-11 Nov: "Chaining moves should pay for itself"): hits refund dash mana, a parry refunds mana, a kill refills the
## dash, the grapple can slingshot, a down-air can bounce. The dash cost stays; chaining pays it back.
##
## The rule that keeps it honest is the DASH DEBT: every paid dash adds its price to `debt`, which lasts WINDOW seconds from the last dash.
## A hit, a bounce and a slingshot pay back only out of that debt, so they can never give more than the dashes cost: no mana from nothing.
##   * a hit on a body that cannot fight back (a straw dummy) pays nothing beyond the debt: the old flat refund is for real foes only;
##   * a parry is the one flat reward (it has to be earned against a blow), with a minimum gap, far longer for a dummy turret;
##   * a kill needs the hero's own recent hit on that body, and gives one free dash (never stacked).
## F2 MANA > MOMENTUM REWARDS OFF = Run 12 (a flat refund on anything, nothing else). Every number is a row here and a slider in F1.

const TAB: String = "MANA"
## The rows the F1 panel shows as sliders (TuningPanel).
const F1_ROWS: Array[StringName] = [&"mana_dash_pct", &"mana_hit_refund", &"mom_window_s", &"mom_debt_dashes", &"mom_hit_pay", &"mom_bounce_pay", &"mom_sling_pay",
	&"mom_parry_perfect", &"mom_parry_late", &"mom_parry_gap_s", &"mom_dummy_gap_s", &"mom_free_dash_s", &"mom_kill_credit_s",
	# R61B begin
	&"mom_sling_mult", &"mom_sling_zone_px", &"mom_sling_grace_f", &"mom_sling_min_px",
	&"r61b_story_hit", &"r61b_story_parry", &"r61b_story_still", &"r61b_air_accel_mult", &"r61b_ring_snap_px", &"r61b_ring_snap_deg",  # N5's story refill, N24's air acceleration, the ring snap (F1)
	# R61B end
	# R64K begin
	&"r64k_story_still"]  # P1 (GG 2 Dec): the story's standing-still refill with FEEL > R64 POLISH ON (F1 slider 0-20 /s)
	# R64K end

var combat: HeroCombat
var debt: float = 0.0  ## mana paid for recent dashes that can still be paid back
var free_dash: bool = false  ## a kill: the next dash costs nothing
var paid_total: Dictionary[StringName, float] = {}  ## kind -> mana paid back (tests, the report)
var last_kind: StringName = &""  ## what paid last: the HUD lights the bar with it
var last_amount: float = 0.0
var last_tick: int = -1000
var free_dashes_used: int = 0
var kills_paid: int = 0
var bounces_paid: int = 0
var slings_paid: int = 0
var parries_paid: int = 0
var parries_too_soon: int = 0

var _debt_until: int = -1
var _free_until: int = -1
var _parry_ready: int = -1
var _hit_tick: Dictionary[int, int] = {}  ## actor instance id -> the hero tick of its last hit from him
var _died_tick: Dictionary[int, int] = {}  ## actor instance id -> the tick it died without a hit on record yet

## Run 31 lane B (GG decision 2, note 14: "you should really start off with barely any mana ... running out constantly"): SCARCE MANA,
## the story numbers of this one regen system (never a second one). Inside BEGIN's story before the card to Cairnspire (Kit.active()):
## the bar is 30 (the shrine's levels and gear still add to it), the timed refill is OFF, a landed hit on a real foe gives +5 (ground or
## air), a parry +10, and standing still on the ground (no move running, nothing spent for the refill wait) trickles +2/s. Casting never
## refills. Costs are unchanged, so two or three casts empty it. The card's unlock_rest() ends Kit.active(): the tuned bar comes back,
## refilled ("weeks of training"). THE HALL, TRIALS and the finale never see it. F2 SKILLS > R31 SCARCE MANA (ON); OFF = Run 30 exactly.
const SCARCE_ROW: StringName = &"r31_scarce_mana"
static var force_scarce: int = -1  ## tests: 1 / 0 overrides scarce() (-1 = ask the run)
var scarce_hits: int = 0  ## tests: hits paid at the story rate
var scarce_trickled: float = 0.0  ## tests: mana the standing-still trickle gave
var _was_scarce: bool = false


func _init(c: HeroCombat) -> void:
	combat = c


static func register_f2() -> void:
	F2Tunables.add_number(TAB, &"mom_window_s", "CHAIN WINDOW (S)", "how long after a dash a hit, bounce or slingshot can still pay it back", 0.5, 6.0, 0.25, 2.5)
	F2Tunables.add_number(TAB, &"mom_debt_dashes", "DASHES PAID BACK", "at most this many dashes can be owed back at once", 1.0, 5.0, 1.0, 2.0)
	F2Tunables.add_number(TAB, &"mom_hit_pay", "HIT PAYS BACK", "mana each hit pays back from recent dashes (4 = two hits pay for one dash)", 0.0, 16.0, 1.0, 4.0)
	F2Tunables.add_number(TAB, &"mom_bounce_pay", "BOUNCE PAYS BACK", "mana a down-air bounce pays back from recent dashes", 0.0, 16.0, 1.0, 8.0)
	F2Tunables.add_number(TAB, &"mom_sling_pay", "SLINGSHOT PAYS BACK", "mana a grapple slingshot pays back from recent dashes", 0.0, 16.0, 1.0, 8.0)
	F2Tunables.add_number(TAB, &"mom_parry_perfect", "PERFECT PARRY REFUND", "mana back for a perfect parry", 0.0, 50.0, 1.0, 20.0)
	F2Tunables.add_number(TAB, &"mom_parry_late", "LATE PARRY REFUND", "mana back for a late parry", 0.0, 50.0, 1.0, 6.0)
	F2Tunables.add_number(TAB, &"mom_parry_gap_s", "PARRY REFUND GAP (S)", "shortest time between two parry refunds from a real foe", 0.0, 3.0, 0.1, 0.4)
	F2Tunables.add_number(TAB, &"mom_dummy_gap_s", "DUMMY PARRY GAP (S)", "shortest time between two parry refunds from a dummy or a lab turret", 0.0, 20.0, 1.0, 6.0)
	F2Tunables.add_number(TAB, &"mom_free_dash_s", "KILL FREE DASH (S)", "after a kill the next dash is free for this long", 0.5, 10.0, 0.5, 4.0)
	F2Tunables.add_number(TAB, &"mom_kill_credit_s", "KILL CREDIT (S)", "a death counts as your kill if you hit that body this recently", 0.5, 10.0, 0.5, 3.0)
	F2Tunables.add_number(TAB, &"mom_sling_mult", "SLINGSHOT SPEED (X)", "launch speed as a multiple of the pull speed", 1.0, 2.5, 0.05, 1.3)
	F2Tunables.add_number(TAB, &"mom_sling_zone_px", "SLINGSHOT ZONE (PX)", "a jump this close to the hook during a pull is a slingshot", 8.0, 160.0, 4.0, 64.0)
	F2Tunables.add_number(TAB, &"mom_sling_grace_f", "SLINGSHOT GRACE (F)", "ticks after arriving at the hook in which a jump still slingshots", 0.0, 30.0, 1.0, 10.0)
	F2Tunables.add_number(TAB, &"mom_sling_min_px", "SLINGSHOT MIN PULL (PX)", "the pull must have travelled this far: a tiny hop on the rope is no slingshot", 0.0, 200.0, 4.0, 48.0)


static func register_scarce_f2() -> void:
	F2Tunables.add_toggle("SKILLS", SCARCE_ROW, "R31 SCARCE MANA", "ON (Run 31, GG note 14): in BEGIN's story until the card to Cairnspire the bar is 30, nothing refills by time, a landed hit gives +5, a parry +10, standing still trickles +2/s; casting never refills; costs unchanged; levels and gear still raise the bar; the card brings back the tuned bar, full. THE HALL, TRIALS and the finale are untouched. OFF: Run 30 (100, a timed refill)", true)
	F2Tunables.add_number(TAB, &"r31_mana_story_max", "STORY MANA (SCARCE)", "R31 SCARCE MANA: the bar in BEGIN's story before the card", 10.0, 100.0, 5.0, 30.0)
	F2Tunables.add_number(TAB, &"r31_mana_story_hit", "STORY HIT GIVES", "R31 SCARCE MANA: mana a landed hit on a real foe gives", 0.0, 20.0, 1.0, 5.0)
	F2Tunables.add_number(TAB, &"r31_mana_story_parry", "STORY PARRY GIVES", "R31 SCARCE MANA: mana a parry gives", 0.0, 30.0, 1.0, 10.0)
	F2Tunables.add_number(TAB, &"r31_mana_story_still", "STORY STILL TRICKLE (/S)", "R31 SCARCE MANA: mana a second while he stands still on the ground", 0.0, 10.0, 0.5, 2.0)
	# R61B begin
	r61b_register_f2()
	# R61B end


# R61B begin
## Run 61 B (N5, GG 1 Dec: "mana also needs to regen faster"): with FEEL > R61 FEEL ON the story's scarce bar (still 30) refills faster: a landed
## hit on a real foe +7 (was 5: three hits pay a special again), a parry +12 (was 10), standing still +3 a second (was 2: 7.5 s from one special's
## 5 left to the next 25, was 10.8). The 0.8 s wait, the bar, the costs and the rule (no timed refill while he moves) are unchanged. F1 sliders
## (MANA MOMENTUM) and F2 MANA numbers. OFF: Run 31's 5 / 10 / 2 exactly.
const R61B_ROWS: Array[StringName] = [&"r61b_story_hit", &"r61b_story_parry", &"r61b_story_still"]


static func r61b_register_f2() -> void:
	R61BFeel.register_f2()  # N24's AIR ACCEL (X): registered with the story mana rows at the hero's setup
	# R64K begin
	if not F2Tunables.has(R64K_STILL_ROW):
		F2Tunables.add_number(TAB, R64K_STILL_ROW, "R64 STORY STILL (/S)", "R64 POLISH (P1, GG 2 Dec: \"mana needs to charge much faster when standing still\"): mana a second while he stands still in the story (Run 61: 3; Run 31: 2). 10: a 25 cast is back in 2.5 s of standing (after the 0.8 s wait)", 0.0, 20.0, 0.5, R64K_STILL_DEFAULT)
	# R64K end
	if F2Tunables.has(&"r61b_story_hit"):
		return
	F2Tunables.add_number(TAB, &"r61b_story_hit", "R61 STORY HIT GIVES", "R61 FEEL (N5): mana a landed hit on a real foe gives in the story (Run 31: 5)", 0.0, 20.0, 1.0, 7.0)
	F2Tunables.add_number(TAB, &"r61b_story_parry", "R61 STORY PARRY GIVES", "R61 FEEL (N5): mana a parry gives in the story (Run 31: 10)", 0.0, 30.0, 1.0, 12.0)
	F2Tunables.add_number(TAB, &"r61b_story_still", "R61 STORY STILL (/S)", "R61 FEEL (N5): mana a second while he stands still in the story (Run 31: 2)", 0.0, 10.0, 0.5, 3.0)


## The story's three refill numbers: R61 FEEL's when the row is ON, else Run 31's.
static func story_hit() -> float:
	return F2Tunables.get_f(&"r61b_story_hit", 7.0) if R61Scope.feel() else F2Tunables.get_f(&"r31_mana_story_hit", 5.0)


static func story_parry() -> float:
	return F2Tunables.get_f(&"r61b_story_parry", 12.0) if R61Scope.feel() else F2Tunables.get_f(&"r31_mana_story_parry", 10.0)


static func story_still() -> float:
	# R64K begin
	if R64Scope.polish():
		return F2Tunables.get_f(R64K_STILL_ROW, R64K_STILL_DEFAULT)  # P1: 10 a second (FEEL > R64 POLISH); OFF: Run 61's / Run 31's below
	# R64K end
	return F2Tunables.get_f(&"r61b_story_still", 3.0) if R61Scope.feel() else F2Tunables.get_f(&"r31_mana_story_still", 2.0)
# R61B end


# R64K begin
## Run 64 K (P1, GG 2 Dec 07:56: "mana needs to charge much faster when standing still"): with FEEL > R64 POLISH ON the story's standing-still
## refill is 10 a second (Run 61: 3): from one special's 5 left back to 30 in 2.5 s of standing (the 0.8 s wait after a spend is unchanged).
## The hit / parry refills, the bar (30), the costs and the rule (only standing still on the ground, no move running) are unchanged.
const R64K_STILL_ROW: StringName = &"r64k_story_still"
const R64K_STILL_DEFAULT: float = 10.0
# R64K end


## True inside BEGIN's story before the card (where the kit is earned) with R31 SCARCE MANA ON.
static func scarce() -> bool:
	if force_scarce >= 0:
		return force_scarce == 1
	return F2Tunables.get_b(SCARCE_ROW, true) and Kit.active()


## The bar before levels, gear and skill nodes: the story's 30 while scarce, else F2 MANA > MANA (the tuned 100).
static func base_max() -> float:
	if scarce():
		return F2Tunables.get_f(&"r31_mana_story_max", 30.0)
	return F2Tunables.get_f(&"mana_max", 100.0)


## Scarce mana's only refill by time: standing still on the ground, no move running (no cast, no swing), the refill wait over.
## Returns the mana for this tick (HeroCombat._mana_tick adds it).
func story_regen_tick(since_spend: int) -> float:
	var h: Node = combat.hero
	if h == null or combat.is_busy():
		return 0.0
	if since_spend < roundi(F2Tunables.get_f(&"mana_regen_delay", 0.8) * 60.0):
		return 0.0
	var body: CharacterBody2D = h as CharacterBody2D
	if body == null or not body.is_on_floor() or absf(body.velocity.x) > 6.0:
		return 0.0
	# R61B begin
	var add: float = minf(story_still() / 60.0, maxf(0.0, combat.mana_max - combat.mana))  # story_still(): Run 31's row with R61 FEEL OFF
	# R61B end
	scarce_trickled += add
	return add


static func on() -> bool:
	return true


static func bounce_on_foes() -> bool:
	return on()


static func slingshot_on() -> bool:
	return true


## Something that stands there and cannot be beaten: a straw dummy, a moving dummy, a lab turret. Null counts: no one to credit.
static func is_dummy(actor: Node) -> bool:
	return actor == null or not is_instance_valid(actor) or actor is StrawDummy or actor is TurretDummy or actor.is_in_group(&"dummies") or actor.is_in_group(&"turrets")


func _now() -> int:
	return combat.hero.tick


## Forgets the debt and the free dash once their time is up. HeroCombat calls this every tick.
func tick() -> void:
	var now: int = _now()
	var s: bool = scarce()
	if _was_scarce and not s:  # the card: the tuned bar comes back full (mana_max was re-read just before this tick)
		combat.mana = combat.mana_max
	_was_scarce = s
	if debt > 0.0 and now >= _debt_until:
		debt = 0.0
	if free_dash and now >= _free_until:
		free_dash = false
	if not _died_tick.is_empty():
		for id: int in _died_tick.keys():
			if _died_tick[id] < now:
				_died_tick.erase(id)


## A dash was paid: its price can be earned back for the next WINDOW seconds.
func on_dash_paid(cost: float) -> void:
	if not on():
		return
	var cap: float = cost * maxf(1.0, F2Tunables.get_f(&"mom_debt_dashes", 2.0))
	debt = minf(cap, debt + cost)
	_debt_until = _now() + roundi(F2Tunables.get_f(&"mom_window_s", 2.5) * 60.0)


## True (and used up) when a kill left a free dash waiting.
func take_free_dash() -> bool:
	if not on() or not free_dash:
		return false
	free_dash = false
	free_dashes_used += 1
	return true


func _note(kind: StringName, amount: float) -> void:
	paid_total[kind] = float(paid_total.get(kind, 0.0)) + amount
	last_kind = kind
	last_amount = amount
	last_tick = _now()


## Pays back up to `want` out of the debt. Returns what it paid.
func _pay_debt(kind: StringName, want: float) -> float:
	var room: float = maxf(0.0, combat.mana_max - combat.mana)
	var pay: float = minf(minf(want, debt), room)
	debt = maxf(0.0, debt - minf(want, debt))  # a full bar still clears what the hit was worth: it cannot be saved up for later
	if pay <= 0.0:
		return 0.0
	combat.gain_mana(pay)
	_note(kind, pay)
	return pay


## A landed hit. `plain` is the flat refund (F2 REFUND PER HIT + upgrades): real foes only.
func on_hit(victim: Hurtbox, plain: float) -> void:
	var actor: Node = victim.actor if victim != null else null
	var dummy: bool = is_dummy(actor)
	if not dummy:
		_hit_tick[actor.get_instance_id()] = _now()
		if scarce():
			# R61B begin
			plain = story_hit()  # Run 31's row with R61 FEEL OFF
			# R61B end
			scarce_hits += 1
		if plain > 0.0 and combat.mana < combat.mana_max:
			combat.gain_mana(plain)
			_note(&"hit", plain)
	_pay_debt(&"hit_dash", F2Tunables.get_f(&"mom_hit_pay", 4.0))
	if not dummy and _died_tick.get(actor.get_instance_id(), -1000) == _now():  # this very hit killed it: the death came first (see on_enemy_died)
		_died_tick.erase(actor.get_instance_id())
		_pay_kill(actor.get_instance_id())


## A landed parry. Flat, with a minimum gap (a dummy turret's is long, so standing at one pays less than the refill does).
func on_parry(info: HitInfo, perfect: bool) -> void:
	if not on():
		return
	var now: int = _now()
	if now < _parry_ready:
		parries_too_soon += 1
		return
	var gap_key: StringName = &"mom_dummy_gap_s" if is_dummy(info.attacker) else &"mom_parry_gap_s"
	var gap_default: float = 6.0 if gap_key == &"mom_dummy_gap_s" else 0.4
	_parry_ready = now + roundi(F2Tunables.get_f(gap_key, gap_default) * 60.0)
	var amount: float = F2Tunables.get_f(&"mom_parry_perfect", 20.0) if perfect else F2Tunables.get_f(&"mom_parry_late", 6.0)
	if scarce():
		# R61B begin
		amount = story_parry()  # Run 31's row with R61 FEEL OFF
		# R61B end
	amount = minf(amount, maxf(0.0, combat.mana_max - combat.mana))
	if amount <= 0.0:
		return
	combat.gain_mana(amount)
	parries_paid += 1
	_note(&"parry", amount)


## An enemy died. Only a body the hero hit recently counts: the debt is paid in full, the dash comes back and the next one is free.
func on_enemy_died(enemy: Node2D) -> void:
	if not on() or enemy == null:
		return
	var id: int = enemy.get_instance_id()
	if not _hit_tick.has(id):
		_died_tick[id] = _now()  # a killing blow reports the death BEFORE the hit (the victim dies inside receive()): on_hit settles it this tick
		return
	_pay_kill(id)


func _pay_kill(id: int) -> void:
	var hit_at: int = _hit_tick[id]
	_hit_tick.erase(id)
	var now: int = _now()
	if now - hit_at > roundi(F2Tunables.get_f(&"mom_kill_credit_s", 3.0) * 60.0):
		return
	kills_paid += 1
	_pay_debt(&"kill", debt)
	free_dash = true
	_free_until = now + roundi(F2Tunables.get_f(&"mom_free_dash_s", 4.0) * 60.0)
	combat.hero.refill_dash()
	last_kind = &"kill"
	last_tick = now


func on_bounce() -> void:
	if not on():
		return
	bounces_paid += 1
	_pay_debt(&"bounce", F2Tunables.get_f(&"mom_bounce_pay", 8.0))


func on_slingshot() -> void:
	if not on():
		return
	slings_paid += 1
	_pay_debt(&"sling", F2Tunables.get_f(&"mom_sling_pay", 8.0))
