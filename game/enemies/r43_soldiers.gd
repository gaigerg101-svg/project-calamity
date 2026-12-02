class_name R43Soldiers
extends RefCounted
## Run 43 lane E: the Wasteland's three soldiers drawn as their own (F2 BOSSES > R43 DRAWN SOLDIERS, ON by default since the lead's 1x look, 21 Nov; GG's saved file follows through F2Tunables.MIGRATIONS version 5). ON: the Trooper, the Grenadier and the Mule read their drawings from assets/enemies/<id>_r43/
## (PixelLab drawings, clips redrawn on skeleton poses: tools/r43e/p_soldiers.py). OFF: Run 42's sheets, exactly. The data (data/enemies/<id>.json), timings,
## hitboxes and verbs are the same either way: only the drawing differs (IchorEnemy asks art_id() for the sheet, one line).

const ROW: StringName = &"r43e_drawn_soldiers"
const IDS: Dictionary = {&"wl_trooper": &"wl_trooper_r43", &"wl_grenadier": &"wl_grenadier_r43", &"wl_mule": &"wl_mule_r43"}


static func register_f2() -> void:
	F2Tunables.section_of_tab[Rimefang.TAB] = "BOSSES"
	F2Tunables.add_toggle(Rimefang.TAB, ROW, "R43 DRAWN SOLDIERS", "ON (Run 43 E): the Wasteland's Trooper (dust-khaki greatcoat, brass gas-mask, bayonet), Grenadier (canvas apron, bandolier of glass flasks) and Mule (iron tack, Ichor-amber cracks on its back plates) are drawn as their own and animated on skeleton poses. Same verbs, numbers and timings. OFF: Run 42's recoloured sheets exactly", true)
	register_eye_f2()


## F2 BOSSES > R43 EYE MOTION (item 4): the Warden's Eye plays animated clips (the iris narrowing and widening, the cage ribs peeling open in 8 drawings as the tell, the overheat's shudder + steam) instead of five still poses. ON by default since the lead's look; OFF = Run 42 exactly.
const EYE_ROW: StringName = &"r43e_eye_motion"


static func register_eye_f2() -> void:
	F2Tunables.section_of_tab[Rimefang.TAB] = "BOSSES"
	F2Tunables.add_toggle(Rimefang.TAB, EYE_ROW, "R43 EYE MOTION", "ON (Run 43 E): the Warden's Eye moves: the amber iris slit narrows and widens while it waits, the iron cage ribs peel open like claws in 8 drawings as every tell begins and the lens floods crimson, the overheat shudders and vents steam. Same moves, numbers and timings. OFF: Run 42's still poses exactly", true)


static func eye_motion_on() -> bool:
	return F2Tunables.get_b(EYE_ROW, true)  # ON since the lead's 1x look (21 Nov); settings migration 5


static func enabled() -> bool:
	return F2Tunables.get_b(ROW, true)


## The sheet id an enemy reads: its own, or its drawn replacement while the row is ON.
static func art_id(id: StringName) -> StringName:
	if IDS.has(id) and enabled():
		return IDS[id] as StringName
	return id
