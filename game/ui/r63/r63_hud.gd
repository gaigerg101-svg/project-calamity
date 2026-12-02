class_name R63Hud
extends RefCounted
## Run 63 lane K: the HUD's Run 63 parts, drawn into HeroHud's R35Weapon part (the big framed weapon at the top left) right after it.
##   draw_weapons (C3, SKILLS > R63 THREE WEAPONS): under the big frame, a row of the weapons he owns in key order (1 sword, 2 magic, 3 bow), 16 px icons
##     in 18 px frames: the one in his hand lit (a cream frame on dusk), the others dark (a lavender frame on night, the icon dimmed); nothing with the row
##     OFF or with one weapon. Whole pixels, no scaling, no gold.
##   draw_hex (B4, lane H's HEX: R63Hex.sealed() / left_f() in game/bosses/r59/r63_hex.gd, read by path so this file never needs H's class): the sealed
##     power's icon (double jump, grapple, or the special's glyph) with a crimson cross and the seconds left, right of the row.

const ORDER: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta"]
const ROW_AT: Vector2 = Vector2(2, 40)  ## inside the R35Weapon part (at (2, 2) on screen): the row's top-left at (4, 42)
const SLOT: int = 18
const GAP: int = 1
const HEX_PATH: String = "res://game/bosses/r59/r63_hex.gd"
const DIMMED: Color = Color(0.45, 0.42, 0.55, 1.0)
const CROSS: Color = Color("e0314a")  ## ferrum_3: danger on the HUD (crimson); never gold
const CROSS_DARK: Color = Color("9a1d3c")

static var _hex: Script = null
static var _hex_tried: bool = false


## The weapons he owns now, in key order.
static func owned() -> Array[StringName]:
	var out: Array[StringName] = []
	for w: StringName in ORDER:
		if Progression.unlocked(w):
			out.append(w)
	return out


## The row's width in px (0 when it is not drawn): the hex icon starts right of it.
static func row_w() -> int:
	if not R63Weapons.on():
		return 0
	var n: int = owned().size()
	return 0 if n < 2 else n * (SLOT + GAP)


static func draw_weapons(hud: HeroHud, c: Control) -> void:
	if not R63Weapons.on() or hud.hero == null or hud.hero.combat == null:
		return
	var ws: Array[StringName] = owned()
	if ws.size() < 2:
		return
	var held: StringName = hud.hero.combat.weapon
	for i: int in ws.size():
		var at: Vector2 = ROW_AT + Vector2(i * (SLOT + GAP), 0)
		var lit: bool = ws[i] == held
		c.draw_rect(Rect2(at, Vector2(SLOT, SLOT)), UiStyle.INK)
		c.draw_rect(Rect2(at + Vector2(1, 1), Vector2(SLOT - 2, SLOT - 2)), UiStyle.CREAM if lit else UiStyle.DIM)
		c.draw_rect(Rect2(at + Vector2(2, 2), Vector2(SLOT - 4, SLOT - 4)), UiStyle.DUSK if lit else UiStyle.NIGHT)
		var ic: Texture2D = R35Hud.weapon_icon(ws[i])
		if ic != null:
			c.draw_texture(ic, at + Vector2(1, 1), Color.WHITE if lit else DIMMED)


static func hex_script() -> Script:
	if not _hex_tried:
		_hex_tried = true
		if ResourceLoader.exists(HEX_PATH):
			_hex = load(HEX_PATH) as Script
	return _hex


## What the Headmaster's hex seals now (&"" / &"double_jump" / &"grapple" / &"special") and its ticks left; &"" without H's file.
static func hex_now() -> Array:
	var s: Script = hex_script()
	if s == null:
		return [&"", 0]
	var sealed: Variant = s.call(&"sealed")
	var left: Variant = s.call(&"left_f")
	return [StringName(str(sealed)) if sealed != null else &"", int(left) if left != null else 0]


static func draw_hex(hud: HeroHud, c: Control) -> void:
	var h: Array = hex_now()
	var what: StringName = h[0] as StringName
	var tell: bool = false
	if what == &"":
		var s: Script = hex_script()  # the 40-tick tell before a seal: the icon blinks (no cross yet)
		var tv: Variant = s.call(&"telling") if s != null else null
		what = StringName(str(tv)) if tv != null else &""
		if what == &"" or (Engine.get_physics_frames() / 6) % 2 == 1:
			return
		tell = true
	var at: Vector2 = ROW_AT + Vector2(row_w() + (2 if row_w() > 0 else 0), 0)
	c.draw_rect(Rect2(at, Vector2(SLOT, SLOT)), UiStyle.INK)
	c.draw_rect(Rect2(at + Vector2(1, 1), Vector2(SLOT - 2, SLOT - 2)), CROSS_DARK)
	c.draw_rect(Rect2(at + Vector2(2, 2), Vector2(SLOT - 4, SLOT - 4)), UiStyle.NIGHT)
	var ic: Texture2D = null
	match what:
		&"double_jump":
			ic = UiStyle.tex("res://assets/ui/icons/tab/double_jump.png")
		&"grapple":
			ic = UiStyle.tex("res://assets/ui/icons/tab/grapple.png")
		_:
			ic = UiStyle.tex("res://assets/ui/icons/specials/%s_16.png" % String(hud.special_node()))
	if ic != null:
		c.draw_texture(ic, at + Vector2(1, 1), Color.WHITE if tell else DIMMED)
	if tell:
		return
	for i: int in SLOT - 4:  # the cross: two 2 px diagonals corner to corner
		c.draw_rect(Rect2(at + Vector2(2 + i, 2 + i), Vector2(2, 1)), CROSS)
		c.draw_rect(Rect2(at + Vector2(SLOT - 4 - i, 2 + i), Vector2(2, 1)), CROSS)
	var secs: int = ceili(float(int(h[1])) / 60.0)
	UiStyle.text(c, at + Vector2(SLOT + 2, 4), str(secs), UiStyle.CREAM)
