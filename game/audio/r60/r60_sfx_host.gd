extends Node
## Run 60 lane S: R60Sfx's host on the root, made by R60Sfx.boot() only while SOUND > R60 SFX is ON (OFF: never made, Run 59 exactly).
##   * the events that hang on EXISTING signals, wired as their nodes enter the tree (SceneTree.node_added): R58Gate.opened / rep_lit(n) (the yard's gates
##     and lamps), SerenSpar.r59_third(n) (a lamp), R59Boss.move_started(id) / phase_changed / fight_ended (the final boss's tells, phase, kill, spare),
##     KitMoment (a power given), Events.hit_feedback (the boss's hurt);
##   * the hero's health, read every tick: a rise plays hero_heal; under 25 % one soft heartbeat every 1.2 s (P2, when its takes exist);
##   * the mute pair (R60Mute): re-applied whenever a bus is made (a late Blips bus is muted like the rest of the dialogue).
## Every callback asks R60Sfx.on() first: the row switched OFF in F2 silences the layer at once.

var _hero_hp: int = -1
var _hero_ref: WeakRef = null
var _buses: int = -1
var _beat_f: int = 0
var _wired: Dictionary = {}  ## instance id -> true (each node wired once)
var _enemies: Array = []  ## IchorEnemy (untyped: a freed one is dropped) whose data names no tell, watched for state -> &"tell"
var _enemy_state: Dictionary = {}  ## instance id -> its state last tick
var _fades_seen: int = -1  ## ChainVeil.r59_fades last tick (a new fade = room_fade)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	for n: Node in get_tree().root.find_children("*", "", true, false):
		_on_node_added(n)
	if not Events.hit_feedback.is_connected(_on_hit_feedback):
		Events.hit_feedback.connect(_on_hit_feedback)
	if not Events.enemy_died.is_connected(_on_enemy_died):
		Events.enemy_died.connect(_on_enemy_died)
	R60Mute.apply()
	_buses = AudioServer.bus_count
	# R61S begin
	if not Beats.sound_hook.is_connected(_r61_on_beat_hook):
		Beats.sound_hook.connect(_r61_on_beat_hook)
	if not Events.hero_died.is_connected(_r61_on_hero_died):
		Events.hero_died.connect(_r61_on_hero_died)
	# R61S end
	# R63S begin
	if not Events.hero_footstep.is_connected(_r63_on_footstep):
		Events.hero_footstep.connect(_r63_on_footstep)
	# R63S end


# R63S begin
## Run 63 S (SOUND > R63 SFX): the snow step and landing (R63Sfx.footstep; R53Sound's foot_snow gives way in its own hunk).
func _r63_on_footstep(_pos: Vector2, _foot: int, kind: StringName) -> void:
	if R63Sfx.on():
		R63Sfx.footstep(get_tree().get_first_node_in_group(&"hero") as Node2D, kind)


var _r63_amb: Node = null  ## R63Ambience while SOUND > R63 AMBIENCE (+ R63 SFX) is ON
var _r63_map_opens: int = -1
var _r63_titles: int = -1


## GG's small UI sounds on moments that had none: the map unfolding (on top of its locked menu click, quietly), an area's big title.
func _r63_watch_ui() -> void:
	if _r63_map_opens >= 0 and R62Map.opens > _r63_map_opens:
		R63Sfx.play(&"map_open", &"ui", &"map")
	_r63_map_opens = R62Map.opens
	if _r63_titles >= 0 and R62Titles.shown.size() > _r63_titles:
		R63Sfx.play(&"area_title_sting", &"ui", &"title")
	_r63_titles = R62Titles.shown.size()


var _r63_seen: Dictionary = {}  ## a watched log's key -> the entries already heard (-1: not yet seen: its history is never replayed)
var _r63_card_id: int = 0
var _r63_card_done: Dictionary = {}  ## "grade" / "medal" -> true for the card up now
var _r63_locks: Array = []  ## SnowLock nodes (WeakRef), each with its own log


