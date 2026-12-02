class_name ArenaStack
extends Node2D
## Run 16 lane C: the layer stack of one arena, and the folder GG's paintings drop into (art/arenas/README.md).
##   far        the far backdrop, the "incredible view" (opaque)          slowest
##   mid_far    the far middle                                            .
##   mid_near   the near middle                                           .
##   (play)     the room itself: floor, walls, fighters                   1 : 1
##   fg         foreground silhouettes, in front of everything            faster than the room
##   light      light and weather, ADDED over the play layer              1 : 1
## Each layer is one plate bigger than the screen. Its parallax rate is not a number someone picks: it follows from the plate's size, so that the plate
## exactly spans the arena's view (a 768 px wide plate in a 1152 px wide view scrolls at a quarter of the room's speed). A bigger PNG just scrolls more.
## What a layer shows for stage N (s0 100%, s1 about 66%, s2 about 33%, s3 the phase is won):
##   1. art/arenas/<phase>/s<N>/<layer>.png if it is there, else the nearest earlier stage's PNG (Run 17: only with F2 ARENA ART on, the default);
##   2. else the grey blockout plate (ArenaBlockout), but only with F2 DESIRE > ARENA BLOCKOUT on (default OFF: GG's rule is no backgrounds);
##   3. else nothing: the room looks exactly as it did before this system.
## Stages follow Events.boss_stage_changed(boss, phase, stage). A change is an ordered-dither dissolve from the old plate to the new one over
## TRANSITION_F ticks in 8 steps, stone falling through the frame, and a light shake. Whole pixels; the plates are never scaled or rotated.

signal stage_set(stage: int)

const ROW: StringName = &"r16c_arena_blockout"
const LABEL_ROW: StringName = &"r16c_arena_labels"
## Run 17 C (GG's answer to Run 16's question 1: "the plates are replaced by real backgrounds"): the painted layers show by default;
## F2 DESIRE > ARENA ART OFF is GG's escape hatch back to the plain rooms. The grey plates (ARENA BLOCKOUT) stay a debug switch only.
const ART_ROW: StringName = &"r17c_arena_art"
const TAB: String = "DESIRE"
const SCREEN: Vector2 = Vector2(640.0, 360.0)
const LAYERS: Array[StringName] = [&"far", &"mid_far", &"mid_near", &"fg", &"light"]
## Behind the fighters: Desire draws at z -1, the wings at about z -3, the room's dressing at -9. The room's plain back wall sits at -14, behind all.
const Z: Dictionary[StringName, int] = {&"far": -13, &"mid_far": -12, &"mid_near": -11, &"fg": 8, &"light": 9}
const BACK_WALL_Z: int = -14
const CRUMBLE_Z: int = -8
const TAG_Z: int = 11  ## the blockout labels: over the room, under the UI's canvas layers
const LAST_STAGE: int = 3
const TRANSITION_F: int = 48
const DISSOLVE_STEPS: int = 8
const CHUNKS: int = 18
const CHUNK_F: int = 80
## The plate sizes (px) per phase. The play space and the view are the room's; docs/design/ARENA_BRIEF.md repeats these for GG.
## A layer a phase does not list is not part of that arena (the Fall's middle and foreground are the depth timeline's: game/world/arena/fall_timeline.gd).
const SIZES: Dictionary = {
	&"chamber": {&"far": Vector2i(768, 400), &"mid_far": Vector2i(896, 440), &"mid_near": Vector2i(1024, 504), &"fg": Vector2i(1408, 672), &"light": Vector2i(1152, 568)},
	&"ledge": {&"far": Vector2i(832, 400), &"mid_far": Vector2i(1024, 432), &"mid_near": Vector2i(1280, 496), &"fg": Vector2i(2536, 702), &"light": Vector2i(1904, 588)},
	&"fall": {&"far": Vector2i(904, 496), &"light": Vector2i(1056, 480)},
}
## Px of a plate kept for the layer's own `shift` (the Fall's far sky swings 160 px in the turn and its horizon rises 96 px): not counted in its rate.
const SLACK: Dictionary = {&"fall": {&"far": Vector2i(160, 96)}}
## Run 16 C, session 2 (FINALE_WORLD.md 3, "Sky"): ONE far sky for the whole finale: storm, sea of cloud, far spires, the dead god. Every phase's
## `far` layer is a crop of the same source picture (art/arenas/shared/s<N>/far.png, SHARED_SIZE), so the sky through the Hall's windows and
## its breach, the Cloister's sky and the Fall's sky after the turn are the same sky. A phase's own far.png still wins over the shared one.
const SHARED_SIZE: Vector2i = Vector2i(1064, 496)
## The crops: the dead god stands 880 px from the picture's left. The Hall (768 wide) and the Cloister (832 wide) both start 232 px in, so it is
## whole in their right third; the Fall (904 wide, 160 of it for the turn) starts 160 px in.
## The shared sky has four pictures of its own (s0 the storm with the god hidden, s1 the god revealed on the lit horizon, s2 the storm torn
## open with the moon behind it, s3 the dawn). Which one a phase shows at each of ITS stages (FINALE_WORLD.md 3.1 and 5): the Hall only ever
## sees the storm; the Cloister reveals the god at 66% and tears the sky open at 33%; the Fall is under storm cloud, then sees the god above
## the cloud deck, then the dawn.
const SKY_STATE: Dictionary[StringName, Array] = {&"chamber": [0, 0, 0, 0], &"ledge": [0, 1, 2, 2], &"fall": [0, 1, 3, 3]}
const SHARED_CROP: Dictionary[StringName, Vector2i] = {&"chamber": Vector2i(232, 0), &"ledge": Vector2i(232, 0), &"fall": Vector2i(160, 0)}
const LAYER_SHADER: String = "res://game/shaders/arena_layer.gdshader"
const LIGHT_SHADER: String = "res://game/shaders/arena_light.gdshader"

