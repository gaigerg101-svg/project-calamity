class_name R46Selector
extends RefCounted
## Run 46 lane F: what Rimefang does next (PLAN). Pure: no nodes, a context Dictionary in, a move id out (tests drive it directly).
## The rules (docs/goal46/ITER_F.md; sources: the retro-boss behaviour-tree article "conditions live in the attack", LimboAI's demon tree range bands,
## scoutski "pick from the moves not just used", the Godot docs' shuffle bag, Dark Souls 3's return-is-the-longest):
##   1. FORCED first: anti-hug -> back_leap (then a claw string), anti-kite -> a `closer`, anti-camp -> an `area` move (aimed at the camped spot by the move itself).
##   2. Inside a chain: the next link comes from the last move's `links`, filtered like any pick; a chain ends at its planned length or when no link passes.
##   3. Filter every row: an attack, weight > 0 this phase, off cooldown, not the move just used, the hero's |dx| inside its `reach`, the hero's height inside its
##      `height` band (ground: within 90 px of the footing; high: above it by more; air / any: anything), the footing it needs (walls for the wall launch,
##      a floor span for the roll), not a third same tag in a row.
##   4. Weighted pick (`rand_weighted` shape: a roll over the summed weights), the shuffle bag dims a move already drawn this bag to a quarter.
##   5. Nothing passes: the nearest `closer` (POSITION then brings him into its band).

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var moves: Dictionary = {}
var bag: Array[StringName] = []
var tag_run: Array[StringName] = []  ## the tags of the last picks (newest last)
var cooldown_until: Dictionary = {}  ## id -> tick
var last_id: StringName = &""
var picks: Array[Dictionary] = []  ## {id, why, n} per pick (tests, the probe)


func _init(move_table: Dictionary, seed_v: int = 46) -> void:
	moves = move_table
	# R51 begin: lane T (F2 SNOW BOSS > R51 STRINGS): the strings' links (rimefang_r51.json r51_links) on the rows this table HAS, with the targets it has
	moves = r51_links_over(move_table)
	# R51 end
	rng.seed = seed_v
	_refill()


# R51 begin: lane T: a copy of the table with r51_links laid on its existing rows (a link to a move the table lacks is dropped); the table itself when the row
# is OFF or nothing changes. Never a new row: a partial row under "moves" would create a move with no tell (Q's flip check, 01:02)
static func r51_links_over(t: Dictionary) -> Dictionary:
	if not RimefangR46.r51_strings_on():
		return t
	var over: Dictionary = RimefangR46.r46_data().get("r51_links", {}) as Dictionary
	var rows: Dictionary = RimefangR46.r46_data().get("r51_rows", {}) as Dictionary  ## {id: {field: value}}: laid on rows that exist, never a new row
	if over.is_empty() and rows.is_empty():
		return t
	var out: Dictionary = t.duplicate(true)
	for k: Variant in over.keys():
		if not out.has(k):
			continue
		var keep: Array = []
		for l: Variant in (over[k] as Array):
			if out.has(String(l)):
				keep.append(String(l))
		(out[k] as Dictionary)["links"] = keep
	for k2: Variant in rows.keys():
		if not out.has(k2) or not (rows[k2] is Dictionary):
			continue
		for f: Variant in (rows[k2] as Dictionary).keys():
			if not String(f).begins_with("_"):
				(out[k2] as Dictionary)[f] = (rows[k2] as Dictionary)[f]
	return out


# R51 end
func _refill() -> void:
	bag.clear()
	for k: Variant in moves.keys():
		if bool((moves[k] as Dictionary).get("attack", true)):
			bag.append(StringName(String(k)))


func row(id: StringName) -> Dictionary:
	return moves.get(String(id), {}) as Dictionary


