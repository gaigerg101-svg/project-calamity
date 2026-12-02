class_name FxSpawner
extends Node
## Spawns one-shot pixelfx sprites (kickoff 7.5 and 11.2). Visual only: gameplay timing is owned by
## MoveRunner and AttackData; this node never decides when anything hits.
##
##   fx.spawn(&"ferrum_slash_arc", socket_global_pos, facing, aim_deg)
##
## The sprite goes under /root/World/Effects (else the first node in group "fx_layer", else the
## current scene), never under a weapon or a shooter. Zero-mixel: scale stays (1,1), rotation stays 0,
## only flip_h mirrors, and the position is rounded to a whole pixel. Directions come from the
## pre-rendered angle animations (a000, a045, a315 ...) listed in data/fx_catalog.json.

const CATALOG_PATH: String = "res://data/fx_catalog.json"
## Relic effects (builder 2) live in their own catalog; it is merged in when it exists.
## Run 05: arcs + finishers (lane B) and projectiles + upgrade-path effects (lane C) each have their own file, so lanes never edit one JSON.
const EXTRA_CATALOGS: Array[String] = ["res://data/fx_catalog_relics.json", "res://data/fx_catalog_world.json", "res://data/fx_catalog_arcs.json", "res://data/fx_catalog_proj.json", "res://data/fx_catalog_r6b.json", "res://data/fx_catalog_r7a.json", "res://data/fx_catalog_r10c.json", "res://data/fx_catalog_r12c.json", "res://data/fx_catalog_r13c.json", "res://data/fx_catalog_r13a.json", "res://data/fx_catalog_r20a.json", "res://data/fx_catalog_r21c.json", "res://data/fx_catalog_r22a.json", "res://data/fx_catalog_r29f.json"]  # Run 10 C: the bow laser and the specials. Run 07 A: the arcs baked from the sword keys (tools/pixellab/arc_follow.py)
const EFFECTS_NODE: NodePath = ^"/root/World/Effects"
const FX_GROUP: StringName = &"fx_layer"

## Run 06 A (GG, 8 Nov: "It removes the character while attacking again"): the hero's own slash arcs and finishers are 70-190 px sheets that start on
## his body; drawn after him they covered 50-88% of his pixels on some ticks (tests/r6_vanish_test.gd, the COVER line). They are drawn one z step behind him
## now, so his body is never under his own effect; the hits, sparks, dust and projectiles still draw in front.
## Run 06 B: the alternates that start on his body (alt_spin, alt_heavy, alt_scythe, alt_life), the accessory looks (flame at the heel, wisps, wings), the thunderclap, ground-slam and feather-burst shocks round him (the feather puff was a white cloud over his body in the capture) and the landing dust.
const BEHIND_HERO: Array[String] = ["arc_", "ferrum_arc", "ferrum_slash_arc", "ferrum_double_slash", "umbra_cut", "fin_",
		"alt_spin", "alt_heavy", "alt_scythe", "alt_life", "acc_ember", "acc_cloak", "acc_wings", "acc_thorn_sigil", "lightning_thunderclap", "impacts_ground_slam", "holy_feather_burst", "land_", "loco_",
		"crit_hit", "sp_", "path_ichor_sigil", "hit_r21_", "hit_r22a_", "hit_r23a_", "hit_r24a_", "r29f_"]  # Run 10 C2: the specials' own looks (sp_*) start on his body: behind him  # Run 07 main: the heavy hit 3 crit flash covered 374 of his 810 pixels on a hit behind him (r6_vanish_test, b2 gate)

static var _catalog: Dictionary = {}
static var _catalog_loaded: bool = false
static var _frames: Dictionary = {}  ## game_id -> SpriteFrames, loaded on first use


## Spawn effect game_id with its pivot on global_pos. facing: +1 right, -1 left (mirrors with flip_h).
## angle_deg: direction of the blow relative to facing, clockwise on screen (0 = straight ahead,
## -90 = up, 90 = down). Returns the sprite, or null for an unknown id. Looping effects are never
## freed here: the caller owns them.
func spawn(game_id: StringName, global_pos: Vector2, facing: int, angle_deg: float = 0.0) -> AnimatedSprite2D:
	var tree: SceneTree = get_tree() if is_inside_tree() else (Engine.get_main_loop() as SceneTree)
	return spawn_in(tree, game_id, global_pos, facing, angle_deg)


## Same as spawn() for code that has no FxSpawner node (world events, tests).
static func spawn_in(tree: SceneTree, game_id: StringName, global_pos: Vector2, facing: int,
		angle_deg: float = 0.0) -> AnimatedSprite2D:
	if not AccessoryFx.sheet_allowed(game_id):  # Run 06 B: the thunderclap, ground slam and feather burst have an F2 OFF row each
		return null
	var sprite: AnimatedSprite2D = AnimatedSprite2D.new()
	sprite.name = String(game_id)
	var anim: StringName = configure(sprite, game_id, facing, angle_deg)
	if anim == &"":
		sprite.free()
		return null
	sprite.animation = anim  # (the cap and the anchor read this sheet's own frames)
	if not HitFxCap.admit(game_id, global_pos.round(), sprite):  # Run 25 A (F2 FX > R25 HIT FX CAP): at most 2 hit layers on one hit point, the strongest wins
		sprite.free()
		return null
	PlaceLights.glow_hit(sprite, game_id)  # Run 42 L (F2 LIGHT > R42 GLOW TUNE): a faint hit spark blooms a pixel or two; one-line hook
	_effects_root(tree).add_child(sprite)
	sprite.global_position = global_pos.round()
	HitFxCap.anchor(game_id, sprite, global_pos.round())  # Run 25 A: a hit layer's drawing is centred on its contact point
	if draws_behind_hero(game_id):
		sprite.z_index = -1  # Run 06 A: the hero's own arcs and finishers sit behind his body (see BEHIND_HERO)
	if not bool(fx_entry(game_id).get("loop", false)):
		sprite.animation_finished.connect(sprite.queue_free)
	sprite.play(anim)
	FxSounds.on_spawn(tree, game_id)  # Run 06 B: the sheet's own sound (thunderclap, ground slam, feather burst, hard landing, ice shatter)
	return sprite