static var art_dir: String = "res://art/arenas/"  ## tests point this at a scratch folder
static var _tex: Dictionary[String, Texture2D] = {}

var phase: StringName = &"chamber"
var view: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)  ## the world rect the camera can show in this arena
var cut_x: float = 1000000.0  ## the plates are not drawn at or east of this world x (`cut_east`)
## Run 16 C s4 (the Cloister-to-Fall join): the far sky is too far away to move, so while this is on the FAR layer stays on the screen when the
## view leaves this arena's own rect (it used to stop at the rect's edge: a hard line where one arena's sky ended and the next began).
var free_far: bool = false
var cam: PixelCamera = null
var stage: int = 0
var layers: Dictionary[StringName, Layer] = {}
var transition_f: int = 0  ## ticks left of the stage change (0: none)
var changes: int = 0  ## stage changes played so far (tests)
var chunks: Array[Vector4] = []  ## the crumble: x, y, vy, size (world px)
var _chunk_f: int = 0
var _crumble: Crumble = null
var _was_on: bool = false
var _was_labels: bool = false
var _was_art: bool = true


static func register_f2() -> void:
	if not F2Tunables.has(ART_ROW):
		F2Tunables.add_toggle(TAB, ART_ROW, "ARENA ART", "ON (Run 17, GG: the plates are replaced by real backgrounds): the Hall, the Cloister and the Fall show their painted layers (art/arenas/). OFF: the plain rooms as before Run 17 (GG's no-backgrounds look)", true)
	if not F2Tunables.has(LABEL_ROW):
		F2Tunables.add_toggle(TAB, LABEL_ROW, "ARENA LABELS", "OFF (Run 16, critic: labels printed across the Hall read as debug): the blockout plates are clean flat silhouettes. ON: each plate also carries one small line of text: what goes there and how big its PNG must be (only with ARENA BLOCKOUT on)", false)
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle(TAB, ROW, "ARENA BLOCKOUT", "OFF (GG: no backgrounds until he says so): the plain rooms. ON: flat grey placeholder plates on every arena layer (far, mid far, mid near, foreground, light), each with a label of what goes there and its size, so the layers, the parallax and the stage changes can be seen before the paintings exist. A PNG in art/arenas/ always shows, with or without this", false)


