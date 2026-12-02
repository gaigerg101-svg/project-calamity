class_name ForestHazards
extends RefCounted
## Run 28 lane B: what the Sapheart (the Ichor Forest's boss) throws. Every piece is a Node2D in group `forest_hazard` under the arena (the
## boss's parent), on whole pixels, no scale, no rotation; each ticks on its own _physics_process and honours its owner's time (hit-stop is per
## entity: a hazard never freezes). The boss decides WHEN one is made (game/bosses/forest/sapheart.gd, data/bosses/sapheart.json).
##   Spore     a thorned spore (drawn in code, 7 x 7, never round): flies, turns toward him at most `turn_deg_s` for `home_f` ticks, then straight
##   Spike     a root bursting from the floor: a crack mark from its spawn, crimson from `hot_f`, up at `rise_at`, hurts `active_f` ticks, lies, sinks
##   Lance     a horizontal sap beam across the arena at a band of height: crimson marks on both walls from `colour_f`, the beam on `fire_at`
##   Pod       the thorn pod (the parry lesson): an arc to his feet, its thorns glint GOLD from `gold_from`, it bursts on `burst_at`; a perfect
##             parry (the hero calls on_parried) sends it back into the heart: the heart falls open (the boss's window)
##   Seedling  a 16 x 24 crawler with 1 HP: walks to him, a 30-tick crimson-eye tell, a short lunge
## Colours: danger is the Desire shot ramp (crimson-magenta, HDR core); gold only on the pod's parry glint (fairness F9).

const GROUP: StringName = &"forest_hazard"
const RED_HOT: Color = Color("ff4f88")  ## take 9: plain (the HDR bloomed into halos round small marks); still the brightest crimson on screen
const RED_MID: Color = Color("c02a5a")
const RED_LO: Color = Color("5a1e2e")
const INK: Color = Color("12081a")
const BARK: Color = Color("3b221f")
const BARK_LIT: Color = Color("5a3a2e")
const CRACK: Color = Color("0b0912")
const GOLD_GLOW: Color = Color(1.9, 1.45, 0.55, 1.0)
const TEX_DIR: String = "res://assets/bosses/forest/"
const GLOW_SCRIPT: Script = preload("res://game/bosses/forest/glow_source.gd")
const PINK: Color = Color("e0507a")
## The spore's two drawn frames (13 x 13; the critic: "5-8 px seeds with a 2-3 px crimson HDR core"): K ink (a full outline and the thorns),
## L deep crimson, M crimson-magenta, W a bright HDR ring, C a 3 x 3 hot core (HDR)
const SPORE_A: PackedStringArray = ["......K......", "......K......", "...K.KKK.K...", "....KLLLK....", "...KLMWMLK...", "..KLWCCCWLK..",
	"KKKMWCCCWMKKK", "..KLWCCCWLK..", "...KLMWMLK...", "....KLLLK....", "...K.KKK.K...", "......K......", "......K......"]
const SPORE_B: PackedStringArray = ["..K.......K..", "...K..K..K...", ".....KKK.....", "....KLLLK....", "...KLMWMLK...", "..KLWCCCWLK..",
	".KKMWCCCWMKK.", "..KLWCCCWLK..", "...KLMWMLK...", "....KLLLK....", ".....KKK.....", "...K..K..K...", "..K.......K.."]
## The pod's husk, 13 x 18 (take 11: "a clear 10+ px seed pod"): K ink, B bark, H lit bark, T a thorn, S the seam that splits
const POD_ROWS: PackedStringArray = ["......K......", ".....KSK.....", "....KHSBK....", "...KHHSBBK...", "..KHHBSBBBK..", ".TKHBBSBBBKT.",
	".KHHBBSBBBBK.", "KHHBBBSBBBBBK", "KHHBBBSBBBBBK", "KHHBBBSBBBBBK", "TKHBBBSBBBBKT", ".KHBBBSBBBBK.", ".KHBBBSBBBBK.", "..KHBBSBBBK..",
	"..KHBBSBBBK..", "...KHBSBBK...", "....KHSBK....", ".....KSK....."]
const POD_COL: Dictionary[String, Color] = {"K": Color("12081a"), "B": Color("3b221f"), "H": Color("6b4230"), "T": Color("1a1526"),
	"S": Color("0b0912")}
const DART_CORE: Color = Color("f8f2e0")  ## take 11: the core is the palette's ivory: the brightest pixels in the frame (no glow)
const DART_HOT: Color = Color("ff7a9a")  ## take 9 (the critic: the HDR tip bloomed into a halo): plain palette pink, nothing above 1.0
const DART_TIP: Color = Color("e0507a")
const DART_BODY: Color = Color("c02a5a")
const DART_EDGE: Color = Color("7a1e3a")
const DART_TAIL: Color = Color("5a1e2e")
const DART_TRAIL: Color = Color("3a1420")
const SPORE_COL: Dictionary[String, Color] = {"K": Color("12081a"), "L": Color("5a1e2e"), "M": Color("c02a5a"), "P": Color("e0507a"),
	"W": Color(1.45, 0.62, 0.9, 1.0), "C": Color(1.9, 0.9, 1.3, 1.0)}


## The hero's hurtboxes `rect` touches (not yet in `marked`), hit once each. Returns true when a blow landed. A gold blow is parryable.
static func hit_hero(tree: SceneTree, rect: Rect2, owner_node: Node, damage: int, source: Vector2, knock: Vector2, marked: Array[Hurtbox],
		gold: bool = false, shot: Node = null) -> bool:
	var landed: bool = false
	if damage <= 0 or tree == null:
		return false
	for n: Node in tree.get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team != &"hero" or marked.has(hb) or not hb.is_inside_tree():
			continue
		var hr: Rect2 = hb.global_rect()
		if not rect.intersects(hr):
			continue
		marked.append(hb)
		var info: HitInfo = HitInfo.new()
		info.attacker = owner_node
		info.damage = damage
		info.team = &"enemy"
		info.kind = &"gold" if gold else &"red"
		info.parryable = gold
		info.projectile = shot
		info.source_pos = source
		var o: Rect2 = rect.intersection(hr)
		info.contact = (o.position + o.size * 0.5).round()
		info.knockback = knock
		info.hitstop_f = BossRunner.hitstop_frames()
		if hb.receive(info):
			landed = true
			if not gold or shot == null or not bool(shot.get(&"parried")):
				BossRunner.hit_shake()
				FxSpawner.spawn_in(tree, &"hit_spark", info.contact, 1 if knock.x >= 0.0 else -1, 0.0)
	return landed


