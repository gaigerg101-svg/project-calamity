class_name StatusEffects
extends RefCounted
## Run 05 lane C (C3, session 2): the statuses of the upgrade paths do something. Sword Blood = bleeding, Sword Ember = burning, Magic Storm = shocked
## (the others read `UpgradePaths.status_on_hit` too, so cursed, poisoned and frozen only need a row in DEFS and a sprite).
##
## It listens to `Events.hit_landed(attacker, victim, pos, damage)` (emitted by melee swings, finishers and shots alike) and touches no combat file:
##   1. the attacker must be the Hero and the victim a body that has a `health` (Health). Bosses and dummies do; anything else is skipped.
##   2. the weapon and the combo hit number come from the hero's current attack (`combat.runner.data`: its type, and the digit at the end of its id;
##      an attack with a finisher counts as hit 3), then `UpgradePaths.status_on_hit(weapon, hit)` says which status this hit applies (tier 4 up).
##   3. a `Mark` node under the victim keeps the status: a small sprite loop (status_<name>, a pixelfx fork) on the body and damage over time through the
##      victim's own Health. Hitting again refreshes the time (statuses do not stack, they restart).
## Damage over time never kills and never takes the last point: it stops 1 above the Health floor, so a boss still dies, phases and pleas only by the
## real blow that does it (`Health.floor_hp` keeps a boss's plea rule too). No change to Health, Hitbox, HeroCombat or the bosses.
## F2 > PATHS > STATUS ON HITS (default ON; OFF = no status is ever applied).
const TAB: String = "PATHS"
## kind -> {fx: sprite id, base_f: frames at tier 4, per_tier_f: frames added per tier above 4, interval_f: frames between ticks at tier 4,
## dmg: damage per tick at tier 4, color: the damage number}
const DEFS: Dictionary[StringName, Dictionary] = {
	&"bleeding": {"fx": &"status_bleeding", "base_f": 150, "per_tier_f": 15, "interval_f": 24, "dmg": 1, "color": Color("ff7a66")},
	&"burning": {"fx": &"status_burning", "base_f": 120, "per_tier_f": 12, "interval_f": 18, "dmg": 1, "color": Color("ffc934")},
	&"shocked": {"fx": &"status_shocked", "base_f": 90, "per_tier_f": 9, "interval_f": 30, "dmg": 1, "color": Color("d0c8ff")},
}
const MARK_PREFIX: String = "Status_"

static var log: Array[Dictionary] = []  ## {kind, victim, weapon, hit, tick}: every status applied (tests, proofs)
const LOG_MAX: int = 80
## The magic finisher (the sword has lane B's third-hit finisher; magic has none yet): 3 magic hits within MAGIC_FIN_WINDOW_F frames (a chain, a volley of
## missiles, a few bolts) raise the PATH's finisher on the body that was hit (tier 4 and up, art drawn), and the next one waits MAGIC_FIN_GAP_F frames.
const MAGIC_FIN_HITS: int = 3
const MAGIC_FIN_WINDOW_F: int = 60
const MAGIC_FIN_GAP_F: int = 75
const MAGIC_FIN_AHEAD_PX: float = 44.0  ## the finisher art is centred this far in front of its origin, so its origin sits this far before the body
static var _recent_magic: Array[int] = []
static var _fin_block_until: int = -1


static func register_f2() -> void:
	pass  # Run 22: its F2 rows retired (RETIRE_LIST R22-L*)


static func enabled() -> bool:
	return true


## Hook the listener to the game's signal bus (once). Called from the hero rig's F2 registration, so any scene with a hero has it; tests call it too.
static func connect_events() -> void:
	if not Events.hit_landed.is_connected(on_hit_landed):
		Events.hit_landed.connect(on_hit_landed)


static func disconnect_events() -> void:
	if Events.hit_landed.is_connected(on_hit_landed):
		Events.hit_landed.disconnect(on_hit_landed)


## The combo hit number (1-based) of an attack: the digit at the end of its id (ferrum_slash_3, umbra_flurry_3), a finisher counts as 3, else 1.
static func hit_index(d: AttackData) -> int:
	if d == null:
		return 1
	if d.finisher_fx != &"":
		return 3
	var s: String = String(d.id).trim_suffix("_pl")
	if s.length() > 0 and s[s.length() - 1] >= "1" and s[s.length() - 1] <= "9":
		return int(s[s.length() - 1])
	return 1


static func health_of(victim: Node) -> Health:
	if victim == null or not is_instance_valid(victim):
		return null
	var h: Variant = victim.get(&"health")
	return h as Health if h is Health else null


static func on_hit_landed(attacker: Node, victim: Node, _pos: Vector2, _damage: int) -> void:
	if not enabled() or not (attacker is Hero) or victim == attacker:
		return
	var hero: Hero = attacker as Hero
	var d: AttackData = hero.combat.runner.data
	if d == null:
		return
	var status: StringName = UpgradePaths.status_on_hit(d.type, hit_index(d))
	if status != &"":
		apply(victim, status, d.type, hit_index(d))
	if d.type == &"arcanum" and victim is Node2D:
		magic_finisher(hero, victim as Node2D)


