class_name SoundCues
extends RefCounted
## Night 02 S1: the sound events of the night's features. A cue is a few layers of sounds that already exist (audio/sfx, audio/stingers);
## each layer has its own gain and pitch. Every cue has an F2 volume row in the SOUND tab (0 = off) and one switch for all of them.
##
##   SoundCues.play(get_tree(), &"parry_gold")
##
## The layers go through MoveRunner.play_sfx (the pooled SFX players). A cue that is asked for is always logged in `log` first, so a headless
## run (no sound) still shows which cue was requested; `layers_for(id)` says which files it would play.

const TAB: String = "SOUND"
const LOG_MAX: int = 200
static var log: Array[StringName] = []  ## the last cues asked for, oldest first (tests read it)

## id -> {row (the F2 volume row), label, desc, default (volume %), layers [{id, db, pitch}], unless (stems that replace it),
## old (true: this sound existed before Night 02, so the NEW SOUNDS switch does not mute it)}.
## The layers' ids are bare file names found by MoveRunner.sfx_path.
const EVENTS: Dictionary = {
	# A perfect parry is the move's own clink (AttackData.parry_sfx: the block chip) + a bright crack + a glass stinger on top.
	# If the ElevenLabs gold sting is ever dropped into audio/sfx (HeroCombat.PARRY_SFX), that one plays alone.
	&"parry_gold": {
		"row": &"snd_parry", "label": "PERFECT PARRY", "desc": "the bright metal sting on a perfect parry (0 = off)", "default": 100.0,
		"layers": [
			{"id": &"layer_transient_crack_01", "db": -2.0, "pitch": 1.3},
			{"id": &"impactGlass_heavy_001", "db": -4.0, "pitch": 1.0},
		],
		"unless": [&"parry_gold_sting", &"parry_clang", &"sfx_parry_gold"],
	},
	# The late parry stays the block chip: the half-block is a dull sound next to the gold one.
	&"parry_late": {
		"row": &"snd_parry_late", "label": "LATE PARRY", "desc": "the block chip on a late parry (0 = off)", "default": 100.0, "old": true,
		"layers": [{"id": &"sfx_block_chip_01", "db": 0.0, "pitch": 1.0}],
	},
	# The right-click specials: each school has its own swing_heavy pitch and a low layer, on top of the move's own swing and hit sounds.
	&"special_ferrum": {
		"row": &"snd_special", "label": "SPECIAL CAST", "desc": "the sound when a right-click special starts (0 = off)", "default": 70.0,
		"layers": [
			{"id": &"sfx_swing_heavy_02", "db": 0.0, "pitch": 0.9},
			{"id": &"layer_body_thump_01", "db": -9.0, "pitch": 1.0},
		],
	},
	&"special_arcanum": {
		"row": &"snd_special", "label": "SPECIAL CAST", "desc": "the sound when a right-click special starts (0 = off)", "default": 70.0,
		"layers": [
			{"id": &"sfx_swing_heavy_01", "db": 0.0, "pitch": 1.25},
			{"id": &"layer_transient_crack_01", "db": -9.0, "pitch": 0.8},
		],
	},
	&"special_sagitta": {
		"row": &"snd_special", "label": "SPECIAL CAST", "desc": "the sound when a right-click special starts (0 = off)", "default": 70.0,
		"layers": [{"id": &"sfx_swing_heavy_02", "db": 0.0, "pitch": 1.15}],
	},
	&"special_umbra": {
		"row": &"snd_special", "label": "SPECIAL CAST", "desc": "the sound when a right-click special starts (0 = off)", "default": 70.0,
		"layers": [
			{"id": &"sfx_swing_heavy_01", "db": 0.0, "pitch": 0.85},
			{"id": &"layer_transient_crack_01", "db": -12.0, "pitch": 0.7},
		],
	},
	# Run 04B B1: the hit sound SLOT of every impact tier (V3_NEXT_COMBAT_FEEL.md). Each recipe plays on the contact frame, in the same tick as
	# the hit-stop (Impact.play_hit). Today's sounds fill every slot (the old sfx_hit files, plus the body thump and the transient crack for the
	# heavier tiers); session B-s3 swaps the layers for the layered Pixel Combat recipes. All of them share the HIT SOUND row.
	&"ferrum_hit_1": {
		"row": &"snd_hit", "label": "HIT SOUND", "desc": "the sound a landed hit makes, every weapon and tier (0 = off)", "default": 100.0, "old": true,
		"layers": [{"id": &"sfx_hit_light_01", "db": 0.0, "pitch": 1.0}],
	},
	&"ferrum_hit_2": {
		"row": &"snd_hit", "label": "HIT SOUND", "desc": "", "default": 100.0, "old": true,
		"layers": [{"id": &"sfx_hit_light_01", "db": 0.0, "pitch": 0.9}, {"id": &"layer_body_thump_01", "db": -14.0, "pitch": 1.0}],
	},
	&"ferrum_hit_3_finisher": {
		"row": &"snd_hit", "label": "HIT SOUND", "desc": "", "default": 100.0, "old": true,
		"layers": [{"id": &"sfx_hit_medium_01", "db": 0.0, "pitch": 0.95}, {"id": &"layer_body_thump_01", "db": -6.0, "pitch": 0.9},
			{"id": &"layer_transient_crack_01", "db": -12.0, "pitch": 0.8}],
	},
	&"dagger_hit": {
		"row": &"snd_hit", "label": "HIT SOUND", "desc": "", "default": 100.0, "old": true,
		"layers": [{"id": &"sfx_hit_light_01", "db": 0.0, "pitch": 1.15}],
	},
	&"dagger_hit_3": {
		"row": &"snd_hit", "label": "HIT SOUND", "desc": "", "default": 100.0, "old": true,
		"layers": [{"id": &"sfx_hit_medium_01", "db": 0.0, "pitch": 1.1}, {"id": &"layer_transient_crack_01", "db": -9.0, "pitch": 1.0}],
	},
	&"arcanum_impact": {
		"row": &"snd_hit", "label": "HIT SOUND", "desc": "", "default": 100.0, "old": true,
		"layers": [{"id": &"sfx_hit_light_01", "db": 0.0, "pitch": 1.25}],
	},
	&"bow_hit": {
		"row": &"snd_hit", "label": "HIT SOUND", "desc": "", "default": 100.0, "old": true,
		"layers": [{"id": &"sfx_hit_light_01", "db": 0.0, "pitch": 0.95}],
	},
	&"ferrum_dash_slash_hit": {
		"row": &"snd_hit", "label": "HIT SOUND", "desc": "", "default": 100.0, "old": true,
		"layers": [{"id": &"sfx_hit_medium_02", "db": 0.0, "pitch": 0.9}, {"id": &"layer_body_thump_01", "db": -4.0, "pitch": 0.85},
			{"id": &"layer_transient_crack_01", "db": -8.0, "pitch": 0.9}],
	},
	&"bow_plasma_charged": {
		"row": &"snd_hit", "label": "HIT SOUND", "desc": "", "default": 100.0, "old": true,
		"layers": [{"id": &"sfx_hit_medium_01", "db": 0.0, "pitch": 1.1}, {"id": &"layer_transient_crack_01", "db": -8.0, "pitch": 1.2},
			{"id": &"layer_body_thump_01", "db": -10.0, "pitch": 1.0}],
	},
	&"arcanum_sigil_burst": {
		"row": &"snd_hit", "label": "HIT SOUND", "desc": "", "default": 100.0, "old": true,
		"layers": [{"id": &"sfx_hit_medium_01", "db": 0.0, "pitch": 0.9}, {"id": &"layer_body_thump_01", "db": -6.0, "pitch": 0.8},
			{"id": &"layer_transient_crack_01", "db": -10.0, "pitch": 1.1}],
	},
	&"arcanum_beam_hit": {
		"row": &"snd_hit", "label": "HIT SOUND", "desc": "", "default": 100.0, "old": true,
		"layers": [{"id": &"sfx_hit_medium_01", "db": 0.0, "pitch": 1.05}, {"id": &"layer_transient_crack_01", "db": -10.0, "pitch": 1.3}],
	},
	&"umbra_blink_hit": {
		"row": &"snd_hit", "label": "HIT SOUND", "desc": "", "default": 100.0, "old": true,
		"layers": [{"id": &"sfx_hit_medium_02", "db": 0.0, "pitch": 1.05}, {"id": &"layer_transient_crack_01", "db": -8.0, "pitch": 1.1},
			{"id": &"layer_body_thump_01", "db": -10.0, "pitch": 1.0}],
	},
	# The boss stagger sting (plan contract id; lane C calls it through Poise): a low crack and thump when a boss's poise breaks.
	&"boss_stagger_sting": {
		"row": &"snd_stagger", "label": "BOSS STAGGER", "desc": "the sting when a boss's poise breaks (0 = off)", "default": 90.0,
		"layers": [{"id": &"layer_transient_crack_01", "db": -2.0, "pitch": 0.6}, {"id": &"layer_body_thump_01", "db": -3.0, "pitch": 0.7},
			{"id": &"impactPlate_heavy_004", "db": -8.0, "pitch": 0.8}],
	},
	# The hero takes damage (a boss blow, a pillar): the hurt thud on top of the blow's own hit sound. Nothing played here before.
	&"hero_hurt": {
		"row": &"snd_hurt", "label": "HERO HURT", "desc": "the thud when the hero takes damage (0 = off)", "default": 80.0,
		"layers": [{"id": &"sfx_player_hurt_01", "db": 0.0, "pitch": 1.0}],
	},
	# The boss name card: one heavy plate stinger.
	&"name_card": {
		"row": &"snd_card", "label": "BOSS NAME CARD", "desc": "the stinger when a boss's name card appears (0 = off)", "default": 60.0,
		"layers": [{"id": &"impactPlate_heavy_004", "db": 0.0, "pitch": 1.0}],
	},
	# The plea answered with a kill: the bell (Kenney, CC0).
	&"plea_toll": {
		"row": &"snd_toll", "label": "PLEA TOLL", "desc": "the bell when the Golem's plea ends in a kill (0 = off)", "default": 100.0,
		"layers": [{"id": &"bell_toll", "db": 0.0, "pitch": 1.0}],
	},
	# Desire's time stop: a bell strike and a low thump as it begins, a lower glass crack as it lets go.
	&"stop_start": {
		"row": &"snd_stop", "label": "TIME STOP", "desc": "the stingers when Desire's time stop starts and ends (0 = off)", "default": 80.0,
		"layers": [
			{"id": &"impactBell_heavy_001", "db": 0.0, "pitch": 1.0},
			{"id": &"layer_body_thump_01", "db": -6.0, "pitch": 0.8},
		],
	},
	&"stop_end": {
		"row": &"snd_stop", "label": "TIME STOP", "desc": "the stingers when Desire's time stop starts and ends (0 = off)", "default": 80.0,
		"layers": [{"id": &"impactGlass_heavy_001", "db": -4.0, "pitch": 0.75}],
	},
}


