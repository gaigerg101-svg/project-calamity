class_name ColourScript
extends Node
## Run 16 lane C, session 2: the finale's colour script, played from data (data/colour_script.json; the table in lane E's
## docs/design/FINALE_WORLD.md, section 5, is the contract). For the phase and stage that are on it holds four colours: the GRADE (what the
## space's layers are multiplied by), the KEY light, the SKY (top, horizon) and the FOG. A stage change (Events.boss_stage_changed) blends
## from the old row to the new one over the row's `blend_f` ticks (90), and starts on ONE cue that lights a single layer for a few ticks (a
## lightning stroke in the rose window, the sky going pale): never the whole screen, never a full-screen flash.
## What it drives today: the arena layers (ArenaStack.colours: the plates, the light layer, the blockout sky) and the Fall's cliff strip. With
## no plates and no paintings on screen it changes nothing, so the plain rooms look as they did. F2 DESIRE > COLOUR SCRIPT turns it off.

signal changed(phase: StringName, stage: int)
signal cue_fired(phase: StringName, stage: int, layer: StringName)

const PATH: String = "res://data/colour_script.json"
const PALETTE: String = "res://art/palette.json"
const ROW: StringName = &"r16c_colour_script"
const TAB: String = "DESIRE"

static var _data: Dictionary = {}
static var _pal: Dictionary[String, Color] = {}

var stacks: Dictionary[StringName, ArenaStack] = {}  ## the arena stack of each phase
var timeline: FallTimeline = null
var phase: StringName = &""  ## the phase the fight is in (the room sets it); the values below are that phase's
var stage: int = 0
## Run 16 C s4 (the Cloister-to-Fall join, FINALE_WORLD C3 line 6): while the view tilts down the cliff the sky is ONE picture going from the
## Cloister's last stage to the Fall's first: 0 = the Cloister's, 1 = the Fall's. The room sets it from the scene's own clock.
var pan_k: float = 0.0
var grade: Color = Color.WHITE  ## the colours now
var key: Color = Color.WHITE
var sky_top: Color = Color.WHITE
var sky_low: Color = Color.WHITE
var fog: Color = Color.WHITE
var blend_left: int = 0  ## ticks left of the blend (tests)
var cues: int = 0  ## cues fired so far (tests)
## Every phase keeps its own colours and its own blend: the three spaces stand in one world, so the Hall goes on blending to its last stage
## while the fight is already the Cloister's (the Hall is still in shot from the Lip).
var tracks: Dictionary[StringName, Track] = {}


class Track:
	extends RefCounted
	var stage: int = -1
	var from: Array[Color] = []
	var to: Array[Color] = []
	var now: Array[Color] = []
	var n: int = 1
	var left: int = 0


static func data() -> Dictionary:
	if _data.is_empty():
		_data = _read(PATH)
	return _data


