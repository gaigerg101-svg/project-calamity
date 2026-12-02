class_name ForestLevel
extends Node2D
## Run 30 F item 2 (GG notes 6, 12; docs/goal30/BEATS.md 8-11): the Ichor Forest as a first level, laid on the existing art.
## F2 WORLD > R30 FOREST LEVEL (ON). OFF = Run 29's Forest exactly (no wake, no shrine, no pit, no secret, the old enemy spots).
##   s0  the edge: a quiet walk-in (S places the monologue line on the hero's arrival)
##   s1  THE WAKE (beat 9): at WAKE_X the camera holds, pans to the first Mawroot as it rises out of the ground (whole-pixel shake, the
##       music ducked, the air's leaves and birds hushed), then pans home; no bars, no zoom. Its first gold tell is HELD (the lesson):
##       Kit.unlock(&"parry") there, the PARRY cap shows; it bites after the hold, then tries again (the second, safe one)
##       the first Ichor drop (any kill that drops Ichor): Kit.unlock(&"ichor")
##  s1/2 THE SHRINE (beat 10) at SHRINE_X: dark until Ichor is his, then its veins light; touched with Ichor: Kit.unlock(&"tab") (S teaches Tab)
##   s2  the pair (a Logroller and a Mawroot: parry under pressure)
##   s3  the climb; the SECRET seen from the floor: a snapped trunk past the fallen giant, an Ichor burl lit on its top (SECRET_*);
##       THE DASH found on the climb's crossing (DASH_SPOT): Kit.unlock(&"dash") + the DASH cap; the first dash: from the giant's top to
##       the secret (a fall there is only a drop to the floor: tried safely). The burl gives SECRET_ICHOR
##   s4  THE PIT (190 px, no enemy over it: wider than his jump, inside a dash-jump); a fall = the hazard respawn (1 heart)
##  s4/5 the Crow + Mawroot, then the Logroller + Crow (dash under pressure); the Husk is gone: the last ~250 px are calm before the arena
## The chunks' Run 30 layouts are their exports r30_* (ForestChunk); this node holds the beats and their pictures.

const ROW: StringName = &"r30f_forest_level"
const WAKE_X: float = 900.0
const MAW_KEY: String = "Chunk1:0"  ## AreaStream names the screens Chunk<i>; ForestChunk keys its enemies "<name>:<index>"
const RISE_PX: int = 26
const SHRINE_X: float = 1400.0
const SHRINE_Q_PX: float = 90.0  ## Run 34 U: the interact key touches the shrine from this far
const SHRINE_PASS_PX: float = 50.0  ## Run 34 U: walked this far past it untouched: the "TOUCH" cap
const SHRINE_FAR_PX: float = 420.0
const SHRINE_TEX: String = "res://art/arenas/forest/r30_shrine.png"
const SEEP_PX: float = 70.0  ## the shrine weeps its first Ichor when he comes this near without any
const SEEP_ICHOR: int = 3
var _seeped: bool = false
var _keys_wait: String = ""
var _tab_t: int = -100000
const SHRINE_EMIT: String = "res://art/arenas/forest/r30_shrine_emit.png"
const PIT_TEX: String = "res://art/arenas/forest/r30_pit.png"
const PIT_X0: float = 2600.0  ## the gap's world x (ForestChunk s4 r30_gaps local 40..225)
const PIT_X1: float = 2785.0  ## Run 32 L: the far lip where its drawing ends (contact check)
const SNAG_TEX: String = "res://art/arenas/forest/r30_snag.png"
const SNAG_X: float = 2480.0
const SNAG_TOP: float = 44.0
const SECRET_ICHOR: int = 8
const CLIMB_TREE: Array[Vector2] = [Vector2(189, 263), Vector2(116, 207), Vector2(187, 154), Vector2(134, 116), Vector2(215, 89), Vector2(160, 40)]  ## the bot's path up the drawn tree (screen-local x, shelf top y)
const CLIMB_TREE_R31: Array[Vector2] = [Vector2(182, 258), Vector2(102, 200), Vector2(180, 146), Vector2(110, 107), Vector2(200, 79), Vector2(160, 29)]  ## Run 31 F: the same path up the R31 CLIMB TREE picture's shelves
const DASH_SPOT: Vector2 = Vector2(2180.0, 40.0)
const LESSON_HOLD_F: int = 80  ## the first gold tell held this long (the lesson)
const OPAL: Array[Color] = [Color("e8eef2"), Color("7fd6e0"), Color("9a7ae0"), Color("e08aa8")]  ## silver-white, cyan, violet, rose
const OPAL_DIM: Array[Color] = [Color("8a94a6"), Color("3f8a96"), Color("5e4a96"), Color("96506a")]  ## the cycle two steps down (a pickup is never brighter than him)
const BURL: Array[Color] = [Color("3b221f"), Color("6b4230"), Color("a0603a")]  ## dim amber (never the parry gold)