## The F2 rows of the cues (once per row id: the special and time stop cues share one row) and the switch for all of them.
static func register_f2() -> void:
	F2Tunables.add_number(TAB, &"snd_attack", "ATTACK SOUNDS (%)", "swing and hit sounds played from the attack event tables (Run 05; 0 = off)", 0.0, 100.0, 5.0, 100.0)
	apply_mix(true)
	var seen: Dictionary = {}
	for id_var: Variant in EVENTS.keys():
		var def: Dictionary = EVENTS[id_var]
		var row: StringName = def["row"]
		if seen.has(row):
			continue
		seen[row] = true
		F2Tunables.add_number(TAB, row, String(def["label"]) + " (%)", String(def["desc"]), 0.0, 100.0, 5.0, float(def["default"]))
	hook_events()


## Run 10 contract 5: the new events other lanes emit get their sound here (each silent until data/sfx_map.json gives it files):
## Events.greaves_top_speed(true) -> greaves_kick (once, when top speed is reached), Events.warp_out / warp_in -> warp_out / warp_in.
## Lane C plays bow_laser itself (SoundCues.play_id(tree, &"bow_laser")), a layer over the locked heavy release.
const NEW_EVENTS: Array[StringName] = [&"greaves_kick", &"warp_out", &"warp_in", &"bow_laser"]


