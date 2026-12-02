class_name R63Sfx
extends RefCounted
## Run 63 lane S (SOUND > R63 SFX, R63Audio.sfx(); GG 1 Dec night: "mainly normal boss noises when they get hit or make an attack", "fix snow
## walking effect"): GG's el63 set (data/audio/r63_sfx.json, takes made by tools/r63s/make_sfx.py into audio/r63/sfx), played from THIS file's
## own small pool and gate (max_live 4, <= 2 voices an event, gap_ms), so a new sound never takes the player of a tell (R60Sfx / R61Sfx keep
## theirs); a boss hit or hurt also waits while a boss tell started in the last tell_guard_ms (it never hides a tell).
##   * bosses (R60SfxHost calls in; no hunk in a boss file): hit on every landed hit (-6 dB under his own hit, at most 8 a second); hurt on a
##     heavy hit (a finisher, a special, 15 % of a phase's health) or every 4th, at most once every 1.2 s; stagger on the kneel / break / the
##     phase break; the silent attacks by move id (the strike on the first live danger mark, or its tell after the move's start; a move's start
##     sound at once); where this table names a move, GG's el61 strike of Run 61 gives way (never two)
##   * steps: the snow step and landing on a snow floor (R53 AUDIO's surface meta) instead of Run 53's foot_snow; ice and wood only with
##     SOUND > R63 STEPS ALL (stone is a locked sound: never replaced)
## Row OFF: every call returns false at once; nothing is logged or made.

const DATA_PATH: String = "res://data/audio/r63_sfx.json"
const BUS: StringName = &"SFX"
const VOICE_CAP: int = 2
const MAX_LIVE: int = 4
const POOL: int = 6
const LOG_MAX: int = 400

static var _data: Dictionary = {}
static var _loaded: bool = false
static var data_override: Dictionary = {}  ## tests: a table instead of the file
static var clock_override: int = -1  ## tests: the tick instead of the physics frame count
static var log: Array[Dictionary] = []  ## {id, boss, what, tick, went, why}
static var _voices: Dictionary = {}  ## event -> end ticks of its voices
static var _last: Dictionary = {}  ## event -> tick of its last start
static var _cursor: Dictionary = {}  ## event -> the take played last
static var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


# R63S begin
## Run 63 S (the lead 05:00: an object static read as null mid-run in a no-god walk): the RNG through this getter, made again if ever null.
static func _rngx() -> RandomNumberGenerator:
	if _rng == null:
		_rng = RandomNumberGenerator.new()
	return _rng
# R63S end
static var _pool: Array = []
static var _streams: Dictionary = {}
static var _tell_tick: int = -100000  ## the last boss tell this run heard (R60 boss_tell_*, R61 tells, ours)
# per boss instance: {hits, hurt_tick, state, key}
static var _boss: Dictionary = {}


static func on() -> bool:
	return R63Audio.sfx() and R60Scope.sfx()


static func data() -> Dictionary:
	if not data_override.is_empty():
		return data_override
	if not _loaded:
		_loaded = true
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
		_data = v as Dictionary if v is Dictionary else {}
	return _data


static func event(id: StringName) -> Dictionary:
	return ((data().get("events", {}) as Dictionary).get(String(id), {})) as Dictionary


static func rule(key: String, fallback: float) -> float:
	return float((data().get("rules", {}) as Dictionary).get(key, fallback))


static func boss_row(boss: StringName) -> Dictionary:
	return ((data().get("bosses", {}) as Dictionary).get(String(boss), {})) as Dictionary


static func now() -> int:
	return clock_override if clock_override >= 0 else Engine.get_physics_frames()


## The route bosses by class (RotSerpent before Sapheart: it extends it). &"" for anything else (Desire is never wired).
static func boss_name(n: Object) -> StringName:
	if n is Rimefang:
		return &"rimefang"
	if n is R57Boss:
		return &"iron"
	if n is R59Boss:
		return &"headmaster"
	if n is RotSerpent:
		return &"serpent"
	if n is Sapheart:
		return &"sapheart"
	return &""


