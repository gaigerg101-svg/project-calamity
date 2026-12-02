class_name Talk
extends Node
## Run 30 lane S (GG note 3: "you can't talk to the residents"): talk to the town. Each resident (or a notice) holds 1-2 lines from
## data/story/lines.json; standing near one shows the interact key cap over its head (the opening's drawn cap, no word, no box), and a press
## says its next line (the last one again after that). The cap hides while a line is on screen. A walk's bot does not stop to talk: the first
## line is said as it passes (the Run 28 way), so the captures still read the town.
## Use: var t: Talk = Talk.attach(room, hero); t.add(node, ["town_v1", "town_v1b"]); the room's say(id, speaker) is called for each line.

const NEAR_PX: float = 30.0

var hero: Hero = null
var say: Callable = Callable()  ## say(id: String, speaker: Node2D)
var spots: Array[Dictionary] = []  ## {node, lines, i}
var said: Array[String] = []  ## tests
var cap: _TalkCap = null
var current: Node2D = null  ## the resident whose cap is up (tests)
var _last_tick: int = -1
var _mine: StoryLines = null  ## the line this Talk put on screen (a press ends only its own line)


static func attach(room: Node, h: Hero, say_fn: Callable) -> Talk:
	var t: Talk = Talk.new()
	t.name = "Talk"
	t.hero = h
	t.say = say_fn
	room.add_child(t)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "TalkLayer"
	layer.layer = 48
	t.add_child(layer)
	t.cap = _TalkCap.new()
	t.cap.name = "TalkCap"
	layer.add_child(t.cap)
	return t


func add(n: Node2D, lines: Array[String]) -> void:
	if n == null or lines.is_empty():
		return
	spots.append({"node": n, "lines": lines, "i": 0})


## Run 31 S (the town: the chalk drawing's Q cap beside a resident's): with two Talks in a room (the room's and the lore's), only the one
## whose spot is nearer to him shows its cap and answers Q.
func nearest_d() -> float:
	var s: Dictionary = nearest()
	if s.is_empty():
		return INF
	return absf((s["node"] as Node2D).global_position.x - hero.global_position.x)


func _outranked() -> bool:
	var p: Node = get_parent()
	if p == null:
		return false
	var mine: float = nearest_d()
	for c: Node in p.get_children():
		if c != self and c is Talk and (c as Talk).is_physics_processing():
			var d: float = (c as Talk).nearest_d()
			if d < mine or (d == mine and c.get_index() < get_index()):
				return true
	return false


func nearest() -> Dictionary:
	var best: Dictionary = {}
	var bd: float = NEAR_PX
	if hero == null or not is_instance_valid(hero):
		return best
	if spots.any(func(x: Dictionary) -> bool: return not is_instance_valid(x["node"])):
		var keep: Array[Dictionary] = []
		keep.assign(spots.filter(func(x: Dictionary) -> bool: return is_instance_valid(x["node"])))
		spots = keep  # Run 31 S: prune spots a streamed chunk freed
	for s: Dictionary in spots:
		var o: Variant = s["node"]
		if not is_instance_valid(o):
			continue  # Run 31 S: a streamed room (the Forest's chunks) freed the spot: never cast a freed object
		var n: Node2D = o as Node2D
		if n == null:
			continue
		var d: float = absf(n.global_position.x - hero.global_position.x)
		if d <= bd:
			bd = d
			best = s
	return best


## Says the spot's next line (the last one again once all are said).
func talk(s: Dictionary) -> void:
	var lines: Array = s["lines"] as Array
	var i: int = mini(int(s["i"]), lines.size() - 1)
	var id: String = String(lines[i])
	s["i"] = i + 1
	said.append(id)
	if say.is_valid():
		say.call(id, s["node"] as Node2D)
		_mine = StoryLines.current


func _physics_process(_d: float) -> void:
	# R62T begin
	if R62Lines.no_dialogue():
		cap.hide_cap()  # Run 62 T (D1, STORY > R62 NO DIALOGUE): no talk prompt, the talk key does nothing
		current = null
		return
	# R62T end
	var s: Dictionary = nearest()
	var busy: bool = StoryLines.busy()
	current = s.get("node", null) as Node2D if not s.is_empty() else null
	if Story.botting():
		var more: bool = int(s.get("i", 0)) == 0 or (Story.bot_reads_all and int(s.get("i", 0)) < (s.get("lines", []) as Array).size())
		if not s.is_empty() and more and not busy:
			talk(s)  # the walk reads the town as it passes (Run 31 S: the reader walk reads every line, as a person who talks to everyone)
		cap.hide_cap()
		return
	if s.is_empty() or _outranked():
		cap.hide_cap()
		return
	if busy:
		cap.hide_cap()  # (GG live: the Q cap sat on the portrait over a line) no cap while words are on screen; Q still answers
	else:
		cap.show_over(current)
	if hero.input.tick != _last_tick and hero.input.pressed(&"interact"):
		_last_tick = hero.input.tick
		if busy:
			# GG 18 Nov ("force her dialog and then also click Q on something else and then it does it"): a press while words are on screen
			# only ends a line this Talk started; it never starts a second one (that overlapped boxes and cut Seren's scripted lines).
			if StoryLines.current == _mine:
				StoryLines.skip()
			return
		talk(s)


## The interact cap over a resident's head (no word: the cap is the whole hint).
class _TalkCap extends OpeningKeyPrompt:
	func show_over(n: Node2D) -> void:
		if avoid == n and visible:
			return
		# R62T begin
		R62Lines.saw("talk_cap", String(n.name) if n != null else "?")  # Run 62 T (D1): the talk prompt drawn over a resident / lore spot
		# R62T end
		avoid = n
		lesson_id = "talk"
		glyphs.clear()
		glyphs.append(glyph(&"interact"))
		mouse_shown = false
		word = ""
		_w = _measure()
		visible = true
		_place()
		queue_redraw()

	func hide_cap() -> void:
		if visible:
			clear()
		avoid = null

	func _place() -> void:
		if avoid == null or not is_instance_valid(avoid):
			return
		var at: Vector2 = avoid.get_global_transform_with_canvas().origin
		position = Vector2(roundf(clampf(at.x - float(_w) * 0.5, 8.0, 632.0 - float(_w))), roundf(clampf(at.y - 48.0 - 26.0, 4.0, 324.0)))
		size = Vector2(float(_w), 20.0)