## ctx keys: phase (1-3), now (tick), dx (|hero.x - boss.x|), dy (hero feet above the footing, + = higher), forced (&"" | &"hug" | &"kite" | &"camp"),
## chain_prev (&"" = a new chain), has_walls (bool), span (the footing's width, px), high_anchor (bool: an anchor to dive from exists)
func pick(ctx: Dictionary) -> StringName:
	var forced: StringName = ctx.get("forced", &"") as StringName
	if forced == &"hug":
		return _take(&"back_leap", "hug", ctx)
	var prev: StringName = ctx.get("chain_prev", &"") as StringName
	var pool: Array[StringName] = []
	if prev != &"":
		for l: Variant in (row(prev).get("links", []) as Array):
			pool.append(StringName(String(l)))
	else:
		for k: Variant in moves.keys():
			if bool((moves[k] as Dictionary).get("opener", false)):
				pool.append(StringName(String(k)))
	var want_tag: StringName = &""
	if forced == &"kite":
		want_tag = &"closer"
	elif forced == &"camp":
		want_tag = &"area"
	var ids: Array[StringName] = []
	var ws: Array[float] = []
	for id: StringName in pool:
		var w: float = _weight(id, ctx, want_tag)
		if w > 0.0:
			ids.append(id)
			ws.append(w)
	if ids.is_empty() and want_tag != &"":
		for k2: Variant in moves.keys():  # a forced tag may come from outside the chain's links
			var id2: StringName = StringName(String(k2))
			var w2: float = _weight(id2, ctx, want_tag)
			if w2 > 0.0:
				ids.append(id2)
				ws.append(w2)
	if ids.is_empty():
		if prev != &"":
			return &""  # the chain ends here: PLAN starts a new one after the chain gap
		return _take(_closer(ctx), "fallback", ctx)
	var total: float = 0.0
	for w3: float in ws:
		total += w3
	var r: float = rng.randf() * total
	for i: int in ids.size():
		r -= ws[i]
		if r <= 0.0:
			return _take(ids[i], String(forced) if forced != &"" else ("link" if prev != &"" else "open"), ctx)
	return _take(ids[ids.size() - 1], "last", ctx)


## Would a link follow `prev` now? (no pick, nothing changes): a move with no link to follow it is the chain's finisher (its window is the long one).
func can_link(prev: StringName, ctx: Dictionary) -> bool:
	for l: Variant in (row(prev).get("links", []) as Array):
		var id: StringName = StringName(String(l))
		if id != prev and _weight(id, ctx, &"") > 0.0:
			return true
	return false


func _weight(id: StringName, ctx: Dictionary, want_tag: StringName) -> float:
	var m: Dictionary = row(id)
	if m.is_empty() or not bool(m.get("attack", true)):
		return 0.0
	var ph: int = clampi(int(ctx.get("phase", 1)), 1, 3)
	var wa: Array = m.get("weight", [1, 1, 1]) as Array
	var w: float = float(wa[mini(ph - 1, wa.size() - 1)])
	if w <= 0.0:
		return 0.0
	if id == last_id:
		return 0.0
	if int(cooldown_until.get(id, -1)) > int(ctx.get("now", 0)):
		return 0.0
	var tags: Array = m.get("tags", []) as Array
	if want_tag != &"" and not tags.has(String(want_tag)):
		return 0.0
	if tag_run.size() >= 2 and tags.size() > 0:
		var t0: StringName = StringName(String(tags[0]))
		if tag_run[tag_run.size() - 1] == t0 and tag_run[tag_run.size() - 2] == t0:
			return 0.0  # never a third same tag in a row
	var reach: Array = m.get("reach", [0, 9999]) as Array
	var dx: float = float(ctx.get("dx", 0.0))
	if want_tag == &"" and (dx < float(reach[0]) or dx > float(reach[1])):
		return 0.0
	var dy: float = float(ctx.get("dy", 0.0))
	var hb: float = float(ctx.get("high_dy", 90.0))
	match String(m.get("height", "any")):
		"ground":
			if dy > hb:
				return 0.0
		"high":
			if dy <= hb:
				return 0.0
	match String(m.get("kind", "")):
		"wall_launch":
			if not bool(ctx.get("has_walls", true)):
				return 0.0
		"roll":
			if float(ctx.get("span", 9999.0)) < float(m.get("min_span", 300)):
				return 0.0
		"dive":
			if not bool(ctx.get("high_anchor", true)):
				return 0.0
	if not bag.has(id):
		w *= 0.25
	return w


func _closer(ctx: Dictionary) -> StringName:
	for id: StringName in [&"line_pounce", &"wall_launch", &"claw_string"]:
		if id != last_id and _weight(id, ctx, &"closer") > 0.0:
			return id
	return &"line_pounce" if last_id != &"line_pounce" else &"claw_string"


func _take(id: StringName, why: String, ctx: Dictionary) -> StringName:
	last_id = id
	bag.erase(id)
	if bag.is_empty():
		_refill()
	var m: Dictionary = row(id)
	var tags: Array = m.get("tags", []) as Array
	tag_run.append(StringName(String(tags[0])) if not tags.is_empty() else &"")
	if tag_run.size() > 4:
		tag_run.pop_front()
	var cd: int = int(m.get("cooldown_f", 0))
	if cd > 0:
		cooldown_until[id] = int(ctx.get("now", 0)) + cd
	picks.append({"id": String(id), "why": why, "n": picks.size()})
	if picks.size() > 200:
		picks.pop_front()
	return id
