class_name MoveRunner
extends RefCounted
## Counts 60 Hz frames for the current AttackData and is the ONLY owner of, for that move:
##   the drawing (drawing_cb / release_cb), the hitbox on/off, FX at sockets (FxSpawner, into /World/Effects,
##   mirrored by facing), SFX on the contact frame, hit-stop (per entity: Actor.add_hitstop for attacker and
##   victim), the pogo bounce and the cancel windows. exit() is the only interrupt path: hitbox off,
##   looping FX stopped, drawing released. No AnimationTree, no await animation_finished.
## Frame 0 is processed inside start() (so an attack is visible on the frame of the press); tick() advances
## one frame per physics tick. The Actor skips its whole tick during hit-stop, so the runner pauses with it.
## Host wiring (set by the owner): actor, hitbox, tuning, and the drawing/socket callables.

signal finished(attack: AttackData)
signal exited(attack: AttackData, at_frame: int)
signal hit_landed(info: HitInfo, victim: Hurtbox, point: Vector2)
signal pogo_bounced()

const SFX_ROOT: String = "res://audio/sfx/"
const STINGER_ROOT: String = "res://audio/stingers/"
static var _sfx_index: Dictionary = {}

var actor: Actor
var hitbox: Hitbox
var tuning: TuningData
var team: StringName = &"hero"
var socket_cb: Callable  ## (name: StringName) -> Vector2, global, mirrored by facing
var drawing_cb: Callable  ## (anim: StringName, index: int) -> void
var release_cb: Callable  ## () -> void
var has_anim_cb: Callable  ## (anim: StringName) -> bool
var tickmap_cb: Callable  ## (anim: StringName) -> PackedInt32Array (tick -> drawing; empty = unknown)
var pogo_cb: Callable  ## (global rect: Rect2) -> bool: bounced off something (the hero's pogo_probe + bounce)
var projectile_cb: Callable  ## (data: AttackData, origin: Vector2, facing: int) -> void
## Run 05 (M1): (data: AttackData, facing: int) -> void, called once on the contact frame of a move that has a finisher_fx. The host decides
## (rooted: only on the ground) and fires it; the runner only owns the frame.
var finisher_cb: Callable
var hold_cb: Callable  ## () -> bool: the attack button is still held (draw moves wait on hold_f while it is)
var linger_cb: Callable  ## Run 11 A4: () -> bool: hold the first recovery frame while true (the hero's sweeping beam is still out)
var damage_mult: float = 1.0
## Run 03 A4: the weapon tier's damage factor (1.0 = tier 1). The remainder is carried to the next hit, so a +8% tier really is +8% over a
## fight (damage is a whole number: 3 x 1.08 would round to 3 for ever). A bit of per-hit variance (3, 3, 4), no randomness.
var tier_mult: float = 1.0
var _tier_carry: float = 0.0
var multi_hit: bool = false
## Day 01 C2: every hit is a crit (the Open Vial's Awakened state): HitInfo.crit on, damage x crit_mult (at least +1).
var crit_all: bool = false
var crit_mult: float = 1.5
## false: the attacker does not freeze on its own hits (the victim still does). HeroCombat clears it past the air stall budget,
## so a held air attack cannot hover on hit-stop for ever (Day 01: the stall only on the first 2 air attacks of a jump).
var self_hitstop: bool = true
## Night 02 A2: the share of a frame this move advances per tick (1.0 = every tick; 0.6 = frames 3 ticks out of 5). HeroCombat
## lowers it for a held swing that could not pay mana. Frame data stays in frames: only how often a frame is taken changes.
var pace: float = 1.0
## Run 04B B1: the impact tier a right-click special gives a plain move (the dash slash), and the swings in the current held string (HeroCombat sets both
## before start()); hits of this move use them in Impact.prepare. &"" / 0 = the move's own tier, a tap.
var tier_override: StringName = &""
var held_swings: int = 0