## The painted layers show (F2 DESIRE > ARENA ART, default ON).
static func art_on() -> bool:
	return F2Tunables.get_b(ART_ROW, true)


static func blockout_on() -> bool:
	return F2Tunables.get_b(ROW, false)


## The plates' text labels (what goes there, the PNG's size): their own switch, OFF by default, so the blockout is clean silhouettes.
static func labels_on() -> bool:
	return F2Tunables.get_b(LABEL_ROW, false)


## Which of the shared sky's four pictures `phase_id` shows at its stage `stage_n`.
static func sky_state(phase_id: StringName, stage_n: int) -> int:
	var row: Array = SKY_STATE.get(phase_id, [0, 1, 2, 3]) as Array
	return int(row[clampi(stage_n, 0, row.size() - 1)])


## Forgets every picture it has loaded: a room calls this once before it builds its stacks, so a PNG dropped in since the last load is found
## (and the three stacks of one room then share one loaded picture of the shared sky).
static func rescan() -> void:
	_tex.clear()


## Builds the stack for `phase_id` in `room`. `view_rect` is the world rect the camera can show there.
static func make(room: Node2D, phase_id: StringName, view_rect: Rect2, camera: PixelCamera) -> ArenaStack:
	register_f2()
	var s: ArenaStack = ArenaStack.new()
	s.name = "Arena_%s" % String(phase_id)
	s.phase = phase_id
	s.view = view_rect
	s.cam = camera
	room.add_child(s)
	return s


## The painting for a layer at a stage: its own PNG, else the nearest earlier stage's. Null: none was dropped in.
static func find_art(phase_id: StringName, stage_n: int, layer: StringName) -> Texture2D:
	for s: int in range(clampi(stage_n, 0, LAST_STAGE), -1, -1):
		var t: Texture2D = _load("%s%s/s%d/%s.png" % [art_dir, String(phase_id), s, String(layer)])
		if t != null:
			return t
	return null


## The imported texture, or (a PNG dropped in before the next import, or a scratch folder) the file itself.
static func _load(path: String) -> Texture2D:
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = null
	if path.begins_with("res://") and ResourceLoader.exists(path):
		t = load(path) as Texture2D
	else:
		var disk: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(disk):
			var img: Image = Image.load_from_file(disk)
			if img != null and not img.is_empty():
				t = ImageTexture.create_from_image(img)
	_tex[path] = t
	return t


func _ready() -> void:
	process_physics_priority = 110  # after the camera (100): the plates sit where this tick's view is, never a frame behind
	var sizes: Dictionary = SIZES.get(phase, {}) as Dictionary
	var slack: Dictionary = SLACK.get(phase, {}) as Dictionary
	for id: StringName in LAYERS:
		var l: Layer = Layer.new()
		l.name = String(id)
		l.id = id
		l.phase = phase
		l.in_arena = sizes.has(id)
		l.spec_size = sizes.get(id, Vector2i(640, 360)) as Vector2i
		l.slack = Vector2(slack.get(id, Vector2i.ZERO) as Vector2i)
		if id == &"far":
			l.crop = SHARED_CROP.get(phase, Vector2i.ZERO) as Vector2i
		l.z_index = Z[id]
		add_child(l)
		layers[id] = l
	_crumble = Crumble.new()
	_crumble.name = "Crumble"
	_crumble.stack = self
	_crumble.z_index = CRUMBLE_Z
	add_child(_crumble)
	Events.boss_stage_changed.connect(_on_boss_stage_changed)
	_was_on = ArenaStack.blockout_on()
	_was_art = ArenaStack.art_on()
	set_stage(0, true)
	_place()


func _exit_tree() -> void:
	if Events.boss_stage_changed.is_connected(_on_boss_stage_changed):
		Events.boss_stage_changed.disconnect(_on_boss_stage_changed)


func _on_boss_stage_changed(_boss: Node, phase_id: StringName, stage_n: int) -> void:
	if phase_id == phase:
		set_stage(stage_n)


