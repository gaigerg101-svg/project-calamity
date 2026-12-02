class_name BossNameCard
extends Control
## Run 16 lane D: a boss's NAME CARD, lower right (clear of the fight and of the bars), in the HUD's pixel style, nothing round.
##   * Two thin ivory rules run in from the right edge; a small wine lozenge closes their left end; the name arrives letter by letter, spaced wide,
##     in the body font at its native size; a stepped ink plate behind it so it reads on any sky. It leaves the way it came. Alpha is 0 or 255.
##   * Where it shows: (1) a beat's `card` step whose text is a boss's name (the entry scene, data/beats/finale_intro.json) is painted by this
##     class instead of the plain text card (BeatOverlay.card_painter); (2) on Events.boss_intro, when no beat showed that name in the last
##     RECENT_F ticks and the fight is not a retry, the bar's own node (BossBar adds one) plays it for CARD_F ticks.
## F2 BOSS FEEL > BOSS NAME CARD (ON). OFF: the plain text card, and nothing on boss_intro.

const ROW: StringName = &"r16d_name_card"
const RIGHT_X: int = 620  ## the right end of the name
const BASE_Y: int = 312  ## the name's baseline
const TRACK: int = 4  ## px between two letters
const RULE_F: int = 12  ## ticks the rules take to run in (and out)
const LETTER_F: int = 2  ## ticks between two letters
const CARD_F: int = 150  ## its life when Events.boss_intro plays it
const RECENT_F: int = 900  ## a beat's card of the same name this recently: boss_intro does not show it twice
const INK: Color = Color("0b0912")
const NIGHT: Color = Color("1a1526")
const IVORY: Color = Color("d9cbb0")
const CREAM: Color = Color("f8f2e0")
const WINE: Color = Color("7a2e3a")
const WINE_HI: Color = Color("9a1d3c")

static var names: Dictionary = {}  ## upper-case boss names this card paints (a BossBar adds its title)
static var last_beat_card: Dictionary = {}  ## name -> the physics tick a beat's card of it was last painted
static var paints: int = 0  ## calls that drew something (tests)
static var last_retry_frame: int = -100000  ## the physics frame of the last Events.finale_retry (a death or the phase starting again)
const RETRY_QUIET_F: int = 600  ## no card this long after a retry

var text: String = ""
var age: int = -1  ## -1: not playing
var shown: int = 0  ## times it played (tests)
var skipped_why: String = ""  ## why the last boss_intro did not play it (tests, the log)
var _jumped_in: bool = false  ## the room was loaded by a retry or a phase jump (sampled when this card was made)


