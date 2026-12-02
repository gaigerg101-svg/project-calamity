class_name RimefangHazards
extends RefCounted
## Run 37 lane E: what Rimefang leaves in the shaft. Whole pixels, drawn in code from the palette, each with a mark first (rules S4, D6):
##   Icicle     a column of ice hanging from the hall's roof; crimson from tick `mark_from` (a crack at the roof and a crimson edge), it shivers for its last 8 ticks, then falls
##              with gravity and shatters on the floor or a plank. Hurts once.
##   FirePatch  Ichor fire on the floor where a pounce landed: crimson and amber tongues, brief (data "fire_f"), a light on the floor; it burns whoever stands in it every `hit_every` ticks.

const GROUP: StringName = &"rimefang_hazard"
const INK: Color = Color("1a1526")
const ICE_HI: Color = Color("d8ecf4")
const ICE_MID: Color = Color("9cc4de")
const ICE_LO: Color = Color("6a94b8")
const ICE_DEEP: Color = Color("3a5a80")
const RED_DARK: Color = Color("6a1224")
const RED_MID: Color = Color("b0203a")
const RED_LINE: Color = Color("e0314a")
const RED_HOT: Color = Color("ff5a5a")
const AMBER_MID: Color = Color("e08a14")
const AMBER_HOT: Color = Color("ffb430")
const GLOW_SCRIPT: Script = preload("res://game/bosses/forest/glow_source.gd")


