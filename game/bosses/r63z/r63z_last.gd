class_name R63ZLast
extends RefCounted
## Run 63 lane Z (Z1, GG 1 Dec ~22:00: "final fight right after ... after door thats the second boss you fight right after with no heal"):
## the fight behind the Headmaster's side door (Desire's Hall, Cloister, Fall) is the base game's LAST fight, behind STORY > R63 LAST FIGHT
## (R63Scope.last_fight()). The paper: docs/goal63/Z1_PAPER.md; the critic's blockers and the lead's calls: docs/goal63/CRITIC_Z1.md, ITER_Z.md.
## The data: data/story/paths.json "last_fight".
##   ON:  at the Headmaster's death the side door is the ONLY way on (the corridor's far edge and SKIP ROOM take it too); he goes in with the HP
##        he had when the Headmaster died or less (end_hp), a floor of 3 (door_hp): no heal, no card. Each phase starts at the HP he enters it
##        with (floored: phase_hp); a death restarts THAT phase at its phase_hp (never door_hp again mid-fight); the phase and its HP ride in the
##        chain's checkpoint (CONTINUE / MAIN MENU return there: no quit heals). The finale forces the kit it is tuned for (the rest of the kit,
##        the three weapons, level 7 at least). No parry-streak heal, no lines, no KILL / SPARE, no white hair, no Seren beat: the Fall's end ->
##        END OF CHAPTER 1 -> the credits. SKIP ROOM in a phase -> the next phase; in the Fall -> the chapter's end ("skipped").
##   OFF: the route ends at the corridor's far edge exactly as before (R59Route.end), and the finale is untouched.
## The other reading of "a death restarts at the door" (every death back to the Hall) is NOT built (ITER_Z.md names it).
## Every R63Z hunk in a shared file asks one of the functions below, never the row.

const PATHS: String = "res://data/story/paths.json"
const HP_FLOOR_DEFAULT: int = 3
const FIGHT_STAGES: Array[StringName] = [&"chamber", &"walk", &"ledge", &"fall"]  ## where SKIP ROOM is offered in the last fight
const WEAPONS: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta"]

static var door_hp: int = -1  ## the HP he carried through the door (-1: he did not come by the door this chain)
static var end_hp: int = -1  ## his HP when the Headmaster died (-1: not this chain); the door never gives more
static var phase: int = 1  ## the last fight's phase he is in (1 the Hall, 2 the Cloister, 3 the Fall)
static var phase_hp: int = -1  ## the HP he entered that phase with (floored): a retry starts here
static var hp_cap: int = -1  ## in the last fight his HP may only go down: the keeper holds him at or under this (no heal from any source)
static var log: Array[String] = []  ## tests: "door:<hp>", "far_edge_door", "phase:<n>:<hp>", "hp:<n>", "auto_kill", "kit", "skip:<n>"
static var _cfg: Dictionary = {}


## The row (STORY > R63 LAST FIGHT), through the lead's scope.
static func row() -> bool:
	return R63Scope.last_fight()


## The row ON and a story chain under way (JUMP TO desire_*, THE HALL and the cheats never come through the Headmaster's door).
static func on() -> bool:
	return row() and Chain.active


## In the finale: he came through the door this chain (door_hp kept) and the row is ON.
static func in_finale() -> bool:
	return on() and door_hp > 0


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATHS)) if FileAccess.file_exists(PATHS) else null
		var d: Dictionary = v as Dictionary if v is Dictionary else {}
		_cfg = d.get("last_fight", {}) as Dictionary
		if _cfg.is_empty():
			_cfg = {"only_way": true, "heal_between": false, "hp_floor": HP_FLOOR_DEFAULT, "choice": "killed", "lines": false, "min_level": 7}
	return _cfg


## Desire's health in the last fight (Chain.desire_hp's base, before the level multiplier): data "hp_pct" (the Fall: "hp_pct_sky" when
## present), 100 = today. Only in the finale after the door with the row ON (JUMP TO desire_*, THE HALL: base).
static func scale_hp(base: int, stage: StringName) -> int:
	if not in_finale():
		return base
	var pct: float = float(cfg().get("hp_pct", 100.0))
	var key: String = "hp_pct_" + String(stage)
	if stage != &"" and cfg().has(key):
		pct = float(cfg()[key])  # a form of its own: hp_pct_tall (the Hall), hp_pct_crawl (the Cloister), hp_pct_sky (the Fall)
	return maxi(1, roundi(float(base) * pct / 100.0))


