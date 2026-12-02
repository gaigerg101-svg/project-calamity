class_name Finisher
extends Node2D
## Run 05 lane B (M1 rooted finisher, M3 slam to root, B3 base finishers): one nature finisher in play. It spawns the effect (a pixelfx sheet in the
## owner's colour) at a ground point, mirrored by facing, into /World/Effects, and hits with the sheet's own pixels frame by frame (one box per
## frame, so the thorns hit while they rise; data/arc_rects.json) until the effect ends. Every body is hit once. Bosses take Poise from it
## (Impact tier "finisher"), never a full root. It lives under the hero's parent and frees itself; interrupting the hero does not cancel it
## (a blow that landed plays on, like a chained slash arc).
##
##   Finisher.fire(hero, &"fin_thorns", feet_pos, facing, &"ferrum", &"thorns")

static var log: Array[Dictionary] = []  ## {id, kind, weapon, pos, facing, tick}: every finisher fired (tests, proofs)
static var emitting: bool = false  ## true while a finisher's own Events.hit_landed goes out (HeroCombat's ranged string counter ignores those)
static var sound_log: Array[Dictionary] = []  ## {id, age, tick}: the sounds the finishers played (one per sheet hit frame; tests read it)
const LOG_MAX: int = 60
const COLOURS: Array[String] = ["umbra", "arcanum", "sagitta", "ferrum"]  ## fin_earth_spike_<weapon> shares fin_earth_spike's sounds
const PULL_PX_S: float = 150.0  ## the vine whip drags what it hits toward the hero (the hero himself is never moved)
const FALLBACK_LIFE_F: int = 28

var hero: Actor
var fx_id: StringName = &""
var weapon: StringName = &"ferrum"
var kind: StringName = &"thorns"
var facing: int = 1
var hits: int = 0
var age: int = 0
var box_log: Array[Rect2] = []  ## the global rect of every tick the box was live (tests)

var _hitbox: Hitbox = Hitbox.new()
var _data: AttackData = AttackData.new()
var _life_f: int = FALLBACK_LIFE_F
var _first_hit_f: int = 4  ## game frame (age) the box goes live
var _last_hit_f: int = 18
var _sound_ages: Array[int] = []  ## the ages (game frames) of the sheet's hit frames: one sound each (a thorn rising, the whip's crack)
var _sound_id: StringName = &""


## The fx id for a slam in the weapon's colour: fin_earth_spike_<weapon> when that sheet exists, else the base one.
static func slam_id(weapon_type: StringName) -> StringName:
	var coloured: StringName = StringName("fin_earth_spike_%s" % weapon_type)
	return coloured if FxSpawner.has_fx(coloured) else &"fin_earth_spike"


## The registry id this finisher plays on each of its sheet hit frames: <fx>_tick (a thorn per frame) or <fx>_hit; the colour variants of the earth
## spike use the base ones. &"" when the sheet (a path's art) has no sound yet.
static func sound_id_for(id: StringName) -> StringName:
	var base: String = String(id)
	for c: String in COLOURS:
		base = base.trim_suffix("_" + c)
	for suffix: String in ["_tick", "_hit"]:
		if SoundCues.has_id(StringName(base + suffix)) and SoundCues.id_layers(StringName(base + suffix)).size() > 0:
			return StringName(base + suffix)
	return &""


static func fire(h: Actor, id: StringName, pos: Vector2, face: int, weapon_type: StringName, finisher_kind: StringName) -> Finisher:
	var f: Finisher = Finisher.new()
	f.hero = h
	f.fx_id = id
	f.weapon = weapon_type
	f.kind = finisher_kind
	f.facing = face
	f.name = "Finisher_%s" % id
	h.get_parent().add_child(f)
	f.global_position = pos.round()
	f._start()
	log.append({"id": id, "kind": finisher_kind, "weapon": weapon_type, "pos": pos.round(), "facing": face, "tick": Engine.get_physics_frames()})
	if log.size() > LOG_MAX:
		log.pop_front()
	if Bridge.playing:
		Bridge.event(&"finisher", {"id": String(id), "weapon": String(weapon_type), "finisher": String(finisher_kind), "facing": face})
	return f


