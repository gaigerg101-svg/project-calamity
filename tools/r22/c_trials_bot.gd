extends Node
## Run 22 lane C: a skilled-ish bot that plays a Trials room at REAL damage (no god mode, no cheats), to MEASURE the waves (numbers, not a walk).
## What it may know: where the enemies are and what they are doing as a player sees it (the tell kind the body shows, gold or red), after a reaction
## time (14 ticks, 230 ms). It never reads an enemy's plan or health. It touches the hero only through the input seam (Input.action_press / release,
## hero.input.mouse_override), like the walkthrough's fighter.
##   walks right while nothing is alive (a wave starts when he passes its x), fights the nearest enemy (the Acolyte first: it wards the others), climbs the
##   balconies to a Warden on one, parries a gold tell in its last 7 ticks, dashes away from a red melee tell, jumps a beam when it locks, gets behind the
##   Ox-Carrier (dash through it after its slam; its front takes 10 %).
## One room per run: python tools/r22/c_bot.py --room=<i> [--seconds=150] [--seed=n]

const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"parry", &"grapple", &"weapon_1", &"weapon_2", &"weapon_3"]
const REACT_F: int = 11  ## 180 ms: a player who has seen the string once (a 15-tick tell is 250 ms: at the edge of a first-sight reaction)
const REACH_X: float = 50.0
const CLIMB_HOLD_F: int = 20  ## Run 23 C: ticks the jump is held when climbing to a ledge (a full jump; the only bot change of Run 23)

var room: TrialsRoom = null
var hero: Hero = null
var t: int = 0
var deaths: int = 0
var hits_taken: int = 0
var parries: int = 0
var dodges: int = 0
var kills: int = 0
var hits_by: Dictionary = {}  ## enemy id -> hits it landed (the nearest enemy in an attack state when the hero was hurt)
var blocked_hits: int = 0  ## swings that only hit a ward / guard (the enemy's blocked_hits summed at the end)
var finished_tick: int = -1
var _want: Dictionary[StringName, bool] = {}
var _down: Dictionary[StringName, bool] = {}
var _hold: Dictionary[StringName, int] = {}
var _seen: Dictionary[int, int] = {}  ## enemy instance id -> the tick its current tell was first seen
var _done_tell: Dictionary[int, int] = {}  ## enemy instance id -> the tell (by its seen tick) already answered
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()  ## i23c: the seed is real now: a reaction time per tell, the swing rhythm's phase
var _react: Dictionary[int, int] = {}  ## enemy instance id -> this tell's reaction time (REACT_F -2..+4, from the seed)
var _swing_phase: int = 0
var _jump_cd: int = 0
var _dodge_cd: int = 0
var _ring: Node2D = null  ## the Pilgrim's hook point being grappled
var _ring_f: int = 0
var _flank_f: int = 0  ## ticks left in a jump-and-dash past a front-guarded enemy (to its back)
var _flank_dir: int = 0
var _hang_f: int = 0
var log_every: int = 600
## Run 24 C: the chain's loadout. OFF (the default, the TRIALS walk): the sword only, as before. ON (tools/r22/c_bot.py --loadout): a Warden up on a
## ledge or a moth in the air is shot with the bow (else magic) when the chain has given it (Progression.unlocked), then the sword again.
var ranged: bool = false
var ranged_shots: Dictionary = {}  ## weapon -> ticks the bot held attack with it (the table shows the room used the weapon)


func setup(r: TrialsRoom, rng_seed: int) -> void:
	room = r
	hero = r.hero
	_rng.seed = rng_seed
	_swing_phase = _rng.randi_range(0, 4)
	Events.hero_died.connect(func(_p: Vector2) -> void: deaths += 1)
	Events.hero_hurt.connect(_on_hurt)
	Events.parried.connect(func(_v: Node, _h: HitInfo, _perfect: bool) -> void: parries += 1)
	Events.enemy_died.connect(func(_e: Node2D, _p: Vector2, _i: int) -> void: kills += 1)


## Run 24 C: the room was rebuilt (the chain restarts a room after a death): same bot, same counters, the new room's hero.
func rebind(r: TrialsRoom) -> void:
	for a: StringName in ACTIONS:  # every action up (a key pressed between the release and the rebuild stayed down: move_left + move_right = no move)
		Input.action_release(a)
	room = r
	hero = r.hero
	_seen.clear()
	_done_tell.clear()
	_react.clear()
	_hold.clear()
	_down.clear()
	_flank_f = 0
	_gap_f = 0
	_hang_f = 0
	_ring = null
	_ring_f = 0