## The colour script (game/world/arena/colour_script.gd): `grade` multiplies every plate, `key` colours the light layer, the blockout sky takes
## `sky_now` (top, horizon, fog).
func colours(grade: Color, key: Color, sky_now: Array[Color]) -> void:
	for id: StringName in LAYERS:
		layers[id].colours(key if id == &"light" else grade, sky_now)


## Run 16 C s4: this arena's far sky comes in over the one behind it, `k` 0..1 in 16 steps of the ordered dither (C3's tilt: the Fall's sky
## over the Cloister's, both held on the screen by `free_far`). 1 = whole, as ever.
func pan_in(k: float) -> void:
	if layers.has(&"far") and transition_f <= 0:
		layers[&"far"].set_dissolve(ceilf(clampf(k, 0.0, 1.0) * 16.0) / 16.0, true)


## Run 16 C s4: a stroke of the storm's lightning: the FAR layer alone is lit for `ticks` (a lift of its own colours, over 1.0: it is light),
## and for those ticks its blockout sky shows the dead god on the horizon whatever the stage (the lightning is what shows it).
const STRIKE_LIGHT: Color = Color(1.14, 1.14, 1.24)  ## Run 17 C: with the painted sky the far layer fills most of the screen (C3 strip: a near full-screen lavender wash at 1.35): a lift, not a flash


func strike(ticks: int) -> void:
	if layers.has(&"far"):
		layers[&"far"].strike(STRIKE_LIGHT, ticks)


## The colour script's cue: ONE layer shows `c` for `ticks` (never the whole screen).
func cue(layer: StringName, c: Color, ticks: int) -> void:
	if layers.has(layer):
		layers[layer].cue(c, ticks)


## True while any layer draws something (a PNG or a plate).
func showing() -> bool:
	for id: StringName in LAYERS:
		if layers[id].showing:
			return true
	return false


## To stage `n` (0..3). `instant`: no transition (a room start, a checkpoint, the blockout switch).
static var _storm_sound_f: int = -1  ## one storm-break sound a frame, however many stacks share the sky


func set_stage(n: int, instant: bool = false) -> void:
	n = clampi(n, 0, LAST_STAGE)
	if n == stage and not instant:
		return
	if not instant and ArenaStack.sky_state(phase, stage) == 0 and ArenaStack.sky_state(phase, n) != 0 and Engine.get_physics_frames() != _storm_sound_f:
		_storm_sound_f = Engine.get_physics_frames()
		Music.cue(&"sfx_storm_break")  # Run 19 C: the storm breaks open (a silent hook until GG picks a sound: data/music/cues.json)
	stage = n
	var on: bool = ArenaStack.blockout_on()
	for id: StringName in LAYERS:
		layers[id].to_stage(n, on, instant)
	if instant:
		transition_f = 0
	else:
		transition_f = TRANSITION_F
		changes += 1
		_start_crumble()
		if cam != null:
			cam.add_trauma(&"light")
	_apply_dissolve()
	stage_set.emit(n)


func _start_crumble() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 160 + stage * 7 + changes
	var tl: Vector2 = _cam_top_left()
	chunks.clear()
	for i: int in CHUNKS:
		chunks.append(Vector4(tl.x + rng.randf_range(20.0, SCREEN.x - 20.0), tl.y - rng.randf_range(4.0, 150.0), rng.randf_range(1.0, 3.0), float(rng.randi_range(2, 6))))
	_chunk_f = CHUNK_F


func _cam_top_left() -> Vector2:
	if cam == null or not is_instance_valid(cam):
		return view.position
	return Vector2(cam.base_pos()) - SCREEN * 0.5


func _place() -> void:
	var tl: Vector2 = _cam_top_left()
	for id: StringName in LAYERS:
		layers[id].place(tl, view, free_far and id == &"far")


## The dissolve's share shown now: 8 hard steps, never a smooth fade.
func dissolve_k() -> float:
	if transition_f <= 0:
		return 1.0
	return ceilf((1.0 - float(transition_f) / float(TRANSITION_F)) * float(DISSOLVE_STEPS)) / float(DISSOLVE_STEPS)