## The lead's list (02:45): new moments other lanes built tonight, each by their own static log / field, never a hunk in their files; GG's
## el63 takes where one fits by name (data/audio/r63_sfx.json "moments"), else silent. Never a locked sound.
func _r63_watch_moments() -> void:
	var mo: Dictionary = R63Sfx.data().get("moments", {}) as Dictionary
	# G's results card (R63Grades.card_up): the grade lands at its GRADE_AT, the medal stamps at its STAMP_AT
	var card: Node = R63Grades.card_up
	if card != null and is_instance_valid(card) and card.is_inside_tree():
		if card.get_instance_id() != _r63_card_id:
			_r63_card_id = card.get_instance_id()
			_r63_card_done.clear()
		var t: int = int(card.get(&"t"))
		for what: String in ["grade", "medal"]:
			var at: int = R63Card.GRADE_AT if what == "grade" else R63Card.STAMP_AT
			if t >= at and not _r63_card_done.has(what):
				_r63_card_done[what] = true
				_r63_moment(mo, "card_" + what)
	# K's waves (R63Waves.log "wave:<id>:<i>/<n>"), H's hex (R63Hex.log "seal:<kind>" / "clear"), Z's last fight (R63ZLast.log "door:<hp>",
	# "phase:<n>:<hp>"): each new entry by its prefix
	_r63_tail_log("waves", R63Waves.log, mo)
	_r63_tail_log("hex", R63Hex.log, mo)
	_r63_tail_log("last", R63ZLast.log, mo)
	# W's Snow gauntlets (SnowLock.log "close:<id>" the walls rise, "open:<id>" they sink)
	var keep: Array = []
	for w: Variant in _r63_locks:
		var lk: Node = (w as WeakRef).get_ref() as Node
		if lk != null and is_instance_valid(lk) and lk.is_inside_tree():
			keep.append(w)
			_r63_tail_log("lock%d" % lk.get_instance_id(), lk.get(&"log") as Array, mo, "lock")
	_r63_locks = keep
	# W's exit beacons (R63Beacons.Beacon, group r63_glow): the first time each one lights (its room is clear), once
	if Engine.get_physics_frames() % 15 == 0:
		for n: Node in get_tree().get_nodes_in_group(&"r63_glow"):
			if n is R63Beacons.Beacon and bool(n.get(&"bright")) and bool(n.get(&"stood")) and not _r63_lit.has(n.get_instance_id()):
				_r63_lit[n.get_instance_id()] = true
				_r63_moment(mo, "beacon_lit")


var _r63_lit: Dictionary = {}  ## beacon instance id -> true once it has sounded


func _r63_tail_log(key: String, arr: Array, mo: Dictionary, kind: String = "") -> void:
	var seen: int = int(_r63_seen.get(key, -1))
	if seen < 0 or seen > arr.size():
		_r63_seen[key] = arr.size()
		return
	for i: int in range(seen, arr.size()):
		var entry: String = String(arr[i])
		_r63_moment(mo, (kind if kind != "" else key) + "_" + entry.get_slice(":", 0))
	_r63_seen[key] = arr.size()


## One moment: its event and extra dB from the table ("moments": {"<moment>": [event, dB]}); a moment the table does not name stays silent.
func _r63_moment(mo: Dictionary, moment: String) -> void:
	var row: Variant = mo.get(moment, null)
	if row is Array and (row as Array).size() >= 1 and String((row as Array)[0]) != "":
		R63Sfx.play(StringName(String((row as Array)[0])), &"moment", StringName(moment), float((row as Array)[1]) if (row as Array).size() > 1 else 0.0)


## His weapon tier's sound on a landed hit, at the end of the frame (the blow's tier: HitFeedback's row).
func _r63_tier_hit(victim: Node) -> void:
	if victim != null and is_instance_valid(victim):
		R63Sfx.tier_hit(victim)


## A landed hit on a route boss, at the end of the frame (HitFeedback's row with the blow's tier is written by then).
func _r63_hit(victim: Node, dealt: int) -> void:
	if victim != null and is_instance_valid(victim):
		R63Sfx.boss_hit(victim, dealt)
# R63S end


