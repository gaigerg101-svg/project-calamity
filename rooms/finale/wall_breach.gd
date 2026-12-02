class_name BreachView
extends Node2D
## Run 16 C s4 (the lead: "the first puzzle-piece join GG will look for"): the ONE breach, seen face-on from both sides with ONE outline.
##   from inside the Hall   the back wall has a ragged hole at its east end, by the opening he walks through: the wall's picture is cut there
##                          (alpha 0), so the storm's sky and its rain, which are drawn behind the wall, show through it
##   from the Lip           the tower's outer face covers the Hall, with the same hole in it at the same place in the world: through it the
##                          dark Hall and its last lamp
## Which side shows depends on where he stands (east or west of the opening): the Hall is a cutaway while he is in it, a wall when he is not.
## Flat stone in the shell's own colours (ChamberDressing.StoneShell), whole pixels, no picture files. The old painted hole on the back wall
## (assets/finale/breach_hole.png) is no longer drawn: there is one breach.
## The file is wall_breach.gd, not breach_view.gd: tests/r15_b_debug_draw_test.gd takes any script whose file name holds "reach_view" for a debug overlay.

const TOP: int = 152  ## world y of the hole's first row
## Run 17 C (session 6, the lead: "the 8 px stair edge"): the hole's left edge on EVERY pixel row (ROW_H 1), from TOP down to the floor (world x).
## Its right edge is the east wall's inner face (FinaleRoom.BREACH). Built once from Run 16's 8 px keys (KEYS): interpolated, then broken
## stones of mixed sizes knocked out of it or left sticking into the hole, so the outline is ragged and irregular; both sides read it.
const ROW_H: int = 1
const KEYS: Array[int] = [1114, 1102, 1106, 1092, 1084, 1090, 1078, 1072, 1080, 1070, 1076, 1066, 1072, 1064, 1070, 1062, 1068, 1058, 1054]
const KEY_H: int = 8
static var LEFT: Array[int] = BreachView._build_left()


static func _build_left() -> Array[int]:
	var out: Array[int] = []
	var n: int = KEYS.size() * KEY_H
	for y: int in n:
		var f: float = float(y) / float(KEY_H) - 0.5
		var i: int = clampi(floori(f), 0, KEYS.size() - 1)
		var j: int = mini(i + 1, KEYS.size() - 1)
		var t: float = clampf(f - float(i), 0.0, 1.0)
		out.append(roundi(lerpf(float(KEYS[i]), float(KEYS[j]), t * t * (3.0 - 2.0 * t))))
	# broken stones: runs of 2-9 rows pushed in (a stone still in the wall) or out (a stone gone), by 2-7 px, plus a 1 px jitter
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1717
	var y2: int = 0
	while y2 < n:
		var run: int = rng.randi_range(2, 9)
		var dx: int = rng.randi_range(-7, 7) if rng.randf() < 0.6 else 0
		for k: int in run:
			if y2 + k < n:
				out[y2 + k] = clampi(out[y2 + k] + dx + rng.randi_range(-1, 1), 1048, 1130)
		y2 += run
	return out
const FACE_X0: float = 0.0  ## the outer face runs from the Hall's west shell ...
const FACE_Y0: float = -208.0  ## ... and from above the Hall's view down to the floor
const HYST: float = 6.0  ## px either side of the opening's outer edge before the side flips
const LAMP_AT: Vector2i = Vector2i(1104, 206)  ## where the Hall's last lamp shows through the hole from outside

var outside: bool = false  ## he stands outside: the tower's face shows (tests)
var lamp_on: bool = false  ## FinaleLight: the Hall still has a lamp lit
var lamp_col: Color = Color("8a4410")
var _wall: Sprite2D = null
var _whole: Texture2D = null
var _cut: Texture2D = null
var _hero: Node2D = null
var _stack: ArenaStack = null
var _rim: Rim = null
var _face: Face = null
var _lamp_key: String = ""


static func right() -> int:
	return int(FinaleRoom.BREACH.position.x)


static func floor_y() -> int:
	return TOP + LEFT.size() * ROW_H


static func min_x() -> int:
	var m: int = LEFT[0]
	for x: int in LEFT:
		m = mini(m, x)
	return m


## The hole's left edge at a world y; -1 above the hole or under the floor.
static func left_at(y: int) -> int:
	if y < TOP or y >= floor_y():
		return -1
	return LEFT[(y - TOP) / ROW_H]


static func has(p: Vector2i) -> bool:
	var l: int = left_at(p.y)
	return l >= 0 and p.x >= l and p.x < right()


