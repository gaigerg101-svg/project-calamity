class_name StoryLines
extends Node2D
## Run 27 T: every story line on screen, one quiet in-world style (data/story/lines.json; GG and his partner rewrite the words there, no code).
##   * a character's line: short text just above the speaker (its say_at() anchor, or 56 px over its feet), cream with an ink shadow;
##   * Desire's line: one solid pale violet of its own (Run 29: the per-letter opal cycle read as debug text), never gold;
##   * no portrait, no box, no plate: words in the world (a 1 px ink outline so they read on any room), kept inside the screen;
##   * letters type in (one every 2 ticks), the line holds HOLD_BASE_S + HOLD_WORD_S a word, then is gone (whole, alpha 0 / 255);
##   * skippable: Jump, Attack or Interact finishes the typing, a second press ends the line.
## {name} = the name typed at BEGIN (Story.hero_name()). One line at a time: a new one replaces the one up.
##   StoryLines.say(id, speaker, hold_s)  StoryLines.text(id)  StoryLines.busy()  StoryLines.skip()

const DATA: String = "res://data/story/lines.json"
const TYPE_F: int = 2
const HOLD_BASE_S: float = 1.2
const HOLD_WORD_S: float = 0.25
const WRAP_W: float = 180.0
const ABOVE: float = 60.0  ## px over the speaker's feet when it has no say_at()
const DESIRE_ABOVE: float = 66.0  ## Desire's words: the box's bottom this far over his feet (S's pick figures reach 57 px)
const DESIRE_COL: Color = Color("8f80f0")  ## Run 30 (the lead: the pale violet read as white in a box): arcanum_3, a clear violet, no box  ## Run 29 D: Desire's voice: pale violet (arcanum_4), not the cream of the living, never gold, below danger
## Run 30 S (BEATS.md "Text on screen"): his own thoughts (who "mono"): a lighter grey-blue, no band, low under his feet, short.
const DESIRE_TOP: float = 56.0  ## Run 30 (BEATS.md text table): Desire's words in the upper third, centred, the same place every time
const MONO_COL: Color = Color("a8b6cc")
const MONO_BELOW: float = 10.0  ## px under his feet (the top of the words)
const SKIP_ACTIONS: Array[StringName] = [&"jump", &"attack_a", &"interact"]

static var _data: Dictionary = {}
static var current: StoryLines = null
static var said: Array[String] = []  ## every line id shown, in order (tests, the walk)
static var data_path: String = DATA  ## tests may point it at a fixture

var id: String = ""
var full: String = ""
var speaker: Node2D = null
var desire: bool = false
var mono: bool = false  ## Run 30 S: a thought
var shown: int = 0
var hold_f: int = 0
var f: int = 0
var _after: StoryLines = null  ## Run 32 S: the line still being read when this one was said (this one waits for it)
var typed_at: int = 0  ## Run 32 S: the tick its last letter showed (read_left)
var _rows: PackedStringArray = []
var voice: String = ""  ## Run 31 S: the blip voice (Blip.VOICES; "" = silent)
var letters: int = 0  ## Run 31 S: letters typed so far (no spaces or punctuation)
var _blip_player: AudioStreamPlayer = null
var _ended: bool = false
# R62T begin
var _r62_seen: bool = false  # Run 62 T (D1): drawn once (the line detector)
# R62T end

signal finished(id: String)


const EXTRA: Array[String] = ["res://data/story/wasteland.json", "res://data/story/lore.json"]  ## Run 31 S: lane W's lines (same schema; ids "wl_*"), merged in


static func data() -> Dictionary:
	if _data.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path)) if FileAccess.file_exists(data_path) else null
		_data = v as Dictionary if v is Dictionary else {}
		if data_path == DATA:
			for x: String in EXTRA:
				_merge(x)
	return _data