## Points `sprite` at effect game_id: its frames, the pre-rendered angle row (flip_h aware) and the pivot offset, at scale 1
## with no rotation. Used by spawn_in and by pooled sprites (the hero's projectiles) that change row as they fly.
## Returns the animation name to play, or &"" for an unknown id (the sprite is left as it was).
static func configure(sprite: AnimatedSprite2D, game_id: StringName, facing: int, angle_deg: float) -> StringName:
	game_id = WeaponTiers.fx_id(game_id)  # Run 03 A4: the big weapon tier's attack look (<id>_t4), when its sheet exists
	var entry: Dictionary = fx_entry(game_id)
	var frames: SpriteFrames = _frames_for(game_id, entry)
	if frames == null:
		return &""
	var variant: Dictionary = pick_variant(entry, facing, angle_deg)
	var anim: StringName = variant["anim"]
	var flip: bool = variant["flip"]
	if not frames.has_animation(anim):
		push_warning("FxSpawner: '%s' has no animation %s" % [game_id, anim])
		return &""
	sprite.sprite_frames = frames
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.flip_h = flip
	# flip_h mirrors the frame in place, so the pivot column is mirrored too: shift the offset to match
	var size: Array = entry.get("size", [0, 0])
	var pivot: Array = entry.get("pivot", [0, 0])
	var px: int = int(pivot[0])
	var py: int = int(pivot[1])
	sprite.offset = Vector2(float(px - int(size[0])) if flip else float(-px), float(-py))
	WeaponTiers.apply_fx_palette(sprite, game_id)  # Run 03 A4: the weapon tier's colours (a palette swap, nothing blended)
	return anim


## True for the effects that draw behind the hero (his own arcs and finishers).
static func draws_behind_hero(game_id: StringName) -> bool:
	var id: String = String(game_id)
	for prefix: String in BEHIND_HERO:
		if id.begins_with(prefix):
			return true
	return false


## Which pre-rendered animation and flip best show a blow at angle_deg while facing `facing`.
## Every sheet angle v can be used as it is (points along v) or mirrored (points along 180 - v);
## the closest one wins, ties go to the facing side.
static func pick_variant(entry: Dictionary, facing: int, angle_deg: float) -> Dictionary:
	var face_left: bool = facing < 0
	var rad: float = deg_to_rad(angle_deg)
	var target: float = atan2(sin(rad), cos(rad) * (-1.0 if face_left else 1.0))
	var best_deg: float = 0.0
	var best_flip: bool = face_left
	var best_err: float = INF
	for v_var: Variant in entry.get("angles", [0]):
		var v: float = float(v_var)
		for flip: bool in [false, true]:
			var dir: float = deg_to_rad(180.0 - v if flip else v)
			var err: float = absf(angle_difference(dir, target)) + (0.0 if flip == face_left else 0.0001)
			if err < best_err:
				best_err = err
				best_deg = v
				best_flip = flip
	return {"anim": anim_name(best_deg), "flip": best_flip}


## Animation name of a catalog angle: a000, a045, a315 (negative angles wrap to 0..359).
static func anim_name(deg: float) -> StringName:
	return StringName("a%03d" % posmod(roundi(deg), 360))


static func fx_entry(game_id: StringName) -> Dictionary:
	if not _catalog_loaded:
		_catalog_loaded = true
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
		if parsed is Dictionary:
			_catalog = parsed
		else:
			push_error("FxSpawner: cannot read %s" % CATALOG_PATH)
		for extra: String in EXTRA_CATALOGS:
			if FileAccess.file_exists(extra):
				var more: Variant = JSON.parse_string(FileAccess.get_file_as_string(extra))
				if more is Dictionary:
					_catalog.merge(more)
	return _catalog.get(String(game_id), {})


static func has_fx(game_id: StringName) -> bool:
	return not fx_entry(game_id).is_empty()


## Forget the cached catalog and SpriteFrames (tests, hot reload after tools/fx_import).
static func reload() -> void:
	_catalog = {}
	_catalog_loaded = false
	_frames = {}


static func _frames_for(game_id: StringName, entry: Dictionary) -> SpriteFrames:
	if entry.is_empty():
		push_warning("FxSpawner: unknown fx id '%s' (not in %s)" % [game_id, CATALOG_PATH])
		return null
	if not _frames.has(game_id):
		_frames[game_id] = load(String(entry.get("sprite_frames", ""))) as SpriteFrames
	var frames: SpriteFrames = _frames[game_id]
	if frames == null:
		push_error("FxSpawner: cannot load SpriteFrames for '%s'; run tools/fx_import.gd" % game_id)
	return frames


## The node effects live under (also used by MoveRunner for sounds and Projectile for impacts).
static func fx_root(tree: SceneTree) -> Node:
	return _effects_root(tree)


static func _effects_root(tree: SceneTree) -> Node:
	var layer: Node = tree.root.get_node_or_null(EFFECTS_NODE)
	if layer == null:
		layer = tree.get_first_node_in_group(FX_GROUP)
	if layer == null:
		layer = tree.current_scene
	return layer if layer != null else tree.root
