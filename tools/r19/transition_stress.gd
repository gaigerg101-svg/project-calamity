extends Node
## Run 19 lane A: the transition stress test (brief section 1: "30 runs per transition. Each kills Desire at a random moment").
## Headless and fast-forward (--fixed-fps 60 runs as fast as the machine goes). For each run: the finale room at the phase's checkpoint, the
## screen bot fighting (so he dodges, parries and takes hits for real), then at a random moment of a chosen kind Desire's health goes to 0:
##   mid_attack     a form move is running          mid_blink   the tall form's blink / the monster's leap / the sky's plunge
##   mid_air        he is off the floor              shots       shots of Desire's in flight
##   dodging        he is dashing                    parrying    he is in his parry
##   hurt           he is in his hit stagger         hero_dies   he takes a lethal hit on the same tick (both orders)
## It fails a run on: phase end -> cutscene start over 36 ticks (0.6 s) (the Cloister: its finisher prompt; then the finisher's own cutscene
## at once on a press, at EDGE FINISHER AUTO without one), a shot / hazard / hitbox still live, a death beat pending, the wrong form after
## the cutscene, or no next stage within 20 s (stuck).
##
##   python tools/godot_slot.py --timeout 300 -- --headless --fixed-fps 60 --path . res://tools/r19/transition_stress.tscn -- --transition=hall --runs=30
##   python tools/r19/transition_stress.py            (all three; writes proofs/r19/stress/<transition>.json)
## Prints `STRESS_RESULT {json}` per transition.

const KINDS: Array[StringName] = [&"mid_attack", &"mid_blink", &"mid_air", &"shots", &"dodging", &"parrying", &"hurt", &"hero_dies"]
const MAX_LEAD_F: int = 36
const STUCK_F: int = 20 * 60

var transition: StringName = &"hall"
var runs: int = 30
var seed0: int = 1
var out_dir: String = "res://proofs/r19/stress"
var room: FinaleRoom = null
var bot: HumanBot = null
var results: Array[Dictionary] = []
var _busy: bool = false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--transition="):
			transition = StringName(a.trim_prefix("--transition="))
		elif a.begins_with("--runs="):
			runs = int(a.trim_prefix("--runs="))
		elif a.begins_with("--seed="):
			seed0 = int(a.trim_prefix("--seed="))
		elif a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	HeroHud.card_seen = true
	_go.call_deferred()


