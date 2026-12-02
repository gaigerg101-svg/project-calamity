class_name ShowcaseRoute
extends RefCounted
## Run 29 W: BEGIN as the showcase route (F2 STORY > R29 SHOWCASE ROUTE, ON; GG decision 3): the name, the opening shots, home, the town,
## the spar, the evening, the road, the awakening, the Forest, the Sapheart (when F2 says it is on the route), THE CLIMB OUT (a crafted
## join: rooms/forest/join_hall.tscn, the Forest thinning to the dusk with Cairnspire's lights ahead), the Hall's gate (the Processional:
## the only Trials room the chain plays on this route, data/chain.json "showcase_rooms"), the finale (untouched), an ending.
## The Yard, the Gallery and the rest of the Trials are not on it (the TRIALS menu entry still plays them). OFF: Run 28's BEGIN exactly
## (the Cairnspire card, then every Trials room in file order).
## The weapons the skipped rooms' shrines would have given (the two not picked, the grapple) are given quietly at the join's far edge: the
## finale is tuned for a hero who has them (Chain's rule: a step a shrine still holds comes through the door). No room reward (GG: few).

const F2_ROW: StringName = &"r29_showcase_route"
const JOIN_SCENE: String = "res://rooms/forest/join_hall.tscn"

static var log: Array[String] = []  ## tests: "join", "grants:<keys>", "hall_gate"


const ARENA_ROW: StringName = &"r29w_sapheart_arena"  ## lane W item 2: the Sapheart's arena painted (a new look: OFF until the critic keeps it)
const ARENA_DIR: String = "res://art/arenas/forest/sapheart/"
const PROPS_ROW: StringName = &"r29w_forest_props"  ## lane W item 3: the Forest's props recoloured (s<N>_play_r29.png); ON (Run 30, GG decision 5)
const ARRIVAL_ROW: StringName = &"r30f_hall_arrival"  ## Run 30 F item 4 (GG note 20): the climb out -> the Cairnspire card -> the Hall's gate
static var card_then_hall: bool = false  ## the card was reached from the climb out: after it, the Hall's entrance (never the Processional)
const CLEAN_ROW: StringName = &"r30f_forest_clean"  ## Run 30 F item 1 (GG note 16): the sticker props out of the Forest's play art (s<N>_play_r30.png)


static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", PROPS_ROW, "R29 FOREST + ROAD PROPS", "ON (Run 29 W, a new look: OFF until the critic keeps it): the old bridge's deck redrawn (a twisted 2 px rope, shaded posts, single boards) and the road's signpost, barrow and woodpile in the dusk light; the Forest's baked props (the axe stumps, logs, sign, wells, carts...) recoloured to the painting's light (luma and colour within ~1.15x of the painting around them), the repeated ones given a moss variant, and the climb's flat slabs grown into root ledges. OFF: Run 28's art (Run 30: ON by GG decision 5)", true)
	F2Tunables.add_toggle("WORLD", CLEAN_ROW, "R30 FOREST CLEAN", "ON (Run 30 F, GG note 16: 'many assets float and don't match'): the Forest's 22 sticker props (the axe stumps, the camps, the sign, the wells, the carts, the buckets, the fence...) taken out of the play art, every pixel they touched (footprint, shadow, glow) back to the bare ground; the logs, the vein trees, the Crows' snags and the climb stay; and every Forest picture's blacks lifted toward the hollow teal with its contrast eased (tools/r30/f_grade.py: near-black share 0.31-0.48 -> 0, inside the style bible's range; GG note 14). Needs R29 FOREST + ROAD PROPS. OFF: Run 29's recoloured props and grade", true)
	F2Tunables.add_toggle("WORLD", ARENA_ROW, "R29 SAPHEART ARENA", "ON (Run 29 W, a new look: OFF until the critic keeps it): the Sapheart's arena painted as two depth bands cut from the Forest's own painting (the far trees and their light, the near trunks), no code trunks or fog bars. OFF: Run 28's arena (Run 30: ON by GG decision 5, the base for the wider arena)", true)
	F2Tunables.add_toggle("STORY", ARRIVAL_ROW, "R30 HALL ARRIVAL", "ON (Run 30 F, GG note 20: the Processional 'looks even worse, with no proper transition'): the climb out of the Forest ends on the Cairnspire card ('weeks of training': the rest of the kit is his there, Kit.unlock_rest) and the card opens on the Hall's entrance (its cutscene, Desire's theme). The Processional is off the route. OFF: Run 29 (the climb out -> the Processional -> the Hall)", true)
	F2Tunables.add_toggle("STORY", F2_ROW, "R29 SHOWCASE ROUTE", "ON (Run 29, GG decision 3): BEGIN = the name, the opening, home, the town, the spar, the evening, the road, the awakening, the Forest, the Sapheart, the climb out of the Forest (Cairnspire's lights ahead), the Hall's gate (the Processional), the finale, an ending. The Yard, the Gallery and the rest of the Trials are not on it (TRIALS still plays them); the weapons their shrines held are given at the climb's end. OFF: Run 28's BEGIN exactly (the Cairnspire card, then every Trials room)", true)