static func clear(tree: SceneTree) -> void:
	for n: Node in tree.get_nodes_in_group(GROUP):
		n.queue_free()


static func count(tree: SceneTree, script_name: String) -> int:
	var c: int = 0
	for n: Node in tree.get_nodes_in_group(GROUP):
		if n.is_queued_for_deletion():
			continue
		if n.get(&"kind") == script_name:
			c += 1
	return c


static func _tex(n: String) -> Texture2D:
	return load(TEX_DIR + n + ".png") as Texture2D


## The shot's pixels for a flight `v` (take 11, the critic: "too small, dimmer than the wound"): a 10 px thorn-teardrop along its flight, its
## direction snapped to 16 steps (the same shapes every time; nothing rotates): a pointed tip, a 5 px wide crimson body, a bright ivory-pink
## core down its middle (the brightest pixels in the frame, palette colours, nothing above 1.0, no halo), a tapering dark tail and a short
## trail. The ink outline is drawn round it by the shot itself. Tests read it: never round.
static func dart_pixels(v: Vector2, small: bool = false, trail_n: int = 4) -> Dictionary[Vector2i, Color]:
	var ang: float = v.angle() if v.length() > 0.05 else PI * 0.5
	ang = roundf(ang / (TAU / 16.0)) * (TAU / 16.0)
	var d: Vector2 = Vector2.RIGHT.rotated(ang)
	var n: Vector2 = d.orthogonal()
	var px: Dictionary[Vector2i, Color] = {}
	# half-widths from the tail (i = -5) to the tip (i = +5): a thorn with a full belly behind its point
	var hw: Array[float] = [0.0, 0.5, 1.0, 1.0, 1.5, 2.0, 2.0, 2.0, 1.5, 1.0, 0.0]
	if small:
		hw = [0.0, 0.0, 0.5, 1.0, 1.0, 1.5, 1.5, 1.0, 0.5, 0.0, 0.0]
	for k: int in hw.size():
		var i: int = k - 5
		var w: float = hw[k]
		var c_edge: Color = DART_TAIL if i < -2 else DART_BODY
		var steps: int = int(ceilf(w * 2.0))
		for st: int in range(-steps, steps + 1):
			var off: float = float(st) * 0.5
			var q: Vector2i = Vector2i((d * float(i) + n * off).round())
			var core: bool = absf(off) <= 0.5 and i >= -1 and i <= 3
			var mid: bool = absf(off) <= 1.0 and i >= -2 and i <= 4
			var c: Color = DART_CORE if core else (DART_TIP if mid and i >= 0 else c_edge)
			if i == 5:
				c = DART_TIP
			if not px.has(q) or c == DART_CORE:
				px[q] = c
	for k: int in trail_n:  # the trail: a solid smear (never dashed)
		var t: Vector2i = Vector2i((d * float(-6 - k)).round())
		if not px.has(t):
			px[t] = DART_EDGE if k < 2 else DART_TRAIL
	return px


## One solid wet crack along the floor from x0 to x1 (take 15, the critic: never a row of segments): continuous, wandering 1-2 px up and down,
## 1-2 px thick by a slow wave, a short branch now and then; drawn on `ci` in its local space (`floor_y` local). `hot` = its last 12 ticks.
static func draw_crack(ci: CanvasItem, x0: float, x1: float, floor_y: float, seed: int, hot: bool) -> void:
	var lo: int = int(roundf(minf(x0, x1)))
	var hi: int = int(roundf(maxf(x0, x1)))
	var body: Color = RED_HOT if hot else RED_MID
	for x: int in range(lo, hi):
		var fx: float = float(x + seed * 17)
		var wy: float = roundf(1.2 * sin(fx * 0.11) + 0.7 * sin(fx * 0.29 + 1.3))
		var th: float = 2.0 if sin(fx * 0.07 + 0.5) > 0.1 else 1.0
		var y: float = floor_y - 2.0 + wy
		ci.draw_rect(Rect2(Vector2(float(x), y - 1.0), Vector2(1.0, th + 2.0)), INK)
		ci.draw_rect(Rect2(Vector2(float(x), y), Vector2(1.0, th)), body)
		if (x + seed * 7) % 37 == 0:  # a short branch, up and away
			for b: int in 4:
				ci.draw_rect(Rect2(Vector2(float(x + b), y - 1.0 - float(b)), Vector2(1.0, 1.0)), RED_LO if b > 1 else body)


