class_name Veinwyrm
extends Actor
## The Veinwyrm, rebuilt (Run 04B C-s1, from Run 03 B4): a worm of bone, amber crystal and gold Ichor veins that lives in the vein under the academy
## cliff. A head with jaws, an eye and a crest, `segments` tapered plates and a tail. FOLLOW THE LEADER: the head leads, and body node i sits
## exactly i * `spacing` px of PATH behind it (it walks the head's own trail, so the body bends the way the head went); a small sine slither and a
## spring lag are added on top, positions drawn on whole pixels. It travels UNDER the floor (drawn behind the tiles), breaks out of it and dives
## back in. Its parts are drawn at 32 baked angles (nothing rotates).
##
## It rewards four styles of play, and its moves put the body where each one can use it:
##   GRAPPLE  two back segments carry an iron ring (a moving grapple anchor): hang from one and you ride its back, hits worth x RIDE
##   MELEE    on the arch the crests on top of the back go lit (ripe): a down-attack pogo on one bounces you and hits x POGO (any other hit on it is hard)
##   DAGGERS  a blink along the back cuts every segment it crosses, each x BLINK
##   BOW / MAGIC  while the jaw is open the eye is a weak spot: a shot into it is x EYE
## Plain hits are worth 1 (x0.6 in phase 2), so the styles are clearly the way to win (F2 BOSSES > WORM, the numbers are in the report).
##
## States (Actor.state): intro, idle (lurks under the floor), attack, phase, plea_in, plea, kill, spare, done.
##   Moves (data/bosses/worm.json): GROUND moves you dodge while the body is under the floor: root_wave (cracks run toward you along the floor, roots
##   coil up one after another), thorns (a row of thorns under your feet), vine_whip (a vine whips across from the ground). WINDOW moves with the body
##   out: arch (the whole worm arcs over the arena: ride it, pogo it, blink through it), rear_spit (rears, jaw open: gob and a toxic pool), and in
##   phase 2 spore_burst (a pod bursts into a poison cloud zone), burst (the floor cracks under you, it breaks out), tornado (gold sand).
##   Every one has a telegraph of 24 frames or more (a dirt trail runs under the floor, cracks glow, the jaw opens).
##   Phase 2 (at 45%, the head breaks out and roars): the body hardens (plain hits x0.6), the moves come faster, three window moves are added.
##   The plea (at 15%): it rests its chin on the ledge and its segments dim one by one; every blow clinks. HOLD attack 0.5 s near the head and it
##            dies (the gold flies into you, awakening +1); live through 3 slow nudges and it is spared (it sinks into the floor).
## Frame data is data/bosses/worm.json through WormMoves and the BossRunner (the frame counter of every move). The attack choice is the shared
## BossDirector. Hit-stop is per entity (Actor.add_hitstop).

signal fight_started()
signal phase_changed(phase: int)
signal plea_started()
signal fight_over(result: StringName)  ## &"killed" or &"spared"

const HEAD_R: float = 13.0
const SEG_RADII: Array[float] = [9.0, 8.5, 7.5, 6.5, 5.5, 4.5]  ## the hurtbox half-size of the six size classes (neck to tail), like the art
const TAIL_R: float = 6.0
const PLAIN_GATE_F: int = 10  ## a plain blow counts once per this many frames (one swing, not one per packed segment)
const EYE_R: float = 9.0  ## px around the eye: a hit that lands this close to it while the jaw is open is an EYE hit
const DEEP: float = 26.0  ## how far under the floor line it lurks
const BIG: int = 1 << 20  ## a dark timer that never runs out (the plea)

var hero: Hero = null
var health: Health = Health.new()
var hitbox: Hitbox = Hitbox.new()
var runner: BossRunner = BossRunner.new()
var visual: WormVisual = WormVisual.new()
var director: BossDirector = BossDirector.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var solid: TileMapLayer = null  ## the arena's solid tiles (the worm is under the floor where a tile is)
var floor_y: float = 416.0  ## the top of the floor
var bounds: Vector2 = Vector2(100.0, 700.0)  ## the x range it may break out in
var plea_rest: Vector2 = Vector2.ZERO  ## where the chin rests in the plea (room coordinates); ZERO = beside the right wall on the floor
var spacing: float = 13.0

var pts: Array[Vector2] = []  ## the body as drawn: 0 = head, 1 .. n = segments, n + 1 = tail (the path targets plus slither and spring lag)
var targets: Array[Vector2] = []  ## where each node sits on the head's path: exactly i * spacing of path behind the head (tests read it)
var trail: Array[Vector2] = []  ## the head's path, newest first, a sample every 1.5 px or less
var segs: Array[Hurtbox] = []
var lit: Array[bool] = []
var lit_until: Array[int] = []
var dark_f: Array[int] = []
var rings: Array[WormParts.Ring] = []
var pads: Array[WormParts.Pad] = []
var ring_idx: Array[int] = []
var mouth_open: bool = false
var flash_f: int = 0
var flash_i: int = 0
var head_dir: Vector2 = Vector2.LEFT
var hurt_f: int = 0  ## frames the head shows its hurt pose
var poise: Poise = null  ## Run 11 lane C: finishers and specials fill it during an attack; full = it hangs stunned, jaw open, for the punish window
var poise_breaks: int = 0
var stun_left: int = 0
var roar_f: int = 0  ## frames the head shows its roar pose
var bite_f: int = 0  ## frames the head shows its bite (with the smear)
var style_hits: Dictionary[StringName, int] = {}  ## hits by style: plain, pogo, blink, eye, ride, guard (tests, the bot, the proof)
var style_damage: Dictionary[StringName, int] = {}
var riding: bool = false  ## the hero hangs from one of our rings right now
var rides: int = 0
var crest_breaks: int = 0
var last_hit_style: StringName = &""

var phase: int = 1
var intro_f: int = 90
const INTRO_OUT_F: int = 80  ## Run 13 C: the intro's break-out and roar, in ticks of the intro state
const INTRO_ROAR_F: int = 123
var _intro_show: bool = false
var gap_f: int = 60
var attack_id: StringName = &""
var last_attack: StringName = &""
var forced_next: StringName = &""
var forced_queue: Array[StringName] = []
var attacks_started: Dictionary[StringName, int] = {}
var started: bool = false
var result: StringName = &""
var hold_f: int = 0
var swats_done: int = 0
var swat_wait: int = 0
var clinks: int = 0
var hits_taken: int = 0
var contact_hits: int = 0
var plea_hp: int = 1
var phase2_hp: int = 1
var pending_phase2: bool = false
var contact_all: bool = false  ## the whole body hurts to touch (leap, burst)
var max_above: int = 0  ## most segments above the floor at one time (tests)
var max_hero_speed_ride: float = 0.0

var _frame_n: int = 0
var _last_hero_hit_f: int = -9999
var _start_pt: Vector2 = Vector2.ZERO  ## the head when the move began
var _ex: float = 0.0  ## the x it breaks out at
var _x2: float = 0.0  ## the x a leap lands at
var _vel: Vector2 = Vector2.ZERO
var _air: bool = false
var _vel_s: Array[Vector2] = []  ## the spring lag velocities of the nodes
var _slither_t: float = 0.0
var _dirt_f: int = 0
var _dirt_x: float = -99999.0
var _apex_done: bool = false
var _plain_hit_f: int = -9999
var _ripe_again: int = 0
var _pad_f: Array[int] = []  ## the frame a pogo last bounced off the pad of node i
var _roots: Array[Dictionary] = []
var _contact_marked: Array[Hurtbox] = []
var _bursts: Array[Dictionary] = []
var _head_prev: Vector2 = Vector2.ZERO
var _sink: bool = false
var _sunk: bool = false


