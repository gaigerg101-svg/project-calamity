extends GdUnitTestSuite
## Run 06 Step 0, GG after playing Run 05 (8 Nov, 22:40): "It removes the character while attacking again." The hero must be visible on
## EVERY tick of EVERY move. With the PixelLab body on (the default) this walks each weapon through its moves (held combo standing and
## running, up and down attacks, air attacks rising and falling, the right-click special on the ground and in the air, dash then attack,
## parry) and on every physics tick counts the opaque pixels the hero's body actually draws. Under 300 = a vanish tick.
## The body's sprites come from HeroVisual.body_sprites() when the visual has it (lane A's two layers: legs + upper, or full), else its one sprite.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const MIN_PIXELS: int = 300
const WEAPONS: Array[StringName] = [&"ferrum", &"arcanum", &"umbra", &"sagitta"]
const ACTIONS: Array[StringName] = [&"jump", &"move_right", &"move_left", &"move_up", &"move_down", &"attack_a", &"attack_b", &"dash", &"parry"]

var _hero: Hero
var _bad: Array[String] = []
var _px_cache: Dictionary = {}  ## "atlas path|region" -> opaque pixel count
var _img_cache: Dictionary = {}  ## atlas path -> Image
var _ticks: int = 0
var _min_seen: int = 1 << 30


func before_test() -> void:
	_preset = "crisp"
	_awake = false
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	_bad.clear()
	_ticks = 0
	_min_seen = 1 << 30
	_min_uncovered = 1 << 30
	_worst_cover = ""
	_cover_max.clear()


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()
	# Run 35 lead (gate leak): this suite's hero has no World, so MoveRunner's pooled sound players land on the root and stay in the
	# tree; the next suites reused them outside their own effects layer (a4_weapons "0 players for 24 sounds"). Free them here.
	MoveRunner.stop_all_sfx()
	for c: Node in get_tree().root.get_children():
		if c is AudioStreamPlayer:
			c.free()


var _preset: String = "crisp"
var _awake: bool = false


func _new_body(weapon: StringName) -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 30.0), _preset)
	_hero.combat.set_slot(&"a", weapon)
	_hero.awakened = _awake


func _opaque(tex: Texture2D) -> int:
	if tex == null:
		return 0
	var atlas: Texture2D = tex
	var region: Rect2i = Rect2i(0, 0, tex.get_width(), tex.get_height())
	if tex is AtlasTexture:
		atlas = (tex as AtlasTexture).atlas
		region = Rect2i((tex as AtlasTexture).region)
	if atlas == null:
		return 0
	var key: String = "%s|%s" % [atlas.resource_path if atlas.resource_path != "" else str(atlas.get_instance_id()), str(region)]
	if _px_cache.has(key):
		return int(_px_cache[key])
	var img: Image = _img_cache.get(atlas.resource_path, null) as Image if atlas.resource_path != "" else null
	if img == null:
		img = atlas.get_image()
		if img == null:
			return 0
		if img.is_compressed():
			img.decompress()
		if atlas.resource_path != "":
			_img_cache[atlas.resource_path] = img
	var n: int = 0
	var r: Rect2i = region.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if img.get_pixel(x, y).a > 0.5:
				n += 1
	_px_cache[key] = n
	return n


func _body_sprites() -> Array:
	var v: Node = _hero.visual
	if v != null and v.has_method(&"body_sprites"):
		return v.call(&"body_sprites") as Array
	return [(v as HeroVisual).sprite] if v != null else []


func _sprite_pixels(ci: CanvasItem) -> int:
	if ci == null or not ci.is_visible_in_tree():
		return 0
	if ci.modulate.a * ci.self_modulate.a < 0.5 or _hero.modulate.a < 0.5:
		return 0
	var tex: Texture2D = null
	var pos: Vector2 = Vector2.ZERO
	if ci is AnimatedSprite2D:
		var s: AnimatedSprite2D = ci as AnimatedSprite2D
		if s.sprite_frames == null or not s.sprite_frames.has_animation(s.animation):
			return 0
		tex = s.sprite_frames.get_frame_texture(s.animation, s.frame)
		pos = s.global_position + s.offset
	elif ci is Sprite2D:
		var s2: Sprite2D = ci as Sprite2D
		tex = s2.texture
		pos = s2.global_position + s2.offset
	if pos.distance_to(_hero.global_position) > 96.0:
		return 0  # drawn far away from him = gone from where the player looks
	return _opaque(tex)


