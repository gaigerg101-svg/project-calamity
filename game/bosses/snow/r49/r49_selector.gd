class_name R49Selector
extends R46Selector
## Run 49 lane F: what Rimefang does next IN THE DEN (replaces R46Selector there and only there; the shaft keeps R46Selector). Same interface (`pick(ctx)`,
## `can_link`, `row`, `rng`, `picks`, `last_id`), a different brain:
##   * a behaviour tree (R49Bt*: selector, sequence, inverter, time limiter, waiter, ported from wheafun/bread-adventure, Apache-2.0) decides WHICH KIND of pick this is:
##     anti-hug back leap, the next link of a chain, a forced anti-kite / anti-camp pick, a fresh opener, else a closer (a RANDOM selector: any of the three closers);
##   * a utility score (R49Utility, from boscocp/game-ai-kit, Apache-2.0) ranks the moves inside that pool: a veto for a move on cooldown, the one just used, a third
##     of the same tag, a tell under the floor, the wrong terrain; graded answers for how far he must run to get into its band (RESEARCH.md s.2: the brain DECIDES,
##     then POSITION repositions: a far move is not vetoed, it is cheaper the fewer ticks of running it needs), for the time since it was used, and for catching the
##     hero with his back turned (ambush moves); the draw over the scores is seeded;
##   * a Waiter gives a short grace after the back leap (the hop lands, the claws do not start in the same breath); a TimeLimiter bounds the tree to
##     `think_budget_f` ticks so a grace can never stall PLAN for good.
## The tree answers RUNNING while the Waiter runs: `pick` then returns WAIT (the boss uses nothing up and asks again next tick: RimefangR46.decide, an # R49 hunk).
## Tells and gaps keep Run 46's numbers (GG 25 Nov: "fast" is how HE moves); this changes who is picked and how it is placed, never a tell.

const WAIT: StringName = &"__wait"

var cfg: Dictionary = {}
var refused: Array[StringName] = []  ## attacks whose tell is under the floor: never picked
var scores_last: Dictionary = {}  ## id -> score of the last scored pool (tests, the probe)
var grace_on: bool = false
var tree_log: Array[String] = []  ## the branch each pick took (newest last, 64 at most)
var last_use: Dictionary = {}  ## id -> tick

var _actions: Array[R49Utility.Action] = []
var _ids: Array[StringName] = []
var _top: R49BtDeco.TimeLimiter = null
var _c: Dictionary = {}
var _out: StringName = &""
var _grace: R49BtDeco.Waiter = null
var _pos_max: float = 60.0


func _init(move_table: Dictionary, seed_v: int = 49, config: Dictionary = {}) -> void:
	super(move_table, seed_v)
	cfg = config
	_pos_max = maxf(1.0, float(cfg.get("position_max_f", 60)))
	refused = R49Utility.refused_moves(moves, cfg.get("floors", {"tell_first": 30, "tell_learned": 14}) as Dictionary)
	for k: Variant in moves.keys():
		var id: StringName = StringName(String(k))
		if not bool(row(id).get("attack", true)):
			continue
		var a: R49Utility.Action = R49Utility.Action.new()
		a.name = String(id)
		a.considerations = [R49Utility.step("ready"), R49Utility.step("fresh"), R49Utility.step("tag_ok"), R49Utility.step("tell_ok"), R49Utility.step("fits"),
			R49Utility.step("pool"), R49Utility.linear("approach_f", -1.0 / _pos_max, 1.0), R49Utility.linear("since_f", 1.0 / 900.0, 0.35),
			R49Utility.linear("back_turned", 0.4, 0.6)]
		_actions.append(a)
		_ids.append(id)
	_build_tree()


