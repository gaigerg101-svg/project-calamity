class_name R61Sfx
extends RefCounted
## Run 61 lane S (SOUND > R61 SFX, `R61Scope.sfx()`; N10, GG: "all enemies need some basic sound effect and sound effects for ethir attacks"):
## the NEW sounds of Run 61, one line each in data/audio/r61_sfx.json:
##   * "enemies": kind -> {tell, attack, hurt, die} -> an event: the kind's OWN sound for a cell its data json leaves empty (the data's own
##     sound always wins; a family sound of Run 60 or the R53 bank gives way to the kind's own). Bosses by name (Rimefang).
##   * "ui": the frame's new sounds (SKIP ROOM, the death card's entries, the CHEATS / LAB toggle, SAVED): R61Sfx.ui(&"ui_skip_room").
## Every sound goes out through R60Sfx (its pool, its gate: voices <= 2 per event, gap_ms, max_live 4 for the whole layer), so Run 60's caps hold.
## R61 SFX extends the R60 layer: it sounds only while R60 SFX is ON too. Row OFF: every call returns false at once, nothing is logged or made.

const DATA_PATH: String = "res://data/audio/r61_sfx.json"

static var _data: Dictionary = {}
static var _loaded: bool = false
static var data_override: Dictionary = {}  ## tests: a table instead of the file
static var log: Array[Dictionary] = []  ## {id, kind, what, tick}: every request this layer accepted (tests, the renders' per-kind table)
const LOG_MAX: int = 400


static func on() -> bool:
	return R61Scope.sfx() and R60Scope.sfx()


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


## The event the table names for a kind's `what` (tell, attack, hurt, die); &"" when none.
static func enemy_event(kind: StringName, what: StringName) -> StringName:
	var k: Dictionary = ((data().get("enemies", {}) as Dictionary).get(String(kind), {})) as Dictionary
	return StringName(String(k.get(String(what), "")))


## True when this layer owns the kind's `what`: the row is ON, the table names one, and the enemy's data names no sound for it or only a
## GENERIC one shared by every kind (table "generic": the plain `enemy_die`): a kind's own data sound always wins.
static func covers(en: Node, what: StringName) -> bool:
	if not on() or en == null:
		return false
	var kind: Variant = en.get(&"enemy_id")
	if kind == null or enemy_event(StringName(String(kind)), what) == &"":
		return false
	var d: Variant = en.get(&"data")
	var named: String = String(((d as Dictionary).get("sounds", {}) as Dictionary).get(String(what), "")) if d is Dictionary else ""
	if named == "" or (data().get("generic", ["enemy_die"]) as Array).has(named):
		return true
	# GG's own ElevenLabs set (the kind's line says "over_data": true): his tell / attack / death win over a shared data sound, never over a LOCKED one
	var k: Dictionary = ((data().get("enemies", {}) as Dictionary).get(String(kind), {})) as Dictionary
	return bool(k.get("over_data", false)) and not locked(named)


static var _locks: Dictionary = {}


## A sound GG approved by ear (data/gg_locks.json "sounds"): never replaced.
static func locked(id: String) -> bool:
	if _locks.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/gg_locks.json")) if FileAccess.file_exists("res://data/gg_locks.json") else null
		_locks = ((v as Dictionary).get("sounds", {}) as Dictionary) if v is Dictionary else {"_none": true}
	return _locks.has(id)


## IchorEnemy.play_sound's hunk (tell, attack, die) and R60SfxHost (hurt): plays the kind's own sound. True when this layer owns the cell
## (then nothing else sounds for it, even when the gate held this one back).
static func enemy_sound(en: Node, what: StringName) -> bool:
	if not covers(en, what):
		return false
	var kind: StringName = StringName(String(en.get(&"enemy_id")))
	play(enemy_event(kind, what), kind, what)
	return true


## A boss by name (data "bosses" "<boss>", else "enemies"): intro, the signature strikes, rage, die (GG's set), Rimefang's tell and her other strikes
## (this run's takes), "all" name_card / boom. `extra_db` (the boom after a spare: -8). From R60SfxHost's watches.
static func boss(name: StringName, what: StringName, extra_db: float = 0.0) -> bool:
	if not on():
		return false
	var ev: StringName = boss_event(name, what)
	return ev != &"" and play(ev, name, what, extra_db)


static func boss_event(name: StringName, what: StringName) -> StringName:
	var b: Dictionary = ((data().get("bosses", {}) as Dictionary).get(String(name), {})) as Dictionary
	if b.has(String(what)):
		return StringName(String(b[String(what)]))
	return enemy_event(name, what)


## A Run 60 event's extra gain with this row ON (data "r60_gain": the yard's lamps, gates, Seren's blows, the class picks; each capped so its
## loudest take peaks <= -1 dBFS). 0 with the row OFF: Run 60 exactly.
static func r60_gain(id: StringName) -> float:
	if not on():
		return 0.0
	return float((data().get("r60_gain", {}) as Dictionary).get(String(id), 0.0))


## The hero's own moments with no sound of their own before (data "hero": level_up, death_fall).
static func hero(what: StringName) -> bool:
	if not on():
		return false
	var ev: String = String((data().get("hero", {}) as Dictionary).get(String(what), ""))
	return ev != "" and play(StringName(ev), &"hero", what)


## The length (s) of an event's first take (the boom waits for the death to end).
static func event_len(id: StringName) -> float:
	var files: Array = event(id).get("files", []) as Array
	if files.is_empty() or not ResourceLoader.exists(String(files[0])):
		return 0.0
	var st: AudioStream = load(String(files[0])) as AudioStream
	return st.get_length() if st != null else 0.0


## The frame's sounds (data "ui"): the menus call R61Sfx.ui(&"ui_skip_room") in one marked line.
static func ui(id: StringName) -> bool:
	if not on():
		return false
	var ev: String = String((data().get("ui", {}) as Dictionary).get(String(id), ""))
	return ev != "" and play(StringName(ev), &"ui", id)


static func play(id: StringName, kind: StringName = &"", what: StringName = &"", extra_db: float = 0.0) -> bool:
	if not on():
		return false
	var e: Dictionary = event(id)
	if e.is_empty():
		return false
	var went: bool = R60Sfx.play_e(id, e, 0.0, extra_db)
	log.append({"id": String(id), "kind": String(kind), "what": String(what), "tick": R60Sfx.now(), "went": went})
	if log.size() > LOG_MAX:
		log.pop_front()
	return went


## True when this layer was asked for the kind's `what` in the last `ticks` ticks (the death's two paths never sound twice).
static func asked_recently(kind: StringName, what: StringName, ticks: int) -> bool:
	var t: int = R60Sfx.now()
	for i: int in range(log.size() - 1, maxi(-1, log.size() - 12), -1):
		var e: Dictionary = log[i]
		if String(e["kind"]) == String(kind) and String(e["what"]) == String(what) and t - int(e["tick"]) <= ticks:
			return true
	return false


static func reset_for_test() -> void:
	log.clear()
	data_override = {}
	_loaded = false
	_data = {}
