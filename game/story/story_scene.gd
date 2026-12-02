class_name StoryScene
extends Node2D
## Run 27 T: what the story's short scenes share (rooms/story/home, cliff): lane W's space (rooms/story/spaces/<id>.tscn, its Marker2D spots)
## or a grey placeholder until it lands, the hero (input locked: a scene walks him with InputSampler.scene_move_x), lane S's Seren and Corvin
## (game/npc/<who>.tscn) or a placeholder figure, a camera that eases between points by whole pixels (never snaps, never zooms), and a
## tick clock (wait_f) so a scene plays the same in a walk and in a test.

const HERO_SCENE: String = "res://game/actors/hero.tscn"
const SPACES: String = "res://rooms/story/spaces/%s.tscn"
const NPC: String = "res://game/npc/%s.tscn"
const LOCK: StringName = &"story"
const FLOOR_Y: float = 320.0

var space: Node2D = null
var hero: Hero = null
var cam: Camera2D = null
var room_w: float = 640.0
var floor_y: float = FLOOR_Y
var placeholder: bool = false  ## true when lane W's space was not there (a grey block room)
var f: int = 0
var _cam_from: Vector2 = Vector2.ZERO
var _cam_to: Vector2 = Vector2.ZERO
var _cam_f: int = 0
var _cam_n: int = 0
var skipping: bool = false  ## Esc: the rest of the scene at once (each beat ends at its first tick)
var _skip_held: int = 0  ## Run 33 S: ticks Esc has been held (SkipHold)
var _skip_armed: bool = false  ## Esc went up once since the scene began


func build_space(id: String) -> void:
	var p: String = SPACES % id
	if ResourceLoader.exists(p):
		space = (load(p) as PackedScene).instantiate() as Node2D
		space.name = "Space"
		add_child(space)
		room_w = float(space.get_meta(&"room_w", 640.0))
		var fy: Marker2D = space.get_node_or_null(^"FloorY") as Marker2D
		floor_y = fy.position.y if fy != null else float(space.get_meta(&"floor_y", FLOOR_Y))
		return
	placeholder = true
	space = Node2D.new()
	space.name = "Space"
	add_child(space)
	var back: Polygon2D = Polygon2D.new()  # a plain grey block room: the scene's flow before lane W's art lands
	back.color = Color("2e2742")
	back.polygon = PackedVector2Array([Vector2(0, 0), Vector2(room_w, 0), Vector2(room_w, floor_y), Vector2(0, floor_y)])
	back.z_index = -40
	space.add_child(back)
	var ground: Polygon2D = Polygon2D.new()
	ground.color = Color("1a1526")
	ground.polygon = PackedVector2Array([Vector2(0, floor_y), Vector2(room_w, floor_y), Vector2(room_w, 400), Vector2(0, 400)])
	ground.z_index = -39
	space.add_child(ground)
	var body: StaticBody2D = StaticBody2D.new()
	body.name = "Floor"
	body.collision_layer = 1
	var cs: CollisionShape2D = CollisionShape2D.new()
	var r: RectangleShape2D = RectangleShape2D.new()
	r.size = Vector2(room_w + 200.0, 40.0)
	cs.shape = r
	cs.position = Vector2(room_w * 0.5, floor_y + 20.0)
	body.add_child(cs)
	space.add_child(body)


## A marker of the space (world px), or `fallback` when the space has none.
func spot(n: String, fallback: Vector2) -> Vector2:
	if space != null and space.has_method(&"spot"):  # lane W's StorySpace: spot(&"Name") -> the marker's global position
		var v: Variant = space.call(&"spot", StringName(n))
		if v is Vector2 and v != Vector2.INF and v != Vector2.ZERO:  # StorySpace.spot answers ZERO for a marker it lacks (Run 28: the fallback then)
			return v as Vector2
	var m: Node2D = space.find_child(n, true, false) as Node2D if space != null else null
	if m != null:
		return m.global_position
	var m2: Node2D = space.get_node_or_null(NodePath(n)) as Node2D if space != null else null
	return m2.global_position if m2 != null else fallback


func build_hero(at: Vector2, face: int = 1) -> Hero:
	var was: bool = HeroHud.enabled
	HeroHud.enabled = false  # a cutscene: no bars
	hero = (load(HERO_SCENE) as PackedScene).instantiate() as Hero
	hero.name = "Hero"
	add_child(hero)
	HeroHud.enabled = was
	hero.global_position = at
	hero.facing = face
	hero.input.set_lock(LOCK, true)
	if Story.scale28():
		ContactShadow.attach(hero, 16)  # Run 28 O (SCALE.md): his feet on the floor line, a contact shadow under them
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	fx.add_to_group(&"fx_layer")
	add_child(fx)
	return hero