## Counts a magic hit; on the third inside the window raises the path's finisher (and the Ichor extras) at the body. Returns true when it fired.
static func magic_finisher(hero: Hero, victim: Node2D) -> bool:
	if UpgradePaths.path_of(&"arcanum") == &"":
		return false
	var now: int = Engine.get_physics_frames()
	if now < _fin_block_until:
		return false  # the finisher's own hits land here too: they never raise another one
	_recent_magic.append(now)
	while not _recent_magic.is_empty() and now - _recent_magic[0] > MAGIC_FIN_WINDOW_F:
		_recent_magic.pop_front()
	if _recent_magic.size() < MAGIC_FIN_HITS:
		return false
	var id: StringName = UpgradePaths.finisher(&"arcanum", &"")
	if id == &"" or not hero.is_inside_tree():
		return false
	_recent_magic.clear()
	_fin_block_until = now + MAGIC_FIN_GAP_F
	var face: int = 1 if victim.global_position.x >= hero.global_position.x else -1
	var origin: Vector2 = victim.global_position - Vector2(MAGIC_FIN_AHEAD_PX * float(face), 0.0)
	Finisher.fire(hero, id, origin, face, &"arcanum", id)
	for extra: StringName in UpgradePaths.finisher_extras(&"arcanum"):
		Finisher.fire(hero, extra, origin, face, &"arcanum", extra)
	return true


static func reset_magic_finisher() -> void:
	_recent_magic.clear()
	_fin_block_until = -1


## Puts `status` on `victim` (or restarts it). Returns the Mark, or null when the victim cannot take it.
static func apply(victim: Node, status: StringName, weapon: StringName = &"", hit: int = 0) -> Mark:
	if not DEFS.has(status) or health_of(victim) == null or not (victim is Node2D) or not victim.is_inside_tree():
		return null
	var def: Dictionary = DEFS[status]
	var tier: int = maxi(4, UpgradePaths.tier(weapon) if weapon != &"" else 4)
	var frames: int = int(def["base_f"]) + int(def["per_tier_f"]) * (tier - 4)
	var mark: Mark = victim.get_node_or_null(MARK_PREFIX + String(status)) as Mark
	if mark == null:
		mark = Mark.new()
		mark.name = MARK_PREFIX + String(status)
		mark.victim = victim as Node2D
		mark.kind = status
		victim.add_child(mark)
	mark.restart(frames, interval_f(status, tier), dmg_of(status, tier))
	log.append({"kind": status, "victim": victim, "weapon": weapon, "hit": hit, "tick": Engine.get_physics_frames()})
	if log.size() > LOG_MAX:
		log.pop_front()
	return mark


## Frames between ticks: the tier-4 value, 25 % faster from tier 6.
static func interval_f(status: StringName, tier: int) -> int:
	var base: int = int(DEFS[status]["interval_f"])
	return maxi(6, roundi(float(base) * (0.75 if tier >= 6 else 1.0)))


## Damage per tick: the tier-4 value, double at tier 8 (the Ichor version).
static func dmg_of(status: StringName, tier: int) -> int:
	return int(DEFS[status]["dmg"]) * (2 if tier >= 8 else 1)


## One damage tick through the victim's Health. Never kills, never takes the last point, never touches an invulnerable body. Returns the damage dealt.
static func dot(h: Health, amount: int) -> int:
	if h == null or h.invulnerable or h.is_dead() or amount <= 0:
		return 0
	var stop: int = maxi(h.floor_hp, 1)
	var dealt: int = mini(amount, h.hp - stop)
	if dealt <= 0:
		return 0
	return h.take(dealt)


static func active_on(victim: Node) -> Array[StringName]:
	var out: Array[StringName] = []
	if victim == null or not is_instance_valid(victim):
		return out
	for k: StringName in DEFS:
		if victim.get_node_or_null(MARK_PREFIX + String(k)) != null:
			out.append(k)
	return out


## One status on one body: the sprite loop and the ticks. It lives under the victim, so it moves with it and goes when it is freed.
class Mark extends Node2D:
	var victim: Node2D
	var kind: StringName = &"bleeding"
	var left_f: int = 0
	var interval_f: int = 24
	var dmg: int = 1
	var ticks: int = 0  ## damage ticks that dealt something (tests)
	var dealt_total: int = 0
	var sprite: AnimatedSprite2D
	var _age: int = 0

	func _ready() -> void:
		z_index = 1
		sprite = AnimatedSprite2D.new()
		sprite.name = "Loop"
		var anim: StringName = FxSpawner.configure(sprite, StringName(String(StatusEffects.DEFS[kind]["fx"])), 1, 0.0)
		if anim != &"":
			add_child(sprite)
			sprite.play(anim)
		else:
			sprite.free()
			sprite = null
		_place()

	func restart(frames: int, every: int, per_tick: int) -> void:
		left_f = maxi(left_f, frames)
		interval_f = every
		dmg = maxi(dmg, per_tick)

	## The loop sits on the body's hurtbox: centred on it, feet on its bottom for a body up to 64 px tall, higher up on a bigger one (a boss).
	func _place() -> void:
		var r: Rect2 = body_rect()
		var x: float = r.get_center().x
		var y: float = r.end.y if r.size.y <= 64.0 else r.end.y - r.size.y * 0.2
		position = Vector2(x, y).round()

	func body_rect() -> Rect2:
		for c: Node in victim.get_children():
			if c is Hurtbox:
				var hb: Hurtbox = c as Hurtbox
				return Rect2(hb.position + hb.rect.position, hb.rect.size)
		return Rect2(-8.0, -32.0, 16.0, 32.0)

	func _physics_process(_delta: float) -> void:
		var h: Health = StatusEffects.health_of(victim)
		if h == null or h.is_dead() or not StatusEffects.enabled():
			queue_free()
			return
		_age += 1
		left_f -= 1
		_place()
		if _age % interval_f == 0:
			var dealt: int = StatusEffects.dot(h, dmg)
			if dealt > 0:
				ticks += 1
				dealt_total += dealt
				var numbers: Variant = victim.get(&"show_numbers")
				if numbers is bool and bool(numbers) and is_inside_tree():
					DamageNumber.spawn(get_tree(), victim.global_position + Vector2(0.0, -52.0), dealt, StatusEffects.DEFS[kind]["color"] as Color)
		if left_f <= 0:
			queue_free()
