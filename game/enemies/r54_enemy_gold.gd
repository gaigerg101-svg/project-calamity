class_name R54EnemyGold
extends RefCounted
## Run 54 lane E (GG live 28 Nov 17:48: "more parriable at times"): the GOLD BEAT. data/enemies/r54/gold.json names a kind's heavy attack and a count:
##   "kinds": {"<enemy id>": {"attack": "<attack id>", "every": N}}
## and every Nth use of that attack (per enemy, counted from its spawn: N, 2N, 3N ...) is gold for the WHOLE tell and the blow: the same
## gold the five shipped gold attacks use (the tell star, the rim, the painted part, HitInfo.parryable, kind gold), never random, so a
## player learns "dodge the red, parry the gold". Timing, damage, reach and drawings are the red attack's, tick for tick (nobody parrying =
## Run 53 exactly).
## THE REWARD (one rule, docs/goal54/RULES_E.md E1; the Snow stump's and the thrall's numbers): a PERFECT parry of a gold beat staggers it
## STAGGER_F ticks and it is OPEN for them: its guard (a shell, a slab, armour) is down and every blow does x DMG_MULT.
## Every call site asks R54Scope.enemies() first (F2 WORLD > R54 ENEMY ATTACKS, OFF = Run 53).

const STAGGER_F: int = 100
const DMG_MULT: float = 3.0
const USES_META: StringName = &"r54_gold_uses"
const OPEN_META: StringName = &"r54_gold_open_until"


static var data_path: String = "res://data/enemies/r54/gold.json"  ## tests may point it at a fixture
static var _kinds: Dictionary = {}


## The kind's gold pattern ([attack id, every] or [] for none) from data/enemies/r54/gold.json (kept out of the kinds' own data: Run 53 byte for byte).
static func pattern(e: IchorEnemy) -> Array:
	if _kinds.is_empty() and FileAccess.file_exists(data_path):
		var js: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
		if js is Dictionary:
			_kinds = ((js as Dictionary).get("kinds", {}) as Dictionary).duplicate(true)
	var g: Variant = _kinds.get(String(e.enemy_id), null)
	if not (g is Dictionary):
		return []
	var d: Dictionary = g as Dictionary
	var n: int = int(d.get("every", 0))
	if n <= 0:
		return []
	return [StringName(String(d.get("attack", ""))), n]


## Called from begin_attack (R54Scope.enemies() true): counts this use; on the Nth use returns a copy of atk with tell = gold.
static func apply(e: IchorEnemy, id: StringName, atk: Dictionary) -> Dictionary:
	var p: Array = pattern(e)
	if p.is_empty() or p[0] != id:
		return atk
	var uses: Dictionary = e.get_meta(USES_META, {}) as Dictionary
	var n: int = int(uses.get(id, 0)) + 1
	uses[id] = n
	e.set_meta(USES_META, uses)
	if n % int(p[1]) != 0:
		return atk
	var g: Dictionary = atk.duplicate()
	g["tell"] = "gold"
	g["r54_gold"] = true
	return g


## True while the running attack is a gold beat (the tell, the blow, the recovery of it).
static func gold_now(e: IchorEnemy) -> bool:
	return bool(e.atk.get("r54_gold", false))


## The uses of the patterned attack so far (tests).
static func uses_of(e: IchorEnemy, id: StringName) -> int:
	return int((e.get_meta(USES_META, {}) as Dictionary).get(id, 0))


## on_parried, before the interrupt clears atk: the reward (stagger STAGGER_F, open) when the parried blow was a gold beat.
static func reward(e: IchorEnemy) -> void:
	e.set_meta(OPEN_META, Engine.get_physics_frames() + STAGGER_F)
	e.stagger(STAGGER_F)


## Open: inside the stagger a parry of a gold beat put it in.
static func is_open(e: IchorEnemy) -> bool:
	return e.state == &"stagger" and int(e.get_meta(OPEN_META, -1)) > int(Engine.get_physics_frames())


## The blow on an open enemy: the guard is down (a -1 from the shell / slab / armour does not stop it), x DMG_MULT of the blow.
static func open_damage(info: HitInfo) -> int:
	return roundi(float(info.damage) * DMG_MULT)


## The tell colour for a subclass's own drawn cue (a reach line, a seam light): gold on a gold beat, else the red it always was.
static func cue_gold(e: IchorEnemy) -> bool:
	# R55D begin: lane D (Run 55): a set's gold beat shows its gold cues with R54 ENEMY ATTACKS OFF too
	if R55Scope.attack_sets() and gold_now(e):
		return true
	# R55D end
	return R54Scope.enemies() and gold_now(e)