static func hook_events() -> void:
	if not Events.greaves_top_speed.is_connected(_on_greaves_top_speed):
		Events.greaves_top_speed.connect(_on_greaves_top_speed)
	if not Events.warp_out.is_connected(_on_warp_out):
		Events.warp_out.connect(_on_warp_out)
	if not Events.warp_in.is_connected(_on_warp_in):
		Events.warp_in.connect(_on_warp_in)


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func _on_greaves_top_speed(on: bool) -> void:
	if on:
		play_id(_tree(), &"greaves_kick")


static func _on_warp_out(_pos: Vector2, _dir: Vector2) -> void:
	play_id(_tree(), &"warp_out")


static func _on_warp_in(_pos: Vector2) -> void:
	play_id(_tree(), &"warp_in")


static func has_event(id: StringName) -> bool:
	return EVENTS.has(id) or _is_proj(id)


## Lane C's projectile ids (proj_flight_<kind>, proj_impact_<kind>) live in the registry (data/attack_sounds.json) but are asked for through
## has_event / layers_for / volume / play (ProjectileMotion), so those four answer for them too: no EVENTS entry and no extra F2 row
## (the flight loop and the impact follow the one ATTACK SOUNDS row).
static func _is_proj(id: StringName) -> bool:
	var s: String = String(id)
	return (s.begins_with("proj_flight_") or s.begins_with("proj_impact_")) and _registry().has(s)