var data: AttackData
var frame: int = -1
var running: bool = false
var hits: int = 0
var first_hit_f: int = -1  ## Run 05 (M4): the frame the first blow of this move landed on (-1 = none yet)
var held_f: int = 0  ## frames the move has waited on its hold frame (the bow at full draw)
var bounced: bool = false
var impact_fx: StringName = &""  ## Run 20 A: the impact effect id the last hit spawned (tests)
var spark_angle: float = 0.0  ## Run 20 A: the angle (deg, + down) the last hit's impact and spark were drawn at (tests)
var fx_log: Array[Dictionary] = []  ## {id, socket, frame, pos, facing}: what was spawned (tests, motion proof)
var event_log: Array[Dictionary] = []  ## Run 05 (B4): {frame, sound, tick} of every sound event the table played (the whoosh on its frame, a hit when it connects)
var facing: int = 1

var _looping: Array[Node] = []
var _loop_follow: Array[Dictionary] = []  ## {node, socket, offset}: a looping effect (the draw charge) is kept on its socket every tick
var _spawned: Array[Dictionary] = []  ## {node, contact_f}: every sprite this move spawned (freed by exit() before its contact)
var _drawn: StringName = &""
var _drawn_idx: int = -1
var _pace_acc: float = 0.0


func start(d: AttackData, face: int, mult: float = 1.0) -> void:
	if running:
		exit()
	data = d
	facing = face
	damage_mult = mult
	frame = -1
	hits = 0
	first_hit_f = -1
	held_f = 0
	bounced = false
	fx_log.clear()
	event_log.clear()
	_spawned.clear()
	_pace_acc = 0.0
	running = true
	if actor is Hero:
		TierCarry.on_move_start(d)  # Run 23 A: the next 3 swings after a tier-up carry its colour
	advance()


## One physics tick. Returns true while the move is still running.
func tick() -> bool:
	if not running:
		if hitbox != null:
			hitbox.audit(false)
		return false
	if pace < 0.999:
		_pace_acc += maxf(pace, 0.05)
		if _pace_acc < 1.0:  # a slow tick: the frame, the drawing and the hitbox stay as they are
			_follow_looping()
			if hitbox != null:
				hitbox.audit(running)
			return true
		_pace_acc -= 1.0
	advance()
	return running


func advance() -> void:
	if data.is_hold() and frame == data.hold_f and hold_cb.is_valid() and bool(hold_cb.call()):
		held_f += 1  # at full draw: the frame does not advance while the button is held
		_show_drawing()
		_follow_looping()
		if hitbox != null:
			hitbox.audit(running)
		return
	if linger_cb.is_valid() and frame >= data.startup_f + data.active_f and bool(linger_cb.call()):
		held_f += 1  # Run 11 A4: a sweeping beam is still out: the release drawing holds (the bow / the hand stays on the beam) until it ends
		_show_drawing()
		_follow_looping()
		if hitbox != null:
			hitbox.audit(running)
		return
	frame += 1
	if frame >= data.total_f():
		_finish()
		return
	_show_drawing()
	_set_hitbox()
	_spawn_fx()
	_spawn_arc()
	_fire_finisher()
	_play_sfx()
	_play_events()
	if data.release_f == frame and projectile_cb.is_valid():
		projectile_cb.call(data, _socket(data.projectile_socket if data.projectile_socket != &"" else data.fx_socket), facing)
	_resolve_hits()
	_pogo()
	_follow_looping()
	if hitbox != null:
		hitbox.audit(running)


## Interrupt (hurt, dash cancel, death, a new move): every hitbox off, attached FX stopped, drawing released.
## "Attached FX" = looping effects (always) and every effect this move spawned whose contact frame has not come
## yet (a slash arc spawned 2 f before the strike must not play out when the hero is hurt before it). After the
## contact frame the effect is a blow that landed: it plays on (a chained slash does not cut the last arc short).
func exit() -> void:
	if not running:
		_hitbox_off()
		return
	running = false
	_hitbox_off()
	_stop_looping()
	_stop_uncontacted(frame)
	_release()
	exited.emit(data, frame)


func can_chain() -> bool:
	return running and data.next_id != &"" and data.cancel_from_f >= 0 and frame >= data.cancel_from_f


func can_dash_cancel() -> bool:
	return running and data.dash_cancel_from_f >= 0 and frame >= data.dash_cancel_from_f


func in_active() -> bool:
	return running and data.is_active_frame(frame)


func _finish() -> void:
	running = false
	_hitbox_off()
	_stop_looping()
	_spawned.clear()
	_release()
	finished.emit(data)


