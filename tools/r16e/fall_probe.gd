class_name FallProbe
extends Node
## Run 16 lane E: watches a fall and measures its fairness (docs/design/FINALE_WORLD.md section 7; GG's addendum section 7, "numbers to report").
## It only reads: nothing here changes the fight. Every tick of the fall it notes
##   - every thing that can hurt (the nodes in DesireHazards.GROUP, and Desire's own blow while its hitbox is on): when it was born, when it first
##     showed on screen, when it first could hurt, and which move it belongs to. Rule E1: a thing may first hurt only 24 ticks or more after
##     a tell he could SEE (it, or its mark, on screen) or HEAR (its move's wind-up hook, fired on the move's first tick);
##   - every hit he takes: the move, the kind of thing, and whether that thing had been on screen for 24 ticks (E12: a death to a thing that
##     was not is an "off-screen death"; there must be none);
##   - whether a foothold or a hook ring is on screen and inside the rope's range (E5), and how long the longest stretch without one was;
##   - the safe lanes (E9): the box cut in 48 px columns and 48 px rows; a lane is safe at a tick if nothing that hurts touches it for the next
##     30 ticks. A column is the way out of a lance, a row (above or below) is the way out of a band across the screen; one of either must be free;
##   - where he sits on the screen (E2), how many footholds are on screen, and every foothold that appeared on top of him (E4).

const TELL_F: int = 24
const LANE_PX: float = 48.0
const LANE_AHEAD_F: int = 30
const TELL_CLASSES: Array[String] = ["TellLine", "FloorMark"]

var room: FinaleRoom = null
var hero: Hero = null
var boss: DesireFinale = null
var ticks: int = 0  ## ticks of the fall seen
var move: StringName = &""
var move_tick: int = -100000
var seen: Dictionary[int, Dictionary] = {}  ## instance id -> {cls, born, on_screen, live, move, move_tick}
var hits: Array[Dictionary] = []
var by_src: Dictionary[String, int] = {}
var by_move: Dictionary[String, int] = {}
var tell_fails: Array[Dictionary] = []  ## things that could hurt with less than TELL_F of warning
var offscreen_hits: int = 0
var offscreen_deaths: int = 0
var no_reach_ticks: int = 0
var no_reach_longest: int = 0
var no_lane_ticks: int = 0
var lanes_min: int = 999
var spawn_on_hero: int = 0
var feet_screen_y_sum: float = 0.0
var below_min: float = 9999.0
var pieces_sum: int = 0
var hp_low: int = 999
var _no_reach_run: int = 0
var _masks: Array[int] = []
var _row_masks: Array[int] = []
var _known_pieces: Dictionary[int, bool] = {}
var _body_live_since: int = -1
var _last_hit_off: bool = false


func setup(r: FinaleRoom) -> void:
	room = r
	hero = r.hero
	boss = r.desire
	process_physics_priority = 300  # after everything: it sees the tick as it ended
	Events.boss_move_started.connect(_on_move)
	Events.hero_hurt.connect(_on_hurt)
	Events.hero_died.connect(_on_died)


func _exit_tree() -> void:
	for pair: Array in [[Events.boss_move_started, _on_move], [Events.hero_hurt, _on_hurt], [Events.hero_died, _on_died]]:
		if (pair[0] as Signal).is_connected(pair[1] as Callable):
			(pair[0] as Signal).disconnect(pair[1] as Callable)


func view() -> Rect2:
	return Rect2(room.cam.get_screen_center_position() - Vector2(320.0, 180.0), Vector2(640.0, 360.0))


func _on_move(b: Node, id: StringName) -> void:
	if b == boss:
		move = id
		move_tick = ticks


static func cls_of(n: Node) -> String:
	if n is DesireFinaleHazards.Shard:
		return "Shard"
	if n is DesireFinaleHazards.Band:
		return "Band"
	if n is DesireFinaleHazards.TellLine:
		return "TellLine"
	if n is DesireFinaleHazards.FloorMark:
		return "FloorMark"
	if n is DesireFinaleHazards.Lance:
		return "Lance"
	if n is DesireFinaleHazards.Thrown:
		return "Thrown"
	if n is DesireHazards.Feather:
		return "Feather"
	if n is DesireHazards.Pillar:
		return "Pillar"
	if n is DesireHazards.Sigil:
		return "Sigil"
	if n is DesireHazards.SunPulse:
		return "SunPulse"
	return n.get_class()


## The rect a thing covers now (its hurting area, or its mark).
static func rect_of(n: Node2D) -> Rect2:
	if n.has_method(&"rect"):
		return n.call(&"rect") as Rect2
	if n.has_method(&"cut_rect"):
		return n.call(&"cut_rect") as Rect2
	var piece: Variant = n.get(&"piece")
	if piece is FallDebris and is_instance_valid(piece):
		return Rect2((piece as FallDebris).global_position, Vector2((piece as FallDebris).size))
	var half: Variant = n.get(&"half")
	if half is Vector2:
		return Rect2(n.global_position - (half as Vector2), (half as Vector2) * 2.0)
	return Rect2(n.global_position - Vector2(8.0, 8.0), Vector2(16.0, 16.0))