func _on_hurt(_p: Vector2, _d: int) -> void:
	hits_taken += 1
	var best: String = "other"
	var bd: float = 1e9
	for e: IchorEnemy in room.spawned:
		if is_instance_valid(e) and not e.dead and (e.state == &"attack" or e.state == &"tell" or e.enemy_id == &"mote_moth" or e.state == &"recover"):
			var d: float = e.global_position.distance_to(hero.global_position)
			if d < bd:
				bd = d
				best = String(e.enemy_id)
	if best == "other":  # i23c: name the unseen sources too (a glob in flight, a dead Hound's blast) so "other" means unknown
		best = _other_source()
	hits_by[best] = int(hits_by.get(best, 0)) + 1


func _other_source() -> String:
	var hp: Vector2 = hero.global_position
	for n: Node in IchorDrop.layer(get_tree()).get_children():
		var n2: Node2D = n as Node2D
		if n2 != null and n is AcidGlob and n2.global_position.distance_to(hp) < 40.0:
			return "gullet_miner_glob"
	for e: IchorEnemy in room.spawned:
		if is_instance_valid(e) and e.dead and e.enemy_id == &"bloat_hound" and e.global_position.distance_to(hp) < 72.0:
			return "bloat_hound_blast"
	return "other"


func _physics_process(_d: float) -> void:
	if room == null or not is_instance_valid(hero) or finished_tick >= 0:
		return
	t += 1
	_want.clear()
	_jump_cd = maxi(0, _jump_cd - 1)
	_dodge_cd = maxi(0, _dodge_cd - 1)
	hero.input.mouse_override = null
	var tgt: IchorEnemy = _target()
	if _flank_f > 0:
		_flank_f -= 1
		_want[&"move_right" if _flank_dir > 0 else &"move_left"] = true
		if _flank_f == 23 and hero.is_on_floor():
			_want[&"jump"] = true
		if _flank_f == 15:
			_want[&"dash"] = true
		if tgt != null:
			hero.input.mouse_override = tgt.global_position + Vector2(0.0, -22.0)
		_defend()
		_apply()
		return
	if tgt == null:
		_advance()
	else:
		_fight(tgt)
	_defend()
	if _ring_f > 0 and is_instance_valid(_ring):
		_ring_f -= 1
		hero.input.mouse_override = _ring.global_position
		_want[&"grapple"] = true
	# Run 24 C: hanging on a hook whose owner is gone (a Pilgrim's ward yanked, then the Pilgrim killed): a player lets go with Jump
	if hero.state == &"grapple" and _ring_f == 0:
		_hang_f += 1
		if _hang_f > 40 and _hang_f % 6 == 0:
			_tap(&"jump", 2)
	else:
		_hang_f = 0
	_apply()
	if room.left and finished_tick < 0:
		finished_tick = t
		_release()


func _alive() -> Array[IchorEnemy]:
	var out: Array[IchorEnemy] = []
	for e: IchorEnemy in room.spawned:
		if is_instance_valid(e) and not e.dead:
			out.append(e)
	return out


## The Acolyte first (it wards), then the nearest by a distance that counts height double.
func _target() -> IchorEnemy:
	var best: IchorEnemy = null
	var bd: float = 1e9
	for e: IchorEnemy in _alive():
		var d: float = absf(e.global_position.x - hero.global_position.x) + 2.0 * absf(e.global_position.y - hero.global_position.y)
		if e.enemy_id == &"hollow_acolyte":
			d -= 160.0
		if d < bd:
			bd = d
			best = e
	return best


func _advance() -> void:
	var goal: float = float(room.rd.get("exit_x", room.room_w - 40.0)) + 6.0
	if room.wave < room.waves.size():
		goal = float((room.waves[room.wave] as Dictionary).get("at", 0)) + 8.0
		goal = minf(goal, float(room.rd.get("exit_x", room.room_w - 40.0)))
	elif not room.exit_open:
		return  # a wave is on its way; wait
	if hero.global_position.x < goal:
		_want[&"move_right"] = true
	# a gap in the floor ahead: a running jump
	for g: Variant in (room.rd.get("gaps", []) as Array):
		var ga: Array = g
		if hero.global_position.x > float(ga[0]) - 46.0 and hero.global_position.x < float(ga[1]) - 20.0 and hero.is_on_floor() and hero.global_position.y >= float(room.floor_y) - 4.0 and _jump_cd == 0:
			_want[&"move_right"] = true
			_want[&"jump"] = true
			_jump_cd = 30


