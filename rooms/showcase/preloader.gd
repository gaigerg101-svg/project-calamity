class_name Preloader
extends Node
## Run 19 lane C (brief: "fix Run 18's hitches (174 ms in the Fall; 107-112 ms at loads) with preloading"). The title is the calm moment:
## while it shows, this loads in the background everything the BEGIN run would otherwise load in the middle of the fight:
##   the finale and the opening scenes (threaded; Showcase changes to the loaded PackedScene, no load on the key press)
##   every arena picture (art/arenas/**: the Hall, the Cloister, the Fall's strip, clouds and the shared sky), threaded, put in ArenaStack's
##   cache, so a stage change or the fall's next band never loads from disk mid-fight
##   Desire's sheets, and its TRUE FORM made once (the outline-flash sheet is built on the CPU the first time the form is set: the
##   Fall's 174 ms hitch at the end of the fight), on a hidden drawing that is freed after
## One request per frame is started and one result collected per frame (no frame does all the work). F2 MENU > PRELOAD AT THE TITLE.

const ROW: StringName = &"r19c_preload"
const SCENES: Array[String] = ["res://rooms/finale/finale.tscn", "res://rooms/finale/opening.tscn"]
const ART_ROOTS: Array[String] = ["res://art/arenas/", "res://assets/bosses/desire_r15/", "res://assets/bosses/desire_true/", "res://assets/cutscenes/", "res://assets/approved/cutscenes/"]  ## Run 21: + the hand catch (it loaded 22 drawings on the catch)
const SHADER_ROOTS: Array[String] = ["res://game/"]
const WARM_SKIP: Array[String] = ["element_arc.gdshader"]  ## passes TEXTURE into a function: the compiler logs an engine error for it (it is compiled when an arc first draws, as before)
const WARM_F: int = 20  ## frames the shader-warm sprites are drawn (under the title's dark, never seen)

static var warmed_true: bool = false
static var loaded: Dictionary = {}  ## path -> true once in the cache (tests, the report)
static var keep: Array[Resource] = []  ## every preloaded resource, held so the cache keeps it (a dropped one would load again)
static var shaders_warmed: int = 0  ## canvas shaders drawn once at the title (tests)

var queue: Array[String] = []
var pending: Array[String] = []
var done: bool = false
var frames: int = 0
var _true_step: int = 0
var _warm: Node = null


static func attach(host: Node) -> Preloader:
	var p: Preloader = Preloader.new()
	p.name = "Preloader"
	host.add_child(p)
	return p


func _ready() -> void:
	Chain.restore_outside()  # Run 24 B: a game closed mid-chain gets the player's own xp and purse back at the title (no-op otherwise)
	for s: String in SCENES:
		if not loaded.has(s):
			queue.append(s)
	for root: String in ART_ROOTS:
		_scan(root)


func _scan(dir: String) -> void:
	var d: DirAccess = DirAccess.open(dir)
	if d == null:
		return
	for f: String in d.get_files():
		if f.ends_with(".png.import"):
			if f.contains("_r24"):
				continue  # Run 25 lead: the frozen Run 24 room pictures load only with WORLD > R25 ROOM PROPS off (28 files the title no longer spends time on)
			var path: String = dir + f.trim_suffix(".import")
			if not loaded.has(path):
				queue.append(path)
	for sub: String in d.get_directories():
		_scan(dir + sub + "/")


func _process(_delta: float) -> void:
	# R60F begin
	if R60Scope.frame() and _r60_hold():  # Run 60 F (M1): with UI > R60 FRAME ON nothing loads or warms while the title's eye intro plays
		return
	# R60F end
	frames += 1
	if not queue.is_empty():
		var path: String = queue.pop_front()
		if DisplayServer.get_name() == "headless":
			# Run 36 P0: Godot's headless dummy renderer creates textures without a lock; a picture loaded on a worker thread while the main thread
			# makes another one raced it ("Parameter t is null" at texture_2d_initialize, 4 lines, intermittent, headless exe starts only).
			# Headless (tests, the exe's start check) loads on the main thread, one a frame; a window keeps the threaded loads.
			_keep(path, load(path))
		elif ResourceLoader.load_threaded_request(path) == OK:
			pending.append(path)
	for i: int in range(pending.size() - 1, -1, -1):
		var path: String = pending[i]
		var st: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var res: Resource = ResourceLoader.load_threaded_get(path)
			pending.remove_at(i)
			_keep(path, res)
			break  # one result a frame
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			pending.remove_at(i)
	if queue.is_empty() and pending.is_empty():
		if _shader_f < WARM_F:
			_warm_shaders()
		elif RoomLights.warm_step(self):
			pass  # Run 25 L: the rooms' light pictures and the lit pipelines (a room's first entry built them: part of the Yard's 1.5 s frame)
		elif Chain.prebake_rewards_step():
			pass  # Run 25 A: the rewards' dyes baked ahead, one hero strip a frame (the Yard's altar baked them all in one 2.4 s frame)
		elif Chain.warm_finale_step():
			pass  # Run 24 B: the Hall's light-shaft pictures, one a frame (the chain's door into the Hall must not build them)
		elif Chain.warm_step(_room_warm):
			pass  # Run 24 B: the chain's rooms' enemies, one type a frame, while the title stands
		elif _room_warm < 12 and (Trials.data().get("rooms", []) as Array).size() > _room_warm + 1:
			_room_warm += 1
		else:
			_warm_true_form()