## The layers a cue plays: [{id, db, pitch}] ([] for an unknown cue).
static func layers_for(id: StringName) -> Array:
	if _is_proj(id):
		var picked: Array = []  # [{id: a bare file name, db, pitch}], one file per layer, round robin, pitch +/- 5 %
		var layers: Array = id_layers(id)
		for i: int in layers.size():
			var layer: Dictionary = layers[i]
			var f: String = pick_file(layer.get("files", []), "%s#%d" % [id, i])
			if f != "":
				var pv: float = pitch_variation()
				picked.append({"id": StringName(f), "db": float(layer.get("db", 0.0)), "pitch": 1.0 + _rngx().randf_range(-pv, pv), "loop": bool(layer.get("loop", false))})
		return picked
	if not EVENTS.has(id):
		return []
	var def: Dictionary = EVENTS[id]
	return def["layers"]


## The cue's volume as a fraction (its F2 row / 100; 0 when "NEW SOUNDS" is off).
static func volume(id: StringName) -> float:
	if _is_proj(id):
		return clampf(F2Tunables.get_f(&"snd_attack", 100.0) / 100.0, 0.0, 1.0)
	if not EVENTS.has(id):
		return 0.0
	var def: Dictionary = EVENTS[id]
	return clampf(F2Tunables.get_f(def["row"], float(def["default"])) / 100.0, 0.0, 1.0)


## True when a real recorded sound has been dropped in for this cue (its "unless" stems exist in audio/sfx): the stand-in layers stay silent.
static func replaced(id: StringName) -> bool:
	if not EVENTS.has(id):
		return false
	var def: Dictionary = EVENTS[id]
	for stem_var: Variant in (def.get("unless", []) as Array):
		if MoveRunner.sfx_path(stem_var as StringName) != "":
			return true
	return false