## The showcase route is playing: the row ON, the R28 story route under way, inside a BEGIN chain.
static func on() -> bool:
	return F2Tunables.get_b(F2_ROW, true) and Chain.active and Story.route28()


## The chain's rooms on this route (ids from data/chain.json "showcase_rooms"); empty = every room (OFF).
static func room_ids() -> Array:
	if not on():
		return []
	return Chain.data().get("showcase_rooms", ["processional"]) as Array


## The arena's art folder: Run 29's painted bands (R29 SAPHEART ARENA ON and drawn) or "" for Run 28's.
static func arena_dir() -> String:
	if F2Tunables.get_b(ARENA_ROW, true) and ResourceLoader.exists(ARENA_DIR + "arena_back.png"):
		return ARENA_DIR
	return ""


## Trials.rooms() in chain mode keeps only these on the route.
static func keeps(rd: Dictionary) -> bool:
	var ids: Array = room_ids()
	return ids.is_empty() or ids.has(String(rd.get("id", "")))


## The Forest (or the Sapheart's arena) is behind him: the climb out instead of the Cairnspire card. True when it took over.
static func after_forest(tree: SceneTree) -> bool:
	if not on():
		return false
	log.append("join")
	Chain.log.append("join")
	Chain.where = &"forest"  # the Prebake keeps baking under the join (it stands for the story and the Forest)
	ForestRoute.go(tree, JOIN_SCENE)
	return true


## The join's far edge: the weapons the skipped rooms held, then the Hall's gate (the chain's rooms = the Processional only).
static func join_done(tree: SceneTree) -> void:
	if SnowPass.take(tree):  # Run 37 W: F2 WORLD > R37 SNOW PASS (OFF): the Snow between the climb out and the card
		return
	give_skipped()
	if F2Tunables.get_b(ARRIVAL_ROW, true):
		log.append("card")
		card_then_hall = true
		ForestRoute.log.append("card")
		if ForestRoute.scene_handler.is_valid() or tree == null:
			ForestRoute.go(tree, ForestRoute.CARD_SCENE)
		else:
			StoryInk.close(tree, 40, func() -> void: ForestRoute.go(tree, ForestRoute.CARD_SCENE), 30)
		return
	log.append("hall_gate")
	Chain.start_rooms(tree, 0)


## Every shrine step of a room the route skips (by the class pick's own grants), given quietly (Chain.grant: no moment, no card).
static func give_skipped() -> void:
	var keep: Array = room_ids()
	var base: Dictionary = Chain.data().get("grants", {}) as Dictionary
	var given: Array[String] = []
	for r: Variant in (Trials.data().get("rooms", []) as Array):
		var id: String = String((r as Dictionary).get("id", ""))
		if keep.has(id):
			continue
		var v: Variant = Story.class_call(&"grant_of", [id, base])
		var k: String = String(v) if (v is String or v is StringName) else String(base.get(id, ""))
		if k != "" and Chain.grant(StringName(k)):
			given.append(k)
	log.append("grants:" + ",".join(given))
