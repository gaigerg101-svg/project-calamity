class_name AnchorShock
extends Node2D
## Run 15 lane D: the Anchor Greaves' shockwave (game/relics/boots.gd). A low box that runs out both ways along the floor from his feet
## over GROW_F ticks (the gold floor ring, beat_rings, marks it; land_hard was cut: its ring is a 1 px dotted ellipse), hitting every foe it touches once: the
## shock's damage, knocked away from the centre and up. Bosses take it like any hit. It lives under the hero's parent and frees itself.

const GROW_F: int = 8  ## ticks the box takes to reach full reach
const LIFE_F: int = 12
const HEIGHT_PX: float = 22.0

static var log: Array[Dictionary] = []  ## {pos, reach, hits, tick} (tests)

var hero: Actor
var reach: float = 44.0
var damage: int = 2
var hits: int = 0
var age: int = 0
var box_log: Array[Rect2] = []
var floor_ring: bool = true  ## Run 19 A (the lead: a flat gold ring and a dotted line drawn in mid-air in the Fall): the floor ring only on a floor

var _hitbox: Hitbox = Hitbox.new()
var _data: AttackData = AttackData.new()


static func fire(h: Actor, feet: Vector2, reach_px: float, dmg: int, on_floor: bool = true) -> AnchorShock:
	var s: AnchorShock = AnchorShock.new()
	s.floor_ring = on_floor
	s.hero = h
	s.reach = reach_px
	s.damage = dmg
	s.name = "AnchorShock"
	h.get_parent().add_child(s)
	s.global_position = feet.round()
	s._start()
	log.append({"pos": feet.round(), "reach": reach_px, "tick": Engine.get_physics_frames()})
	if log.size() > 40:
		log.pop_front()
	return s


func _start() -> void:
	_data.id = &"anchor_shock"
	_data.type = &"boots"
	_data.damage = damage
	_data.knockback_px_s = Vector2(180.0, -150.0)
	_data.hitstop_tier = 1
	_hitbox.team = &"hero"
	_hitbox.name = "AnchorShockHitbox"
	add_child(_hitbox)
	if not floor_ring:
		var sp: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), &"hit_spark", global_position + Vector2(0.0, -6.0), 1, 0.0)  # in the air (the slam met a foe): a plain spark, never the gold floor ring (gold = parry)
		if sp != null:
			sp.self_modulate = Color(1.2, 1.2, 1.3, 1.0)
	else:
		FxSpawner.spawn_in(get_tree(), &"beat_rings", global_position + Vector2(0.0, -2.0), 1, 0.0)  # Run 15 D (critic b1: the shock was a faint dust line): the flat gold ring on the floor (fx pick row 74; the red sp_spin_ring is a danger colour)
	Juice.shake(2, 8, 1.0, &"anchor_slam")
	SoundCues.play_id(get_tree(), &"boots_anchor_slam")  # new id: silent until GG picks


func rect_now() -> Rect2:
	var w: float = lerpf(10.0, reach, clampf(float(age) / float(GROW_F), 0.0, 1.0))
	return Rect2(-w, -HEIGHT_PX, w * 2.0, HEIGHT_PX + 2.0)


func _physics_process(_delta: float) -> void:
	if hero == null or not is_instance_valid(hero):
		queue_free()
		return
	age += 1
	if age > LIFE_F or damage <= 0:
		_hitbox.deactivate()
		queue_free()
		return
	_hitbox.activate(rect_now(), 1)
	box_log.append(_hitbox.global_rect())
	for hb: Hurtbox in _hitbox.scan(false):
		_hit(hb)


func _hit(hb: Hurtbox) -> void:
	var side: int = 1
	if hb.actor is Node2D:
		side = 1 if (hb.actor as Node2D).global_position.x >= global_position.x else -1
	var info: HitInfo = HitInfo.from_attack(_data, hero, side, global_position, 0, &"hero")
	info.damage = damage
	info.contact = _hitbox.contact_point(hb)
	Impact.prepare(info, _data, null, float(damage))
	info.knockback = Vector2(float(side) * absf(_data.knockback_px_s.x), _data.knockback_px_s.y)
	info.source_pos = global_position
	_hitbox.mark_hit(hb)
	if not hb.receive(info):
		return
	hits += 1
	if not log.is_empty():
		log[log.size() - 1]["hits"] = hits
	Impact.land(get_tree(), info, hb, hero, false)
	Events.hit_landed.emit(hero, hb.actor, info.contact, info.damage)