func _ready() -> void:
	WormMoves.register_f2()
	BossRunner.register_f2()
	director.register_f2(WormMoves.TAB, &"worm", WormMoves.director_table())
	director.rng = rng
	add_to_group(&"bosses")
	add_to_group(&"worm")
	collision_layer = 0
	collision_mask = 0
	rng.seed = 23
	health.name = "Health"
	health.max_hp = int(F2Tunables.get_f(&"worm_hp", float(WormMoves.data().get("hp", 480))))
	_thresholds()
	health.floor_hp = plea_hp
	add_child(health)
	poise = Poise.new().setup(&"worm", self)
	hitbox.name = "Hitbox"
	hitbox.team = &"enemy"
	add_child(hitbox)
	runner.actor = self
	runner.hitbox = hitbox
	runner.team = &"enemy"
	runner.finished.connect(_on_attack_finished)
	runner.exited.connect(_on_attack_exited)
	visual.worm = self
	visual.name = "Visual"
	add_child(visual)
	build_body()
	Events.hero_hurt.connect(_on_hero_hurt)
	set_state(&"intro")
	if has_node(^"/root/Bridge"):
		get_node(^"/root/Bridge").call("watch", self)


func _exit_tree() -> void:
	if Events.hero_hurt.is_connected(_on_hero_hurt):
		Events.hero_hurt.disconnect(_on_hero_hurt)
	_clear_bursts()


## The body: the F2 segment count, laid out along the floor under the ground behind the head (which starts where the node is). The trail is
## pre-filled as a straight line behind the head so the first frame already has every node at its place on the path.
func build_body() -> void:
	for h: Hurtbox in segs:
		if is_instance_valid(h):
			h.queue_free()
	for r: WormParts.Ring in rings:
		if is_instance_valid(r):
			r.queue_free()
	for pd: WormParts.Pad in pads:
		if is_instance_valid(pd):
			pd.queue_free()
	segs.clear()
	rings.clear()
	pads.clear()
	pts.clear()
	targets.clear()
	trail.clear()
	lit.clear()
	lit_until.clear()
	_pad_f.clear()
	dark_f.clear()
	_vel_s.clear()
	spacing = float(WormMoves.data().get("spacing", 10))
	var n: int = clampi(int(F2Tunables.get_f(&"worm_segments", float(WormMoves.data().get("segments", 12)))), 6, 14)
	var total: int = n + 2
	var head_at: Vector2 = Vector2(global_position.x, floor_y + DEEP)
	var len_px: float = float(total + 3) * spacing
	var k: float = 0.0
	while k <= len_px:
		trail.append(head_at + Vector2(k, 0.0))  # newest first: the head, then the path it "came" along (behind it, to the right)
		k += 1.5
	ring_idx.clear()
	for ri_var: Variant in (WormMoves.data().get("ring_segments", [3, 7]) as Array):
		if int(ri_var) < n:
			ring_idx.append(int(ri_var))
	for i: int in total:
		pts.append(head_at + Vector2(float(i) * spacing, 0.0))
		targets.append(pts[i])
		_vel_s.append(Vector2.ZERO)
		lit.append(false)
		lit_until.append(0)
		_pad_f.append(-9999)
		dark_f.append(0)
		var hb: Hurtbox = Hurtbox.new()
		hb.name = "Hurt%d" % i
		hb.team = &"enemy"
		var r: float = HEAD_R if i == 0 else (TAIL_R if i == total - 1 else SEG_RADII[WormVisual.seg_class(i, n)] + 1.0)
		hb.rect = Rect2(-r, -r, r * 2.0, r * 2.0)
		hb.layer_bit = Actor.L_ENEMY_HURT
		hb.actor = self
		hb.on_hit = _on_seg_hit.bind(i)
		add_child(hb)
		hb.top_level = true
		segs.append(hb)
		var pad: WormParts.Pad = WormParts.Pad.new()
		pad.name = "Pad%d" % i
		pad.worm = self
		pad.idx = i
		add_child(pad)
		pad.top_level = true
		pads.append(pad)
	for ri: int in ring_idx:
		var ring: WormParts.Ring = WormParts.Ring.new()
		ring.name = "Ring%d" % ri
		ring.worm = self
		ring.idx = ri
		add_child(ring)
		ring.top_level = true
		ring.global_position = WormParts.PARK
		ring.visible = false
		rings.append(ring)
	_head_prev = pts[0]
	global_position = pts[0].round()
	_update_body()


func segment_count() -> int:
	return pts.size() - 2


# ------------------------------------------------------------------ the body
## True when the point is inside a solid tile (the worm is under the ground there).
func in_solid(p: Vector2) -> bool:
	if solid != null and is_instance_valid(solid):
		return solid.get_cell_source_id(solid.local_to_map(solid.to_local(p))) != -1
	return p.y > floor_y


func hidden(i: int) -> bool:
	return in_solid(pts[i])


func angle_of(i: int) -> int:
	if i == 0:
		return WormVisual.angle_index(head_dir)
	return WormVisual.angle_index(pts[i - 1] - pts[i])


func is_dark(i: int) -> bool:
	return dark_f[i] > 0


func is_lit(i: int) -> bool:
	return lit[i]


func above_count() -> int:
	var c: int = 0
	for i: int in pts.size():
		if not hidden(i):
			c += 1
	return c


func _set_head(p: Vector2) -> void:
	pts[0] = p


## FOLLOW THE LEADER. The head's path is kept as a trail of points (newest first); node i is the point exactly i * spacing of path behind the
## head (`targets`). Then the cosmetic life on top: a small sine slither across the path (it grows from the neck back) and a damped spring that
## lags the drawn node a little behind its target. `pts` is what is drawn and hit; `targets` is the clean path the tests measure.
func _follow() -> void:
	var head: Vector2 = pts[0]
	var last: Vector2 = trail[0]
	var d: float = head.distance_to(last)
	if d > 120.0:  # a teleport (a restart, set_done): lay the body straight behind the head again
		for j: int in trail.size():
			trail[j] = head + Vector2(float(j) * 1.5, 0.0)
	elif d > 0.001:
		var steps: int = ceili(d / 1.5)
		for st: int in range(1, steps + 1):
			trail.push_front(last.lerp(head, float(st) / float(steps)))
	# the arc length each node needs, then cut the trail's tail that nothing will ever need again
	var need: float = float(pts.size() + 2) * spacing
	var acc: float = 0.0
	var ti: int = 0
	var want: int = 1
	targets[0] = head
	while ti < trail.size() - 1 and want < pts.size():
		var seg_l: float = trail[ti].distance_to(trail[ti + 1])
		while want < pts.size() and acc + seg_l >= float(want) * spacing:
			var over: float = float(want) * spacing - acc
			targets[want] = trail[ti].lerp(trail[ti + 1], over / maxf(seg_l, 0.0001))
			want += 1
		acc += seg_l
		ti += 1
		if acc > need + 12.0:
			break
	while want < pts.size():  # a trail too short (only at the very start): the straight line behind
		targets[want] = trail[trail.size() - 1] + Vector2(float(want) * spacing - acc, 0.0)
		want += 1
	if acc > need + 12.0 and ti + 1 < trail.size():
		trail.resize(ti + 2)
	# the slither and the spring lag
	var on: bool = F2Tunables.get_b(&"worm_slither", true) and state not in [&"plea", &"plea_in", &"kill", &"spare", &"done", &"intro"]
	_slither_t += 0.09
	for i: int in range(1, pts.size()):
		var want_p: Vector2 = targets[i]
		if on:
			var along: Vector2 = (targets[i - 1] - targets[i]).normalized()
			var norm: Vector2 = Vector2(-along.y, along.x)
			var amp: float = 2.2 * minf(1.0, float(i) / 3.0) * (0.5 if hidden(i) else 1.0)
			want_p += norm * amp * sin(_slither_t - float(i) * 0.55)
			var v: Vector2 = _vel_s[i] * 0.55 + (want_p - pts[i]) * 0.42
			_vel_s[i] = v
			pts[i] += v
		else:
			pts[i] = want_p
			_vel_s[i] = Vector2.ZERO


