class_name EnemyFx
extends RefCounted
## Run 11 lane B: plays a picked enemy effect once (pixelfx sheets in assets/enemies/fx/<id>/<id>.png + .json, rendered by
## tools/enemies/build_fx.py --approve after the lead's pick on proofs/r11b/pick_burst_acid.png). The sheet's frame rects and pivot
## come from its JSON; played at scale 1 by an AnimatedSprite2D in /World/Effects, freed when it ends. An id with no sheet does nothing
## and returns false (the caller keeps its code-drawn stand-in).

static var _frames: Dictionary = {}  ## id -> [SpriteFrames, pivot Vector2]
const TAB: String = "WORLD"
const ROW: StringName = &"r11b_enemy_fx"
const NATURE_ROW: StringName = &"r22c_enemy_nature"
const R25_ROW: StringName = &"r25c_enemy_fx"  ## Run 25 C2: a distinct attack effect per enemy type (data "attack_fx_r25")
const R26_ROW: StringName = &"r26c_enemy_fx"  ## Run 26 C: the critic's three redrawn (data "attack_fx_r26"); ON: the judge kept all three (the Ox on its retake D)


## One F2 OFF row for the new default (lead picks 47 and 48): OFF = the code-drawn stand-ins (IchorBurst, the code acid splat).
static func register_f2() -> void:
	F2Tunables.add_toggle(TAB, ROW, "ENEMY FX: PIXELFX", "ON: the picked pixelfx Ichor burst and acid splash on the enemies (fx picks 47, 48). OFF: the code-drawn stand-ins", true)
	F2Tunables.add_toggle(TAB, R25_ROW, "R25 ENEMY FX", "ON (Run 25 C, GG: \"why are multiple enemies using the same animated attack\"): every enemy type has its own attack effect shaped like its attack (the censer's swing, the hound's charge streaks, the moth's scattered wings, the acolyte's closing glyphs, the pilgrim's shove, the duelist's thrust, the acid's splash crown, the lens's muzzle flare, the ox's floor crack; the lancer keeps its ice), new pixelfx effects in each family's colours (data/enemies/<id>.json attack_fx_r25). OFF: Run 24's nature touches", true)
	F2Tunables.add_toggle(TAB, R26_ROW, "R26 ENEMY FX", "ON (Run 26 C, the Run 25 critic): the Acolyte's ward shuts on its hand (no ring round its body), the Moth sheds solid flapping wings readable at 1x, the Ox's slam heaves a wave of rubble along the floor (no cream-gold arc, no floor flash); data/enemies/<id>.json attack_fx_r26 (the blind judge kept all three: the Acolyte's ward on its hand, the Moth's wings, the Ox's rubble wave). OFF: Run 25's effects", true)
	F2Tunables.add_toggle(TAB, Mawroot.SNIFF_ROW, "R31 MAWROOT SNIFF", "ON (Run 31 F, W's join: rot creatures hunt Ichor): a Mawroot turns to your eye's glow and holds 16 ticks before its first bite. OFF: Run 30 (the first tell at once)", true)
	F2Tunables.add_toggle(TAB, IchorEnemy.DEATH_ROW, "R31 ENEMY DEATHS", "ON (Run 31 F, GG note 12: \"every enemy plays a looping animation after death\"): a kill plays the death drawing once, the body lies STILL (14 ticks), then dissolves in an ordered dither (18 ticks, alpha 0/255); a kind with no death drawing holds its hurt pose (the Ox) or falls and lies still (the Moth). OFF: Run 30 (the blink from tick 32 of 48)", true)
	F2Tunables.add_toggle(TAB, NATURE_ROW, "ENEMY NATURE FX", "ON (Run 22 C, GG's D4): every enemy's attack gets a nature / element pixelfx touch in its own family colours (thorns, vines, leaves, roots, a bloom, a quake, earth spikes; data/enemies/<id>.json nature_fx). OFF: Run 21 (no touch)", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func nature_on() -> bool:
	return F2Tunables.get_b(NATURE_ROW, true)


static func r25_on() -> bool:
	return F2Tunables.get_b(R25_ROW, true)


static func r26_on() -> bool:
	return F2Tunables.get_b(R26_ROW, true)


## The rows an enemy's attack plays: Run 25's own effect (data "attack_fx_r25") when R25 ENEMY FX is on and the enemy has one, else Run 24's
## nature touch (data "nature_fx").
static func rows_of(d: Dictionary) -> Array:
	if r26_on() and d.has("attack_fx_r26"):  # Run 26 C: the critic's three, redrawn
		return d["attack_fx_r26"] as Array
	if r25_on() and d.has("attack_fx_r25"):
		return d["attack_fx_r25"] as Array
	return d.get("nature_fx", []) as Array


## The acid glob's landing splash (the Gullet Miner's spit): Run 25's splash crown, or Run 24's toxic puddle.
static func spit_land_id() -> StringName:
	return &"en25_miner" if r25_on() and has_fx(&"en25_miner") else &"en22_miner"


static func has_fx(id: StringName) -> bool:
	return ResourceLoader.exists("res://assets/enemies/fx/%s/%s.png" % [id, id])


static func _load(id: StringName) -> Array:
	if _frames.has(id):
		return _frames[id] as Array
	var base: String = "res://assets/enemies/fx/%s/%s" % [id, id]
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	var tex: Texture2D = load(base + ".png") as Texture2D
	var sf: SpriteFrames = SpriteFrames.new()
	var pivot: Vector2 = Vector2.ZERO
	var cell_w: float = 0.0
	if meta is Dictionary and tex != null:
		var m: Dictionary = meta
		var px: Dictionary = (m.get("meta", {}) as Dictionary).get("pixelfx", {}) as Dictionary
		var pv: Array = px.get("pivot", [0, 0])
		pivot = Vector2(float(pv[0]), float(pv[1]))
		cell_w = float((m.get("frames", [{}])[0] as Dictionary).get("frame", {}).get("w", 0))
		var fps: float = float(px.get("fps", 30))
		sf.set_animation_loop(&"default", false)
		sf.set_animation_speed(&"default", fps)
		for f: Variant in (m.get("frames", []) as Array):
			var r: Dictionary = (f as Dictionary)["frame"]
			var at: AtlasTexture = AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"]))
			sf.add_frame(&"default", at)
	_frames[id] = [sf, pivot, cell_w]
	return _frames[id] as Array


static func play(tree: SceneTree, id: StringName, at: Vector2, flip: bool = false) -> bool:
	if tree == null or not on() or not has_fx(id):
		return false
	var d: Array = _load(id)
	var s: AnimatedSprite2D = AnimatedSprite2D.new()
	s.name = String(id)
	s.sprite_frames = d[0] as SpriteFrames
	s.centered = false
	var pv: Vector2 = d[1] as Vector2
	s.flip_h = flip  # mirrored: the pivot mirrors with it (the cell is as wide as its first drawing)
	s.offset = Vector2(-(float(d[2]) - pv.x) if flip else -pv.x, -pv.y)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = at.round()
	s.z_index = -1  # behind the hero and the enemies (locked: effects stay behind him)
	s.animation_finished.connect(s.queue_free)
	IchorDrop.layer(tree).add_child(s)
	s.play(&"default")
	return true


## Run 22 C (GG's D4: more nature on the enemies' attacks): the touch an enemy's attack carries, read from its data file:
##   "nature_fx": [{"on": "tell" | "attack", "fx": "en22_thrall", "at": [x, y] (px from its feet, x toward where it faces), "flip": true (mirror with its facing)}]
## Pixelfx sheets in assets/enemies/fx/<fx>/ in the enemy's family colours (tools/r22/c_fx_build.py). F2 WORLD > ENEMY NATURE FX.
static func nature_touch(e: IchorEnemy, phase: StringName) -> void:
	if e == null or not nature_on() or not e.is_inside_tree():
		return
	var rows: Array = rows_of(e.data)
	for row: Variant in rows:
		var d: Dictionary = row as Dictionary
		if StringName(String(d.get("on", "attack"))) != phase:
			continue
		var at: Array = d.get("at", [0, 0]) as Array
		var pos: Vector2 = e.global_position + Vector2(float(at[0]) * float(e.facing), float(at[1]))
		play(e.get_tree(), StringName(String(d.get("fx", ""))), pos, bool(d.get("flip", false)) and e.facing < 0)

