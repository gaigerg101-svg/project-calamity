class_name R53Sound
extends RefCounted
## Run 53 lane A (owner; the lead wrote the stub): the NEW one-shots of R53 AUDIO (data/audio_r53/bank.json: footsteps per surface, the hit
## material layers, the living world's sounds), their voice gate and their own small player pool. Acts only inside R53Scope.audio() (a Snow room
## or a Wasteland place with F2 MUSIC > R53 AUDIO on); everywhere else nothing here is called and Run 52's sound is untouched.
##   * hit layering: HitFeedback.apply calls on_hit() once per landed hit, after Run 52's own hurt sound: a hero blow on an enemy adds ONE
##     material layer (ice, wood, stone, hide, tin, spirit; the victim's kind -> bank "materials"), pitch +/-2 semitones (+/-1 on a heavy
##     blow), volume +/-2 dB, under the locked hit sounds (bank db);
##   * footsteps: SoundCues asks claims(id) for foot_<surface>; the Snow's colliders carry surface meta (R53Surfaces), so foot_snow / foot_ice /
##     foot_wood play here; stone (and every locked id) stays SoundCues' own, unchanged;
##   * the gate (CLAUDE.md sound rule, REDTEAM 6): at most 2 voices of one sound, a minimum gap per sound (footsteps 120 ms, everything else
##     >= 300 ms: nothing over ~3 a second but footsteps), and at most MAX_LIVE one-shots of this file live at once.
## A locked id (data/gg_locks.json "sounds") is never in the bank (tests/r53_a_sound_test.gd); nothing here re-pitches or replaces one.

const BANK_PATH: String = "res://data/audio_r53/bank.json"
const VOICE_CAP: int = 2  ## per sound (CLAUDE.md: <= 2 voices)
const MAX_LIVE: int = 4  ## this file's one-shots live at once (REDTEAM 6: no more than 4 one-shots)
const DEFAULT_GAP_MS: int = 300  ## about 3 a second
const VICTIM_GAP_F: int = 3  ## one material layer per target per 0.05 s (AUDIO.md voices)
const LOG_MAX: int = 200

static var _bank: Dictionary = {}
static var _loaded: bool = false
static var _voices: Dictionary = {}  ## key -> Array of end ticks of its voices sounding
static var _last: Dictionary = {}  ## key -> tick of its last start
static var _cursor: Dictionary = {}  ## id -> index of the file played last (never the same file twice in a row)
static var _victim_tick: Dictionary = {}  ## victim instance id -> tick of its last layer
static var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


# R63S begin
## Run 63 S (the lead 05:00: an object static read as null mid-run in a no-god walk): the RNG through this getter, made again if ever null.
static func _rngx() -> RandomNumberGenerator:
	if _rng == null:
		_rng = RandomNumberGenerator.new()
	return _rng
# R63S end
static var _pool: Array = []  ## untyped: a freed host leaves freed players here
static var clock_override: int = -1  ## tests: the tick instead of the physics frame count
static var bank_override: Dictionary = {}  ## tests: a bank instead of the file
static var log: Array[Dictionary] = []  ## {id, file, db, pitch, tick} every play that went out (tests, the render's voice log)
static var dropped: Array[Dictionary] = []  ## {id, tick, why} plays the gate refused
static var hit_log: Array[Dictionary] = []  ## {victim, material, id, heavy, tick, played} every layer on_hit asked for


static func bank() -> Dictionary:
	if not bank_override.is_empty():
		return bank_override
	if not _loaded:
		_loaded = true
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(BANK_PATH)) if FileAccess.file_exists(BANK_PATH) else null
		_bank = v as Dictionary if v is Dictionary else {}
	return _bank


static func sound(id: StringName) -> Dictionary:
	return ((bank().get("sounds", {}) as Dictionary).get(String(id), {})) as Dictionary


static func now() -> int:
	return clock_override if clock_override >= 0 else Engine.get_physics_frames()


## True when this file plays `id` here (SoundCues asks for the foot_<surface> ids): R53 AUDIO acts here and the bank has it.
static func claims(id: StringName) -> bool:
	if not String(id).begins_with("foot_"):
		return false
	if sound(id).is_empty():
		return false
	return R53Scope.audio()


## The layers SoundCues.id_layers reports for a claimed id: non-empty, so HeroCombat's "no stream yet: stone" fallback keeps the surface.
static func foot_layers(id: StringName) -> Array:
	var s: Dictionary = sound(id)
	var names: Array = []
	for f: Variant in (s.get("files", []) as Array):
		names.append(String(f).get_file().get_basename())
	return [{"files": names, "db": float(s.get("db", -12.0)), "r53": true}]


## Tests: forget every voice, gap, log and cursor.
static func reset_for_test() -> void:
	_voices.clear()
	_last.clear()
	_cursor.clear()
	_victim_tick.clear()
	log.clear()
	dropped.clear()
	hit_log.clear()
	clock_override = -1
	bank_override = {}
	_loaded = false
	_rngx().seed = 53


