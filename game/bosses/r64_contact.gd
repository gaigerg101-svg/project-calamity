class_name R64Contact
extends RefCounted
## Run 64 lane B, P5 (GG 2 Dec 07:56: "all the bosses need contact damage like a terraria boss so if you even walk into them you take damage and it
## doesnt just hit back to back you still have invincibility frames"). BOSSES > R64 CONTACT (`r64_contact`, the SNOW BOSS tab; read through `on()`).
## THE ONE PLACE for body contact on every boss (lane H's Iron Procession and Headmaster use it too):
##   touching a boss's BODY (the parts its owner passes: its drawn body or its hurtbox rects, never an empty box) costs `damage` (1), pushes him out of
##   the body to the side away from the part, then `iframes_f` (60) ticks of invulnerability to EVERYTHING (the hero's own hurt grace and its flicker:
##   every blow, shot and touch is refused while it runs). No stagger: he keeps control at once (the Run 63 lead's lever: a stagger let a move land).
##   While he is invulnerable for any reason (this grace, a blow's grace, a dash's own frames) a touch does nothing and the body lets him through:
##   standing still in a boss costs at most one point per grace, never a chain, and nothing can hold him (the no-input probe proves both).
##   A touch that would empty his HP goes through `Hero.take_hit` (the death look, the death card or the arena's retry).
## The owner decides WHEN (an empty parts list = no contact this tick: its intro, a cutscene, its plea, its death, a phase change it calls a breather).
## Numbers are data: `data/bosses/r64_contact.json` ("default" + a block per boss id laid over it).
##
## Use (one instance per boss, the last word of the boss's tick):
##   var contact: R64Contact = R64Contact.new(&"rot_serpent")
##   if R64Contact.on(): contact.tick(hero, parts)        # parts: Array[Rect2], global, this tick's body
## Helpers: R64Contact.hurtbox_rects(boss) (the boss's own enabled hurtboxes), R64Contact.hero_rect(hero), R64Rim (the crimson rim on sprites).

const DATA: String = "res://data/bosses/r64_contact.json"
const RIM: Color = Color(0.7529, 0.1647, 0.3529, 1.0)  ## #c02a5a crimson-magenta: danger (gold is parry only, never here)
const ROW: StringName = &"r64_contact"
static var force: int = -1  ## tests, probes and readers: 1 = ON, 0 = OFF, -1 = the row
static var _d: Dictionary = {}

var boss_id: StringName = &""
var touches: int = 0  ## touches that cost HP
var refused: int = 0  ## ticks he overlapped the body while invulnerable (no cost: the grace)
var overlap_f: int = 0  ## ticks he overlapped the body at all
var log: Array[Dictionary] = []  ## {t (the hero's tick), part, hp (after), at: [x, y], pushed (px)}
var last_t: int = -99999  ## the hero's tick of the last touch that cost HP


func _init(id: StringName = &"") -> void:
	boss_id = id


static func on() -> bool:
	if force >= 0:
		return force == 1
	return R64Scope.contact()


static func cfg_all() -> Dictionary:
	if _d.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_d = parsed if parsed is Dictionary else {}
	return _d


## The rule's numbers for one boss: "default" with the boss's own block laid over it.
static func cfg(id: StringName) -> Dictionary:
	var all: Dictionary = cfg_all()
	var out: Dictionary = (all.get("default", {}) as Dictionary).duplicate(true)
	var own: Dictionary = all.get(String(id), {}) as Dictionary
	for k: Variant in own.keys():
		if not String(k).begins_with("_"):
			out[k] = own[k]
	return out


func num(key: String, fallback: float) -> float:
	return float(cfg(boss_id).get(key, fallback))


## His body: the hero's own enabled hurtbox (what every blow reads), else a 16 x 40 box at his feet.
static func hero_rect(hero: Node2D) -> Rect2:
	if hero == null or not hero.is_inside_tree():
		return Rect2()
	for n: Node in hero.get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb != null and hb.enabled and hb.team == &"hero" and hb.is_inside_tree():
			return hb.global_rect()
	return Rect2(hero.global_position - Vector2(8.0, 40.0), Vector2(16.0, 40.0))


## The boss's own body as its hurtboxes (the boxes his blows land on): every enabled Hurtbox under `owner` that is not the hero's.
static func hurtbox_rects(owner: Node) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if owner == null or not owner.is_inside_tree():
		return out
	for n: Node in owner.get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team == &"hero" or not hb.is_inside_tree():
			continue
		if hb == owner or owner.is_ancestor_of(hb):
			var r: Rect2 = hb.global_rect()
			if r.size.x > 0.0 and r.size.y > 0.0:
				out.append(r)
	return out