func _build_tree() -> void:
	_grace = R49BtDeco.Waiter.new(int(cfg.get("grace_f", 20)))
	_grace.on_done = func() -> void: grace_on = false
	var gate: R49BtComp.Selector = R49BtComp.Selector.new()
	gate.add(R49BtDeco.Inverter.new(R49BtDeco.Cond.new(func(_x: Dictionary) -> bool: return grace_on, "grace_armed")))
	gate.add(_grace)
	var closers: R49BtComp.Selector = R49BtComp.Selector.new(true, rng)  # is_random: any of the three closers, in a seeded random order
	for cid: StringName in [&"line_pounce", &"wall_launch", &"claw_string"]:
		closers.add(R49BtDeco.Act.new(func(_x: Dictionary) -> int: return _act_closer(cid), "closer_" + String(cid)))
	var hug: R49BtComp.Sequence = R49BtComp.Sequence.new()
	hug.add(R49BtDeco.Cond.new(func(_x: Dictionary) -> bool: return _forced() == &"hug", "hug"))
	hug.add(R49BtDeco.Act.new(func(_x: Dictionary) -> int: return _act_hug(), "back_leap"))
	var link_or_end: R49BtComp.Selector = R49BtComp.Selector.new()
	link_or_end.add(R49BtDeco.Act.new(func(_x: Dictionary) -> int: return _act_pool("link"), "link"))
	link_or_end.add(R49BtDeco.Act.new(func(_x: Dictionary) -> int: return _act_end_chain(), "chain_ends"))
	var chain: R49BtComp.Sequence = R49BtComp.Sequence.new()
	chain.add(R49BtDeco.Cond.new(func(_x: Dictionary) -> bool: return _prev() != &"", "in_chain"))
	chain.add(link_or_end)
	var forced_pick: R49BtComp.Selector = R49BtComp.Selector.new()
	forced_pick.add(R49BtDeco.Act.new(func(_x: Dictionary) -> int: return _act_pool("tag"), "forced_tag"))
	forced_pick.add(closers)
	var forced: R49BtComp.Sequence = R49BtComp.Sequence.new()
	forced.add(R49BtDeco.Cond.new(func(_x: Dictionary) -> bool: return _forced() == &"kite" or _forced() == &"camp", "forced"))
	forced.add(forced_pick)
	var opener: R49BtComp.Sequence = R49BtComp.Sequence.new()
	opener.add(R49BtDeco.Inverter.new(R49BtDeco.Cond.new(func(_x: Dictionary) -> bool: return _forced() != &"", "has_force")))
	opener.add(R49BtDeco.Act.new(func(_x: Dictionary) -> int: return _act_pool("open"), "opener"))
	var decide: R49BtComp.Selector = R49BtComp.Selector.new()
	decide.add(hug)
	decide.add(chain)
	decide.add(forced)
	decide.add(opener)
	decide.add(R49BtDeco.Act.new(func(_x: Dictionary) -> int: return _act_closer_last(), "fallback"))
	var seq: R49BtComp.Sequence = R49BtComp.Sequence.new()
	seq.add(gate)
	seq.add(decide)
	_top = R49BtDeco.TimeLimiter.new(int(cfg.get("think_budget_f", 90)), seq)
	_top.label = "den_brain"


func _forced() -> StringName:
	return _c.get("forced", &"") as StringName


func _prev() -> StringName:
	return _c.get("chain_prev", &"") as StringName


## ctx keys (the boss's ctx_now, plus the den's extras): phase, now, dx, dy, forced, chain_prev, has_walls, span, high_anchor, high_dy,
## run_px_f (his run speed), hero_faces (+1 / -1: which way the hero looks relative to him; +1 = at him), off_foot (bool: the hero is not on his footing)
func pick(ctx: Dictionary) -> StringName:
	_c = ctx
	_out = &""
	var st: int = _top.run({"now": int(ctx.get("now", 0))})
	if st == R49Bt.Status.RUNNING:
		return WAIT
	if st == R49Bt.Status.FAILURE:
		_top.reset({"now": int(ctx.get("now", 0))})  # the tree ran out of time: a closer, never a stall
		_log("budget")
		_act_closer_last()
	return _out


func can_link(prev: StringName, ctx: Dictionary) -> bool:
	var saved: Dictionary = _c
	_c = ctx
	var sc: Dictionary = _scores("link", prev, &"")
	_c = saved
	for k: Variant in sc.keys():
		if StringName(String(k)) != prev and float(sc[k]) > 0.0:
			return true
	return false


