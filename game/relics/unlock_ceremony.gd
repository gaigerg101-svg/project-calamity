class_name UnlockCeremony
extends Node
## The unlock ceremony (kickoff 6.1, night doc 9.2), built once for Bottled Sigh in the movement lab.
## Beats, all counted in 60 Hz physics frames from the touch (Bridge logs a "ceremony" event per beat, in order):
##   touch     f 0    the hero overlapped the shrine
##   hitstop   f 0    hero.add_hitstop(HITSTOP_F): the hero freezes (never Engine.time_scale)
##   burst     f 6    pixelfx gold-crack burst at the relic (Ichor ramp)
##   sting     f 12   a stinger from audio/stingers/
##   card      f 24   the name card "BOTTLED SIGH: jump again in the air" (pixel font, native size); input LOCKED
##   unlock    at the end of the card (auto at f 24 + CARD_F, or skip with attack/jump after SKIP_AFTER_F): the relic
##             turns on, input comes back
##   proving   one frame later: the ledge only the double jump reaches is "right there"
## Total 24 + 150 = 174 f = 2.9 s (< 4 s). Input is locked ONLY while the card is up. Skippable after 1 s.

signal beat(name: StringName)
signal finished

const INPUT_LOCK: StringName = &"ceremony"  ## this card's own lock on the hero's InputSampler (the F2 menu has another)
const HITSTOP_F: int = 9
const BURST_F: int = 6
const STING_F: int = 12
const CARD_AT_F: int = 24
const CARD_F: int = 150
const SKIP_AFTER_F: int = 60  ## the card must be up this long before attack/jump closes it
const STING_PATH: String = "res://audio/stingers/impactBell_heavy_001.ogg"
const FX_BURST: StringName = &"relic_unlock_burst"
const BEATS: Array[StringName] = [&"touch", &"hitstop", &"burst", &"sting", &"card", &"unlock", &"proving"]

var hero: Hero
var shrine: Shrine
var running: bool = false
var done: bool = false
var frame: int = -1
var card_visible: bool = false
var beats_seen: Array[StringName] = []
var started_tick: int = -1
var sting_plays: int = 0  ## times the stinger was started (a test reads it)

var _card: Control
var _layer: CanvasLayer
var _prev_skip: bool = false
var _player: AudioStreamPlayer
var _proving_f: int = -1
var _input_pending: bool = false  ## the card closed on a key that is still down: input waits for the release


func setup(h: Hero, s: Shrine, ui_parent: Node) -> void:
	hero = h
	shrine = s
	shrine.hero = h
	shrine.touched.connect(start)
	_layer = CanvasLayer.new()
	_layer.layer = 60
	_layer.name = "CeremonyCard"
	ui_parent.add_child(_layer)
	_card = _CardView.new()
	_card.visible = false
	_layer.add_child(_card)
	_player = AudioStreamPlayer.new()
	_player.name = "Sting"
	add_child(_player)
	if ResourceLoader.exists(STING_PATH):
		_player.stream = load(STING_PATH) as AudioStream


func start(_s: Shrine = null) -> void:
	if running:
		return
	running = true
	done = false
	_proving_f = -1
	frame = 0
	beats_seen.clear()
	started_tick = hero.tick
	_prev_skip = _skip_down()
	_beat(&"touch")
	_beat(&"hitstop")
	hero.add_hitstop(HITSTOP_F)


## Runs on the physics clock, not the hero's: it must keep counting while the hero is frozen by hit-stop.
func _physics_process(_delta: float) -> void:
	if _input_pending and not _skip_down():
		_input_pending = false
		hero.input.set_lock(INPUT_LOCK, false)
	if not running:
		return
	frame += 1
	if frame == BURST_F:
		_beat(&"burst")
		if FxSpawner.has_fx(FX_BURST):
			FxSpawner.spawn_in(get_tree(), FX_BURST, shrine.relic_world_pos(), hero.facing, 0.0)
	if frame == STING_F:
		_beat(&"sting")
		if _player.stream != null:
			_player.play()
			sting_plays += 1
	if frame == CARD_AT_F:
		_beat(&"card")
		_show_card()
	if card_visible:
		var held: bool = _skip_down()
		var pressed: bool = held and not _prev_skip
		_prev_skip = held
		var up_for: int = frame - CARD_AT_F
		if up_for >= CARD_F or (pressed and up_for >= SKIP_AFTER_F):
			_close_card()
	if frame == _proving_f and _proving_f >= 0:
		_beat(&"proving")
		running = false
		done = true
		finished.emit()