## One tick of the rule. `parts`: the body this tick (global rects). Returns true when a touch cost HP this tick.
func tick(hero: Hero, parts: Array[Rect2]) -> bool:
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree() or parts.is_empty():
		return false
	if hero.hp <= 0 or hero.state == &"hurt":
		return false  # dying, or the hazard blink back to safe ground
	var hr: Rect2 = hero_rect(hero)
	if hr.size.x <= 0.0:
		return false
	var inset: float = num("inset_px", 2.0)
	var hit: int = -1
	var part: Rect2 = Rect2()
	for i: int in parts.size():
		var p: Rect2 = parts[i].grow(-inset)
		if p.size.x > 0.0 and p.size.y > 0.0 and p.intersects(hr):
			hit = i
			part = p
			break
	if hit < 0:
		return false
	overlap_f += 1
	if hero.invulnerable:
		refused += 1
		return false  # the grace (any source): no cost, and the body lets him through: never a chain, never a lock
	var dmg: int = maxi(1, int(num("damage", 1.0)))
	var at: Vector2 = part.get_center()
	var away: float = signf(hr.get_center().x - at.x)
	if away == 0.0:
		away = -float(hero.facing)
	var knock: Array = cfg(boss_id).get("knock", [150.0, -140.0]) as Array
	var kn: Vector2 = Vector2(float(knock[0]), float(knock[1]))
	if hero.hp - dmg <= 0:
		hero.take_hit(dmg, at, kn)  # the ordinary death path (the death look, the card or the arena's retry)
		_note(hero, hit, at, 0)
		return true
	var pushed: int = _push_out(hero, parts, away, inset)
	_cost(hero, dmg, away, kn, part.intersection(hr).get_center())
	_note(hero, hit, at, pushed)
	return true


## The same rule read on the DRAWN body (the walkthrough's silhouette reader, DrawnOverlap: its opaque pixels on his, his weapon and effects left
## out): a touch is `min_px` (data "drawn_px", 12) shared pixels. For bosses drawn as sprites (Rimefang, Desire). `body` is the node whose visible
## Sprite2D / AnimatedSprite2D children are the body. Returns true when a touch cost HP this tick.
func tick_drawn(hero: Hero, body: Node2D) -> bool:
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree() or body == null or not is_instance_valid(body):
		return false
	if hero.hp <= 0 or hero.state == &"hurt":
		return false
	var min_px: int = int(num("drawn_px", 12.0))
	last_shared = DrawnOverlap.shared(body, hero)
	if last_shared < min_px:
		return false
	overlap_f += 1
	if hero.invulnerable:
		refused += 1
		return false
	var dmg: int = maxi(1, int(num("damage", 1.0)))
	var dr: Rect2 = DrawnOverlap.drawn_rect(body)
	var at: Vector2 = dr.get_center()
	var hr: Rect2 = hero_rect(hero)
	var away: float = signf(hr.get_center().x - at.x)
	if away == 0.0:
		away = -float(hero.facing)
	var knock: Array = cfg(boss_id).get("knock", [150.0, -140.0]) as Array
	var kn: Vector2 = Vector2(float(knock[0]), float(knock[1]))
	if hero.hp - dmg <= 0:
		hero.take_hit(dmg, at, kn)
		_note(hero, 0, at, 0)
		return true
	var p0: Vector2 = hero.global_position
	var pushed: int = 0
	var max_px: float = num("push_px", 48.0)
	var done: bool = false
	for sd: float in [away, -away]:
		var dx: float = 8.0
		while dx <= max_px + 0.1 and not done:
			hero.global_position = p0
			hero.move_and_collide(Vector2(sd * dx, 0.0))
			if DrawnOverlap.shared(body, hero) < min_px:
				pushed = roundi(absf(hero.global_position.x - p0.x))
				done = true
			dx += 8.0
		if done:
			break
	if not done:
		hero.global_position = p0
	_cost(hero, dmg, away, kn, hr.intersection(dr).get_center() if hr.intersects(dr) else hr.get_center())
	_note(hero, 0, at, pushed)
	return true


var last_shared: int = 0  ## tick_drawn: the last tick's shared drawn pixels (probes)


## The cost of a touch (both readers): the HP, the knock away from the body, the grace to everything with his own flicker, the hurt feel, a spark.
func _cost(hero: Hero, dmg: int, away: float, kn: Vector2, spark: Vector2) -> void:
	hero.hp -= dmg
	hero.velocity = Vector2(away * kn.x, minf(hero.velocity.y, kn.y))
	hero.hurt_iframes = true
	hero._hurt_safe_until = hero.tick + int(num("iframes_f", 60.0))
	hero._hurt_flash()
	R35Combat.hurt_feel(hero)
	FxSpawner.spawn_in(hero.get_tree(), &"hit_spark", spark.round(), 1, 0.0)
	Events.hero_hurt.emit(hero.global_position, dmg)


func _note(hero: Hero, hit: int, at: Vector2, pushed: int) -> void:
	touches += 1
	last_t = hero.tick
	log.append({"t": hero.tick, "part": hit, "hp": hero.hp, "at": [roundi(at.x), roundi(at.y)], "pushed": pushed})
	if log.size() > 400:
		log.pop_front()


## Out of the body, sideways: `away` first, then the other way, in steps up to `push_px` (a wall stops him: move_and_collide). Returns the px moved
## (0 when no side was clear: he is invulnerable for the whole grace and walks out himself).
func _push_out(hero: Hero, parts: Array[Rect2], away: float, inset: float) -> int:
	var p0: Vector2 = hero.global_position
	var max_px: float = num("push_px", 48.0)
	for sd: float in [away, -away]:
		var dx: float = 8.0
		while dx <= max_px + 0.1:
			hero.global_position = p0
			hero.move_and_collide(Vector2(sd * dx, 0.0))
			if not _touching(hero_rect(hero), parts, inset):
				return roundi(absf(hero.global_position.x - p0.x))
			dx += 8.0
	hero.global_position = p0
	return 0


static func _touching(hr: Rect2, parts: Array[Rect2], inset: float) -> bool:
	for r: Rect2 in parts:
		var p: Rect2 = r.grow(-inset)
		if p.size.x > 0.0 and p.size.y > 0.0 and p.intersects(hr):
			return true
	return false