func _hitbox_off() -> void:
	if hitbox != null:
		hitbox.deactivate()


## "anim:index" of the drawing this move is showing now ("" when none): the Bridge Combat row logs it.
func drawn_label() -> String:
	return "%s:%d" % [_drawn, _drawn_idx] if _drawn != &"" else ""


func _release() -> void:
	_drawn = &""
	_drawn_idx = -1
	if release_cb.is_valid():
		release_cb.call()


func _socket(name: StringName) -> Vector2:
	if socket_cb.is_valid():
		return socket_cb.call(name) as Vector2
	return actor.global_position


func _show_drawing() -> void:
	if not drawing_cb.is_valid():
		return
	var anim: StringName = data.sprite_anim
	var idx: int = 0
	if anim != &"" and has_anim_cb.is_valid() and bool(has_anim_cb.call(anim)):
		var m: PackedInt32Array = tickmap_cb.call(anim) as PackedInt32Array if tickmap_cb.is_valid() else PackedInt32Array()
		idx = m[frame] if frame < m.size() else 0
	else:
		anim = data.fallback_anim if data.fallback_anim != &"" else anim
		idx = data.drawing_map[frame] if frame < data.drawing_map.size() else 0
	_drawn = anim
	_drawn_idx = idx
	drawing_cb.call(anim, idx)


func _set_hitbox() -> void:
	if hitbox == null:
		return
	if data.is_active_frame(frame):
		var r: Rect2 = data.hit_rect_at(frame)
		if r.has_area():
			hitbox.activate(r, facing)
			return
	hitbox.deactivate()


## Run 05 (B2): the arc layer. True when this move draws its arc from arc_fx (F2 ARCS > ARCS ON and the sheet exists): the old fx_id slash is then not spawned.
func arc_active() -> bool:
	return data.arc_fx != &"" and FxSpawner.has_fx(data.arc_fx)


## The arc starts on arc_frame() (the smear frame unless arc_f is set) at the fx socket, mirrored by facing, into /World/Effects. It IS the visible
## reach; the hit rects were computed from its own pixels (ArcRects). It is a blow like any spawned effect: freed by exit() before contact, played out after.
func _spawn_arc() -> void:
	if arc_active() and frame == data.arc_frame():
		var lead: float = data.fx_lead_px(absf(actor.velocity.x), frame) if data.fx_lead_f > 0 else 0.0
		var arc_id: StringName = data.arc_fx
		var vis: Variant = actor.get(&"visual")  # Run 07 A: the running / air version of the body has its own arc (baked from that drawing's sword keys)
		if vis != null and (vis as Object).has_method(&"arc_suffix"):
			var vid: StringName = StringName("%s%s" % [arc_id, String((vis as Object).call(&"arc_suffix"))])
			if vid != arc_id and FxSpawner.has_fx(vid):
				arc_id = vid
		var n0: int = _spawned.size()
		_spawn(arc_id, data.fx_socket, data.fx_angle_deg, data.fx_offset + Vector2(lead, 0.0))
		if actor is Hero and _spawned.size() > n0:
			ArcRide.attach((_spawned.back() as Dictionary)["node"] as Node, actor)  # Run 22 A: the arc goes with him (F2 FX > R22 ARC RIDES WITH HIM)


## Run 05 (M1): the contact frame of a move with a finisher. The host (HeroCombat) fires it or not.
func _fire_finisher() -> void:
	if data.finisher_fx != &"" and frame == data.first_active_f() and finisher_cb.is_valid():
		finisher_cb.call(data, facing)


func _spawn_fx() -> void:
	if arc_active():
		pass  # the arc replaces the old slash sheet; the extra effects (dust, trails) below still play
	elif data.fx_id != &"" and frame == data.fx_spawn_frame():
		var lead: float = data.fx_lead_px(absf(actor.velocity.x), frame) if data.fx_lead_f > 0 else 0.0
		_spawn(data.fx_id, data.fx_socket, data.fx_angle_deg, data.fx_offset + Vector2(lead, 0.0))
	for i: int in data.fx_event_ids.size():
		if i < data.fx_event_frames.size() and data.fx_event_frames[i] == frame:
			var sock: StringName = StringName(data.fx_event_sockets[i]) if i < data.fx_event_sockets.size() else &"feet"
			var ang: float = data.fx_event_angles[i] if i < data.fx_event_angles.size() else 0.0
			_spawn(StringName(data.fx_event_ids[i]), sock, ang, Vector2.ZERO)