static func register_f2() -> void:
	F2Tunables.add_toggle("BOSS FEEL", WIDE_ROW, "NAME CARD: WIDE BAR", "ON (Run 18): the name card is a wide thin ruled bar low and centred (mock-up 15's mood): the rules grow out from the middle with a lozenge at each end, the name spaced wide over it, letters from the middle out. OFF: Run 16's lower-right card", true)
	F2Tunables.add_toggle("BOSS FEEL", ROW, "BOSS NAME CARD", "ON (Run 16): a boss's name card, lower right: two ivory rules run in from the right, the name arrives letter by letter on a stepped ink plate. It also paints the entry scene's name card. OFF: the plain text card", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func add_name(n: String) -> void:
	if n != "":
		names[n.to_upper()] = true
	if not BeatOverlay.card_painter.is_valid():
		BeatOverlay.card_painter = BossNameCard.paint_beat_card


## BeatOverlay's hook: true when this class drew the card (a boss's name), false to let the plain card draw.
static func paint_beat_card(ci: CanvasItem, card_text: String, card_age: int, total: int) -> bool:
	if not on() or not names.has(card_text.to_upper()):
		return false
	last_beat_card[card_text.to_upper()] = Engine.get_physics_frames()
	paint(ci, card_text.to_upper(), card_age, total)
	return true


## The name in the card's lettering (the body font, spaced TRACK px), centred on `cx`, its capitals' top at `top`: the card and the boss bar
## write a boss's name the same way (the Build 2 critic: two different fonts).
static func spaced(ci: CanvasItem, cx: float, top: float, s: String, col: Color) -> void:
	var x: int = roundi(cx) - name_width(s) / 2
	for i: int in s.length():
		UiStyle.text(ci, Vector2(float(x), top), s[i], col)
		x += UiStyle.width(s[i]) + TRACK


## The width of the spaced name, px.
static func name_width(s: String) -> int:
	var w: int = 0
	for i: int in s.length():
		w += UiStyle.width(s[i]) + (TRACK if i < s.length() - 1 else 0)
	return w


## How many letters are up at `card_age` of `total` ticks (they leave together, with the rules).
static func letters_at(s: String, card_age: int, total: int) -> int:
	if card_age < RULE_F / 2 or card_age >= total - RULE_F / 2:
		return 0
	return clampi((card_age - RULE_F / 2) / LETTER_F + 1, 0, s.length())


## The rules' length at `card_age`: they run in over RULE_F ticks and out over the last RULE_F.
static func rule_len(full: int, card_age: int, total: int) -> int:
	var k_in: float = clampf(float(card_age + 1) / float(RULE_F), 0.0, 1.0)
	var k_out: float = clampf(float(total - card_age) / float(RULE_F), 0.0, 1.0)
	return roundi(float(full) * minf(k_in, k_out))


## Run 18 B (brief: "Desire's name card becomes mock-up 15's wide bar", mood only): F2 BOSS FEEL > NAME CARD: WIDE BAR (ON). The name,
## spaced wide, centred over a long thin ruled bar low on the screen: two ivory rules with a wine line between them grow out from the
## middle, a lozenge finial with a spur closes each end, the letters arrive from the middle outward, a stepped ink band behind keeps it
## readable on any sky. Whole pixels, opaque colours, it leaves the way it came. OFF: Run 16's lower-right card.
const WIDE_ROW: StringName = &"r18b_name_wide"
const WIDE_HALF: int = 236  ## half the bar's full length (the screen's middle +- this)
const WIDE_Y: int = 322  ## the bar's middle row
const WIDE_TRACK: int = 7  ## px between two letters of the wide card


static func wide_on() -> bool:
	return F2Tunables.get_b(WIDE_ROW, true)


static func wide_width(s: String) -> int:
	var w: int = 0
	for i: int in s.length():
		w += UiStyle.width(s[i]) + (WIDE_TRACK if i < s.length() - 1 else 0)
	return w


static func paint_wide(ci: CanvasItem, s: String, card_age: int, total: int) -> void:
	var half: int = rule_len(WIDE_HALF, card_age, total)
	if half <= 0:
		return
	var cx: int = 320
	var y: int = WIDE_Y
	var nw: int = wide_width(s)
	var name_top: int = y - 6 - UiStyle.BODY_ASCENT - 6
	# the ink behind it: a thin band under the rules, and a plate only as wide as the name (stepped ends), so it reads on any sky
	ci.draw_rect(Rect2(cx - half - 1, y - 3, half * 2 + 2, 7), INK)
	var pw: int = mini(nw / 2 + 10, half)
	ci.draw_rect(Rect2(cx - pw, name_top - 3, pw * 2, y - 3 - (name_top - 3)), INK)
	ci.draw_rect(Rect2(cx - pw - 2, name_top, 2, y - 3 - name_top), INK)
	ci.draw_rect(Rect2(cx + pw, name_top, 2, y - 3 - name_top), INK)
	# the rules: ivory over and under, the wine line between
	ci.draw_rect(Rect2(cx - half, y - 2, half * 2, 1), IVORY)
	ci.draw_rect(Rect2(cx - half, y, half * 2, 1), WINE_HI)
	ci.draw_rect(Rect2(cx - half, y + 2, half * 2, 1), IVORY)
	if half >= WIDE_HALF:  # home: a lozenge finial with a spur at each end (rows 1, 3, 5, 3, 1)
		for side: int in [-1, 1]:
			var fx: int = cx + side * (WIDE_HALF + 4)
			for r: int in 5:
				var hw: int = 2 - absi(r - 2)
				ci.draw_rect(Rect2(fx - hw, y - 2 + r, hw * 2 + 1, 1), IVORY if r != 2 else CREAM)
			ci.draw_rect(Rect2(fx + (3 if side > 0 else -5), y, 3, 1), IVORY)  # the spur, outward
	# the letters: from the middle outward, as many as are up
	var n: int = letters_at(s, card_age, total)
	var x: int = cx - nw / 2
	var mid: float = float(s.length() - 1) * 0.5
	for i: int in s.length():
		var rank: int = int(absf(float(i) - mid) * 2.0)  # 0 for the middle letter(s)
		if rank < n * 2 - 1 and x >= cx - half and x + UiStyle.width(s[i]) <= cx + half:
			UiStyle.text(ci, Vector2(float(x), float(name_top)), s[i], CREAM)
		x += UiStyle.width(s[i]) + WIDE_TRACK
	paints += 1


static func paint(ci: CanvasItem, s: String, card_age: int, total: int) -> void:
	if card_age < 0 or card_age >= total:
		return
	if wide_on():
		if (card_age < 4 and card_age % 2 == 1) or (card_age >= total - 4 and card_age % 2 == 0):
			return  # a 2-tick flicker in and out, never a fade
		paint_wide(ci, s, card_age, total)
		return
	if (card_age < 4 and card_age % 2 == 1) or (card_age >= total - 4 and card_age % 2 == 0):
		return  # a 2-tick flicker in and out, never a fade
	var nw: int = name_width(s)
	var x0: int = RIGHT_X - nw
	var right: int = 640  # pass 2: the plate runs in from the screen's own edge (it stopped 14 px short and read as cut off)
	var full: int = right - x0 + 16  # the rules reach 16 px past the name's first letter
	var len_px: int = rule_len(full, card_age, total)
	if len_px <= 0:
		return
	var top: int = BASE_Y - 15
	var bot: int = BASE_Y + 7
	var left: int = right - len_px
	# the plate: ink, its left end stepped in three (a chevron of whole pixels), a night core line under the name
	ci.draw_rect(Rect2(left + 4, top, len_px - 4, bot - top + 1), INK)
	ci.draw_rect(Rect2(left + 2, top + 3, 2, bot - top - 5), INK)
	ci.draw_rect(Rect2(left, top + 6, 2, bot - top - 11), INK)
	ci.draw_rect(Rect2(left + 4, top + 2, len_px - 4, 1), IVORY)
	ci.draw_rect(Rect2(left + 4, bot - 2, len_px - 4, 1), IVORY)
	ci.draw_rect(Rect2(left + 6, bot, maxi(0, len_px - 12), 1), NIGHT)
	if len_px >= full:  # the rules are home: the lozenge closes their left end (rows 1, 3, 5, 3, 1)
		var cx: int = x0 - 9
		var cy: int = BASE_Y - 4
		for r: int in 5:
			var half: int = 2 - absi(r - 2)
			ci.draw_rect(Rect2(cx - half, cy - 2 + r, half * 2 + 1, 1), WINE_HI if r < 2 else WINE)
	var n: int = letters_at(s, card_age, total)
	var x: int = x0
	for i: int in s.length():
		if i < n and x >= left + 6:  # pass 2: a letter the plate no longer covers is gone with it (on the way out a "D" hung off its end)
			UiStyle.text(ci, Vector2(float(x), float(BASE_Y - UiStyle.BODY_ASCENT)), s[i], CREAM)
		x += UiStyle.width(s[i]) + TRACK
	paints += 1


func _ready() -> void:
	register_f2()
	name = "BossNameCard"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	Events.boss_intro.connect(_on_boss_intro)
	Events.finale_retry.connect(_on_finale_retry)
	_jumped_in = FinaleRoom.skip_beats or FinaleRoom.retry_pending


func _exit_tree() -> void:
	if Events.boss_intro.is_connected(_on_boss_intro):
		Events.boss_intro.disconnect(_on_boss_intro)
	if Events.finale_retry.is_connected(_on_finale_retry):
		Events.finale_retry.disconnect(_on_finale_retry)


## A real death and lane A's retry (tools/r16d/death_check.tscn caught the card playing again on the retry: the room has cleared its own
## retry flags by the time the fight starts, so the signal itself is remembered).
func _on_finale_retry(_phase: StringName, _ready_now: bool) -> void:
	last_retry_frame = Engine.get_physics_frames()


func _on_boss_intro(_boss: Node, display_name: String) -> void:
	var n: String = display_name.to_upper()
	add_name(n)
	skipped_why = ""
	if not on():
		skipped_why = "off"
	elif FinaleRoom.skip_beats or FinaleRoom.retry_pending or _jumped_in or Engine.get_physics_frames() - last_retry_frame < RETRY_QUIET_F:
		skipped_why = "retry"  # straight back in: no card on a retry or a phase jump
	elif last_beat_card.has(n) and Engine.get_physics_frames() - int(last_beat_card[n]) < RECENT_F:
		skipped_why = "the entry scene showed it"
	if skipped_why != "":
		return
	text = n
	age = 0
	shown += 1
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if age < 0:
		return
	age += 1
	if age >= CARD_F:
		age = -1
	queue_redraw()


func _draw() -> void:
	if age >= 0:
		paint(self, text, age, CARD_F)
