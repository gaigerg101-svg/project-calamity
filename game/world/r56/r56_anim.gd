class_name R56Anim
extends RefCounted
## Run 56 lane A. The first minutes' animation that hangs on a place: the Mill Yard's pieces (REBUILD 16:50: every piece he touches drawn new, and
## what it does when struck), then the people's idles and the living places. R56Places.apply calls apply(room, place) for "home", "town",
## "training" and "forest", ONLY while R56Scope.anim() acts. Rows OFF = this file is never called (v3-r55-final exactly).
##
## The Mill Yard (lane T's rooms/story/spaces/training56.tscn; its names, T 17:05): each piece is a Node2D / StaticBody2D with a child ColorRect
## "Grey" (the blockout). When the piece's drawing exists (assets/props/yard_r56/<stem>.png) a Sprite2D "R56Art" is added beside Grey, sat on
## Grey's footprint (ground pieces bottom-centre on Grey's bottom-centre, hanging bags top-centre on Grey's top-centre), and Grey is hidden;
## with no drawing yet Grey stays and the reactions move Grey. Collision and hit detection are lane T's: its node "R56Yard" emits
## piece_struck(piece, count) and gate_opened(gate); the reactions here only answer them:
##   knock   the drawing jumps 2 px away from the hero and settles back over 10 ticks (whole pixels; nothing scales or rotates)
##   states  the drawing steps through its states by the blow count (`every` blows a state); gate_opened shows the last (the barrier breaks)
##   swing   the wolf sack: a kick swings it (a damped pendulum, its bag's POSITION only, rounded) and its rope is drawn every tick
## The swing rigs (SwingRig1 / SwingRig2): lane T moves each Bag's position by its own swing (R56Yard.angle_of); here the rope is drawn from the
## pivot to the bag every tick and the bag's drawing is the baked tilt nearest its angle (<stem>_t-3 .. _t3 = -30 .. +30 degrees, RotSprite
## offline), so the weight leans the way it swings and hangs straight only at the bottom.
## Father's ring (the lead, 17:00): anything he is meant to STRIKE carries a chalk ring in its drawing; a swinging weight never does.

const ART_DIR: String = "res://assets/props/yard_r56/"
const ROPE_LIT: Color = Color("b8a07a")
const ROPE_INK: Color = Color("3b2a22")
## piece node -> {states: drawing stems (the first is at rest), react: knock | swing | "", every: blows a state, bag: the hanging bag's stem}
const PIECES: Dictionary = {
	"CrateA1": {"states": ["crate_a"]},
	"CrateA2": {"states": ["crate_b"]},
	"HayH1": {"states": ["hay_a"]},
	"HayH2": {"states": ["hay_b"]},
	"FatherPost": {"states": ["post"], "react": "knock", "behind": true, "with": ["PlankBarrier"]},  # each blow at the post rattles the planks too
	"RottenBarrier": {"states": ["barrier", "barrier_cracked", "barrier_broken"], "react": "knock", "every": 1, "fall": ["barrier_fall1", "barrier_fall2"]},
	"PlankBarrier": {"states": ["planks_3", "planks_2", "planks_0"], "react": "knock", "every": 1, "fall": ["planks_fall1", "planks_fall2"]},  # R56Yard counts whole strings
	"Latch": {"states": ["latch_shut", "latch_open"], "fall": ["latch_fall1", "latch_fall2"], "lie": true},  # the readers 19:55: knocked flat out of the path, never an edge-on sliver
	"Free_straw": {"states": ["free_straw"], "react": "knock"},
	"Free_plank": {"states": ["free_plank"], "react": "knock"},
	"SwingRig1": {"states": ["rig_a"], "bag": "bag_a", "behind": true},
	"SwingRig2": {"states": ["rig_b"], "bag": "bag_b", "behind": true},
	"WolfSack": {"states": ["gantry"], "bag": "wolf", "react": "swing", "behind": true},
}
const FALL_TICKS: int = 3  ## each in-between of a barrier's fall shows this long (the lead 19:10: no one-tick swap from cracked to flat)
const KNOCK: Array[int] = [2, 2, 2, 1, 1, 1, 0, -1, 0, 0]  ## px away from him per tick after a blow (back, one past rest, settled)
const WOLF_KICK: float = 0.03  ## rad / tick a kick adds (one kick swings it ~25 degrees)
const WOLF_MAX: float = 0.45  ## rad: its widest swing (the body stays between the gantry's posts, 48 px either side of the pivot)
const TILT_STEP_DEG: float = 10.0
const TILT_MAX: int = 3