func _spawn(id: StringName, socket: StringName, angle: float, offset: Vector2) -> void:
	var pos: Vector2 = _socket(socket) + Vector2(offset.x * float(facing), offset.y)
	var tree: SceneTree = actor.get_tree()
	var sprite: AnimatedSprite2D = FxSpawner.spawn_in(tree, id, pos, facing, angle)
	fx_log.append({"id": id, "socket": socket, "frame": frame, "pos": pos.round(), "facing": facing})
	if sprite == null:
		return
	if actor is Hero:
		TierCarry.paint(sprite, TierCarry.carrying(data.type), data.type)  # Run 23 A (F2 FX > R23 TIER-UP CARRY)
	_spawned.append({"node": sprite, "contact_f": data.first_active_f()})
	if sprite.sprite_frames != null and sprite.sprite_frames.get_animation_loop(sprite.animation):
		_looping.append(sprite)
		_loop_follow.append({"node": sprite, "socket": socket, "offset": offset})


## A looping effect (the bow's draw charge, the palm rune) stays on its socket while the move runs. It is still a
## world effect under /World/Effects: only its position is set, every tick, to a whole pixel.
func _follow_looping() -> void:
	for e: Dictionary in _loop_follow:
		var nv: Variant = e["node"]
		if is_instance_valid(nv) and not (nv as Node2D).is_queued_for_deletion():
			var off: Vector2 = e["offset"] as Vector2
			(nv as Node2D).global_position = (_socket(e["socket"] as StringName) + Vector2(off.x * float(facing), off.y)).round()


func _stop_looping() -> void:
	for n: Node in _looping:
		if is_instance_valid(n):
			n.queue_free()
	_looping.clear()
	_loop_follow.clear()


## Frees every sprite this move spawned whose contact frame is still ahead of `at_frame`.
func _stop_uncontacted(at_frame: int) -> void:
	for e: Dictionary in _spawned:
		var nv: Variant = e["node"]
		if is_instance_valid(nv) and at_frame < int(e["contact_f"]):  # a one-shot may have freed itself already
			(nv as Node).queue_free()
	_spawned.clear()


## Sprites this move spawned that are still alive (tests, proofs): {node, contact_f}.
func live_fx() -> Array[Node]:
	var out: Array[Node] = []
	for e: Dictionary in _spawned:
		var nv: Variant = e["node"]
		if is_instance_valid(nv) and not (nv as Node).is_queued_for_deletion():
			out.append(nv as Node)
	return out


func _play_sfx() -> void:
	if data.events.is_empty() and data.sfx != &"" and frame == data.sfx_frame():
		play_sfx(actor.get_tree(), data.sfx)


## Run 05 (B4): the sound event table. A swing sound plays on its frame; a `hit_*` sound (or "on_hit": true) is armed on its frame and plays when a blow
## connects (_play_hit_events), so a whiff has a whoosh and no hit. Non-empty `events` replaces sfx / sfx_f / sfx_hit / hit_recipe for this move.
func _play_events() -> void:
	for e: Dictionary in data.events:
		if int(e.get("frame", -1)) == frame and not _is_hit_event(e):
			_emit_event(e)


static func _is_hit_event(e: Dictionary) -> bool:
	return bool(e.get("on_hit", String(e.get("sound", "")).begins_with("hit_")))


func _emit_event(e: Dictionary) -> void:
	var snd: StringName = StringName(String(e.get("sound", "")))
	event_log.append({"frame": frame, "sound": snd, "tick": Engine.get_physics_frames()})
	if team == &"hero" and SwordSfx.play(actor.get_tree(), snd, float(e.get("db", 0.0))):
		return  # Run 11 A5: the sword's new sound set (F2 SOUND > SWORD SOUND NEW)
	SoundCues.play_id(actor.get_tree(), snd, float(e.get("db", 0.0)))


