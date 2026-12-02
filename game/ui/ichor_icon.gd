class_name IchorIcon
extends RefCounted
## Run 45 lane M (GG 22 Nov: "the ichor icon needs to look better ... some enemies need to drop it and have an animation when you pick it up"): the ONE Ichor drawing. A faceted gold teardrop
## crystal (lit left, shaded right, a white glint that blinks), 9 x 11 for the HUD counter and a 7 x 9 shard for the pickups (IchorPickup, EnemyIchor). Whole pixels in the Ichor ramp, drawn in code
## (nothing to import). Picked by eye from 3 candidates on proofs/fx_pick/r45_m_ichor_icon.html (A: the clean teardrop; B's split facet read as holes at 1x; C was a plump drop that blurred into a coin).
## F2 WORLD > R45 ICHOR (default OFF until the lead plays it): ON = this icon on the HUD counter + this shard on every pickup; OFF = Run 44's icon and shard exactly.
## HUD hook (one line in hero_hud.gd, lane W's file): `if not IchorIcon.draw_hud(c, Vector2(0, -1 + hop), ichor_pop_f) and ic != null:` in place of `if ic != null:` in the IchorCounter draw.

const ROW: StringName = &"r45m_ichor"
const INK: Color = Color("0b0912")
const COLS: Dictionary[String, Color] = {"K": Color("0b0912"), "d": Color("8a4410"), "o": Color("e08a14"), "g": Color("ffc934"), "h": Color("ffe06a"), "w": Color("fff8e0")}
const ICON_ROWS: Array[String] = [
	"....K....",
	"...KhK...",
	"...KgoK..",
	"..KhgooK.",
	"..KwgooK.",
	".KhggoooK",
	".KhgggooK",
	".KgggoooK",
	".KdgooodK",
	"..KdoodK.",
	"...KKK...",
]
const SHARD_ROWS: Array[String] = [
	"...K...",
	"..KhK..",
	"..KgoK.",
	".KwgooK",
	".KgggoK",
	".KgoodK",
	"..KddK.",
	"...KK..",
	".......",
]
const SIZE: Vector2i = Vector2i(9, 11)
const SHARD_SIZE: Vector2i = Vector2i(7, 9)


static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", ROW, "R45 ICHOR", "ON (Run 45 M, GG 22 Nov: 'the ichor icon needs to look better'): a new faceted gold crystal icon on the HUD counter and on every Ichor pickup, the pickups fly to the counter and the counter pulses as each lands. OFF: Run 44's icon and shards", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


## The HUD counter's icon at `at` (its top-left, whole pixels). Returns false when the row is OFF (the caller draws the old icon). `pop_f` > 0 = a pickup just landed: the crystal flares (hot colours + four sparks).
static func draw_hud(ci: CanvasItem, at: Vector2, pop_f: int) -> bool:
	if not on():
		return false
	_draw_rows(ci, ICON_ROWS, at.round(), pop_f > 0, Engine.get_physics_frames())
	if pop_f > 0:
		var o: Vector2 = at.round() + Vector2(4.0, 5.0)
		for d: Vector2i in [Vector2i(-6, -1), Vector2i(6, -1), Vector2i(0, -7), Vector2i(0, 7)] if pop_f > 3 else [Vector2i(-5, 2), Vector2i(5, 2), Vector2i(-3, -6), Vector2i(3, 6)]:
			ci.draw_rect(Rect2(o + Vector2(d), Vector2.ONE), COLS["h"])
	return true


## A pickup shard centred on the node's origin (7 x 9). `tick` blinks the glint.
static func draw_shard(ci: CanvasItem, tick: int) -> void:
	_draw_rows(ci, SHARD_ROWS, -Vector2(3.0, 4.0), false, tick)


static func _draw_rows(ci: CanvasItem, rows: Array[String], at: Vector2, hot: bool, tick: int) -> void:
	var glint: bool = (tick / 24) % 3 != 0  # the glint blinks off every third beat
	for y: int in rows.size():
		var row: String = rows[y]
		for x: int in row.length():
			var ch: String = row.substr(x, 1)
			if ch == ".":
				continue
			if ch == "w" and not glint:
				ch = "h"
			var c: Color = COLS[ch]
			if hot and ch == "g":
				c = COLS["h"]
			elif hot and ch == "o":
				c = COLS["g"]
			ci.draw_rect(Rect2(at + Vector2(float(x), float(y)), Vector2.ONE), c)