# ------------------------------------------------------------------ the spore
class Spore extends Node2D:
	var kind: String = "spore"
	var vel: Vector2 = Vector2.ZERO
	var turn_deg_s: float = 60.0
	var home_f: int = 40
	var small: bool = false  ## a smaller drop (rain varies its sizes; the boss also puts rain behind itself: z -2)
	var trail_n: int = 4  ## its streak length
	var accel_to: float = 0.0  ## after its homing it speeds up to this (px/tick; 0 = never): dodged darts clear the arena instead of lingering
	var life_f: int = 320
	var damage: int = 1
	var owner_node: Node = null
	var age: int = 0
	var arena: Rect2 = Rect2(0, 0, 640, 360)
	var _pos: Vector2 = Vector2.ZERO
	var _marked: Array[Hurtbox] = []

	static func spawn(parent: Node, at: Vector2, v: Vector2, j: Dictionary, from: Node) -> Spore:
		var s: Spore = Spore.new()
		s.name = "Spore"
		s.vel = v
		s.turn_deg_s = float(j.get("turn_deg_s", 60.0))
		s.home_f = int(j.get("home_f", 40))
		s.accel_to = float(j.get("accel_to", 0.0))
		s.life_f = int(j.get("life_f", 320))
		s.damage = int(j.get("damage", 1))
		s.owner_node = from
		s.z_index = 40
		s._pos = at
		parent.add_child(s)
		s.global_position = at.round()
		s.add_to_group(GROUP)
		return s

	func _physics_process(_delta: float) -> void:
		age += 1
		if age <= home_f:
			var h: Node2D = _hero()
			if h != null:
				var want: Vector2 = (h.global_position + Vector2(0.0, -22.0)) - _pos
				var a: float = vel.angle_to(want)
				var lim: float = deg_to_rad(turn_deg_s) / 60.0
				vel = vel.rotated(clampf(a, -lim, lim))
		elif accel_to > 0.0 and vel.length() < accel_to:
			vel = vel.normalized() * minf(accel_to, vel.length() * 1.04)
		_pos += vel
		global_position = _pos.round()
		if age % 6 == 0:
			queue_redraw()
		# R56A begin (BUGS L1 / A1: an owner freed while its hazard is live: the hazard goes on with no owner; `is` only after the validity test)
		if ForestHazards.hit_hero(get_tree(), Rect2(_pos - Vector2(4, 4), Vector2(8, 8)), owner_node if is_instance_valid(owner_node) else null, damage, _pos, Vector2(signf(vel.x) * 60.0, -40.0), _marked):
		# R56A end
			queue_free()
			return
		if age >= life_f or not arena.grow(24.0).has_point(_pos):
			queue_free()

	func _hero() -> Node2D:
		var hs: Array[Node] = get_tree().get_nodes_in_group(&"hero")
		return hs[0] as Node2D if not hs.is_empty() else null

	## A sap dart (take 8, the critic: "no orbs, no soft halo; hard-edged thorns pointed along their travel"): an 11 px shard drawn along its
	## flight, its direction snapped to 16 steps (the same few shapes every time, like baked angles; nothing rotates): a hard pink tip (one HDR
	## pixel, no halo), a crimson-magenta body 3 px wide at its middle, a deep crimson tail, a 1 px ink outline round all of it, and a 3-pixel
	## trail behind.
	func _draw() -> void:
		var px: Dictionary[Vector2i, Color] = ForestHazards.dart_pixels(vel, small, trail_n)
		for q: Vector2i in px.keys():  # the ink outline: every empty neighbour of the dart body
			if px[q] == DART_TRAIL:
				continue
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not px.has(q + o):
					draw_rect(Rect2(Vector2(q + o), Vector2.ONE), INK)
		for q: Vector2i in px.keys():
			draw_rect(Rect2(Vector2(q), Vector2.ONE), px[q])


# ------------------------------------------------------------------ the root spike
class Spike extends Node2D:
	var kind: String = "spike"
	var no_crack: bool = false  ## the cage draws one continuous crack itself
	var floor_y: float = 320.0
	var rise_at: int = 40
	var hot_f: int = 20
	var active_f: int = 10
	var lie_f: int = 24
	var w: float = 20.0
	var h: float = 42.0
	var damage: int = 1
	var owner_node: Node = null
	var age: int = 0
	var hits: int = 0
	var _spr: Sprite2D = null
	var _side: Array[Sprite2D] = []  ## two shorter thorns either side, mirrored (the eruption reads as a burst, not one stick)
	var _cold: Texture2D = null
	var _hot: Texture2D = null
	var _bite: Texture2D = null  ## crimson-magenta while it bites (brighter than the heart)
	var _marked: Array[Hurtbox] = []

	static func spawn(parent: Node, x: float, floor_line: float, rise_after: int, j: Dictionary, from: Node) -> Spike:
		var s: Spike = Spike.new()
		s.name = "Spike"
		s.floor_y = floor_line
		s.rise_at = rise_after
		s.hot_f = mini(int(j.get("hot_f", 20)), rise_after)
		s.active_f = int(j.get("active_f", 10))
		s.lie_f = int(j.get("lie_f", 24))
		s.w = float(j.get("w", 20))
		s.h = float(j.get("h", 42))
		s.damage = int(j.get("damage", 1))
		s.owner_node = from
		s.z_index = -1  # behind the hero (it never covers his body)
		parent.add_child(s)
		s.global_position = Vector2(roundf(x), floor_line)
		s.add_to_group(GROUP)
		return s

	func _ready() -> void:
		_cold = ForestHazards._tex("root_spike2")
		_hot = ForestHazards._tex("root_spike2_hot")
		_bite = ForestHazards._tex("root_spike2_bite") if ResourceLoader.exists(TEX_DIR + "root_spike2_bite.png") else _hot
		_spr = Sprite2D.new()
		_spr.centered = false
		_spr.texture = _cold
		_spr.region_enabled = true
		_spr.visible = false
		_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		for k: int in 2:
			var sd: Sprite2D = Sprite2D.new()
			sd.centered = false
			sd.texture = _cold
			sd.region_enabled = true
			sd.visible = false
			sd.flip_h = k == 0
			sd.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(sd)
			_side.append(sd)
		add_child(_spr)  # the tall one in front

	## How many px of the root show above the floor this tick (whole pixels; the region shows its top part, nothing is scaled).
	func shown() -> int:
		var th: int = _cold.get_height() if _cold != null else int(h)
		var up_f: int = 4
		if age < rise_at:
			return 0
		if age < rise_at + up_f:
			return roundi(float(th) * float(age - rise_at + 1) / float(up_f))
		var end_lie: int = rise_at + up_f + active_f + lie_f
		if age < end_lie:
			return th
		return maxi(0, th - (age - end_lie) * 3)

	func is_active() -> bool:
		return age >= rise_at and age < rise_at + 4 + active_f

	func _physics_process(_delta: float) -> void:
		age += 1
		var s: int = shown()
		if _spr != null and _cold != null:
			_spr.texture = (_bite if is_active() else _hot) if age >= hot_f and age < rise_at + 4 + active_f else _cold
			_spr.visible = s > 0
			_spr.region_rect = Rect2(0, 0, _cold.get_width(), s)
			_spr.position = Vector2(-floorf(float(_cold.get_width()) * 0.5), -float(s))
			var hsh: int = absi(int(global_position.x) * 7919) % 97  # a fixed hash of its x: no two eruptions alike (the critic: "a picket")
			for k: int in _side.size():
				var sd: Sprite2D = _side[k]
				var ss: int = roundi(float(s) * (0.45 + 0.3 * float((hsh + k * 31) % 10) / 10.0))
				sd.texture = _spr.texture
				sd.visible = ss > 0 and not (k == 1 and hsh % 3 == 0)
				sd.region_rect = Rect2(0, 0, _cold.get_width(), ss)
				sd.position = Vector2(-floorf(float(_cold.get_width()) * 0.5) + (-7.0 - float(hsh % 5) if k == 0 else 7.0 + float(hsh % 4)), -float(ss))
			if age == rise_at:
				FxSpawner.spawn_in(get_tree(), R29Fx.pick(&"dust_land", &"r29f_root_burst"), global_position, 1, 0.0)  # Run 29 F: root-snare at the root's foot
		if is_active():
			var top: float = float(s)
			# R56A begin (BUGS L1 / A1: an owner freed while its hazard is live: the hazard goes on with no owner; `is` only after the validity test)
			if ForestHazards.hit_hero(get_tree(), Rect2(global_position + Vector2(-w * 0.5, -top), Vector2(w, top)), owner_node if is_instance_valid(owner_node) else null, damage,
					global_position, Vector2(0.0, -160.0), _marked):
			# R56A end
				hits += 1
		queue_redraw()
		if age > rise_at + 4 + active_f + lie_f + 20:
			queue_free()

	## The crack in the floor before it breaks: a forked split that widens with the tell, dark first, a crimson-magenta seam from hot_f and a
	## hot core in the last 12 ticks (solid drawn lines, never dots); a faint glow row on the floor either side.
	func _draw() -> void:
		if age >= rise_at + 4 or no_crack:
			return
		var hot: bool = age >= hot_f
		var c: Color = RED_MID if hot else CRACK
		var half: int = 5 + absi(int(global_position.x)) % 4 + mini(7, age / 4)  # each crack its own width
		if hot:
			draw_rect(Rect2(Vector2(-half - 3, 0), Vector2(half * 2 + 6, 1)), RED_LO)
		draw_rect(Rect2(Vector2(-half, -1), Vector2(half * 2, 1)), c)
		draw_rect(Rect2(Vector2(-half + 4, -2), Vector2(half * 2 - 8, 1)), c)
		draw_rect(Rect2(Vector2(-3, -3), Vector2(6, 1)), c)
		for side: int in [-1, 1]:  # two forks running off the split
			draw_rect(Rect2(Vector2(side * half - (2 if side > 0 else 0), -2), Vector2(2, 1)), c)
			draw_rect(Rect2(Vector2(side * (half + 2) - (2 if side > 0 else 0), -3), Vector2(2, 1)), c)
		if hot and rise_at - age <= 12:
			draw_rect(Rect2(Vector2(-half + 2, -1), Vector2(half * 2 - 4, 1)), RED_HOT)
			draw_rect(Rect2(Vector2(-2, -3), Vector2(4, 1)), RED_HOT)