func _update_body() -> void:
	_follow()
	var hv: Vector2 = pts[0] - _head_prev
	if hv.length() > 0.3:
		head_dir = hv.normalized()
	_head_prev = pts[0]
	var alive: bool = state not in [&"intro", &"done"]
	var above: int = 0
	for i: int in pts.size():
		segs[i].global_position = pts[i].round()
		var h: bool = hidden(i)
		segs[i].enabled = alive and not h
		if not h:
			above += 1
		if dark_f[i] > 0 and dark_f[i] < BIG:
			dark_f[i] -= 1
		if lit[i] and (h or _frame_n >= lit_until[i]):
			lit[i] = false
	max_above = maxi(max_above, above)
	global_position = pts[0].round()
	_update_parts()
	if flash_f > 0:
		flash_f -= 1
	if hurt_f > 0:
		hurt_f -= 1
	if roar_f > 0:
		roar_f -= 1
	if bite_f > 0:
		bite_f -= 1
	_dirt_trail()
	visual.queue_redraw()


## The dirt trail: while the head travels under the floor it pushes up a puff of dust on the floor line above it (the telegraph of a
## move that is about to break out), every 6 frames while it moves.
func _dirt_trail() -> void:
	_dirt_f += 1
	if state not in [&"attack", &"idle", &"phase"] or not hidden(0) or not is_inside_tree():
		return
	if _dirt_f % 6 == 0 and absf(pts[0].x - _dirt_x) > 3.0:
		FxSpawner.spawn_in(get_tree(), &"dust_land", Vector2(pts[0].x, floor_y), 1, 0.0)
		SoundCues.play(get_tree(), &"worm_burrow")
		_dirt_x = pts[0].x


## The rings follow their segments (parked while the segment is under the floor), the pogo pads sit on the lit segments, and a hero who hangs
## from one of our rings is carried along with it: that is riding its back.
func _update_parts() -> void:
	for r: WormParts.Ring in rings:
		var usable: bool = state in [&"attack", &"idle", &"phase"] and not hidden(r.idx) and pts[r.idx].y < floor_y - 10.0
		var was: bool = not r.parked
		r.follow(pts[r.idx], usable)
		if was and not usable:
			_drop_hero_from(r)
	riding = false
	if hero != null and is_instance_valid(hero) and hero.state == &"grapple" and hero.grapple.attached():
		for r: WormParts.Ring in rings:
			if hero.grapple.anchor_node == r and not r.parked:
				riding = true
				var mv: Vector2 = r.moved()
				if mv != Vector2.ZERO:
					hero.global_position += mv
				hero.grapple.anchor = r.global_position
				hero.grapple.hook_pos = r.global_position
	for i: int in pads.size():
		pads[i].set_on(lit[i] and not hidden(i), pts[i])


## The segment a hero hangs from went under the floor: he lets go and falls.
func _drop_hero_from(r: WormParts.Ring) -> void:
	if hero != null and is_instance_valid(hero) and hero.state == &"grapple" and hero.grapple.anchor_node == r:
		hero.grapple.release(&"lost")
		hero.leave_grapple()


## Touching the worm hurts at the head while it is out (a bite) and the whole body while it bursts. Hanging from a ring is safe.
func _contact() -> void:
	if hero == null or not is_instance_valid(hero):
		return
	if state != &"attack" or _sunk or riding:
		return
	if _frame_n % 40 == 0:
		_contact_marked.clear()
	var dmg: int = WormMoves.damage_of(&"body")
	var top: int = pts.size() if contact_all else 1
	for i: int in top:
		if hidden(i):
			continue
		var r: float = HEAD_R if i == 0 else SEG_RADII[WormVisual.seg_class(i, segment_count())] + 1.0
		var rect: Rect2 = Rect2(pts[i] - Vector2(r, r), Vector2(r * 2.0, r * 2.0))
		if WormHazards.hit_hero(get_tree(), rect, self, dmg, pts[i], Vector2(float(signi(int(hero.global_position.x - pts[i].x)) * 150), -130.0), _contact_marked):
			contact_hits += 1
			bite_f = 14


# ------------------------------------------------------------------ the tick
func _tick() -> void:
	_find_hero()
	_sync_f2()
	state_f += 1
	_frame_n += 1
	if started and hero != null and is_instance_valid(hero):
		director.observe(hero.global_position.x)
	_update_bursts()
	poise.tick()
	match state:
		&"intro":
			if state_f == 1 and Beats.play(&"worm_intro", {"boss": self}) and Beats.scene_playing():  # Run 13 C: the short version has nothing to show
				_begin_intro_show()
			if _intro_show:
				_tick_intro_show()
			else:
				_lurk(0.0, 1.0)
			if state_f >= intro_f and not Beats.scene_playing():
				started = true
				fight_started.emit()
				GameState.music_cue.emit(&"golem_fight")  # no worm track yet: the Golem fight track (existing file) until GG picks one
				_enter_idle(40)
		&"idle":
			_tick_idle()
		&"attack":
			if runner.running:
				runner.tick()
				_attack_events()
		&"phase":
			_tick_phase()
		&"stun":
			_tick_stun()
		&"plea_in":
			_tick_plea_in()
		&"plea":
			_tick_plea()
		&"kill":
			_tick_kill()
		&"spare":
			_tick_spare()
		_:
			pass
	_update_body()
	_contact()


func _find_hero() -> void:
	if hero == null or not is_instance_valid(hero):
		hero = get_tree().get_first_node_in_group(&"hero") as Hero


func hp_ratio() -> float:
	return float(health.hp) / float(maxi(1, health.max_hp))


func _thresholds() -> void:
	var mx: int = health.max_hp
	plea_hp = maxi(1, ceili(float(mx) * F2Tunables.get_f(&"worm_plea_pct", 15.0) / 100.0))
	phase2_hp = maxi(plea_hp + 1, ceili(float(mx) * F2Tunables.get_f(&"worm_phase2_pct", 50.0) / 100.0))