func _fight(e: IchorEnemy) -> void:
	var dx: float = e.global_position.x - hero.global_position.x
	var dy: float = e.global_position.y - hero.global_position.y
	var dir: int = 1 if dx > 0.0 else -1
	hero.input.mouse_override = e.global_position + Vector2(0.0, -22.0)
	if ranged and _shoot(e, dx, dy, dir):
		return
	if ranged:
		_hand(&"ferrum")
	if dy < -36.0 and e.enemy_id != &"mote_moth":  # on a balcony above him: climb
		_climb_toward(e)
		return
	# Run 36 P0 (the TRIALS walk stood 3 s on the Cistern's balcony at x 989 swinging at a Lancer and a Thrall 58 px below him): he is on a
	# balcony above it: drop through (Down + Jump, as a player does) and walk toward it, never cut the air above its head
	if dy > 36.0 and e.enemy_id != &"mote_moth" and hero.is_on_floor():
		_want[&"move_down"] = true
		if _jump_cd == 0:
			_want[&"jump"] = true
			_jump_cd = 30
		_want[&"move_right" if dir > 0 else &"move_left"] = true
		return
	# the Warded Pilgrim: GRAPPLE (E) the ward's hook point once it is in range: the ward is yanked aside and he is stunned with his front open
	if hero.grapple.enabled() and e.enemy_id == &"warded_pilgrim" and bool(e.get(&"ward_up")) and absf(dx) < 175.0 and absf(dy) < 40.0 and _jump_cd == 0:
		for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
			var ring: Node2D = n as Node2D
			var op: Node = ring.get_parent() if ring != null else null
			while op != null and op != e:
				op = op.get_parent()
			if op == e:
				_ring = ring
				_ring_f = 6
				_jump_cd = 70
				break
	# a spitter keeps its distance: close in with a dash
	if e.enemy_id == &"gullet_miner" and absf(dx) > 90.0 and hero.is_on_floor() and _jump_cd == 0:
		_want[&"dash"] = true
		_want[&"move_right" if dir > 0 else &"move_left"] = true
		_jump_cd = 40
	# somebody stands between him and the one he wants (a Duelist in front of the Acolyte): jump and dash through to the far side
	if _flank_f == 0 and hero.is_on_floor() and _jump_cd == 0 and absf(dx) > 70.0:
		for o: IchorEnemy in _alive():
			if o != e and o.enemy_id != &"mote_moth" and absf(o.global_position.x - hero.global_position.x) < 56.0 and (o.global_position.x - hero.global_position.x) * float(dir) > 0.0 					and absf(o.global_position.y - hero.global_position.y) < 40.0 and (e.global_position.x - o.global_position.x) * float(dir) > 12.0:
				_flank_f = 24
				_flank_dir = dir
				_jump_cd = 70
				break
	# a guarded front (the Pilgrim's ward, the Ox's armour): jump and dash through to its back; it turns slowly, and the back takes the blow
	var guarded_front: bool = ((e.enemy_id == &"warded_pilgrim" and bool(e.get(&"ward_up"))) or e.enemy_id == &"ox_carrier") and e.facing == -dir
	# Run 24 C: a Warden behind its mantlet on his own level: over it (jump and dash) to its open side, not a walk into the beam (25 dodges a run)
	if e.enemy_id == &"lens_warden" and absf(dy) < 40.0 and int(e.get(&"cover_side")) == -dir:
		guarded_front = true
	if guarded_front and absf(dx) < 84.0 and hero.is_on_floor() and _jump_cd == 0 and _flank_f == 0:
		_flank_f = 24
		_flank_dir = dir
		_jump_cd = 70
	# the Duelist guards its front between thrusts (a blow does 25 %: nothing at the sword's damage, and three of them earn a riposte): a player does
	# not hit it then; he waits for the gold glint, parries it, and cuts in its open moments (a tell, a thrust, the parried stagger)
	var guard_wait: bool = e.enemy_id == &"gilt_duelist" and not (e.state == &"tell" or e.state == &"attack" or e.state == &"stagger")
	var reach: float = REACH_X
	if e.enemy_id == &"ox_carrier":
		reach = 46.0
	if e.enemy_id == &"mote_moth":
		reach = 64.0
	if e.enemy_id == &"lens_warden":
		reach = 40.0
	if absf(dx) > reach:
		_want[&"move_right" if dir > 0 else &"move_left"] = true
		if e.enemy_id == &"mote_moth" and absf(dy) > 20.0 and hero.is_on_floor() and _jump_cd == 0 and absf(dx) < 110.0:
			_want[&"jump"] = true
			_jump_cd = 40
	elif absf(dx) < reach * 0.5 and e.enemy_id != &"ox_carrier":
		_want[&"move_left" if dir > 0 else &"move_right"] = true  # not shoulder to shoulder
	if absf(dx) < reach + 14.0 and absf(dy) < 60.0 and not guarded_front and not guard_wait and ((t + _swing_phase) % 5 < 3):  # (a player lifts his finger now and then: a held key does not always re-swing)
		_want[&"attack_a"] = true
	# a Warden on his own floor: its pavise covers one side: go round it (the far side takes the blow)
	if e.enemy_id == &"lens_warden" and absf(dy) < 30.0:
		var cs: int = int(e.get(&"cover_side"))
		if cs != 0 and cs == -dir and absf(dx) < 60.0 and hero.is_on_floor() and _jump_cd == 0:
			_want[&"jump"] = true
			_want[&"move_right" if dir > 0 else &"move_left"] = true
			_jump_cd = 50


