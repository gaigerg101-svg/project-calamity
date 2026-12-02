class_name HitFxCap
extends RefCounted
## Run 25 lane A (item 3; GG, 15 Nov: "too many of them that are layered and they're not placed accurately"): the hit effects stop stacking.
## Every hit-layer sheet that FxSpawner.spawn_in puts in the world (the damage burst, the spark, the special's burst, a shot's impact, the parry
## flash, the steel spark) is counted per hit point: at most CAP layers still playing within RADIUS px. A third layer on the same point: the
## strongest wins (the bigger drawing; a tie keeps the one already playing). Each layer is put on the contact point itself (its drawing's
## centre on the point), and one that would cover more than half his body goes behind him.
## F2 FX > R25 HIT FX CAP (ON). OFF = Run 24 (every layer, as each sheet's pivot puts it).

const ROW: StringName = &"r25a_hit_fx_cap"
const CAP: int = 2
const RADIUS: float = 12.0
## A sheet is a hit layer when its id starts with one of these (data/fx_catalog*.json: the damage bursts, the variety and big hits, the
## specials' hits, the crit star, the sparks, the steel block spark, the parry flash) and is not a tier-up look (hit_r22a_tier*: a moment on
## him, not a hit).
const PREFIXES: Array[String] = ["hit_", "crit_", "parry_flash", "r29f_hit_", "r29f_punch", "r29f_kick_rise"]  # Run 29 F: the crunch's pixelfx tiers are hit layers (capped, centred on the contact)
const NOT: Array[String] = ["tierup", "tierbig"]