var room: ForestRoom = null
var hero: Hero = null
var cam: PixelCamera = null
var amb: ForestAmbience = null
var _shrine_keys: OpeningKeyPrompt = null  ## Run 34 U: the "Q TOUCH" cap at the untouched shrine
var _shrine_layer: CanvasLayer = null
var _attack_cap_done: bool = false  ## Run 34 U: the weapon cap has been shown
var log: Array[String] = []  ## tests and the probe: "wake", "risen", "parry", "ichor", "tab", "dash", "secret"

var wake_f: int = -1  ## ticks since the wake began (-1 = not yet)
var _maw: Mawroot = null
var _cover: Sprite2D = null
var shrine_spr: Sprite2D = null
var shrine_glow: Sprite2D = null
var dash_taken: bool = false
var secret_taken: bool = false
var _t: int = 0
var _keys: OpeningKeyPrompt = null
var _keys_layer: CanvasLayer = null
var _keys_f: int = 0
var _lines: Array[String] = []  ## S's line ids waiting (one at a time, each held its own "s" seconds)
var _line_f: int = 0
var _landed_f: int = -1
const LINE_GAP_F: int = 20
const EDGE_LINES: Array[String] = ["forest_seren", "mono_forest"]  ## beat 8: Seren from far above, then his own thought
const KIT_LINES: Dictionary[StringName, String] = {&"parry": "forest_parry", &"ichor": "forest_ichor", &"tab": "forest_shrine", &"dash": "forest_dash"}
static var said: Array[String] = []  ## tests: the line ids handed to StoryLines (or queued when it is missing)


static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", ROW, "R30 FOREST LEVEL", "ON (Run 30 F, GG notes 6, 12): the Forest as a first level: the camera holds and pans to the first Mawroot rising (no bars), its first gold tell held for the parry lesson; the first Ichor drop; the Ichor shrine (Tab); the climb's secret seen from the floor; the dash found on the climb's crossing and its pit in screen 4; the enemy pairs; a calm before the arena. OFF: Run 29's Forest", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


## Run 31 F (GG notes 11, 15): the climbing tree + the gate trunk as one painted picture (s3 / j0 <name>_r31.png). OFF = Run 30's pictures.
const TREE_ROW: StringName = &"r31_climb_tree"
## Run 31 F (S's ask, GG screenshot 17): the DASH cap waits until he stands facing a dash gap, close to its lip. OFF = Run 30 (after the line).
const DASH_CAP_ROW: StringName = &"r31_dash_cap_gap"
const DASH_GAPS: Array[Vector2] = [Vector2(2305.0, 29.0), Vector2(2600.0, 320.0)]  ## the lips (world): the crossing's end toward the secret snag; the pit
const DASH_CAP_PX: float = 90.0


static func register_r31_f2() -> void:
	F2Tunables.add_toggle("WORLD", TREE_ROW, "R31 CLIMB TREE", "ON (Run 31 F, GG notes 11 + 15): the climbing tree and the trunk right of it painted as one picture: the shelves grow out of one grooved trunk (no grey panel, no seams), and the trunk you can't walk through stands on its roots down to the floor with an amber-lit hollow at its foot (the same in the climb out after the boss). OFF: Run 30's two pictures", true)
	F2Tunables.add_toggle("WORLD", DASH_CAP_ROW, "R31 DASH CAP AT THE GAP", "ON (Run 31 F, GG screenshot 17): the DASH key cap waits until you stand facing a gap the dash is for (the crossing's end, the pit), within 90 px of its lip. OFF: Run 30 (right after the dash's line)", true)


