extends Node2D
## Run 28 W: after the Forest, until the Village exists: "Cairnspire" on black in the story card's style (rooms/story/card.gd: m5x7 at its
## native 16, cream with an ink shadow, a short steel rule drawing out from the middle; letters in one by one, the card stands, letters out
## from the right). The ink from the Forest opens on it; it closes into the Yard (ForestRoute.after_card). About 3 s; any key after 1 s.
## Run 42 L (the lead's polish item, "read as an arrival"; F2 LIGHT > R42 PLACE LIGHTS): with the row ON the card opens on the academy itself, across the dark: the kept picture of Cairnspire on its
## crag (art/story/cairnspire_card.png, tools/r42l/card_art.py: Run 27's own generation, dimmed, a moon rim), its windows lit, three flat bands of dusk behind it, a few flakes drifting down
## from the Snow; the line sits on the left, the rule drawing out under it. OFF = Run 28's black card exactly.

const LINE_ID: String = "card_cairnspire"  ## data/story/lines.json (lane O's file)
const FALLBACK: String = "Cairnspire"
const HOLD_F: int = 120
# R62T begin
var _r62_min_f: int = 0  ## Run 62 T (D2): the least ticks the card stands (the area title reads over it, then the moves given)
var _r62_given_at: int = 0  ## the tick the moves given show (after the title has gone)
const R62_GIVEN_F: int = 150  ## 2.5 s for the moves given
const R62_GIVEN_Y: float = 150.0


## The moves given (R60Frame.missing_moves: true gifts, Kit.unlock_rest in _ready), centred, one a line, after the area title has gone.
func _r62_draw_given() -> void:
	if r60_given.is_empty() or f < _r62_given_at:
		return
	var k: int = mini(r60_given.size(), (f - _r62_given_at) / 6 + 1)  # one line every 6 ticks
	for i: int in k:
		UiStyle.text_mid(_face, Vector2(320.0, R62_GIVEN_Y + float(i) * 14.0), r60_given[i], UiStyle.CREAM)
# R62T end
const IN_F: int = 2
const OUT_F: int = 1
const ART: String = "res://art/story/cairnspire_card.png"
const ART_X: int = 250
const ART_Y: int = 40
const TEXT_X: int = 44
const DUSK: Array = [[130, "1d1b29"], [236, "2a2230"], [300, "383345"]]  ## flat bands, each over the last (top to foot): y from, palette colour
const FLAKES: int = 26
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

var text: String = FALLBACK
var f: int = 0
var done: bool = false
var _done_f: int = 0
var _face: Control = null
var arrival: bool = false  ## tests: the academy picture is on
var academy: Sprite2D = null
# R60F begin
var r60_given: Array[String] = []  ## Run 60 F (U8): the moves the card gives, "<key cap>  <word>" (tests read it)
# R60F end
# R58F begin
var _r58f_held: int = 0  ## Run 58 F: ticks the skip key has been held (SkipHold)
var _r58f_armed: bool = false
# R58F end