func _sync_f2() -> void:
	if state_f % 15 != 0:
		return
	var hp_f2: int = int(F2Tunables.get_f(&"worm_hp", float(health.max_hp)))
	if hp_f2 != health.max_hp and state != &"done":
		var k: float = float(hp_f2) / float(maxi(1, health.max_hp))
		health.max_hp = hp_f2
		health.hp = clampi(roundi(float(health.hp) * k), 1, hp_f2)
	_thresholds()
	health.floor_hp = plea_hp


func _face_hero() -> void:
	if hero == null:
		return
	var dx: float = hero.global_position.x - pts[0].x
	if absf(dx) > 2.0:
		facing = 1 if dx > 0.0 else -1


# ------------------------------------------------------------------ idle: lurk under the floor, then choose
func _enter_idle(gap: int) -> void:
	set_state(&"idle")
	gap_f = gap
	hitbox.deactivate()
	mouth_open = false
	contact_all = false


## Under the floor: the head drifts toward `off` px from the hero's x, `depth` times DEEP under the floor line, `speed` px per frame.
func _lurk(off: float, speed: float) -> void:
	var tx: float = pts[0].x
	if hero != null and is_instance_valid(hero):
		tx = clampf(hero.global_position.x + off, bounds.x, bounds.y)
	var p: Vector2 = pts[0]
	p.x = move_toward(p.x, tx, speed)
	p.y = move_toward(p.y, floor_y + DEEP, 1.2)
	_set_head(p)


func _tick_idle() -> void:
	if hero == null:
		return
	_face_hero()
	if pending_phase2:
		_begin_phase2()
		return
	if not F2Tunables.get_b(&"worm_ai", true):
		_lurk(0.0, 0.0)
		return
	_lurk(float(-facing) * 40.0, 1.6)
	if gap_f > 0:
		gap_f -= 1
		return
	choose_attack()


func choose_attack() -> void:
	var d: float = absf(hero.global_position.x - pts[0].x) if hero != null else 200.0
	var id: StringName = forced_next
	forced_next = &""
	if id == &"" and not forced_queue.is_empty():
		id = forced_queue.pop_front()
	if id != &"":
		director.record(id)
	else:
		var dy: float = (hero.global_position.y - (floor_y - 60.0)) if hero != null else 0.0
		var grounded: bool = hero.is_on_floor() if hero != null else true
		id = director.pick(phase, d, dy, _frame_n - _last_hero_hit_f, grounded)
		if id == &"":
			id = &"leap"
			director.record(id)
	start_attack(id)


func _on_hero_hurt(_pos: Vector2, _damage: int) -> void:
	_last_hero_hit_f = _frame_n


func start_attack(id: StringName) -> void:
	attack_id = id
	attacks_started[id] = int(attacks_started.get(id, 0)) + 1
	_face_hero()
	_start_pt = pts[0]
	_air = false
	_apex_done = false
	_ripe_again = 0
	_vel = Vector2.ZERO
	_roots.clear()
	_contact_marked.clear()
	contact_all = false
	var hx: float = hero.global_position.x if hero != null else (bounds.x + bounds.y) * 0.5
	var mid: float = (bounds.x + bounds.y) * 0.5
	var j: Dictionary = WormMoves.attack_json(id)
	match id:
		&"rear_spit", &"spore_burst":
			_ex = _pick_exit(110.0, 190.0)
		&"arch":
			_ex = _pick_exit(170.0, 260.0)
			_x2 = clampf(hx + (hx - _ex) * 0.9, bounds.x, bounds.y)
			if absf(_x2 - _ex) < 220.0:
				_x2 = clampf(_ex + (220.0 if _ex < mid else -220.0), bounds.x, bounds.y)
		&"burst":
			_ex = clampf(hx, bounds.x, bounds.y)
			_x2 = _ex + 18.0 * float(facing)
		&"tornado":
			# from the far side of the arena: the sand drifts toward the hero
			_ex = bounds.y - 40.0 if hx < mid else bounds.x + 40.0
		&"root_wave":
			# the cracks run along the floor toward you from the far side, one root every step_f frames; the last one comes up where you stand
			var n: int = int(F2Tunables.get_f(&"worm_roots", float(j.get("roots", 6))))
			var step: float = float(j.get("step_px", 34))
			var dir: int = 1 if hx < mid else -1  # from the left when you stand on the left half... the wave comes from the far side
			dir = -dir
			var last_x: float = hx + float(dir) * 24.0
			var first_x: float = last_x - float(dir) * float(n - 1) * step
			if first_x < bounds.x or first_x > bounds.y:
				dir = -dir
				last_x = hx + float(dir) * 24.0
				first_x = last_x - float(dir) * float(n - 1) * step
			var step_f: int = int(j.get("step_f", 8))
			for k: int in n:
				_roots.append({"x": clampf(first_x + float(dir) * float(k) * step, bounds.x + 16.0, bounds.y - 16.0), "at": int(j.get("startup_f", 40)) + k * step_f, "dir": dir})
			_ex = float(_roots[0]["x"])
		&"thorns":
			_ex = clampf(hx + rng.randf_range(-30.0, 30.0), bounds.x + 90.0, bounds.y - 90.0)
		&"vine_whip":
			var side: int = 1 if rng.randf() < 0.5 else -1
			_ex = hx + float(side) * rng.randf_range(80.0, 120.0)
			if _ex < bounds.x + 30.0 or _ex > bounds.y - 30.0:
				side = -side
				_ex = hx + float(side) * rng.randf_range(80.0, 120.0)
			_ex = clampf(_ex, bounds.x + 30.0, bounds.y - 30.0)
			_x2 = float(-side)  # the way the vine whips
		_:
			_ex = hx
	set_state(&"attack")
	runner.start(WormMoves.build(id), facing)
	_attack_events()  # frame 0 (the mark) happens now: the runner's first frame is not ticked


func _pick_exit(lo: float, hi: float) -> float:
	var hx: float = hero.global_position.x if hero != null else (bounds.x + bounds.y) * 0.5
	var side: int = 1 if rng.randf() < 0.5 else -1
	var x: float = hx + float(side) * rng.randf_range(lo, hi)
	if x < bounds.x + 20.0 or x > bounds.y - 20.0:
		x = hx - float(side) * rng.randf_range(lo, hi)
	return clampf(x, bounds.x + 20.0, bounds.y - 20.0)