func _show_card() -> void:
	card_visible = true
	hero.input.set_lock(INPUT_LOCK, true)  # locked only while the card is up
	hero.velocity.x = 0.0
	var title: String = hero.relics.display_name(shrine.relic_id)
	(_card as _CardView).set_text(title, hero.relics.blurb(shrine.relic_id))
	if has_node(^"/root/Bridge"):
		get_node(^"/root/Bridge").call("event", &"ceremony", {"beat": "card_text", "text": "%s: %s" % [title, hero.relics.blurb(shrine.relic_id)], "cf": frame})
	_card.visible = true


func _close_card() -> void:
	card_visible = false
	_card.visible = false
	if _skip_down():
		_input_pending = true  # do not turn the skip key into a jump
	else:
		hero.input.set_lock(INPUT_LOCK, false)
	hero.relics.set_on(shrine.relic_id, true)
	SkillTree.unlock_relic(shrine.relic_id)  # Night 02 A2: the shrine also unlocks the skill that relic belongs to
	shrine.spend()
	_beat(&"unlock")
	_proving_f = frame + 1


func _skip_down() -> bool:
	# R59F begin
	if TalkKey.on():  # Run 59 F (N13): the hold is on the talk key (interact as bound, or Enter); Space and attack never skip
		return TalkKey.down()
	# R59F end
	return Input.is_action_pressed(&"jump") or Input.is_action_pressed(&"attack_a") or Input.is_action_pressed(&"attack_b")


func _beat(name_: StringName) -> void:
	beats_seen.append(name_)
	if has_node(^"/root/Bridge"):
		get_node(^"/root/Bridge").call("event", &"ceremony", {"beat": String(name_), "cf": frame})
	beat.emit(name_)


## Total frames from the touch to the unlock beat if nobody skips.
static func total_frames() -> int:
	return CARD_AT_F + CARD_F


class _CardView:
	extends Control
	## The name card: a dark band across the middle, a gold rule, the relic name in the pixel font (native size,
	## no scale) and its one-line promise under it. Drawn with 1 px rects and draw_string only.

	const INK: Color = Color("0b0912")
	const BAND: Color = Color("1a1526")  ## palette "night"
	const GOLD: Color = Color("ffc934")
	const GOLD_LOW: Color = Color("8a4410")
	const CREAM: Color = Color("f8f2e0")
	const SOFT: Color = Color("b5b4d0")
	const TITLE_SIZE: int = 16
	const LINE_SIZE: int = 16

	var title: String = ""
	var line: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func set_text(t: String, l: String) -> void:
		title = t
		line = l
		queue_redraw()

	func _draw() -> void:
		var font: Font = DamageNumber.pixel_font()
		var top: int = 128
		var h: int = 84
		draw_rect(Rect2(0, top, 640, h), INK)
		draw_rect(Rect2(0, top + 2, 640, h - 4), BAND)
		draw_rect(Rect2(0, top + 2, 640, 1), GOLD_LOW)
		draw_rect(Rect2(0, top + h - 3, 640, 1), GOLD_LOW)
		var tw: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
		var tx: int = int((640.0 - tw) * 0.5)
		draw_string(font, Vector2(tx + 1, top + 33), title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, INK)
		draw_string(font, Vector2(tx, top + 32), title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, GOLD)
		draw_rect(Rect2(tx, top + 38, int(tw), 1), GOLD_LOW)
		var text: String = line
		var lw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LINE_SIZE).x
		var lx: int = int((640.0 - lw) * 0.5)
		draw_string(font, Vector2(lx, top + 62), text, HORIZONTAL_ALIGNMENT_LEFT, -1, LINE_SIZE, CREAM)
