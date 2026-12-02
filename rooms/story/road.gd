extends StoryScene
## Run 28 O, beat 6 (docs/goal28/OPENING.md): the road out of town and the old bridge over the gorge, rotted by Ichor. He walks (run and
## jump only) behind Seren; at the bridge she says bridge_1; at its middle the planks give: she turns, reaches, misses by a few px
## (bridge_2), and he falls. The camera eases down with him (no cut) and the awakening's fall takes over (Story.drop_at: the same screen
## spot). Lane W draws the road, the bridge and the gorge (rooms/story/spaces/road.tscn with Marker2D BridgeL, BridgeR, BreakX, SerenWait
## and a node "Bridge" whose collision this scene turns off at the break); until then a greybox of the same shape.

# R61O begin
const R61_MANA_HINT: GDScript = preload("res://rooms/story/r61/r61_mana_hint.gd")
# R61O end
const ROOM_W: float = 1280.0
const BRIDGE_L: float = 760.0
const BRIDGE_R: float = 1120.0
const BREAK_X: float = 930.0
const FALL_PX: float = 150.0  ## he falls this far below the bridge before the awakening takes over
const SAY_X: float = 640.0

var seren: Node2D = null
var bridge: Node2D = null
var planks: Array[Node2D] = []
var done: bool = false
var broke: bool = false
var beats: Array[String] = []
var _said_1: bool = false
var _bl: float = BRIDGE_L
var _br: float = BRIDGE_R
var _bx: float = BREAK_X
var _fall_f: int = 0
var _plank_v: Array[float] = []
static var _warm: Array[Resource] = []
const CREAK_F: int = 36
var _creak_f: int = -1
var _gone_f: int = -1
var _deck_art: Sprite2D = null
var _deck_home: Vector2 = Vector2.ZERO
var _exit_x: float = 320.0
const DASH_PX: float = 3.0  ## her dash to the gap, px a tick (walk drawings)
const REACH_F: int = 20  ## her arm out over the gap (offer_hand), missing him
const REACT_HOLD_F: int = 14  ## her reaction (step_back) shows this long before the ink
var _seren_phase: int = 0  ## 0 dash, 1 reach, 2 react
var _reach_f: int = 0
var _react_f: int = -1


## After the snap: Seren dashes to the gap's edge, her arm out over it (offer_hand), misses him, and recoils (step_back).
func _tick_seren() -> void:
	if seren == null:
		_react_f = REACT_HOLD_F
		return
	var edge: float = _bx + 28.0 if seren.global_position.x > _bx else _bx - 28.0
	var dir: float = signf(edge - seren.global_position.x)
	match _seren_phase:
		0:
			if _fall_f == 1:
				npc_play(seren, &"walk")
			if absf(edge - seren.global_position.x) <= DASH_PX:
				seren.global_position.x = edge
				npc_play(seren, &"offer_hand")
				_seren_phase = 1
			else:
				seren.global_position.x = roundf(seren.global_position.x + dir * DASH_PX)
		1:
			_reach_f += 1
			if _reach_f >= REACH_F:
				npc_play(seren, &"step_back")
				_seren_phase = 2
				_react_f = 0
		2:
			_react_f += 1  ## held so the cache keeps them until the awakening has them