# ------------------------------------------------------------------ the tree's actions
func _act_hug() -> int:
	_log("hug")
	_out = _take(&"back_leap", "hug", _c)
	grace_on = true  # the hop lands before the claws: the Waiter holds the next pick for grace_f ticks
	last_use[_out] = int(_c.get("now", 0))
	return R49Bt.Status.SUCCESS


func _act_end_chain() -> int:
	_log("chain_ends")
	_out = &""
	return R49Bt.Status.SUCCESS


func _act_pool(mode: String) -> int:
	var want: StringName = &""
	if mode == "tag":
		want = &"closer" if _forced() == &"kite" else &"area"
	var sc: Dictionary = _scores(mode, _prev(), want)
	scores_last = sc
	var ch: R49Utility.Choice = R49Utility.Choice.new()
	for id: StringName in _ids:
		ch.scores.append(float(sc.get(id, 0.0)))
	var i: int = R49Utility.pick_weighted(ch, rng)
	if i < 0:
		return R49Bt.Status.FAILURE
	_log(mode)
	_out = _take(_ids[i], String(_forced()) if _forced() != &"" else ("link" if mode == "link" else "open"), _c)
	last_use[_out] = int(_c.get("now", 0))
	return R49Bt.Status.SUCCESS


## One named closer, if nothing vetoes it (the random selector tries the three in a seeded random order).
func _act_closer(id: StringName) -> int:
	var p: Dictionary = _percepts(id, "any", _prev(), &"")
	if float(p["ready"]) < 1.0 or float(p["fresh"]) < 1.0 or float(p["tell_ok"]) < 1.0 or float(p["fits"]) < 1.0:
		return R49Bt.Status.FAILURE
	_log("closer")
	_out = _take(id, "closer", _c)
	last_use[_out] = int(_c.get("now", 0))
	return R49Bt.Status.SUCCESS


## The last resort (R46's fallback): a pounce, or the claws when the pounce was just used.
func _act_closer_last() -> int:
	_log("fallback")
	_out = _take(&"line_pounce" if last_id != &"line_pounce" else &"claw_string", "fallback", _c)
	last_use[_out] = int(_c.get("now", 0))
	return R49Bt.Status.SUCCESS


# ------------------------------------------------------------------ the utility
## Score every attack in the pool of `mode` ("link" of prev | "open" | "tag" with `want` | "any"): id -> score (0 = vetoed).
func _scores(mode: String, prev: StringName, want: StringName) -> Dictionary:
	var ps: Array[Dictionary] = []
	for id: StringName in _ids:
		ps.append(_percepts(id, mode, prev, want))
	var ph: int = clampi(int(_c.get("phase", 1)), 1, 3)
	for i: int in _actions.size():
		var wa: Array = row(_ids[i]).get("weight", [1, 1, 1]) as Array
		_actions[i].weight = float(wa[mini(ph - 1, wa.size() - 1)])
	var ch: R49Utility.Choice = R49Utility.choose(_actions, ps)
	var out: Dictionary = {}
	for i: int in _ids.size():
		out[_ids[i]] = ch.scores[i]
	return out


