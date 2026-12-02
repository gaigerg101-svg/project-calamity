class_name R42Enemies
extends RefCounted
## Run 42 lane E: the one F2 row of the three new enemies (F2 BOSSES > R42 NEW ENEMIES) and the Warden's Eye's row. OFF = a new enemy frees itself in its first _ready, BEFORE any component, group,
## drawing or collision exists (the spawn is as if nothing stood there: Run 41's rooms exactly).

const ROW: StringName = &"r42e_new_enemies"
const EYE_ROW: StringName = &"r42e_warden_eye"


static func register_f2() -> void:
	F2Tunables.section_of_tab[Rimefang.TAB] = "BOSSES"
	F2Tunables.add_toggle(Rimefang.TAB, ROW, "R42 NEW ENEMIES", "ON (Run 42 E, GG 21 Nov: 'more generations of making enemies'): the Sap Lurker (Forest: a resin pool that erupts under whoever stands by it), the Glacier Tortoise (Snow S5/S6: a shell that shrugs off every blow from the front) and the Flare Kite (Wasteland: a lantern on a kite that rides the vents and drops flares) stand where the rooms place them. OFF: the spawns stand empty (nothing is created)", true)
	F2Tunables.add_toggle(Rimefang.TAB, EYE_ROW, "R42 WARDEN'S EYE", "ON (Run 42 E): the Wasteland's boss, the Warden's Eye (a searchlight on a mast: hide behind cover, parry its bolt, strike the open lens), at the end of the Wasteland's trench arena. OFF: the arena has no Eye", true)
	R43Soldiers.register_f2()  # Run 43 E: BOSSES > R43 DRAWN SOLDIERS (registered with the R42 rows)


static func enabled() -> bool:
	return F2Tunables.get_b(ROW, true)


static func eye_enabled() -> bool:
	return F2Tunables.get_b(EYE_ROW, true)


## Called first in a new enemy's _ready(): true = it may stand. OFF frees it at once (nothing else has been built yet).
static func gate(e: Node2D) -> bool:
	register_f2()
	if enabled():
		return true
	e.set_physics_process(false)
	e.visible = false
	if e is IchorEnemy:  # IchorEnemy builds these as members and parents them in its _ready, which has not run: free them or each OFF spawn leaks 7 nodes
		var ie: IchorEnemy = e as IchorEnemy
		for n: Node in [ie.health, ie.hurtbox, ie.hitbox, ie.visual, ie.body_sprite, ie.aura_sprite, ie.paint_sprite]:
			if is_instance_valid(n) and not n.is_inside_tree():
				n.free()
	e.queue_free()
	return false


## The solid crimson ground line of a tell (rule P9: solid, never dotted): `from`..`to` x on the floor row of `n`, posts at both ends, hot in its last 8 ticks.
## Run 54 E: gold = true on a gold beat (R54EnemyGold.cue_gold): the same line in the parry gold (IchorEnemy.TELL_COLORS gold), never red on a parryable blow.
static func draw_reach(n: CanvasItem, from_x: float, to_x: float, hot: bool, post_h: int = 9, gold: bool = false) -> void:
	var col: Color = Color("ff5a5a") if hot else Color("ff3b2f")  # tell_dodge red (palette ramp tell_dodge step 2); e0314a was ferrum_3, a hero-school step
	if gold:
		col = Color("fff08a") if hot else Color("ffc934")
	var ink: Color = Color("12081a")
	var a: float = minf(from_x, to_x)
	var b: float = maxf(from_x, to_x)
	n.draw_rect(Rect2(a, -3.0, b - a, 4.0), ink)
	n.draw_rect(Rect2(a, -2.0, b - a, 2.0), col)
	for px: float in [a - 1.0, b - 1.0]:
		n.draw_rect(Rect2(px - 1.0, -float(post_h) - 1.0, 5.0, float(post_h) + 3.0), ink)
		n.draw_rect(Rect2(px, -float(post_h), 3.0, float(post_h) + 1.0), col)