## The wall's picture with the hole cut out of it (alpha 0 or 255). `origin` = the picture's top-left in world px.
static func cut(tex: Texture2D, origin: Vector2i) -> Texture2D:
	var img: Image = tex.get_image().duplicate() as Image  # a copy: the wall's own picture stays whole (the view from the Lip shows it)
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	for r: int in LEFT.size():
		var box: Rect2i = Rect2i(LEFT[r] - origin.x, TOP + r * ROW_H - origin.y, right() - LEFT[r], ROW_H).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		if box.has_area():
			img.fill_rect(box, Color(0.0, 0.0, 0.0, 0.0))
	return ImageTexture.create_from_image(img)


func setup(wall: Sprite2D, hero: Node2D, hall_stack: ArenaStack) -> void:
	_wall = wall
	_hero = hero
	_stack = hall_stack
	if _wall != null and _wall.texture != null:
		_whole = _wall.texture
		_cut = BreachView.cut(_whole, Vector2i(_wall.position))
	_rim = Rim.new()
	_rim.name = "Rim"
	_rim.z_as_relative = false
	_rim.z_index = -8  # on the wall, over the dressing (z -9), behind everything that moves
	add_child(_rim)
	_face = Face.new()
	_face.name = "Face"
	_face.owner_v = self
	_face.z_as_relative = false
	_face.z_index = -2  # over the Hall and its lamps, behind the fighters (Desire is z -1): they are outside when this shows
	add_child(_face)
	process_physics_priority = 115  # after the camera and the arena stacks
	_apply()


func _physics_process(_delta: float) -> void:
	if _hero != null and is_instance_valid(_hero):
		var edge: float = FinaleRoom.BREACH.end.x
		var was: bool = outside
		# Run 17 C (C2's held wide: the camera is outside while he is still in the Hall, and the cutaway Hall read as a stair of red bricks
		# and a blue box): the face shows when the VIEW is outside the Hall too (the Hall's view never reaches past its east wall)
		var cam: Camera2D = get_viewport().get_camera_2d() if is_inside_tree() else null
		var view_out: bool = cam != null and cam.get_screen_center_position().x - 320.0 > edge - 160.0
		# Run 19 C (the B2 critic: in t1's pan out through the window the Hall's picture ended in a hard edge with a black bar): during a
		# story beat the face shows as soon as the view's middle is within 100 px of the wall, so the pan meets the tower's outer face
		if cam != null and Beats.is_playing() and cam.get_screen_center_position().x > edge - 100.0:
			view_out = true
		if _hero.global_position.x > edge + HYST or view_out:
			outside = true
		elif _hero.global_position.x < edge - HYST:
			outside = false
		if outside != was:
			_apply()
	var key: String = "%s|%s" % [str(lamp_on), lamp_col.to_html(false)]
	if key != _lamp_key:
		_lamp_key = key
		if _face != null and outside:
			_face.queue_redraw()


func _apply() -> void:
	if _wall != null and _cut != null:
		_wall.texture = _whole if outside else _cut
	if _rim != null:
		_rim.visible = not outside
	if _face != null:
		_face.visible = outside
		_face.queue_redraw()
	if _stack != null and is_instance_valid(_stack):
		_stack.visible = not outside  # the Hall's plates and paintings are the Hall's inside: the face covers them
	# Run 17 C (session 6, the lead: "the dark patch under the hero outside the hole"): from outside, the Hall's floor picture and its
	# dark shell under the floor line are the tower's foot: its ashlar, not the Hall's polished black floor
	var room: Node = get_parent()
	var dr: Variant = room.get(&"dressing") if room != null else null
	if dr is ChamberDressing and (dr as ChamberDressing).art:
		var fs: Sprite2D = (dr as ChamberDressing).floor_sprite
		if fs != null and is_instance_valid(fs):
			fs.visible = not outside
		var st: Variant = room.get(&"stone")
		if st is ChamberDressing.StoneShell:
			(st as ChamberDressing.StoneShell).under_y = int(FinaleRoom.FLOOR_Y) if outside else ChamberDressing.StoneShell.UNDER_Y
			(st as ChamberDressing.StoneShell).queue_redraw()
		var fl: Node = room.get_node_or_null(^"FinaleLight")
		var wet: Variant = fl.get(&"_wet") if fl != null else null
		if wet is WetFloor:
			(wet as WetFloor).x_range.y = FinaleRoom.BREACH.position.x if outside else float(FinaleRoom.LIP_END)  # no Hall mirror out on the Lip


## The hole's broken edge: a lit pixel along every row's end, a darker one along every step. `lit` and `lo` are the two stone edge colours.
static func draw_edge(ci: CanvasItem, lit: Color, lo: Color) -> void:
	ci.draw_rect(Rect2(float(LEFT[0]), float(TOP - 1), float(right() - LEFT[0]), 1.0), lo)
	for r: int in LEFT.size():
		var y: float = float(TOP + r * ROW_H)
		ci.draw_rect(Rect2(float(LEFT[r] - 1), y, 1.0, float(ROW_H)), lit)
		if r > 0 and LEFT[r] != LEFT[r - 1]:
			var a: int = mini(LEFT[r], LEFT[r - 1])
			var b: int = maxi(LEFT[r], LEFT[r - 1])
			ci.draw_rect(Rect2(float(a - 1), y - (1.0 if LEFT[r] < LEFT[r - 1] else 0.0), float(b - a + 1), 1.0), lo)