## Can it hurt on this tick? A mark never does; a band or a lance only after its own tell; a shard only once it has left the ring.
static func live_of(n: Node, cls: String) -> bool:
	if cls in TELL_CLASSES:
		return false
	var tell: Variant = n.get(&"tell_f")
	if tell != null and n.get(&"age") != null:
		return int(n.get(&"age")) >= int(tell)
	if n.get(&"orbiting") != null and bool(n.get(&"orbiting")):
		return false
	if n.get(&"active") != null:
		return bool(n.get(&"active"))
	return true


func _physics_process(_delta: float) -> void:
	if room == null or not is_instance_valid(room) or room.stage != &"fall":
		return
	ticks += 1
	hp_low = mini(hp_low, hero.hp)
	var v: Rect2 = view()
	var mask: int = 0
	var rmask: int = 0
	var lanes: int = ceili(room.frame.box.size.x / LANE_PX)
	var rows: int = ceili(room.frame.box.size.y / LANE_PX)
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		var h: Node2D = n as Node2D
		if h == null or h.is_queued_for_deletion() or h.is_in_group(&"desire_danger_mark"):
			continue  # Run 17 A: a danger mark is the warning itself, it never hurts
		var id: int = h.get_instance_id()
		var cls: String
		if not seen.has(id):
			cls = FallProbe.cls_of(h)
			seen[id] = {"cls": cls, "born": ticks, "on_screen": -1, "live": -1, "move": String(move), "move_tick": move_tick}
		var e: Dictionary = seen[id]
		cls = e["cls"]
		var r: Rect2 = FallProbe.rect_of(h)
		if int(e["on_screen"]) < 0 and v.intersects(r):
			e["on_screen"] = ticks
		var live: bool = FallProbe.live_of(h, cls)
		if live and int(e["live"]) < 0:
			e["live"] = ticks
			_judge(e)
		if not (cls in TELL_CLASSES):  # for the safe lanes a thing blocks its columns from its tell on: the strict reading
			mask |= _lane_mask(r, lanes)
			rmask |= _row_mask(r, rows)
	# Desire's own blow
	if boss.hitbox != null and boss.hitbox.active:
		if _body_live_since < 0:
			_body_live_since = ticks
			var e2: Dictionary = {"cls": "body", "born": move_tick, "on_screen": move_tick if v.has_point(boss.global_position + Vector2(0.0, -40.0)) else -1, "live": ticks, "move": String(move), "move_tick": move_tick}
			_judge(e2)
		mask |= _lane_mask(boss.hitbox.global_rect(), lanes)
		rmask |= _row_mask(boss.hitbox.global_rect(), rows)
	else:
		_body_live_since = -1
	# the safe lanes, judged LANE_AHEAD_F ticks late (a lane is safe at tick t if nothing touched it from t to t + 30)
	_masks.append(mask)
	_row_masks.append(rmask)
	if _masks.size() > LANE_AHEAD_F:
		var all: int = 0
		for m: int in _masks:
			all |= m
		var rall: int = 0
		for m2: int in _row_masks:
			rall |= m2
		_masks.pop_front()
		_row_masks.pop_front()
		var free: int = 0
		for i: int in lanes:
			if (all >> i) & 1 == 0:
				free += 1
		for i2: int in rows:
			if (rall >> i2) & 1 == 0:
				free += 1
		lanes_min = mini(lanes_min, free)
		if free == 0:
			no_lane_ticks += 1
	# a foothold or a ring on screen and inside the rope's range (or under his feet)
	var reach: float = hero.grapple.range_px() if hero.grapple != null else 240.0
	var ok: bool = hero.is_on_floor()
	var on_screen: int = 0
	for p: FallDebris in room.field.pieces:
		if not is_instance_valid(p):
			continue
		var pid: int = p.get_instance_id()
		var pr: Rect2 = Rect2(p.global_position, Vector2(p.size))
		if not _known_pieces.has(pid):
			_known_pieces[pid] = true
			var body: Rect2 = Rect2(hero.global_position.x - Hero.HALF_W, hero.global_position.y - Hero.BODY_H, Hero.HALF_W * 2.0, Hero.BODY_H)
			if p.thrown_f <= 0 and pr.intersects(body.grow(8.0)):
				spawn_on_hero += 1
		if p.gone or p.thrown_f > 0 or not v.intersects(pr):
			continue
		on_screen += 1
		var at: Vector2 = p.ring.global_position if p.ring != null else pr.get_center()
		if at.distance_to(hero.global_position + Vector2(0.0, -24.0)) <= reach:
			ok = true
	pieces_sum += on_screen
	if ok:
		_no_reach_run = 0
	else:
		no_reach_ticks += 1
		_no_reach_run += 1
		no_reach_longest = maxi(no_reach_longest, _no_reach_run)
	var fy: float = hero.global_position.y - v.position.y
	feet_screen_y_sum += fy
	below_min = minf(below_min, v.end.y - hero.global_position.y)