static func tree_on() -> bool:
	return F2Tunables.get_b(TREE_ROW, true)


## True while he stands on the floor facing a dash gap within DASH_CAP_PX of its lip (Run 31 F).
func at_dash_gap() -> bool:
	if not hero.is_on_floor() or hero.facing < 0:
		return false
	var p: Vector2 = hero.global_position
	for g: Vector2 in DASH_GAPS:
		if p.x <= g.x and g.x - p.x <= DASH_CAP_PX and absf(p.y - g.y) < 14.0:
			return true
	return false


func _ready() -> void:
	z_index = -9
	_place_pictures()
	Events.enemy_died.connect(_on_enemy_died)
	Kit.earned.connect(_on_earned)
	# R56 begin
	R56Places.apply_forest(self)  # Run 56 lead: the Forest's lesson spots (lane B's landmarks, lane T's first meetings, lane A's motion); rows OFF = nothing is added
	# R56 end


func _on_earned(key: StringName) -> void:
	if KIT_LINES.has(key):
		_lines.append(KIT_LINES[key])


func _place_pictures() -> void:
	shrine_spr = _sprite(SHRINE_TEX, Vector2(SHRINE_X - 34.0, 267.0), -9)
	shrine_glow = _sprite(SHRINE_EMIT, Vector2(SHRINE_X - 34.0, 267.0), -8)
	if shrine_glow != null:
		shrine_glow.self_modulate = Color(1.5, 1.5, 1.5, 1.0)
		shrine_glow.visible = false
	_sprite(PIT_TEX, Vector2(PIT_X0 - 10.0, 304.0), -8)
	_sprite(SNAG_TEX, Vector2(SNAG_X, SNAG_TOP), -10)


func _sprite(path: String, at: Vector2, z: int) -> Sprite2D:
	if not ResourceLoader.exists(path):
		return null
	var sp: Sprite2D = Sprite2D.new()
	sp.texture = load(path) as Texture2D
	sp.centered = false
	sp.position = at
	sp.z_as_relative = false
	sp.z_index = z
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sp)
	return sp


func _physics_process(_d: float) -> void:
	_t += 1
	if hero == null:
		return
	_edge_tick()
	_line_tick()
	_wake_tick()
	_shrine_tick()
	_dash_tick()
	_secret_tick()
	if not _attack_cap_done and _t > 90 and _line_f == 0 and _lines.is_empty() and hero.is_on_floor() and Kit.active() and Kit.has(&"weapon") and not Kit.has(&"parry") and HintTable.on():
		_attack_cap_done = true  # Run 34 U (unlock table): the weapon's key on the Forest's first screen, on the floor ahead of him (the awakening hands it over in a cutscene)
		KitMoment.show_for(&"weapon", true)
	if _keys_wait != "" and _line_f == 0 and _lines.is_empty() and (_keys_wait != "dash" or not F2Tunables.get_b(DASH_CAP_ROW, true) or at_dash_gap()):
		_show_keys(_keys_wait, 360)
		_keys_wait = ""
	if _keys_f > 0:
		_keys_f -= 1
		if _keys_f == 0 or (hero.state == &"dash"):
			_clear_keys()
	if _t % 4 == 0:
		queue_redraw()
	if _t % 6 == 0:
		_retire_caps()


## One key cap at a time, and only near what it teaches: a Mawroot's PARRY cap goes when he is 220 px from it, or when the shrine's
## (S's GRIMOIRE) or the dash's cap comes up (they were drawn on top of each other at the shrine).
func _retire_caps() -> void:
	var other: bool = _keys != null or (Kit.has(&"tab") and _t - _tab_t < 600)
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		var m: Mawroot = e as Mawroot
		if m != null and m.teaching() and (other or absf(m.global_position.x - hero.global_position.x) > 220.0):
			m.call(&"_unteach")