## R21 INFERNAL's numbers in the last fight (data "infernal": the keys of data/bosses/infernal.json it overrides); {} outside it.
static func infernal() -> Dictionary:
	if not in_finale():
		return {}
	return cfg().get("infernal", {}) as Dictionary


static func hp_floor() -> int:
	return maxi(1, int(cfg().get("hp_floor", HP_FLOOR_DEFAULT)))


## The far edge of the Headmaster's corridor (and SKIP ROOM in his arena) takes the door: the only way on.
static func far_edge_is_door() -> bool:
	return on() and bool(cfg().get("only_way", true))


## The phases heal him (today: each phase starts whole). False with the row ON.
static func heals_between() -> bool:
	return not in_finale() or bool(cfg().get("heal_between", false))


## The finale's lines (hall_chair, end_kill) are not drawn with the row ON on the route.
static func lines_off() -> bool:
	return in_finale() and not bool(cfg().get("lines", false))


## The Fall's choice: &"killed" (straight to its death, as R61 NO CHOICE for the route bosses) with the row ON; &"" = today's choice.
static func auto_choice() -> StringName:
	if not in_finale():
		return &""
	return StringName(String(cfg().get("choice", "killed")))


## No white hair (GG 1 Dec: "no white hair mode") and no Seren beat in the ending (it teases a fight that does not exist).
static func no_white_hair() -> bool:
	return in_finale()


static func no_seren() -> bool:
	return in_finale()


## The Headmaster died: his HP then (the door never gives more, even after a quit and CONTINUE in the corridor).
static func note_fight_end(hero: Node) -> void:
	if not on() or hero == null or not is_instance_valid(hero):
		return
	end_hp = maxi(1, int(hero.get(&"hp")))
	note("end_hp:%d" % end_hp)


## R59Route.fight_ended's checkpoint (step cairnspire) keeps end_hp.
static func cairnspire_extra(extra: Dictionary) -> Dictionary:
	if on() and end_hp > 0:
		extra["r63z_end_hp"] = end_hp
	return extra


static func from_cairnspire(cp: Dictionary) -> void:
	end_hp = int(cp.get("r63z_end_hp", -1))


## The door: he goes in with the HP he has (never more than when the Headmaster died), never under the floor, never over his max. His level is
## lifted to the finale's tuned floor (data "min_level"): the chain's own xp (put back at leave()).
static func at_door(hero: Node) -> void:
	if not on():
		return
	var hp: int = hp_floor()
	var mx: int = 0
	if hero != null and is_instance_valid(hero):
		hp = int(hero.get(&"hp"))
		mx = int(hero.get(&"max_hp"))
	if end_hp > 0:
		hp = mini(hp, end_hp)
	door_hp = maxi(hp, hp_floor())
	if mx > 0:
		door_hp = mini(door_hp, maxi(mx, hp_floor()))
	phase = 1
	phase_hp = door_hp
	var lv: int = int(cfg().get("min_level", 7))
	if lv > 1 and Levels.level_for_xp(Loadout.xp) < lv:
		Loadout.xp = Levels.xp_at(lv)
	note("door:%d" % door_hp)


## A phase starts (the Cloister after the transformation, the Fall after the chase): its entry HP, floored, saved with the chain's checkpoint.
## Returns the HP he plays it at (his own, lifted to the floor). -1 outside the last fight (nothing changes).
static func enter_phase(n: int, hp: int, max_hp: int) -> int:
	if not in_finale():
		return -1
	phase = n
	var carried: int = mini(hp, hp_cap) if hp_cap > 0 else hp  # never more than he had: a heal from any source is not carried in
	phase_hp = clampi(maxi(carried, hp_floor()), 1, maxi(1, max_hp))
	hp_cap = phase_hp
	note("phase:%d:%d" % [n, phase_hp])
	Chain.save_checkpoint(checkpoint_extra({"step": "finale"}))
	return phase_hp


## The HP a finale load starts him at (the door, a retry of the phase, CONTINUE): the phase's entry HP within [floor, max].
static func hp_for(max_hp: int) -> int:
	var base: int = phase_hp if phase_hp > 0 else door_hp
	return clampi(maxi(base, hp_floor()), 1, maxi(1, max_hp))


## A same-tick death that the kill wins (FinaleRoom._hero_safe): he is given the floor, not his max.
static func revive_hp(max_hp: int) -> int:
	return clampi(hp_floor(), 1, maxi(1, max_hp))