func _exit_tree() -> void:
	# R61S begin
	if Beats.sound_hook.is_connected(_r61_on_beat_hook):
		Beats.sound_hook.disconnect(_r61_on_beat_hook)
	if Events.hero_died.is_connected(_r61_on_hero_died):
		Events.hero_died.disconnect(_r61_on_hero_died)
	# R61S end
	# R63S begin
	if Events.hero_footstep.is_connected(_r63_on_footstep):
		Events.hero_footstep.disconnect(_r63_on_footstep)
	# R63S end
	if get_tree() != null and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if Events.hit_feedback.is_connected(_on_hit_feedback):
		Events.hit_feedback.disconnect(_on_hit_feedback)
	if Events.enemy_died.is_connected(_on_enemy_died):
		Events.enemy_died.disconnect(_on_enemy_died)
	if R60Sfx.host == self:
		R60Sfx.host = null


func _on_node_added(n: Node) -> void:
	var k: int = n.get_instance_id()
	# R61S begin
	_r61_on_node(n)
	# R61S end
	if _wired.has(k):
		return
	if n is R58Gate:
		_wired[k] = true
		(n as R58Gate).opened.connect(func() -> void: R60Sfx.play(&"gate_open"))
		(n as R58Gate).rep_lit.connect(func(i: int) -> void: R60Sfx.play(&"lamp_lit", 2.0 * float(clampi(i, 1, 6) - 1)))
	elif n is SerenSpar:
		_wired[k] = true
		(n as SerenSpar).r59_third.connect(func(i: int) -> void: R60Sfx.play(&"lamp_lit", 2.0 * float(clampi(i, 1, 6) - 1)))
	elif n is R59Boss:
		_wired[k] = true
		var b: R59Boss = n as R59Boss
		b.move_started.connect(func(id: StringName) -> void: R60Sfx.play(StringName("boss_tell_" + String(id))))
		b.phase_changed.connect(func(p: int) -> void:
			if p >= 2 and not R61Sfx.on():  # R61S: with R61 SFX ON GG's phase sound answers (never two)
				R60Sfx.play(&"boss_phase"))
		b.fight_ended.connect(func(result: StringName) -> void:
			if R61Sfx.on():
				return  # R61S: GG's death + boom answer (never two)
			if result == &"killed":
				R60Sfx.play(&"boss_kill")
			elif result == &"spared":
				R60Sfx.play(&"boss_spare"))
	elif n is KitMoment:
		_wired[k] = true
		if R63Sfx.on():
			R63Sfx.play(&"power_unlock", &"ui", &"power")  # R63S: GG's own power unlock instead of Run 60's take
		else:
			R60Sfx.play(&"kit_moment")
	elif n is Shrine:
		_wired[k] = true
		(n as Shrine).touched.connect(func(_s: Shrine) -> void:
			if R63Sfx.on():
				R63Sfx.play(&"shrine_rest", &"world", &"shrine")  # R63S: GG's own shrine rest instead of Run 60's take
			else:
				R60Sfx.play(&"shrine_rest"))
	elif n is IchorEnemy:
		_wired[k] = true
		_enemies.append(n)
	elif n is ChapterCard:
		_wired[k] = true
		R60Sfx.play(&"area_card")  # a new part of the story: a quiet sting under the card (the per-room name cards stay silent)


# R61S begin
var _r61_wired: Dictionary = {}  ## instance id -> true (GG's boss set, each node once)
var _r61_bosses: Array = []  ## [WeakRef, boss name] polled for their strike frames
var _r61_due: Array = []  ## [physics frame, boss name, moment] a strike scheduled from move_started + the move's tell (Sapheart, the Serpent)
var _r61_live: Dictionary = {}  ## boss instance id -> "move@start" whose first live danger mark already sounded (R57 / R59)
const R61_STRIKES: Dictionary = {  ## boss -> move id -> GG's moment (B's ids, 11:20; the Headmaster's 6 Run 60 tells stay)
	&"iron": {&"stomp": &"slam", &"leap_slam": &"slam", &"belly_drop": &"slam", &"charge_stomp": &"slam", &"mortar": &"cannon"},
	&"headmaster": {&"crook_sweep": &"slam", &"hall_sweep": &"slam", &"lantern_motes": &"lanterns", &"ichor_rain": &"lanterns"},
	&"serpent": {&"lunge": &"bite", &"erupt": &"bite"},
	&"sapheart": {&"root_row": &"roots", &"cage": &"roots"},
}


