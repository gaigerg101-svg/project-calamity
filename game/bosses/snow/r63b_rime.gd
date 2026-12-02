class_name R63BRime
extends RefCounted
## Run 63 lane B, B2 (GG 1 Dec: "rimfang is too easy needs other porjectile or when its secon or last phase needs to jump faster and that hole that it
## creates has ice spikes that when you respawn from it takes damage"). Behind BOSSES > R63 FOREST + SNOW BOSS (R63BBoss.on()); OFF = today exactly.
##  - ICE SHARDS (`ice_shards`, kind "lances" + "shards": true, data/bosses/rimefang_r63.json laid over the R50-R52 table): it rears (the roar), its
##    mouth shows a crimson streak per shard toward where he stands; the aim LOCKS lock_f ticks before the throw and never re-aims; 3 / 4 / 5 shards by
##    phase in a fan whose shards land >= 24 px apart at his distance; never thrown at a hero on the hook or over the den's pit (the lead's R3).
##  - THE POUNCE BY PHASE: the flight's px a tick 7.5 / 8.5 / 9.5 (phase 1 = today; the lead's call, GG's newest words over Run 50's cap); the tells
##    are the table's (never shorter).
## The pit (its spikes, the fall of 2 that can kill, the far rim's respawn) lives in the den's arena (rooms/snow/boss46/arena46.gd, an R63B hunk).

static var shards_thrown: int = 0  ## readers: shards thrown / landed on him this process
static var shard_hits: int = 0
const CRIMSON: Color = Color("e0314a")
const HOT: Color = Color("ff5a5a")


## The pounce's px a tick for this phase (row ON), else the table's.
static func pounce_px(b: RimefangR46, table_px: float) -> float:
	var arr: Array = R63BBoss.part("rimefang").get("flight_px_f", [7.5, 8.5, 9.5]) as Array
	return maxf(table_px, float(b.per_phase(arr)))


static func mouth(b: RimefangR46) -> Vector2:
	return b._pos + Vector2(float(b.facing_f) * 46.0, -RimefangR46.BODY_CY - 6.0)


## True when nothing may be thrown at him (the lead's R3): on the hook, or in the air over the den's open pit.
static func hold_fire(b: RimefangR46) -> bool:
	var h: Hero = b.hero
	if h == null:
		return true
	if h.grapple != null and h.grapple.phase != Grapple.PHASE_NONE:
		return true
	var a: Node = b.arena46
	if a != null and a.has_method(&"r63_over_pit") and bool(a.call(&"r63_over_pit", h.global_position)):
		return true
	return false


## The shards' aim: the n directions from the mouth to his middle, fanned so the shards land fan_px apart at his distance.
static func _dirs(b: RimefangR46, cur: Dictionary, r: Dictionary) -> Array:
	var m: Vector2 = mouth(b)
	var aim: Vector2 = cur.get("shard_aim", b.hero_c()) as Vector2
	var n: int = int(b.per_phase(r.get("count", [3, 4, 5])))
	var d: float = maxf(90.0, m.distance_to(aim))
	var step: float = atan2(float(r.get("fan_px", 28.0)), d)
	var base: float = (aim - m).angle()
	var out: Array = []
	for k: int in n:
		out.append(Vector2.from_angle(base + (float(k) - float(n - 1) * 0.5) * step))
	return out


## Where the volley aims (the lead, 04:00: "a LEAD on a moving hero"): his middle plus his velocity over the shards' flight time (x `lead_k`), the
## flight measured from the mouth at the row's speed; locked with the rest of the aim at the lock tick (never re-aimed after).
static func lead_aim(b: RimefangR46, r: Dictionary) -> Vector2:
	var hc: Vector2 = b.hero_c()
	if b.hero == null:
		return hc
	var ticks: float = mouth(b).distance_to(hc) / maxf(1.0, float(r.get("speed", 6.0))) + float(r.get("lock_f", 12)) + float(r.get("warn_f", 6))
	var v: Vector2 = b.hero.velocity / 60.0  # px a tick
	return hc + Vector2(v.x, v.y * 0.5) * ticks * float(r.get("lead_k", 0.8))


## Lane A's sprite for a flight direction (the angle clockwise on screen from pointing right, in 22.5 degree files; null when not on disk).
static var _shard_tex: Dictionary = {}


static func shard_tex(dir: Vector2) -> Texture2D:
	var deg: float = fposmod(rad_to_deg(dir.angle()), 360.0)
	var idx: int = roundi(deg / 22.5) % 16
	var fname: String = "%03d" % int(floor(float(idx) * 22.5))
	if not _shard_tex.has(fname):
		var p: String = "res://art/bosses/r63/ice_shard_%s.png" % fname
		_shard_tex[fname] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	return _shard_tex[fname] as Texture2D


## The tell, every tick (r46_moves.gd's "lances" tell hands over when the row is a shards row): the aim follows him until the lock, then holds;
## from the tell's first tick a short crimson streak per shard leaves the mouth along its line (hot in the last 12 ticks).
static func shards_tell(b: RimefangR46, cur: Dictionary, r: Dictionary, t: int, tf: int) -> void:
	var lock_at: int = tf - int(r.get("lock_f", 12))
	if t <= lock_at or not cur.has("shard_aim"):
		cur["shard_aim"] = lead_aim(b, r)
	var hot: bool = t >= tf - 12
	var c: Color = HOT if hot else CRIMSON
	var m: Vector2 = mouth(b)
	b._mark_rect(Rect2(m + Vector2(-2.0, -2.0), Vector2(5.0, 5.0)), c, true, 0)
	for v: Variant in _dirs(b, cur, r):
		var dv: Vector2 = v as Vector2
		for i: int in int(r.get("streak_px", 22)):  # a solid stub (never a dotted ray across the screen)
			b._mark_rect(Rect2((m + dv * float(6 + i)).round(), Vector2.ONE * (2.0 if t > lock_at else 1.0)), c, true, 0)
	b._eye_glint(c)


## The throw: one Lance per shard (RimefangHazards.Lance: its warning stub, then the flight), a few ticks apart, at the LOCKED aim.
static func fire_shards(b: RimefangR46, cur: Dictionary) -> int:
	var r: Dictionary = cur.get("row", {}) as Dictionary
	if hold_fire(b):
		b.log_ev.append("shards_held")
		return 0
	var m: Vector2 = mouth(b)
	var k: int = 0
	for v: Variant in _dirs(b, cur, r):
		var dv: Vector2 = v as Vector2
		var s: RimefangHazards.Lance = RimefangHazards.Lance.new()
		s.kind = "shard"  # rimefang_hazards.gd draws lane A's sprite (else a code shard 12 px long; a lance is 26)
		s.r63_tex = shard_tex(dv)
		s.vel = dv * float(r.get("speed", 6.0))
		s.warn_f = int(r.get("warn_f", 6)) + k * int(r.get("stagger_f", 4))
		s.damage = int(r.get("damage", 1))
		s.knock = Vector2(float((r.get("knock", [160, -120]) as Array)[0]) * signf(dv.x + 0.001), float((r.get("knock", [160, -120]) as Array)[1]))
		s.owner_node = b
		var shard: String = String(r.get("look", ""))
		s.look = shard if shard != "" and ResourceLoader.exists(shard + ".png") else ""
		s.bounds = b.geo.rect.grow(40.0)
		s.floor_y = b.geo.rect.end.y + 40.0
		s._pos = m
		s.line_to = m + dv * 30.0
		b._hazards_root.add_child(s)
		k += 1
	Events.camera_shake.emit(1, 6)
	b.log_ev.append("shards")
	shards_thrown += k
	return k