class Icicle extends Node2D:
	var kind: String = "icicle"
	var x: float = 0.0
	var y0: float = 568.0  ## where it hangs from (the roof's underside)
	var mark_from: int = 8
	var fall_at: int = 40
	var grav: float = 0.42
	var w: float = 14.0
	var h: float = 34.0
	var damage: int = 1
	var knock: Vector2 = Vector2(60.0, -160.0)
	var owner_node: Node = null
	var floor_y: float = 860.0
	var plats: Array[Rect2] = []
	var age: int = 0
	var falling: bool = false
	var shattered: bool = false
	var hits: int = 0
	var _y: float = 0.0
	var _vy: float = 0.0
	var _marked: Array[Hurtbox] = []
	var _bits: Array[Dictionary] = []
	var _light: Node2D = null

	func _ready() -> void:
		add_to_group(RimefangHazards.GROUP)
		add_to_group(&"forest_hazard")  # ForestHazards.clear() (a restart, a kill) takes it too
		z_index = 5
		top_level = true
		global_position = Vector2.ZERO
		_y = y0
		_light = Node2D.new()
		_light.set_script(RimefangHazards.GLOW_SCRIPT)
		add_child(_light)
		_light.set(&"light_color", Color(0.6, 0.8, 1.0))
		_light.set(&"light_energy", 0.0)

	func _physics_process(_delta: float) -> void:
		age += 1
		if shattered:
			_step_bits()
			if _bits.is_empty():
				queue_free()
			queue_redraw()
			return
		if age >= fall_at:
			falling = true
		if falling:
			_vy += grav
			var ny: float = _y + _vy
			# it breaks on a plank it comes down on, or the floor
			var tip_old: float = _y + h
			var tip_new: float = ny + h
			for p: Rect2 in plats:
				if x + w * 0.5 > p.position.x and x - w * 0.5 < p.end.x and tip_old <= p.position.y and tip_new >= p.position.y:
					_y = p.position.y - h
					_shatter(p.position.y)
					return
			if tip_new >= floor_y:
				_y = floor_y - h
				_shatter(floor_y)
				return
			_y = ny
			var rect: Rect2 = Rect2(x - w * 0.5 + 2.0, _y + 6.0, w - 4.0, h - 6.0)
			if ForestHazards.hit_hero(get_tree(), rect, owner_node if is_instance_valid(owner_node) else null, damage, Vector2(x, _y), knock, _marked, false, null):
				hits += 1
			_light.global_position = Vector2(x, _y + h * 0.5)
			_light.set(&"light_energy", 0.3)
		queue_redraw()

	func _shatter(at_y: float) -> void:
		shattered = true
		_light.set(&"light_energy", 0.0)
		Events.camera_shake.emit(2, 6)
		for i: int in 12:
			_bits.append({"p": Vector2(x + float(randi_range(-6, 6)), at_y - 2.0), "v": Vector2(randf_range(-1.8, 1.8), randf_range(-2.4, -0.6)), "life": 22 + randi_range(0, 8), "c": [RimefangHazards.ICE_HI, RimefangHazards.ICE_MID, RimefangHazards.ICE_LO][i % 3]})

	func _step_bits() -> void:
		var keep: Array[Dictionary] = []
		for b: Dictionary in _bits:
			b["life"] = int(b["life"]) - 1
			if int(b["life"]) <= 0:
				continue
			var v: Vector2 = b["v"] as Vector2
			v.y += 0.12
			b["v"] = v
			b["p"] = (b["p"] as Vector2) + v
			keep.append(b)
		_bits = keep

	func _draw() -> void:
		if shattered:
			for b: Dictionary in _bits:
				var p: Vector2 = b["p"] as Vector2
				draw_rect(Rect2(int(p.x), int(p.y), 2, 2), b["c"] as Color)
			return
		var marked: bool = age >= mark_from
		var shiver: int = 0
		if not falling and age >= fall_at - 8:
			shiver = (age % 2) * 2 - 1
		var ix: int = int(x) + shiver
		var iy: int = int(_y)
		var rows: int = int(h) if (falling or age >= 12) else maxi(4, int(h * float(age) / 12.0))
		for r: int in rows:
			var hw: int = maxi(0, int(round((w * 0.5) * (1.0 - float(r) / float(rows)))))
			var c: Color = RimefangHazards.ICE_MID
			draw_rect(Rect2(ix - hw, iy + r, hw * 2 + 1, 1), c)
			if hw > 0:
				draw_rect(Rect2(ix - hw, iy + r, 1, 1), RimefangHazards.ICE_HI)
				draw_rect(Rect2(ix + hw, iy + r, 1, 1), RimefangHazards.ICE_LO)
			if r > 4 and hw > 1:
				draw_rect(Rect2(ix - hw + 1, iy + r, 1, 1), RimefangHazards.ICE_HI)
			if marked and not falling:
				var edge: Color = RimefangHazards.RED_HOT if age >= fall_at - 12 else RimefangHazards.RED_LINE
				draw_rect(Rect2(ix - hw - 1, iy + r, 1, 1), edge)
				draw_rect(Rect2(ix + hw + 1, iy + r, 1, 1), edge)
		if marked and not falling:
			# the crack at the roof above it
			draw_rect(Rect2(ix - 6, iy - 3, 13, 1), RimefangHazards.RED_LINE)
			draw_rect(Rect2(ix - 3, iy - 5, 7, 1), RimefangHazards.RED_MID)
			draw_rect(Rect2(ix, iy - 2, 1, 3), RimefangHazards.RED_HOT)
		if falling:
			# a streak above a falling one
			draw_rect(Rect2(ix, iy - 6, 1, 6), RimefangHazards.ICE_HI)
			draw_rect(Rect2(ix - 1, iy - 3, 3, 3), RimefangHazards.ICE_MID)
		draw_rect(Rect2(ix, iy + rows, 1, 1), RimefangHazards.ICE_HI)


## Run 45 B: a pixelfx strip baked to game pixels (tools/r45b/fx_to_strip.py): the texture and its sidecar (cell, frames, pivot), cached.
static var _fx_cache: Dictionary = {}


static func fx_strip(name: String) -> Dictionary:
	if _fx_cache.has(name):
		return _fx_cache[name]
	var res: Dictionary = {}
	var base: String = name if name.begins_with("res://") else "res://assets/bosses/rimefang_r45/fx/" + name  # Run 46 F: a full path (lane A's assets/fx/r46a/lance_a) or a Run 45 fx name
	var png: String = base + ".png"
	if name != "" and ResourceLoader.exists(png) and FileAccess.file_exists(base + ".json"):
		var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
		if meta is Dictionary:
			var m: Dictionary = meta as Dictionary
			res = {"tex": load(png) as Texture2D, "cell": Vector2i(int((m["cell"] as Array)[0]), int((m["cell"] as Array)[1])), "frames": int(m["frames"]), "pivot": Vector2i(int((m["pivot"] as Array)[0]), int((m["pivot"] as Array)[1]))}
			if m.has("angles"):
				res["angles"] = m["angles"]
	_fx_cache[name] = res
	return res


