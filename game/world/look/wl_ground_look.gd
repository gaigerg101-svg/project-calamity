class_name WlGroundLook
extends RefCounted
## Run 44 A (item 2, docs/goal44/ITER_A.md): the Wasteland's ground from a drawn material (PixelLab create_image_pro texture, style = our own kept props/ground.png) instead of
## Run 31/41's procedural cobble mosaic. The pictures are baked offline by tools/r44a/wl_ground.py into `dir` (same file names as the pictures they replace); a chunk swaps its
## Play picture here when the row is ON and a repainted twin exists. F2 WORLD > R44 WL GROUND. OFF = Run 43 exactly.

const ROW: StringName = &"r44a_wl_ground"
const DEFAULT_ON: bool = true  ## ON since the lead's look (22 Nov 04:10; MIGRATIONS[6] row r44a_wl_ground false -> true)

static var dir: String = "res://art/arenas/wasteland/r44a/p41/"  ## place41's twins (of r41/ and r42/ pictures); tests / the candidate probe point it at another set
static var dir44: String = "res://art/arenas/wasteland/r44a/p44/"  ## place44's twins (of D's r44/ pictures), when they exist


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("WORLD", ROW, "R44 WL GROUND",
		"ON (Run 44 A, NEXT item 4): the Wasteland's earth is a drawn material: packed ash soil with half-buried stones and rusted scraps (a PixelLab texture in the place's own umber ramp, darker with depth), instead of the even cobble mosaic. The ash cap, the rims, the planks and every prop are unchanged. OFF: Run 43's ground", DEFAULT_ON)


static func on() -> bool:
	return F2Tunables.get_b(ROW, DEFAULT_ON) if F2Tunables.has(ROW) else DEFAULT_ON  # unregistered (a test, a tool): the default


## A chunk's Play sprite: its repainted twin when the row is ON (one call from WastelandChunk._ready, after Run 42's swap).
static func swap(pl: Sprite2D) -> void:
	if pl == null or pl.texture == null or not on():
		return
	var rp: String = pl.texture.resource_path
	var d: String = ""
	if rp.contains("/arenas/wasteland/r41/") or rp.contains("/arenas/wasteland/r42/"):
		d = dir
	elif rp.contains("/arenas/wasteland/r44/"):
		d = dir44
	if d == "":
		return
	var alt: String = d.path_join(rp.get_file())
	if ResourceLoader.exists(alt):
		pl.texture = load(alt) as Texture2D