# R60F begin
## Run 60 F (M1): the Preloader's host is the title: while its intro plays (card "title", card_f < INTRO_F) the Preloader waits. Any other
## host (a test, a room) never waits.
func _r60_hold() -> bool:
	var t: ShowcaseTitle = get_parent() as ShowcaseTitle
	return t != null and t.card == &"title" and not t.intro_done()


# R60F end
## Desire's true form, set once on a hidden drawing (its sheets and the outline-flash sheet stay in DesireVisual's static cache).
func _warm_true_form() -> void:
	# R60F begin
	if R60Scope.frame() and not warmed_true:  # Run 60 F (M1): two ~170 ms frames on the standing menu; Chain.warm_desire_start builds the sheet on a thread at BEGIN
		done = true
		return
	# R60F end
	if warmed_true or done:
		done = true
		return
	match _true_step:
		0:
			DesireVisual.load_assets()
			_warm = DesireVisual.new()
			(_warm as CanvasItem).visible = false
			add_child(_warm)
			_true_step = 1
		1:
			(_warm as DesireVisual).set_form(&"true")
			_true_step = 2
		_:
			_warm.queue_free()
			_warm = null
			warmed_true = true
			done = true


var _shader_f: int = 0
var _room_warm: int = 0
var _shader_layer: CanvasLayer = null


## The first time a canvas shader draws, the GPU builds its pipeline: a 100+ ms frame mid-fight (the freeze, the ride). Every canvas_item
## shader under game/ draws once on a 1 px sprite in a CanvasLayer under the title's dark (layer -100: drawn, never seen), for WARM_F frames.
func _warm_shaders() -> void:
	# R60F begin
	if R60Scope.frame():  # Run 60 F (M1): one shader a frame (all at once was one 1,671 ms frame on a cold exe, a press on the menu waited that long)
		_r60_warm_shader_step()
		return
	# R60F end
	_shader_f += 1
	if _shader_f == 1:
		_shader_layer = CanvasLayer.new()
		_shader_layer.name = "ShaderWarm"
		_shader_layer.layer = -100
		add_child(_shader_layer)
		var img: Image = Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 1))
		var tex: ImageTexture = ImageTexture.create_from_image(img)
		var paths: Array[String] = []
		for root: String in SHADER_ROOTS:
			_shaders_in(root, paths)
		var x: int = 0
		for path: String in paths:
			var sh: Shader = load(path) as Shader
			if sh == null or sh.get_mode() != Shader.MODE_CANVAS_ITEM:
				continue
			var m: ShaderMaterial = ShaderMaterial.new()
			m.shader = sh
			var spr: Sprite2D = Sprite2D.new()
			spr.texture = tex
			spr.centered = false
			spr.position = Vector2(float(4 + (x % 60) * 3), float(4 + (x / 60) * 3))
			spr.material = m
			_shader_layer.add_child(spr)
			x += 1
		shaders_warmed = x
	elif _shader_f >= WARM_F and _shader_layer != null:
		_shader_layer.queue_free()
		_shader_layer = null


# R60F begin
var _r60_paths: Array[String] = []
var _r60_i: int = -1
var _r60_tex: ImageTexture = null


## One canvas shader loaded and drawn a frame on a 2 px sprite under the title's dark; WARM_F frames after the last, the layer goes.
func _r60_warm_shader_step() -> void:
	if _r60_i < 0:
		_r60_i = 0
		_shader_layer = CanvasLayer.new()
		_shader_layer.name = "ShaderWarm"
		_shader_layer.layer = -100
		add_child(_shader_layer)
		var img: Image = Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 1))
		_r60_tex = ImageTexture.create_from_image(img)
		for root: String in SHADER_ROOTS:
			_shaders_in(root, _r60_paths)
		return
	while _r60_i < _r60_paths.size():
		var sh: Shader = load(_r60_paths[_r60_i]) as Shader
		_r60_i += 1
		if sh == null or sh.get_mode() != Shader.MODE_CANVAS_ITEM:
			continue
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = sh
		var spr: Sprite2D = Sprite2D.new()
		spr.texture = _r60_tex
		spr.centered = false
		spr.position = Vector2(float(4 + (shaders_warmed % 60) * 3), float(4 + (shaders_warmed / 60) * 3))
		spr.material = m
		_shader_layer.add_child(spr)
		shaders_warmed += 1
		return
	_shader_f += 1
	if _shader_f >= WARM_F and _shader_layer != null:
		_shader_layer.queue_free()
		_shader_layer = null


# R60F end
func _shaders_in(dir: String, out: Array[String]) -> void:
	var d: DirAccess = DirAccess.open(dir)
	if d == null:
		return
	for f: String in d.get_files():
		if f.ends_with(".gdshader") and not WARM_SKIP.has(f):
			out.append(dir + f)
	for sub: String in d.get_directories():
		_shaders_in(dir + sub + "/", out)


func _keep(path: String, res: Resource) -> void:
	loaded[path] = true
	if res == null:
		return
	keep.append(res)
	if res is Texture2D and path.begins_with(ArenaStack.art_dir):
		ArenaStack._tex[path] = res as Texture2D
	elif res is PackedScene:
		Showcase.preloaded[path] = res as PackedScene