## One sprite for an effect strip: top-level (world coordinates), whole pixels, no scale or rotation.
static func fx_sprite(info: Dictionary, z: int) -> Sprite2D:
	var sp: Sprite2D = Sprite2D.new()
	sp.texture = info["tex"] as Texture2D
	sp.centered = false
	sp.region_enabled = true
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.top_level = true
	sp.z_index = z
	sp.region_rect = Rect2(0.0, 0.0, float((info["cell"] as Vector2i).x), float((info["cell"] as Vector2i).y))
	return sp


## Run 45 B: the GROUND WAVE, a low crest of ice that runs along the floor from her slam. `x` is its leading edge, `w` px of crest trail behind it (a jagged profile that tapers), `h` px tall at the front:
## a jump clears it (34 px), a platform is out of its way. Crimson at the base and on the leading column (the danger colour), ice above, a light at its foot. Hurts once.
class Wave extends Node2D:
	var kind: String = "wave"
	var x: float = 0.0
	var dir: float = 1.0
	var speed: float = 4.4
	var life_px: float = 520.0
	var h: float = 34.0
	var w: float = 30.0
	var floor_y: float = 860.0
	var damage: int = 1
	var knock: Vector2 = Vector2(200.0, -170.0)
	var owner_node: Node = null
	var bounds: Rect2 = Rect2(0, 0, 960, 900)
	var age: int = 0
	var travelled: float = 0.0
	var hits: int = 0
	var look: String = ""  ## a baked pixelfx strip (assets/bosses/rimefang_r45/fx/<look>.png): the crest is that sprite; "" = the code-drawn crest of Run 44's hazards
	var _spr: Sprite2D = null
	var _fx: Dictionary = {}
	var _marked: Array[Hurtbox] = []
	var _light: Node2D = null
	var _prof: Array[int] = []

	func _ready() -> void:
		add_to_group(RimefangHazards.GROUP)
		add_to_group(&"forest_hazard")
		z_index = 5
		top_level = true
		global_position = Vector2.ZERO
		_fx = RimefangHazards.fx_strip(look)
		if not _fx.is_empty():
			_spr = RimefangHazards.fx_sprite(_fx, 6)
			add_child(_spr)
		_light = Node2D.new()
		_light.set_script(RimefangHazards.GLOW_SCRIPT)
		add_child(_light)
		_light.set(&"light_color", Color(1.0, 0.3, 0.35))
		_light.set(&"light_energy", 0.5)
		_light.set(&"light_radius_px", 54)
		for i: int in int(w):
			_prof.append(randi_range(-2, 2))

	func _physics_process(_delta: float) -> void:
		age += 1
		x += dir * speed
		travelled += speed
		_light.global_position = Vector2(x - dir * w * 0.4, floor_y - 10.0)
		var rect: Rect2 = Rect2(minf(x, x - dir * w) + 3.0, floor_y - h + 6.0, w - 6.0, h - 6.0)
		if ForestHazards.hit_hero(get_tree(), rect, owner_node if is_instance_valid(owner_node) else null, damage, Vector2(x, floor_y), Vector2(knock.x * dir, knock.y), _marked, false, null):
			hits += 1
		if age % 4 == 0:
			for i: int in _prof.size():
				_prof[i] = clampi(_prof[i] + randi_range(-1, 1), -3, 3)
		if travelled >= life_px or not bounds.grow(12.0).has_point(Vector2(x, floor_y - 4.0)):
			queue_free()
			return
		if _spr != null:
			var cell: Vector2i = _fx["cell"] as Vector2i
			var pv: Vector2i = _fx["pivot"] as Vector2i
			_spr.region_rect = Rect2(float(((age / 2) % int(_fx["frames"])) * cell.x), 0.0, float(cell.x), float(cell.y))
			_spr.flip_h = dir < 0.0
			_spr.global_position = Vector2(roundf(x) - float(pv.x if dir >= 0.0 else cell.x - 1 - pv.x), roundf(floor_y) - 1.0 - float(pv.y))
			if travelled > life_px - 40.0 and (age / 2) % 2 == 0:
				_spr.visible = false  # the last 40 px: it flickers out (a dither in time)
			else:
				_spr.visible = true
		queue_redraw()

	func _draw() -> void:
		if _spr != null:
			return
		var fade: float = clampf((life_px - travelled) / 40.0, 0.0, 1.0)
		for c: int in int(w):
			var d: float = float(c) / w
			var hh: int = roundi((h * pow(1.0 - d, 0.8) + float(_prof[c])) * (0.55 + 0.45 * fade))
			if c % 6 == 2:
				hh += 5
			if hh < 2:
				continue
			var cx: int = int(x - dir * float(c))
			var top: int = int(floor_y) - hh
			draw_rect(Rect2(cx, top, 1, hh), RimefangHazards.ICE_MID)
			draw_rect(Rect2(cx, top, 1, 2), RimefangHazards.ICE_HI)
			draw_rect(Rect2(cx, top + hh / 2, 1, hh / 2 - 3), RimefangHazards.ICE_LO)
			draw_rect(Rect2(cx, int(floor_y) - 3, 1, 3), RimefangHazards.RED_LINE if c > 2 else RimefangHazards.RED_HOT)
			if c < 2:
				draw_rect(Rect2(cx, top, 1, hh), RimefangHazards.RED_HOT if c == 0 else RimefangHazards.RED_LINE)