static func play(id: StringName, boss: StringName = &"", what: StringName = &"", extra_db: float = 0.0) -> bool:
	if not on():
		return false
	var e: Dictionary = event(id)
	if e.is_empty():
		return false
	var why: String = _gate(id, e, what)
	var t: int = now()
	if why != "":
		_log({"id": String(id), "boss": String(boss), "what": String(what), "tick": t, "went": false, "why": why})
		return false
	var files: Array = e.get("files", []) as Array
	if files.is_empty():
		return false
	var i: int = _next_take(id, files.size())
	var stream: AudioStream = _stream(String(files[i]))
	var pr: Array = e.get("pitch", [1.0, 1.0]) as Array
	var pitch: float = _rngx().randf_range(float(pr[0]), float(pr[1]))
	var vary: float = float(e.get("vary_db", 0.0))
	var db: float = float(e.get("db", 0.0)) + extra_db + _rngx().randf_range(-vary, vary)
	var length_s: float = stream.get_length() / maxf(pitch, 0.01) if stream != null else 0.4
	var live: Array = _voices.get(id, []) as Array
	live.append(t + maxi(1, ceili(length_s * 60.0)))
	_voices[id] = live
	_last[id] = t
	if what == &"tell":
		_tell_tick = t
	_log({"id": String(id), "boss": String(boss), "what": String(what), "tick": t, "went": true, "why": "", "db": snappedf(db, 0.01), "pitch": snappedf(pitch, 0.001)})
	var p: AudioStreamPlayer = _player()
	if p != null and stream != null:
		p.stream = stream
		p.volume_db = db
		p.pitch_scale = pitch
		if p.is_inside_tree():
			p.play()
		elif not p.tree_entered.is_connected(p.play):
			p.tree_entered.connect(p.play, CONNECT_ONE_SHOT)
	return true


## "" when it may go; else why not (gap, voices, max_live, tell).
static func _gate(id: StringName, e: Dictionary, what: StringName) -> String:
	var t: int = now()
	if what in [&"hit", &"hurt"] and t - _tell_seen() < ceili(rule("tell_guard_ms", 250.0) * 60.0 / 1000.0):
		return "tell"
	var gap_f: int = ceili(float(int(e.get("gap_ms", 300))) * 60.0 / 1000.0)
	var live: Array = []
	for end_v: Variant in (_voices.get(id, []) as Array):
		if int(end_v) > t:
			live.append(end_v)
	_voices[id] = live
	if _last.has(id) and t - int(_last[id]) < gap_f:
		return "gap"
	if live.size() >= mini(int(e.get("voices", VOICE_CAP)), VOICE_CAP):
		return "voices"
	if live_count() >= MAX_LIVE:
		return "max_live"
	return ""


## The last tick a boss tell started anywhere (R60 boss_tell_*, R61's tells, ours).
static func _tell_seen() -> int:
	var t: int = _tell_tick
	for i: int in range(R61Sfx.log.size() - 1, maxi(-1, R61Sfx.log.size() - 6), -1):
		var e: Dictionary = R61Sfx.log[i]
		if String(e.get("what", "")) == "tell" and bool(e.get("went", false)):
			t = maxi(t, int(e["tick"]))
	for i2: int in range(R60Sfx.log.size() - 1, maxi(-1, R60Sfx.log.size() - 6), -1):
		var e2: Dictionary = R60Sfx.log[i2]
		if String(e2.get("id", "")).begins_with("boss_tell_"):
			t = maxi(t, int(e2["tick"]))
	return t


static func live_count() -> int:
	var t: int = now()
	var n: int = 0
	for k: Variant in _voices:
		for end_v: Variant in (_voices[k] as Array):
			if int(end_v) > t:
				n += 1
	return n