## Live one-shots of this file right now (every key).
static func live_count() -> int:
	var t: int = now()
	var n: int = 0
	for k: Variant in _voices.keys():
		for e: Variant in (_voices[k] as Array):
			if int(e) > t:
				n += 1
	return n


## The gate: true when a new voice of `key` may start now (and books it for `length_s`). Refuses a third voice of one sound, a start inside the
## sound's minimum gap, and a fifth live one-shot of this file.
static func gate(key: String, length_s: float, max_voices: int, gap_ms: int) -> bool:
	var t: int = now()
	var live: Array = []
	for e: Variant in (_voices.get(key, []) as Array):
		if int(e) > t:
			live.append(e)
	var why: String = ""
	var gap_f: int = ceili(float(maxi(0, gap_ms)) * 60.0 / 1000.0)
	if _last.has(key) and t - int(_last[key]) < gap_f:
		why = "gap"
	elif live.size() >= mini(max_voices, VOICE_CAP):
		why = "voices"
	elif live_count() >= MAX_LIVE:
		why = "live"
	if why != "":
		_voices[key] = live
		dropped.append({"id": key, "tick": t, "why": why})
		if dropped.size() > LOG_MAX:
			dropped.pop_front()
		return false
	live.append(t + maxi(1, ceili(length_s * 60.0)))
	_voices[key] = live
	_last[key] = t
	return true


## Next file of the sound's pool (round robin from a random start; never the same file twice in a row).
static func pick(id: StringName) -> String:
	var files: Array = sound(id).get("files", []) as Array
	if files.is_empty():
		return ""
	var i: int = 0
	if files.size() > 1:
		if _cursor.has(id):
			i = (int(_cursor[id]) + 1 + _rngx().randi() % (files.size() - 1)) % files.size()
		else:
			i = _rngx().randi() % files.size()
	_cursor[id] = i
	return String(files[i])


## Plays one NEW sound of the bank. opts: heavy (bool: the narrower pitch range), db (extra dB), host (Node for the player). True when it went out.
static func play(tree: SceneTree, id: StringName, opts: Dictionary = {}) -> bool:
	# R63S begin
	if R63Sfx.takes_foot(id):
		return true  # Run 63 S (SOUND > R63 SFX, GG: "fix snow walking effect"): GG's el63 snow step / landing play instead (R60SfxHost, Events.hero_footstep)
	# R63S end
	var s: Dictionary = sound(id)
	if s.is_empty():
		return false
	var file: String = pick(id)
	if file == "":
		return false
	var st: float = float(s.get("heavy_pitch_st", 1.0)) if bool(opts.get("heavy", false)) else float(s.get("pitch_st", 1.0))
	var pitch: float = pow(2.0, _rngx().randf_range(-st, st) / 12.0)
	var vr: float = float(s.get("vol_db", 2.0))
	var gain: float = float(s.get("db", -12.0)) + _rngx().randf_range(-vr, vr) + float(opts.get("db", 0.0))
	var stream: AudioStream = load(file) as AudioStream if ResourceLoader.exists(file) else null
	var length: float = stream.get_length() / maxf(pitch, 0.25) if stream != null else 0.3
	if not gate(String(id), length, int(s.get("max_voices", VOICE_CAP)), int(s.get("gap_ms", DEFAULT_GAP_MS))):
		return false
	log.append({"id": id, "file": file.get_file(), "db": snappedf(gain, 0.01), "pitch": snappedf(pitch, 0.0001), "tick": now()})
	if log.size() > LOG_MAX:
		log.pop_front()
	if stream == null or tree == null:
		return true
	var p: AudioStreamPlayer = _take_player(tree, opts.get("host", null) as Node)
	if p == null:
		return true
	p.bus = StringName(String(s.get("bus", "SFX")))
	p.stream = stream
	p.volume_db = gain
	p.pitch_scale = clampf(pitch, 0.25, 4.0)
	p.play()
	return true


static func _take_player(tree: SceneTree, host: Node) -> AudioStreamPlayer:
	var live: Array = []
	for q: Variant in _pool:
		if is_instance_valid(q) and (q as Node).is_inside_tree():
			live.append(q)
	_pool = live
	for q: Variant in _pool:
		if not (q as AudioStreamPlayer).playing:
			return q as AudioStreamPlayer
	if _pool.size() >= MAX_LIVE:  # every player busy: the oldest sound is cut (the gate already refuses a fifth booked voice)
		var oldest: AudioStreamPlayer = _pool.pop_front() as AudioStreamPlayer
		_pool.append(oldest)
		oldest.stop()
		return oldest
	var parent: Node = host if host != null and host.is_inside_tree() else tree.root.get_node_or_null(^"R53Ambience")
	if parent == null:
		parent = FxSpawner.fx_root(tree)
	if parent == null:
		return null
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.name = "R53Shot%d" % _pool.size()
	p.finished.connect(func() -> void: p.stream = null)
	p.tree_exiting.connect(func() -> void:
		p.stop()
		p.stream = null)
	parent.add_child(p)
	_pool.append(p)
	return p