## GG's boss set on every route boss (Rimefang, the Iron Procession, the Rot Serpent, the Sapheart, the Headmaster): the intro at the arena lock,
## the rage at phase 2, the death + boom at the end; the strikes by a poll or a schedule; the name cards. Desire is never wired (not opened this run).
func _r61_on_node(n: Node) -> void:
	var k: int = n.get_instance_id()
	if _r61_wired.has(k):
		return
	var name_: StringName = &""
	# R63S begin
	if n is SnowLock:
		_r61_wired[k] = true
		_r63_locks.append(weakref(n))  # W's gauntlet walls (R63S moments)
		return
	# R63S end
	if n is BossNameCard:
		_r61_wired[k] = true
		n.add_to_group(&"r61s_name_cards")
		return
	if n is Rimefang:
		name_ = &"rimefang"
		_r61_rime = weakref(n)
		_r61_rime_state = &""
	elif n is R57Boss:
		name_ = &"iron"
	elif n is R59Boss:
		name_ = &"headmaster"
	elif n is RotSerpent:
		name_ = &"serpent"
	elif n is Sapheart:
		name_ = &"sapheart"
	else:
		return
	_r61_wired[k] = true
	_r61_bosses.append([weakref(n), name_])
	# R63S begin
	if n.has_signal(&"move_started"):
		n.connect(&"move_started", func(id: StringName) -> void: R63Sfx.move_start(n, id))  # GG's el63 start sounds (the serpent's dive, the Headmaster's blink / gold / hex)
	if n.has_signal(&"phase_changed"):
		n.connect(&"phase_changed", func(p: int) -> void: R63Sfx.phase(n, p))  # the phase break as the Sapheart's / the Serpent's stagger
	for psig: StringName in [&"part_broken", &"plate_broken"]:
		if n.has_signal(psig):
			n.connect(psig, func(_x: Variant) -> void: R63Sfx.part_broken())  # the Iron Procession's plates (H's plate_broken when it lands)
	# R63S end
	if n.has_signal(&"fight_started"):
		n.connect(&"fight_started", func() -> void: _r61_intro(name_))  # the arena lock (Rimefang's entrance "roar" hook plays it first)
	if n.has_signal(&"phase_changed"):
		n.connect(&"phase_changed", func(p: int) -> void:
			if p >= 2:
				R61Sfx.boss(name_, &"rage"))
	for sig: StringName in [&"fight_over", &"fight_ended"]:
		if n.has_signal(sig):
			n.connect(sig, func(result: StringName) -> void: _r61_boss_end(name_, result))
	if name_ in [&"serpent", &"sapheart"] and n.has_signal(&"move_started"):
		n.connect(&"move_started", func(id: StringName) -> void: _r61_schedule(n, name_, id))


## Sapheart / the Serpent: the strike comes the move's tell after its start (its own move_log row, written before move_started).
func _r61_schedule(b: Node, boss: StringName, id: StringName) -> void:
	var m: StringName = StringName(String((R61_STRIKES.get(boss, {}) as Dictionary).get(id, &"")))
	# R63S begin
	if R63Sfx.covers_move(boss, id):
		m = StringName("r63:" + String(id))  # GG's el63 strike for this move (R63Sfx.strike at the strike tick), never two
	# R63S end
	if m == &"":
		return
	var tell: int = 40
	var ml: Variant = b.get(&"move_log")
	if ml is Array and not (ml as Array).is_empty():
		var last: Dictionary = (ml as Array).back() as Dictionary
		if String(last.get("id", "")) == String(id):
			tell = int(last.get("tell_f", tell))
	_r61_due.append([Engine.get_physics_frames() + maxi(1, tell), boss, m])


## The SFX bus is held under its slider's level (a kill's dip: boss_final_blow -48 dB, stretched by the slow-mo): a boss's death and boom wait
## (at most 4 s) so they are heard (the Rimefang clip: her death at 39.7 s sat inside a 2.7 s dip, -33 dB).
func _r61_sfx_dipped() -> bool:
	var i: int = AudioServer.get_bus_index(&"SFX")
	if i < 0:
		return false
	var want: float = linear_to_db(maxf(float(GameSettings.value(&"sfx")), 0.0001))
	return AudioServer.get_bus_volume_db(i) < want - 1.5  # any hold, its release ramp included