## Run 24 C: the weapon in hand (keys 1-3, through the input seam, like a player); true when it is in hand.
func _hand(w: StringName) -> bool:
	if hero.combat.weapon == w:
		return true
	if not Progression.unlocked(w):
		return false
	_want[{&"ferrum": &"weapon_1", &"arcanum": &"weapon_2", &"sagitta": &"weapon_3"}[w]] = true
	return false


## Run 24 C: a target up on a ledge (a Warden) or in the air (a moth) is shot from where he stands: the bow if the chain has given it, else magic.
## False when he has neither (he climbs and cuts, as before).
func _shoot(e: IchorEnemy, dx: float, dy: float, dir: int) -> bool:
	var up_high: bool = e.enemy_id == &"lens_warden" and dy < -36.0  # (moths: the sword, as before: standing to shoot a swarm let it dive on him, 12 hits a run)
	var spitter: bool = e.enemy_id == &"gullet_miner" and absf(dx) > 70.0 and absf(dy) < 40.0  # the Miner keeps its distance: shot, not chased (4 hits a run chasing it)
	if not up_high and not spitter:
		return false
	if e.enemy_id == &"lens_warden" and int(e.get(&"cover_side")) == -dir:
		return false  # its mantlet faces him: a shot only hits the shield (climb and go round it, as before)
	var w: StringName = &"sagitta" if Progression.unlocked(&"sagitta") else (&"arcanum" if Progression.unlocked(&"arcanum") else &"")
	if w == &"":
		return false
	if absf(dx) > 170.0:
		_want[&"move_right" if dir > 0 else &"move_left"] = true
	elif absf(dx) < 48.0 and e.enemy_id == &"lens_warden":
		_want[&"move_left" if dir > 0 else &"move_right"] = true  # a line, not under its feet
	if _hand(w) and ((t + _swing_phase) % 5 < 3):
		_want[&"attack_a"] = true
		ranged_shots[String(w)] = int(ranged_shots.get(String(w), 0)) + 1
	return true


## Up the balconies: the nearest platform that is above his feet by 20..66 px, walk under it, jump onto it.
func _climb_toward(e: IchorEnemy) -> void:
	var foot: float = hero.global_position.y
	var best: Rect2 = Rect2()
	var bd: float = 1e9
	for p: Rect2 in room.platform_rects:
		var rise: float = foot - p.position.y
		if rise < 18.0 or rise > 68.0:
			continue
		if p.position.y < e.global_position.y - 70.0:
			continue
		var d: float = absf(p.get_center().x - e.global_position.x) + absf(p.get_center().x - hero.global_position.x) * 0.5
		if d < bd:
			bd = d
			best = p
	if bd > 1e8:
		_want[&"move_right" if e.global_position.x > hero.global_position.x else &"move_left"] = true
		return
	if absf(hero.global_position.x - best.get_center().x) > best.size.x * 0.5 - 6.0:
		_want[&"move_right" if best.get_center().x > hero.global_position.x else &"move_left"] = true
		if absf(hero.global_position.x - best.get_center().x) < best.size.x * 0.5 + 40.0 and hero.is_on_floor() and _jump_cd == 0 and hero.global_position.x > best.position.x - 36.0 and hero.global_position.x < best.end.x + 36.0:
			_tap(&"jump", CLIMB_HOLD_F)  # Run 23 C: a held jump (a 1-tick tap is a ~41 px hop: it never reached the Loft's 58 px beam)
			_jump_cd = 40
	elif hero.is_on_floor() and _jump_cd == 0:
		_tap(&"jump", CLIMB_HOLD_F)
		_jump_cd = 40