static var last_driver: Node = null  ## tests


## Called once per place by R56Places.apply: while R56Scope.anim() acts, and in the Mill Yard whenever R56Scope.millyard() is true (R56 TUTORIAL
## alone: a yard with grey or unanswering pieces is never a state one row can leave him in). The yard's branch asks millyard(), never anim().
static func apply(room: Node2D, place: String) -> void:
	if room == null:
		return
	if place == "training" and R56Scope.millyard():  # the lead 17:30: the Mill Yard's pieces come with the lesson format (R56 TUTORIAL), not this row
		yard(room)


## The Mill Yard's pieces: drawings on T's nodes + a driver that answers R56Yard's signals. Returns the driver (null when no piece is found).
static func yard(room: Node2D) -> Node:
	var drv: _Driver = _Driver.new()
	drv.name = "R56AnimYard"
	drv.room = room
	for key: Variant in PIECES.keys():
		var piece: Node2D = room.find_child(String(key), true, false) as Node2D
		if piece != null:
			drv.add_piece(piece, String(key), PIECES[key] as Dictionary)
	if drv.pieces.is_empty():
		drv.free()
		return null
	room.add_child(drv)
	var yd: Node = room.find_child("R56Yard", true, false)
	if yd != null:
		if yd.has_signal(&"piece_struck"):
			yd.connect(&"piece_struck", drv.on_struck)
		if yd.has_signal(&"gate_opened"):
			yd.connect(&"gate_opened", drv.on_opened)
	last_driver = drv
	return drv


## A drawing's sidecar (<stem>.json: a rig's "pivot" = the rope's top under its beam, in the drawing's pixels), or {}.
static func meta(stem: String) -> Dictionary:
	var p: String = ART_DIR + stem + ".json"
	if not FileAccess.file_exists(p):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return v as Dictionary if v is Dictionary else {}


static func tex(stem: String) -> Texture2D:
	var p: String = ART_DIR + stem + ".png"
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


## The baked tilt of `stem` nearest `angle` (rad; + = swung to his right), or the upright drawing.
static func tilt_tex(stem: String, angle: float) -> Texture2D:
	var k: int = clampi(roundi(rad_to_deg(angle) / TILT_STEP_DEG), -TILT_MAX, TILT_MAX)
	if k != 0:
		var t: Texture2D = tex("%s_t%d" % [stem, k])
		if t != null:
			return t
	return tex(stem)


class _Piece extends RefCounted:
	var key: String = ""
	var node: Node2D = null
	var grey: Control = null
	var art: Sprite2D = null
	var states: Array[String] = []
	var react: String = ""
	var every: int = 1
	var state: int = 0
	var knock_f: int = -1
	var knock_dir: int = 1
	var base: Vector2 = Vector2.ZERO  ## the drawing's (or Grey's) rest position
	var bag: Node2D = null  ## the hanging bag's node (T's "Bag")
	var bag_stem: String = ""
	var bag_art: Sprite2D = null
	var bag_grey: Control = null
	var bag_rest: Vector2 = Vector2.ZERO
	var rope: _Rope = null
	var ang: float = 0.0  ## the wolf sack's own swing (rad)
	var ang_v: float = 0.0
	var hits: int = 0
	var fall: Array[String] = []  ## a barrier's fall: its cracked drawing turned about its right foot (RotSprite, offline), then flat
	var fall_f: int = -1
	var lie: bool = false  ## the last state lies on the ground from the standing drawing's right foot (it fell over to the right)
	var greys: Array[CanvasItem] = []  ## lane T's stand-ins (meta r56_grey: Grey, GreyOpen, Ring*, Frame*, Rope) hidden for good once the drawing is on