## Run 06 A: COVER. A tick can pass the pixel count and still show no hero: an effect sprite (arc, finisher, bolt) drawn after him covers his
## pixels. This counts the hero's body pixels that are NOT covered by an opaque pixel of a later-drawn world sprite (same canvas, higher z or
## later in the tree; additive and other blend materials do not cover). The vanish is judged on these uncovered pixels as well.
const MIN_UNCOVERED: int = 150
const MIN_UNCOVERED_FRAC: float = 0.5  ## and at least this share of his body pixels
const COVER_EXEMPT: Array[String] = ["umbra_blink"]  ## the dagger blink strike hides him on purpose for its jump (HeroCombat.BLINK_HIDE_F)
var _local_px: Dictionary = {}  ## "atlas|region" -> PackedVector2Array of the opaque local pixels
var _min_uncovered: int = 1 << 30
var _worst_cover: String = ""
var _cover_max: Dictionary = {}  ## texture file -> the most body pixels it covered on one tick


func _tex_of(ci: CanvasItem) -> Dictionary:
	## {tex, tl: Vector2 (world top-left of the drawn rect), flip: bool, size: Vector2i} or {} when nothing is drawn
	var tex: Texture2D = null
	var off: Vector2 = Vector2.ZERO
	var centered: bool = true
	var flip: bool = false
	if ci is AnimatedSprite2D:
		var s: AnimatedSprite2D = ci as AnimatedSprite2D
		if s.sprite_frames == null or not s.sprite_frames.has_animation(s.animation):
			return {}
		tex = s.sprite_frames.get_frame_texture(s.animation, s.frame)
		off = s.offset
		centered = s.centered
		flip = s.flip_h
	elif ci is Sprite2D:
		var s2: Sprite2D = ci as Sprite2D
		if s2.hframes > 1 or s2.vframes > 1 or s2.region_enabled:
			return {}
		tex = s2.texture
		off = s2.offset
		centered = s2.centered
		flip = s2.flip_h
	if tex == null:
		return {}
	var size: Vector2 = Vector2(tex.get_size())
	var tl: Vector2 = off - (size * 0.5 if centered else Vector2.ZERO)
	tl = (tl + Vector2(0.5, 0.5)).floor()
	return {"tex": tex, "tl": (ci as Node2D).global_position + tl, "flip": flip, "size": Vector2i(size)}


func _atlas_img(tex: Texture2D) -> Image:
	var atlas: Texture2D = tex
	if tex is AtlasTexture:
		atlas = (tex as AtlasTexture).atlas
	if atlas == null:
		return null
	var img: Image = _img_cache.get(atlas.resource_path, null) as Image if atlas.resource_path != "" else null
	if img == null:
		img = atlas.get_image()
		if img != null and img.is_compressed():
			img.decompress()
		if img != null and atlas.resource_path != "":
			_img_cache[atlas.resource_path] = img
	return img


func _local_pixels(tex: Texture2D) -> PackedVector2Array:
	var atlas: Texture2D = tex
	var region: Rect2i = Rect2i(0, 0, tex.get_width(), tex.get_height())
	if tex is AtlasTexture:
		atlas = (tex as AtlasTexture).atlas
		region = Rect2i((tex as AtlasTexture).region)
	var key: String = "%s|%s" % [atlas.resource_path if atlas.resource_path != "" else str(atlas.get_instance_id()), str(region)]
	if _local_px.has(key):
		return _local_px[key] as PackedVector2Array
	var out: PackedVector2Array = PackedVector2Array()
	var img: Image = _atlas_img(tex)
	if img != null:
		var r: Rect2i = region.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
		for y: int in range(r.position.y, r.end.y):
			for x: int in range(r.position.x, r.end.x):
				if img.get_pixel(x, y).a > 0.5:
					out.append(Vector2(x - region.position.x, y - region.position.y))
	_local_px[key] = out
	return out