static func play(tree: SceneTree, id: StringName) -> void:
	var to: StringName = alias_of(id)
	if to != id:  # Run 09 C5: GG picked a new sound for this job (data/sfx_map.json "replaces"); the cue's own F2 rows still set its volume
		var v: float = volume(id)
		if v <= 0.001:
			log.append(id)
			return
		play_id(tree, id, linear_to_db(v))
		return
	if _is_proj(id):
		play_id(tree, id)
		return
	if not EVENTS.has(id):
		return
	log.append(id)
	if log.size() > LOG_MAX:
		log.pop_front()
	var vol: float = volume(id)
	if vol <= 0.001 or tree == null or replaced(id):
		return
	MoveRunner.sfx_tag = String(id)  # Run 10: the voice gate counts the cue, not each layer
	for layer_var: Variant in layers_for(id):
		var layer: Dictionary = layer_var
		MoveRunner.play_sfx(tree, layer["id"], float(layer["db"]) + linear_to_db(vol), float(layer["pitch"]))
	MoveRunner.sfx_tag = ""


# ------------------------------------------------------------------ Run 05 B4: sounds by id, on the frame
## data/attack_sounds.json (written by the sound pick, see audio/sfx/PICKS.md): id -> {layers: [{files: [bare file names], db}]}. A layer plays ONE of its files,
## round robin (never the same file twice in a row), pitch +/- 5% (config sound.pitch_var), gain = the layer's db + the event's db. An attack's `events` table
## names these ids (whoosh_<attack_id> on the smear frame, hit_<attack_id> when the blow connects, about 8 dB over the swing). Lane A's `<id>_pl` twins use the
## base ids. An id with no entry or no stream stays silent (it is still logged).
const REGISTRY_PATH: String = "res://data/attack_sounds.json"
const MAP_PATH: String = "res://data/sfx_map.json"  ## Run 09 C5: the event map (lane C); an event with files here wins over the registry
## Ids other lanes call (V3_RUN_05_PLAN.md contracts); registered here so a call never fails. They stay silent until a stream is picked for them.
const SURFACES: Array[String] = ["stone", "dirt", "wood", "metal", "grass", "water"]
const PROJ_KINDS: Array[String] = ["bolt", "missile", "chain", "arrow", "plasma"]
const ID_LOG_MAX: int = 200
static var id_log: Array[Dictionary] = []  ## {id, files, db, tick}: the last sounds played by id (tests read it; a headless run plays nothing)
static var _reg: Dictionary = {}
static var _reg_loaded: bool = false
static var _cursor: Dictionary = {}  ## pool key -> index of the file played last
static var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


# R63S begin
## Run 63 S (the lead 05:00, W's no-god walk: 30 x "Cannot call method 'randi' on a null value" here): the RNG read through this getter, made again if a run ever
## finds the static null (an object static read as null while this file's literal statics were fine): a footstep never errors.
static func _rngx() -> RandomNumberGenerator:
	if _rng == null:
		_rng = RandomNumberGenerator.new()
	return _rng
# R63S end


static func _registry() -> Dictionary:
	if not _reg_loaded:
		_reg_loaded = true
		_reg = {}
		_map = {}
		_alias = {}
		if FileAccess.file_exists(REGISTRY_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY_PATH))
			if parsed is Dictionary and (parsed as Dictionary).get("sounds", null) is Dictionary:
				_reg = ((parsed as Dictionary)["sounds"] as Dictionary).duplicate()
		if FileAccess.file_exists(MAP_PATH):  # Run 09 C5: events with files win; their "replaces" ids are sent to them
			var pm: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH))
			if pm is Dictionary and (pm as Dictionary).get("events", null) is Dictionary:
				var evs: Dictionary = (pm as Dictionary)["events"]
				for ev: Variant in evs.keys():
					var e: Dictionary = evs[ev] as Dictionary
					var layers: Array = e.get("layers", []) as Array
					if layers.is_empty() or ((layers[0] as Dictionary).get("files", []) as Array).is_empty():
						continue
					_reg[String(ev)] = {"layers": layers}
					_map[String(ev)] = e
					for old: Variant in (e.get("replaces", []) as Array):
						_alias[String(old)] = StringName(String(ev))
	return _reg