func _wait(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _go() -> void:
	var t0: int = Time.get_ticks_msec()
	for i: int in runs:
		var r: Dictionary = await _one(i)
		results.append(r)
		print("STRESS_RUN %s" % JSON.stringify(r))
	var fails: int = 0
	var leads: Array[int] = []
	for r: Dictionary in results:
		if not bool(r.get("ok", false)):
			fails += 1
		if int(r.get("lead_f", -1)) >= 0:
			leads.append(int(r["lead_f"]))
	leads.sort()
	var summary: Dictionary = {"transition": String(transition), "runs": results.size(), "fails": fails, "lead_f_max": leads[-1] if not leads.is_empty() else -1,
		"lead_f_median": leads[leads.size() / 2] if not leads.is_empty() else -1, "wall_s": snappedf(float(Time.get_ticks_msec() - t0) / 1000.0, 0.1), "results": results}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var f: FileAccess = FileAccess.open(out_dir.path_join("%s.json" % String(transition)), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(summary, "  "))
		f.close()
	summary.erase("results")
	print("STRESS_RESULT %s" % JSON.stringify(summary))
	get_tree().quit(0 if fails == 0 else 1)


func _checkpoint() -> int:
	return 2 if transition == &"cloister" else (3 if transition == &"fall" else 1)


func _form_state() -> StringName:
	return &"crawl" if transition == &"cloister" else (&"sky" if transition == &"fall" else &"tall")


func _clean() -> void:
	if is_instance_valid(bot):
		bot.release_all()
		bot.queue_free()
	bot = null
	for a: StringName in [&"move_left", &"move_right", &"attack_a", &"parry", &"jump", &"dash", &"grapple", &"move_up", &"move_down"]:
		if InputMap.has_action(a):
			Input.action_release(a)
	if is_instance_valid(room):
		remove_child(room)
		room.queue_free()
	room = null
	DesireShot.clear_all(get_tree())
	Projectile.clear_pool()


func _one(i: int) -> Dictionary:
	_clean()
	await _wait(2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed0 * 1000 + i * 17 + (0 if transition == &"hall" else (300 if transition == &"cloister" else 600))
	var kind: StringName = KINDS[i % KINDS.size()]
	var press: bool = i % 2 == 0  # the Cloister: half the runs strike at the prompt, half let it play itself
	GameState.reset()
	FinaleRoom.start_checkpoint = _checkpoint()
	FinaleRoom.skip_beats = true
	room = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate() as FinaleRoom
	add_child(room)
	room.desire.rng.seed = rng.randi()
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 10.0)  # GG (Run 19, live): every test and capture at DAMAGE x10
	room.hero.max_hp = 99
	room.hero.hp = 99
	if F2Tunables.has(&"finale_retry_f"):
		F2Tunables.set_value(&"finale_retry_f", 240.0)
	bot = ScreenBot.new()
	bot.name = "StressBot"
	add_child(bot)
	bot.target_stage = &"chamber" if transition == &"hall" else (&"ledge" if transition == &"cloister" else &"fall")
	bot.setup(room.hero, room.desire, room, [&"parry", &"mobile", &"ranged"][i % 3], rng.randi_range(1, 999), false)
	var d: DesireFinale = room.desire
	var h: Hero = room.hero
	if transition == &"cloister":
		h.global_position = Vector2(1900.0, float(FinaleRoom.LEDGE_Y) - 1.0)
	var r: Dictionary = {"run": i, "kind": String(kind), "ok": false, "lead_f": -1, "why": ""}
	# the fight runs (at least 2 s, so it is in its form), then waits for the moment (up to 12 s; else it kills at the deadline)
	var min_f: int = rng.randi_range(120, 480)
	var share: float = rng.randf_range(0.04, 0.9)  # its health is held at this share or above until the kill (late moves too)
	var met: bool = false
	var forced: bool = false
	var f: int = 0
	while f < min_f + 720:
		await _wait(1)
		f += 1
		if d.phase_over_on:
			kind = &"natural"  # its own blows (DAMAGE x10) ended it first: a real transition, measured the same way
			r["kind"] = "natural"
			met = true
			break
		h.hp = maxi(h.hp, 40) if kind != &"hero_dies" else maxi(h.hp, 2)
		if d.state == _form_state() and d.health.hp > 0:
			d.health.hp = maxi(d.health.hp, roundi(float(d.health.max_hp) * share))  # DAMAGE x10 would end it on its own before the moment
		if f < min_f or d.state != _form_state():
			continue
		if not forced:
			forced = true
			_force(kind, d, h)  # the critic (B1): the named moments were met 0/4 (mid-blink) and 4/12 (parrying): make them happen
		if _moment(kind, d, h):
			met = true
			break
	r["met"] = met
	r["state_at_kill"] = String(d.state)
	r["move_at_kill"] = String(d.move_id)
	r["hero_state"] = String(h.state)
	r["shots_at_kill"] = DesireShot.alive(get_tree())
	if d.state != _form_state() and not d.phase_over_on:
		r["why"] = "never reached its form (state %s, room %s)" % [d.state, room.stage]
		_clean()
		return r
	# the kill (a real melee hit when its body can take one; else its health goes to 0 the way a reflect or a hazard would take it)
	var natural: bool = kind == &"natural"
	var hero_first: bool = rng.randf() < 0.5
	if kind == &"hero_dies" and hero_first:
		_kill_hero(h)
	if not natural:
		d.health.hp = mini(d.health.hp, 1)
	if d.hurtbox.enabled and not natural:
		var info: HitInfo = HitInfo.new()
		info.attacker = h
		info.damage = 9
		info.team = &"hero"
		info.source_pos = h.global_position
		info.contact = d.global_position + Vector2(0.0, -40.0)
		d._on_hit(info)
	if d.health.hp > 0:
		d.health.hp = 0
	if kind == &"hero_dies" and not hero_first:
		_kill_hero(h)
	var dead_tick: int = d.phase_over_tick
	if not press or transition != &"cloister":
		bot.release_all()
		bot.set_physics_process(false)
	# wait for the cutscene (the Cloister: the prompt, then the strike or the auto)
	var lead: int = -1
	var prompt_f: int = -1
	var press_at: int = rng.randi_range(26, 70)
	for k: int in 400:
		await _wait(1)
		if d.phase_over_tick < 0:
			continue
		var since: int = Engine.get_physics_frames() - d.phase_over_tick
		if transition == &"cloister" and prompt_f < 0 and room.stage == &"finisher":
			prompt_f = since
		if transition == &"cloister" and press:
			if since == press_at:
				Input.action_press(&"attack_a")
			elif since == press_at + 4:
				Input.action_release(&"attack_a")
		if not room.transition_log.is_empty():
			lead = int((room.transition_log[-1] as Dictionary)["lead_f"])
			break
		if room._dead_f >= 0:
			r["why"] = "a death beat is pending in the transition"
	r["dead_tick"] = dead_tick
	r["prompt_f"] = prompt_f
	r["lead_f"] = lead
	r["pressed"] = press if transition == &"cloister" else false
	if lead < 0:
		r["why"] = "no cutscene within 400 ticks (room %s, Desire %s)" % [room.stage, d.state]
		_clean()
		return r
	# the cutscene's latency rule
	var limit: int = MAX_LEAD_F
	if transition == &"cloister":
		if prompt_f < 0 or prompt_f > MAX_LEAD_F:
			r["why"] = "the finisher prompt came %d ticks after the blow" % prompt_f
			_clean()
			return r
		limit = (press_at + 8) if press else int(F2Tunables.get_f(&"r19_edge_auto_f", 120.0)) + 2
	if lead > limit:
		r["why"] = "the cutscene started %d ticks after the blow (limit %d)" % [lead, limit]
		_clean()
		return r
	# everything was cleared
	var live: int = DesireShot.alive(get_tree()) + get_tree().get_nodes_in_group(DesireHazards.GROUP).size()
	if live > 0 or d.hitbox.active:
		r["why"] = "%d shots / hazards (or its hitbox) still live at the cutscene" % live
		_clean()
		return r
	if room._dead_f >= 0 or h.hp <= 0:
		r["why"] = "he died in the transition"
		_clean()
		return r
	# the next stage, in the right form, never stuck
	var next_ok: bool = false
	for k: int in STUCK_F:
		await _wait(1)
		if transition == &"hall":
			if room.stage == &"walk" and k > 2:
				h.global_position = Vector2(float(FinaleRoom.LEDGE_X0 + 20), float(FinaleRoom.LEDGE_Y) - 1.0)
			if room.stage == &"ledge" and d.state == &"crawl":
				next_ok = not String(d.visual.anim).begins_with("p1_")
				if not next_ok:
					r["why"] = "the tall form's drawing (%s) in the Cloister" % d.visual.anim
				break
		elif transition == &"cloister":
			if room.stage == &"fall" and d.state == &"sky":
				next_ok = not String(d.visual.anim).begins_with("p1_")
				if not next_ok:
					r["why"] = "the tall form's drawing (%s) in the Fall" % d.visual.anim
				break
		else:
			if room.stage == &"choose":
				next_ok = true
				break
		if room._dead_f >= 0:
			r["why"] = "a death beat is pending after the cutscene"
			break
	if not next_ok and String(r["why"]) == "":
		r["why"] = "stuck: room %s, Desire %s after %d s" % [room.stage, d.state, STUCK_F / 60]
	r["ok"] = next_ok
	_clean()
	return r


## The hero takes a lethal hit now, whatever his i-frames (the "same tick the hero dies" case).
func _kill_hero(h: Hero) -> void:
	h.invulnerable = false
	h.extra_iframes = false
	h.dash_iframes = false
	if h.state == &"hurt":
		h.set_state(&"idle")
	h.take_hit(h.hp + 5, h.global_position + Vector2(10.0, 0.0))


## Starts the named moment on purpose (the fight may not offer it soon): a move, a blink / leap / plunge, a jump, a dash, a parry, a hit.
func _force(kind: StringName, d: DesireFinale, h: Hero) -> void:
	match kind:
		&"mid_attack", &"shots":
			if transition == &"hall" and d.tall.move == &"":
				d.tall._start([&"volley", &"burst", &"lances"][randi() % 3] if kind == &"shots" else d.tall._pick())
			elif transition == &"cloister" and d.crawl.move == &"" and d.crawl.leap.is_empty():
				d.crawl._start(&"needles" if kind == &"shots" else d.crawl._pick())
			elif transition == &"fall" and d.sky.move == &"":
				d.sky._start(&"plume" if kind == &"shots" else d.sky._pick())
		&"mid_blink":
			if transition == &"hall":
				if d.tall.move != &"":
					d.tall._end_move()  # (met 1 of 4 when it waited for a free tick)
				d.tall._begin_blink()
			elif transition == &"cloister" and d.crawl.move == &"":
				d.crawl._go_under()
			elif transition == &"fall" and d.sky.move == &"":
				d.sky._start(&"plunge")
		&"mid_air":
			Input.action_press(&"jump")
		&"dodging":
			Input.action_press(&"dash")
		&"parrying":
			Input.action_press(&"parry")
		&"hurt":
			h.invulnerable = false
			h.take_hit(1, h.global_position + Vector2(8.0, 0.0))


func _moment(kind: StringName, d: DesireFinale, h: Hero) -> bool:
	match kind:
		&"mid_attack":
			return d.move_id != &""
		&"mid_blink":
			if transition == &"hall":
				return d.tall.blink_t > 4
			if transition == &"cloister":
				return not d.crawl.leap.is_empty() or d.crawl.surface != &"deck"
			return d.sky.move == &"plunge"
		&"mid_air":
			return not h.is_on_floor()
		&"shots":
			return DesireShot.alive(get_tree()) >= 2
		&"dodging":
			return h.state == &"dash"
		&"parrying":
			return h.input.buffered(&"parry", 10) or h.input.held(&"parry")
		&"hurt":
			return h.state == &"stagger"
		&"hero_dies":
			return true
	return true