## Run 45 B: an ICE LANCE (a thin, fast, 26 px spear of ice with a crimson-hot tip, never a round bullet). For `warn_f` ticks it only shows its path (ONE solid crimson line, from tick 6 hotter at
## the end) and a charging flash at the mouth; then it flies straight, shedding ice dust (4 animated drawings: the dust bits), hurts once and shatters on the first wall or floor.
class Lance extends Node2D:
	var kind: String = "lance"
	var style: int = 0  ## 0 = ice (Rimefang), 1 = root (the Rot Serpent: wood-brown, the same crimson-hot tip and path)
	var vel: Vector2 = Vector2(7.0, 0.0)
	var warn_f: int = 20
	var life_f: int = 140
	var damage: int = 1
	var knock: Vector2 = Vector2(180.0, -120.0)
	var owner_node: Node = null
	var bounds: Rect2 = Rect2(0, 0, 960, 900)
	var floor_y: float = 860.0
	var look: String = ""  ## a baked pixelfx strip (fx/<look>.png: 11 angles x 8 frames, the point on the cell's middle): the lance in flight is that sprite; "" = the code-drawn lance
	var _spr: Sprite2D = null
	var _fx: Dictionary = {}
	var age: int = 0
	var hits: int = 0
	var line_to: Vector2 = Vector2.ZERO
	var _pos: Vector2 = Vector2.ZERO
	var r63_tex: Texture2D = null  ## R63B: an ice shard's sprite (kind "shard"; null = the code-drawn shape)
	var _marked: Array[Hurtbox] = []
	var _bits: Array[Dictionary] = []
	var _light: Node2D = null

	func _ready() -> void:
		add_to_group(RimefangHazards.GROUP)
		add_to_group(&"forest_hazard")
		z_index = 6
		top_level = true
		global_position = Vector2.ZERO
		_light = Node2D.new()
		_light.set_script(RimefangHazards.GLOW_SCRIPT)
		add_child(_light)
		_light.set(&"light_color", Color(1.0, 0.35, 0.45))
		_light.set(&"light_energy", 0.45)
		_light.set(&"light_radius_px", 34)
		_fx = RimefangHazards.fx_strip(look)
		if not _fx.is_empty():
			_spr = RimefangHazards.fx_sprite(_fx, 7)
			_spr.visible = false
			add_child(_spr)

	func _physics_process(_delta: float) -> void:
		age += 1
		_light.global_position = _pos.round()
		if age > warn_f:
			_pos += vel
			if age % 2 == 0 and _spr == null:
				_bits.append({"p": _pos - vel.normalized() * 14.0 + Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0)), "life": 10 + randi_range(0, 6), "c": _ramp()[randi_range(0, 2)]})
			if ForestHazards.hit_hero(get_tree(), Rect2(_pos - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), owner_node if is_instance_valid(owner_node) else null, damage, _pos, Vector2(signf(vel.x) * knock.x, knock.y), _marked, false, null):
				hits += 1
				# R63B begin: readers count the shards that land (the lead: 15-30 % of throws on the bot)
				if kind == "shard":
					R63BRime.shard_hits += 1
				# R63B end
				_shatter()
				return
			if age >= life_f or not bounds.grow(8.0).has_point(_pos) or _pos.y >= floor_y:
				_shatter()
				return
		if _spr != null:
			_spr.visible = age > warn_f
			if _spr.visible:
				var cell: Vector2i = _fx["cell"] as Vector2i
				var ang: float = rad_to_deg(atan2(vel.y, absf(vel.x)))
				var bin: int = clampi(roundi((ang + 75.0) / 15.0), 0, 10)
				var row: int = ((age - warn_f) / 2) % int(_fx["frames"])
				_spr.region_rect = Rect2(float(bin * cell.x), float(row * cell.y), float(cell.x), float(cell.y))
				_spr.flip_h = vel.x < 0.0
				_spr.global_position = Vector2(roundf(_pos.x) - float(cell.x / 2 if vel.x >= 0.0 else cell.x - 1 - cell.x / 2), roundf(_pos.y) - float(cell.y / 2))
		var keep: Array[Dictionary] = []
		for b: Dictionary in _bits:
			b["life"] = int(b["life"]) - 1
			if int(b["life"]) > 0:
				keep.append(b)
		_bits = keep
		queue_redraw()

	func _shatter() -> void:
		FxSpawner.spawn_in(get_tree(), &"hit_spark", _pos.round(), 1, 0.0)
		queue_free()


	## The body's three tones, light to dark: ice (dusk blue, never white) or root (wood).
	func _ramp() -> Array[Color]:
		if style == 1:
			return [Color("9c6a42"), Color("6b4230"), Color("3b221f")]
		return [RimefangHazards.ICE_HI, RimefangHazards.ICE_MID, RimefangHazards.ICE_LO]

	func _draw() -> void:
		if age <= warn_f:
			if line_to != Vector2.ZERO and age >= 6:
				var e: Vector2 = line_to - _pos
				var n: int = int(e.length())
				var d: Vector2 = e.normalized()
				for i: int in range(12, n, 1):
					var q: Vector2 = (_pos + d * float(i)).round()
					draw_rect(Rect2(q, Vector2.ONE), RimefangHazards.RED_HOT if age >= warn_f - 5 else RimefangHazards.RED_MID)
			var k: float = float(age) / float(maxi(1, warn_f))
			var r: int = roundi(lerpf(6.0, 2.0, k))
			var c: Color = RimefangHazards.RED_HOT if age >= warn_f - 5 else RimefangHazards.RED_MID
			var p0: Vector2 = _pos.round()
			draw_rect(Rect2(p0 + Vector2(-r - 1, -r - 1), Vector2(2 * r + 3, 2 * r + 3)), RimefangHazards.INK, false, 1.0)
			draw_rect(Rect2(p0 + Vector2(-r, -r), Vector2(2 * r + 1, 2 * r + 1)), c, false, 1.0)
			draw_rect(Rect2(p0 + Vector2(-1, -1), Vector2(3, 3)), RimefangHazards.ICE_HI)
			return
		if _spr != null:
			return  # in flight the lance is the pixelfx sprite; the warning above stays code
		# R63B begin: Run 63 B2's ice shard drawn with lane A's sprite for its flight angle (art/bosses/r63/ice_shard_<deg>.png, 20 x 20, pivot centre)
		if kind == "shard" and r63_tex != null:
			var o: Vector2 = (_pos - Vector2(10.0, 10.0)).round()
			for e: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				draw_texture(r63_tex, o + e, Color(1.0, 0.16, 0.36))  # the crimson danger edge (the lead: ICE with a crimson edge at 1x)
			draw_texture(r63_tex, o)
			return
		# R63B end
		var dir: Vector2 = vel.normalized()
		# R63B begin: Run 63 B2's ice shard (kind "shard", R63BRime): the same drawing 12 px long (a lance is 26); OFF never makes a shard
		var ln: int = 12 if kind == "shard" else 26
		# R63B end
		for i: int in range(-ln, 1, 1):
			var q2: Vector2 = (_pos + dir * float(i)).round()
			var th: int = 2 if i > -20 else 1
			draw_rect(Rect2(q2 + Vector2(-1, -1), Vector2(th + 2, th + 2)), RimefangHazards.INK)  # a dark edge round the whole lance
		var rp: Array[Color] = _ramp()
		for i2: int in range(-ln, 1, 1):
			var q3: Vector2 = (_pos + dir * float(i2)).round()
			var col2: Color = rp[2]
			if i2 > -4:
				col2 = RimefangHazards.RED_HOT
			elif i2 > -9:
				col2 = RimefangHazards.RED_LINE
			elif i2 > -17:
				col2 = rp[0]
			elif i2 > -22:
				col2 = rp[1]
			draw_rect(Rect2(q3, Vector2(2, 2) if i2 > -20 else Vector2.ONE), col2)
		for b: Dictionary in _bits:
			var bp: Vector2 = (b["p"] as Vector2).round()
			draw_rect(Rect2(bp, Vector2.ONE if int(b["life"]) < 5 else Vector2(2, 1)), b["c"] as Color)