func _ready() -> void:
	# R60F begin
	if R60Scope.frame():  # Run 60 F (U8): what "weeks of training" gives is listed on the card (the moves he did not have), not a silent black card
		r60_given = R60Frame.missing_moves()
	# R60F end
	Kit.unlock_rest()  # Run 30 (GG decision 2): the card to Cairnspire = "weeks of training": the rest of the kit the finale is tuned for
	ForestRoute.warm_yard()
	var t: String = StoryLines.text(LINE_ID)
	text = t if t != "" else FALLBACK
	# R62T begin
	if R62Lines.no_dialogue():
		text = ""  # Run 62 T (D1, STORY > R62 NO DIALOGUE): no story time on the card ("Six weeks later"); the moves listed stay (UI words)
	if R62Titles.on():
		_r62_given_at = R62Titles.DELAY_F + R62Titles.IN_F + R62Titles.HOLD_F + R62Titles.OUT_F + 6  # Run 62 T (D2): the card stands while CAIRNSPIRE reads,
		_r62_min_f = _r62_given_at + (R62_GIVEN_F if not r60_given.is_empty() else 0)  # then the moves given (a real gift: Kit.unlock_rest above), one idea a screen
	# R62T end
	var l: CanvasLayer = CanvasLayer.new()
	l.layer = 10
	add_child(l)
	var black: ColorRect = ColorRect.new()
	black.color = UiStyle.INK
	black.size = Vector2(640.0, 360.0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_child(black)
	arrival = PlaceLights.on() and ResourceLoader.exists(ART)
	if arrival:
		var dusk: Control = Control.new()
		dusk.size = Vector2(640.0, 360.0)
		dusk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dusk.draw.connect(_draw_dusk.bind(dusk))
		l.add_child(dusk)
		# R56P begin
		if R56Scope.assets() and ResourceLoader.exists("res://art/story/r56p/cairnspire_sky_r56p.png"):  # Run 56 lane P (F2 WORLD > R56 ASSET POLISH): a painted night of mist and far ridges instead of three flat bands
			var sky: Sprite2D = Sprite2D.new()
			sky.name = "R56P_Sky"
			sky.texture = load("res://art/story/r56p/cairnspire_sky_r56p.png") as Texture2D
			sky.centered = false
			sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			l.add_child(sky)
			dusk.visible = false
		# R56P end
		academy = Sprite2D.new()
		academy.name = "Academy"
		academy.texture = load(ART) as Texture2D
		academy.centered = false
		academy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		academy.position = Vector2(float(ART_X), float(ART_Y))
		l.add_child(academy)
	_face = Control.new()
	_face.size = Vector2(640.0, 360.0)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.draw.connect(_draw_face)
	l.add_child(_face)


func shown() -> int:
	var n: int = text.length()
	if done:
		return maxi(0, n - (f - _done_f) / OUT_F)
	if f < n * IN_F:
		return f / IN_F
	if f < n * IN_F + HOLD_F:
		return n
	return maxi(0, n - (f - n * IN_F - HOLD_F) / OUT_F)


func _physics_process(_d: float) -> void:
	f += 1
	_face.queue_redraw()
	var key: bool = f > 60 and (Input.is_action_just_pressed(&"jump") or Input.is_action_just_pressed(&"attack_a") or Input.is_action_just_pressed(&"pause"))
	# R59F begin
	if TalkKey.on():  # Run 59 F (N13): the card moves on with the talk key (interact as bound, or Enter) or Esc; Space and attack do nothing
		key = f > 60 and (TalkKey.just_pressed() or Input.is_action_just_pressed(&"pause"))
	# R59F end
	# R58F begin
	if R58Scope.flow() and not done and f > SkipHold.HOLD_F / 3:  # Run 58 F: the card skips by a hold from its first moments, and says so (the key cap and HOLD, bottom right)
		SkipHold.offer()
		_r58f_held = SkipHold.advance(_r58f_held, SkipHold.keys_down() and _r58f_armed)
		_r58f_armed = _r58f_armed or not SkipHold.keys_down()  # a key held from before the card never counts
		key = key or SkipHold.done(_r58f_held)
	# R58F end
	# R62T begin
	if not done and ((f >= text.length() * IN_F + HOLD_F and f >= _r62_min_f) or key):  # _r62_min_f: 0 with WORLD > R62 TITLES OFF
	# R62T end
		done = true
		_done_f = f
		if ForestRoute.scene_handler.is_valid():
			ForestRoute.after_card(get_tree())
			return
		StoryInk.close(get_tree(), maxi(12, text.length() * OUT_F), func() -> void: ForestRoute.after_card(get_tree()), 40)


func _draw_dusk(c: Control) -> void:
	for i: int in DUSK.size():  # flat bands, each over the last (top to foot); each edge a 3-row ordered dither (4 x 4 Bayer) up into the band above: no hard stripe
		var ba: Array = DUSK[i] as Array
		var y0: int = int(ba[0])
		var col: Color = Color(str(ba[1]))
		if i > 0:
			for r: int in 3:
				for x: int in 640:
					if BAYER[((y0 - 3 + r) & 3) * 4 + (x & 3)] < (r + 1) * 4:
						c.draw_rect(Rect2(float(x), float(y0 - 3 + r), 1.0, 1.0), col)
		c.draw_rect(Rect2(0.0, float(y0), 640.0, 360.0 - float(y0)), col)


## A few flakes still drifting down from the Snow: whole pixels, 1 px, the card's SOFT colour, a slow fall that leans a little (no translucency).
func _draw_flakes() -> void:
	for i: int in FLAKES:
		var sx: int = (i * 97 + 31) % 640
		var sy: int = (i * 53 + 17) % 360
		var spd: float = 0.35 + float(i % 4) * 0.12
		var x: int = (sx + int(float(f) * 0.12 * (0.6 + float(i % 3) * 0.2))) % 640
		var y: int = (sy + int(float(f) * spd)) % 360
		_face.draw_rect(Rect2(float(x), float(y), 1.0, 1.0), UiStyle.SOFT)


func _draw_face() -> void:
	if arrival:
		_draw_flakes()
	# R62T begin
	if R62Titles.on():
		_r62_draw_given()  # Run 62 T (D2): the area title names the place; the card shows only what is given, after it
		return
	# R62T end
	var n: int = shown()
	if n <= 0:
		return
	# R60F begin
	if not r60_given.is_empty():  # Run 60 F (U8): the moves given, one per line under the rule, while the name stands
		for i: int in r60_given.size():
			var gy: float = 172.0 + 28.0 + float(i) * 12.0
			if arrival:
				UiStyle.text(_face, Vector2(float(TEXT_X), gy), r60_given[i], UiStyle.SOFT)
			else:
				UiStyle.text_mid(_face, Vector2(320.0, gy), r60_given[i], UiStyle.SOFT)
	# R60F end
	var font: Font = DamageNumber.pixel_font()
	var w: int = UiStyle.width(text, font, UiStyle.TITLE_SIZE)
	var x0: int = 320 - w / 2
	var y: int = 172
	if arrival:  # the line on the left, the academy across the dark: the rule draws out under it from the left
		x0 = TEXT_X
		UiStyle.text(_face, Vector2(x0, y), text.substr(0, n), UiStyle.CREAM, true, font, UiStyle.TITLE_SIZE)
		var run: int = mini(w + 6, f * 3)
		if f >= text.length() * IN_F + HOLD_F:
			run = mini(run, n * (w + 6) / maxi(1, text.length()))
		_face.draw_rect(Rect2(x0 - 3, y + 14, run, 1), UiStyle.SOFT)
		return
	UiStyle.text(_face, Vector2(x0, y), text.substr(0, n), UiStyle.CREAM, true, font, UiStyle.TITLE_SIZE)
	var half: int = mini(w / 2 + 6, f * 3)
	if f >= text.length() * IN_F + HOLD_F:
		half = mini(half, n * (w / 2 + 6) / maxi(1, text.length()))
	_face.draw_rect(Rect2(320 - half, y + 14, half * 2, 1), UiStyle.SOFT)