## The Iron Procession / the Headmaster: the strike = the first tick a danger mark of the running move goes live (B: r57_boss.gd:927's own check).
func _r61_watch_bosses() -> void:
	var f: int = Engine.get_physics_frames()
	var keep: Array = []
	var dipped: bool = _r61_sfx_dipped()
	for d: Array in _r61_due:
		var end_moment: bool = StringName(d[2]) in [&"die", &"boom"]
		if f >= int(d[0]) and not (end_moment and dipped and f - int(d[0]) < 240):
			# R63S begin
			if String(d[2]).begins_with("r63:"):
				R63Sfx.strike(d[1] as StringName, StringName(String(d[2]).trim_prefix("r63:")))
				continue
			# R63S end
			R61Sfx.boss(d[1] as StringName, d[2] as StringName, float(d[3]) if d.size() > 3 else 0.0)
			if StringName(d[2]) == &"die":
				keep.append([f + maxi(12, roundi(R61Sfx.event_len(R61Sfx.boss_event(d[1] as StringName, &"die")) * 0.85 * 60.0)), &"all", &"boom", 0.0])
		else:
			keep.append(d)
	_r61_due = keep
	for pair: Array in _r61_bosses:
		var b: Node = (pair[0] as WeakRef).get_ref() as Node
		var boss: StringName = pair[1] as StringName
		if b == null or not is_instance_valid(b) or not b.is_inside_tree() or not (boss in [&"iron", &"headmaster"]):
			continue
		var mid: StringName = StringName(String(b.get(&"move_id")))
		var m: StringName = StringName(String((R61_STRIKES.get(boss, {}) as Dictionary).get(mid, &"")))
		# R63S begin
		if R63Sfx.on():
			R63Sfx.watch_boss(b)  # the kneel, and GG's el63 strike of a move its table names (its first live mark)
			if R63Sfx.covers_move(boss, mid):
				continue  # never two strikes
		# R63S end
		if m == &"" or not b.has_method(&"danger_marks"):
			continue
		var key: String = "%s@%d" % [mid, f - int(b.get(&"move_t"))]
		if String(_r61_live.get(b.get_instance_id(), "")) == key:
			continue
		for mk: Variant in (b.call(&"danger_marks") as Array):
			var md: Dictionary = mk as Dictionary
			var src_ok: bool = not md.has("src") or StringName(String(md.get("src", ""))) == mid  # R57's marks carry no "src" (the Iron clip fired none): any live mark of the running move
			if src_ok and StringName(String(md.get("stage", ""))) == &"live":
				_r61_live[b.get_instance_id()] = key
				R61Sfx.boss(boss, m)
				break


var _r61_ended: Dictionary = {}  ## boss name -> the physics frame its end sounded (never twice)
var _r61_intro_f: Dictionary = {}  ## boss name -> the physics frame its intro sounded


## GG's intro (Rimefang's roar ...): at the entrance's roar hook, else at the arena lock; once per 30 s (a retry's fight start stays quiet).
func _r61_intro(boss: StringName) -> void:
	var f: int = Engine.get_physics_frames()
	if f - int(_r61_intro_f.get(boss, -100000)) < 1800:
		return
	_r61_intro_f[boss] = f
	if R61Sfx.boss(boss, &"intro") and Music.has_method(&"r61_duck"):
		Music.call(&"r61_duck", -4.0, R61Sfx.event_len(R61Sfx.boss_event(boss, &"intro")))  # lane M's hook: the music -4 dB for the intro's length


func _r61_on_beat_hook(beat: StringName, hook: StringName) -> void:
	if hook == &"roar" and String(beat).begins_with("rimefang"):
		_r61_intro(&"rimefang")


## GG 13:36 ("polish"): the hero's own moment that had no sound: his fall at a death (it sits with F's death card and its game-over track;
## never in Desire's Hall). A level gained keeps its own chime (level_up, Run 22).
func _r61_on_hero_died(_pos: Vector2) -> void:
	if not _r61_in_finale():
		R61Sfx.hero(&"death_fall")