func _opaque_at(info: Dictionary, wx: int, wy: int) -> bool:
	var tex: Texture2D = info["tex"] as Texture2D
	var tl: Vector2 = info["tl"] as Vector2
	var size: Vector2i = info["size"] as Vector2i
	var lx: int = wx - int(tl.x)
	var ly: int = wy - int(tl.y)
	if lx < 0 or ly < 0 or lx >= size.x or ly >= size.y:
		return false
	if bool(info["flip"]):
		lx = size.x - 1 - lx
	var rx: int = 0
	var ry: int = 0
	if tex is AtlasTexture:
		rx = int((tex as AtlasTexture).region.position.x)
		ry = int((tex as AtlasTexture).region.position.y)
	var img: Image = _atlas_img(tex)
	if img == null or rx + lx >= img.get_width() or ry + ly >= img.get_height():
		return false
	return img.get_pixel(rx + lx, ry + ly).a > 0.5


func _z_abs(n: Node) -> int:
	var z: int = 0
	var c: Node = n
	while c != null:
		if c is CanvasItem:
			z += (c as CanvasItem).z_index
			if not (c as CanvasItem).z_as_relative:
				break
		c = c.get_parent()
	return z


func _under_actor(n: Node) -> bool:
	var c: Node = n.get_parent()
	while c != null:
		if c is Actor:
			return true
		c = c.get_parent()
	return false


func _has_layer(n: Node) -> bool:
	var c: Node = n.get_parent()
	while c != null:
		if c is CanvasLayer:
			return true
		c = c.get_parent()
	return false


func _covers(ci: CanvasItem) -> bool:
	if not (ci is AnimatedSprite2D or ci is Sprite2D) or not ci.is_visible_in_tree() or _has_layer(ci):
		return false
	if ci.modulate.a * ci.self_modulate.a < 0.9:
		return false
	if ci.material is CanvasItemMaterial and (ci.material as CanvasItemMaterial).blend_mode != CanvasItemMaterial.BLEND_MODE_MIX:
		return false
	return true


func _collect(n: Node, out: Array, counter: Array) -> void:
	counter[0] = int(counter[0]) + 1
	if n is CanvasItem and _covers(n as CanvasItem):
		out.append([n, int(counter[0])])
	for c: Node in n.get_children():
		_collect(c, out, counter)