func _ready() -> void:
	if ResourceLoader.exists(SPACES % "road"):
		build_space("road")
		bridge = space.find_child("Bridge", true, false) as Node2D
	else:
		room_w = ROOM_W
		_greybox()
	_bl = spot("BridgeL", Vector2(BRIDGE_L, floor_y)).x
	_br = spot("BridgeR", Vector2(BRIDGE_R, floor_y)).x
	_bx = spot("BreakX", Vector2(BREAK_X, floor_y)).x
	build_hero(Vector2(spot("HeroSpot", Vector2(40.0, floor_y)).x, floor_y), 1)
	hide_hud(hero)
	hero.kill_y = 100000.0  # he falls out of this scene into the awakening: never a death
	# R57S begin
	if R57Scope.no_fall():
		hero.kill_y = 440.0 + 48.0  # Run 57 S (STORY > R57 NO FALL): the bridge holds; nothing to fall through (the space's bottom + a body)
		_r57_far_bank()  # the far bank past the bridge's end and the trail down into the gorge (the Forest is at its bottom)
	# R57S end
	seren = build_npc("seren", Vector2(maxf(spot("SerenSpot", Vector2(110.0, floor_y)).x, hero.global_position.x + 40.0), floor_y), 1)  # she leads
	cam_y = spot("CamLeft", Vector2(320.0, 180.0)).y  # Run 30: the view's height is the space's (lane A's CamLeft marker), not a fixed 180
	build_camera(Vector2(320.0, cam_y))
	# R56P begin
	if R56Scope.assets():
		R56Polish.apply(self, "road", "road")  # Run 56 lane P: the road's asset polish (data/world_r56/polish/road/road.json), only while F2 WORLD > R56 ASSET POLISH acts
	# R56P end
	# R60O begin
	if R60Scope.opening():
		R60Goal.watch(get_tree())  # M9: one goal on screen (FOLLOW THE ROAD, then FIND THE SHRINE in the Forest): rooms/story/r60/r60_goal.gd
	# R60O end
	# R61O begin
	R61_MANA_HINT.watch(get_tree())  # N13: the mana hint's watcher (STORY > R61 YARD ON only; started here too for a CONTINUE past the yard)
	# R61O end
	_play()


## Lane W's road is not here yet: a dusk greybox road, the gorge (a gap) and a plank bridge over it.
func _greybox() -> void:
	placeholder = true
	space = Node2D.new()
	space.name = "Space"
	add_child(space)
	var sky: Polygon2D = Polygon2D.new()
	sky.color = Color("2e2742")
	sky.polygon = PackedVector2Array([Vector2(-200, -400), Vector2(room_w + 200, -400), Vector2(room_w + 200, 1200), Vector2(-200, 1200)])
	sky.z_index = -50
	space.add_child(sky)
	for r: Rect2 in [Rect2(-200.0, floor_y, BRIDGE_L + 200.0, 900.0), Rect2(BRIDGE_R, floor_y, room_w - BRIDGE_R + 200.0, 900.0)]:
		_ground(r)
	bridge = StaticBody2D.new()
	bridge.name = "Bridge"
	(bridge as StaticBody2D).collision_layer = 1
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = Vector2(BRIDGE_R - BRIDGE_L, 6.0)
	cs.shape = rs
	cs.position = Vector2((BRIDGE_L + BRIDGE_R) * 0.5, floor_y + 3.0)
	bridge.add_child(cs)
	space.add_child(bridge)
	var x: float = BRIDGE_L
	while x < BRIDGE_R:
		var p: Polygon2D = Polygon2D.new()
		p.color = Color("6b4230") if int(x) % 24 < 12 else Color("3b221f")
		p.polygon = PackedVector2Array([Vector2(0, 0), Vector2(11, 0), Vector2(11, 4), Vector2(0, 4)])
		p.position = Vector2(x, floor_y)
		p.z_index = -10
		space.add_child(p)
		planks.append(p)
		x += 12.0


func _ground(r: Rect2) -> void:
	var g: Polygon2D = Polygon2D.new()
	g.color = Color("1a1526")
	g.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	g.z_index = -20
	space.add_child(g)
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = 1
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = r.size
	cs.shape = rs
	cs.position = r.get_center()
	body.add_child(cs)
	space.add_child(body)


func _play() -> void:
	await ink_clear(20)
	beats.append("walk")
	if Story.route30():
		hero.input.set_lock(LOCK, Story.botting())
		_r30_road()
		return
	walk_to(seren, _bx + 70.0, 1400, 1.25)  # she leads, all the way across the rotten middle (the walk: she stopped short and he waited forever)
	hero.input.set_lock(LOCK, Story.botting())