func _r61_in_finale() -> bool:
	var cs: Node = get_tree().current_scene
	return cs != null and cs.scene_file_path.begins_with("res://rooms/finale/")


## A boss's end (GG's set): killed / defeated = its death, then the common boom when the death has played out; spared = the boom only, -8 dB (he lives).
func _r61_boss_end(boss: StringName, result: StringName) -> void:
	var f: int = Engine.get_physics_frames()
	if f - int(_r61_ended.get(boss, -100000)) < 600:
		return
	_r61_ended[boss] = f
	# the final blow's beat dips the SFX bus -48 dB for 1.5 s (boss_final_blow.json): the death waits for the dip to end (the Rimefang render heard
	# her death at -36.6 dB inside the dip)
	var dip_left: int = maxi(0, int(Beats.get(&"_dip_left")))
	var at: int = f + (dip_left + 2 if dip_left > 0 else 0)
	if result == &"spared":
		_r61_due.append([at, &"all", &"boom", -8.0])
		return
	_r61_due.append([at, boss, &"die", 0.0])  # the boom is queued when the death really plays (85 % into it)


var _r61_card_seen: Dictionary = {}  ## BossNameCard.last_beat_card's ticks seen
var _r61_card_shown: Dictionary = {}  ## a BossNameCard node -> its `shown` count seen


## Every boss's name card (GG's boss_name_card): a beat's card painted with a boss's name, or a BossNameCard node showing one.
func _r61_watch_cards() -> void:
	if _r61_in_finale():
		return  # Desire's Hall and its endings are not opened or changed this run
	for nm: Variant in BossNameCard.last_beat_card:
		var tk: int = int(BossNameCard.last_beat_card[nm])
		if int(_r61_card_seen.get(nm, -1)) != tk:
			var first: bool = not _r61_card_seen.has(nm) or tk - int(_r61_card_seen[nm]) > 300
			_r61_card_seen[nm] = tk
			if first:
				R61Sfx.boss(&"all", &"name_card")
	for c: Node in get_tree().get_nodes_in_group(&"r61s_name_cards"):
		var sh: int = int(c.get(&"shown"))
		if sh > int(_r61_card_shown.get(c.get_instance_id(), 0)):
			_r61_card_shown[c.get_instance_id()] = sh
			R61Sfx.boss(&"all", &"name_card")
# R61S end


# R61S begin
## Run 61 S (N10, the lead: Rimefang had only a hurt sound): her tell and her strike, read from her own state machine (R46's FSM: tell -> strike), only
## for a move that attacks; her death on fight_over(killed). No hunk in her files. SOUND > R61 SFX only (R61Sfx asks the row).
var _r61_rime: WeakRef = null
var _r61_rime_state: StringName = &""
var _r61_rime_dead: bool = false


func _r61_watch_rimefang() -> void:
	var b: Node = _r61_rime.get_ref() as Node if _r61_rime != null else null
	if b == null or not is_instance_valid(b) or not b.is_inside_tree():
		return
	var fsm: Variant = b.get(&"fsm")
	var cur: Variant = (fsm as Object).get(&"current") if fsm is Object else null
	var st: StringName = StringName(String((cur as Object).get(&"name"))) if cur is Object else StringName(String(b.get(&"state")))
	if st == _r61_rime_state:
		return
	_r61_rime_state = st
	# R63S begin
	R63Sfx.rimefang_state(String(st))  # her break / ridden: GG's el63 stagger (SOUND > R63 SFX)
	# R63S end
	var row: Dictionary = b.call(&"cur_row") as Dictionary if b.has_method(&"cur_row") else {}
	if not bool(row.get("attack", true)):
		return  # a reposition, a kite: no tell, no strike
	if st == &"tell":
		R61Sfx.boss(&"rimefang", &"tell")
	elif st == &"strike":
		var kind: String = String(row.get("kind", ""))
		# R63S begin
		if R63Sfx.rimefang_kind("shards" if bool(row.get("shards", false)) else kind):  # B's ice shards are a "lances" row with "shards": true
			return  # GG's el63 strike for this kind (slam, lances, tail, wall launch, charge, roll, ball, shards), never two
		# R63S end
		if kind in ["pounce", "wall_launch", "dive"]:
			R61Sfx.boss(&"rimefang", &"pounce")  # GG's pounce on the leap's strike frame
		elif kind in ["claws", "charge", "wallswipe", "tail"]:
			R61Sfx.boss(&"rimefang", &"claw")  # GG's claw on the rake's strike frame
		else:
			R61Sfx.boss(&"rimefang", &"attack")  # her other strikes (roll, lances, slam, ball): this run's take