static func _ease(k: float) -> float:
	var t: float = clampf(k, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _ease_out(k: float) -> float:
	var t: float = clampf(k, 0.0, 1.0)
	return 1.0 - (1.0 - t) * (1.0 - t)


## The head of a rear at move frame `f`: underground to the exit (the mark shows where), up out of the hole, a sway at the top, down again.
func _rear_head(f: int, su: int, rise_f: int, dive_at: int, dive_f: int, ex: float, h: float) -> Vector2:
	var under: float = floor_y + DEEP
	if f < su:
		return _start_pt.lerp(Vector2(ex, under), _ease(float(f) / float(maxi(1, su))))
	var top_f: int = su + rise_f
	if f < top_f:
		return Vector2(ex, lerpf(under, floor_y - h, _ease_out(float(f - su) / float(maxi(1, rise_f)))))
	var sway: float = 9.0 * sin(float(f - top_f) * 0.045)
	var top: Vector2 = Vector2(ex + sway, floor_y - h + 3.0 * sin(float(f) * 0.08))
	if f < dive_at:
		return top
	var k: float = clampf(float(f - dive_at) / float(maxi(1, dive_f)), 0.0, 1.0)
	return top.lerp(Vector2(ex, floor_y + DEEP * 2.2), k * k)


## Frame events of the running move (what the worm DOES at a frame; when it happens is the data's).
func _attack_events() -> void:
	if not runner.running:
		return
	var f: int = runner.frame
	var d: AttackData = runner.data
	var j: Dictionary = WormMoves.attack_json(attack_id)
	var su: int = d.startup_f
	var dive_at: int = su + d.active_f
	var rear_h: float = F2Tunables.get_f(&"worm_rear_h", float(WormMoves.data().get("rear_h", 140)))
	if phase >= 2:
		rear_h = F2Tunables.get_f(&"worm_rear_h_p2", float(WormMoves.data().get("rear_h_p2", 118)))
	var under: float = floor_y + DEEP
	match attack_id:
		&"rear_spit", &"spore_burst", &"tornado":
			if f == 0:
				_mark(_ex)
			if f == su:
				_break_out(_ex)
			_set_head(_rear_head(f, su, int(j.get("rise_f", 30)), dive_at, d.recovery_f, _ex, rear_h))
			if attack_id == &"tornado":
				if f == int(j.get("spawn_at", 78)):
					_spawn_tornado(j)
				mouth_open = f >= int(j.get("spawn_at", 78)) - 6 and f < dive_at
			else:
				var open_at: int = int(j.get("open_at", 78))
				var spit_at: int = int(j.get("spit_at", 102))
				mouth_open = f >= open_at and f < spit_at + 14
				if f == open_at:
					SoundCues.play(get_tree(), &"worm_roar")
				if f == spit_at:
					spit(attack_id == &"spore_burst")
		&"arch", &"burst":
			if f == 0:
				_mark(_ex)
			if f < su:
				_set_head(_start_pt.lerp(Vector2(_ex, under), _ease(float(f) / float(maxi(1, su)))))
			else:
				if f == su:
					_launch(j)
					_break_out(_ex)
				_fly(j)
				if attack_id == &"burst":
					contact_all = true
					mouth_open = _air
				else:
					# the arch: the jaw opens around the top of the arc (the eye is the weak spot), the back goes ripe, the head roars
					mouth_open = _air and absf(_vel.y) < 1.7
					if _air and not _apex_done and _vel.y >= 0.0:
						_apex_done = true
						roar_f = int(j.get("roar_at_apex_f", 44))
						SoundCues.play(get_tree(), &"worm_roar")
						light_segments(3)
						_ripe_again = f + 34
					if _ripe_again > 0 and f == _ripe_again:
						light_segments(2)
		&"root_wave":
			if f == 0:
				SoundCues.play(get_tree(), &"worm_burrow")
			var n_r: int = _roots.size()
			var last_at: int = int(_roots[n_r - 1]["at"])
			var x0: float = float(_roots[0]["x"])
			var x1: float = float(_roots[n_r - 1]["x"])
			var hx_now: float
			if f < su:
				hx_now = lerpf(_start_pt.x, x0, _ease(float(f) / float(maxi(1, su))))
			else:
				hx_now = lerpf(x0, x1, clampf(float(f - su) / float(maxi(1, last_at - su)), 0.0, 1.0))
			_set_head(Vector2(hx_now, under))
			for r: Dictionary in _roots:
				if f == int(r["at"]) - int(j.get("mark_f", 24)):
					WormHazards.Eruption.make(get_tree(), Vector2(float(r["x"]), floor_y), "root", &"world_worm_root", int(j.get("mark_f", 24)), int(j.get("root_active_f", 14)),
						Vector2(float(j.get("root_w", 24)), float(j.get("root_h", 44))), 0.0, int(r["dir"]), WormMoves.damage_of(&"root"), self)
		&"thorns":
			if f == 0:
				var w: float = float(j.get("width_px", 160))
				var e: WormHazards.Eruption = WormHazards.Eruption.make(get_tree(), Vector2(_ex, floor_y), "thorns", &"world_worm_thorns", int(j.get("mark_f", 38)),
					int(j.get("thorn_active_f", 24)), Vector2(w, float(j.get("height_px", 46))), 0.0, 1, WormMoves.damage_of(&"root"), self)
				e.fx_dx = -88.0
			_set_head(Vector2(lerpf(_start_pt.x, _ex, _ease(float(f) / float(maxi(1, su)))), under))
		&"vine_whip":
			if f == 0:
				var dir_v: int = int(_x2)
				var reach: float = float(j.get("reach_px", 96))
				var e_v: WormHazards.Eruption = WormHazards.Eruption.make(get_tree(), Vector2(_ex, floor_y), "vine", &"world_worm_vine", int(j.get("mark_f", 36)),
					int(j.get("whip_at_f", 14)) + int(j.get("whip_active_f", 30)), Vector2(reach, float(j.get("whip_height_px", 62))), float(dir_v) * (8.0 + reach * 0.5), dir_v, WormMoves.damage_of(&"root"), self)
				e_v.hit_delay_f = int(j.get("whip_at_f", 14))
			_set_head(Vector2(lerpf(_start_pt.x, _ex, _ease(float(f) / float(maxi(1, su)))), under))
		_:
			pass


## The floor shudders where it will break out: the telegraph (the quake effect, 40 frames of warning; the burst adds spikes at the break).
func _mark(x: float) -> void:
	FxSpawner.spawn_in(get_tree(), &"world_worm_quake", Vector2(x, floor_y), 1, 0.0)
	MoveRunner.play_sfx(get_tree(), &"sfx_move_step_stone_01")


func _break_out(x: float) -> void:
	FxSpawner.spawn_in(get_tree(), &"dust_land", Vector2(x, floor_y), 1, 0.0)
	if attack_id == &"burst":
		FxSpawner.spawn_in(get_tree(), &"world_worm_spike", Vector2(x, floor_y), 1, 0.0)
	Events.camera_shake.emit(2, 10)


## The leap or the burst starts: a ballistic head from under the floor at `_ex`, landing at `_x2`.
func _launch(j: Dictionary) -> void:
	var g: float = float(j.get("gravity", 0.3))
	var peak: float = float(j.get("peak_px", 120)) + DEEP
	var vy0: float = -sqrt(2.0 * g * peak)
	var t_air: float = 2.0 * absf(vy0) / g
	_vel = Vector2((_x2 - _ex) / t_air, vy0)
	_set_head(Vector2(_ex, floor_y + DEEP))
	_air = true


func _fly(j: Dictionary) -> void:
	var g: float = float(j.get("gravity", 0.3))
	var p: Vector2 = pts[0]
	if _air:
		_vel.y += g
		p += _vel
		if _vel.y > 0.0 and p.y > floor_y + 6.0:
			_air = false
			_vel = Vector2(_vel.x * 0.5, 3.0)
			FxSpawner.spawn_in(get_tree(), &"dust_land", Vector2(p.x, floor_y), 1, 0.0)
	else:
		p += _vel
		if p.y > floor_y + DEEP * 2.2:
			_vel.y = 0.0
	_set_head(p)


# ------------------------------------------------------------------ ripe (lit) segments: the melee reward
## The crests on top of the back go lit (ripe, glowing): up to `count` segments that are above the floor, the highest first, never two next to
## each other and never a ring segment. A down-attack pogo on one is worth x POGO and cracks the crystal; they go out after RIPE TIME or when
## the segment goes under the floor.
func light_segments(count: int) -> void:
	var order: Array[int] = []
	for i: int in range(2, pts.size() - 1):
		if hidden(i) or pts[i].y > floor_y - 22.0 or lit[i] or ring_idx.has(i):
			continue
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return pts[a].y < pts[b].y)
	var chosen: Array[int] = []
	for i: int in order:
		var ok: bool = true
		for c: int in chosen:
			if absi(c - i) < 2:
				ok = false
		if ok and chosen.size() < count:
			chosen.append(i)
	for i: int in chosen:
		lit[i] = true
		lit_until[i] = _frame_n + int(F2Tunables.get_f(&"worm_lit_f", float(WormMoves.data().get("lit_f", 150))))
		dark_f[i] = 0
	if not chosen.is_empty():
		FxSpawner.spawn_in(get_tree(), &"hit_spark", pts[chosen[0]], 1, 0.0)