func _physics_process(d: float) -> void:
	super(d)
	hide_hud(hero)
	# R57S begin
	if R57Scope.no_fall():
		# R60O begin: U10: the Forest asked on worker threads (R60OWarm), never decoded inside one frame (Run 59's walk: road 330 ms)
		if f == 30 and R60Scope.opening():
			R60OWarm.step(get_tree(), &"forest")
		elif f == 30:
			Story.preload_step(&"forest")  # Run 57 S: no awakening after the road: the Forest is next (its scene decodes while he walks)
		# R60O end
		_r57_tick()
		return
	# R57S end
	if f == 30:
		Story.preload_step(&"awakening")
	if f == 40:  # the awakening's pictures (the gorge loops, the hand, Desire) decode now, not on its first frame (the walk: 279 ms)
		for p: String in ["res://art/arenas/gorge/mid.png",
				"res://art/arenas/gorge/bottom.png", "res://assets/story/desire_old/desire_hand.png", "res://assets/story/desire_old/desire_old_idle.png"]:
			if ResourceLoader.exists(p):
				_warm.append(load(p))
	if done:
		return
	if broke:
		_tick_fall()
		return
	if Story.botting():
		hero.input.scene_move_x = 0.0 if _road_hold else 0.55
	var hx: float = hero.global_position.x
	if cam != null and not cam_moving():
		cam.global_position = Vector2(roundf(clampf(hx, 320.0, room_w - 320.0)), roundf(_cam_y_at(hx)))
	if not _said_1 and hx >= (_bl + 40.0 if Story.route30() else minf(SAY_X, _bl + 40.0)) and (_said_road or not Story.route30()):
		_said_1 = true
		beats.append("bridge_1")
		_bridge_1()
	# Run 32 P (GG 18 Nov: "an invisible hitbox before or on the bridge"): no invisible stop at the break any more (it held him at
	# BreakX - 16 until Seren was past). The planks give the moment he reaches the rotten span, whether she is ahead or behind
	# (_tick_seren dashes her to the gap's edge from her own side); a bridge line not yet said is skipped.
	if hx >= _bx - 18.0 or skipping:
		_said_1 = true
		_break()


var cam_y: float = 180.0
var _road_hold: bool = false  ## Run 30: a beat on the road holds the bot's walk (a person may walk on)


## Run 30 S (the minute map: the road ran 14 s of 30-45): the walk to the bridge has beats on lane A's longer road (RoadBeat1-3, else
## quarters of the way): Seren turns to tease him; his thought as the rot shows; a quiet look down at the river, then her line about the ferns;
## then the bridge as before. She stays ahead; each beat waits for him to come up (never a cut, never his input taken).
func _r30_road() -> void:
	var hs: float = hero.global_position.x
	var span: float = maxf(_bl - hs, 200.0)
	var b1: float = spot("RoadBeat1", Vector2(hs + span * 0.25, floor_y)).x
	var b2: float = spot("RoadBeat2", Vector2(hs + span * 0.5, floor_y)).x
	var b3: float = spot("RoadBeat3", Vector2(hs + span * 0.75, floor_y)).x
	await lead_to(seren, b1 + 56.0, 1800, 1.25)
	await _wait_hero(b1 - 20.0)
	if seren != null and seren.has_method(&"face"):
		seren.call(&"face", -1)
	beats.append("tease")
	await _beat_line("road_tease", seren)
	lead_to(seren, b2 + 70.0, 1800, 1.25)
	await _wait_hero(b2)
	beats.append("rot")
	await _beat_line("mono_road", hero)
	await lead_to(seren, b3 + 46.0, 1800, 1.25)
	await _wait_hero(b3 - 16.0)
	beats.append("river")
	_road_hold = true
	# R60O begin
	if R60Scope.opening():
		_road_hold = false  # the river beat and road_seren as he walks on (no stop for the walk's bot)
	# R60O end
	if seren != null and seren.has_method(&"face"):
		seren.call(&"face", -1)
	await wait_f(90)  # the quiet beat: the two of them over the river, nothing said
	await line("road_seren", seren)
	_road_hold = false
	_said_road = true
	# R57S begin
	if R57Scope.no_fall():
		return  # Run 57 S: from the road's last beat she walks herself to the far landing, always ahead of him (_r57_seren_tick)
	# R57S end
	lead_to(seren, _bx + 70.0, 2400, 1.25)  # on to the bridge, as before (Run 31: a lead, never waiting at the edge)


var _said_road: bool = false


func _beat_line(id: String, who: Node2D) -> void:
	_road_hold = true
	# R60O begin
	if R60Scope.opening():
		_road_hold = false  # the final readers (05:07): road_tease stopped him at 4:00: the line is said as he walks on (the walk's bot too)
	# R60O end
	await line(id, who)
	_road_hold = false