# ------------------------------------------------------------------ the sap lance
class Lance extends Node2D:
	var kind: String = "lance"
	var floor_y_line: float = 320.0  ## where its tell cracks the floor (the boss sets it)
	var src: Vector2 = Vector2(-1.0, -1.0)  ## take 14: the split it pours out of (the boss's slit); the beam runs from below it to the wall
	var left: float = 0.0
	var right: float = 640.0
	var top: float = 0.0  ## the band's top y
	var bottom: float = 0.0  ## the band's bottom y
	var colour_f: int = 8
	var fire_at: int = 48
	var active_f: int = 24
	var damage: int = 1
	var owner_node: Node = null
	var age: int = 0
	var hits: int = 0
	var _marked: Array[Hurtbox] = []

	static func spawn(parent: Node, x0: float, x1: float, band_top: float, band_bottom: float, j: Dictionary, from: Node) -> Lance:
		var l: Lance = Lance.new()
		l.name = "Lance"
		l.left = roundf(x0)
		l.right = roundf(x1)
		l.top = roundf(band_top)
		l.bottom = roundf(band_bottom)
		l.colour_f = int(j.get("colour_f", 8))
		l.fire_at = int(j.get("tell_f", 48))
		l.active_f = int(j.get("active_f", 24))
		l.damage = int(j.get("damage", 1))
		l.owner_node = from
		l.z_index = 30
		parent.add_child(l)
		l.global_position = Vector2.ZERO
		l.add_to_group(GROUP)
		return l

	func is_active() -> bool:
		return age >= fire_at and age < fire_at + active_f

	var _lights: Array[Node2D] = []

	## Glow sources along the beam (LightRig reads group light_sources: light_color, light_energy, light_radius_px): the beam lights the trunk,
	## the floor and him in crimson while it fires, and nothing before (the tell is the marks).
	func _sync_lights() -> void:
		if _lights.is_empty():
			var x: float = left + 40.0
			while x < right:
				var n: Node2D = Node2D.new()
				n.set_meta(&"src", true)
				n.set_script(ForestHazards.GLOW_SCRIPT)
				add_child(n)
				n.position = Vector2(roundf(x), roundf((top + bottom) * 0.5))
				_lights.append(n)
				x += 72.0
		for n: Node2D in _lights:
			n.set(&"light_energy", 0.4 if is_active() else 0.0)  # take 15: soft enough that the pools along it never read as orbs
			n.set(&"light_color", Color(1.0, 0.25, 0.5))
			n.set(&"light_radius_px", 40)

	func band() -> Rect2:
		return Rect2(left, top, right - left, bottom - top)

	func _physics_process(_delta: float) -> void:
		age += 1
		_sync_lights()
		if is_active():
			# R56A begin (BUGS L1 / A1: an owner freed while its hazard is live: the hazard goes on with no owner; `is` only after the validity test)
			if ForestHazards.hit_hero(get_tree(), band(), owner_node if is_instance_valid(owner_node) else null, damage, Vector2(right, (top + bottom) * 0.5), Vector2(-120.0, -60.0), _marked):
			# R56A end
				hits += 1
			# R56A begin (BUGS L1 / A1: an owner freed while its hazard is live: the hazard goes on with no owner; `is` only after the validity test)
			if src.x >= 0.0 and ForestHazards.hit_hero(get_tree(), Rect2(Vector2(src.x - 3.0, src.y), Vector2(6.0, maxf(0.0, top - src.y))), owner_node if is_instance_valid(owner_node) else null, damage,
					src, Vector2(-120.0, -60.0), _marked):
			# R56A end
				hits += 1
		queue_redraw()
		if age >= fire_at + active_f + 6:
			queue_free()

	func _draw() -> void:
		var hh: float = bottom - top
		if age >= colour_f and age < fire_at:
			# the tell (take 11, the critic: "a 1 px line with floating end blocks reads as UI"): sap swells out of the trunk at the band's height
			# (a bulb that grows, its foot dripping), and a crack opens in the floor along the beam's whole path, from the trunk toward the wall,
			# widening as the shot charges; it brightens in the last 12 ticks
			var k: float = clampf(float(age - colour_f) / float(maxi(1, fire_at - colour_f)), 0.0, 1.0)
			var late: bool = fire_at - age <= 12
			# the sap gathers at the split and starts to run down (a drip lengthening toward the beam's height)
			if src.x >= 0.0:
				var run: float = roundf((top - src.y) * k)
				draw_rect(Rect2(Vector2(src.x - 2.0, src.y), Vector2(5.0, run + 2.0)), INK)
				draw_rect(Rect2(Vector2(src.x - 1.0, src.y), Vector2(3.0, run)), RED_MID)
				draw_rect(Rect2(Vector2(src.x, src.y), Vector2(1.0, run)), RED_HOT if late else PINK)
			var reach: float = roundf((right - left) * k)
			ForestHazards.draw_crack(self, right - reach, right, floor_y_line, 3, late)
		elif is_active():
			_draw_beam(hh)

	## The beam: living sap, drawn column by column (2 px columns, whole pixels). Its thickness swells and thins in waves that run toward the
	## wall 6 px a tick; each column has an ink edge, a deep crimson outer band, a crimson-magenta body, a pink inner band and a 2 px hot core
	## (HDR); drips hang from its underside; a start cap bursts out of the trunk's foot and an impact splash throws sap at the wall. Two
	## drawn frames flicker the outer band by 1 px.
	func _draw_beam(hh: float) -> void:
		var f: int = (age / 2) % 2
		var mid_y: float = roundf(top + hh * 0.5)
		var base: float = hh * 0.5
		var x: float = left
		var col: int = 0
		# the stream: from the split straight down to the beam's height (6 px wide: dark edges, a bright core)
		if src.x >= 0.0:
			var sh: float = maxf(0.0, top - src.y)
			draw_rect(Rect2(Vector2(src.x - 4.0, src.y), Vector2(8.0, sh + 2.0)), INK)
			draw_rect(Rect2(Vector2(src.x - 3.0, src.y), Vector2(6.0, sh + 2.0)), RED_LO)
			draw_rect(Rect2(Vector2(src.x - 2.0, src.y), Vector2(4.0, sh + 2.0)), RED_MID)
			draw_rect(Rect2(Vector2(src.x - float(f), src.y), Vector2(1.0, sh + 2.0)), DART_CORE)
			# the burst where it leaves the split
			for k5: int in 5:
				var bx: float = src.x - 7.0 + float(k5 * 3 + f)
				var bl: float = 3.0 + float((k5 * 7 + age) % 5)
				draw_rect(Rect2(Vector2(bx, src.y - bl), Vector2(2.0, bl)), RED_MID if k5 % 2 else RED_HOT)
		while x < right:
			var wave: float = roundf(1.0 * sin((x + float(age) * 6.0) / 13.0))
			var half: float = maxf(4.0, base + wave)
			var cw: float = minf(2.0, right - x)
			draw_rect(Rect2(Vector2(x, mid_y - half - 1.0), Vector2(cw, half * 2.0 + 2.0)), INK)
			draw_rect(Rect2(Vector2(x, mid_y - half), Vector2(cw, half * 2.0)), RED_LO)
			draw_rect(Rect2(Vector2(x, mid_y - half + 2.0), Vector2(cw, maxf(1.0, half * 2.0 - 4.0))), Color("7a1e3a"))
			draw_rect(Rect2(Vector2(x, mid_y - 2.0), Vector2(cw, 4.0)), RED_MID)
			draw_rect(Rect2(Vector2(x, mid_y - 1.0), Vector2(cw, 1.0)), DART_CORE)  # the bright thin core, solid
			x += 2.0
			col += 1
		# hot streaks racing along the core toward the wall
		var off: int = (age * 6) % 31
		var sx: float = right - float(off)
		var m: int = 0
		while sx > left:
			var ln: float = 8.0 + float((m * 5) % 9)
			draw_rect(Rect2(Vector2(maxf(left, sx - ln), mid_y - 2.0 + float(m % 2) * 3.0), Vector2(minf(ln, sx - left), 1.0)), RED_HOT)
			sx -= 31.0
			m += 1
		# the ends taper (the critic: "flat rectangular end caps = a health bar"): the last 14 px at each end thin column by column to a ragged
		# point, and sap flecks fly off the trunk end and splash off the wall in short streaks (2 frames)
		for side: int in 2:
			var ex: float = right if side == 0 else left
			var sgn: float = -1.0 if side == 0 else 1.0
			for c: int in 14:
				var x2: float = ex + sgn * float(c) - (1.0 if side == 0 else 0.0)
				var hh2: float = maxf(0.0, base * float(c) / 14.0 + float((c * 5 + age) % 3) - 1.0)
				draw_rect(Rect2(Vector2(x2, mid_y - hh2 - 1.0), Vector2(1.0, hh2 * 2.0 + 2.0)), INK)
				draw_rect(Rect2(Vector2(x2, mid_y - hh2), Vector2(1.0, hh2 * 2.0)), RED_MID if c > 4 else RED_LO)
				if hh2 > 2.0:
					draw_rect(Rect2(Vector2(x2, mid_y - 1.0), Vector2(1.0, 2.0)), PINK)
		# the wall splash: an uneven spatter (sizes, gaps and lengths from a hash of the tick; never a comb)
		var sx3: float = left + 1.0
		for i: int in 6:
			var hsh: int = (i * 37 + (age / 3) * 11) % 23
			var up: float = 2.0 + float(hsh % 7)
			var wv: float = 1.0 + float(hsh % 2)
			if hsh % 4 != 0:
				draw_rect(Rect2(Vector2(sx3, mid_y - base - up - float(hsh % 3)), Vector2(wv, up)), RED_MID if hsh % 3 else RED_LO)
			if hsh % 5 != 1:
				draw_rect(Rect2(Vector2(sx3 + float(hsh % 2), mid_y + base + 2.0 + float(hsh % 4)), Vector2(wv, up * 0.7 + 1.0)), RED_LO if hsh % 2 else RED_MID)
			sx3 += 2.0 + float(hsh % 5)
			var tx: float = right - 4.0 - float(i) * 3.0
			draw_rect(Rect2(Vector2(tx, mid_y - base - 2.0 - float((i * 5 + age) % 7)), Vector2(1.0, 2.0)), RED_MID)