func _lane_mask(r: Rect2, lanes: int) -> int:
	var x0: float = room.frame.box.position.x
	var a: int = clampi(floori((r.position.x - x0) / LANE_PX), 0, lanes - 1)
	var b: int = clampi(floori((r.end.x - 0.01 - x0) / LANE_PX), 0, lanes - 1)
	if r.end.x < x0 or r.position.x > room.frame.box.end.x:
		return 0
	var m: int = 0
	for i: int in range(a, b + 1):
		m |= 1 << i
	return m


func _row_mask(r: Rect2, rows: int) -> int:
	var y0: float = room.frame.box.position.y
	if r.end.y < y0 or r.position.y > room.frame.box.end.y or r.end.x < room.frame.box.position.x or r.position.x > room.frame.box.end.x:
		return 0
	var a: int = clampi(floori((r.position.y - y0) / LANE_PX), 0, rows - 1)
	var b: int = clampi(floori((r.end.y - 0.01 - y0) / LANE_PX), 0, rows - 1)
	var m: int = 0
	for i: int in range(a, b + 1):
		m |= 1 << i
	return m


## Rule E1 for one thing, on the tick it first can hurt: was there 24 ticks of warning he could see (it or its mark on screen) or hear (its move began)?
func _judge(e: Dictionary) -> void:
	var live: int = int(e["live"])
	var heard: int = live - int(e["move_tick"])
	var saw: int = (live - int(e["on_screen"])) if int(e["on_screen"]) >= 0 else -1
	e["heard_f"] = heard
	e["saw_f"] = saw
	if maxi(heard, saw) < TELL_F:
		tell_fails.append({"cls": e["cls"], "move": e["move"], "heard_f": heard, "saw_f": saw, "t": live})


func _on_hurt(_pos: Vector2, _dmg: int) -> void:
	if room == null or room.stage != &"fall":
		return
	# what hit him: the nearest hurting thing to his body, else Desire's own blow
	var best: Dictionary = {}
	var bd: float = 90.0
	var body: Vector2 = hero.global_position + Vector2(0.0, -24.0)
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		var h: Node2D = n as Node2D
		if h == null or not seen.has(h.get_instance_id()):
			continue
		var e: Dictionary = seen[h.get_instance_id()]
		if String(e["cls"]) in TELL_CLASSES:
			continue
		var r: Rect2 = FallProbe.rect_of(h)
		var d: float = (Vector2(clampf(body.x, r.position.x, r.end.x), clampf(body.y, r.position.y, r.end.y)) - body).length()
		if d < bd:
			bd = d
			best = e
	var src: String = String(best.get("cls", "body"))
	var on_f: int = (ticks - int(best["on_screen"])) if (not best.is_empty() and int(best["on_screen"]) >= 0) else (-1 if not best.is_empty() else ticks - move_tick)
	var heard: int = ticks - (int(best["move_tick"]) if not best.is_empty() else move_tick)
	var off: bool = maxi(on_f, heard) < TELL_F
	hits.append({"t": ticks, "move": String(best.get("move", String(move))), "src": src, "on_screen_f": on_f, "heard_f": heard, "off": off})
	by_src[src] = int(by_src.get(src, 0)) + 1
	var mv: String = String(best.get("move", String(move)))
	by_move[mv] = int(by_move.get(mv, 0)) + 1
	if off:
		offscreen_hits += 1
	_last_hit_off = off


func _on_died(_p: Vector2) -> void:
	if room != null and room.stage == &"fall" and _last_hit_off:
		offscreen_deaths += 1


func result() -> Dictionary:
	var t: float = float(maxi(ticks, 1))
	var kinds: Dictionary = {}
	var min_warn: int = 99999
	for id: int in seen:
		var e: Dictionary = seen[id]
		kinds[e["cls"]] = int(kinds.get(e["cls"], 0)) + 1
		if e.has("heard_f"):
			min_warn = mini(min_warn, maxi(int(e["heard_f"]), int(e["saw_f"])))
	return {
		"fall_s": snappedf(t / 60.0, 0.1), "hits": hits.size(), "hits_by_source": by_src, "hits_by_move": by_move, "hit_log": hits,
		"offscreen_hits": offscreen_hits, "offscreen_deaths": offscreen_deaths, "tell_fails": tell_fails, "min_warning_f": min_warn if min_warn < 99999 else -1,
		"no_reach_s": snappedf(float(no_reach_ticks) / 60.0, 0.01), "no_reach_longest_s": snappedf(float(no_reach_longest) / 60.0, 0.01), "no_reach_share": snappedf(float(no_reach_ticks) / t, 0.001),
		"no_lane_ticks": no_lane_ticks, "lanes_min": lanes_min if lanes_min < 999 else -1, "spawn_on_hero": spawn_on_hero,
		"feet_screen_y": snappedf(feet_screen_y_sum / t, 0.1), "below_min_px": snappedf(below_min, 0.1), "footholds_on_screen": snappedf(float(pieces_sum) / t, 0.01),
		"hazards_seen": kinds, "hp_low": hp_low,
		"catches": room.frame.caught, "verbs": room.frame.counts,
	}