## [uncovered body pixels, body pixels, "name of the worst coverer"]
func _cover() -> Array:
	var bodies: Array = _body_sprites()
	var all: Array = []
	var counter: Array = [0]
	_collect(get_tree().root, all, counter)
	var order: Dictionary = {}
	for e: Variant in all:
		order[e[0]] = int(e[1])
	var body_infos: Array = []
	var body_z: int = -1000000000
	var body_ord: int = 1 << 30
	var hp: Vector2 = _hero.global_position
	for ci: Variant in bodies:
		var c: CanvasItem = ci as CanvasItem
		if c == null or not c.is_visible_in_tree():
			continue
		var info: Dictionary = _tex_of(c)
		if info.is_empty():
			continue
		info["ci"] = c
		body_infos.append(info)
		body_z = maxi(body_z, _z_abs(c))
		if order.has(c):
			body_ord = mini(body_ord, int(order[c]))
	var occluders: Array = []
	for e: Variant in all:
		var c2: CanvasItem = e[0] as CanvasItem
		if bodies.has(c2) or c2.get_parent() == _hero or _under_actor(c2):
			continue  # his own layers (legs, upper, glow, rim, weapon) and other bodies (a dummy standing on him) are not effects
		if (c2 as Node2D).global_position.distance_to(hp) > 160.0:
			continue
		var z2: int = _z_abs(c2)
		if z2 < body_z or (z2 == body_z and int(e[1]) < body_ord):
			continue
		var info2: Dictionary = _tex_of(c2)
		if not info2.is_empty():
			info2["ci"] = c2
			occluders.append(info2)
	var body_n: int = 0
	var seen: int = 0
	var hits: Dictionary = {}
	var done: Dictionary = {}
	for bi: Dictionary in body_infos:
		var tl: Vector2 = bi["tl"] as Vector2
		var size: Vector2i = bi["size"] as Vector2i
		for lp: Vector2 in _local_pixels(bi["tex"] as Texture2D):
			var lx: int = int(lp.x)
			if bool(bi["flip"]):
				lx = size.x - 1 - lx
			var wx: int = int(tl.x) + lx
			var wy: int = int(tl.y) + int(lp.y)
			var k: int = wx * 65536 + wy
			if done.has(k):
				continue
			done[k] = true
			body_n += 1
			var covered: bool = false
			for oi: Dictionary in occluders:
				if _opaque_at(oi, wx, wy):
					covered = true
					var cn: Node = oi["ci"] as Node
					var tx: Texture2D = oi["tex"] as Texture2D
					var tp: String = ""
					if tx != null:
						tp = (tx as AtlasTexture).atlas.resource_path if tx is AtlasTexture and (tx as AtlasTexture).atlas != null else tx.resource_path
					var nm: String = "%s<%s>[%s]" % [cn.name, cn.get_parent().name if cn.get_parent() != null else "", tp.get_file()]
					hits[nm] = int(hits.get(nm, 0)) + 1
					break
			if not covered:
				seen += 1
	var worst: String = ""
	var worst_n: int = 0
	for nm2: String in hits.keys():
		var tf: String = nm2.substr(nm2.find("[") + 1).trim_suffix("]")
		_cover_max[tf] = maxi(int(_cover_max.get(tf, 0)), int(hits[nm2]))
		if int(hits[nm2]) > worst_n:
			worst_n = int(hits[nm2])
			worst = "%s x%d" % [nm2, worst_n]
	return [seen, body_n, worst]


func _exempt(worst: String) -> bool:
	for e: String in COVER_EXEMPT:
		if worst.contains(e):
			return true
	return false


func _print_cover_max() -> void:
	var rows: Array[String] = []
	var keys: Array = _cover_max.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(_cover_max[a]) > int(_cover_max[b]))
	for k: Variant in keys.slice(0, 8):
		rows.append("%s %d" % [str(k), int(_cover_max[k])])
	print("  R6 COVER most pixels of him one effect covered on one tick: ", " | ".join(rows))


func _tick(what: String) -> void:
	await get_tree().physics_frame
	_ticks += 1
	var px: int = 0
	var names: Array[String] = []
	for ci: Variant in _body_sprites():
		var c: CanvasItem = ci as CanvasItem
		px += _sprite_pixels(c)
		if c is AnimatedSprite2D:
			names.append("%s:%s#%d%s" % [c.name, (c as AnimatedSprite2D).animation, (c as AnimatedSprite2D).frame, "" if c.is_visible_in_tree() else "(hidden)"])
	_min_seen = mini(_min_seen, px)
	var cv: Array = _cover()
	if int(cv[0]) < _min_uncovered:
		_min_uncovered = int(cv[0])
		_worst_cover = "%s t%d state %s move %s covered by %s (%d of %d seen)" % [what, _ticks, String(_hero.state), String(_hero.combat.runner.data.id) if _hero.combat.runner.data != null else "", cv[2], cv[0], cv[1]]
	if (int(cv[0]) < MIN_UNCOVERED or float(cv[0]) < MIN_UNCOVERED_FRAC * float(cv[1])) and not _exempt(str(cv[2])):
		_bad.append("%s t%d: only %d of %d body pixels are not covered by %s (state %s)" % [what, _ticks, cv[0], cv[1], cv[2], String(_hero.state)])
	if px < MIN_PIXELS:
		var st: String = String(_hero.state)
		var mv: String = String(_hero.combat.runner.data.id) if _hero.combat.runner.data != null else ""
		_bad.append("%s t%d: %d px (state %s move %s, %s)" % [what, _ticks, px, st, mv, ", ".join(names)])