# ------------------------------------------------------------------ the thorn pod (the parry lesson)
class Pod extends Node2D:
	var kind: String = "pod"
	var from_pos: Vector2 = Vector2.ZERO
	var to_pos: Vector2 = Vector2.ZERO
	var flight_f: int = 22
	var gold_from: int = 18  ## ticks of the POD's own age (the boss's tick 22 = the pod's 18 when it leaves on the boss's tick 4)
	var burst_at: int = 32
	var burst_w: float = 36.0
	var burst_h: float = 30.0
	var damage: int = 1
	var owner_node: Node = null
	var age: int = 0
	var parried: bool = false
	var burst: bool = false
	var hits: int = 0
	var _spr: Sprite2D = null
	var _plain: Texture2D = null
	var _gold: Texture2D = null
	var _marked: Array[Hurtbox] = []
	var _back_f: int = 0

	static func spawn(parent: Node, at: Vector2, target: Vector2, j: Dictionary, from: Node) -> Pod:
		var p: Pod = Pod.new()
		p.name = "Pod"
		p.from_pos = at
		p.to_pos = target
		var launch: int = int(j.get("launch_f", 4))
		p.flight_f = int(j.get("flight_f", 22))
		p.gold_from = int(j.get("gold_from", 22)) - launch
		p.burst_at = int(j.get("tell_f", 36)) - launch
		p.burst_w = float(j.get("burst_w", 36))
		p.burst_h = float(j.get("burst_h", 30))
		p.damage = int(j.get("damage", 1))
		p.owner_node = from
		p.z_index = 35
		parent.add_child(p)
		p.global_position = at.round()
		p.add_to_group(GROUP)
		return p

	func _ready() -> void:
		pass  # take 8: the pod is drawn in code (a husk that splits on a gold seed); the old round sprite read as a flame blob

	## The pod (take 8, the critic: "a round flame blob"): an almond husk of bark, 9 x 14 with thorns, its seam dark. In the gold window the
	## husk splits (the halves part 1 then 2 px) on a gold seed: the parry ramp, one HDR pixel at its heart, nothing glowing round it.
	func _draw() -> void:
		var open: int = 0
		if is_gold():
			open = 1 if age - gold_from < 3 else (2 if age - gold_from < 6 else 3)
		var seed: bool = open > 0
		for y: int in POD_ROWS.size():
			var row: String = POD_ROWS[y]
			for x: int in row.length():
				var ch: String = row[x]
				if ch == ".":
					continue
				if x == 6 and seed:
					continue  # the seam is where it splits
				var dx: int = (-open if x < 6 else (open if x > 6 else 0))
				draw_rect(Rect2(Vector2(x - 6 + dx, y - 18), Vector2.ONE), POD_COL[ch])
		if seed:
			# the gold seed in the split: the parry ramp, an almond 13 tall, plain colours (gold never lies, and nothing blooms)
			for y: int in range(3, 16):
				var hw: int = mini(open, 1 + mini(y - 3, 15 - y) / 2)
				for x: int in range(-hw, hw + 1):
					var c: Color = Color("e0a33a")
					if absi(x) == hw:
						c = Color("8a5a1e")
					elif y >= 7 and y <= 11 and absi(x) <= 1:
						c = Color("ffc934")
					draw_rect(Rect2(Vector2(x, y - 18), Vector2.ONE), c)
			draw_rect(Rect2(Vector2(0, 9 - 18), Vector2(1, 2)), Color("fff08a"))


	func is_gold() -> bool:
		return not parried and age >= gold_from and age <= burst_at

	## The hero's perfect parry (HeroCombat calls it through info.projectile): it goes back into the heart.
	func on_parried(_by: Node) -> void:
		parried = true
		_back_f = 0
		# R56A begin (BUGS L1 / A1: an owner freed while its hazard is live: the hazard goes on with no owner; `is` only after the validity test)
		R29Fx.spawn(get_tree(), &"r29f_ricochet", global_position, 1 if (is_instance_valid(owner_node) and owner_node is Node2D and (owner_node as Node2D).global_position.x > global_position.x) else -1)  # Run 29 F: a parried shot skips back
		if is_instance_valid(owner_node) and owner_node.has_method(&"on_pod_parried"):
			owner_node.call(&"on_pod_parried", self)
		# R56A end

	func _physics_process(_delta: float) -> void:
		age += 1
		if parried:
			_back_f += 1
			var k: float = minf(1.0, float(_back_f) / 12.0)
			# R56A begin (BUGS L1 / A1: an owner freed while its hazard is live: the hazard goes on with no owner; `is` only after the validity test)
			var at: Vector2 = (owner_node as Node2D).global_position if is_instance_valid(owner_node) and owner_node is Node2D else from_pos
			# R56A end
			global_position = to_pos.lerp(at, k).round()
			queue_redraw()
			if k >= 1.0:
				queue_free()
			return
		if age <= flight_f:
			var k2: float = float(age) / float(flight_f)
			var p: Vector2 = from_pos.lerp(to_pos, k2)
			p.y -= 70.0 * 4.0 * k2 * (1.0 - k2)
			global_position = p.round()
		else:
			global_position = to_pos.round()
		queue_redraw()
		if age == burst_at:
			burst = true
			var r: Rect2 = Rect2(to_pos + Vector2(-burst_w * 0.5, -burst_h), Vector2(burst_w, burst_h))
			# R56A begin (BUGS L1 / A1: an owner freed while its hazard is live: the hazard goes on with no owner; `is` only after the validity test)
			if ForestHazards.hit_hero(get_tree(), r, owner_node if is_instance_valid(owner_node) else null, damage, to_pos, Vector2(0.0, -120.0), _marked, true, self):
			# R56A end
				hits += 1
			if parried:
				return
			FxSpawner.spawn_in(get_tree(), R29Fx.pick(&"hit_spark", &"r29f_pod_thorns"), to_pos if R29Fx.on() else to_pos + Vector2(0.0, -10.0), 1, 0.0)  # Run 29 F: thorns burst (no wider than its 64 px hit box)
			queue_free()