## Beat 8: the edge. About a second after he first stands, Seren's call from above, then his thought (S's lines; never blocking).
func _edge_tick() -> void:
	if _landed_f < 0:
		if hero.is_on_floor() and hero.global_position.x < WAKE_X - 100.0:
			_landed_f = 0
		return
	_landed_f += 1
	if _landed_f == 60:
		# R57S begin
		if R57Scope.no_fall():
			return  # Run 57 S (STORY > R57 NO FALL): no fall, so Seren's call from the bridge above and his thought about it are not said (docs/goal57/LINES_FOR_PARTNER.md)
		# R57S end
		_lines.append_array(EDGE_LINES)


func _line_tick() -> void:
	if _line_f > 0:
		_line_f -= 1
		return
	if _lines.is_empty():
		return
	var id: String = _lines.pop_front()
	_line_f = int(say(id, hero) * 60.0) + LINE_GAP_F


## One of S's lines through StoryLines.say (looked up by class name: lane S's file); returns its seconds (data/story/lines.json "s").
static func say(id: String, speaker: Node2D) -> float:
	said.append(id)
	# R62T begin
	if R62Lines.no_dialogue():
		R62Lines.held.append(id)
		return 0.0  # Run 62 T (D1, STORY > R62 NO DIALOGUE): no line, so nothing waits on one (the kit caps, the Rot Serpent's end)
	# R62T end
	var path: String = ""
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if String(c.get("class", "")) == "StoryLines":
			path = String(c.get("path", ""))
	if path == "" or not ResourceLoader.exists(path):
		return 0.0
	var sc: Script = load(path) as Script
	sc.call(&"say", id, speaker)
	# R60F begin
	if R60Scope.frame() and String(sc.call(&"text", id)) == "":  # Run 60 F (U12): an empty line (no words yet: the partner's) waits nothing (it held 4 s of silence at the Serpent)
		return 0.0
	# R60F end
	var secs: float = 4.0
	if FileAccess.file_exists("res://data/story/lines.json"):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/lines.json"))
		var lines: Variant = (d as Dictionary).get("lines", d) if d is Dictionary else null
		if lines is Dictionary and (lines as Dictionary).has(id):
			secs = float(((lines as Dictionary)[id] as Dictionary).get("s", secs))
	return secs


## Beat 9: the first Mawroot sleeps (a stump) until he reaches WAKE_X.
func _wake_tick() -> void:
	if _maw == null and wake_f < 0:
		_maw = _find_maw()
		if _maw != null:
			_maw.dormant = true
			_maw.visual.position.y = float(RISE_PX)
			_maw.lesson_hold_f = LESSON_HOLD_F
			_add_cover()
	if wake_f < 0:
		if _maw != null and hero.global_position.x >= WAKE_X and hero.global_position.x > _maw.global_position.x - 40.0:
			wake_f = 0  # he got past it some other way (a checkpoint, a teleport): it simply wakes, no beat (the camera must follow him)
			_end_wake()
			return
		if _maw != null and hero.global_position.x >= WAKE_X:
			wake_f = 0
			log.append("wake")
			hero.input.set_lock(&"forest_wake", true)
			if amb != null:
				amb.hush = true
			Music.duck_hit(4000, 0.35)
			var c: Vector2 = cam.get_screen_center_position()
			var dx: int = int(roundf(_maw.global_position.x - c.x - 60.0))  # the stump a little right of the middle, him still in view
			cam.beat_pan(cam.base_pos() + Vector2i(dx, 0), 40)
		return
	wake_f += 1
	if not is_instance_valid(_maw):
		_end_wake()
		return
	if wake_f >= 46 and wake_f < 46 + RISE_PX * 2:  # the rise: one whole pixel every 2 ticks, the ground shaking under it
		_maw.visual.position.y = float(RISE_PX - (wake_f - 46) / 2)
		if wake_f == 46:
			cam.shake(1, RISE_PX * 2)
	elif wake_f == 46 + RISE_PX * 2:
		_maw.visual.position.y = 0.0
		if is_instance_valid(_cover):
			_cover.queue_free()
		log.append("risen")
	elif wake_f == 46 + RISE_PX * 2 + 30:
		cam.beat_pan_home(30)
	elif wake_f == 46 + RISE_PX * 2 + 62:
		_end_wake()