## R6_ONLY=<part of a test name> runs just that test (a lane's quick run); empty runs all of them.
func _wanted(test_name: String) -> bool:
	var only: String = OS.get_environment("R6_ONLY")
	return only == "" or test_name.contains(only)


func _wait(n: int, what: String) -> void:
	for i: int in n:
		await _tick(what)


func _press(a: StringName) -> void:
	Input.action_press(a)


func _release_all() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)


## Every move this weapon has, ground and air, standing and running.
func _walk(weapon: StringName) -> void:
	_new_body(weapon)
	await _wait(30, "%s settle" % weapon)
	_press(&"attack_a")
	await _wait(90, "%s held combo standing" % weapon)
	_release_all()
	await _wait(30, "%s rest" % weapon)
	_press(&"move_right")
	await _wait(12, "%s run up" % weapon)
	_press(&"attack_a")
	await _wait(80, "%s held combo running" % weapon)
	_release_all()
	await _wait(30, "%s rest" % weapon)
	_press(&"move_up")
	_press(&"attack_a")
	await _wait(45, "%s up attack" % weapon)
	_release_all()
	await _wait(25, "%s rest" % weapon)
	_press(&"attack_b")
	await _wait(60, "%s special ground" % weapon)
	_release_all()
	await _wait(30, "%s rest" % weapon)
	_press(&"jump")
	await _wait(4, "%s jump" % weapon)
	_release_all()
	await _wait(4, "%s rise" % weapon)
	_press(&"attack_a")
	await _wait(30, "%s air attack rising" % weapon)
	_release_all()
	await _wait(50, "%s land" % weapon)
	_press(&"jump")
	await _wait(4, "%s jump 2" % weapon)
	_release_all()
	await _wait(18, "%s to the apex" % weapon)
	_press(&"move_right")
	_press(&"attack_a")
	await _wait(30, "%s air attack falling, moving" % weapon)
	_release_all()
	await _wait(50, "%s land 2" % weapon)
	_press(&"jump")
	await _wait(4, "%s jump 3" % weapon)
	_release_all()
	await _wait(6, "%s rise 3" % weapon)
	_press(&"move_up")
	_press(&"attack_a")
	await _wait(30, "%s air up attack" % weapon)
	_release_all()
	await _wait(50, "%s land 3" % weapon)
	_press(&"jump")
	await _wait(4, "%s jump 4" % weapon)
	_release_all()
	await _wait(8, "%s rise 4" % weapon)
	_press(&"move_down")
	_press(&"attack_a")
	await _wait(40, "%s air down attack" % weapon)
	_release_all()
	await _wait(60, "%s land 4" % weapon)
	_press(&"jump")
	await _wait(4, "%s jump 5" % weapon)
	_release_all()
	await _wait(6, "%s rise 5" % weapon)
	_press(&"attack_b")
	await _wait(50, "%s special air" % weapon)
	_release_all()
	await _wait(60, "%s land 5" % weapon)
	_press(&"dash")
	await _wait(3, "%s dash" % weapon)
	_release_all()
	_press(&"attack_a")
	await _wait(40, "%s dash then attack" % weapon)
	_release_all()
	await _wait(30, "%s rest" % weapon)
	_press(&"parry")
	await _wait(25, "%s parry" % weapon)
	_release_all()
	await _wait(30, "%s after parry" % weapon)
	_press(&"attack_a")
	await _wait(4, "%s tap 1" % weapon)
	_release_all()
	await _wait(6, "%s gap" % weapon)
	_press(&"attack_a")
	await _wait(4, "%s tap 2 (attacking again)" % weapon)
	_release_all()
	await _wait(40, "%s after taps" % weapon)
	print("R6 VANISH: %s %d ticks, fewest body pixels on a tick %d, fewest uncovered %d (%s), %d vanish ticks" % [weapon, _ticks, _min_seen, _min_uncovered, _worst_cover, _bad.size()])
	_print_cover_max()
	for b: String in _bad.slice(0, 12):
		print("  R6 VANISH ", b)