## A blow landed: the armed `hit_*` events whose frame has come (the contact frame is the first active frame).
func _play_hit_events() -> void:
	for e: Dictionary in data.events:
		if _is_hit_event(e) and int(e.get("frame", 0)) <= frame:
			_emit_event(e)


## Night 02 S1: `gain_db` and `pitch` are for layered sound cues (SoundCues); every request is logged first (a headless run plays nothing,
## so the tests read `sfx_requests` to see which sound was asked for).
static func play_sfx(tree: SceneTree, sfx_name: StringName, gain_db: float = 0.0, pitch: float = 1.0) -> void:
	sfx_requests.append(sfx_name)
	if sfx_requests.size() > SFX_LOG_MAX:
		sfx_requests.pop_front()
	# Run 05 B-s2: while a Bridge tape plays, every sound that really goes out is written to the tape log (events, kind "sfx": frame, tick, file, dB, pitch,
	# and the event id when SoundCues.play_id asked for it). tools/sound/mix_events.py renders those rows offline onto a capture video.
	var path: String = sfx_path(sfx_name)
	var stream: AudioStream = load(path) as AudioStream if path != "" else null
	# Run 10 lane D (rule 2, contract 6): every sound has a voice limit and a minimum gap (data/sfx_map.json "limits"). The key is the
	# event being played (SoundCues sets sfx_tag), else the file. Layers of one event in the same tick pass as one voice. A play the
	# gate drops is not written to the tape either (it is never heard).
	if stream != null and not SoundCues.voice_gate(sfx_tag if sfx_tag != "" else "stem:" + String(sfx_name), stream.get_length() / maxf(pitch, 0.25)):
		return
	if Bridge.playing:
		Bridge.event(&"sfx", {"tick": Engine.get_physics_frames(), "stem": String(sfx_name), "db": snappedf(gain_db, 0.01), "pitch": snappedf(pitch, 0.0001), "id": sfx_tag})
	if stream == null:
		return
	var p: AudioStreamPlayer = _take_player(tree)
	p.stream = stream
	p.volume_db = gain_db
	p.pitch_scale = clampf(pitch, 0.25, 4.0)
	p.play()


const SFX_LOG_MAX: int = 200
static var sfx_tag: String = ""  ## the sound id SoundCues.play_id is playing right now (for the tape log); "" for a plain play_sfx
static var sfx_requests: Array[StringName] = []  ## the last sounds asked for, oldest first (tests read it)


## Night 02 A4 (main's QA request): the one-shot sounds come from a small pool of players instead of a new player per sound. A fire-and-forget
## player that was still playing at exit kept its stream alive ("N resources still in use at exit", about 1 run in 5). A player lets go of its
## stream when it finishes and when it leaves the tree, and the pool is capped, so the oldest sound is cut when all of them are busy.
const SFX_POOL_MAX: int = 8
static var _sfx_pool: Array = []  ## untyped on purpose: a freed scene leaves freed players in here


## Stops every pooled sound player at once and lets go of its stream (tests, so a run does not end with sounds still playing).
static func stop_all_sfx() -> void:
	for q_var: Variant in _sfx_pool:
		if is_instance_valid(q_var):
			var q: AudioStreamPlayer = q_var as AudioStreamPlayer
			q.stop()
			q.stream = null


static func _take_player(tree: SceneTree) -> AudioStreamPlayer:
	var live: Array = []
	for q_var: Variant in _sfx_pool:
		if is_instance_valid(q_var) and (q_var as Node).is_inside_tree():
			live.append(q_var)
	_sfx_pool = live
	for q_var: Variant in _sfx_pool:
		var q: AudioStreamPlayer = q_var as AudioStreamPlayer
		if not q.playing:
			return q
	if _sfx_pool.size() >= SFX_POOL_MAX:
		var oldest: AudioStreamPlayer = _sfx_pool.pop_front() as AudioStreamPlayer
		_sfx_pool.append(oldest)
		oldest.stop()
		return oldest
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.bus = &"SFX"  # Night 02 S1: the options slider for sound effects (a missing bus falls back to Master)
	p.finished.connect(func() -> void: p.stream = null)
	p.tree_exiting.connect(func() -> void:
		p.stop()
		p.stream = null)
	FxSpawner.fx_root(tree).add_child(p)
	_sfx_pool.append(p)
	return p