static func _merge(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (v is Dictionary) or not ((v as Dictionary).get("lines") is Dictionary):
		return
	if not (_data.get("lines") is Dictionary):
		_data["lines"] = {}
	var dst: Dictionary = _data["lines"] as Dictionary
	var src: Dictionary = (v as Dictionary)["lines"] as Dictionary
	for k: Variant in src:
		if not dst.has(k):
			dst[k] = src[k]


static func reload() -> void:
	_data = {}


static func lines() -> Dictionary:
	return data().get("lines", {}) as Dictionary


static func row(line_id: String) -> Dictionary:
	return lines().get(line_id, {}) as Dictionary


## The line's words with {name} filled.
static func text(line_id: String) -> String:
	var t: String = str(row(line_id).get("text", ""))
	return t.replace("{name}", Story.hero_name())


static func who(line_id: String) -> String:
	return str(row(line_id).get("who", ""))


## Run 32 S (GG 18 Nov: "moves and talks so weird"): `n` has the line on screen (a speaker stands still while it talks; meta
## "talk_walk" = true on the node lets a scene that needs it walk and talk).
static func speaking(n: Node) -> bool:
	if n == null or not busy() or bool(n.get_meta(&"talk_walk", false)):
		return false
	var l: StoryLines = current
	while l != null and is_instance_valid(l):
		if not l._ended and l.speaker == n:
			return true  # its line is up, or waiting behind it
		l = l._after
	return false


## Run 32 S (clean talk): the lines whose speaker (not him: his own thoughts and Desire's voice ride on him) moved more than 2 px while its
## words were on screen. Printed once per line as "STORY_WALKED <id>" so a reader walk's log shows it; tests read the list.
static var walked: Array[String] = []
var _walk_x0: float = NAN


func _watch_walk() -> void:
	if mono or desire or speaker == null or not is_instance_valid(speaker) or speaker is Hero or bool(speaker.get_meta(&"talk_walk", false)):
		return
	if is_nan(_walk_x0):
		_walk_x0 = speaker.global_position.x
	elif absf(speaker.global_position.x - _walk_x0) > 2.0 and not walked.has(id):
		walked.append(id)
		print("STORY_WALKED %s" % id)


## Run 32 S (one box at a time, never cut before it is read): the ticks the line on screen still needs before a reader is done with it
## (typing left + a short read of its words), 0 = none.
static func read_left() -> int:
	return current.read_left_f() if busy() else 0


func read_left_f() -> int:
	var read_f: int = TalkSpeed.read_f(int((READ_BASE_S + READ_WORD_S * float(full.split(" ", false).size())) * 60.0))
	if shown < full.length():
		return (full.length() - shown) * TYPE_F + read_f
	return maxi(0, read_f - (f - typed_at))


const READ_BASE_S: float = 0.6  ## Run 32 S: a reader's least look at a typed line before the next one may replace it
const READ_WORD_S: float = 0.2


static func busy() -> bool:
	return current != null and is_instance_valid(current) and not current._ended


## Run 28 O: the line in hand is fully typed (or there is none): a scene may close on it without cutting a word.
static func typed() -> bool:
	return not busy() or current.shown >= current.full.length()


static func skip() -> void:
	if busy():
		current._end()


## Shows line `line_id` by `speaker` (the hero for Desire's lines: beside his eye). hold_s < 0 = by its words. Returns the line (or null).
static func say(line_id: String, speaker_node: Node2D, hold_s: float = -1.0) -> StoryLines:
	# R62T begin
	if R62Lines.no_dialogue():
		R62Lines.held.append(line_id)  # Run 62 T (D1, STORY > R62 NO DIALOGUE): no line of talk is drawn; a scene's wait on it falls through
		return null
	# R62T end
	var t: String = text(line_id)
	if t == "" or speaker_node == null or not is_instance_valid(speaker_node) or not speaker_node.is_inside_tree():
		return null
	var prev: StoryLines = current if busy() else null
	if prev != null and prev._after != null and is_instance_valid(prev._after) and not prev._after._ended and not bool(row(line_id).get("cuts", false)):
		var shown_one: StoryLines = prev._after  # Run 32 S: at most one line waits: a newer one replaces a waiting one never shown (no stale pile-up)
		prev._end()
		prev = shown_one
	if prev != null and (bool(row(line_id).get("cuts", false)) or prev.read_left_f() <= 0):
		prev._end()  # read already (or a line that must cut in: the bridge's snap)
		prev = null
	var l: StoryLines = StoryLines.new()
	l.visible = prev == null
	l._after = prev  # Run 32 S: one box at a time, and never one cut before it is read: this one waits, hidden, until that one is read
	l.name = "StoryLine_" + line_id
	l.id = line_id
	l.full = t
	l.speaker = speaker_node
	l.desire = who(line_id) == "desire"
	l.mono = who(line_id) == "mono"
	l.voice = Blip.voice_for(row(line_id))  # Run 31 S: the speaker's blip
	l.from_above = str(row(line_id).get("off", "")) == "up" and StoryScene.leaves_on()
	if l.voice != "":
		l._blip_player = AudioStreamPlayer.new()
		l._blip_player.name = "Blip"
		l.add_child(l._blip_player)
	var words: int = t.split(" ", false).size()
	var hs: float = hold_s if hold_s >= 0.0 else HOLD_BASE_S + HOLD_WORD_S * float(words)
	l.hold_f = TalkSpeed.hold_f(int(hs * 60.0))  # Run 34 T: TEST MODE > TALK speeds (timing only; NORMAL = today)
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer_for(speaker_node).add_child(l)
	current = l
	said.append(line_id)
	l._rows = balanced(t)
	l._place()
	return l


## Rows that wrap on words and balance (no word left alone on the last row: the critic, Corvin's "say.").
static func balanced(t: String) -> PackedStringArray:
	var rows: PackedStringArray = UiStyle.wrap(t, WRAP_W)
	if rows.size() < 2:
		return rows
	var total: float = float(UiStyle.width(t))
	var w: float = ceilf(total / float(rows.size())) + 8.0
	for i: int in 24:
		var r2: PackedStringArray = UiStyle.wrap(t, w)
		if r2.size() <= rows.size():
			return r2
		w += 6.0
	return rows


## The words live on a screen-space layer of their own (LAYER, in the current scene): pixel text at its native size whatever the shot does
## (a cinema's instant 2x never scales them); they follow the speaker's point on screen.
const LAYER: int = 45  ## over the world and the cinema stages, under the HUD (50) and every card


static func layer_for(n: Node) -> CanvasLayer:
	var tree: SceneTree = n.get_tree()
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	var l: CanvasLayer = host.get_node_or_null(^"StoryLinesLayer") as CanvasLayer
	if l == null:
		l = CanvasLayer.new()
		l.name = "StoryLinesLayer"
		l.layer = LAYER
		host.add_child(l)
	return l


## A world point of the speaker's canvas, on screen.
func _screen(world: Vector2) -> Vector2:
	return speaker.get_global_transform_with_canvas() * (speaker.global_transform.affine_inverse() * world)


## The anchor on screen: Desire's by the hero's eye, a character's above the head.
func anchor() -> Vector2:
	if speaker == null or not is_instance_valid(speaker) or not speaker.is_inside_tree():
		return position
	if mono:  # under his feet, never over his face
		return _screen(speaker.global_position) + Vector2(0.0, MONO_BELOW)
	if desire:  # Run 27 (critic pass 3): above his head, centred on him, clear of anything at his height (the pick's figures: S)
		return _screen(speaker.global_position) + Vector2(0.0, -DESIRE_ABOVE)
	if speaker.has_method(&"say_at"):
		return _screen(speaker.call(&"say_at") as Vector2)
	return _screen(speaker.global_position) + Vector2(0.0, -ABOVE)


func _face() -> int:
	if speaker == null or not is_instance_valid(speaker):
		return 1
	var v: Variant = speaker.get(&"facing")
	return (1 if int(v) >= 0 else -1) if v != null else 1


func _physics_process(_d: float) -> void:
	if _ended:
		return
	if _after != null:
		if is_instance_valid(_after) and not _after._ended:
			if _after.read_left_f() > 0:
				visible = false
				return
			_after._end()
		_after = null
		visible = true
		_rows = balanced(full)
	f += 1
	_watch_walk()
	if shown < full.length():
		if TalkSpeed.instant():  # Run 34 T: TEST MODE > TALK INSTANT / AUTO: the whole line at once
			shown = full.length()
			typed_at = f
		elif f % TalkSpeed.type_f() == 0:
			shown += 1
			_blip_at(shown - 1)
			if shown >= full.length():
				typed_at = f
	else:
		hold_f -= 1
		if hold_f <= 0:
			_end()
			return
	# R59F begin
	if TalkKey.on():  # Run 59 F (N13): the talk key (interact as bound, or Enter) moves the line on; Space and attack do nothing to it
		InputSampler.r59f_line_f = Engine.get_physics_frames()  # the hero's sampler gives this line every Q press (no door, talk or trigger fires on it)
		if TalkKey.just_pressed() and f > 6:
			if shown < full.length():
				shown = full.length()
				typed_at = f
			else:
				_end()
				return
		_place()
		queue_redraw()
		return
	# R59F end
	for a: StringName in SKIP_ACTIONS:
		if InputMap.has_action(a) and Input.is_action_just_pressed(a) and f > 6:
			if shown < full.length():
				shown = full.length()
				typed_at = f
			else:
				_end()
				return
			break
	_place()
	queue_redraw()


## Run 31 S: the letter just typed blips every 3rd letter (Blip).
func _blip_at(i: int) -> void:
	if voice == "" or i < 0 or i >= full.length():
		return
	var ch: String = full[i]
	if not Blip.is_letter(ch):
		return
	letters += 1
	if Blip.wants(ch, letters):
		Blip.play(_blip_player, voice)


func _place() -> void:
	var a: Vector2 = anchor()
	var w: float = 0.0
	for r: String in _rows:
		w = maxf(w, float(UiStyle.width(r)))
	var h: float = float(_rows.size() * UiStyle.LINE)
	var dx: float = floorf(w * 0.5)
	var sp: Vector2 = a - Vector2(dx, 0.0 if mono else h)  # a thought hangs down from its anchor; speech stands up from it
	if desire and Story.route30():
		sp = Vector2(320.0 - dx, DESIRE_TOP)  # its voice has no place in the world: always the upper third, centred
	elif not mono and Story.route30():
		sp = _speech_spot(a, Vector2(w, h))
	if mono and sp.y + h > 350.0:  # (lane F: low on the screen his thought ran off the bottom) over his head instead
		sp.y = a.y - MONO_BELOW - 70.0 - h
	sp.x = clampf(sp.x, 4.0, 636.0 - w)  # kept inside the screen (4 px margin)
	sp.y = clampf(sp.y, 4.0, 356.0 - h)
	sp = _clear_of_caps(sp, Vector2(w, h))
	off_side = 0
	if not desire and not mono:
		off_side = -1 if a.x < 4.0 else (1 if a.x > 636.0 else 0)
		if off_side == 1:
			sp.x = minf(sp.x, 636.0 - w - 8.0)  # Run 32 S: room for the arrow inside the screen
		elif off_side == -1:
			sp.x = maxf(sp.x, 12.0)
	if from_above:  # Run 31 S: a voice from above the screen (Seren at the gorge's rim): top of the screen over his x, a mark pointing up
		sp = Vector2(clampf(a.x - dx, 4.0, 636.0 - w), 46.0)  # Run 34 lead: was 12: it sat on the HUD and typed over the area title ("THE ICHOR FOREST"); 46 is under both
		off_side = 2
	position = sp.round()
	box = Rect2(position, Vector2(w, h))


## Run 30 S (GG live, 20:50: a box far above and left of Seren; a box across three faces by the fire; a line jammed at the screen edge):
## speech sits just over the speaker's head, centred on it, and its bottom row stays there (it grows upward as rows type in). It never
## covers a figure's head (the speaker's or anyone's beside it: it rises over the tallest head under it), and it stays inside the screen.
const HEAD_GAP: float = 3.0
var box: Rect2 = Rect2()  ## tests: the whole box on screen
# R58F begin
const R58F_CAP_AFTER_F: int = 20  ## Run 58 F: the cap shows this many ticks after the last letter (a reader's moment first)


## Run 58 F: the skip cap shows (the row ON, outside the finale, the line typed and up a moment, not Desire's own voice in a fight).
func r58f_cap_on() -> bool:
	return R58Scope.flow() and not _ended and not _rows.is_empty() and shown >= full.length() and f - typed_at >= R58F_CAP_AFTER_F
# R58F end
var off_side: int = 0  ## -1 / 1: the speaker is off that edge (a small mark points to it); 2: from above the screen (Run 31)
var from_above: bool = false  ## Run 31 S: the line row's "off": "up" (a voice from over the screen's top edge)
var _figures: Array[Node2D] = []


func _speech_spot(a: Vector2, sz: Vector2) -> Vector2:
	var x: float = clampf(a.x - floorf(sz.x * 0.5), 4.0, 636.0 - sz.x)
	var bottom: float = a.y - HEAD_GAP
	for i: int in 3:
		var r: Rect2 = Rect2(x, bottom - sz.y, sz.x, sz.y).grow_individual(2.0, 2.0, 2.0, 2.0)
		for fr: Rect2 in figure_rects():
			if r.intersects(fr) and fr.position.y - HEAD_GAP < bottom:
				bottom = fr.position.y - HEAD_GAP
	return Vector2(x, bottom - sz.y)


## The screen rects of the figures in the scene (him, Seren, Corvin, the residents): a figure's top is its say_at() head, else 56 px over its feet.
func figure_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _figures.is_empty() and is_inside_tree() and speaker != null and is_instance_valid(speaker) and speaker.is_inside_tree():
		var host: Node = speaker  # the speaker's own scene (the room it stands in), not whatever else is in the tree
		while host.get_parent() != null and host.get_parent() != get_tree().root:
			host = host.get_parent()
		_collect(host)
	for n: Node2D in _figures:
		if not is_instance_valid(n) or not n.is_inside_tree() or not n.is_visible_in_tree():
			continue
		var feet: Vector2 = n.get_global_transform_with_canvas().origin
		var top: float = feet.y - 56.0
		if n.has_method(&"say_at"):
			var head: Vector2 = n.get_global_transform_with_canvas() * (n.global_transform.affine_inverse() * (n.call(&"say_at") as Vector2))
			top = minf(head.y, feet.y - 20.0)
		out.append(Rect2(feet.x - 12.0, top, 24.0, feet.y - top))
	return out


func _collect(n: Node) -> void:
	if n == null:
		return
	if n is Hero or n is SerenSpar or n is StoryNpc or (n is Node2D and n.has_method(&"say_at") and not (n is StoryLines)):
		_figures.append(n as Node2D)
		return
	for c: Node in n.get_children():
		_collect(c)


## Run 30 S (the lead: a key cap sat on a speech box): the words step below a visible key cap they would overlap (above it when there is
## no room below). The cap teaches a key: it never moves for words.
func _clear_of_caps(sp: Vector2, sz: Vector2) -> Vector2:
	if not is_inside_tree():
		return sp
	for n: Node in get_tree().get_nodes_in_group(&"key_cap"):
		var c: Control = n as Control
		if c == null or not c.is_visible_in_tree():
			continue
		var r: Rect2 = Rect2(c.position, Vector2(maxf(c.size.x, 1.0), 34.0)).grow(3.0)
		if not Rect2(sp, sz).intersects(r):
			continue
		if r.end.y + sz.y <= 356.0:
			sp.y = r.end.y
		else:
			sp.y = maxf(4.0, r.position.y - sz.y)
	return sp


func _end() -> void:
	if _ended:
		return
	_ended = true
	# R59F begin
	TalkKey.line_closed_frame = Engine.get_physics_frames()  # R59F: Run 59 F (N13): world readers of interact wait 6 ticks after a line closes
	if TalkKey.on():  # R59F
		InputSampler.r59f_line_f = Engine.get_physics_frames()
	# R59F end
	if current == self:
		current = null
	finished.emit(id)
	queue_free()


## Run 29 D: the words land whole (the typing clock is unchanged): a still never shows half a word (Run 28's stray "L" after
## "There you are." was the first letter of "Let" mid-type, seen in GG's screenshot).
func visible_chars() -> int:
	if shown >= full.length():
		return full.length()
	var cut: int = full.rfind(" ", shown)
	return maxi(cut, 0) if cut >= 0 else 0


## The rows with any letter typed (at least 1).
func visible_rows() -> int:
	var left: int = visible_chars()
	var n: int = 0
	for r: String in _rows:
		if left <= 0:
			break
		n += 1
		left -= r.length() + 1
	return maxi(n, 1)


## Run 31 S (the lead, GG's screenshots: a line starting read as a word and a black bar): the band behind a row grows a whole word at a
## time (to the end of the word being typed), never per letter. F2 STORY > R31 BAND BY WORD (ON). OFF = Run 30 (the row's full width).
const F2_BAND: StringName = &"r31s_band_words"


static func band_by_word() -> bool:
	if not F2Tunables.has(F2_BAND):
		F2Tunables.add_toggle("STORY", F2_BAND, "R31 BAND BY WORD", "ON (Run 31): the dark band behind spoken words grows a word at a time as they type (no empty black bar ahead of the words). OFF: Run 30 (the band is the whole row's width from the first letter)", true)
	return F2Tunables.get_b(F2_BAND, true)


## The end of the word that letter `n` of `row` is in (the whole row once typed). Pure (tests).
static func word_end(row: String, n: int) -> int:
	if n >= row.length():
		return row.length()
	if n > 0 and row[n - 1] == " ":
		return n - 1  # the word before is complete; the next has not begun
	var e: int = row.find(" ", n)
	return row.length() if e < 0 else e


func _draw() -> void:
	if _ended:
		return
	var left: int = visible_chars()
	# R62T begin
	if not _r62_seen and left > 0 and visible:
		_r62_seen = true  # Run 62 T (D1): the line detector counts this line once, when its first letter is drawn
		R62Lines.saw("hook" if id.begins_with("hook_") else ("desire" if desire else ("mono" if mono else "line")), id)
	# R62T end
	var y: float = 0.0
	if Story.route30() and not desire and not mono:
		y = float((_rows.size() - visible_rows()) * UiStyle.LINE)  # rows type in from the bottom row up: the words start just over the head
		if off_side == 2:
			y = 0.0  # Run 32 S: a voice from above types from the top row down, so its mark always sits on the words
		if off_side == 2 and left > 0:  # Run 31 S: from above: a mark over the box's middle, pointing up (Run 32 S: 7 px, on the words: it read as no speaker)
			var ux: float = floorf(box.size.x * 0.5)
			for i: int in 4:
				draw_rect(Rect2(ux - float(i) - 1.0, -7.0 + float(i), float(i) * 2.0 + 3.0, 1.0), UiStyle.INK)
				draw_rect(Rect2(ux - float(i), -6.0 + float(i), float(i) * 2.0 + 1.0, 1.0), UiStyle.CREAM)
			draw_rect(Rect2(ux - 4.0, -2.0, 9.0, 1.0), UiStyle.INK)
		elif off_side != 0 and left > 0:  # the speaker is past that edge: a mark points to it (Run 32 S: a 4 px arrow, it read as nothing)
			var my: float = float(_rows.size() * UiStyle.LINE) - 7.0
			for i: int in 4:
				var col_x: float = (-3.0 - float(i)) if off_side < 0 else (box.size.x + 3.0 + float(i))
				draw_rect(Rect2(col_x - 1.0 if off_side < 0 else col_x, my - 4.0 + float(i) - 1.0, 2.0, 9.0 - float(i) * 2.0 + 2.0), UiStyle.INK)
			for i: int in 4:
				var cx: float = (-3.0 - float(i)) if off_side < 0 else (box.size.x + 3.0 + float(i))
				draw_rect(Rect2(cx, my - 4.0 + float(i), 1.0, 9.0 - float(i) * 2.0), UiStyle.CREAM)
	for r: String in _rows:
		if left <= 0:
			break
		var part: String = r.substr(0, mini(left, r.length()))
		left -= r.length() + 1
		if Story.route28() and part != "" and not mono and not (desire and Story.route30()):  # the joins critic: a dark band behind the words so text never crosses a prop (solid, 1 px past each side)
			var bw: float = float(UiStyle.width(r if Story.route30() else part))  # R30: the row's whole width from its first letter (the box never jumps)
			if Story.route30() and band_by_word():
				bw = float(UiStyle.width(r.substr(0, word_end(r, part.length()))))  # Run 31 S: grows a whole word at a time (no word + black bar)
			draw_rect(Rect2(-3.0, y - 1.0, bw + 6.0, float(UiStyle.LINE) + (3.0 if Story.route30() else 1.0)), UiStyle.INK)
		if mono:
			UiStyle.text_outline(self, Vector2(0.0, y + float(UiStyle.BODY_ASCENT)), part, MONO_COL)
		elif desire:  # Run 29 D: Desire's words in ONE solid colour of its own (data/ui/text_family.json "desire"), never a per-letter cycle
			UiStyle.text_outline(self, Vector2(0.0, y + float(UiStyle.BODY_ASCENT)), part, DESIRE_COL)
		else:
			UiStyle.text_outline(self, Vector2(0.0, y + float(UiStyle.BODY_ASCENT)), part, UiStyle.CREAM)
		y += float(UiStyle.LINE)
	# R58F begin
	if r58f_cap_on():  # Run 58 F (FEEL > R58 FLOW; the slow player's film: "a fast reader cannot skip and waits: no skip cue"): once the line is typed, the jump key's cap after its last row says a press moves on (the skip the line always had: Jump, Attack or Interact)
		var last: String = _rows[_rows.size() - 1]
		var cap_x: float = float(UiStyle.width(last)) + 5.0
		var cap_y: float = y - float(UiStyle.LINE) + 1.0
		if off_side == 2:
			cap_y = float((_rows.size() - 1) * UiStyle.LINE) + 1.0
		UiStyle.key_line(self, Vector2(cap_x, cap_y), [[HeroHud.binding(TalkKey.action()), ""]])  # R59F: the talk key's cap with R59 TALK KEY ON (jump OFF)
	# R58F end