func _percepts(id: StringName, mode: String, prev: StringName, want: StringName) -> Dictionary:
	var m: Dictionary = row(id)
	var now: int = int(_c.get("now", 0))
	var tags: Array = m.get("tags", []) as Array
	var p: Dictionary = {}
	p["ready"] = 1.0 if int(cooldown_until.get(id, -1)) <= now else 0.0
	p["fresh"] = 1.0 if id != last_id else 0.0
	var tag_ok: float = 1.0
	if tag_run.size() >= 2 and tags.size() > 0:
		var t0: StringName = StringName(String(tags[0]))
		if tag_run[tag_run.size() - 1] == t0 and tag_run[tag_run.size() - 2] == t0:
			tag_ok = 0.0  # never a third of one tag in a row
	p["tag_ok"] = tag_ok
	p["tell_ok"] = 0.0 if refused.has(id) else 1.0
	# terrain and height (R46Selector._weight's rules)
	var fits: float = 1.0
	var dy: float = float(_c.get("dy", 0.0))
	var hb: float = float(_c.get("high_dy", 90.0))
	match String(m.get("height", "any")):
		"ground":
			if dy > hb:
				fits = 0.0
		"high":
			if dy <= hb:
				fits = 0.0
	match String(m.get("kind", "")):
		"wall_launch":
			if not bool(_c.get("has_walls", true)):
				fits = 0.0
		"roll", "ball":
			if float(_c.get("span", 9999.0)) < float(m.get("min_span", 300)):
				fits = 0.0
		"dive":
			if not bool(_c.get("high_anchor", true)):
				fits = 0.0
	# R52 begin: lane R (Run 52, ANSWERS 3): a row the R52 data marks "r52_drop" is never picked in the den (the wall launch: no wall pair in its 160-520 px range from any
	# hero spot in the den, Run 51 Q); the flag exists only in rimefang_r52.json, so with R52 RIMEFANG OFF nothing changes
	if bool(m.get("r52_drop", false)):
		fits = 0.0
	# R52 end
	p["fits"] = fits
	# the pool
	var in_pool: bool = false
	match mode:
		"link":
			for l: Variant in (row(prev).get("links", []) as Array):
				if StringName(String(l)) == id:
					in_pool = true
		"open":
			in_pool = bool(m.get("opener", false))
		"tag":
			in_pool = want != &"" and tags.has(String(want))
		_:
			in_pool = true
	p["pool"] = 1.0 if in_pool else 0.0
	# how many ticks of running it takes to get into the move's band (a forced pick ignores the band: its move closes the distance itself)
	var approach: float = 0.0
	if want == &"":
		var reach: Array = m.get("reach", [0, 9999]) as Array
		var dx: float = float(_c.get("dx", 0.0))
		var gap: float = 0.0
		if dx < float(reach[0]):
			gap = float(reach[0]) - dx
		elif dx > float(reach[1]):
			gap = dx - float(reach[1])
		var kind: String = String(m.get("kind", ""))
		# R50 begin: lane N (Run 50): the new melee kinds are graded by distance like the claws (R50Moves.graded: false unless F2 R50 NEW ATTACKS is ON)
		if kind in ["claws", "pounce", "slam", "roll", "ball"] or R50Moves.graded(kind):
		# R50 end
			approach = gap / maxf(0.5, float(_c.get("run_px_f", 6.5)))
			if bool(_c.get("off_foot", false)) and kind == "claws":
				approach += 22.0  # a bound to his footing first
	p["approach_f"] = approach
	# R51 begin: lane T (F2 SNOW BOSS > R51 STRINGS): a link in a string starts where he is, at most r51_string.link_run_max_f ticks of running from its band
	# (a 40-tick run back into a pounce's band is a rest, not a string); a link that needs more is out of the pool, so the chain ends and its window opens
	if mode == "link" and RimefangR46.r51_strings_on():
		var r51_s: Dictionary = RimefangR46.r46_data().get("r51_string", {}) as Dictionary
		var r51_lm: Array = r51_s.get("link_run_max_f", []) as Array
		if not r51_lm.is_empty() and approach > float(r51_lm[clampi(int(_c.get("phase", 1)) - 1, 0, r51_lm.size() - 1)]):
			p["pool"] = 0.0
		# r51_string.link_from_phase {id: n}: that move is a string's FIRST move only before phase n (a link from phase n on); after a move that is no
		# attack (the anti-hug's back leap -> the claws) it links as before
		var r51_lf: Dictionary = r51_s.get("link_from_phase", {}) as Dictionary
		if r51_lf.has(String(id)) and int(_c.get("phase", 1)) < int(r51_lf[String(id)]) and bool(row(prev).get("attack", true)):
			p["pool"] = 0.0
	# R51 end
	p["since_f"] = minf(3000.0, float(now - int(last_use.get(id, -3000))))
	var ambush: bool = tags.has("ambush")
	p["back_turned"] = (1.0 if int(_c.get("hero_faces", 1)) < 0 else 0.0) if ambush else 1.0
	return p


func _log(branch: String) -> void:
	tree_log.append(branch)
	if tree_log.size() > 64:
		tree_log.pop_front()
# R54 begin


## Run 54 lane B (S9): the tree's leaves hold lambdas that capture this selector (a cycle no refcount can free): drop the tree and its parts.
func r54_unlink() -> void:
	_top = null
	_grace = null
	_actions.clear()

# R54 end
