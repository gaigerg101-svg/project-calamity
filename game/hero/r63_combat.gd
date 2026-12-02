class_name R63Combat
extends RefCounted
## Run 63 lane K (C1, C2, C5: FEEL > R63 COMBAT; GG 1 Dec: "everything dies way too quickly and its not very fun so that matters alot ... slow down
## attack speed a tin tiny bit and make enemy heath a little more and give them hetah bars ... when you get hit you slow down a little").
## Every number lives in data/combat/r63_combat.json and an F2 FEEL number; nothing here acts while R63Scope.combat() is false (OFF = Run 62).
##   attack_pace(d)   the hero's MoveRunner pace factor for a move (parry and its catch: 1.0, their windows answer enemy tells)
##   enemy_hp(e, hp)  a route enemy's max HP: hp x R63 ENEMY HP (X) 1.3 x its area's step (forest 1.0, deep 1.05, snow 1.1, wasteland 1.15)
##   add_bar(e)       C2: the 2 px bar over a hurt enemy (R63EnemyBar; never a boss: bosses are not IchorEnemy)
##   hurt_slow_mult() C5: run speed x0.85 for 0.5 s after a hit (hero.gd reads it; never during a dash)

const DATA_PATH: String = "res://data/combat/r63_combat.json"
const PACE_ROW: StringName = &"r63k_attack_pace"
const HP_ROW: StringName = &"r63k_enemy_hp"
const SLOW_ROW: StringName = &"r63k_hurt_slow"
const SLOW_S_ROW: StringName = &"r63k_hurt_slow_s"

static var _data: Dictionary = {}
static var hurt_slow_until: int = -1  ## C5: the physics tick his hurt slow ends (Engine.get_physics_frames)


static func data() -> Dictionary:
	if _data.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
		_data = v as Dictionary if v is Dictionary else {}
	return _data


## At setup (Loadout.register_f2, after R63Scope's), never lazily (Run 21 lesson 3). Idempotent.
static func register_f2() -> void:
	if F2Tunables.has(PACE_ROW):
		return
	var d: Dictionary = data()
	F2Tunables.add_number("FEEL", PACE_ROW, "R63 ATTACK PACE", "R63 COMBAT (C1): the share of a frame his attacks advance per tick (0.94 = held strings about 8 % slower: sword +8.6 %, magic +6.7 %, bow +10 %; parry unchanged)", 0.80, 1.0, 0.01, float(d.get("attack_pace", 0.94)))
	F2Tunables.add_number("FEEL", HP_ROW, "R63 ENEMY HP (X)", "R63 COMBAT (C1): every route enemy's HP x this x its area's step (forest 1.0, deep 1.05, snow 1.1, wasteland 1.15: x1.3 -> x1.5)", 1.0, 2.5, 0.05, float(d.get("enemy_hp", 1.3)))
	var hs: Dictionary = d.get("hurt_slow", {}) as Dictionary
	F2Tunables.add_number("FEEL", SLOW_ROW, "R63 HURT SLOW (X)", "R63 COMBAT (C5): his run speed x this right after a hit (never during a dash)", 0.70, 1.0, 0.01, float(hs.get("mult", 0.85)))
	F2Tunables.add_number("FEEL", SLOW_S_ROW, "R63 HURT SLOW (S)", "R63 COMBAT (C5): how long the hurt slow lasts, in seconds", 0.0, 1.0, 0.05, float(hs.get("ticks", 30)) / 60.0)


static func on() -> bool:
	return R63Scope.combat()


# ------------------------------------------------------------------ C1: the attack pace
static func attack_pace(d: AttackData) -> float:
	if not on() or d == null or d.is_parry() or d.input_kind == &"parry_catch":
		return 1.0
	return clampf(F2Tunables.get_f(PACE_ROW, float(data().get("attack_pace", 0.94))), 0.5, 1.0)


# ------------------------------------------------------------------ C1: the enemy HP by area
## The area of the room scene `n` stands in: the nearest ancestor (itself included) whose scene file is under rooms/.
static func area_of(n: Node) -> String:
	var p: Node = n
	while p != null:
		var f: String = p.scene_file_path
		if f.begins_with("res://rooms/"):
			if f.begins_with("res://rooms/forest/deep") or f.get_file().begins_with("deep"):
				return "deep"
			for a: String in ["forest", "snow", "wasteland"]:
				if f.begins_with("res://rooms/%s/" % a):
					return a
			return ""
		p = p.get_parent()
	return ""


static func area_step(area: String) -> float:
	if area == "":
		return 0.0  # not a route room: no change
	return float((data().get("area_steps", {}) as Dictionary).get(area, 1.0))


static func enemy_hp(e: Node, hp: int) -> int:
	if not on():
		return hp
	var keep: Dictionary = data().get("kind_keep", {}) as Dictionary
	if e != null and bool(keep.get(str(e.get(&"enemy_id")), false)):
		return hp  # a window kind (the Cairn Warden): its fight is the open heart, not a pool
	var step: float = area_step(area_of(e))
	if step <= 0.0:
		return hp
	var mult: float = F2Tunables.get_f(HP_ROW, float(data().get("enemy_hp", 1.3)))
	return maxi(hp, roundi(float(hp) * mult * step))


# ------------------------------------------------------------------ C2: the bar
static func add_bar(e: IchorEnemy) -> void:
	if not on() or e == null:
		return
	var b: R63EnemyBar = R63EnemyBar.new()
	b.name = "R63Bar"
	b.enemy = e
	e.add_child(b)


# ------------------------------------------------------------------ C5: the hurt slow
## `stagger_f`: the ticks he cannot move after the hit; the slow is felt for R63 HURT SLOW (S) once control is back.
static func on_hero_hurt(stagger_f: int = 0) -> void:
	if not on():
		return
	var s: float = F2Tunables.get_f(SLOW_S_ROW, float((data().get("hurt_slow", {}) as Dictionary).get("ticks", 30)) / 60.0)
	hurt_slow_until = Engine.get_physics_frames() + maxi(0, stagger_f) + roundi(s * 60.0)


## His run speed factor now: x R63 HURT SLOW (X) inside the slow, else 1.0 (and always 1.0 with the row OFF).
static func hurt_slow_mult() -> float:
	if not on() or Engine.get_physics_frames() >= hurt_slow_until:
		return 1.0
	return clampf(F2Tunables.get_f(SLOW_ROW, float((data().get("hurt_slow", {}) as Dictionary).get("mult", 0.85))), 0.5, 1.0)