static func _next_take(id: StringName, n: int) -> int:
	if n <= 1:
		return 0
	var last: int = int(_cursor.get(id, -1))
	var i: int = _rngx().randi_range(0, n - 1)
	if i == last:
		i = (i + 1 + _rngx().randi_range(0, n - 2)) % n
	_cursor[id] = i
	return i


static func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = load(path) as AudioStream if ResourceLoader.exists(path) else null
	return _streams[path] as AudioStream


static func _player() -> AudioStreamPlayer:
	for p_v: Variant in _pool:
		if is_instance_valid(p_v) and not (p_v as AudioStreamPlayer).playing:
			return p_v as AudioStreamPlayer
	_pool = _pool.filter(func(p_v: Variant) -> bool: return is_instance_valid(p_v))
	var host: Node = R60Sfx.host
	if _pool.size() >= POOL or host == null or not is_instance_valid(host):
		return null
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.name = "R63Sfx%d" % _pool.size()
	p.bus = BUS
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(p)
	_pool.append(p)
	return p


static func _log(rec: Dictionary) -> void:
	log.append(rec)
	if log.size() > LOG_MAX:
		log.pop_front()


# ------------------------------------------------------------------ bosses
static func _st(b: Object) -> Dictionary:
	var k: int = b.get_instance_id()
	if not _boss.has(k):
		_boss[k] = {"hits": 0, "hurt_tick": -100000, "state": "", "key": ""}
	return _boss[k] as Dictionary


## A landed hit on a boss (R60SfxHost, deferred to the end of the frame so HitFeedback's own row with the blow's tier is written).
static func boss_hit(b: Node, dealt: int, name_: StringName = &"") -> void:
	if not on() or b == null or not is_instance_valid(b):
		return
	var boss: StringName = name_ if name_ != &"" else boss_name(b)  # (tests name a stand-in)
	if boss == &"":
		return
	var row: Dictionary = boss_row(boss)
	var st: Dictionary = _st(b)
	st["hits"] = int(st["hits"]) + 1
	play(StringName(String(row.get("hit", ""))), boss, &"hit")
	var heavy: bool = _heavy(b, dealt)
	var every: int = int(rule("hurt_every", 4.0))
	if heavy or (every > 0 and int(st["hits"]) % every == 0):
		play(StringName(String(row.get("hurt", ""))), boss, &"hurt")


## A finisher or a special (HitFeedback's row for this victim this tick), or 15 % of a phase's health (the max split in two phases).
static func _heavy(b: Node, dealt: int) -> bool:
	var t: int = Engine.get_physics_frames()
	for i: int in range(HitFeedback.log.size() - 1, maxi(-1, HitFeedback.log.size() - 6), -1):
		var r: Dictionary = HitFeedback.log[i]
		if String(r.get("victim", "")) == String(b.name) and int(r.get("tick", -1)) == t:
			var tier: StringName = StringName(String(r.get("tier", "")))
			if tier == Impact.FINISHER or tier == Impact.SPECIAL:
				return true
			break
	var h: Variant = b.get(&"health")
	var mx: int = int((h as Object).get(&"max_hp")) if h is Object else 0
	return mx > 0 and float(dealt) >= rule("hurt_heavy_share", 0.15) * float(mx) * 0.5


## A move started (move_started): its start sound at once (the serpent's dive, the Headmaster's blink / gold / hex).
static func move_start(b: Node, id: StringName) -> void:
	if not on():
		return
	var boss: StringName = boss_name(b)
	var ev: String = String(((boss_row(boss).get("start", {}) as Dictionary)).get(String(id), ""))
	if ev != "":
		play(StringName(ev), boss, &"tell" if ev.ends_with("_tell") or ev.ends_with("hiss_tell") else &"start")


## A Run 60 event that one of GG's el63 takes answers with the row ON (data "replaces": the Headmaster's kneel = his stagger): R60Sfx.play
## then gives way (never two sounds on one moment).
static func replaces(id: StringName) -> bool:
	return on() and (data().get("replaces", {}) as Dictionary).has(String(id))