## Run 16 C s3: the plates end at this world x (the Hall's, once its east wall is broken open: the hole shows the outside's layers, not the
## Hall's own far wall). A cut in the layers' shader on whole world pixels; the labels are not cut.
func cut_east(world_x: float) -> void:
	cut_x = world_x
	for id: StringName in LAYERS:
		layers[id].set_cut(world_x)


## Run 17 C (critic B2): the plates are cut only inside the hole: row r (world y y0 + r) from `lefts[r]` east. Above and beside it the Hall's
## painting carries on to its east wall.
func cut_rows(y0: float, lefts: Array[int]) -> void:
	var img: Image = Image.create(maxi(1, lefts.size()), 1, false, Image.FORMAT_RF)
	for r: int in lefts.size():
		img.set_pixel(r, 0, Color(float(lefts[r]), 0.0, 0.0))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	for id: StringName in LAYERS:
		layers[id].set_cut_rows(tex, y0, lefts.size())


func _apply_dissolve() -> void:
	var k: float = dissolve_k()
	for id: StringName in LAYERS:
		layers[id].set_dissolve(k, transition_f > 0)


func _physics_process(_delta: float) -> void:
	var on: bool = ArenaStack.blockout_on()
	var lab: bool = ArenaStack.labels_on()
	var art: bool = ArenaStack.art_on()
	if on != _was_on or lab != _was_labels or art != _was_art:
		_was_on = on
		_was_labels = lab
		_was_art = art
		set_stage(stage, true)  # F2 ARENA BLOCKOUT or ARENA LABELS flipped: the plates and their labels come or go at once
	if transition_f > 0:
		transition_f -= 1
		_apply_dissolve()
	if _chunk_f > 0:
		_chunk_f -= 1
		for i: int in chunks.size():
			var c: Vector4 = chunks[i]
			c.z += 0.3
			c.y += c.z
			chunks[i] = c
		if _chunk_f == 0:
			chunks.clear()
		_crumble.queue_redraw()
	for id: StringName in LAYERS:
		layers[id].tick()
	_place()