class FirePatch extends Node2D:
	var kind: String = "fire"
	var x0: float = 0.0
	var w: float = 90.0
	var floor_y: float = 860.0
	var life: int = 90
	var hit_every: int = 45
	var damage: int = 1
	var owner_node: Node = null
	var age: int = 0
	var hits: int = 0
	var _marked: Array[Hurtbox] = []
	var _light: Node2D = null
	var _heights: Array[int] = []

	func _ready() -> void:
		add_to_group(RimefangHazards.GROUP)
		add_to_group(&"forest_hazard")
		z_index = 5
		top_level = true
		global_position = Vector2.ZERO
		_light = Node2D.new()
		_light.set_script(RimefangHazards.GLOW_SCRIPT)
		add_child(_light)
		_light.global_position = Vector2(x0 + w * 0.5, floor_y - 10.0)
		_light.set(&"light_color", Color(1.0, 0.35, 0.2))
		_light.set(&"light_energy", 0.7)
		for i: int in int(w):
			_heights.append(4 + randi_range(0, 8))

	func _physics_process(_delta: float) -> void:
		age += 1
		if age % hit_every == 1:
			_marked.clear()
		var fade: float = clampf(float(life - age) / 20.0, 0.0, 1.0)
		_light.set(&"light_energy", 0.7 * fade)
		if age <= life - 8:
			var rect: Rect2 = Rect2(x0 + 6.0, floor_y - 14.0, w - 12.0, 14.0)
			if ForestHazards.hit_hero(get_tree(), rect, owner_node if is_instance_valid(owner_node) else null, damage, Vector2(x0 + w * 0.5, floor_y), Vector2(0.0, -140.0), _marked, false, null):
				hits += 1
		if age % 3 == 0:
			for i: int in _heights.size():
				_heights[i] = clampi(_heights[i] + randi_range(-3, 3), 3, 14)
		if age >= life:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var fade: float = clampf(float(life - age) / 20.0, 0.0, 1.0)
		for i: int in _heights.size():
			var h: int = maxi(1, int(round(float(_heights[i]) * (0.4 + 0.6 * fade))))
			var edge: float = float(mini(i, _heights.size() - 1 - i)) / 10.0
			h = int(round(float(h) * clampf(0.35 + edge, 0.0, 1.0)))
			if h <= 0:
				continue
			var x: int = int(x0) + i
			draw_rect(Rect2(x, int(floor_y) - h, 1, h), RimefangHazards.RED_MID)
			if h > 3:
				draw_rect(Rect2(x, int(floor_y) - h + 1, 1, h - 3), RimefangHazards.RED_LINE if (i + age / 3) % 3 else RimefangHazards.AMBER_MID)
			if h > 6 and (i + age) % 4 < 2:
				draw_rect(Rect2(x, int(floor_y) - h, 1, 2), RimefangHazards.AMBER_HOT)