func _start() -> void:
	_data.id = fx_id
	_data.type = weapon
	_data.impact_tier = Impact.FINISHER
	_data.damage = CombatConfig.get_i("finisher", "slam_damage" if kind == &"slam" else "thorns_damage", 3)
	_data.knockback_px_s = Vector2(160.0, -80.0)
	_data.hitstop_tier = 3
	_hitbox.team = &"hero"
	_hitbox.name = "FinisherHitbox"
	add_child(_hitbox)
	# the sprite: pivot on this node's position, mirrored by facing (FxSpawner rounds, flips, never scales or rotates)
	FxSpawner.spawn_in(get_tree(), fx_id, global_position, facing, 0.0)
	if ArcRects.has(fx_id):
		var fps: float = ArcRects.fps(fx_id)
		var hf: PackedInt32Array = ArcRects.hit_frames(fx_id)
		var first_sheet: int = hf[0] if hf.size() > 0 else 0
		var last_sheet: int = hf[hf.size() - 1] if hf.size() > 0 else 0
		_first_hit_f = int(floorf(float(first_sheet) * 60.0 / fps))
		# the box stays live while the thing rises: up to 10 sheet frames past the last strike frame, never past the sheet's end
		var end_sheet: int = mini(ArcRects.frames(fx_id) - 1, last_sheet + 10)
		_last_hit_f = int(ceilf(float(end_sheet + 1) * 60.0 / fps))
		_life_f = int(ceilf(float(ArcRects.frames(fx_id)) * 60.0 / fps))
		for hfv: int in hf:
			_sound_ages.append(int(floorf(float(hfv) * 60.0 / fps)))
	_sound_id = sound_id_for(fx_id)


func _physics_process(_delta: float) -> void:
	if hero == null or not is_instance_valid(hero):
		queue_free()
		return
	age += 1  # the sprite is a world effect and keeps playing through the hero's hit-stop, so the boxes keep pace with it
	if _sound_id != &"" and _sound_ages.has(age):  # one sound per sheet hit frame: a tick for each thorn as it rises
		sound_log.append({"id": _sound_id, "age": age, "tick": Engine.get_physics_frames()})
		if sound_log.size() > LOG_MAX * 4:
			sound_log.pop_front()
		SoundCues.play_id(get_tree(), _sound_id)
	if age >= _life_f:
		_hitbox.deactivate()
		queue_free()
		return
	var r: Rect2 = _rect_now()
	if age < _first_hit_f or age > _last_hit_f or not r.has_area():
		_hitbox.deactivate()
		return
	_hitbox.activate(r, facing)
	box_log.append(_hitbox.global_rect())
	for hb: Hurtbox in _hitbox.scan(false):
		_hit(hb)


func _rect_now() -> Rect2:
	if ArcRects.has(fx_id):
		var sf: int = ArcRects.sheet_frame(fx_id, age)
		var r: Rect2 = ArcRects.frame_rect(fx_id, 0.0, sf)
		return ArcRects.grown(r, CombatConfig.get_f("arcs", "hit_grow", 0.25))
	# no sheet data yet: a plain box (thorns race forward, a spike bursts around the point)
	if kind == &"slam":
		return Rect2(-34, -40, 68, 40)
	var reach: float = lerpf(24.0, 150.0, clampf(float(age - _first_hit_f) / 14.0, 0.0, 1.0))
	return Rect2(8, -34, reach, 34)


func _hit(hb: Hurtbox) -> void:
	var info: HitInfo = HitInfo.from_attack(_data, hero, facing, global_position, 0, &"hero")
	info.damage = _data.damage
	info.contact = _hitbox.contact_point(hb)
	Impact.prepare(info, _data, null, float(_data.damage))
	if kind == &"vine_whip" and hb.actor is Node2D:  # B3: the whip pulls IN (toward the hero); a boss only loses poise (tier "finisher"), never a root
		var to_hero: float = signf(hero.global_position.x - (hb.actor as Node2D).global_position.x)
		info.knockback = Vector2(to_hero * PULL_PX_S, -30.0)
		var vp: Vector2 = (hb.actor as Node2D).global_position
		info.source_pos = Vector2(vp.x - to_hero * 40.0, vp.y)  # a dummy slides AWAY from the source: put the source behind the target
	info.hitstop_f = mini(info.hitstop_f, CombatConfig.get_i("finisher", "hitstop_cap_f", 4))  # the blow that started it already froze both sides; the thorns only add a beat
	_hitbox.mark_hit(hb)
	if not hb.receive(info):
		return
	hits += 1
	Impact.land(get_tree(), info, hb, hero, false)
	FxSpawner.spawn_in(get_tree(), AttackData.impact_for(weapon), info.contact, facing, 0.0)
	emitting = true
	Events.hit_landed.emit(hero, hb.actor, info.contact, info.damage)
	emitting = false