## True when this table names `id`'s strike (Run 61's el61 strike then gives way).
static func covers_move(boss: StringName, id: StringName) -> bool:
	return on() and (boss_row(boss).get("moves", {}) as Dictionary).has(String(id))


static func strike(boss: StringName, id: StringName) -> bool:
	if not covers_move(boss, id):
		return false
	play(StringName(String((boss_row(boss).get("moves", {}) as Dictionary)[String(id)])), boss, &"strike")
	return true


## Rimefang's strike by her row's kind (fsm tell -> strike); true when this table names the kind.
static func rimefang_kind(kind: String) -> bool:
	if not on():
		return false
	var ev: String = String((boss_row(&"rimefang").get("kinds", {}) as Dictionary).get(kind, ""))
	if ev == "":
		return false
	play(StringName(ev), &"rimefang", &"strike")
	return true


static func stagger(boss: StringName) -> void:
	if on():
		play(StringName(String(boss_row(boss).get("stagger", ""))), boss, &"stagger")


## Every tick for the Iron Procession and the Headmaster (R60SfxHost): the kneel (state), and the strike of a move this table names (its
## first live danger mark, as Run 61's own check). True when the running move is this table's (Run 61's strike then gives way).
static func watch_boss(b: Node) -> void:
	if not on() or b == null or not is_instance_valid(b) or not b.is_inside_tree():
		return
	var boss: StringName = boss_name(b)
	var row: Dictionary = boss_row(boss)
	var st: Dictionary = _st(b)
	var s: String = String(b.get(&"state"))
	if s != String(st["state"]):
		st["state"] = s
		if String(row.get("stagger_on", "")) == "state" and (row.get("stagger_states", []) as Array).has(s):
			stagger(boss)
	var mid: StringName = StringName(String(b.get(&"move_id")))
	var mt: int = int(b.get(&"move_t"))
	# one strike per move: a new move = another id or its tick count going back (a hit-stop freezes move_t while the frames run on,
	# so "frame - move_t" is no key: the Iron clip asked 57 strikes the gate then held)
	if String(mid) != String(st.get("mid", "")) or mt < int(st.get("mt", 0)):
		st["key"] = ""
	st["mid"] = String(mid)
	st["mt"] = mt
	if mid == &"" or not covers_move(boss, mid) or not b.has_method(&"danger_marks"):
		return
	var key: String = String(mid)
	if String(st["key"]) == key:
		return
	for mk: Variant in (b.call(&"danger_marks") as Array):
		var md: Dictionary = mk as Dictionary
		var src_ok: bool = not md.has("src") or StringName(String(md.get("src", ""))) == mid
		if src_ok and StringName(String(md.get("stage", ""))) == &"live":
			st["key"] = key
			strike(boss, mid)
			break


## A boss's phase (phase_changed): the stagger for a boss whose break is its phase (the Sapheart, the Serpent's ignite).
static func phase(b: Node, p: int) -> void:
	var boss: StringName = boss_name(b)
	if p >= 2 and String(boss_row(boss).get("stagger_on", "")) == "phase":
		stagger(boss)


## Rimefang's fsm state (R60SfxHost's own watch): the break / ridden.
static func rimefang_state(st: String) -> void:
	if (boss_row(&"rimefang").get("stagger_states", []) as Array).has(st):
		stagger(&"rimefang")


## A part of the Iron Procession broken (part_broken; H's plate_broken).
static func part_broken() -> void:
	if on():
		play(StringName(String(boss_row(&"iron").get("part", ""))), &"iron", &"part")