## The chain's checkpoint in the last fight keeps the door's HP, the phase and its entry HP (CONTINUE restarts the saved phase at it).
static func checkpoint_extra(extra: Dictionary) -> Dictionary:
	if on() and door_hp > 0:
		extra["r63z_door_hp"] = door_hp
		extra["r63z_phase"] = phase
		extra["r63z_phase_hp"] = phase_hp
	return extra


## CONTINUE into the finale: the door's HP, the phase and its HP; the phase the finale must start at (0 = today's rule).
static func from_checkpoint(cp: Dictionary) -> int:
	door_hp = int(cp.get("r63z_door_hp", -1))
	phase = clampi(int(cp.get("r63z_phase", 1)), 1, 3)
	phase_hp = int(cp.get("r63z_phase_hp", door_hp))
	return phase if in_finale() else 0


## The finale's own kit (the lead, 00:40): whatever the story kit says, the last fight has the rest of the kit (double jump, the second dash,
## glide, the grapple: Kit.unlock_rest, the Cairnspire card's own call) and the three weapons.
static func force_kit() -> void:
	if not in_finale():
		return
	Kit.unlock_rest()
	for w: StringName in WEAPONS:
		Chain.grant(w)
	note("kit")


## SKIP ROOM in the last fight: only in a fight stage (never in a cutscene, the finisher, the choice or the ending).
static func skip_ok(room: Node) -> bool:
	if not in_finale() or room == null or not (room is FinaleRoom):
		return false
	return (room as FinaleRoom).stage in FIGHT_STAGES


## SKIP ROOM in the last fight: the next phase at his HP (floored); from the Fall the chapter's end (result "skipped").
static func skip_phase(tree: SceneTree) -> void:
	var room: FinaleRoom = tree.current_scene as FinaleRoom if tree != null else null
	if room == null or not skip_ok(room):
		return
	var cp: int = room.checkpoint
	note("skip:%d" % cp)
	if cp >= 3:
		Showcase.ending_done(tree, &"skipped")
		return
	enter_phase(cp + 1, room.hero.hp, room.hero.max_hp)
	FinaleRoom.start_checkpoint = cp + 1
	FinaleRoom.skip_beats = true
	GameState.door_arrival = &""
	tree.reload_current_scene.call_deferred()


## One line in the log, printed for the walks ("R63Z <what>").
static func note(what: String) -> void:
	log.append(what)
	print("R63Z " + what)


static func reset() -> void:
	door_hp = -1
	end_hp = -1
	phase = 1
	phase_hp = -1
	hp_cap = -1


static func reset_for_test() -> void:
	reset()
	log.clear()
	_cfg = {}


## Sets his HP for this finale load (the phase's entry HP) on its first FRAMES ticks, once the level's max HP has landed, then holds him: in
## the last fight his HP only goes down (no heal from any source: a late level gain, a max-HP gear re-equip, a streak, a cheat's refill); the
## floor lift at a phase's entry (enter_phase) is the one exception. Freed with the room (a retry builds a new one).
class Keeper extends Node:
	const FRAMES: int = 3
	var hero: Node = null
	var f: int = 0
	var clamped: int = 0  ## ticks a heal was taken back (tests, the walk)

	func _physics_process(_d: float) -> void:
		f += 1
		if hero == null or not is_instance_valid(hero):
			queue_free()
			return
		var mx: int = int(hero.get(&"max_hp"))
		if f <= FRAMES:
			var hp0: int = R63ZLast.hp_for(mx)
			hero.set(&"hp", hp0)
			R63ZLast.hp_cap = hp0
			if f == FRAMES:
				R63ZLast.note("hp:%d" % hp0)
			return
		var hp: int = int(hero.get(&"hp"))
		if hp > R63ZLast.hp_cap and R63ZLast.hp_cap > 0:
			hero.set(&"hp", R63ZLast.hp_cap)
			clamped += 1
			if clamped == 1:
				R63ZLast.note("no_heal:%d>%d" % [hp, R63ZLast.hp_cap])
		elif hp > 0 and hp < R63ZLast.hp_cap:
			R63ZLast.hp_cap = hp


## FinaleRoom._ready: the kit, then the HP keeper.
static func keep(room: Node, hero: Node) -> void:
	if not in_finale() or room == null:
		return
	force_kit()
	var k: Keeper = Keeper.new()
	k.name = "R63ZKeeper"
	k.hero = hero
	k.process_physics_priority = 102  # after the hero's own tick (its gear stats)
	room.add_child(k)