## audio/sfx/<folder>/<name>.wav|ogg|mp3 by bare file name ("" if missing). Night 02 S1: audio/stingers/ is indexed too.
static func sfx_path(sfx_name: StringName) -> String:
	if _sfx_index.is_empty():
		for dir_name: String in DirAccess.get_directories_at(SFX_ROOT):
			for f: String in DirAccess.get_files_at(SFX_ROOT + dir_name):
				if f.get_extension() in ["wav", "ogg", "mp3"]:
					_sfx_index[f.get_basename()] = SFX_ROOT + dir_name + "/" + f
		for f: String in DirAccess.get_files_at(STINGER_ROOT):
			if f.get_extension() in ["wav", "ogg", "mp3"] and not _sfx_index.has(f.get_basename()):
				_sfx_index[f.get_basename()] = STINGER_ROOT + f
	return String(_sfx_index.get(String(sfx_name), ""))


## The damage of one hit: base x the move's multiplier x the tier's factor, with the remainder carried (hero moves only).
func tier_damage(base: int, mult: float) -> int:
	var raw: float = float(base) * mult
	if team != &"hero" or is_equal_approx(tier_mult, 1.0):
		return maxi(1, roundi(raw))
	var want: float = raw * tier_mult + _tier_carry
	var n: int = maxi(1, floori(want + 0.0001))
	_tier_carry = clampf(want - float(n), -1.0, 1.0)
	return n


func _resolve_hits() -> void:
	if hitbox == null or not hitbox.active:
		return
	var touched: Array[Hurtbox] = hitbox.scan(multi_hit)
	if team != &"hero" and data.parryable:  # Run 11 A3: a gold (parryable) melee blow is caught by the hero's parry area while his guard is up
		for hb: Hurtbox in ParryWard.melee_catch(hitbox):
			if not touched.has(hb):
				touched.append(hb)
	for hb: Hurtbox in touched:
		var info: HitInfo = HitInfo.from_attack(data, actor, facing, actor.global_position, 0, team)
		info.damage = tier_damage(data.damage, damage_mult)
		info.contact = hitbox.contact_point(hb)
		if data.input_kind == &"dash_attack":
			info.contact = hb.global_rect().get_center().round()  # Run 12 (critic b3): on the target, never in the air he is about to run through
		if crit_all or (team == &"hero" and Loadout.crit_roll()):  # Run 22 B ring 2: the level's crit chance (F2 R22 LEVEL RING 2, default OFF: never rolls)
			info.crit = true
			info.damage = maxi(info.damage + 1, roundi(float(info.damage) * crit_mult))
		if data.radial and hb.actor != null:  # a burst around the attacker pushes away from it, not along its facing
			var away: float = signf(hb.actor.global_position.x - actor.global_position.x)
			info.knockback.x = (away if away != 0.0 else float(facing)) * absf(info.knockback.x)
		info.riposte = damage_mult > 1.0
		if team == &"hero":  # Run 04B B1: the tier fills the freeze, the stun and the shake (F2 COMBAT > IMPACT); a victim reads them in on_hit
			Impact.prepare(info, data, tuning, float(data.damage) * damage_mult, tier_override, held_swings)
		else:
			info.hitstop_f = tuning.hitstop_frames(float(data.damage) * damage_mult, data.hitstop_tier) if tuning != null else 4
		hitbox.mark_hit(hb)
		if not hb.receive(info):
			continue
		hits += 1
		if first_hit_f < 0:
			first_hit_f = frame
		if team == &"hero":  # the contact frame: both sides freeze, the screen shakes and the hit sound plays in THIS tick
			Impact.land(actor.get_tree(), info, hb, actor, self_hitstop)
		else:
			if self_hitstop:
				actor.add_hitstop(info.hitstop_f)
			if hb.actor is Actor:
				(hb.actor as Actor).add_hitstop(info.hitstop_f)
		if data.push_px > 0 and hb.actor != null and hb.actor.has_method(&"knock"):
			hb.actor.call(&"knock", 1 if info.knockback.x >= 0.0 else -1, data.push_px)
		_impact(info)
		hit_landed.emit(info, hb, info.contact)
		Events.hit_landed.emit(actor, hb.actor, info.contact, info.damage)