static var _map: Dictionary = {}  ## event -> its data/sfx_map.json entry (only events that have files)
static var _alias: Dictionary = {}  ## old id -> the event that replaces it
static var duck_log: Array[Dictionary] = []  ## {id, db, ms, tick} every music dip a big hit asked for (tests, the report)


## Run 09 C5 (brief A4): the tier-up sound grows with the tier: band 1 = tiers 2-3, 2 = 4-5, 3 = 6-7, 4 = tier 8 (each band adds a
## layer and is ~1.5 LU louder; tools/sound/build_tier_bands.py). Lane A's upgrade code can call SoundCues.play_id(tree, tier_up_event(t)).
static func tier_up_event(tier: int) -> StringName:
	var band: int = 1 if tier <= 3 else (2 if tier <= 5 else (3 if tier <= 7 else 4))
	var ev: StringName = StringName("tier_up_b%d" % band)
	return ev if _registry().has(String(ev)) else &"tier_up"


## The event that plays for `id` (itself when nothing replaces it).
static func alias_of(id: StringName) -> StringName:
	_registry()
	return _alias.get(String(id), id)


static func reload_registry() -> void:
	_reg_loaded = false
	_cursor.clear()
	_limits_loaded = false
	_trims_loaded = false


# ------------------------------------------------------------------ Run 10 lane D: voice limits and minimum gaps (rule 2)
## data/sfx_map.json "limits": {"_default": {max_voices, min_gap_ms}, "<id>": {...}} (tools/sound/build_sfx_limits.py writes a row
## for every id). A play of an id is dropped when that id already has `max_voices` sounding, or started less than `min_gap_ms` ago.
## Layers of one id in the same physics tick count as ONE voice (a layered cue). The time base is the 60 Hz physics tick, so tapes
## and live play drop the same plays.
const VOICE_CAP: int = 2  ## no id ever has more voices than this (rule 2)
const DEFAULT_GAP_MS: int = 300  ## about 3 a second
static var _limits: Dictionary = {}
static var _limits_loaded: bool = false
static var _voices: Dictionary = {}  ## key -> Array of end ticks of the voices sounding
static var _last_start: Dictionary = {}  ## key -> physics tick of the last start
static var dropped: Array[Dictionary] = []  ## {key, tick, why} the plays the gate dropped (tests, the report)
static var gate_on: bool = true  ## tests that fire one sound many times in a tick switch it off


static func limits_for(key: String) -> Dictionary:
	if not _limits_loaded:
		_limits_loaded = true
		_limits = {}
		if FileAccess.file_exists(MAP_PATH):
			var pm: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH))
			if pm is Dictionary and (pm as Dictionary).get("limits", null) is Dictionary:
				_limits = ((pm as Dictionary)["limits"] as Dictionary).duplicate()
	var base: Dictionary = _limits.get("_default", {"max_voices": VOICE_CAP, "min_gap_ms": DEFAULT_GAP_MS}) as Dictionary
	var k: String = key.trim_prefix("stem:")
	var row: Dictionary = _limits.get(k, base) as Dictionary
	return {"max_voices": mini(int(row.get("max_voices", base.get("max_voices", VOICE_CAP))), VOICE_CAP),
		"min_gap_ms": int(row.get("min_gap_ms", base.get("min_gap_ms", DEFAULT_GAP_MS)))}