## Answers to what an enemy shows: a gold tell is parried in its last 7 ticks, a red melee tell is dashed away from, a Warden's locked beam is jumped.
func _defend() -> void:
	for e: IchorEnemy in _alive():
		var id: int = e.get_instance_id()
		if e.state != &"tell":
			_seen.erase(id)
			continue
		if not _seen.has(id):
			_seen[id] = t
			_react[id] = REACT_F + _rng.randi_range(-2, 4)  # a human's reaction varies tell to tell (i23c: seeds 1-3 played identically)
		var since: int = t - int(_seen[id]) - (int(_react.get(id, REACT_F)) - REACT_F)
		if int(_done_tell.get(id, -1)) == int(_seen[id]):
			continue
		var dx: float = e.global_position.x - hero.global_position.x
		var dist: float = absf(dx)
		var kind: StringName = e.tell_kind_now()
		var tell_f: int = maxi(int(e.atk.get("tell_f", 15)), IchorEnemy.MIN_TELL_F)
		var left_f: int = tell_f - e.state_f
		if e.enemy_id == &"lens_warden":
			var in_line: bool = true  # the beam aims at wherever he stands when it locks
			if since >= REACT_F and left_f <= 5 and left_f >= 2 and in_line and _dodge_cd == 0 and dist < 440.0:
				_hold[&"dash"] = 2  # the dash's first frames carry no damage: through the line at the shot (a player's answer to a locked beam)
				_hold[&"move_left" if dx > 0.0 else &"move_right"] = 6
				_dodge_cd = 40
				_done_tell[id] = int(_seen[id])
				dodges += 1
			continue
		if dist > 96.0 or absf(e.global_position.y - hero.global_position.y) > 56.0:
			continue
		if kind == &"gold":
			if since >= REACT_F and left_f <= 9:
				_hold[&"parry"] = 8
				_done_tell[id] = int(_seen[id])
		elif kind == &"red" and e.enemy_id != &"mote_moth":
			if since >= REACT_F and left_f <= 12:
				_hold[&"dash"] = 2
				_hold[&"move_left" if dx > 0.0 else &"move_right"] = 8
				_done_tell[id] = int(_seen[id])
				dodges += 1


func _tap(a: StringName, frames: int) -> void:
	_hold[a] = maxi(frames, int(_hold.get(a, 0)))


## Run 24 C: a gap in the floor (the Cistern's water) is crossed with a running jump and a double jump whatever he is doing (fighting, shooting:
## the old answer lived in _advance only, and a fight across the water walked him into it: 4-5 "other" hits and room restarts a run).
var _gap_f: int = 0
var _gap_dir: int = 0


func _gap_guard() -> void:
	if _gap_f > 0:
		_gap_f -= 1
		_want[&"move_right" if _gap_dir > 0 else &"move_left"] = true
		_want.erase(&"move_left" if _gap_dir > 0 else &"move_right")
		if _gap_f == 14:
			_tap(&"jump", 10)  # the double jump near the top of the first (a fresh press: the first jump's 20-tick hold is over)
		return
	if not hero.is_on_floor() or hero.global_position.y < float(room.floor_y) - 4.0:
		return
	var hx: float = hero.global_position.x
	for g: Variant in (room.rd.get("gaps", []) as Array):
		var ga: Array = g
		var d: int = 0
		if bool(_want.get(&"move_right", false)) and hx > float(ga[0]) - 40.0 and hx < float(ga[0]):
			d = 1
		elif bool(_want.get(&"move_left", false)) and hx < float(ga[1]) + 40.0 and hx > float(ga[1]):
			d = -1
		if d != 0:
			_gap_f = 40
			_gap_dir = d
			_tap(&"jump", CLIMB_HOLD_F)
			return


func _apply() -> void:
	_gap_guard()
	for a: StringName in _hold.keys():
		if int(_hold[a]) > 0:
			_want[a] = true
			_hold[a] = int(_hold[a]) - 1
	for a2: StringName in ACTIONS:
		var on: bool = bool(_want.get(a2, false))
		var was: bool = bool(_down.get(a2, false))
		if on and not was:
			Input.action_press(a2)
		elif was and not on:
			Input.action_release(a2)
		_down[a2] = on


func _release() -> void:
	for a: StringName in ACTIONS:
		if bool(_down.get(a, false)):
			Input.action_release(a)
	_down.clear()
	if is_instance_valid(hero):
		hero.input.mouse_override = null