## Players of this file sounding now (the render's voice log).
static func players_playing() -> int:
	var n: int = 0
	for q: Variant in _pool:
		if is_instance_valid(q) and (q as AudioStreamPlayer).playing:
			n += 1
	return n


## The material of a victim: its meta "r53_material", else the bank's "materials" by its scene file's name (frozen_pilgrim ...), else the bank's
## "default_material".
static func material_of(victim: Node) -> String:
	if victim == null:
		return ""
	if victim.has_meta(&"r53_material"):
		return String(victim.get_meta(&"r53_material"))
	var mats: Dictionary = bank().get("materials", {}) as Dictionary
	var key: String = victim.scene_file_path.get_file().get_basename()
	if key == "" and victim.get_script() != null:
		key = (victim.get_script() as Script).resource_path.get_file().get_basename()
	if mats.has(key):
		return String(mats[key])
	return String(bank().get("default_material", "hide"))


## Run 53 lane A (REDTEAM 2): ONE material layer per landed hero blow on an enemy, under Run 52's own hurt sound. HitFeedback.apply calls this
## inside R53Scope.audio() only. `row` is HitFeedback's log row: the layer played is written to row["r53_layer"].
static func on_hit(tree: SceneTree, victim: Node, info: HitInfo, row: Dictionary) -> void:
	if victim == null or info == null or info.team != &"hero" or victim is Hero:
		return
	var key: int = victim.get_instance_id()
	var t: int = now()
	if _victim_tick.has(key) and t - int(_victim_tick[key]) < VICTIM_GAP_F:
		return
	_victim_tick[key] = t
	var mat: String = material_of(victim)
	if mat == "":
		return
	var id: StringName = StringName("hit_" + mat)
	var dealt: int = int(row.get("damage", info.damage))
	var heavy: bool = info.crit or HitFeedback.band(dealt, info.crit) >= 2 or info.tier == Impact.FINISHER or info.tier == Impact.SPECIAL
	var went: bool = play(tree, id, {"heavy": heavy})
	hit_log.append({"victim": String(victim.name), "material": mat, "id": id, "heavy": heavy, "tick": t, "played": went})
	if hit_log.size() > LOG_MAX:
		hit_log.pop_front()
	if went:
		row["r53_layer"] = id
	if heavy and tree != null:
		var amb: Node = tree.root.get_node_or_null(^"R53Ambience")
		if amb != null and amb.has_method(&"duck"):
			amb.call(&"duck")  # the one music duck (AUDIO.md: -3..-6 dB, ~17 ms attack, 600 ms release), only on a heavy blow


## Run 53 lane A (SOUND_MAP gap 1): an enemy whose data names no sound for `what` (the Snow kinds' tells, the Bell's toll) plays the bank's
## "enemy_sounds"[enemy_id][what] instead; nothing for a kind or an event the bank does not list. IchorEnemy.play_sound asks inside R53Scope.audio().
static func enemy_sound(tree: SceneTree, _enemy: Node, enemy_id: StringName, what: StringName) -> bool:
	var row: Variant = (bank().get("enemy_sounds", {}) as Dictionary).get(String(enemy_id), null)
	if not row is Dictionary:
		return false
	var id: String = String((row as Dictionary).get(String(what), ""))
	if id == "":
		return false
	return play(tree, StringName(id))


## The body he stands on: the slide collision with a floor normal, else a ray 8 px down from his feet (a flat run can leave no floor collision
## in the slide: Run 52's HeroCombat then hears stone; 5 of 6 run steps on the Waystation's snow did, R53 probe 00:33).
static func floor_body(h: Node2D) -> Object:
	if h == null or not h.is_inside_tree():
		return null
	if h is CharacterBody2D:
		var cb: CharacterBody2D = h as CharacterBody2D
		for i: int in cb.get_slide_collision_count():
			var c: KinematicCollision2D = cb.get_slide_collision(i)
			if c.get_normal().y < -0.5 and c.get_collider() is Object:
				return c.get_collider()
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(h.global_position + Vector2(0.0, -2.0), h.global_position + Vector2(0.0, 8.0),
		Actor.L_WORLD | Actor.L_ONEWAY)
	if h is CollisionObject2D:
		q.exclude = [(h as CollisionObject2D).get_rid()]
	return h.get_world_2d().direct_space_state.intersect_ray(q).get("collider", null) as Object


## The step a Snow floor really asks for when SoundCues was told foot_stone (no floor in his slide): foot_<the floor's surface meta> when this
## file has it, else &"" (stone: the locked step plays as always).
static func foot_for_floor(tree: SceneTree) -> StringName:
	var cs: Node = tree.current_scene if tree != null else null
	if cs == null or not "hero" in cs:
		return &""
	var b: Object = floor_body(cs.get("hero") as Node2D)
	if b == null or not b.has_meta(&"surface"):
		return &""
	var id: StringName = StringName("foot_" + String(b.get_meta(&"surface")))
	return id if claims(id) else &""