## True when a new voice of `key` may start now (and books it: `length_s` of sound). MoveRunner.play_sfx asks before every play.
static func voice_gate(key: String, length_s: float) -> bool:
	if not gate_on:
		return true
	var now: int = Engine.get_physics_frames()
	var lim: Dictionary = limits_for(key)
	var ends: Array = _voices.get(key, []) as Array
	var live: Array = []
	for e: Variant in ends:
		if int(e) > now:
			live.append(e)
	var end_tick: int = now + maxi(1, ceili(length_s * 60.0))
	if _last_start.has(key) and int(_last_start[key]) == now:  # another layer of the same play
		if not live.is_empty():
			live[live.size() - 1] = maxi(int(live[live.size() - 1]), end_tick)
		_voices[key] = live
		return true
	var gap_f: int = ceili(float(int(lim["min_gap_ms"])) * 60.0 / 1000.0)
	var why: String = ""
	if _last_start.has(key) and now - int(_last_start[key]) < gap_f:
		why = "gap"
	elif live.size() >= int(lim["max_voices"]):
		why = "voices"
	if why != "":
		dropped.append({"key": key, "tick": now, "why": why})
		if dropped.size() > ID_LOG_MAX:
			dropped.pop_front()
		_voices[key] = live
		return false
	live.append(end_tick)
	_voices[key] = live
	_last_start[key] = now
	return true


## F2 SOUND > R10 SOUND MIX: the master bus limiter (default_bus_layout.tres, effect 0) and the voice gate together.
static func apply_mix(on: bool) -> void:
	gate_on = on
	var m: int = AudioServer.get_bus_index(&"Master")
	if m >= 0 and AudioServer.get_bus_effect_count(m) > 0:
		AudioServer.set_bus_effect_enabled(m, 0, on)


## Run 10 lane D: the loudness trim of an id (data/sfx_map.json "trims", tools/sound/loudness_report.py --fix): dB added on top of
## its layers so every id sits within +/- 3 LU of its category. Locked ids never have one. 0 when F2 SOUND > R10 SOUND MIX is OFF.
static var _trims: Dictionary = {}
static var _trims_loaded: bool = false


static func trim_db(id: StringName) -> float:
	if not gate_on:
		return 0.0
	if not _trims_loaded:
		_trims_loaded = true
		if FileAccess.file_exists(MAP_PATH):
			var pm: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH))
			if pm is Dictionary and (pm as Dictionary).get("trims", null) is Dictionary:
				_trims = ((pm as Dictionary)["trims"] as Dictionary).duplicate()
	var row: Variant = _trims.get(String(id), null)
	return float((row as Dictionary).get("db", 0.0)) if row is Dictionary else 0.0


## Tests: forget every voice and gap.
static func reset_voices() -> void:
	_voices.clear()
	_last_start.clear()
	dropped.clear()


## True for an id with an entry in the registry or one of the contract ids (silent until a stream is picked).
static func has_id(id: StringName) -> bool:
	if _registry().has(String(id)):
		return true
	var s: String = String(id)
	if s in ["cloth_jump", "cloth_land"]:
		return true
	for surf: String in SURFACES:
		if s == "foot_" + surf:
			return true
	for k: String in PROJ_KINDS:
		if s == "proj_flight_" + k or s == "proj_impact_" + k:
			return true
	return false


## Every id in the registry (tests walk them: onsets, pools).
static func registered_ids() -> Array:
	return _registry().keys()


## The layers of an id: [{files: Array, db: float}] ([] when it has no entry).
static func id_layers(id: StringName) -> Array:
	# R53 begin
	if R53Sound.claims(id):
		return R53Sound.foot_layers(id)  # Run 53 lane A (F2 MUSIC > R53 AUDIO, Snow only): foot_snow / foot_ice / foot_wood are NEW ids; a locked id is never claimed
	# R53 end
	var e: Variant = _registry().get(String(id), null)
	if e is Dictionary and (e as Dictionary).get("layers", null) is Array:
		return (e as Dictionary)["layers"]
	return []