# ------------------------------------------------------------------ the weapon tiers (C)
## His landed hit with a weapon above tier 1 (R60SfxHost, end of frame): on top of the locked base sound, quietly (-24 dBFS rms50): tier 2 and
## 3 by the tier's name (tempered / crimson, bright / pale, quick / teal); from tier 4 the chosen path (UpgradePaths: blood / ember, storm /
## starfall, frost / spirit): its hit, its finisher on a finisher; tier 8's finisher the Ichor one (smite). Tiers stay at 1 in the story
## (WeaponTiers.tier_of): this is heard only where tiers can be raised (test mode, the lab). Returns the event asked for (&"" = none).
static func tier_hit(victim: Node, weapon: StringName = &"") -> StringName:
	if not on() or victim == null or not is_instance_valid(victim) or victim is Hero:
		return &""
	var w: StringName = weapon if weapon != &"" else StringName(String(Loadout.get(&"weapon")))
	var row: Dictionary = ((data().get("tiers", {}) as Dictionary).get(String(w), {})) as Dictionary
	var t: int = WeaponTiers.tier_of(w)
	if row.is_empty() or t <= 1:
		return &""
	var fin: bool = false
	var tk: int = Engine.get_physics_frames()
	for i: int in range(HitFeedback.log.size() - 1, maxi(-1, HitFeedback.log.size() - 6), -1):
		var r: Dictionary = HitFeedback.log[i]
		if String(r.get("victim", "")) == String(victim.name) and int(r.get("tick", -1)) == tk:
			fin = StringName(String(r.get("tier", ""))) == Impact.FINISHER
			break
	var ev: String = ""
	var p: StringName = UpgradePaths.path_of(w)
	if t >= 8 and fin and row.has("8"):
		ev = String(row["8"])
	elif t >= 4 and p != &"" and row.has(String(p)):
		var pr: Array = row[String(p)] as Array
		ev = String(pr[1] if fin and pr.size() > 1 else pr[0])
	else:
		ev = String(row.get(str(mini(t, 3)), row.get("3", "")))
	if ev == "":
		return &""
	play(StringName(ev), &"hero", &"tier")
	return StringName(ev)


## An enemy died while his bow is on the Frost path (tier 4+): the frozen foe shatters (up_bow_shatter = GG's freeze take 3, MISSING.txt).
static func tier_kill() -> StringName:
	if not on():
		return &""
	var w: StringName = StringName(String(Loadout.get(&"weapon")))
	var row: Dictionary = ((data().get("tiers", {}) as Dictionary).get(String(w), {})) as Dictionary
	var ev: String = String(row.get("a_kill", ""))
	if ev == "" or UpgradePaths.path_of(w) != &"a":
		return &""
	play(StringName(ev), &"hero", &"tier")
	return StringName(ev)


# ------------------------------------------------------------------ steps
## Run 53's foot_<surface> ids this layer plays instead (R53Sound.play's hunk): the snow always with the row; ice and wood with STEPS ALL.
static func takes_foot(id: StringName) -> bool:
	if not on():
		return false
	var surf: String = String(id).trim_prefix("foot_")
	var row: Dictionary = (data().get("steps", {}) as Dictionary).get(surf, {}) as Dictionary
	if row.is_empty() or not R53Sound.claims(id):
		return false
	return not bool(row.get("all", false)) or R63Audio.steps_all()


## Events.hero_footstep (R60SfxHost): a step (run) or a landing (land) on the floor's surface, when this layer takes that surface.
static func footstep(hero: Node2D, kind: StringName) -> bool:
	if not on() or hero == null or not (kind in [&"run", &"land"]):
		return false
	var b: Object = R53Sound.floor_body(hero)
	if b == null or not b.has_meta(&"surface"):
		return false
	var surf: String = String(b.get_meta(&"surface"))
	if not takes_foot(StringName("foot_" + surf)):
		return false
	var row: Dictionary = (data().get("steps", {}) as Dictionary).get(surf, {}) as Dictionary
	var ev: String = String(row.get("land" if kind == &"land" else "step", ""))
	return ev != "" and play(StringName(ev), &"hero", kind)


static func reset_for_test() -> void:
	_voices.clear()
	_last.clear()
	_cursor.clear()
	log.clear()
	_boss.clear()
	_tell_tick = -100000
	clock_override = -1
	data_override = {}
	_loaded = false
	_data = {}