## One layer: the plate now (`cur`) and, during a stage change, the plate it is leaving (`old`).
class Layer:
	extends Node2D
	var id: StringName = &""
	var phase: StringName = &""
	var spec_size: Vector2i = Vector2i(640, 360)
	var size: Vector2i = Vector2i(640, 360)  ## the plate's size now (a PNG's own size when one shows)
	var rate: Vector2 = Vector2.ZERO  ## how fast it scrolls against the room: 0 = fixed to the screen, 1 = with the room
	var stage: int = 0
	var showing: bool = false
	var painted: bool = false  ## a dropped-in PNG shows (not a blockout plate)
	var in_arena: bool = true  ## false: this phase has no such layer
	var slack: Vector2 = Vector2.ZERO  ## px of the plate kept for `shift`
	var shift: Vector2 = Vector2.ZERO  ## the layer's own move (the Fall's far sky: the turn and the rising horizon), whole px
	var crop: Vector2i = Vector2i.ZERO  ## a far layer: where its crop of the shared sky starts
	var shared: bool = false  ## the shared sky's PNG shows (cropped), not the phase's own
	var sky: Array[Color] = []  ## the colour script's sky for a blockout far plate: top, horizon, fog (empty: plain greys)
	var cue_f: int = 0  ## ticks left of the colour script's cue on this layer
	var cue_color: Color = Color.WHITE
	var tint: Color = Color.WHITE  ## the colour script's grade (or key light, on the light layer)
	var cur: Face = null
	var old: Face = null
	var tag: Face = null  ## the blockout plate's label, drawn over every layer

	func _ready() -> void:
		cur = _face("Cur")
		old = _face("Old")
		old.visible = false
		tag = Face.new()
		tag.name = "Tag"
		tag.label_only = true
		tag.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tag.z_as_relative = false
		tag.z_index = ArenaStack.TAG_Z
		tag.visible = false
		add_child(tag)

	func _face(n: String) -> Face:
		var f: Face = Face.new()
		f.name = n
		f.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load(ArenaStack.LIGHT_SHADER if id == &"light" else ArenaStack.LAYER_SHADER) as Shader
		f.material = m
		add_child(f)
		return f

	func to_stage(n: int, blockout: bool, instant: bool) -> void:
		if not instant:
			var swap: Face = old
			old = cur
			cur = swap
			move_child(cur, get_child_count() - 1)
		stage = n
		var art: bool = ArenaStack.art_on()
		var tex: Texture2D = ArenaStack.find_art(phase, n, id) if art else null
		shared = false
		if tex == null and id == &"far" and art:
			tex = ArenaStack.find_art(&"shared", ArenaStack.sky_state(phase, n), id)  # the one far sky: this phase shows its crop of it
			shared = tex != null
		painted = tex != null
		showing = in_arena and (painted or blockout)
		size = spec_size if (shared or not painted) else Vector2i(tex.get_size())
		cur.setup(phase, id, n, size, tex, showing and not painted)
		cur.region = Rect2(Vector2(crop), Vector2(size)) if shared else Rect2()
		cur.sky = sky
		cur.crop = crop
		cur.visible = showing
		old.visible = not instant and (old.tex != null or old.plate)
		tag.setup(phase, id, n, size, null, showing and not painted)
		tag.crop = crop
		tag.visible = showing and not painted and ArenaStack.labels_on()

	## The colour script: `grade` multiplies the plate; a blockout far plate also takes the sky's colours (top, horizon, fog).
	func colours(grade: Color, sky_now: Array[Color]) -> void:
		tint = grade
		if id == &"far" and sky_now != sky:
			sky = sky_now
			cur.sky = sky
			if cur.plate:
				cur.queue_redraw()
		_apply_tint()

	## The colour script's cue: this layer alone shows `c` for `ticks` (a lightning stroke in the window, the sky going pale): never the whole screen.
	func cue(c: Color, ticks: int) -> void:
		cue_color = c
		cue_f = ticks
		_apply_tint()

	## Lightning on this layer: lit for `ticks`, the god shown on a blockout sky.
	func strike(c: Color, ticks: int) -> void:
		cue(c, ticks)
		if cur.plate and not cur.god:
			cur.god = true
			cur.queue_redraw()
		# Run 19 C (brief: "lightning that briefly shows the dead god's silhouette"): on the painted shared sky, a stroke while the storm
		# hides the god (sky state 0) shows the picture where it stands on the horizon (state 1) for the stroke's ticks
		if shared and painted and _flash_saved == null and ArenaStack.sky_state(phase, stage) == 0:
			var lit: Texture2D = ArenaStack.find_art(&"shared", 1, id)
			if lit != null:
				_flash_saved = cur.tex
				cur.tex = lit
				cur.queue_redraw()
				god_flashes += 1

	var _flash_saved: Texture2D = null
	var god_flashes: int = 0  ## tests: strokes that showed the god

	func tick() -> void:
		if cue_f > 0:
			cue_f -= 1
			if cue_f == 0:
				_apply_tint()
				if cur.god:
					cur.god = false
					cur.queue_redraw()
				if _flash_saved != null:
					cur.tex = _flash_saved
					_flash_saved = null
					cur.queue_redraw()

	func _apply_tint() -> void:
		var c: Color = cue_color if cue_f > 0 else tint  # on the two plates, not on the label
		cur.modulate = c
		old.modulate = c

	func set_cut(world_x: float) -> void:
		(cur.material as ShaderMaterial).set_shader_parameter(&"cut_x", world_x)
		(old.material as ShaderMaterial).set_shader_parameter(&"cut_x", world_x)

	func set_cut_rows(tex: Texture2D, y0: float, n: int) -> void:
		for f: Face in [cur, old]:
			var m: ShaderMaterial = f.material as ShaderMaterial
			if m.shader.resource_path == ArenaStack.LIGHT_SHADER:
				m.set_shader_parameter(&"cut_x", BreachView.min_x())  # the light layer keeps the plain cut
				continue
			m.set_shader_parameter(&"cut_tex", tex)
			m.set_shader_parameter(&"cut_rows", true)
			m.set_shader_parameter(&"cut_y0", y0)
			m.set_shader_parameter(&"cut_n", n)

	func set_dissolve(k: float, running: bool) -> void:
		(cur.material as ShaderMaterial).set_shader_parameter(&"k", k)
		(cur.material as ShaderMaterial).set_shader_parameter(&"inverse", false)
		(old.material as ShaderMaterial).set_shader_parameter(&"k", k)
		(old.material as ShaderMaterial).set_shader_parameter(&"inverse", true)
		if not running:
			old.visible = false

	## Puts the plate where this view needs it. `tl` is the camera's top-left (world px), `view` the arena's view rect.
	func place(tl: Vector2, view: Rect2, free: bool = false) -> void:
		var scroll: Vector2 = (view.size - ArenaStack.SCREEN).max(Vector2.ZERO)
		var o: Vector2 = (tl - view.position).clamp(Vector2.ZERO, scroll)
		var extra: Vector2 = Vector2(size) - slack - ArenaStack.SCREEN
		rate = Vector2(extra.x / scroll.x if scroll.x > 0.0 else 0.0, extra.y / scroll.y if scroll.y > 0.0 else 0.0).max(Vector2.ZERO)
		var pad: Vector2 = (-extra * 0.5).max(Vector2.ZERO)  # a plate smaller than the screen sits in its middle
		# `shift` travels inside the slack: x from +slack.x (the plate's left edge on the view's) to 0 (the plate slack.x px further west), y
		# from 0 down to -slack.y (the plate risen into its bottom slack). Either way the plate still covers the view
		position = (view.position + o * (Vector2.ONE - rate) + pad + Vector2(shift.x - slack.x, shift.y)).round()
		if free:
			position += ((tl - view.position) - o).round()  # outside the view it goes with the screen
			# Run 17 C (C3's tilt: a hard vertical seam where the Fall's sky came in over the Cloister's): a free far plate always covers
			# the whole screen, so the two skies cross-dither over all of it, never with an edge inside the frame
			if float(size.x) >= ArenaStack.SCREEN.x:
				position.x = clampf(position.x, tl.x + ArenaStack.SCREEN.x - float(size.x), tl.x)
			if float(size.y) >= ArenaStack.SCREEN.y:
				position.y = clampf(position.y, tl.y + ArenaStack.SCREEN.y - float(size.y), tl.y)