static var live: Array[Dictionary] = []  ## {sprite, id, at, rank, tick}
static var refused: int = 0  ## tests and the probe
static var replaced: int = 0
static var log: Array[String] = []


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("FX", ROW, "R25 HIT FX CAP", "ON (Run 25, GG: 'too many of them that are layered'): at most 2 hit effects on one hit point at once (the strongest wins), each centred on the contact point. OFF: every layer, as Run 24", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func reset_for_test() -> void:
	live.clear()
	refused = 0
	replaced = 0
	behind = 0
	log.clear()


static func is_hit_layer(id: StringName) -> bool:
	var s: String = String(id)
	for n: String in NOT:
		if s.contains(n):
			return false
	for p: String in PREFIXES:
		if s.begins_with(p):
			return true
	return false


## The layer's strength: its drawing's size (the biggest frame), so a big burst beats a spark.
static func rank_of(sprite: AnimatedSprite2D) -> int:
	if sprite == null or sprite.sprite_frames == null:
		return 0
	var best: int = 0
	var anim: StringName = sprite.animation
	if not sprite.sprite_frames.has_animation(anim):
		return 0
	for i: int in sprite.sprite_frames.get_frame_count(anim):
		var t: Texture2D = sprite.sprite_frames.get_frame_texture(anim, i)
		if t != null:
			best = maxi(best, int(t.get_width() * t.get_height()))
	return best


## FxSpawner.spawn_in asks before it adds `sprite` (configured, not in the tree): true = add it. A weaker third layer is refused; a stronger
## one takes the weakest's place (that one is freed at once).
static func admit(game_id: StringName, at: Vector2, sprite: AnimatedSprite2D) -> bool:
	if not is_hit_layer(game_id):
		return true
	if sprite != null:
		sprite.set_meta(&"contact", at)  # the probe and the tests measure from it
	if not on():
		return true
	var now: int = Engine.get_physics_frames()
	_prune(now)
	var rank: int = rank_of(sprite)
	var me: Dictionary = {"sprite": sprite, "id": game_id, "at": at, "rank": rank, "tick": now}
	# Every point near the new layer (its own, and each neighbour's) may hold at most CAP layers within RADIUS px: while one holds more, the
	# weakest of the new layer and its neighbours goes (the new one first on a tie: the one already playing stays).
	var guard: int = 0
	while _crowded(me) and guard < 8:
		guard += 1
		var weakest: Dictionary = me
		for e: Dictionary in live:
			if (e["at"] as Vector2).distance_to(at) <= RADIUS and int(e["rank"]) < int(weakest["rank"]):
				weakest = e
		if weakest == me:
			refused += 1
			log.append("refused %s at %s (rank %d)" % [game_id, at, rank])
			return false
		var w: Variant = weakest["sprite"]
		if is_instance_valid(w):
			(w as Node).queue_free()
		log.append("replaced %s with %s" % [weakest["id"], game_id])
		live.erase(weakest)
		replaced += 1
	live.append(me)
	return true


## True when the new layer `me` would put more than CAP layers within RADIUS px of its own point or of a neighbour's.
static func _crowded(me: Dictionary) -> bool:
	var at: Vector2 = me["at"] as Vector2
	var pts: Array[Vector2] = [at]
	for e: Dictionary in live:
		if (e["at"] as Vector2).distance_to(at) <= RADIUS:
			pts.append(e["at"] as Vector2)
	for p: Vector2 in pts:
		var n: int = 1 if p.distance_to(at) <= RADIUS else 0
		for e: Dictionary in live:
			if (e["at"] as Vector2).distance_to(p) <= RADIUS:
				n += 1
		if n > CAP:
			return true
	return false


## Puts a hit layer's drawing on its contact point: the centre of the opaque pixels of its biggest frame lands on `at` (whole pixels; flip
## aware). FxSpawner.spawn_in calls it after placing the sprite. Returns the shift (tests, the probe).
static func anchor(game_id: StringName, sprite: AnimatedSprite2D, at: Vector2) -> Vector2:
	if not on() or not is_hit_layer(game_id) or sprite == null:
		return Vector2.ZERO
	var c: Variant = drawn_offset(sprite)
	if c == null:
		return Vector2.ZERO
	var shift: Vector2 = (-(c as Vector2)).round()
	sprite.global_position = at.round()  # the node stays ON the contact point (its pivot is the hit: shots, parries and tests read it)
	sprite.offset += shift  # its drawing moves instead (whole pixels; flip_h never mirrors the offset)
	_off_his_body(sprite)
	return shift


## Never over half his body: a layer whose drawing covers more than half his body box goes behind him (his drawing hides that part).
static func _off_his_body(sprite: AnimatedSprite2D) -> void:
	var tree: SceneTree = sprite.get_tree()
	var h: Node2D = tree.get_first_node_in_group(&"hero") as Node2D if tree != null else null
	if h == null or sprite.sprite_frames == null:
		return
	var tx: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
	if tx == null:
		return
	var size: Vector2 = tx.get_size()
	var r: Rect2 = Rect2(sprite.global_position + sprite.offset - (size * 0.5 if sprite.centered else Vector2.ZERO), size)
	var body: Rect2 = Rect2(h.global_position + Vector2(-8.0, -40.0), Vector2(16.0, 40.0))
	if r.intersection(body).get_area() > body.get_area() * 0.5:
		sprite.z_index = -1
		behind += 1


static var behind: int = 0  ## layers sent behind him (tests, the probe)


static var _centres: Dictionary = {}  ## "<frames id>|<anim>|<flip>" -> Vector2: the drawn centre from the sprite's origin


## The drawn centre of the sprite's biggest frame, from the sprite's own position (its offset, centred, flip_h), or null.
static func drawn_offset(sprite: AnimatedSprite2D) -> Variant:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(sprite.animation):
		return null
	var key: String = "%d|%s|%s|%s" % [sprite.sprite_frames.get_instance_id(), sprite.animation, str(sprite.flip_h), str(sprite.offset)]
	if _centres.has(key):
		return _centres[key]
	var best: Image = null
	var area: int = -1
	for i: int in sprite.sprite_frames.get_frame_count(sprite.animation):
		var tx: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, i)
		var img: Image = tx.get_image() if tx != null else null
		if img == null:
			continue
		var u: Rect2i = img.get_used_rect()
		if u.size.x * u.size.y > area:
			area = u.size.x * u.size.y
			best = img
	if best == null or area <= 0:
		_centres[key] = null
		return null
	var used: Rect2i = best.get_used_rect()
	var size: Vector2 = Vector2(best.get_size())
	var cx: float = float(used.position.x) + float(used.size.x) * 0.5
	var cy: float = float(used.position.y) + float(used.size.y) * 0.5
	if sprite.flip_h:
		cx = size.x - cx
	var local: Vector2 = Vector2(cx, cy) + sprite.offset - (size * 0.5 if sprite.centered else Vector2.ZERO)  # flip_h mirrors the texture in place, never the offset (FxSpawner.configure)
	_centres[key] = local
	return local


static func _prune(now: int) -> void:
	var keep: Array[Dictionary] = []
	for e: Dictionary in live:
		if is_instance_valid(e["sprite"]) and now - int(e["tick"]) <= 120:
			keep.append(e)
	live = keep