# R61S end


func _on_hit_feedback(victim: Node, _pos: Vector2, _damage: int, _weight: StringName) -> void:
	# R63S begin
	if R63Sfx.on() and not (victim is Hero):
		call_deferred(&"_r63_tier_hit", victim)  # C: his weapon tier's sound on top of the locked base (tiers above 1 only)
	if R63Sfx.on() and R63Sfx.boss_name(victim) != &"":
		call_deferred(&"_r63_hit", victim, _damage)  # GG's el63 hit / hurt for the route bosses
		if victim is R59Boss:
			return  # never two hurts on one blow: Run 60's boss_hurt gives way to his el63 set
	# R63S end
	# R61S begin
	if victim is IchorEnemy and R61Sfx.enemy_sound(victim, &"hurt"):
		return  # Run 61 S (N10): the kind's own hurt (also in R53's Snow / Wasteland, where a hit had only the material layer)
	# R61S end
	if victim is R59Boss:
		if victim.has_method(&"feedback_hurt_sound") and StringName(victim.call(&"feedback_hurt_sound")) != &"":
			return  # the boss already sounds its own hurt (HitFeedback): never two hurts on one blow
		R60Sfx.play(&"boss_hurt")
	elif victim is IchorEnemy and _silent(victim as IchorEnemy, "hurt") and not R53Scope.audio():
		R60Sfx.play(StringName("enemy_hurt_" + family(victim as IchorEnemy)[1]))


func _on_enemy_died(enemy: Node2D, _pos: Vector2, _ichor: int) -> void:
	# R63S begin
	R63Sfx.tier_kill()  # C: a kill on the bow's Frost path shatters (row ON and tier 4+ only)
	# R63S end
	# R61S begin
	if enemy is IchorEnemy and R61Sfx.covers(enemy, &"die"):
		if not R61Sfx.asked_recently(StringName(String((enemy as IchorEnemy).enemy_id)), &"die", 3):
			R61Sfx.enemy_sound(enemy, &"die")  # a kind whose death never reached IchorEnemy.play_sound(&"die") still sounds its own
		return  # Run 61 S: never two deaths (the kind's own, not the family's)
	# R61S end
	if enemy is IchorEnemy and _silent(enemy as IchorEnemy, "die"):
		if String(family(enemy as IchorEnemy)[0]) == "root" and R60Sfx.has_event(&"enemy_die_root"):
			R60Sfx.play(&"enemy_die_root")  # wood cracking apart: the yard's Root Thrall, the mawroot, the stump
		else:
			R60Sfx.play(&"enemy_die_missing")  # the existing generic death (enemy_die), unchanged, for a kind whose data names none


## True when the enemy's own data names no sound for `what` (an enemy that has one keeps it: nothing doubles).
static func _silent(en: IchorEnemy, what: String) -> bool:
	return String((en.data.get("sounds", {}) as Dictionary).get(what, "")) == ""


## [tell family, hurt family] of an enemy kind (data/audio/r60_sfx.json enemy_family; a kind not listed: no family tell, flesh hurt).
static func family(en: IchorEnemy) -> Array:
	var f: Array = ((R60Sfx.data().get("enemy_family", {}) as Dictionary).get(String(en.enemy_id), ["", "flesh"])) as Array
	return [String(f[0]) if f.size() > 0 else "", String(f[1]) if f.size() > 1 and String(f[1]) != "" else "flesh"]


## True when `id` went out in the last `ticks` ticks (the start swell already covers the title's fade).
static func _recent(id: StringName, ticks: int) -> bool:
	for i: int in range(R60Sfx.log.size() - 1, maxi(-1, R60Sfx.log.size() - 8), -1):
		var e: Dictionary = R60Sfx.log[i]
		if StringName(String(e["id"])) == id and R60Sfx.now() - int(e["tick"]) <= ticks:
			return true
	return false