func _assert_visible(weapon: StringName) -> void:
	assert_int(_bad.size()).override_failure_message("%s: %d ticks with the hero under %d visible pixels, first: %s" % [weapon, _bad.size(), MIN_PIXELS, str(_bad.slice(0, 4))]).is_equal(0)


func test_ferrum_hero_never_vanishes() -> void:
	if not _wanted("test_ferrum_hero_never_vanishes"):
		return
	await _walk(&"ferrum")
	_assert_visible(&"ferrum")


func test_arcanum_hero_never_vanishes() -> void:
	if not _wanted("test_arcanum_hero_never_vanishes"):
		return
	await _walk(&"arcanum")
	_assert_visible(&"arcanum")


func test_umbra_hero_never_vanishes() -> void:
	if not _wanted("test_umbra_hero_never_vanishes"):
		return
	await _walk(&"umbra")
	_assert_visible(&"umbra")


func test_sagitta_hero_never_vanishes() -> void:
	if not _wanted("test_sagitta_hero_never_vanishes"):
		return
	await _walk(&"sagitta")
	_assert_visible(&"sagitta")


## The combat lab: real hits on the straw dummy (hit-stop, finishers, statuses), with the mouse in front, behind, above and below him.
const LAB: String = "res://rooms/combat/combat_lab.tscn"
const AIMS: Array[Vector2] = [Vector2(120.0, 0.0), Vector2(-120.0, 0.0), Vector2(30.0, -110.0), Vector2(60.0, 80.0)]
var _lab: Node = null


func _lab_walk(weapon: StringName) -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(60.0, 320.0)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", weapon)
	var dummy: StrawDummy = _lab.get("straw_a") as StrawDummy
	dummy.position.x = 60.0 + 50.0
	await _wait(10, "%s lab settle" % weapon)
	var h0: int = dummy.hit_count
	for aim: Vector2 in AIMS:
		_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + aim
		_press(&"attack_a")
		await _wait(80, "%s lab combo aim %s" % [weapon, str(aim)])
		_release_all()
		await _wait(12, "%s lab rest" % weapon)
		for k: int in 3:
			_press(&"attack_a")
			await _wait(3, "%s lab tap %d aim %s" % [weapon, k, str(aim)])
			_release_all()
			await _wait(7, "%s lab tap gap" % weapon)
		await _wait(20, "%s lab rest 2" % weapon)
		_press(&"attack_b")
		await _wait(50, "%s lab special aim %s" % [weapon, str(aim)])
		_release_all()
		await _wait(25, "%s lab rest 3" % weapon)
		_press(&"jump")
		await _wait(4, "%s lab jump" % weapon)
		_release_all()
		_press(&"attack_a")
		await _wait(40, "%s lab air aim %s" % [weapon, str(aim)])
		_release_all()
		await _wait(40, "%s lab land" % weapon)
	print("R6 VANISH LAB: %s %d ticks, %d dummy hits, fewest body pixels %d, fewest uncovered %d (%s), %d vanish ticks" % [weapon, _ticks, dummy.hit_count - h0, _min_seen, _min_uncovered, _worst_cover, _bad.size()])
	_print_cover_max()
	for b: String in _bad.slice(0, 12):
		print("  R6 VANISH LAB ", b)
	_hero.input.mouse_override = null
	_lab.queue_free()
	_lab = null
	_hero = null


func test_lab_ferrum_hero_never_vanishes() -> void:
	if not _wanted("test_lab_ferrum_hero_never_vanishes"):
		return
	await _lab_walk(&"ferrum")
	_assert_visible(&"ferrum lab")


func test_lab_arcanum_hero_never_vanishes() -> void:
	if not _wanted("test_lab_arcanum_hero_never_vanishes"):
		return
	await _lab_walk(&"arcanum")
	_assert_visible(&"arcanum lab")


func test_lab_umbra_hero_never_vanishes() -> void:
	if not _wanted("test_lab_umbra_hero_never_vanishes"):
		return
	await _lab_walk(&"umbra")
	_assert_visible(&"umbra lab")