func lit_indices() -> Array[int]:
	var out: Array[int] = []
	for i: int in lit.size():
		if lit[i]:
			out.append(i)
	return out


func spit(as_pod: bool = false) -> void:
	var j: Dictionary = WormMoves.attack_json(&"spore_burst" if as_pod else &"rear_spit")
	var tx: float = hero.global_position.x if hero != null else pts[0].x - 120.0
	var land: float = hero.global_position.y if (hero != null and hero.is_on_floor()) else floor_y
	var from: Vector2 = pts[0] + Vector2(float(facing) * 14.0, -2.0)
	if hero != null:
		from = pts[0] + WormVisual.head_point("mouth", &"open", angle_of(0))
	WormHazards.Spit.throw_at(get_tree(), from, tx, land, int(j.get("flight_f", 46)), 0.16, WormMoves.damage_of(&"spit"), self, as_pod)
	SoundCues.play(get_tree(), &"worm_burst")
	MoveRunner.play_sfx(get_tree(), &"sfx_swing_heavy_01")


func _spawn_tornado(j: Dictionary) -> void:
	var dirn: int = 1 if _ex < (bounds.x + bounds.y) * 0.5 else -1
	WormHazards.Tornado.spawn(get_tree(), Vector2(_ex, floor_y), dirn, float(j.get("speed_px_f", 0.7)), int(j.get("life_f", 420)), WormMoves.damage_of(&"sand"), bounds.x, bounds.y, self)


func _on_attack_finished(_a: AttackData) -> void:
	if state == &"plea":
		swats_done += 1
		swat_wait = int(WormMoves.data().get("plea", {}).get("swat_gap_f", 90))
		return
	if state == &"attack":
		last_attack = attack_id
		mouth_open = false
		contact_all = false
		var gap: Array = WormMoves.data().get("gap_f" if phase == 1 else "gap_f_phase2", [40, 80])
		var lo: int = int(F2Tunables.get_f(&"worm_gap_min", float(gap[0])))
		var hi: int = maxi(lo, int(F2Tunables.get_f(&"worm_gap_max", float(gap[1]))))
		if phase >= 2:
			lo = int(float(lo) * 0.7)
			hi = int(float(hi) * 0.7)
		_enter_idle(lo + rng.randi() % maxi(1, hi - lo + 1))


func _on_attack_exited(_a: AttackData, _at: int) -> void:
	hitbox.deactivate()
	mouth_open = false
	contact_all = false


# ------------------------------------------------------------------ being hit
## A hero blow from range (a bolt, an arrow, a beam): the weapon's school or a shot in flight.
func is_ranged(info: HitInfo) -> bool:
	if info.projectile != null:
		return true
	return info.data != null and (info.data.type == &"arcanum" or info.data.type == &"sagitta")


func head_pose() -> StringName:
	if state in [&"plea_in", &"plea"]:
		return &"hurt"
	if hurt_f > 0:
		return &"hurt"
	if roar_f > 0:
		return &"roar"
	if bite_f > 0:
		return &"bite"
	return &"open" if mouth_open else &"closed"


## Where the eye is now (room coordinates): the head's centre plus the eye point of the current pose and angle.
func eye_pos() -> Vector2:
	return pts[0].round() + WormVisual.head_point("eye", head_pose(), angle_of(0))


## The four styles. One of the worm's hurtboxes was hit: the blow's damage times what the STYLE of the blow is worth (WormMoves.mult, F2 rows):
##   an EYE hit (the jaw is open and the blow lands within EYE_R of the eye): bow / magic x EYE (ranged), melee x less
##   a lit (ripe) segment: a pogo (down-attack in the air) x POGO and the crystal cracks; any other blow is hard (x GUARD)
##   a dagger BLINK cutting through x BLINK, per segment cut
##   plain hits x PLAIN (the head x HEAD, phase 2 bodies x P2 BODY)
##   hanging from a ring (riding its back): everything x RIDE on top
## The plea, the phase change and the intro clink everywhere.
func _on_seg_hit(info: HitInfo, i: int) -> bool:
	if state in [&"intro", &"kill", &"spare", &"done"]:
		return false
	if state in [&"plea", &"plea_in", &"phase"]:
		_clink(info)
		return true
	var ranged: bool = is_ranged(info)
	var tag: StringName = &"plain"
	var mult: float = WormMoves.mult(&"plain")
	if i == 0 and mouth_open and info.contact.distance_to(eye_pos()) <= EYE_R:
		tag = &"eye"
		mult = WormMoves.mult(&"eye_ranged") if ranged else WormMoves.mult(&"eye_melee")
	elif lit[i] or _frame_n - _pad_f[i] <= 4:
		if info.data != null and info.data.pogo:
			tag = &"pogo"
			mult = WormMoves.mult(&"pogo")
		else:
			tag = &"guard"
			mult = WormMoves.mult(&"lit_guard")
	elif info.data != null and info.data.blink_px > 0.0:
		tag = &"blink"
		mult = WormMoves.mult(&"blink")
	else:
		# one swing reaches several packed segments: a plain blow counts ONCE per swing (PLAIN_GATE_F frames), whichever segment it met first
		# (the styles are exempt: a blink is MEANT to cut a whole row, a pogo and an eye hit are single)
		if _frame_n - _plain_hit_f < PLAIN_GATE_F:
			return false
		_plain_hit_f = _frame_n
		if i == 0:
			mult *= WormMoves.mult(&"head")
		if phase >= 2:
			mult *= WormMoves.mult(&"p2_body")
	if riding:
		mult *= WormMoves.mult(&"ride")
		style_hits[&"ride"] = int(style_hits.get(&"ride", 0)) + 1
	if mult <= 0.0:
		_clink(info)
		return true
	var dmg: float = float(info.damage) * mult
	if poise != null and poise.is_broken():
		dmg *= poise.damage_mult  # Run 11: x1.3 while it hangs stunned
	var dealt: int = health.take(maxi(1, ceili(dmg)))
	last_hit_style = tag
	if dealt > 0:
		hits_taken += 1
		flash_f = 3
		flash_i = i
		style_hits[tag] = int(style_hits.get(tag, 0)) + 1
		style_damage[tag] = int(style_damage.get(tag, 0)) + dealt
		var style: bool = tag in [&"eye", &"pogo", &"blink"] or riding
		var col: Color = Color("ffc934") if style else Color("fff08a")
		if HitFeedback.on():  # Run 11 lane C: weight freeze, its hurt layer, the number off the hero (the segment's own tint flash stays)
			HitFeedback.apply(get_tree(), self, info, {&"dealt": dealt, &"color": col, &"at": info.contact + Vector2(0.0, -HitFeedback.NUMBER_UP_PX) if info.contact != Vector2.ZERO else pts[i] + Vector2(0.0, -26.0)})
		else:
			DamageNumber.spawn(get_tree(), pts[i] + Vector2(0.0, -26.0), dealt, col)
		if tag == &"pogo":
			_crack(i)
		elif tag == &"eye":
			hurt_f = 14
			SoundCues.play(get_tree(), &"boss_stagger_sting")
		elif tag == &"guard":
			SoundCues.play(get_tree(), &"worm_segment_break")
		if Poise.boss_on() and poise != null and state == &"attack" and poise.hit(info):
			_poise_break()
	_check_thresholds()
	return dealt > 0