func _watch_enemies() -> void:
	var keep: Array = []
	for en_v: Variant in _enemies:
		if not is_instance_valid(en_v):
			continue
		var en: IchorEnemy = en_v as IchorEnemy
		if not en.is_inside_tree():
			keep.append(en)
			continue
		keep.append(en)
		var k: int = en.get_instance_id()
		var was: StringName = StringName(String(_enemy_state.get(k, "")))
		if en.state == &"tell" and was != &"tell" and _silent(en, "tell") and not R53Scope.audio() and not R61Sfx.covers(en, &"tell"):  # R61S: the kind's own tell wins
			var fam: String = String(family(en)[0])
			if fam != "":
				R60Sfx.play(StringName("enemy_tell_" + fam))
		_enemy_state[k] = String(en.state)
	if keep.size() < _enemies.size():
		var live: Dictionary = {}
		for en_v: Variant in keep:
			live[(en_v as Object).get_instance_id()] = true
		for k_v: Variant in _enemy_state.keys():
			if not live.has(k_v):
				_enemy_state.erase(k_v)
	_enemies = keep


func _physics_process(_d: float) -> void:
	if AudioServer.bus_count != _buses:
		_buses = AudioServer.bus_count
		R60Mute.apply()  # a bus made after boot (Blips on the first line of talk, lane M's MusicWorld) gets the pair's state at once
	if not R60Sfx.on():
		_hero_hp = -1
		return
	_watch_enemies()
	# R61S begin
	if _r61_rime != null:
		_r61_watch_rimefang()
	if R61Sfx.on():
		_r61_watch_cards()
		_r61_watch_bosses()
	# R61S end
	# R63S begin
	elif R63Sfx.on():
		_r61_watch_bosses()  # the strike schedule and the Iron / Headmaster watch serve GG's el63 set too (R61 SFX OFF: its own calls stay silent)
	if R63Sfx.on():
		_r63_watch_ui()
		_r63_watch_moments()
	if R63Audio.ambience() and (_r63_amb == null or not is_instance_valid(_r63_amb)):
		_r63_amb = R63Ambience.new()
		_r63_amb.name = "R63Ambience"
		add_child(_r63_amb)
	elif not R63Audio.ambience() and _r63_amb != null and is_instance_valid(_r63_amb):
		_r63_amb.queue_free()
		_r63_amb = null
	# R63S end
	if _fades_seen >= 0 and ChainVeil.r59_fades > _fades_seen and not _recent(&"game_start", 60):
		R60Sfx.play(&"room_fade")  # ChainVeil began a fade (a door, a story step, a reload): one soft whoosh, -26 rms
	_fades_seen = ChainVeil.r59_fades
	var hero: Node = _hero_ref.get_ref() as Node if _hero_ref != null else null
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
		hero = get_tree().get_first_node_in_group(&"hero")
		_hero_ref = weakref(hero) if hero != null else null
		_hero_hp = -1
	if hero == null:
		return
	var hp: int = int(hero.get(&"hp"))
	var max_hp: int = maxi(1, int(hero.get(&"max_hp")))
	if _hero_hp > 0 and hp > _hero_hp:  # alive before: a reload from 0 HP (death, retry) is not a heal
		R60Sfx.play(&"hero_heal")
	_hero_hp = hp
	var lh: Dictionary = R60Sfx.data().get("low_health", {}) as Dictionary
	var low: bool = hp > 0 and float(hp) < float(lh.get("below", 0.25)) * float(max_hp) and not get_tree().paused
	if low and R60Sfx.has_event(&"hero_low"):
		_beat_f -= 1
		if _beat_f <= 0:
			_beat_f = maxi(1, int(float(int(lh.get("every_ms", 1200))) * 60.0 / 1000.0))
			if R63Sfx.on():
				R63Sfx.play(&"low_health_heart", &"hero", &"low")  # R63S: GG's own heartbeat instead of Run 60's take
			else:
				R60Sfx.play(&"hero_low")
	else:
		_beat_f = 0