func test_lab_sagitta_hero_never_vanishes() -> void:
	if not _wanted("test_lab_sagitta_hero_never_vanishes"):
		return
	await _lab_walk(&"sagitta")
	_assert_visible(&"sagitta lab")


## GG's own playtest settings while he played Run 05 (playtest.cfg, 8 Nov): Momentum preset, awakened, Arcanum in slot A.
func test_gg_settings_arcanum_hero_never_vanishes() -> void:
	if not _wanted("test_gg_settings_arcanum_hero_never_vanishes"):
		return
	_preset = "momentum"
	_awake = true
	await _walk(&"arcanum")
	_assert_visible(&"arcanum, GG's settings")


func test_gg_settings_ferrum_hero_never_vanishes() -> void:
	if not _wanted("test_gg_settings_ferrum_hero_never_vanishes"):
		return
	_preset = "momentum"
	_awake = true
	await _walk(&"ferrum")
	_assert_visible(&"ferrum, GG's settings")


## Run 06 A: the lit rooms GG plays in (rain room, bright room): the hero wears the room's character light (Hero.set_light_material) and the room adds
## weather, ripples, lanterns and light effects. Same walk as the lab, no dummy; the mouse in front, behind, above and below him.
const RAIN: String = "res://rooms/light/rain_room.tscn"
const BRIGHT: String = "res://rooms/light/bright_room.tscn"


func _room_walk(scene: String, weapon: StringName) -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_lab = (load(scene) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	_hero.combat.set_slot(&"a", weapon)
	_hero.awakened = true
	await _wait(40, "%s room settle" % weapon)
	var lit_ok: bool = _hero.is_in_group(&"lit_actor")
	for aim: Vector2 in AIMS:
		_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + aim
		_press(&"attack_a")
		await _wait(80, "%s room combo aim %s" % [weapon, str(aim)])
		_release_all()
		await _wait(12, "%s room rest" % weapon)
		_press(&"move_right")
		await _wait(10, "%s room run" % weapon)
		_press(&"attack_a")
		await _wait(60, "%s room running combo aim %s" % [weapon, str(aim)])
		_release_all()
		await _wait(12, "%s room rest 2" % weapon)
		_press(&"attack_b")
		await _wait(50, "%s room special aim %s" % [weapon, str(aim)])
		_release_all()
		await _wait(25, "%s room rest 3" % weapon)
		_press(&"jump")
		await _wait(4, "%s room jump" % weapon)
		_release_all()
		_press(&"attack_a")
		await _wait(40, "%s room air aim %s" % [weapon, str(aim)])
		_release_all()
		await _wait(40, "%s room land" % weapon)
		_press(&"move_left")
		await _wait(8, "%s room back" % weapon)
		_release_all()
	print("R6 VANISH ROOM: %s %s %d ticks, lit_actor %s, fewest body pixels %d, fewest uncovered %d (%s), %d vanish ticks" % [scene.get_file(), weapon, _ticks, str(lit_ok), _min_seen, _min_uncovered, _worst_cover, _bad.size()])
	_print_cover_max()
	for b: String in _bad.slice(0, 12):
		print("  R6 VANISH ROOM ", b)
	_hero.input.mouse_override = null
	_lab.queue_free()
	_lab = null
	_hero = null


func test_rain_room_arcanum_hero_never_vanishes() -> void:
	if not _wanted("test_rain_room_arcanum_hero_never_vanishes"):
		return
	await _room_walk(RAIN, &"arcanum")
	_assert_visible(&"arcanum rain room")


func test_rain_room_ferrum_hero_never_vanishes() -> void:
	if not _wanted("test_rain_room_ferrum_hero_never_vanishes"):
		return
	await _room_walk(RAIN, &"ferrum")
	_assert_visible(&"ferrum rain room")


func test_bright_room_ferrum_hero_never_vanishes() -> void:
	if not _wanted("test_bright_room_ferrum_hero_never_vanishes"):
		return
	await _room_walk(BRIGHT, &"ferrum")
	_assert_visible(&"ferrum bright room")