func _impact(info: HitInfo) -> void:
	var tree: SceneTree = actor.get_tree()
	var ang: float = rad_to_deg(atan2(-info.knockback.y, absf(info.knockback.x))) * -1.0 if info.knockback != Vector2.ZERO else 0.0
	if actor is Hero and HeroFeel.on(&"r20a_spark_aim"):
		var ai: int = (actor as Hero).combat.aim_index
		if ai >= 0:
			ang = -(-90.0 + InputSampler.AIM_STEP_DEG * float(ai))  # Run 20 A (HeroFeel SPARK FOLLOWS THE SWING): the swing's own aim, not the push
	spark_angle = ang
	# Run 17 A: a Ferrum crit is the ringless spark star (the crit_hit ring read as a crosshair); other schools look for crit_hit_<type>
	var crit_id: StringName = Impact.crit_fx_for(data.type)
	var fid: StringName = crit_id if info.crit and FxSpawner.has_fx(crit_id) else data.impact_id()
	if fid == &"hit_impact" and actor is Hero and HeroFeel.on(&"r20a_warm_spark") and FxSpawner.has_fx(&"hit_spark_warm"):
		fid = &"hit_spark_warm"  # Run 20 A (HeroFeel WARM HIT SPARK, data/fx_picks.json r20a_spark): the ember spark with an ink outline reads on Desire's pale body
	if actor is Hero:
		fid = HitVariety.pick(fid, data)  # Run 21 C (F2 FX > R21 HIT VARIETY): the weapon's hits cycle 2-3 bursts; the last hit / charged one is big
		fid = HitVariety.blocked_look(fid, info)  # Run 23 A (F2 FX > R23 BLOCKED STEEL SPARK): a guarded front shows a steel spark, no damage burst
	impact_fx = fid
	if fid != &"":
		var spr: AnimatedSprite2D = FxSpawner.spawn_in(tree, fid, info.contact, facing, ang)
		if spr != null and not (actor is Hero):
			spr.z_index = -1  # Run 15 B (critic B1: her yellow burst covered him): an enemy's blow on the hero bursts BEHIND him, never over his body
	if data.spark_fx_id != &"" and not HitVariety.is_blocked(info):
		FxSpawner.spawn_in(tree, data.spark_fx_id, info.contact, facing, ang)
	if data.events.is_empty():
		Impact.play_hit(tree, info, data)  # Run 04B B1: the tier's sound slot (a boss blow has no recipe: its sfx_hit plays as before)
	else:
		_play_hit_events()  # Run 05 B4: the move's own event table owns its hit sounds


## The hero parried `info` with this move: the flash at the contact point, the clink, hit-stop for the parrier
## and the parried attacker. All of it comes from the move's AttackData (parry_fx_id, parry_sfx, parry_hitstop_f).
func parry_success(info: HitInfo, hero_pos: Vector2) -> void:
	var tree: SceneTree = actor.get_tree()
	var at: Vector2 = info.contact if info.contact != Vector2.ZERO else hero_pos + Vector2(float(facing) * 10.0, -26.0)
	if data.parry_fx_id != &"":
		FxSpawner.spawn_in(tree, data.parry_fx_id, at, facing, 0.0)
	if data.parry_sfx != &"":
		play_sfx(tree, data.parry_sfx)
	if self_hitstop:  # the hero on the ground never freezes on his own parry (Day 01: no attack stops his momentum)
		actor.add_hitstop(data.parry_hitstop_f)
	if info.attacker is Actor:
		(info.attacker as Actor).add_hitstop(data.parry_hitstop_f)


func _pogo() -> void:
	if not data.pogo or bounced or not data.is_active_frame(frame) or not pogo_cb.is_valid():
		return
	var r: Rect2 = data.hit_rect_at(frame)
	if r.has_area():
		if facing < 0:
			r = Rect2(-(r.position.x + r.size.x), r.position.y, r.size.x, r.size.y)
		if bool(pogo_cb.call(Rect2(actor.global_position + r.position, r.size))):
			bounced = true
			var frames: int = tuning.hitstop_frames(float(data.damage), data.hitstop_tier) if tuning != null else 3
			actor.add_hitstop(frames)
			pogo_bounced.emit()