## What one plate draws: the PNG, or the grey blockout.
class Face:
	extends Node2D
	var phase: StringName = &""
	var layer: StringName = &""
	var stage: int = 0
	var size: Vector2i = Vector2i.ZERO
	var tex: Texture2D = null
	var plate: bool = false
	var label_only: bool = false
	var region: Rect2 = Rect2()  ## the part of `tex` to draw (the shared sky's crop); no area: the whole picture
	var sky: Array[Color] = []
	var crop: Vector2i = Vector2i.ZERO
	var god: bool = false  ## a lightning stroke: the far sky shows the dead god whatever the stage

	func setup(p: StringName, l: StringName, s: int, sz: Vector2i, t: Texture2D, as_plate: bool) -> void:
		phase = p
		layer = l
		stage = s
		size = sz
		tex = t
		plate = as_plate
		queue_redraw()

	func _draw() -> void:
		if label_only:
			if plate:
				ArenaBlockout.draw_label(self, phase, layer, stage, size, crop)
		elif tex != null and region.has_area():
			draw_texture_rect_region(tex, Rect2(Vector2.ZERO, region.size), region)
		elif tex != null:
			draw_texture(tex, Vector2.ZERO)
		elif plate:
			ArenaBlockout.draw(self, phase, layer, stage, size, crop, sky, god)


## The stone that falls through the frame at a stage change (behind the fighters).
class Crumble:
	extends Node2D
	const STONE: Color = Color("292636")
	const STONE_HI: Color = Color("4b4357")
	var stack: ArenaStack = null

	func _draw() -> void:
		if stack == null:
			return
		for c: Vector4 in stack.chunks:
			draw_rect(Rect2(roundf(c.x), roundf(c.y), c.w, c.w - 1.0), STONE)
			draw_rect(Rect2(roundf(c.x), roundf(c.y), c.w, 1.0), STONE_HI)