## A pogo bounced off a pad: the crystal cracks even if the blow's own hit did not reach the segment this frame.
func on_pad_pogo(i: int) -> void:
	_pad_f[i] = _frame_n
	if lit[i]:
		_crack(i)


## The ripe crystal breaks: the segment goes dark for CRACKED TIME, sparks fly, the screen shakes a little.
func _crack(i: int) -> void:
	if not lit[i]:
		return
	lit[i] = false
	dark_f[i] = int(F2Tunables.get_f(&"worm_crack_f", float(WormMoves.data().get("crack_f", 180))))
	crest_breaks += 1
	FxSpawner.spawn_in(get_tree(), &"hit_spark", pts[i], 1, 0.0)
	FxSpawner.spawn_in(get_tree(), &"dust_land", pts[i], 1, 0.0)
	SoundCues.play(get_tree(), &"worm_segment_break")
	Events.camera_shake.emit(2, 8)


# ------------------------------------------------------------------ Run 11 lane C: impact hooks (HitFeedback)
func feedback_weight() -> StringName:
	return &"boss"


## The whole body flashes (the outline-keeping shader on the one drawing node), and the hit segment keeps its own tint a tick longer.
func feedback_flash(tail: int, gold: bool) -> void:
	flash_f = maxi(flash_f, tail + 1)
	HitReaction.of(self).flash(visual, tail, gold)


func feedback_jitter_target() -> Node2D:
	return visual


func feedback_hurt_sound() -> StringName:
	return &"boss_hurt_worm"


## The poise broke (Poise froze it, flashed the hit segment, shook the screen and played the sting): the move stops, the body hangs where it
## is with the jaw open (the eye is the target) and nothing it touches hurts, for the punish window; then it sinks back to lurk.
func _poise_break() -> void:
	poise_breaks += 1
	runner.exit()
	hitbox.deactivate()
	contact_all = false
	set_state(&"stun")
	stun_left = poise.stagger_frames
	mouth_open = true
	hurt_f = 14  # the hurt pose first, then the jaw hangs open (the eye is the target)
	SoundCues.play(get_tree(), &"worm_roar")


func _tick_stun() -> void:
	stun_left -= 1
	mouth_open = true
	if stun_left <= 0:
		_enter_idle(30)


func _clink(info: HitInfo) -> void:
	clinks += 1
	FxSpawner.spawn_in(get_tree(), &"hit_spark", info.contact, 1 if info.knockback.x >= 0.0 else -1, 0.0)
	MoveRunner.play_sfx(get_tree(), &"sfx_block_chip_01")


func _check_thresholds() -> void:
	if state in [&"plea", &"plea_in", &"kill", &"spare", &"done"]:
		return
	if health.hp <= plea_hp:
		_begin_plea()
	elif phase == 1 and not pending_phase2 and health.hp <= phase2_hp:
		pending_phase2 = true
		HitFeedback.phase_beat(self)  # Run 11 lane C: the blow that crossed the share lands hard


# ------------------------------------------------------------------ phase 2
## Run 13 C: the boss intro. It waits under the far side of the arena, breaks out as the camera arrives, rears and roars on the smash (the timing of data/beats/worm_intro.json), and dives.
## A skip puts it straight back under the floor.
func _begin_intro_show() -> void:
	_intro_show = true
	_ex = bounds.y - 60.0
	_start_pt = Vector2(_ex, floor_y + DEEP)
	_set_head(_start_pt)


func _tick_intro_show() -> void:
	if not Beats.scene_playing():
		_intro_show = false
		mouth_open = false
		_set_head(Vector2(_ex, floor_y + DEEP))
		return
	var t: int = state_f
	if t == INTRO_OUT_F:
		_break_out(_ex)
	if t == INTRO_ROAR_F:
		roar_f = 44
		SoundCues.play(get_tree(), &"worm_roar")
	mouth_open = t >= INTRO_ROAR_F and t < INTRO_ROAR_F + 44
	_set_head(_rear_head(t, INTRO_OUT_F, 24, INTRO_ROAR_F + 50, 20, _ex, F2Tunables.get_f(&"worm_rear_h", 140.0) + 24.0))


## Run 13 C: the worm plays its own phase beat, once its head is out of the floor.
func beat_owns_phase() -> bool:
	return true


## Run 13 C: where a beat looks at the worm: its head.
func beat_focus() -> Vector2:
	return pts[0] if not pts.is_empty() else global_position


func _begin_phase2() -> void:
	pending_phase2 = false
	phase = 2
	runner.exit()
	for i: int in lit.size():
		lit[i] = false
		dark_f[i] = 0
	set_state(&"phase")
	_start_pt = pts[0]
	_ex = clampf((bounds.x + bounds.y) * 0.5, bounds.x, bounds.y)
	if Beats.refusal(&"boss_phase") in ["", "hostile"]:  # Run 13 C: the phase change clears the board, so its scene never hides a live hit (rule 8)
		WormHazards.clear(get_tree())
	Events.boss_phase.emit(self, 2)


## The break-out beat (110 frames, nothing can hurt it and it hurts nothing): the floor shudders, the head breaks out at the middle of the
## arena, rears up past its usual height and roars, then dives. From here only the head can be hurt.
func _tick_phase() -> void:
	var t: int = state_f
	if t == 1:
		_mark(_ex)
	if t == 36:
		_break_out(_ex)
		FxSpawner.spawn_in(get_tree(), &"world_worm_spike", Vector2(_ex, floor_y), 1, 0.0)
		Events.camera_shake.emit(4, 22)
	mouth_open = t >= 50 and t < 90
	if t == 48:
		Beats.play_soon(&"boss_phase", {"boss": self})  # Run 13 C: the phase beat waits for the head to break out (beat_owns_phase)
	if t == 50:
		roar_f = 44
		SoundCues.play(get_tree(), &"worm_roar")
	_set_head(_rear_head(t, 36, 24, 90, 20, _ex, F2Tunables.get_f(&"worm_rear_h", 140.0) + 24.0))
	if t >= 110:
		phase_changed.emit(2)
		_enter_idle(36)