static func _read(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	var v: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
	return v as Dictionary if v is Dictionary else {}


## A palette colour by name (art/palette.json, master and extended). Unknown names are white, and the test fails on them.
static func named(id: String) -> Color:
	if _pal.is_empty():
		var p: Dictionary = _read(PALETTE)
		for list: String in ["master", "extended"]:
			for row: Variant in (p.get(list, []) as Array):
				_pal[String((row as Dictionary)["name"])] = Color(String((row as Dictionary)["hex"]))
	return _pal.get(id, Color.WHITE) as Color


static func has_name(id: String) -> bool:
	named("ink")
	return _pal.has(id)


## The row for a phase and stage ({} when the script has none).
static func row(phase_id: StringName, stage_n: int) -> Dictionary:
	var rows: Array = (data().get("phases", {}) as Dictionary).get(String(phase_id), []) as Array
	for r: Variant in rows:
		if int((r as Dictionary).get("stage", -1)) == stage_n:
			return r as Dictionary
	return {}


## A row as its four colours: grade (white mixed toward the named colour by its percent), key, sky top, sky horizon, fog.
static func colours_of(r: Dictionary) -> Array[Color]:
	if r.is_empty():
		return [Color.WHITE, Color.WHITE, ArenaBlockout.SKY_TOP, ArenaBlockout.SKY_LOW, ArenaBlockout.FOG]
	var g: Array = r.get("grade", ["steel", 0]) as Array
	var sky: Array = r.get("sky", []) as Array
	return [
		Color.WHITE.lerp(named(String(g[0])), clampf(float(g[1]) / 100.0, 0.0, 1.0)),
		named(String(r.get("key", "steel"))),
		named(String(sky[0])) if sky.size() >= 1 else ArenaBlockout.SKY_TOP,
		named(String(sky[sky.size() - 1])) if sky.size() >= 1 else ArenaBlockout.SKY_LOW,
		named(String(r.get("fog", "steel"))),
	]


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func luma(c: Color) -> float:
	return c.r * 0.299 + c.g * 0.587 + c.b * 0.114


## The rule that never changes: what stands behind the fighters is never brighter than `lavender`. A brighter colour is brought down to
## lavender's lightness, keeping its hue (the dawn stays rose and peach, only darker; the sun's disc and a window's glass are not behind them).
static func capped(c: Color) -> Color:
	var top: float = luma(named("lavender"))
	var y: float = luma(c)
	if y <= top or y <= 0.0001:
		return c
	return Color(c.r * top / y, c.g * top / y, c.b * top / y, c.a)


const RIM_OVER: float = 1.45  ## his rim's lightness against lavender's (the brightest the band behind him may be)

## The hero's rim for a key light colour: the key itself, never darker than steel at 60% (he always reads).
static func rim_for(key_col: Color) -> Color:
	var floor_y: float = luma(named("steel")) * 0.6
	var c: Color = key_col if luma(key_col) >= floor_y else key_col.lerp(named("steel"), 0.6)
	# Run 16 C s3 (critic B2: "he is grey on the grey plates"): a rim the plates cannot match. Nothing behind the fighters is brighter than
	# lavender, so his rim is always at least RIM_OVER times lavender's lightness: the key's own hue, lifted towards white as far as that takes.
	var need: float = luma(named("lavender")) * RIM_OVER
	var y: float = luma(c)
	if y < need:
		var w: Color = named("white")
		c = c.lerp(w, clampf((need - y) / maxf(luma(w) - y, 0.001), 0.0, 1.0))
	return c


## The five colours a phase shows now: grade, key, sky top, sky horizon, fog (the stage's row, or its blend).
func now(phase_id: StringName) -> Array[Color]:
	var tr: Track = tracks.get(phase_id, null) as Track
	if tr == null or tr.now.is_empty():
		return ColourScript.colours_of({})
	return tr.now


func _ready() -> void:
	if not F2Tunables.has(ROW):
		F2Tunables.add_toggle(TAB, ROW, "COLOUR SCRIPT", "ON (Run 16): at each health stage of the finale the colours change: the grade of the whole picture, the key light and his rim, the sky and the fog blend over 1.5 s to that stage's (data/colour_script.json), started by one cue (lightning in a window or in the sky, never the whole screen). In the plain rooms and on the arena layers. OFF: each room keeps one look", true)
	process_physics_priority = 109  # before the arena stacks place and draw
	Events.boss_stage_changed.connect(_on_boss_stage_changed)


func _exit_tree() -> void:
	if Events.boss_stage_changed.is_connected(_on_boss_stage_changed):
		Events.boss_stage_changed.disconnect(_on_boss_stage_changed)


func _on_boss_stage_changed(_boss: Node, phase_id: StringName, stage_n: int) -> void:
	if phase_id == phase:
		set_state(phase_id, stage_n)


## To a phase and stage; `phase_id` becomes the phase the fight is in. `instant`: no blend and no cue (a room start, a checkpoint).
func set_state(phase_id: StringName, stage_n: int, instant: bool = false) -> void:
	var r: Dictionary = ColourScript.row(phase_id, stage_n)
	var tr: Track = tracks.get(phase_id, null) as Track
	if tr == null:
		tr = Track.new()
		tracks[phase_id] = tr
		instant = true
	var same: bool = tr.stage == stage_n
	tr.stage = stage_n
	tr.to = ColourScript.colours_of(r)
	if instant or same:
		tr.from = tr.to
		tr.now = tr.to
		tr.left = 0
	else:
		tr.from = tr.now
		tr.n = maxi(int(r.get("blend_f", data().get("blend_f", 90))), 1)
		tr.left = tr.n
		var cue: Dictionary = r.get("cue", {}) as Dictionary
		if int(cue.get("f", 0)) > 0 and String(cue.get("layer", "")) != "" and ColourScript.on():
			cues += 1
			if stacks.has(phase_id) and is_instance_valid(stacks[phase_id]):
				stacks[phase_id].cue(StringName(String(cue["layer"])), named(String(cue["colour"])), int(cue["f"]))
			cue_fired.emit(phase_id, stage_n, StringName(String(cue["layer"])))
	phase = phase_id
	stage = stage_n
	_apply(phase_id)
	changed.emit(phase, stage)


## One tick of a phase's blend, shown on its layers.
func _apply(phase_id: StringName) -> void:
	var tr: Track = tracks[phase_id]
	if tr.left <= 0:
		tr.now = tr.to  # at the end of a blend the row's own colours, exactly
	else:
		var u: float = 1.0 - float(tr.left) / float(tr.n)
		var mix: Array[Color] = []
		for i: int in tr.to.size():
			mix.append(tr.from[i].lerp(tr.to[i], u))
		tr.now = mix
	var use: bool = ColourScript.on()
	# Run 16 C s3 (measured on the blockout stills: the Fall's dawn plate was luma 159 against lavender's 113): the plates' sky is capped too
	var sky: Array[Color] = [ColourScript.capped(tr.now[2]), ColourScript.capped(tr.now[3]), ColourScript.capped(tr.now[4])]
	var none: Array[Color] = []
	if stacks.has(phase_id) and is_instance_valid(stacks[phase_id]):
		stacks[phase_id].colours(tr.now[0] if use else Color.WHITE, tr.now[1] if use else Color.WHITE, sky if use else none)
	if timeline != null and phase_id == &"fall":
		timeline.colour_bone = tr.now[0] if use else Color.WHITE
	if phase_id == phase:
		grade = tr.now[0]
		key = tr.now[1]
		sky_top = tr.now[2]
		sky_low = tr.now[3]
		fog = tr.now[4]
		blend_left = tr.left


## The grade of the whole picture (the plain game: PostGrade's tint over the world and the fighters, never the HUD, never HDR light): it eases to
## the grade of the phase the fight is in, so walking from the Hall into the Cloister never jumps the colours.
var screen_grade: Color = Color.WHITE
var _post: PostGrade = null
var _post_was_on: bool = false


func _physics_process(_delta: float) -> void:
	for id: StringName in tracks.keys():
		var tr: Track = tracks[id]
		if tr.left > 0:
			tr.left -= 1
		_apply(id)
	var use: bool = ColourScript.on() and tracks.has(phase)
	var want: Color = tracks[phase].now[0] if use else Color.WHITE
	screen_grade = want if absf(want.r - screen_grade.r) + absf(want.g - screen_grade.g) + absf(want.b - screen_grade.b) < 0.004 else screen_grade.lerp(want, 0.06)
	if _post == null or not is_instance_valid(_post):
		_post = get_tree().get_first_node_in_group(&"post_grade") as PostGrade
	if _post != null and (use or _post_was_on):
		_post.set_mood(1.0, 1.0, screen_grade)
		_post_was_on = use