func _wait_hero(x: float) -> void:
	for i: int in 1500:
		if skipping or not is_inside_tree() or hero.global_position.x >= x:
			return
		await get_tree().physics_frame


## Run 30 (the lead: the bridge sat on the frame's bottom edge): the view eases from CamLeft's height to CamRight's as he nears the
## bridge, so a space painted taller than the screen can show the gorge under the deck (lane A's markers decide; equal = flat).
func _cam_y_at(hx: float) -> float:
	var y1: float = spot("CamRight", Vector2(960.0, cam_y)).y
	var k: float = clampf((hx - (_bl - 240.0)) / 240.0, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	return lerpf(cam_y, y1, k)


func _bridge_1() -> void:
	if Story.route30():
		await on_bar(60)
	await line("bridge_1", seren)  # (she is already walking ahead: the planks hold her)


## The planks give under him: a creak first (he stops, the boards under him shudder, she turns and reaches; her line), then the snap.
func _break() -> void:
	if broke:
		return
	broke = true
	beats.append("creak")
	hero.input.set_lock(LOCK, true)
	hero.input.scene_move_x = 0.0
	hero.velocity = Vector2.ZERO
	if seren != null:
		if seren.has_method(&"face"):
			seren.call(&"face", -1 if hero.global_position.x < seren.global_position.x else 1)
		npc_play(seren, &"talk")  # she turns and shouts; at the snap she dashes for him (_tick_seren)
		seren.set_meta(&"talk_walk", true)  # Run 32 S: the snap needs her to run for him while she shouts (the one walk-and-talk the scene needs)
	if Story.route30():
		StoryLines.say("mono_bridge", hero)  # his thought as the boards give; her shout comes with the snap
		_mono_bridge = true
	else:
		StoryLines.say("bridge_2", seren)
	_creak_f = 0


var _mono_bridge: bool = false


func _snap() -> void:
	if _mono_bridge and seren != null:
		_mono_bridge = false
		StoryLines.say("bridge_2", seren)  # Run 30: her one use of his name, at the snap
	beats.append("break")
	if _deck_art != null:
		_deck_art.position = _deck_home
	if bridge != null:
		for c: Node in bridge.find_children("*", "CollisionShape2D", true, false):
			(c as CollisionShape2D).set_deferred(&"disabled", true)
		if bridge is CollisionObject2D:
			(bridge as CollisionObject2D).set_deferred(&"collision_layer", 0)
	_split_deck()
	for p: Node2D in planks:
		_plank_v.append(0.0)
		if absf(p.position.x - hero.global_position.x) > 60.0:
			_plank_v[_plank_v.size() - 1] = -1.0  # far planks hold (only the rotten middle gives)


## Lane W's deck as its own picture (Sprite2D "DeckArt"): the boards around the break fall, the rest of the bridge stays.
func _split_deck() -> void:
	var deck: Sprite2D = space.find_child("DeckArt", true, false) as Sprite2D if space != null else null
	if deck == null or deck.texture == null:
		_cut_play_deck()
		return
	var tex: Texture2D = deck.texture
	var gap0: int = int(_bx) - 24
	var gap1: int = int(_bx) + 24
	for part: Array in [[0, gap0], [gap1, tex.get_width()]]:
		var a: AtlasTexture = AtlasTexture.new()
		a.atlas = tex
		a.region = Rect2(float(part[0]), 0.0, float(int(part[1]) - int(part[0])), float(tex.get_height()))
		var s: Sprite2D = Sprite2D.new()
		s.texture = a
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.position = deck.position + Vector2(float(part[0]), 0.0)
		s.z_index = deck.z_index
		deck.get_parent().add_child(s)
	var x: int = gap0
	while x < gap1:  # the rotten boards: 4 pieces that drop and tumble out of the frame
		var a2: AtlasTexture = AtlasTexture.new()
		a2.atlas = tex
		a2.region = Rect2(float(x), float(int(floor_y) - 12), 12.0, 24.0)
		var p: Sprite2D = Sprite2D.new()
		p.texture = a2
		p.centered = false
		p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p.position = deck.position + Vector2(float(x), floor_y - 12.0)
		p.z_index = deck.z_index + 1
		deck.get_parent().add_child(p)
		planks.append(p)
		_plank_v.append(float(x - gap0) * 0.05)
		x += 12
	deck.visible = false


## No DeckArt from lane W: the boards around the break are cut out of the space's play picture (a copy of it, once, at the break: the
## ropes above stay, hanging) and fall as pieces of that same picture.
func _cut_play_deck() -> void:
	var art: Sprite2D = space.find_child("Art_play", true, false) as Sprite2D if space != null else null
	if art == null or art.texture == null:
		return
	var img: Image = art.texture.get_image()
	if img == null:
		return
	img = img.duplicate() as Image
	var x0: int = int(_bx) - 22 - int(art.position.x)
	var y0: int = int(floor_y) - 2
	var orig: ImageTexture = ImageTexture.create_from_image(img.duplicate() as Image)
	var x: int = x0
	while x < x0 + 44:
		var a: AtlasTexture = AtlasTexture.new()
		a.atlas = orig
		a.region = Rect2(float(x), float(y0), 11.0, 10.0)
		var p: Sprite2D = Sprite2D.new()
		p.texture = a
		p.centered = false
		p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p.position = art.position + Vector2(float(x), float(y0))
		p.z_index = art.z_index + 1
		art.get_parent().add_child(p)
		planks.append(p)
		_plank_v.append(float(x - x0) * 0.04)
		x += 11
	img.fill_rect(Rect2i(x0, y0, 44, 10), Color(0, 0, 0, 0))
	art.texture = ImageTexture.create_from_image(img)


func _tick_fall() -> void:
	if _creak_f >= 0:  # the creak: 36 ticks of the boards under him shuddering 1 px, then the snap
		_creak_f += 1
		if _deck_art == null:
			_deck_art = space.find_child("DeckArt", true, false) as Sprite2D if space != null else null
			if _deck_art != null:
				_deck_home = _deck_art.position
		if _deck_art != null:
			_deck_art.position = _deck_home + Vector2(0.0, 1.0 if (_creak_f / 4) % 2 == 1 else 0.0)
		hero.velocity = Vector2.ZERO
		if _creak_f >= CREAK_F:
			_creak_f = -1
			_snap()
		return
	_fall_f += 1
	_tick_seren()
	for i: int in planks.size():  # the rotten boards snap one after another (staggered 0/5/2/7... ticks) and drop out over ~4 frames
		if _plank_v[i] < 0.0 or _fall_f < (i * 5) % 9:
			continue
		_plank_v[i] = minf(_plank_v[i] + 0.3, 7.0)
		planks[i].position.y = roundf(planks[i].position.y + _plank_v[i])
	# the camera holds (the strip: easing down showed the grey under the road's pictures); he drops out through the frame's bottom and
	# the gorge takes him from its top (a cut on the fall's beat)
	var sy: float = hero.global_position.y - (cam.global_position.y - 180.0) if cam != null else hero.global_position.y
	if sy >= 372.0 and _gone_f < 0:
		_gone_f = 0
		_exit_x = hero.global_position.x - (cam.global_position.x - 320.0) if cam != null else 320.0
	if _gone_f >= 0:
		_gone_f += 1
	# her line finishes and he is gone a beat before the ink closes on the gap he fell through (the critic: a cut mid-word)
	if (_gone_f >= 12 and StoryLines.typed() and _react_f >= REACT_HOLD_F) or _fall_f > 300:  # (the critic: 1.9 s frozen waiting for her line to end; then: show her dash, the miss and her reaction)
		_leave()


func _leave() -> void:
	if done:
		return
	done = true
	beats.append("leave")
	var screen: Vector2 = hero.global_position - (cam.global_position - Vector2(320.0, 180.0)) if cam != null else Vector2(320.0, 170.0)
	Story.drop_at = Vector2(clampf(screen.x, 60.0, 580.0), 96.0).round()  # high in the gorge's frame (FallFrame keeps his feet >= 92 px from the top)
	Story.drop_v = Vector2(hero.velocity.x * 0.5, minf(hero.velocity.y, 160.0))
	var tree: SceneTree = get_tree()
	if cam != null:
		StoryInk.focus_close = Vector2(clampf(_exit_x, 40.0, 600.0), 352.0)  # where he fell out of the frame (the critic: not on Seren)
	StoryInk.close(tree, 24, func() -> void: Story.next(tree, &"road"), 12)  # the gorge opens quickly: its walls read at once
# R57S begin


# ------------------------------------------------------------------ Run 57 S: the bridge holds (STORY > R57 NO FALL)
## GG 29 Nov: no fall, no catch. The road is walked as before (Seren ahead, her beats, bridge_1 on the deck); the rotten middle holds; she
## leads him over to the far landing; a trail goes down the far bank into the gorge (the lead's look, 00:35: "a visible way down"), and the
## ink closes on him as he walks down it out of the frame: Story.next(&"road") is the last step of STEPS_R57, so the Forest opens
## (ForestRoute.enter) with him on its floor (rooms/forest/forest.gd). OFF: the break, the fall, the catch.
const R57_ROOM_W: float = 2176.0  ## the road with its far bank (the space's own pictures end at 1920, the bridge's far anchor)
const R57_BANK_ART: String = "res://art/arenas/road/r57_far_bank.png"  ## the far bank and its trail (x 1920-2176, y 184-440), drawn in context
const R57_BANK_AT: Vector2 = Vector2(1920.0, 184.0)
const R57_LANDING: Vector2 = Vector2(1904.0, 2008.0)  ## the far landing's x span (its top on the walk line)
const R57_TREAD_W: float = 24.0  ## the trail's steps down to the right: each this wide ...
const R57_TREAD_H: float = 16.0  ## ... and this much lower than the last, seven of them, then the gorge's slope out of the frame
const R57_EXIT_X: float = 2090.0  ## the ink closes when he is this far down the trail (he walks on down out of the frame)
const R57_SEREN_PX: float = 36.0  ## Seren waits on the far landing, this far past the bridge's end
const R57_POST_ART: String = "res://art/arenas/road/r57_rail_post.png"  ## the deck's far anchor post (tools/r57s/bank_paths.py cuts it from deck_r30)
const R57_POSTS: Array[Vector2] = [Vector2(1996.0, 320.0), Vector2(2050.0, 352.0), Vector2(2098.0, 384.0), Vector2(2146.0, 416.0)]  ## feet on the landing's end and treads 1, 3, 5
const R57_RAIL_H: float = 30.0  ## the hand rope's height over a post's feet (the deck's own rail height)
const R57_SEREN_LEAD_PX: float = 64.0  ## on the bridge she keeps at least this far ahead of him (40 read as one figure: "which one is me") (she is on the landing before he reaches the steps)
const R57_SEREN_PACE: float = 1.25  ## her own pace when he is well behind (px a tick: the lead pace)
var _r57_seren_on: bool = false
var _r57_seren_walking: bool = false


## Run 57 S (the lead's look 01:07: "she should be on the landing when he reaches the steps"): from the road's last beat she walks ahead of
## him to the far landing at her lead pace, faster when he closes in (a person who ran past is caught up), then stands there facing him (her
## idle) while he goes down.
func _r57_seren_tick(hx: float) -> void:
	if seren == null or not _said_road:
		return
	_r57_seren_on = true  # the road's last beat is said: she walks herself from here (lead_to is not called with the row ON)
	var to: float = _br + R57_SEREN_PX
	var sx: float = seren.global_position.x
	if sx >= to or skipping:
		seren.global_position.x = to if skipping else sx
		if _r57_seren_walking:
			_r57_seren_walking = false
			npc_play(seren, &"idle")
			if seren.has_method(&"face"):
				seren.call(&"face", -1)  # she sees him off
		return
	var step: float = R57_SEREN_PACE
	if sx - hx < R57_SEREN_LEAD_PX:
		step = clampf(absf(hero.velocity.x) / 60.0 + (1.0 if sx < hx else 0.5), R57_SEREN_PACE, 5.0)  # he closes in (or ran past): his pace and a little more
	if not _r57_seren_walking:
		_r57_seren_walking = true
		npc_play(seren, &"walk")
		if seren.has_method(&"face"):
			seren.call(&"face", 1)
	seren.global_position.x = roundf(minf(sx + step, to))


## The bridge's hand rope from post top to post top: whole pixels, solid (the yard's rope), the deck's rail colours.
class _R57Rail extends Node2D:
	var tops: Array[Vector2] = []

	func _draw() -> void:
		for i: int in tops.size() - 1:
			var a: Vector2 = tops[i]
			var b: Vector2 = tops[i + 1]
			var n: int = int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
			for k: int in n + 1:
				var p: Vector2 = a.lerp(b, float(k) / float(maxi(n, 1))).round()
				draw_rect(Rect2(p, Vector2.ONE), Color("846870"))
				draw_rect(Rect2(p + Vector2(0.0, 1.0), Vector2.ONE), Color("5c4c4c"))
var r57_bank: StaticBody2D = null


## The far bank (row ON only): the room grows to R57_ROOM_W, the space's end wall past the deck goes, a landing and the trail's steps are solid,
## and the far bank's picture stands over them (when it exists).
func _r57_far_bank() -> void:
	room_w = R57_ROOM_W
	if bridge != null:
		var end: CollisionShape2D = bridge.get_node_or_null(^"End") as CollisionShape2D
		if end != null:
			end.disabled = true
	r57_bank = StaticBody2D.new()
	r57_bank.name = "R57FarBank"
	r57_bank.collision_layer = Actor.L_WORLD
	var rects: Array[Rect2] = [Rect2(R57_LANDING.x, floor_y, R57_LANDING.y - R57_LANDING.x, 240.0)]
	for i: int in 7:
		rects.append(Rect2(R57_LANDING.y + R57_TREAD_W * float(i), floor_y + R57_TREAD_H * float(i + 1), R57_TREAD_W, 240.0))
	rects.append(Rect2(R57_LANDING.y + R57_TREAD_W * 7.0, floor_y + R57_TREAD_H * 8.0, 400.0, 240.0))
	for r: Rect2 in rects:
		var cs: CollisionShape2D = CollisionShape2D.new()
		var sh: RectangleShape2D = RectangleShape2D.new()
		sh.size = r.size
		cs.shape = sh
		cs.position = r.get_center()
		r57_bank.add_child(cs)
	add_child(r57_bank)
	if ResourceLoader.exists(R57_BANK_ART):
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "R57FarBankArt"
		sp.texture = load(R57_BANK_ART) as Texture2D
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = R57_BANK_AT
		sp.z_index = -10  # the play layer's own depth (the deck's)
		add_child(sp)
	if ResourceLoader.exists(R57_POST_ART):  # the bridge's own anchor post and hand rope carried down beside the steps (the lead's look 01:07)
		var rail: _R57Rail = _R57Rail.new()
		rail.name = "R57Rail"
		rail.z_index = -9
		var tex: Texture2D = load(R57_POST_ART) as Texture2D
		for f: Vector2 in R57_POSTS:
			var post: Sprite2D = Sprite2D.new()
			post.texture = tex
			post.centered = false
			post.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			post.position = (f - Vector2(float(tex.get_width()) * 0.5, float(tex.get_height()))).round()
			rail.add_child(post)
			rail.tops.append((f + Vector2(0.0, -R57_RAIL_H)).round())
		add_child(rail)


func _r57_tick() -> void:
	if done:
		return
	if Story.botting():
		hero.input.scene_move_x = 0.0 if _road_hold else 0.55
	var hx: float = hero.global_position.x
	if cam != null and not cam_moving():
		cam.global_position = Vector2(roundf(clampf(hx, 320.0, room_w - 320.0)), roundf(_cam_y_at(hx)))
	_r57_seren_tick(hx)
	if not _said_1 and hx >= _bl + 40.0 and (_said_road or not Story.route30()):
		_said_1 = true
		beats.append("bridge_1")
		_bridge_1()
	if hx >= R57_EXIT_X or skipping:
		_r57_leave()


## Over the bridge and down the trail: he walks on down out of the frame while the ink closes on him, then the Forest.
func _r57_leave() -> void:
	if done:
		return
	done = true
	beats.append("r57_cross")
	hero.input.set_lock(LOCK, true)
	hero.input.scene_move_x = 0.55  # his own walk on (the lock only stops a person's keys)
	var tree: SceneTree = get_tree()
	if cam != null:
		StoryInk.focus_close = (hero.global_position - (cam.global_position - Vector2(320.0, 180.0)) + Vector2(0.0, -24.0)).round()
	StoryInk.close(tree, 48, func() -> void: Story.next(tree, &"road"), 24)
# R57S end