## Next file of a pool, round robin from a random start: never the same file twice in a row when the pool has two or more.
static func pick_file(files: Array, key: String) -> String:
	if files.is_empty():
		return ""
	if files.size() == 1:
		return String(files[0])
	var i: int = 0
	if _cursor.has(key):
		i = (int(_cursor[key]) + 1) % files.size()
	else:
		i = _rngx().randi() % files.size()
	_cursor[key] = i
	return String(files[i])


static func pitch_variation() -> float:
	return clampf(CombatConfig.get_f("sound", "pitch_var", 0.05), 0.0, 0.2)


## Plays the sound `id` (an attack event). `extra_db` is the event's own gain. Always logged first.
static func play_id(tree: SceneTree, id: StringName, extra_db: float = 0.0) -> void:
	# R53 begin
	if id == &"foot_stone" and R53Scope.audio() and R53Sound.foot_for_floor(tree) != &"":
		id = R53Sound.foot_for_floor(tree)  # Run 53 lane A: a snow / ice / plank floor his slide missed (a flat run): its own step, never stone on snow
	if R53Sound.claims(id):  # Run 53 lane A: a Snow surface's step plays from data/audio_r53/bank.json (its own gate, 2 voices, 120 ms)
		log.append(id)
		if log.size() > LOG_MAX:
			log.pop_front()
		R53Sound.play(tree, id)
		return
	# R53 end
	var from: StringName = id
	id = alias_of(id)
	if from != id:
		log.append(from)  # the old id is still logged (the suites that listen for it), then the event that really plays
	log.append(id)
	if log.size() > LOG_MAX:
		log.pop_front()
	var picked: Array[String] = []
	var pitches: Array[float] = []
	var layers: Array = id_layers(id)
	var vol: float = clampf(F2Tunables.get_f(&"snd_attack", 100.0) / 100.0, 0.0, 1.0)
	for layer_var: Variant in layers:
		var layer: Dictionary = layer_var
		var files: Array = layer.get("files", [])
		var key: String = String(id) + "#" + str(layers.find(layer_var))
		var file: String = pick_file(files, key)
		if file == "":
			continue
		picked.append(file)
		var pv: float = pitch_variation()
		var pitch: float = 1.0 + _rngx().randf_range(-pv, pv)
		var pr: Array = (_map.get(String(id), {}) as Dictionary).get("pitch", []) as Array
		if pr.size() == 2:  # the event's own range from data/sfx_map.json
			pitch = _rngx().randf_range(float(pr[0]), float(pr[1]))
		pitches.append(pitch)
		if vol > 0.001 and tree != null:
			MoveRunner.sfx_tag = String(id)
			MoveRunner.play_sfx(tree, StringName(file), float(layer.get("db", 0.0)) + extra_db + trim_db(id) + linear_to_db(vol), pitch)
			MoveRunner.sfx_tag = ""
	id_log.append({"id": id, "files": picked, "pitches": pitches, "db": extra_db, "tick": Engine.get_physics_frames(), "from": from})
	var me: Dictionary = _map.get(String(id), {}) as Dictionary
	if float(me.get("duck_db", 0.0)) < 0.0 and not picked.is_empty():  # Run 09 C5: a big hit dips the music ~3 dB for ~150 ms
		var ms: int = int(me.get("duck_ms", 150))
		var left: float = db_to_linear(float(me["duck_db"]))
		var mus: Node = tree.root.get_node_or_null(^"Music") if tree != null else null
		if mus != null and mus.has_method(&"duck_hit"):
			mus.call(&"duck_hit", ms, left)
		duck_log.append({"id": id, "db": float(me["duck_db"]), "ms": ms, "tick": Engine.get_physics_frames()})
	if id_log.size() > ID_LOG_MAX:
		id_log.pop_front()