## Lane S's figure (game/npc/seren.tscn, corvin.tscn: play(clip), say_at(), face(dir)) or a placeholder of the same shape.
func build_npc(who: String, at: Vector2, face: int = -1) -> Node2D:
	var p: String = NPC % who
	var n: Node2D = null
	if ResourceLoader.exists(p):
		n = (load(p) as PackedScene).instantiate() as Node2D
	else:
		n = _StandIn.new()
		(n as _StandIn).tall = 44.0 if who == "seren" else 40.0
		(n as _StandIn).tint = Color("8f80f0") if who == "seren" else Color("9c6a42")
	n.name = who.capitalize()
	add_child(n)
	n.global_position = at
	if Story.scale28():
		ContactShadow.attach(n, 22 if who.begins_with("corvin") else 16)  # Run 28 O (SCALE.md); Corvin's stool is wider than a stance
	if n.has_method(&"face"):
		n.call(&"face", face)
	return n


static func npc_play(n: Node2D, clip: StringName) -> void:
	if n != null and is_instance_valid(n) and n.has_method(&"play"):
		n.call(&"play", clip)


func build_camera(at: Vector2) -> Camera2D:
	cam = Camera2D.new()
	cam.name = "StoryCam"
	cam.position_smoothing_enabled = false
	cam.zoom = Vector2.ONE
	add_child(cam)
	cam.global_position = at.round()
	cam.make_current()
	return cam


## Eases the camera's centre to `to` over `n` ticks (smoothstep, whole px).
func cam_ease(to: Vector2, n: int) -> void:
	if cam == null:
		return
	_cam_from = cam.global_position
	_cam_to = to.round()
	_cam_f = 0
	_cam_n = maxi(n, 1)


func cam_moving() -> bool:
	return _cam_f < _cam_n


func _tick_cam() -> void:
	if cam == null or _cam_f >= _cam_n:
		return
	_cam_f += 1
	var k: float = float(_cam_f) / float(_cam_n)
	k = k * k * (3.0 - 2.0 * k)
	cam.global_position = _cam_from.lerp(_cam_to, k).round()


## Waits `n` physics ticks (cut short by Esc: skipping).
func wait_f(n: int) -> void:
	for i: int in n:
		if skipping or not is_inside_tree():
			return
		await get_tree().physics_frame


## Waits until the story's ink has opened (a line never types under the iris), then `extra` ticks.
func ink_clear(extra: int = 12) -> void:
	for i: int in 240:
		if skipping or not is_inside_tree() or not StoryInk.up():
			break
		await get_tree().physics_frame
	await wait_f(extra)


## Hides a hero's HUD (cutscenes show none; the critic flags every pop).
static func hide_hud(h: Node) -> void:
	var hh: CanvasLayer = h.get_node_or_null(^"HeroHud") as CanvasLayer if h != null else null
	if hh != null:
		hh.visible = false


## Run 30 S (leftover: the evening's and the bridge's lines timed to the music): waits for the Lullaby's next bar (Music.bar), at most
## `max_f` ticks (never stalls a scene when the conductor is silent, skipped or a test runs).
func on_bar(max_f: int = 120) -> void:
	if skipping or not Music.conductor_playing():
		return
	var hit: Array[bool] = [false]
	var cb: Callable = func(_i: int) -> void: hit[0] = true
	Music.bar.connect(cb)
	for i: int in max_f:
		if hit[0] or skipping or not is_inside_tree():
			break
		await get_tree().physics_frame
	if Music.bar.is_connected(cb):
		Music.bar.disconnect(cb)
	bar_waits += 1


var bar_waits: int = 0  ## tests


## Says a line and waits for it (a skip ends it).
func line(id: String, speaker: Node2D, hold_s: float = -1.0) -> void:
	if skipping:
		return
	var l: StoryLines = StoryLines.say(id, speaker, hold_s)
	if l == null:
		return
	while is_inside_tree() and StoryLines.busy() and StoryLines.current == l and not skipping:
		await get_tree().physics_frame
	if skipping:
		StoryLines.skip()


## Walks `who` (the hero: his own run through scene_move_x; an npc: its walk clip) to x, at most `max_f` ticks.
func walk_to(who: Node2D, x: float, max_f: int = 240, speed: float = 1.2) -> void:
	if who == null:
		return
	var d: int = 1 if x > who.global_position.x else -1
	if who == hero:
		hero.input.scene_move_x = float(d) * 0.55
		for i: int in max_f:
			if skipping or not is_inside_tree() or (hero.global_position.x - x) * float(d) >= 0.0:
				break
			await get_tree().physics_frame
		hero.input.scene_move_x = 0.0
		return
	if who.has_method(&"face"):
		who.call(&"face", d)
	npc_play(who, &"walk")
	var fx: float = who.global_position.x
	var i: int = 0
	var held: bool = false
	var held_f: int = 0
	while i < max_f:
		if skipping or not is_inside_tree() or (fx - x) * float(d) >= 0.0:
			break
		if StoryLines.speaking(who) and held_f < 900:  # Run 32 S: a speaker stands still while it talks (meta talk_walk: the scene needs it)
			if not held:
				held = true
				npc_play(who, &"idle")
			held_f += 1
			await get_tree().physics_frame
			continue
		if held:
			held = false
			npc_play(who, &"walk")
		i += 1
		fx += float(d) * speed
		who.global_position.x = roundf(fx)  # whole pixels
		await get_tree().physics_frame
	if skipping:
		who.global_position.x = x
	who.global_position = who.global_position.round()
	npc_play(who, &"idle")