func _end_wake() -> void:
	if wake_f < 0 or wake_f > 100000:
		return
	wake_f = 100001
	cam.beat_end()
	hero.input.set_lock(&"forest_wake", false)
	if is_instance_valid(_maw):
		_maw.dormant = false
		_maw.visual.position.y = 0.0
	if is_instance_valid(_cover):
		_cover.queue_free()


func _find_maw() -> Mawroot:
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		if e is Mawroot and e.has_meta(&"forest_key") and String(e.get_meta(&"forest_key")) == MAW_KEY:
			return e as Mawroot
	return null


## The ground in front of the sleeping stump: its own chunk's play picture, the walk line down, over the Mawroot until it has risen.
func _add_cover() -> void:
	var ch: Node2D = _maw.get_parent() as Node2D
	var play: Sprite2D = ch.get_node_or_null(^"Play") as Sprite2D if ch != null else null
	if play == null or play.texture == null:
		return
	var lx: float = _maw.position.x
	_cover = Sprite2D.new()
	_cover.texture = play.texture
	_cover.centered = false
	_cover.region_enabled = true
	_cover.region_rect = Rect2(lx - 44.0, 680.0, 88.0, 40.0)
	_cover.position = Vector2(ch.global_position.x + lx - 44.0, 320.0)
	_cover.z_as_relative = false
	_cover.z_index = 2
	_cover.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_cover)


func _on_enemy_died(_e: Node2D, pos: Vector2, ichor: int) -> void:
	if ichor > 0 and not Kit.has(&"ichor"):
		if Kit.unlock(&"ichor", pos):
			log.append("ichor")
	if _e == _maw and amb != null:
		amb.hush = false


## Beat 10: the shrine wakes once Ichor is his; touched with Ichor it opens the Grimoire (S's Tab lesson listens to Kit.earned).
func _shrine_tick() -> void:
	if shrine_glow != null:
		shrine_glow.visible = Kit.has(&"ichor")
	var p: Vector2 = hero.global_position
	if not Kit.has(&"ichor") and not _seeped and absf(p.x - SHRINE_X) < SEEP_PX and absf(p.y - 320.0) < 60.0:
		# he reached the shrine without a kill's Ichor (he ran past the Mawroot; the walk's bot does): the shrine's own roots weep the
		# first drop (the beat can't be skipped: the Ichor line, then the Tab moment as he touches it)
		_seeped = true
		IchorDrop.spawn(get_tree(), Vector2(SHRINE_X, 300.0), SEEP_ICHOR)
		if Kit.unlock(&"ichor", Vector2(SHRINE_X, 300.0)):
			log.append("ichor")
	_shrine_cap_tick(p)
	if Kit.has(&"tab") or not Kit.has(&"ichor"):
		return
	var q: bool = HintTable.on() and Kit.active() and hero.input.held(&"interact") and absf(p.x - SHRINE_X) < SHRINE_Q_PX  # Run 34 U: the cap says Q TOUCH, so Q touches it from a few steps away
	if (absf(p.x - SHRINE_X) < 22.0 or q) and absf(p.y - 320.0) < 40.0:
		if Kit.unlock(&"tab", Vector2(SHRINE_X, 290.0)):
			log.append("tab")
			_tab_t = _t


## Run 34 U (the flow check: a person who runs past the untouched shrine is never told it was there): he has Ichor, no Tab, and has walked SHRINE_PASS_PX past it: a floor cap "Q TOUCH"
## stands at the shrine (data/ui/hints.json "shrine") until he takes it or is far. A hint, not a line. F2 FEEL > R34 SHORT HINTS.
func _shrine_cap_tick(p: Vector2) -> void:
	var want: bool = HintTable.on() and Kit.active() and Kit.has(&"ichor") and not Kit.has(&"tab") and p.x - SHRINE_X > SHRINE_PASS_PX and p.x - SHRINE_X < SHRINE_FAR_PX
	if want and _shrine_keys == null and hero.is_on_floor():
		_shrine_layer = CanvasLayer.new()
		_shrine_layer.layer = 50
		add_child(_shrine_layer)
		_shrine_keys = OpeningKeyPrompt.new()
		_shrine_keys.avoid = hero
		_shrine_keys.plant_at = Vector2(SHRINE_X, 320.0)
		_shrine_layer.add_child(_shrine_keys)
		_shrine_keys.show_lesson("shrine")
	elif not want and _shrine_keys != null:
		_shrine_layer.queue_free()
		_shrine_layer = null
		_shrine_keys = null