## The hole's edge on the Hall's back wall (the inside view).
class Rim:
	extends Node2D

	func _draw() -> void:
		BreachView.draw_edge(self, ChamberDressing.StoneShell.EDGE, ChamberDressing.StoneShell.EDGE_LO)


## The tower's outer face over the Hall (the view from the Lip): the shell's stone, coursed like it, with the hole left open.
class Face:
	extends Node2D
	var owner_v: BreachView = null

	func _ready() -> void:
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # Run 17 C: the painted face tiles its ashlar

	func _draw() -> void:
		var fill: Color = ChamberDressing.StoneShell.FILL
		var joint: Color = ChamberDressing.StoneShell.JOINT
		var x0: float = BreachView.FACE_X0
		var x1: int = BreachView.right()
		var stone: Texture2D = LedgeSection.piece("wall") if LedgeSection.painted() else null
		if stone != null:
			# Run 17 C: with the painted Cloister the tower's face is its pale ashlar in shadow (16, 04), the same hole left open
			draw_texture_rect(stone, Rect2(x0, BreachView.FACE_Y0, float(x1) - x0, float(BreachView.floor_y()) - BreachView.FACE_Y0), true)
			# Run 19 C (the B3 joins pass): under the floor line the face goes on down, in shadow (the Hall's floor strip showed under it)
			draw_texture_rect(stone, Rect2(x0, float(BreachView.floor_y()), float(x1) - x0, 96.0), true, Color(0.62, 0.6, 0.7))
			# Run 20 lead (lane C's walk-out frame: "a flat dark slab with a maroon breach shape"): the hole shows the Hall's own masonry deep in
			# shadow (the tower's ashlar at a third of its light), not one flat colour. F2 WORLD > LIP ARCADE (OFF = Run 19's flat fill)
			var inner: bool = true
			for r: int in BreachView.LEFT.size():  # the ragged hole: the Hall's dark inside it
				var hr: Rect2 = Rect2(float(BreachView.LEFT[r]), float(BreachView.TOP + r * BreachView.ROW_H), float(x1 - BreachView.LEFT[r]), float(BreachView.ROW_H))
				if inner:
					draw_texture_rect(stone, hr, true, Color(0.3, 0.27, 0.36))
				else:
					draw_rect(hr, FinaleBackdrop.PLAIN_WALL)
			BreachView.draw_edge(self, ChamberDressing.StoneShell.EDGE, ChamberDressing.StoneShell.EDGE_LO)
			if inner:
				draw_texture_rect(stone, Rect2(FinaleRoom.BREACH.position, FinaleRoom.BREACH.size), true, Color(0.3, 0.27, 0.36))
			else:
				draw_rect(Rect2(FinaleRoom.BREACH.position, FinaleRoom.BREACH.size), FinaleBackdrop.PLAIN_WALL)
			if owner_v != null and owner_v.lamp_on:
				FinaleLight.draw_lamp(self, Vector2(BreachView.LAMP_AT), owner_v.lamp_col, true)
			return
		draw_rect(Rect2(x0, BreachView.FACE_Y0, float(x1) - x0, float(BreachView.TOP) - BreachView.FACE_Y0), fill)
		for r: int in BreachView.LEFT.size():
			draw_rect(Rect2(x0, float(BreachView.TOP + r * BreachView.ROW_H), float(BreachView.LEFT[r]) - x0, float(BreachView.ROW_H)), fill)
		var y: int = int(BreachView.FACE_Y0)
		while y < BreachView.floor_y():  # courses of 16 px, upright joints every 32 px, offset each course: the shell's own ashlar
			for half: int in 2:
				var yy: int = y + half * 8
				var l: int = BreachView.left_at(yy)
				var lim: int = x1 if l < 0 else l
				if half == 1:
					draw_rect(Rect2(x0, float(y + 15), float(lim) - x0, 1.0), joint)
				var vx: int = 8 if posmod(y / 16, 2) == 0 else 24
				while vx < lim:
					draw_rect(Rect2(float(vx), float(yy), 1.0, 8.0 if half == 0 else 7.0), joint)
					vx += 32
			y += 16
		BreachView.draw_edge(self, ChamberDressing.StoneShell.EDGE, ChamberDressing.StoneShell.EDGE_LO)
		# the opening itself, seen from outside: the Hall's dark, not the sky
		draw_rect(Rect2(FinaleRoom.BREACH.position, FinaleRoom.BREACH.size), FinaleBackdrop.PLAIN_WALL)
		if owner_v != null and owner_v.lamp_on:
			FinaleLight.draw_lamp(self, Vector2(BreachView.LAMP_AT), owner_v.lamp_col, true)