# ------------------------------------------------------------------ the plea
func _begin_plea() -> void:
	if state in [&"plea", &"plea_in", &"kill", &"spare", &"done"]:
		return
	HitFeedback.phase_beat(self)  # Run 11 lane C: the blow that brings it to its knees lands hard
	runner.exit()
	WormHazards.clear(get_tree())
	hitbox.deactivate()
	mouth_open = false
	contact_all = false
	pending_phase2 = false
	for i: int in lit.size():
		lit[i] = false
	set_state(&"plea_in")
	_start_pt = pts[0]
	hold_f = 0
	swats_done = 0
	GameState.music_cue.emit(&"drop")
	plea_started.emit()


func rest_point() -> Vector2:
	if plea_rest != Vector2.ZERO:
		return plea_rest
	return Vector2(bounds.y - 60.0, floor_y - 14.0)


## The head slides up onto the ledge while the segments dim one by one (the tail first), then it rests its chin.
func _tick_plea_in() -> void:
	var t: int = state_f
	var k: float = _ease(float(t) / 110.0)
	var rest: Vector2 = rest_point()
	var p: Vector2 = _start_pt.lerp(rest, k)
	p.y -= sin(k * PI) * 28.0
	_set_head(p)
	var n: int = pts.size()
	for i: int in n:
		if t >= 10 + (n - 1 - i) * maxi(1, 96 / maxi(1, n - 1)):
			dark_f[i] = BIG
	if t >= 110:
		set_state(&"plea")
		swat_wait = 60
		hold_f = 0


func _tick_plea() -> void:
	if hero == null:
		return
	var rest: Vector2 = rest_point()
	var off: float = 0.0
	if runner.running:
		runner.tick()
		off = _nudge_offset(runner.frame, runner.data)
	else:
		_face_hero()
	_set_head(rest + Vector2(float(facing) * off, 0.0))
	var near: bool = absf(hero.global_position.x - pts[0].x) <= float((WormMoves.data().get("plea", {}) as Dictionary).get("hold_range_px", 110)) and absf(hero.global_position.y - pts[0].y) <= 90.0
	var held: bool = hero.input.held(&"attack_a")
	hold_f = hold_f + 1 if (near and held and hero.input.enabled) else 0
	if hold_f >= maxi(1, roundi(F2Tunables.get_f(&"worm_hold_kill_s", 0.5) * 60.0)):
		_begin_kill()
		return
	if runner.running:
		return
	var need: int = int(F2Tunables.get_f(&"worm_swats", 3.0))
	if swats_done >= need:
		if swat_wait > -30:
			swat_wait -= 1
		else:
			_begin_spare()
		return
	swat_wait -= 1
	if swat_wait <= 0:
		_face_hero()
		runner.start(WormMoves.build(&"nudge"), facing)


## The chin's offset toward the hero during a nudge: a small pull back, the shove, the return.
func _nudge_offset(f: int, d: AttackData) -> float:
	var lunge: float = float(WormMoves.attack_json(&"nudge").get("lunge_px", 22))
	if f < d.startup_f:
		return -6.0 * _ease(float(f) / float(maxi(1, d.startup_f)))
	if f < d.startup_f + d.active_f:
		return lerpf(-6.0, lunge, _ease(float(f - d.startup_f) / float(maxi(1, d.active_f))))
	return lerpf(lunge, 0.0, _ease(float(f - d.startup_f - d.active_f) / float(maxi(1, d.recovery_f))))


func _begin_kill() -> void:
	set_state(&"kill")
	Beats.play(&"boss_final_blow", {"boss": self})  # Run 13 C
	result = &"killed"
	runner.exit()
	hitbox.deactivate()
	hold_f = 0
	GameState.music_cue.emit(&"killed")


func _tick_kill() -> void:
	var t: int = state_f
	if t == 10:
		_launch_bursts()
		Events.camera_shake.emit(4, 24)
	if t == 24:
		GameState.record_worm(&"killed")
		fight_over.emit(&"killed")
		Events.boss_defeated.emit(self, &"killed")
	if t >= 40:
		_sink = true
	_sink_step()
	if t >= 140:
		_sunk = true
		set_state(&"done")


func _begin_spare() -> void:
	set_state(&"spare")
	result = &"spared"
	GameState.record_worm(&"spared")
	GameState.music_cue.emit(&"spared")


func _tick_spare() -> void:
	if state_f >= 30:
		_sink = true
	_sink_step()
	if state_f >= 90:
		fight_over.emit(&"spared")
		Events.boss_defeated.emit(self, &"spared")
	if state_f >= 150:
		_sunk = true
		set_state(&"done")


## The worm goes back down: the head drops into the floor and the body is pulled after it.
func _sink_step() -> void:
	if not _sink:
		return
	var p: Vector2 = pts[0]
	p.y = minf(p.y + 1.1, floor_y + DEEP * 2.4)
	_set_head(p)


## A finished fight on re-entering the arena: nothing left but the hole in the floor.
func set_done(res: StringName) -> void:
	result = res
	runner.exit()
	set_state(&"done")
	_sunk = true
	for i: int in pts.size():
		pts[i] = Vector2(rest_point().x + float(i) * 3.0, floor_y + DEEP * 3.0)
		dark_f[i] = BIG
	_head_prev = pts[0]
	_update_body()


## The gold that flies into the hero: a mote leaves each segment above ground (the first 8 of them) and arrives at his chest.
func _launch_bursts() -> void:
	var c: int = 0
	for i: int in pts.size():
		if hidden(i) or c >= 8:
			continue
		var s: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), &"world_golem_motes_v3", pts[i], 1, 0.0)
		if s == null:
			continue
		s.stop()
		_bursts.append({"node": s, "from": s.global_position, "t": -c * 3, "spin": float(c)})
		c += 1


func _update_bursts() -> void:
	if _bursts.is_empty():
		return
	var keep: Array[Dictionary] = []
	for b: Dictionary in _bursts:
		var s: AnimatedSprite2D = b["node"] as AnimatedSprite2D
		if not is_instance_valid(s):
			continue
		b["t"] = int(b["t"]) + 1
		var t: int = int(b["t"])
		if t >= 0:
			var k: float = clampf(float(t) / 26.0, 0.0, 1.0)
			var to: Vector2 = (hero.global_position + Vector2(0.0, -28.0)) if hero != null else pts[0]
			var from: Vector2 = b["from"]
			var arc: float = sin(k * PI) * (30.0 + float(b["spin"]) * 6.0)
			s.global_position = (from.lerp(to, k * k) + Vector2(0.0, -arc)).round()
			s.frame = t % maxi(1, s.sprite_frames.get_frame_count(s.animation))
			if t >= 26:
				FxSpawner.spawn_in(get_tree(), &"world_golem_absorb_v3", to.round(), 1, 0.0)
				s.queue_free()
				continue
		keep.append(b)
	_bursts = keep


func _clear_bursts() -> void:
	for b: Dictionary in _bursts:
		if is_instance_valid(b["node"]):
			(b["node"] as Node).queue_free()
	_bursts.clear()


func log_state() -> Dictionary:
	var d: Dictionary = super.log_state()
	d["hp"] = health.hp
	d["phase"] = phase
	d["atk"] = String(attack_id)
	d["hold"] = hold_f
	d["swats"] = swats_done
	d["above"] = above_count()
	d["lit"] = lit_indices().size()
	d["ride"] = riding
	return d
