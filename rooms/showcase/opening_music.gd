class_name OpeningMusic
extends Node
## Run 19 lane C (GG's docs/design/MUSIC_PLAN.md: the main motif is first heard in the first fall): OPENING plays the Lullaby. Attached to
## the opening (rooms/finale/opening.gd). It reads the opening's stage:
##   open .. reach   the Lullaby from its intro (it flows into the rise and A, which loops on bars)
##   between         "it reaches... and there is nothing": the hand closing = near-silence on the next downbeat (cue hand_close)
##   catch           the catch lands on the Lullaby's first big hit (cue hand_catch: A's first beat, 0:09.31)
## F2 MUSIC > FINALE FOLLOWS THE FIGHT turns it off with the finale's music. When the title's OPENING started it, 8 s after the end card
## the game goes back to the title.

var room: Node = null
var log: Array[String] = []
var _started: bool = false
var _closed: bool = false
var _caught: bool = false
var over_f: int = 0  ## ticks the opening's end card has stood
const BACK_TO_TITLE_F: int = 480  ## Run 19 C: the title's OPENING goes back to the title 8 s after its end card


static func attach(r: Node) -> OpeningMusic:
	BeginRun.register_f2()
	var m: OpeningMusic = OpeningMusic.new()
	m.name = "OpeningMusic"
	m.room = r
	m.process_mode = Node.PROCESS_MODE_ALWAYS
	m.add_to_group(Music.OWNER_GROUP)
	r.add_child(m)
	return m


func _physics_process(_delta: float) -> void:
	if room == null or not is_instance_valid(room):
		return
	var st: StringName = StringName(String(room.get(&"stage")))
	if st == &"over":
		over_f += 1
		if Chain.active and Chain.where == &"opening" and over_f % 8 == 0:
			Chain.warm_step(0)  # Run 24 B: the Yard's enemies warm while the end card stands (a static card: a slow frame is never seen)
		if Chain.active and Chain.where == &"opening" and over_f == int(Chain.num("opening_hold_s", 4.0) * 60.0) - 16:
			StoryInk.close(get_tree(), 16, Callable(), 24)  # Run 27 T (the lead: no full-screen dither): ink closes from the edges on the end card, the Yard opens out of it (he falls in)
		if Chain.active and Chain.where == &"opening" and over_f == int(Chain.num("opening_hold_s", 4.0) * 60.0):
			log.append("chain")
			Chain.after_opening(get_tree())  # Run 24 B: BEGIN's chain: the end card stands, then the Yard (the Lullaby fades out there)
		if over_f == BACK_TO_TITLE_F and Showcase.opening_run:
			Showcase.opening_run = false
			Music.conductor_fade_out(1.0)
			log.append("title")
			Showcase.title(get_tree())
	if not F2Tunables.get_b(&"r19_finale_music", true):
		return
	if not _started:
		_started = true
		if not (Music.conductor_playing() and Music.section_info(Music.current_section()).get("song", &"") == &"finale_map"):
			Music.play_section(&"intro")
			log.append("intro")
	if st == &"between" and not _closed:
		_closed = true
		Music.cue(&"hand_close")
		log.append("hand_close")
	elif st == &"catch" and not _caught:
		_caught = true
		Music.cue(&"hand_catch")
		log.append("hand_catch")