# ------------------------------------------------------------------ the seedling
class Seedling extends Node2D:
	var kind: String = "seedling"
	var hp: int = 1
	var speed: float = 0.55
	var lunge_range: float = 44.0
	var lunge_tell_f: int = 30
	var lunge_f: int = 10
	var lunge_px: float = 3.2
	var rest_f: int = 50
	var damage: int = 1
	var owner_node: Node = null
	var floor_y: float = 320.0
	var bounds: Vector2 = Vector2(32.0, 608.0)
	var hurtbox: Hurtbox = null
	var state: StringName = &"walk"
	var state_f: int = 0
	var facing: int = 1
	var hitstop_f: int = 0
	var _x: float = 0.0
	var _spr: Sprite2D = null
	var _marked: Array[Hurtbox] = []

	static func spawn(parent: Node, x: float, floor_line: float, j: Dictionary, from: Node) -> Seedling:
		var s: Seedling = Seedling.new()
		s.name = "Seedling"
		s.hp = int(j.get("hp", 1))
		s.speed = float(j.get("speed", 0.55))
		s.lunge_range = float(j.get("lunge_range_px", 44))
		s.lunge_tell_f = int(j.get("lunge_tell_f", 30))
		s.lunge_f = int(j.get("lunge_f", 10))
		s.lunge_px = float(j.get("lunge_px", 3.2))
		s.rest_f = int(j.get("rest_f", 50))
		s.damage = int(j.get("damage", 1))
		s.owner_node = from
		s.floor_y = floor_line
		s._x = x
		s.z_index = 3
		parent.add_child(s)
		s.global_position = Vector2(roundf(x), floor_line)
		s.add_to_group(GROUP)
		s.add_to_group(&"enemies")
		return s

	func _ready() -> void:
		_spr = Sprite2D.new()
		_spr.texture = ForestHazards._tex("seedling2") if ResourceLoader.exists(TEX_DIR + "seedling2.png") else ForestHazards._tex("seedling")
		_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_spr.centered = false
		_spr.position = Vector2(-18.0, -39.0)
		add_child(_spr)
		hurtbox = Hurtbox.new()
		hurtbox.team = &"enemy"
		hurtbox.rect = Rect2(-12, -30, 24, 30)
		hurtbox.actor = self
		hurtbox.on_hit = _on_hit
		add_child(hurtbox)

	func add_hitstop(frames: int) -> void:
		hitstop_f = maxi(hitstop_f, frames)

	func _on_hit(info: HitInfo) -> bool:
		if state == &"dead":
			return false
		hp -= maxi(1, info.damage)
		if hp <= 0:
			state = &"dead"
			state_f = 0
			hurtbox.enabled = false
			FxSpawner.spawn_in(get_tree(), &"hit_spark", global_position + Vector2(0.0, -10.0), facing, 0.0)
		return true

	func _hero() -> Node2D:
		var hs: Array[Node] = get_tree().get_nodes_in_group(&"hero")
		return hs[0] as Node2D if not hs.is_empty() else null

	func _physics_process(_delta: float) -> void:
		if hitstop_f > 0:
			hitstop_f -= 1
			return
		state_f += 1
		var h: Node2D = _hero()
		match state:
			&"dead":
				if state_f >= 12:
					queue_free()
				return
			&"walk":
				if h != null:
					var dx: float = h.global_position.x - _x
					facing = 1 if dx >= 0.0 else -1
					if absf(dx) <= lunge_range and absf(h.global_position.y - floor_y) < 40.0:
						state = &"tell"
						state_f = 0
					else:
						_x += float(facing) * speed
			&"tell":
				if state_f >= lunge_tell_f:
					state = &"lunge"
					state_f = 0
					_marked.clear()
			&"lunge":
				_x += float(facing) * lunge_px
				# R56A begin (BUGS L1 / A1: an owner freed while its hazard is live: the hazard goes on with no owner; `is` only after the validity test)
				ForestHazards.hit_hero(get_tree(), Rect2(Vector2(_x - 12.0, floor_y - 24.0), Vector2(24, 24)), owner_node if is_instance_valid(owner_node) else null, damage,
						Vector2(_x, floor_y), Vector2(float(facing) * 90.0, -60.0), _marked)
				# R56A end
				if state_f >= lunge_f:
					state = &"rest"
					state_f = 0
			&"rest":
				if state_f >= rest_f:
					state = &"walk"
					state_f = 0
		_x = clampf(_x, bounds.x, bounds.y)
		global_position = Vector2(roundf(_x), floor_y)
		if _spr != null:
			_spr.flip_h = facing < 0
			_spr.position = Vector2(-18.0, -39.0 + (1.0 if state == &"tell" and (state_f / 4) % 2 == 0 else 0.0))
		queue_redraw()

	## The tell: the eye goes crimson from the tell's 8th tick (a 2 px mark on the drawing's eye row), and a crack under it.
	func _draw() -> void:
		if state == &"tell" and state_f >= 8:
			var ex: float = 3.0 if facing > 0 else -5.0
			draw_rect(Rect2(Vector2(ex, -21.0), Vector2(3.0, 3.0)), RED_HOT)
			draw_rect(Rect2(Vector2(-9.0, -1.0), Vector2(18.0, 1.0)), RED_MID)


