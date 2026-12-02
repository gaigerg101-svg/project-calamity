class_name R35Hud
extends RefCounted
## Run 35 lane U, item 2 (GG 19 Nov: "the top left those two icons need to show what type you're currently using ... not with text"; rule U5, mock docs/goal35/ui/hud_mock_*.png,
## fresh-eyes answers docs/goal35/ui/FRESH_EYES.md): the weapon in hand is ONE big framed picture (30 x 30, a bright cream frame, the weapon's own icon) at the top left; its right-click
## special is a ROUND glass on the frame's lower-right corner that fills with mana from the bottom (a circle is not a weapon: a stranger took a square badge for a spare weapon), its
## glyph etched in; the key digit and the name tag are gone: 0 words. A switch gives a short pop (the frame hops `r35u.hud_pop_px` px and wears an outer rim for `hud_pop_ticks` ticks; no flash).
## Drawn into one HeroHud part (`R35Weapon`) over the plate; the old slots are hidden while this is ON. Whole pixels, no scaling, no gold (gold = parry only), no crimson.
## F2 SKILLS > R35 WEAPON HUD ON = this, OFF = the Run 34 HUD (two slots, a name tag).

const ROW: StringName = &"r35u_weapon_hud"
const FRAME: Vector2 = Vector2(2, 1)  ## the frame's top-left inside the part (the part sits at (2, 2): the frame is at (4, 3) on screen)
const FRAME_PX: int = 30
const GLASS_C: Vector2 = Vector2(33, 28)  ## the glass's centre inside the part
const GLASS_R: int = 10
const STAFF: String = "res://assets/ui/icons/r35/staff.png"
const BOW: String = "res://assets/ui/icons/r35/bow.png"


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("SKILLS", ROW, "R35 WEAPON HUD", "ON (Run 35, GG 19 Nov: \"show better what type you're using, not with text\"): the weapon in hand is one big bright framed picture at the top left, its right-click special a round glass on its corner that fills with mana, a short pop on a switch, no key digit and no name tag (0 words). OFF: Run 34's HUD (two equal slots, a name tag)", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func pop_ticks() -> int:
	return CombatConfig.get_i("r35u", "hud_pop_ticks", 10)


static func pop_px() -> int:
	return CombatConfig.get_i("r35u", "hud_pop_px", 2)


## The weapon's picture: the sword's, for magic the staff (the old hand and orb read as bare hands to a stranger), for the bow a bold one (the old one was a thin dim teal outline that read as a play button at 1x).
static func weapon_icon(w: StringName) -> Texture2D:
	if w == &"arcanum":
		return UiStyle.tex(STAFF)
	if w == &"sagitta":
		return UiStyle.tex(BOW)
	return UiStyle.item_icon(w)


## How full the glass is: the mana he has over the special's price (0-1), 1 while he can pay it.
static func fill_frac(mana: float, cost: float) -> float:
	return clampf(mana / maxf(cost, 1.0), 0.0, 1.0)


## Rows of the glass the liquid covers (of 2 * (GLASS_R - 1)).
static func liquid_rows(frac: float) -> int:
	return clampi(roundi(frac * float(2 * (GLASS_R - 1))), 0, 2 * (GLASS_R - 1))


## The hop of the frame during a pop (px up), 0 when none: it lifts for the first half and settles.
static func hop(pop_f: int) -> int:
	return pop_px() if pop_f > pop_ticks() / 2 else 0


## Draws the weapon and its glass into the part `c` (0, 0 = the part's top-left).
static func draw(hud: HeroHud, c: Control) -> void:
	if hud.hero == null or hud.hero.combat == null:
		return
	var w: StringName = hud.hero.combat.weapon
	var up: float = -float(hop(hud.pop_f))
	var at: Vector2 = FRAME + Vector2(0, up)
	if hud.pop_f > 0:  # the pop's outer rim (a shape, not a flash)
		c.draw_rect(Rect2(at - Vector2(1, 1), Vector2(FRAME_PX + 2, FRAME_PX + 2)), UiStyle.DIM, false)
	c.draw_rect(Rect2(at, Vector2(FRAME_PX, FRAME_PX)), UiStyle.INK)
	c.draw_rect(Rect2(at + Vector2(1, 1), Vector2(FRAME_PX - 2, FRAME_PX - 2)), UiStyle.CREAM)
	c.draw_rect(Rect2(at + Vector2(3, 3), Vector2(FRAME_PX - 6, FRAME_PX - 6)), UiStyle.DUSK)
	c.draw_rect(Rect2(at + Vector2(3, 3), Vector2(FRAME_PX - 6, 1)), UiStyle.CLOTH)
	var ic: Texture2D = weapon_icon(w)
	if ic != null:
		c.draw_texture(ic, at + Vector2(6, 6))
	if not hud.special_unlocked():
		return
	_draw_glass(hud, c, w)


static func _draw_glass(hud: HeroHud, c: Control, w: StringName) -> void:
	var ctr: Vector2 = GLASS_C
	var cost: float = hud.hero.combat.special_cost()
	var frac: float = fill_frac(hud.hero.combat.mana, cost)
	var ready: bool = frac >= 0.999  # the glass IS the cooldown here (HeroCombat's special_cooldown_frac is 1 - mana / price): no second veil
	c.draw_texture(TreeFaceBase.disc_tex(GLASS_R, UiStyle.INK, UiStyle.INK, 0), ctr - Vector2(GLASS_R + 1, GLASS_R + 1))
	c.draw_texture(TreeFaceBase.disc_tex(GLASS_R - 1, UiStyle.NIGHT, UiStyle.DIM if not ready else UiStyle.CREAM, 1), ctr - Vector2(GLASS_R, GLASS_R))
	# the liquid, row by row from the bottom: the arcanum ramp (the mana colour), a light surface
	var rows: int = liquid_rows(frac)
	var inner: float = float(GLASS_R - 2)
	var top: int = int(ctr.y + inner) - rows
	for ry: int in rows:
		var yy: int = int(ctr.y + inner) - 1 - ry
		var dy: float = float(yy) + 0.5 - ctr.y
		var half: float = sqrt(maxf(inner * inner - dy * dy, 0.0))
		var x0: int = int(ceil(ctr.x - half))
		var x1: int = int(floor(ctr.x + half))
		if x1 > x0:
			var col: Color = UiStyle.MANA_RAMP[3] if ry == rows - 1 else (UiStyle.MANA_RAMP[2] if ry >= rows - 3 else UiStyle.MANA_RAMP[1])
			c.draw_rect(Rect2(x0, yy, x1 - x0, 1), col)
	# the special's glyph (12 px), etched: deep violet over the liquid, pale over the empty part (a hint: the glass itself says "a meter")
	var g: Texture2D = UiStyle.tex("res://assets/ui/icons/specials/%s_12.png" % String(hud.special_node()))
	if g != null:
		var gy: int = int(ctr.y) - 6
		var gx: int = int(ctr.x) - 6
		var split: int = clampi(top - gy, 0, 12)  # glyph rows above `top` are over the empty glass
		var pale: Color = UiStyle.CREAM if ready else UiStyle.SOFT
		if split > 0:
			c.draw_texture_rect_region(g, Rect2(gx, gy, 12, split), Rect2(0, 0, 12, split), pale)
		if split < 12:
			c.draw_texture_rect_region(g, Rect2(gx, gy + split, 12, 12 - split), Rect2(0, split, 12, 12 - split), UiStyle.MANA_RAMP[0])
	if hud.ready_f > 0:  # it became ready: a bright rim for a few ticks
		c.draw_texture(TreeFaceBase.disc_tex(GLASS_R + 1, Color(0, 0, 0, 0), UiStyle.CREAM, 1), ctr - Vector2(GLASS_R + 2, GLASS_R + 2))