## Beat 11: the dash found on the climb's crossing.
func _dash_tick() -> void:
	if dash_taken:
		return
	if Kit.has(&"dash") and Kit.active():
		dash_taken = true
		return
	var p: Vector2 = hero.global_position
	if absf(p.x - DASH_SPOT.x) < 16.0 and absf(p.y - DASH_SPOT.y) < 30.0:
		dash_taken = true
		Kit.unlock(&"dash", DASH_SPOT)
		log.append("dash")
		_keys_wait = "dash"  # the cap waits for the line (Desire's) to end: a cap and a line never on screen together (the lead, B1)


func _secret_tick() -> void:
	if secret_taken:
		return
	var p: Vector2 = hero.global_position
	if p.x > SNAG_X + 4.0 and p.x < SNAG_X + 56.0 and absf(p.y - SNAG_TOP) < 6.0 and hero.is_on_floor():
		secret_taken = true
		log.append("secret")
		IchorDrop.spawn(get_tree(), Vector2(SNAG_X + 30.0, SNAG_TOP - 6.0), SECRET_ICHOR)


func _show_keys(lesson: String, f: int) -> void:
	if _keys == null:
		_keys_layer = CanvasLayer.new()
		_keys_layer.layer = 50
		add_child(_keys_layer)
		_keys = OpeningKeyPrompt.new()
		_keys.avoid = hero
		_keys_layer.add_child(_keys)
	_keys.show_lesson(lesson)
	_keys_f = f


func _clear_keys() -> void:
	if is_instance_valid(_keys_layer):
		_keys_layer.queue_free()
	_keys_layer = null
	_keys = null
	_keys_f = 0


## The two small lights drawn here: the dash's opal shard on the crossing (until taken) and the secret's amber burl (until taken).
func _draw() -> void:
	if not dash_taken:
		# a sliver of the eye's opal, wedged in the crossing's bark: a 5 x 9 crystal (ink outline, two facets in the cycle's darker steps,
		# one lit pixel), a root curling round its foot; never a plain light block (the B1 critic read the old 6 x 12 as a white rectangle)
		var c: Color = OPAL_DIM[(_t / 14) % OPAL_DIM.size()]
		var c2: Color = OPAL_DIM[(_t / 14 + 2) % OPAL_DIM.size()]
		var b: Vector2 = DASH_SPOT + Vector2(0.0, -1.0)
		var ink: Color = Color("1a1526")
		for row: int in 9:
			var hw: int = [0, 1, 1, 2, 2, 2, 1, 1, 0][row]
			draw_rect(Rect2(b + Vector2(-hw - 1, -9 + row), Vector2(hw * 2 + 3, 1)), ink)
			if hw > 0:
				draw_rect(Rect2(b + Vector2(-hw, -9 + row), Vector2(hw, 1)), c)
				draw_rect(Rect2(b + Vector2(0, -9 + row), Vector2(hw, 1)), c2)
		draw_rect(Rect2(b + Vector2(-1, -6), Vector2(1, 1)), OPAL[0] if (_t / 30) % 2 == 0 else c)
		draw_rect(Rect2(b + Vector2(-5, 0), Vector2(10, 1)), Color("2c1a18"))
		draw_rect(Rect2(b + Vector2(3, -2), Vector2(2, 2)), Color("2c1a18"))
	if not secret_taken:
		var s: Vector2 = Vector2(SNAG_X + 30.0, SNAG_TOP)
		draw_rect(Rect2(s + Vector2(-5, -5), Vector2(10, 5)), BURL[0])
		draw_rect(Rect2(s + Vector2(-3, -4), Vector2(6, 3)), BURL[1] if (_t / 30) % 2 == 0 else BURL[0])
		draw_rect(Rect2(s + Vector2(-1, -3), Vector2(2, 2)), BURL[2])


func _exit_tree() -> void:
	if hero != null and is_instance_valid(hero):
		hero.input.set_lock(&"forest_wake", false)