## Run 31 lane B (docs/goal31/SAPHEART.md attack 6): the SEEKER BUD. One slow homing bud (about 0.45 x his run speed, a limited turn, 4 s),
## 1 HP: one cut pops it. It counts as a real foe (group "enemies"), so a cut pays scarce mana's +5: a mana source inside the fight.
## Drawn in code (13 x 13, ink outline, bark husk, amber core, a crimson tip that points where it flies).
class Bud extends Node2D:
	const ROWS: PackedStringArray = ["....KKKKK....", "...KBBHBBK...", "..KBHHAHHBK..", ".KBHAAAAAHBK.", "KBHAAOOOAAHBK", "KBHAOOCOOAHBK",
		"KBHAOCCCOAHBK", "KBHAOOCOOAHBK", "KBHAAOOOAAHBK", ".KBHAAAAAHBK.", "..KBHHAHHBK..", "...KBBHBBK...", "....KKKKK...."]
	const COL: Dictionary[String, Color] = {"K": Color("12081a"), "B": Color("3b221f"), "H": Color("5a3a2e"), "A": Color("8a4a22"),
		"O": Color("c8782c"), "C": Color("f0b048")}
	var kind: String = "bud"
	var hp: int = 1
	var speed: float = 1.6
	var turn_deg_s: float = 90.0
	var life_f: int = 240
	var damage: int = 1
	var owner_node: Node = null
	var vel: Vector2 = Vector2.ZERO
	var age: int = 0
	var hurtbox: Hurtbox = null
	var popped: int = -1
	var hitstop_f: int = 0
	var _p: Vector2 = Vector2.ZERO
	var _marked: Array[Hurtbox] = []

	static func spawn(parent: Node, at: Vector2, j: Dictionary, from: Node) -> Bud:
		var b: Bud = Bud.new()
		b.name = "SeekerBud"
		b.speed = float(j.get("speed", 1.6))
		b.turn_deg_s = float(j.get("turn_deg_s", 90.0))
		b.life_f = int(j.get("life_f", 240))
		b.damage = int(j.get("damage", 1))
		b.owner_node = from
		b._p = at
		b.vel = Vector2.DOWN * b.speed
		b.z_index = 3
		parent.add_child(b)
		b.global_position = at.round()
		b.add_to_group(GROUP)
		b.add_to_group(&"enemies")
		return b

	func _ready() -> void:
		hurtbox = Hurtbox.new()
		hurtbox.team = &"enemy"
		hurtbox.rect = Rect2(-10, -10, 20, 20)
		hurtbox.actor = self
		hurtbox.on_hit = _on_hit
		add_child(hurtbox)

	func add_hitstop(frames: int) -> void:
		hitstop_f = maxi(hitstop_f, frames)

	func _on_hit(info: HitInfo) -> bool:
		if popped >= 0:
			return false
		hp -= maxi(1, info.damage)
		if hp <= 0:
			_pop()
		return true

	func _pop() -> void:
		popped = 0
		hurtbox.enabled = false
		FxSpawner.spawn_in(get_tree(), &"hit_spark", global_position, 1, 0.0)

	func _physics_process(_delta: float) -> void:
		if hitstop_f > 0:
			hitstop_f -= 1
			return
		if popped >= 0:
			popped += 1
			queue_redraw()
			if popped >= 10:
				queue_free()
			return
		age += 1
		var hs: Array[Node] = get_tree().get_nodes_in_group(&"hero")
		if not hs.is_empty() and age > 12:
			var want: Vector2 = ((hs[0] as Node2D).global_position + Vector2(0.0, -20.0) - _p).normalized() * speed
			var a: float = vel.angle_to(want)
			var lim: float = deg_to_rad(turn_deg_s) / 60.0
			vel = vel.rotated(clampf(a, -lim, lim)).normalized() * speed
		_p += vel
		global_position = _p.round()
		# R56A begin (BUGS L1 / A1: an owner freed while its hazard is live: the hazard goes on with no owner; `is` only after the validity test)
		if ForestHazards.hit_hero(get_tree(), Rect2(_p - Vector2(7.0, 7.0), Vector2(14.0, 14.0)), owner_node if is_instance_valid(owner_node) else null, damage, _p, vel.normalized() * 100.0 + Vector2(0.0, -80.0), _marked):
		# R56A end
			_pop()
			return
		if age >= life_f:
			_pop()
		queue_redraw()

	func _draw() -> void:
		if popped >= 0:
			# the pop: four husk chips fly out (whole pixels), then gone
			for i: int in 4:
				var d: Vector2 = Vector2.RIGHT.rotated(TAU * float(i) / 4.0 + 0.6) * float(popped) * 1.5
				draw_rect(Rect2(d.round() - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), COL["H"] if i % 2 else COL["O"])
			return
		# Run 31 (head 3 stills: at 13 px it read as an ember): 19 px, a husk of bark plates round an amber core, four thorns
		for y: int in range(-9, 10):
			for x: int in range(-9, 10):
				var d: float = Vector2(float(x), float(y)).length()
				var c: String = ""
				if d <= 4.0:
					c = "C" if d <= 1.5 else ("O" if d <= 3.0 else "A")
				elif d <= 7.0:
					c = "H" if (x + y < -3 and (x * 3 + y * 5) % 4 != 0) else ("A" if (x * 7 + y * 3) % 11 == 0 else "B")
				elif d <= 8.2:
					c = "K"
				if c != "":
					draw_rect(Rect2(Vector2(float(x), float(y)), Vector2(1.0, 1.0)), COL[c])
		var spin: float = float(age) * 0.05
		for k: int in 4:
			var dirk: Vector2 = Vector2.RIGHT.rotated(spin + TAU * float(k) / 4.0)
			for r: int in range(8, 12):
				draw_rect(Rect2((dirk * float(r)).round(), Vector2(1.0, 1.0)), COL["K"] if r < 11 else COL["H"])
		# the tip: crimson, on the side it flies toward (the danger reads where it is going)
		var tip: Vector2 = (vel.normalized() * 8.0).round()
		draw_rect(Rect2(tip - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), RED_MID)
		draw_rect(Rect2(tip, Vector2(1.0, 1.0)), RED_HOT)