# ------------------------------------------------------------------ Run 31 S (GG note 2: Seren walks off screen, never parked at its edge)
const F2_LEAVES: StringName = &"r31s_seren_leaves"
const LEAD_PX: float = 120.0  ## a lead walks at most this far ahead of him (well inside the screen)


static func leaves_on() -> bool:
	if not F2Tunables.has(F2_LEAVES):
		F2Tunables.add_toggle("STORY", F2_LEAVES, "R31 SEREN LEAVES", "ON (Run 31, GG note 2): when a scene sends Seren ahead she keeps a short lead on him (never parked at the screen's edge), and when she goes she walks right off the screen or through the door and is gone. OFF: Run 30 (she walks to a spot and waits there)", true)
	return F2Tunables.get_b(F2_LEAVES, true)


## Walks `who` toward `x` as a lead: she only walks while she is less than LEAD_PX ahead of him (so she never waits at the screen's edge).
func lead_to(who: Node2D, x: float, max_f: int = 1800, speed: float = 1.25) -> void:
	if who == null or not leaves_on():
		await walk_to(who, x, mini(max_f, 1400), speed)
		return
	var d: int = 1 if x > who.global_position.x else -1
	if who.has_method(&"face"):
		who.call(&"face", d)
	var fx: float = who.global_position.x
	var walking: bool = false
	for i: int in max_f:
		if skipping or not is_inside_tree() or (fx - x) * float(d) >= 0.0:
			break
		var ahead: float = (fx - hero.global_position.x) * float(d)
		var go: bool = ahead < LEAD_PX and not StoryLines.speaking(who)  # Run 32 S: she stands while she talks
		if go != walking:
			walking = go
			npc_play(who, &"walk" if go else &"idle")
			if not go and who.has_method(&"face"):
				who.call(&"face", -d)  # she looks back for him
			elif go and who.has_method(&"face"):
				who.call(&"face", d)
		if go:
			fx += float(d) * speed
			who.global_position.x = roundf(fx)
		await get_tree().physics_frame
	if skipping:
		who.global_position.x = x
	who.global_position = who.global_position.round()
	npc_play(who, &"idle")


## She leaves: walks to `door_x` and is gone through it (hidden), or with door_x = NAN right off the screen's edge and gone.
func exit_npc(who: Node2D, door_x: float = NAN, max_f: int = 600, speed: float = 1.2) -> void:
	if who == null:
		return
	var x: float = door_x
	if is_nan(x):
		var right: float = (cam.global_position.x if cam != null else 320.0) + 320.0
		x = right + 24.0
	await walk_to(who, x, max_f, speed)
	if is_instance_valid(who):
		who.visible = false


## Where he is on the screen (his chest), for an iris centred on him.
func hero_screen() -> Vector2:
	if hero == null or cam == null:
		return Vector2(320.0, 180.0)
	return (hero.global_position - (cam.global_position - Vector2(320.0, 180.0)) + Vector2(0.0, -24.0)).round()


func _physics_process(_d: float) -> void:
	f += 1
	_tick_cam()
	if f == 1 and Story.route28() and StoryInk.up() and hero != null and StoryInk.focus_open == Vector2(320.0, 180.0):
		StoryInk.focus_open = hero_screen()  # the critic: every iris opens on him (unless the last scene matched a point: the town window -> the hearth)
	if hero != null and not Story.awake:  # before the spar's awakening his eye is dark (the opening's own rule)
		var e: EyeTrail = EyeTrail.of(hero)
		if e != null:
			e.lit = false
	if f > 20 and not skipping:  # Run 33 S: Esc / Jump held 0.6 s skips the scene (a tap or a click never does)
		var down: bool = Input.is_action_pressed(&"pause")
		_skip_armed = _skip_armed or not down
		_skip_held = SkipHold.advance(_skip_held, down and _skip_armed)
		if SkipHold.done(_skip_held):
			skipping = true


## A placeholder figure (lane S's art replaces it by path): a dark standing shape, feet at the origin, the same API.
class _StandIn extends Node2D:
	var tall: float = 44.0
	var tint: Color = Color("8f80f0")
	var facing: int = -1

	func play(_clip: StringName) -> void:
		pass

	func face(d: int) -> void:
		facing = d

	func say_at() -> Vector2:
		return global_position + Vector2(0.0, -tall - 12.0)

	func _draw() -> void:
		draw_rect(Rect2(-6.0, -tall, 12.0, tall), Color("1a1526"))
		draw_rect(Rect2(-5.0, -tall + 1.0, 10.0, tall - 1.0), tint.darkened(0.55))
		draw_rect(Rect2(-4.0, -tall - 8.0, 8.0, 8.0), tint.darkened(0.35))

	func _ready() -> void:
		queue_redraw()