class _Rope extends Node2D:
	var a: Vector2 = Vector2.ZERO
	var b: Vector2 = Vector2.ZERO

	## A whole-pixel rope two pixels wide (a lit strand and an ink strand: it reads against the dusk sky and against the dark bank alike).
	func _draw() -> void:
		var p0: Vector2 = a.round()
		var p1: Vector2 = b.round()
		var n: int = int(maxf(absf(p1.x - p0.x), absf(p1.y - p0.y)))
		for i: int in n + 1:
			var t: float = float(i) / float(maxi(n, 1))
			var p: Vector2 = p0.lerp(p1, t).round()
			draw_rect(Rect2(p, Vector2.ONE), R56Anim.ROPE_LIT)
			draw_rect(Rect2(p + Vector2(1.0, 0.0), Vector2.ONE), R56Anim.ROPE_INK)


class _Driver extends Node2D:
	var room: Node2D = null
	var pieces: Dictionary = {}  ## key -> _Piece
	var struck_log: Array[String] = []  ## tests: "<piece>:<count>"

	func add_piece(n: Node2D, key: String, spec: Dictionary) -> void:
		var p: _Piece = _Piece.new()
		p.key = key
		p.node = n
		p.grey = n.get_node_or_null("Grey") as Control
		for s: Variant in spec.get("states", []) as Array:
			p.states.append(String(s))
		p.react = String(spec.get("react", ""))
		p.every = maxi(1, int(spec.get("every", 1)))
		for fs: Variant in spec.get("fall", []) as Array:
			p.fall.append(String(fs))
		p.lie = bool(spec.get("lie", false))
		var t: Texture2D = R56Anim.tex(p.states[0]) if not p.states.is_empty() else null
		if t != null:
			p.art = Sprite2D.new()
			p.art.name = "R56Art"
			p.art.centered = false
			p.art.texture = t
			p.art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			n.add_child(p.art)
			p.art.position = _seat(p.grey, t, false)
			var pv: Array = R56Anim.meta(p.states[0]).get("pivot", []) as Array
			if spec.has("bag") and pv.size() == 2:  # a rig's frame: the rope's top under its beam sits on the node's origin (T's pivot)
				p.art.position = Vector2(-float(pv[0]), -float(pv[1]))
			if bool(spec.get("behind", false)):  # the lead 17:20: what he walks past (a rig's legs, the post) is drawn behind him
				p.art.z_index = -1
			if p.grey != null:
				p.grey.visible = false
			_collect_greys(p, n)
		p.base = p.art.position if p.art != null else (p.grey.position if p.grey != null else Vector2.ZERO)
		if spec.has("bag"):
			p.bag = n.get_node_or_null("Bag") as Node2D
			p.bag_stem = String(spec["bag"])
			if p.bag != null:
				p.bag_rest = p.bag.position
				p.bag_grey = p.bag.get_node_or_null("Grey") as Control
				var bt: Texture2D = R56Anim.tex(p.bag_stem)
				if bt != null:
					p.bag_art = Sprite2D.new()
					p.bag_art.name = "R56Art"
					p.bag_art.centered = false
					p.bag_art.texture = bt
					p.bag_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
					p.bag.add_child(p.bag_art)
					p.bag_art.position = _knot_seat(p.bag_grey, bt)
					if p.bag_grey != null:
						p.bag_grey.visible = false
					_collect_greys(p, p.bag)
				p.rope = _Rope.new()
				p.rope.name = "R56Rope"
				n.add_child(p.rope)
				n.move_child(p.rope, p.bag.get_index())  # drawn before the bag: the bag hides the rope's knot
		pieces[key] = p

	## Every stand-in lane T marked (meta r56_grey, or a ColorRect named Grey*, Ring*, Frame*, Rope) under `n`: hidden now and kept hidden
	## (T shows GreyOpen when a gate opens; the drawing's open state replaces it).
	func _collect_greys(p: _Piece, n: Node) -> void:
		for c: Node in n.get_children():
			if not (c is CanvasItem) or c == p.art or c == p.bag_art or c == p.rope:
				continue
			var nm: String = String(c.name)
			if bool(c.get_meta(&"r56_grey", false)) or (c is ColorRect and (nm.begins_with("Grey") or nm.begins_with("Ring") or nm.begins_with("Frame") or nm == "Rope")):
				(c as CanvasItem).visible = false
				p.greys.append(c as CanvasItem)

	## Where a drawing sits so it covers Grey's footprint: bottom-centre on Grey's bottom-centre (ground pieces), top-centre on Grey's
	## top-centre (`hang`); with no Grey, bottom-centre on the node's origin (top-centre for a bag).
	func _seat(grey: Control, t: Texture2D, hang: bool) -> Vector2:
		var w: float = float(t.get_width())
		var h: float = float(t.get_height())
		if grey == null:
			return Vector2(-floorf(w * 0.5), 0.0 if hang else -h)
		var cx: float = grey.position.x + grey.size.x * 0.5
		if hang:
			return Vector2(roundf(cx - w * 0.5), grey.position.y)
		return Vector2(roundf(cx - w * 0.5), grey.position.y + grey.size.y - h)

	## A bag's drawing: its CENTRE is the rope's knot (tools/r56a/cut56.py pads every tilt round it), and the knot sits on the Bag node's
	## origin: lane T sets Bag.position = the rope's end every tick (T, 17:25), so Grey's box is not read.
	func _knot_seat(_grey: Control, t: Texture2D) -> Vector2:
		return -(Vector2(t.get_size()) * 0.5).floor()

	func _hero_x() -> float:
		var h: Variant = room.get("hero") if room != null else null
		return (h as Node2D).global_position.x if h is Node2D and is_instance_valid(h) else 0.0

	## R56Yard: a blow landed on `piece` (its count so far).
	func on_struck(piece: String, count: int) -> void:
		if struck_log.size() < 256:
			struck_log.append("%s:%d" % [piece, count])
		var p: _Piece = pieces.get(piece) as _Piece
		if p == null:
			return
		p.hits = count
		p.knock_dir = 1 if p.node.global_position.x >= _hero_x() else -1
		if p.react == "knock":
			p.knock_f = 0
		elif p.react == "swing":
			p.ang_v += WOLF_KICK * float(p.knock_dir)  # a kick from the air: the sack swings away from him
		for w: Variant in (R56Anim.PIECES.get(piece, {}) as Dictionary).get("with", []) as Array:
			var q: _Piece = pieces.get(String(w)) as _Piece
			if q != null and q.react == "knock":
				q.knock_dir = p.knock_dir
				q.knock_f = 0
		if p.states.size() > 2:  # the middle states step by the count; the last is gate_opened's
			_set_state(p, mini(count / p.every, p.states.size() - 2))

	## R56Yard: the gate `gate` opened (the barrier broke, the latch knocked open).
	func on_opened(gate: String) -> void:
		var p: _Piece = pieces.get(gate) as _Piece
		if p == null or p.states.size() < 2:
			return
		if not p.fall.is_empty() and p.art != null:  # it falls over (two baked in-betweens), then lies flat, with a puff of dust at its foot
			p.knock_f = -1
			p.fall_f = 0
			var foot: Vector2 = p.node.to_global(p.base + Vector2(float(p.art.texture.get_width()) * 0.5, float(p.art.texture.get_height())))
			if FxSpawner.has_fx(&"dust_land"):
				FxSpawner.spawn_in(get_tree(), &"dust_land", foot.round(), p.knock_dir, 0.0)
			return
		_set_state(p, p.states.size() - 1)

	func _set_state(p: _Piece, i: int) -> void:
		if i == p.state or i < 0 or i >= p.states.size():
			return
		p.state = i
		var t: Texture2D = R56Anim.tex(p.states[i])
		if p.art != null and t != null:
			p.art.texture = t
			p.base = _seat(p.grey, t, false)
			p.art.position = p.base

	func _physics_process(_d: float) -> void:
		for key: Variant in pieces.keys():
			var p: _Piece = pieces[key] as _Piece
			if not is_instance_valid(p.node):
				continue
			for g: CanvasItem in p.greys:
				if is_instance_valid(g) and g.visible:
					g.visible = false
			if p.fall_f >= 0:
				var k: int = p.fall_f / FALL_TICKS
				if k < p.fall.size():
					var ft: Texture2D = R56Anim.tex(p.fall[k])
					if ft != null:  # the canvas centre is the drawing's right foot: on the standing drawing's bottom-right corner
						var w0: float = float(R56Anim.tex(p.states[p.state]).get_width()) if R56Anim.tex(p.states[p.state]) != null else 0.0
						p.art.texture = ft
						p.art.position = p.base + Vector2(w0, float(R56Anim.tex(p.states[p.state]).get_height())) - (Vector2(ft.get_size()) * 0.5).floor()
					p.fall_f += 1
				else:
					p.fall_f = -1
					var stand: Texture2D = R56Anim.tex(p.states[p.state])
					var foot: Vector2 = p.base + (Vector2(stand.get_size()) if stand != null else Vector2.ZERO)
					_set_state(p, p.states.size() - 1)
					if p.lie and p.art != null:  # it lies where it fell: its near end on the right foot it turned about
						p.base = Vector2(foot.x, foot.y - float(p.art.texture.get_height()))
						p.art.position = p.base
			if p.knock_f >= 0:
				var dx: float = float(R56Anim.KNOCK[p.knock_f] * p.knock_dir)
				if p.art != null:
					p.art.position = p.base + Vector2(dx, 0.0)
				elif p.grey != null:
					p.grey.position = p.base + Vector2(dx, 0.0)
				p.knock_f += 1
				if p.knock_f >= R56Anim.KNOCK.size():
					p.knock_f = -1
			if p.bag != null and is_instance_valid(p.bag):
				if p.react == "swing":  # the wolf sack: its own damped swing (position only, rounded)
					p.ang_v += -0.0049 * sin(p.ang)
					p.ang_v *= 0.985
					p.ang += p.ang_v
					if absf(p.ang) > WOLF_MAX:  # it never swings into the gantry's posts: the far end of its swing, the rope taut
						p.ang = signf(p.ang) * WOLF_MAX
						p.ang_v = -p.ang_v * 0.3
					if absf(p.ang) < 0.004 and absf(p.ang_v) < 0.0008:
						p.ang = 0.0
						p.ang_v = 0.0
					var ln: float = p.bag_rest.length()
					p.bag.position = (Vector2(sin(p.ang), cos(p.ang)) * ln).round() if ln > 0.0 else p.bag_rest
				var ang: float = atan2(p.bag.position.x, p.bag.position.y)  # 0 = hanging straight down from the pivot (the node's origin)
				if p.bag_art != null:
					var bt: Texture2D = R56Anim.tilt_tex(p.bag_stem, ang)
					if bt != null and bt != p.bag_art.texture:
						p.bag_art.texture = bt
						p.bag_art.position = _knot_seat(p.bag_grey, bt)
				if p.rope != null:
					var top: Vector2 = p.bag.position
					if p.bag_art != null:
						top += p.bag_art.position + (Vector2(p.bag_art.texture.get_size()) * 0.5).floor()
					elif p.bag_grey != null:
						top += p.bag_grey.position + Vector2(roundf(p.bag_grey.size.x * 0.5), 0.0)
					p.rope.a = Vector2.ZERO
					p.rope.b = top
					p.rope.queue_redraw()

	## Tests: the drawn offset of a piece's drawing (or Grey) from its rest.
	func offset_of(key: String) -> Vector2:
		var p: _Piece = pieces.get(key) as _Piece
		if p == null:
			return Vector2.ZERO
		if p.art != null:
			return p.art.position - p.base
		if p.grey != null:
			return p.grey.position - p.base
		return Vector2.ZERO

	func state_of(key: String) -> int:
		var p: _Piece = pieces.get(key) as _Piece
		return p.state if p != null else -1

	func angle_of(key: String) -> float:
		var p: _Piece = pieces.get(key) as _Piece
		return p.ang if p != null else 0.0
