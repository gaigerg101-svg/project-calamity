class_name DesireVisual
extends Node2D
## Desire's drawing (Night 02 B3): the body sheet, an emissive glow layer above it (halo, eyes, veins: a gold that pulses when a
## blow is coming) and a white OUTLINE flash made from the body's alpha (Run 17 A). Whole pixels only: region rects of one sheet, flip_h for the other side (the art is drawn toward +x), no scale, no
## rotation. The MoveRunner drives it during an attack (show_drawing); the Golem's own states play looping and one-shot
## animations from the pose tables' tick maps (tools/boss_art/export_desire.mjs wrote them).

signal anim_finished(anim: StringName)

const DIR: String = "res://assets/approved/bosses/desire/"
## Run 15 C: her new body (direction C, THE HUNGER: the critic's pick; tools/r15/desire_build.py). Same schema, every Run 14 name kept as an alias
## over the new drawings, plus lane A's pose names (docs/design/DESIRE_FIGHT.md section 8). F2 DESIRE > DESIRE LOOK R15 (default ON; OFF = the Run 14
## sprite). Read once, when her sheet first loads: change it, then reload the room.
const DIR_R15: String = "res://assets/bosses/desire_r15/"
const LOOK_ROW: StringName = &"r15c_desire_look"
const GLOW_HDR: float = 2.4  ## the glow layer's colour is lifted above 1.0 so the 2D glow catches it (only emissive pixels live there)
const RED_GLOW: Color = Color(3.0, 0.8, 0.55)   ## the halo goes red-gold before a dodge-only blow
const GOLD_GLOW: Color = Color(2.4, 1.8, 0.3)  ## and gold before a parryable one. Run 16 B: blue under 1 (was 1.6: the halo arc is plain bone-white in the base art now, and a white pixel times 1.6 blue stays white on screen); session 3: no brighter than the glow at rest (was 3.4: the Build 1 critic saw a round bloom behind the halo on the gold tell; the arc turns gold, it does not swell)

## Run 16 B: its TRUE FORM (pick A, the catch grown) is a second sheet in the same schema (tools/r16b/true_form.py). It appears only at the end
## of the Fall: set_form(&"true"), play(&"true_form_shift") once, then idle. set_form(&"") is look C again.
const DIR_TRUE: String = "res://assets/bosses/desire_true/"
const TRUE_ROW: StringName = &"r16b_true_form"
static var _forms: Dictionary = {}  ## form -> {meta, body, glow, flash}

static var _meta: Dictionary = {}
static var _dir: String = ""  ## the sheet loaded (DIR or DIR_R15)
static var _body_tex: Texture2D = null
static var _glow_tex: Texture2D = null
static var _flash_tex: Texture2D = null

var body: Sprite2D = Sprite2D.new()
var glow: Sprite2D = Sprite2D.new()
var flipped: bool = false
var anim: StringName = &""
var drawing: int = 0
var driven: bool = false  ## true while a MoveRunner chooses the drawings
var finished: bool = false
var _held_f: int = 0  ## ticks a finished (non-looping) clip has held its end

var _t: int = 0
var _flash_f: int = 0
var _tell: StringName = &""
var _tell_f: int = 0
var _glow_on: bool = true
var form: StringName = &""  ## &"" = look C (or the Run 14 sprite), &"true" = the true form
var _fm: Dictionary = {}  ## the other form's sheet while one is on ({} = the shared look C sheet)
var rest_glow: Color = Color(GLOW_HDR, GLOW_HDR, GLOW_HDR, 1.0)  ## Run 13 A: the glow at rest; the finale sets it to ivory, so her halo turns gold only during a gold tell


## Run 18 B (brief, phase 3: "an afterimage on fast moves"): AFTER copies of its drawing, the positions and drawings of 2, 4 and 6 ticks
## ago, flat wine and dithered thinner the older they are; shown while it moves faster than AFTER_PX a tick (or `afterimage` is forced on
## by a move), never on a slow drift. Behind its body. F2 DESIRE > AFTERIMAGE (ON).
const AFTER_ROW: StringName = &"r18b_afterimage"
## Run 18 B (the crawl checked in lane A's Cloister: it played `crawl` while nearly still, 0.1 px a tick, legs stepping in place, and
## `crawl_fast` at 3 px a tick against a stride drawn for 1.3): the crawl's drawings advance with how far it really moves, so a planted
## hand stays planted. Rate = speed / the stride's own speed, from half (still: a slow weight shift, each drawing 12 ticks) to double.
const PACE_ROW: StringName = &"r18b_crawl_pace"
const CHAIN_ROW: StringName = &"r20b_clip_chain"  ## Run 20 B: F2 DESIRE > CHAINED CLIPS SKIP THE SHARED DRAWING (ON)
const PACE_STRIDE: Dictionary = {&"crawl": 0.7, &"crawl_fast": 1.3}  ## px a tick at which the drawn stride does not slide
var _pace_x: float = INF
var _pace_acc: float = 0.0

## Run 19 B, STEP0 (GG, Run 18: "the tall form shows up again in the Cloister after the transformation"): every clip carries a FORM tag
## (data/bosses/desire_forms.json, tools/r19b/forms.py): tall (the Hall), transition (the transformation and its crash out), monster (the
## Cloister), winged (the Fall). Once the transformation has unfolded (or the finale is on the Cloister or the Fall), the FORM LOCK is
## monster (winged in the Fall): a tall clip asked for plays the locked form's own (idle -> the Hunger's crouch, hurt -> its flinch), and a
## tall-only drawing never shows (that tick shows the locked form's drawing instead). F2 DESIRE > FORM LOCK (ON).
const FORMS_PATH: String = "res://data/bosses/desire_forms.json"
const FORM_ROW: StringName = &"r19b_form_lock"
static var _form_data: Dictionary = {}
static var _tall_only: Dictionary = {}
var form_lock: StringName = &""  ## &"" none (the Hall), &"monster", &"winged"
var transformed: bool = false  ## the transformation has unfolded: the tall form is gone for good
var lock_swaps: int = 0  ## tests: tall clips / drawings it refused under the lock
var _drive_clip: StringName = &""  ## Run 19 B: the tall clip a MoveRunner drives under the lock, and its ticks so far
var _drive_t: int = 0
var form_log: Dictionary = {}  ## tests: clip -> its form tag, for every clip played (or driven) while a lock was on


static func form_data() -> Dictionary:
	if _form_data.is_empty() and FileAccess.file_exists(FORMS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FORMS_PATH))
		if parsed is Dictionary:
			_form_data = parsed as Dictionary
			for v: Variant in (_form_data.get("tall_only", []) as Array):
				_tall_only[int(v)] = true
	return _form_data


## The form tag of a clip ("tall", "transition", "monster", "winged"; "true" for the true form's own sheet; "" unknown).
static func form_of(clip: StringName) -> String:
	var c: String = String(clip).get_slice("@", 0)
	return String((form_data().get("forms", {}) as Dictionary).get(c, ""))


static func is_tall_only(idx: int) -> bool:
	form_data()
	return _tall_only.has(idx) or _x_tall.has(idx)  # R47: _x_tall is empty unless a fluid row is ON


static func form_lock_on() -> bool:
	return F2Tunables.get_b(FORM_ROW, true)


## The clip a locked form plays for `a` (a itself when it is allowed).
func locked_clip(a: StringName) -> StringName:
	if form_lock == &"" or form != &"" or not form_lock_on():
		return a
	var f: String = form_of(a)
	if f != "tall":
		return a
	var sw: Dictionary = form_data().get("swap_" + String(form_lock), {}) as Dictionary
	var to: StringName = StringName(String(sw.get(String(a), sw.get("*", "idle"))))
	lock_swaps += 1
	return to if has_anim(to) else a


## Run 19 B: the lock follows the finale's stage: the Fall = winged; the Cloister, or anything after the transformation's unfold = monster.
func _update_lock() -> void:
	if anim == &"p1_transform" and _t >= (anim_ticks(anim) * 3) / 5 or anim == &"t_crash":
		transformed = true
	var o: Node = get_parent()
	var st: Variant = o.get(&"stage") if o != null else null
	if st == null:
		form_lock = &"monster" if transformed else form_lock
		return
	if st == &"fall":
		form_lock = &"winged"
	elif st in [&"walk", &"ledge", &"offer", &"finisher", &"t2"] or transformed:  # Run 19 B (final critic: tall and winged at the grab): every Cloister stage, t2 included (a checkpoint start never saw the transformation)
		form_lock = &"monster"
	else:
		form_lock = &""


func _log_form(a: StringName) -> void:
	if form_lock != &"" and form == &"":
		form_log[String(a).get_slice("@", 0)] = form_of(a)
## Run 19 B (the lead, GG's Hall spot: the dithered copies read as a big dotted ghost, like the "dotted backing" GG hated): TWO SOLID
## darkened copies (no checker), 3 ticks apart; the older one darker. F2 DESIRE > AFTERIMAGE SOLID (ON; OFF = Run 18's three dithered).
const AFTER_N: int = 3
const AFTER_SOLID_N: int = 2
const AFTER_SOLID_ROW: StringName = &"r19b_after_solid"
const AFTER_SOLID_DARK: Array[float] = [0.6, 0.78]
const AFTER_SOLID_TINT: Color = Color("241f36")
const AFTER_STEP: int = 2  ## ticks between two copies
const AFTER_PX: float = 5.0
const AFTER_KEEP: Array[float] = [0.4, 0.22, 0.1]  ## lighter (Run 18 B, the Snatch in the Hall: three heavier copies read as a red cloud)
const AFTER_SHADER: String = "res://game/bosses/desire_afterimage.gdshader"
var afterimage: bool = false  ## a move asks for the copies whatever its speed
var after_shown: int = 0  ## copies on screen last tick (tests)
var _after: Array[Sprite2D] = []
var _hist: Array[Dictionary] = []  ## newest first: {p, rect, off, flip}


func _init() -> void:
	name = "Visual"


func _ready() -> void:
	load_assets()
	r47_refresh()  # R47: merge the extension for the phases whose rows are ON
	for s: Sprite2D in [body, glow]:
		s.centered = false
		s.region_enabled = true
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(s)
	body.name = "Body"
	glow.name = "Glow"
	body.texture = _body_tex
	glow.texture = _glow_tex
	glow.self_modulate = Color(GLOW_HDR, GLOW_HDR, GLOW_HDR, 1.0)
	glow.add_to_group(LightRoom.EMISSIVE_GROUP)  # the halo, the eyes and the veins glow even in the dark
	var sh: Shader = load(AFTER_SHADER) as Shader
	for k: int in AFTER_N:
		var a: Sprite2D = Sprite2D.new()
		a.name = "After%d" % k
		a.centered = false
		a.region_enabled = true
		a.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		a.top_level = true
		a.z_index = -1
		a.visible = false
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter(&"keep", AFTER_KEEP[k])
		a.material = mat
		add_child(a)
		_after.append(a)
	play(&"idle")


static func register_f2() -> void:
	F2Tunables.add_toggle("DESIRE", LOOK_ROW, "DESIRE LOOK R15", "ON (Run 15): her new body, the starved god who stalks on all fours (direction C), key drawings for the Chamber poses. OFF: the Run 14 sprite. Reload the room after a change", true)
	F2Tunables.add_toggle("DESIRE", PACE_ROW, "CRAWL PACE", "ON (Run 18): the crawl's steps follow how fast it really moves (no feet sliding, no stepping in place at full rate). OFF: one drawing step every tick of the clip", true)
	F2Tunables.add_toggle("DESIRE", FORM_ROW, "FORM LOCK", "ON (Run 19, GG: the tall form came back in the Cloister): once the transformation has unfolded, only the monster's drawings play (the crouch, the crawl, its flinch) and only winged ones in the Fall; the tall form only in the Hall. OFF: any clip a caller asks for", true)
	F2Tunables.add_toggle("DESIRE", BREATH_ROW, "HOLD BREATHES", "ON (Run 19): when a move outlasts its drawn clip, its last pose breathes between the clip's last two drawings (6 ticks each) instead of one drawing held. OFF: the last drawing held", true)
	F2Tunables.add_toggle("DESIRE", CHAIN_ROW, "CHAINED CLIPS", "ON (Run 20): a clip that opens on the drawing already on screen starts at its first new drawing (a recovery ending on a pose and the next cast opening on it were one 14-18 tick hold). OFF: every clip from its first tick", true)
	F2Tunables.add_toggle("DESIRE", SMEAR_ROW, "STRIKE SMEAR", "ON (Run 19): on a fast strike two solid copies of its drawing, leaned to night dusk, fill the gap behind it for a tick (a drawn smear). OFF: none", true)
	F2Tunables.add_toggle("DESIRE", AFTER_SOLID_ROW, "AFTERIMAGE SOLID", "ON (Run 19): the afterimage is two solid darkened copies of its last drawings (no dotted checker). OFF: Run 18's three dithered copies", true)
	F2Tunables.add_toggle("DESIRE", AFTER_ROW, "AFTERIMAGE", "ON (Run 18): on a fast move (over 5 px a tick, or when a move asks) three dithered wine copies of its last drawings trail it: phase 3 reads. OFF: none", true)
	# R47 begin: the three per-phase rows of the fluid drawings (OFF = Run 37's drawings exactly)
	F2Tunables.add_toggle("DESIRE", &"r47f_fluid_hall", "R47 FLUID HALL", "ON (Run 47, the lead's look 23 Nov): the Hall's tall-form clips play the Run 47 drawings (pixminimax segments pinned on the r15 key poses, atlas extension assets/bosses/desire_r47): one continuous float, a pose change every sampled frame. Same ticks, tells and timings. OFF: Run 37's drawings exactly. Reload the room after a change", true)
	F2Tunables.add_toggle("DESIRE", &"r47f_fluid_cloister", "R47 FLUID CLOISTER", "ON (Run 47, the lead's look 23 Nov): the Cloister's crawling monster plays the Run 47 drawings (atlas extension): the windups, rears and the grasp redrawn pose to pose. Same ticks, tells and timings. OFF: Run 37's drawings exactly. Reload the room after a change", true)
	F2Tunables.add_toggle("DESIRE", &"r47f_fluid_fall", "R47 FLUID FALL", "ON (Run 47, the lead's look 23 Nov): the Fall's winged form plays the Run 47 drawings (atlas extension): continuous and on-model. Same ticks, tells and timings. OFF: Run 37's drawings exactly. Reload the room after a change", true)
	# R47 end
	F2Tunables.register_r48_desire()  # R48: LYING BREATH + FLINCH (also registered at startup by Loadout; one definition in F2Tunables)
	F2Tunables.add_toggle("DESIRE", TRUE_ROW, "TRUE FORM", "ON (Run 16): spent at the end of the Fall, it changes into its true form (the opening's catch, grown: feathered wings, long pale hair, the reaching hands) and stays in it for the dive, the choice and the ending. OFF: it tumbles in look C as before", true)


static func dir() -> String:
	return DIR_R15 if F2Tunables.get_b(LOOK_ROW, true) and FileAccess.file_exists(DIR_R15 + "desire.json") else DIR


## Forget the loaded sheet (tests; a room reload after the F2 row changes).
static func reset_assets() -> void:
	_meta = {}
	_dir = ""
	_x_reset()  # R47


## True once her Run 15 sheet is the one loaded (cheap: no file check).
static func is_r15() -> bool:
	return _dir == DIR_R15


static func load_assets() -> void:
	if not _meta.is_empty():
		return
	register_f2()
	var d: String = dir()
	_dir = d
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(d + "desire.json"))
	_meta = parsed if parsed is Dictionary else {}
	_body_tex = load(d + "desire.png") as Texture2D
	_glow_tex = load(d + "desire_glow.png") as Texture2D
	_flash_tex = outline_flash(_body_tex)


## Run 17 A (GG: no whole-body white flash): the flash sheet is the body sheet with only its 1 px OUTLINE lit (an opaque pixel with a
## transparent 4-neighbour turns the palette's warm white); every inner pixel keeps its own colour, alpha untouched.
static func outline_flash(src: Texture2D) -> Texture2D:
	var img: Image = src.get_image().duplicate() as Image  # a copy: in a headless run get_image() is the texture's own data
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var out: Image = img.duplicate() as Image
	var white: Color = Color("f8f2e0")
	for y: int in h:
		for x: int in w:
			if img.get_pixel(x, y).a <= 0.5:
				continue
			var edge: bool = x == 0 or y == 0 or x == w - 1 or y == h - 1
			if not edge:
				edge = img.get_pixel(x - 1, y).a <= 0.5 or img.get_pixel(x + 1, y).a <= 0.5 or img.get_pixel(x, y - 1).a <= 0.5 or img.get_pixel(x, y + 1).a <= 0.5
			if edge:
				out.set_pixel(x, y, white)
	return ImageTexture.create_from_image(out)


static func meta() -> Dictionary:
	load_assets()
	return _meta_x if not _meta_x.is_empty() else _meta  # R47: the merged sheet while a fluid row is ON, else r15's own (the same dictionary as before)


## R47: r15's own meta, never merged (the opening's chase and drop shots index r15's sheet by cell: an extension index there would be garbage).
static func meta_base() -> Dictionary:
	load_assets()
	return _meta


## The sheet this instance draws from: the true form's while it is on, else the shared one.
func _im() -> Dictionary:
	return (_fm["meta"] as Dictionary) if not _fm.is_empty() else (_meta_x if not _meta_x.is_empty() else _meta)  # R47: the merged sheet when a row is ON


func _tex(which: StringName) -> Texture2D:
	if not _fm.is_empty():
		var xb: int = int(_fm.get("xbase", -1))  # R47: a true-form drawing past desire_true's own lives on the extension's sheets
		if xb >= 0 and drawing >= xb:
			return _fm["x" + String(which)] as Texture2D
		return _fm[String(which)] as Texture2D
	if _x_base >= 0 and drawing >= _x_base:  # R47: an extension drawing lives on the extension's sheets
		return _x_tex[String(which)] as Texture2D
	return _body_tex if which == &"body" else (_flash_tex if which == &"flash" else _glow_tex)


## The end of the Fall: look C changes into its true form (the shift plays once; tick() then lets the caller play idle when `finished`).
## False when the F2 row is off or the sheet is missing: the caller keeps what it did before.
func enter_true_form() -> bool:
	if not F2Tunables.get_b(TRUE_ROW, true) or not set_form(&"true"):
		return false
	play(&"true_form_shift")
	return true


## Swap this instance to another form's sheet. Returns false (and changes nothing) when that sheet is not there. The clip restarts on idle.
func set_form(f: StringName) -> bool:
	if f == form:
		return true
	if f == &"":
		_fm = {}
	else:
		var d: String = DIR_TRUE if f == &"true" else ""
		if d == "" or not FileAccess.file_exists(d + "desire.json"):
			return false
		if not _forms.has(f):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(d + "desire.json"))
			var body_t: Texture2D = load(d + "desire.png") as Texture2D
			var glow_t: Texture2D = load(d + "desire_glow.png") as Texture2D
			if not parsed is Dictionary or body_t == null or glow_t == null:
				return false
			_forms[f] = {"meta": parsed, "body": body_t, "glow": glow_t, "flash": outline_flash(body_t)}
		_fm = _forms[f] as Dictionary
		if f == &"true":
			_fm = _x_true_merge(_fm)  # R47: the true atlas's extension, behind F2 DESIRE > R47 FLUID FALL
	form = f
	body.texture = _tex(&"body")
	glow.texture = _tex(&"glow")
	play(&"idle")
	return true


func cell() -> Vector2i:
	var c: Array = _im().get("cell", [128, 112])
	return Vector2i(int(c[0]), int(c[1]))


func anchor() -> Vector2i:
	var a: Array = _im().get("anchor", [64, 102])
	return Vector2i(int(a[0]), int(a[1]))


func has_anim(a: StringName) -> bool:
	return (_im().get("animations", {}) as Dictionary).has(String(a))


## Run 13 A: a clip name for the MoveRunner that may carry an offset ("three_gifts@42": that clip from its tick 42, so the three palms of one
## drawn chain are three moves), and a tick map that holds the last drawing when the move outlasts the clip (never back to drawing 0).
func has_anim_ext(a: StringName) -> bool:
	return has_anim(StringName(String(a).get_slice("@", 0)))


func tickmap_ext(a: StringName) -> PackedInt32Array:
	var s: String = String(a)
	var m: PackedInt32Array = tickmap(StringName(s.get_slice("@", 0)))
	var off: int = int(s.get_slice("@", 1)) if s.contains("@") else 0
	var out: PackedInt32Array = m.slice(mini(off, m.size())) if off > 0 else m
	if out.is_empty():
		return out
	var last: int = out[out.size() - 1]
	# Run 19 B (the fight audit: p1_cast_b held one drawing 31 ticks, p3_cast_open 29: a move that outlasts its clip held the last drawing):
	# the extension BREATHES between the clip's last two drawings, 6 ticks each (never one drawing over 12 ticks); a clip with a single
	# drawing at its end, or a blink (its last drawing is the empty one), still holds.
	var prev: int = last
	for j: int in range(out.size() - 1, -1, -1):
		if out[j] != last:
			prev = out[j]
			break
	# R47 begin: a Run 47 clip that has an ext loop continues on it (the loop's body, over and over) instead of breathing two drawings
	var xl: Array = r47_ext(StringName(s.get_slice("@", 0)))
	if xl.size() > 3 and int(xl[0]) == last:
		var body_l: Array = xl.slice(1)
		for i: int in 240:
			out.append(int(body_l[i % body_l.size()]))
		return out
	# R47 end
	var breathe: bool = prev != last and F2Tunables.get_b(BREATH_ROW, true) and not String(a).contains("blink")
	for i: int in 240:
		out.append((prev if (i / 6) % 2 == 0 else last) if breathe else last)
	return out


func tickmap(a: StringName) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var e: Dictionary = (_im().get("animations", {}) as Dictionary).get(String(a), {})
	for v: Variant in (e.get("tick_to_frame", []) as Array):
		out.append(int(v))
	return out


func anim_ticks(a: StringName) -> int:
	return ((((_im().get("animations", {}) as Dictionary).get(String(a), {}) as Dictionary).get("tick_to_frame", []) as Array).size())


func is_loop(a: StringName) -> bool:
	return bool(((_im().get("animations", {}) as Dictionary).get(String(a), {}) as Dictionary).get("loop", false))


## Run 16 B: the contract's key ticks of a Run 16 clip (data/bosses/desire_moves.json; tools/r16b/desire_r16.py writes them into desire.json):
## {"starts": [tick of each key pose], "hold": [from, to) the held key pose, "contact": [from, to) the contact drawing}. {} for an older clip.
func clip_keys(a: StringName) -> Dictionary:
	return ((_im().get("animations", {}) as Dictionary).get(String(a), {}) as Dictionary).get("r16", {}) as Dictionary


## Run 16 B: a clip's tick map with `cut` ticks dropped from its held pose only (the contract's faster variants: "drops ticks from the HOLD
## drawing, never from the first or the last"). The hold is several breathing drawings: the cut is spread over them, so it still breathes.
func tickmap_cut(a: StringName, cut: int) -> PackedInt32Array:
	var m: PackedInt32Array = tickmap(a)
	var hold: Array = clip_keys(a).get("hold", []) as Array
	if cut <= 0 or hold.size() < 2:
		return m
	var h0: int = int(hold[0])
	var h1: int = mini(int(hold[1]), m.size())
	var keep: int = maxi(1, (h1 - h0) - cut)
	var out: PackedInt32Array = m.slice(0, h0)
	for i: int in keep:
		out.append(m[h0 + (i * (h1 - h0)) / keep])
	out.append_array(m.slice(h1))
	return out


## Start an animation from its first tick (the Golem's own states; a MoveRunner uses show_drawing instead).
func play(a: StringName, from_tick: int = 0) -> void:
	if form != &"" and not has_anim(a):
		a = &"idle"  # Run 16 B: the true form has its own few clips; any other name (a look C clip some caller still asks for) is its hover, never a frozen drawing
	_update_lock()
	a = locked_clip(a)
	_log_form(a)
	_census_id = a  # R47: the census names the clip on screen
	driven = false
	finished = false
	var prev: int = drawing
	anim = a
	_t = from_tick
	# Run 20 B (the walk's hold log: p3_cast_open #103 18 ticks; every recovery ends on 103 and every cast opens on 103): a clip that opens
	# on the drawing already on screen starts at its first new drawing (at most 8 ticks in), so chained clips never stack one long hold
	if from_tick == 0 and F2Tunables.get_b(CHAIN_ROW, true):
		var m0: PackedInt32Array = tickmap(a)
		if not m0.is_empty() and m0[0] == prev:
			var k: int = 0
			while k < mini(8, m0.size() - 1) and m0[k] == prev:
				k += 1
			_t = k
	_pace_x = INF
	_pace_acc = 0.0
	_apply()


func tick() -> void:
	_update_lock()
	if not driven and form_lock != &"" and form_of(anim) == "tall" and form_lock_on() and form == &"":
		play(anim)  # the lock came on while a tall clip was playing (the Cloister begins): its locked clip from the top
	if _flash_f > 0:
		_flash_f -= 1
		_apply_flash()
	if _tell_f > 0 or _tell != &"":
		_tell_f += 1
		_apply_tell()
	if driven or anim == &"":
		return
	var m: PackedInt32Array = tickmap(anim)
	if m.is_empty():
		return
	_t += _pace_step()
	if _t >= m.size():
		if is_loop(anim):
			_t = 0
		else:
			_t = m.size() - 1
			if not finished:
				finished = true
				_held_f = 0
				anim_finished.emit(anim)
			# Run 19 B (the walk's hold log: a finished clip held its last drawing 52-69 ticks in the Hall and the Fall until the next play):
			# it breathes between its last two drawings, 6 ticks each, the other drawing first (a blink's empty drawing still holds)
			_held_f += 1
			# R47 begin: a Run 47 clip with an ext loop turns the loop while it holds (instead of breathing two drawings)
			var xl: Array = r47_ext(anim)
			if xl.size() > 3 and int(xl[0]) == m[m.size() - 1]:
				_show(int(xl[1 + (_held_f - 1) % (xl.size() - 1)]))
				return
			# R47 end
			if ((_held_f - 1) / 6) % 2 == 0 and F2Tunables.get_b(BREATH_ROW, true) and not String(anim).contains("blink"):  # (audit: the clip's own last hold + 6 more made 17)
				for j: int in range(m.size() - 1, -1, -1):
					if m[j] != m[m.size() - 1]:
						_t = j
						break
	_apply()


func _pace_step() -> int:
	if not PACE_STRIDE.has(anim) or not F2Tunables.get_b(PACE_ROW, true):
		return 1
	var gx: float = global_position.x
	var v: float = 0.0 if _pace_x == INF else absf(gx - _pace_x)
	_pace_x = gx
	_pace_acc += clampf(v / float(PACE_STRIDE[anim]), 0.5, 2.0)
	var step: int = int(_pace_acc)
	_pace_acc -= float(step)
	return step


## Run 16 B (last session; the Build 3 critic: "16 frames are the same drawing: the wing beat must loop through the hold"): the choice at the
## end of the Fall stops Desire's own ticking (finale.gd `_begin_freeze`), and its drawing stopped with it. The true form keeps its wing beat:
## while its owner is not ticking, it ticks itself. Look C is untouched (form == &""), and so is anything a MoveRunner drives.
func _physics_process(_delta: float) -> void:
	_flinch_clear()  # R48: last tick's flinch offset off first (the settle, the smear and the afterimage read the unshaken drawing)
	_census_hs()  # R47: the census marks hit-stop ticks
	_settle_step()  # R47: the end settle of a fast move (rows ON only)
	_audit_tick()  # R47: the motion audit's per-tick line (off unless CALAMITY_R47_AUDIT=1)
	_smear_step()
	_after_step()
	_flinch_step()  # R48: F2 DESIRE > R48 FLINCH (OFF by default)
	if form != &"true" or driven:
		return
	var p: Node = get_parent()
	if p is Desire and not p.is_physics_processing():  # only inside the game's Desire: a test or a capture ticks it by hand
		tick()


## Run 19 B (the brief: "smear frames on fast moves"): on a strike (a *_strike / lunge / plunge / stoop / swoop clip) that moves it more
## than SMEAR_PX in one tick, two solid copies of this tick's drawing fill the gap at a third and two thirds of the way back to where it
## was (a drawn smear in its own colours leaned to night dusk), for that tick only. F2 DESIRE > STRIKE SMEAR (ON).
const SMEAR_ROW: StringName = &"r19b_smear"
const BREATH_ROW: StringName = &"r19b_hold_breath"
const SMEAR_PX: float = 9.0
var _smear: Array[Sprite2D] = []
var _smear_prev: Vector2 = Vector2.INF
var smear_shown: int = 0  ## tests: smear copies on screen this tick


static func is_strike_clip(a: StringName) -> bool:
	var s: String = String(a)
	return s.ends_with("_strike") or s.contains("lunge") or s.contains("plunge") or s.begins_with("stoop") or s.begins_with("swoop") or s == "leap"


## Run 19 B (the lead, B3b: "smear frames on every fast move"): a strike clip from SMEAR_PX a tick, ANY clip from SMEAR_ANY_PX; never a blink
## (it is gone between two places: no smear along a path it never took).
const SMEAR_ANY_PX: float = 14.0
static func _smear_clip_ok(a: StringName, px: float) -> bool:
	var s: String = String(a)
	for b: String in ["blink", "veil", "vanish", "appear", "tele", "warp"]:
		if s.contains(b):
			return false
	return is_strike_clip(a) or px > SMEAR_ANY_PX


func _smear_step() -> void:
	var here: Vector2 = body.global_position
	var prev: Vector2 = _smear_prev
	_smear_prev = here
	smear_shown = 0
	var on: bool = F2Tunables.get_b(SMEAR_ROW, true) and visible and is_visible_in_tree() and prev != Vector2.INF 		and prev.distance_to(here) > SMEAR_PX and prev.distance_to(here) < 200.0 and _smear_clip_ok(_drive_clip if driven and _drive_clip != &"" else anim, prev.distance_to(here))
	if _smear.is_empty() and on:
		var sh: Shader = load(AFTER_SHADER) as Shader
		for k: int in 2:
			var a: Sprite2D = Sprite2D.new()
			a.name = "Smear%d" % k
			a.centered = false
			a.region_enabled = true
			a.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			a.top_level = true
			a.z_index = -1
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter(&"solid", true)
			# Run 19 B (intro13 sheet, the Snatch: two PALE lightened copies read as a white ghost over the dark Hall): its own colours
			# leaned to night dusk, the far copy darker
			mat.set_shader_parameter(&"tint", AFTER_SOLID_TINT)
			mat.set_shader_parameter(&"dark", 0.35 + 0.25 * float(k))
			a.material = mat
			add_child(a)
			_smear.append(a)
	for k: int in _smear.size():
		var a2: Sprite2D = _smear[k]
		if not on:
			a2.visible = false
			continue
		a2.texture = body.texture
		a2.region_rect = body.region_rect
		a2.offset = body.offset
		a2.flip_h = body.flip_h
		a2.global_position = here.lerp(prev, float(k + 1) / 3.0).round()
		a2.visible = true
		smear_shown += 1


func _after_step() -> void:
	if _after.is_empty() or body.texture == null:
		return
	_hist.push_front({"p": body.global_position, "rect": body.region_rect, "off": body.offset, "flip": body.flip_h, "tex": body.texture})
	if _hist.size() > AFTER_N * (AFTER_STEP + 1) + 1:
		_hist.resize(AFTER_N * (AFTER_STEP + 1) + 1)
	var fast: bool = _hist.size() > 1 and ((_hist[0]["p"] as Vector2).distance_to(_hist[1]["p"] as Vector2) > AFTER_PX)
	# Run 19 B (B2 critic: the exit through the window left "4 overlapping copies, a smear pile"): on a tick the smear fills the gap, the
	# afterimage copies stay hidden (one clean motion, never both)
	var on: bool = (fast or afterimage) and F2Tunables.get_b(AFTER_ROW, true) and visible and is_visible_in_tree() and smear_shown == 0
	after_shown = 0
	var solid: bool = F2Tunables.get_b(AFTER_SOLID_ROW, true)
	for k: int in AFTER_N:
		var a: Sprite2D = _after[k]
		var i: int = (k + 1) * (AFTER_STEP + (1 if solid else 0))
		var mat: ShaderMaterial = a.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"solid", solid)
			if solid and k < AFTER_SOLID_DARK.size():
				mat.set_shader_parameter(&"dark", AFTER_SOLID_DARK[k])
				# Run 19 B (t2a sheet: falling off the Edge, two wine copies of its big drawing made one crimson mass, danger's colour):
				# the solid copies lean to night dusk, so they read as its trail and never as a danger shape
				mat.set_shader_parameter(&"tint", AFTER_SOLID_TINT)
		if not on or i >= _hist.size() or (solid and k >= AFTER_SOLID_N):
			a.visible = false
			continue
		var h: Dictionary = _hist[i]
		if (h["p"] as Vector2).distance_to(body.global_position) < 4.0:
			a.visible = false  # it has not moved: no copy on top of itself
			continue
		a.texture = h["tex"] as Texture2D
		a.region_rect = h["rect"] as Rect2
		a.offset = h["off"] as Vector2
		a.flip_h = bool(h["flip"])
		a.global_position = (h["p"] as Vector2).round()
		a.visible = true
		after_shown += 1


func ticks_in() -> int:
	return _t


# R47 begin: the census log (the lead's as-played census; read only). `--r47census` after `--` in the user args turns it on: every
# drawing that reaches the screen is one JSON line in user://tests/r47_census.jsonl (truncated when the first line is written):
# {"t": physics frame, "id": clip or pose id, "i": drawing index (the atlas index on screen), "x","y": Desire's rounded position,
# "fl": 1 when flipped, "st": the finale stage, "lk": the form lock}. Nothing else reads it; off = one int compare per drawing.
static var census_path: String = "user://tests/r47_census.jsonl"
static var _census_on: int = -1  ## -1 not read yet, 0 off, 1 on
static var _census_file: FileAccess = null
var _census_id: StringName = &""
var _census_last_f: int = -1
var _census_last_d: int = -1


func _census_log(idx: int, hs: bool = false) -> void:
	if _census_on < 0:
		_census_on = 1 if OS.get_cmdline_user_args().has("--r47census") else 0
		if _census_on == 0:
			return
	var f: int = Engine.get_physics_frames()
	if f == _census_last_f and idx == _census_last_d:
		return
	_census_last_f = f
	_census_last_d = idx
	if _census_file == null:
		DirAccess.make_dir_recursive_absolute(census_path.get_base_dir())
		_census_file = FileAccess.open(census_path, FileAccess.WRITE)
		if _census_file == null:
			_census_on = 0
			return
	var o: Node = get_parent()
	var p: Vector2 = (o as Node2D).global_position if o is Node2D else global_position
	var st: String = String(o.get(&"stage")) if o != null and o.get(&"stage") != null else ""
	var row: Dictionary = {"t": f, "id": String(_census_id), "i": idx, "x": roundi(p.x), "y": roundi(p.y), "fl": 1 if flipped else 0, "st": st, "lk": String(form_lock)}
	if hs:
		row["hs"] = 1  # Desire is in hit-stop this tick: the drawing is frozen by design (the as-played number is read both ways)
	_census_file.store_line(JSON.stringify(row))
	_census_file.flush()


var _hs_tick: int = -1


## A hit-stop tick sets no drawing (the actor skips its whole tick): a line with "hs": 1 and the drawing still on screen, so the census can read a frozen
## drawing as a hold or as a freeze. Desire's own `tick` did not move while it is processing physics = it was in hit-stop this physics frame.
func _census_hs() -> void:
	if _census_on == 0:
		return
	var o: Node = get_parent()
	if o == null:
		return
	var tk: Variant = o.get(&"tick")
	if tk == null:
		return
	var stalled: bool = int(tk) == _hs_tick and o.is_physics_processing()
	_hs_tick = int(tk)
	if stalled:
		_census_log(drawing, true)


## Tests: forget the switch and close the file (the next drawing re-reads the user args).
static func census_reset() -> void:
	_census_on = -1
	_census_file = null


## THE END SETTLE (the motion audit's STOP finding: a strike travels 14-82 px a tick and stops dead, the drawing arriving whole in one tick). Visual only, ON side
## only (a fluid row of the stage is ON), and never the start: when its logic position goes from >= SETTLE_MIN_V px a tick to standing still, the body is DRAWN
## up to SETTLE_MAX_PX behind where it stopped and closes that gap by half each tick (about 4 ticks). Its logic position, hitboxes, tells and timings are
## untouched; only body and glow sprites carry the offset. A jump (a blink, a teleport: >= SETTLE_TELEPORT_PX in one tick) is never settled.
const SETTLE_MIN_V: float = 8.0
const SETTLE_MAX_PX: float = 8.0
const SETTLE_TELEPORT_PX: float = 120.0
const SETTLE_STAGE_PHASE: Dictionary = {"chamber": "hall", "ledge": "cloister", "fall": "fall"}
var settle_count: int = 0  ## tests: stops that were settled
var _settle_prev: Vector2 = Vector2.INF
var _settle_v: Vector2 = Vector2.ZERO
var _settle_off: Vector2 = Vector2.ZERO


func _settle_step() -> void:
	if x_phases.is_empty():  # every row OFF: nothing moves, nothing is stored (Run 37's drawing, byte for byte)
		if _settle_off != Vector2.ZERO:
			_settle_off = Vector2.ZERO
			body.position = Vector2.ZERO
			glow.position = Vector2.ZERO
		_settle_prev = Vector2.INF
		return
	var o: Node = get_parent()
	if not o is Node2D:
		return
	var p: Vector2 = (o as Node2D).global_position
	var prev: Vector2 = _settle_prev
	_settle_prev = p
	if prev == Vector2.INF:
		return
	var st: String = String(o.get(&"stage")) if o.get(&"stage") != null else ""
	var on: bool = x_phases.has(String(SETTLE_STAGE_PHASE.get(st, ""))) or (not SETTLE_STAGE_PHASE.has(st))
	var v: Vector2 = p - prev
	if on and v == Vector2.ZERO and _settle_v.length() >= SETTLE_MIN_V and _settle_v.length() < SETTLE_TELEPORT_PX:
		_settle_off = -_settle_v.normalized() * minf(_settle_v.length() * 0.5, SETTLE_MAX_PX)
		settle_count += 1
	elif _settle_off != Vector2.ZERO:
		_settle_off *= 0.5
		if _settle_off.length() < 1.0 or v != Vector2.ZERO:
			_settle_off = Vector2.ZERO
	_settle_v = v
	var r: Vector2 = _settle_off.round()
	body.position = r
	glow.position = r


## The motion audit (tools/r47f/motion_audit.py), CALAMITY_R47_AUDIT=1 in the environment: ONE line per physics tick, whether or not a drawing was set this tick
## (a hit-stop or a held clip sets none), to user://tests/r47_audit.jsonl: the drawing on screen, Desire's rounded and raw position, where its body is drawn, the
## camera's centre, the hero, the tweens processed this tick.
static var audit_path: String = "user://tests/r47_audit.jsonl"
static var _audit_on: int = -1
static var _audit_file: FileAccess = null


func _audit_tick() -> void:
	if _audit_on < 0:
		_audit_on = 1 if OS.get_environment("CALAMITY_R47_AUDIT") == "1" else 0
	if _audit_on == 0 or not is_inside_tree():
		return
	if _audit_file == null:
		DirAccess.make_dir_recursive_absolute(audit_path.get_base_dir())
		_audit_file = FileAccess.open(audit_path, FileAccess.WRITE)
		if _audit_file == null:
			_audit_on = 0
			return
	var o: Node = get_parent()
	var p: Vector2 = (o as Node2D).global_position if o is Node2D else global_position
	var cam: Camera2D = get_viewport().get_camera_2d()
	var hero_n: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	var st: String = String(o.get(&"stage")) if o != null and o.get(&"stage") != null else ""
	var c: Vector2 = cam.get_screen_center_position() if cam != null else Vector2.ZERO
	var h: Vector2 = hero_n.global_position if hero_n != null else Vector2.ZERO
	_audit_file.store_line(JSON.stringify({"t": Engine.get_physics_frames(), "id": String(_census_id), "i": drawing, "x": roundi(p.x), "y": roundi(p.y), "px": p.x, "py": p.y,
			"bx": body.global_position.x, "by": body.global_position.y, "cx": c.x, "cy": c.y, "hx": h.x, "hy": h.y, "tw": get_tree().get_processed_tweens().size(),
			"fl": 1 if flipped else 0, "st": st, "fx": 1 if _flash_f > 0 else 0,
		"cb": (cam.call(&"base_pos") as Vector2i).y if cam != null and cam.has_method(&"base_pos") else 0}))  # R48: the view's y without the shake (the settle probe)
	_audit_file.flush()
# R47 end


# R48 begin: THE FLINCH SHAKE (REDTEAM 8 + docs/goal48/research/hitstop_on_bosses.md: the victim holds its drawing and vibrates with a shake
# that starts big and decays, its hurtbox put). A landed hit freezes Desire (Impact / Crunch -> Actor.add_hitstop: light 5, heavy 8 ticks):
# Actor._physics_process skips its tick, this node keeps running. On a frozen tick (its owner's `tick` did not advance while it is
# physics-processing: the census's own test) the drawn body and glow are offset by whole pixels, R48_FLINCH_PX decaying to 0 over the
# freeze, the sign alternating: along x in the Hall and the Cloister, along y in the Fall. Only the body and glow sprites carry it: Desire's
# position, hitboxes, hurtbox, sockets, the freeze's length and every timing are untouched, and the tick after the freeze draws exactly
# what OFF draws. A HitReaction jitter (HitFeedback with the crunch OFF) already moving this node: no second shake. The outline flash is
# HitFeedback's own (Desire.feedback_flash: 2 ticks, its rim held while frozen); nothing new. F2 DESIRE > R48 FLINCH, OFF by default.
const R48_FLINCH_ROW: StringName = F2Tunables.R48_FLINCH
const R48_FLINCH_DEFAULT: bool = F2Tunables.R48_FLINCH_DEFAULT
const R48_FLINCH_PX: int = 2
const R48_LYING_ROW: StringName = F2Tunables.R48_LYING  ## F2 DESIRE > R48 LYING BREATH: lane A's ending reads it
const R48_LYING_DEFAULT: bool = F2Tunables.R48_LYING_DEFAULT  ## the lead flips it in F2Tunables (and MIGRATIONS[10]) after the look
var flinch_off: Vector2i = Vector2i.ZERO  ## tests: the offset drawn this tick
var flinch_ticks: int = 0  ## tests: frozen ticks that shook
var _fl_applied: Vector2 = Vector2.ZERO
var _fl_last_tick: int = -1
var _fl_k: int = 0
var _fl_len: int = 0


static func flinch_on() -> bool:
	return F2Tunables.get_b(R48_FLINCH_ROW, R48_FLINCH_DEFAULT)


static func lying_breath_on() -> bool:
	return F2Tunables.get_b(R48_LYING_ROW, R48_LYING_DEFAULT)


## The shake of frozen tick k (0-based) of a freeze n ticks long: R48_FLINCH_PX decaying to 0, + then -, and ALWAYS 0 on the freeze's last
## tick, so the owner's first tick after it (which runs before this node's) sees the unshaken drawing (light 5: 2 -2 1 -1 0; heavy 8: 2 -2 1 -1 1 -1 0 0).
static func flinch_px(k: int, n: int) -> int:
	if n <= 1 or k < 0 or k >= n - 1:
		return 0
	var amp: int = roundi(float(R48_FLINCH_PX) * float(n - 1 - k) / float(n - 1))
	return amp if k % 2 == 0 else -amp


func _flinch_clear() -> void:
	if _fl_applied != Vector2.ZERO:
		body.position -= _fl_applied
		glow.position -= _fl_applied
		_fl_applied = Vector2.ZERO
	flinch_off = Vector2i.ZERO


func _flinch_step() -> void:
	var o: Actor = get_parent() as Actor
	if o == null:
		return
	var frozen: bool = _fl_last_tick >= 0 and o.tick == _fl_last_tick and o.is_physics_processing()
	_fl_last_tick = o.tick
	if not frozen:
		_fl_len = 0
		_fl_k = 0
		return
	if _fl_len == 0 or o.hitstop_f > _fl_len - 1 - _fl_k:  # a new freeze, or a new hit lengthened it: the shake starts again
		_fl_len = o.hitstop_f + 1  # read after the owner counted this tick down
		_fl_k = 0
	var k: int = _fl_k
	_fl_k += 1
	if not flinch_on():
		return
	# Run 47's freeze on Desire: HitFeedback (the crunch excludes Desire) jitters this whole node +-1 px in x every 2 ticks (HitReaction, which runs
	# first each tick). ON replaces it: the node goes back to the jitter's base, the decaying shake is drawn on the body and glow instead.
	var hr: HitReaction = o.get_node_or_null(NodePath(HitReaction.NODE_NAME)) as HitReaction
	if hr != null and hr.is_jittering() and hr.jitter_target == self:
		position = hr._base
	var px: int = flinch_px(k, _fl_len)
	flinch_ticks += 1
	if px == 0:
		return
	var st: Variant = o.get(&"stage")
	var air: bool = (st != null and String(st) == "fall") or form == &"true"
	flinch_off = Vector2i(0, px) if air else Vector2i(px, 0)
	_fl_applied = Vector2(flinch_off)
	body.position += _fl_applied
	glow.position += _fl_applied
# R48 end


# R47 begin: the atlas extension (tools/r47f/extend_atlas.py builds assets/bosses/desire_r47/ from lane A's and M's segment folders).
# New drawings get atlas indices after r15's last one (base = r15's frame count), on their own body / glow / flash sheets; the clips of the phases whose
# F2 DESIRE > R47 FLUID <phase> row is ON replace the r15 clip of the same name in the merged meta (same ticks), so every consumer (tick maps, sockets,
# r16 keys, the glow, the CHAIN skip, the form lock, the air-only swap) works on an extension index like on an r15 one. All rows OFF = no merge at all:
# _meta_x stays empty and every line below is a no-op.
const R47_ROWS: Dictionary = {"hall": &"r47f_fluid_hall", "cloister": &"r47f_fluid_cloister", "fall": &"r47f_fluid_fall"}
const R47_DEFAULT: Dictionary = {"hall": true, "cloister": true, "fall": true}  ## a row's default (the lead's look decides each; the F2 rows above carry the same)
static var r47_dir: String = "res://assets/bosses/desire_r47/"  ## tests point it at tests/fixtures/r47f/built/
static var _meta_x: Dictionary = {}  ## r15's meta + the extension's frames, sockets and the clips of the ON phases ({} = none merged)
static var _x_sig: String = "-"
static var _x_base: int = -1  ## the first extension drawing's index (-1 = no extension merged)
static var _x_cols: int = 16
static var _x_tex: Dictionary = {}  ## "body" / "glow" / "flash" -> the extension's sheet
static var _x_tall: Dictionary = {}
static var x_phases: Array[String] = []  ## tests: the phases merged now


static var _x_true_sig: String = "-"
static var _x_true_entry: Dictionary = {}  ## the true form's merged entry ({} = none: desire_true's own)
static var _x_true_rids: Array[RID] = []


## The true atlas's extension (assets/bosses/desire_r47/true/, built by tools/r47f/extend_atlas.py from src/true): merged into a copy of the true form's entry when
## the Fall's row is ON and the extension exists. The base entry (desire_true, closed) is never touched; the cinema shots read desire_true themselves.
static func _x_true_merge(base: Dictionary) -> Dictionary:
	var on: bool = F2Tunables.get_b(R47_ROWS["fall"] as StringName, bool(R47_DEFAULT["fall"]))
	var sig: String = "%s|%s" % [str(on), r47_dir]
	if sig == _x_true_sig:
		return _x_true_entry if not _x_true_entry.is_empty() else base
	for rid0: RID in _x_true_rids:
		DrawnOverlap._img_cache.erase(rid0)
		DesireFinale._span_img.erase(rid0.get_id())
	_x_true_rids = []
	_x_true_sig = sig
	_x_true_entry = {}
	var dir_t: String = r47_dir + "true/"
	if not on or not FileAccess.file_exists(dir_t + "desire_r47_true.json"):
		return base
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir_t + "desire_r47_true.json"))
	if not parsed is Dictionary:
		return base
	var ext: Dictionary = parsed as Dictionary
	var meta0: Dictionary = base["meta"] as Dictionary
	var names: Array = meta0.get("frame_names", []) as Array
	if int(ext.get("base", -1)) != names.size():
		push_warning("DesireVisual: the Run 47 true extension starts at %d but desire_true has %d drawings: not merged" % [int(ext.get("base", -1)), names.size()])
		return base
	var ext_anims: Dictionary = ext.get("animations", {}) as Dictionary
	var anims: Dictionary = (meta0.get("animations", {}) as Dictionary).duplicate()
	var n_ph: int = 0
	for c_var: Variant in ((ext.get("phases", {}) as Dictionary).get("true", []) as Array):
		if ext_anims.has(String(c_var)):
			anims[String(c_var)] = ext_anims[String(c_var)]
			n_ph += 1
	if n_ph == 0:
		return base
	var body_t: Texture2D = load(dir_t + "desire_r47_true.png") as Texture2D
	var glow_t: Texture2D = load(dir_t + "desire_r47_true_glow.png") as Texture2D
	var flash_t: Texture2D = load(dir_t + "desire_r47_true_flash.png") as Texture2D
	if body_t == null or glow_t == null or flash_t == null:
		push_warning("DesireVisual: the Run 47 true extension's sheets are missing: not merged")
		return base
	var m: Dictionary = meta0.duplicate()
	m["animations"] = anims
	var nn: Array = names.duplicate()
	nn.append_array(ext.get("frame_names", []) as Array)
	m["frame_names"] = nn
	var sk: Dictionary = (meta0.get("sockets", {}) as Dictionary).duplicate()
	sk.merge(ext.get("sockets", {}) as Dictionary, true)
	m["sockets"] = sk
	var entry: Dictionary = base.duplicate()
	entry["meta"] = m
	entry["xbase"] = names.size()
	entry["xcols"] = int(ext.get("atlas_cols", 8))
	entry["xbody"] = body_t
	entry["xglow"] = glow_t
	entry["xflash"] = flash_t
	if r47_warm:
		_x_warm(body_t, true)
		_x_warm(flash_t, true)
	_x_true_entry = entry
	return entry


static func _x_reset() -> void:
	_x_true_sig = "-"
	_x_true_entry = {}
	for rid1: RID in _x_true_rids:
		DrawnOverlap._img_cache.erase(rid1)
		DesireFinale._span_img.erase(rid1.get_id())
	_x_true_rids = []
	for rid: RID in _x_rids:  # a dropped sheet must not leave its image under a RID the engine may hand to another texture
		DrawnOverlap._img_cache.erase(rid)
		DesireFinale._span_img.erase(rid.get_id())
	_x_rids = []
	_meta_x = {}
	_x_sig = "-"
	_x_base = -1
	_x_tex = {}
	_x_tall = {}
	x_phases = []
	_ground_set = {}


## Merge (or drop) the extension when the three rows' state, the sheet dir or the extension's folder changed. Called from a Desire's _ready, never per frame.
static func r47_refresh() -> void:
	var on: Array[String] = []
	for ph: String in R47_ROWS:
		if F2Tunables.get_b(R47_ROWS[ph] as StringName, bool(R47_DEFAULT[ph])):
			on.append(ph)
	var sig: String = ",".join(on) + "|" + r47_dir + "|" + _dir
	if sig == _x_sig:
		return
	_x_reset()
	_x_sig = sig
	if on.is_empty() or _dir != DIR_R15 or _meta.is_empty() or not FileAccess.file_exists(r47_dir + "desire_r47.json"):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(r47_dir + "desire_r47.json"))
	if not parsed is Dictionary:
		return
	var ext: Dictionary = parsed as Dictionary
	var names: Array = _meta.get("frame_names", []) as Array
	if int(ext.get("base", -1)) != names.size():
		push_warning("DesireVisual: the Run 47 extension starts at %d but the sheet has %d drawings: not merged" % [int(ext.get("base", -1)), names.size()])
		return
	var ext_anims: Dictionary = ext.get("animations", {}) as Dictionary
	var phases: Dictionary = ext.get("phases", {}) as Dictionary
	var anims: Dictionary = (_meta.get("animations", {}) as Dictionary).duplicate()
	var merged: Array[String] = []
	for ph: String in on:
		var n_ph: int = 0
		for c_var: Variant in (phases.get(ph, []) as Array):
			if ext_anims.has(String(c_var)):
				anims[String(c_var)] = ext_anims[String(c_var)]
				n_ph += 1
		if n_ph > 0:
			merged.append(ph)
	if merged.is_empty():
		return
	var body_t: Texture2D = load(r47_dir + "desire_r47.png") as Texture2D
	var glow_t: Texture2D = load(r47_dir + "desire_r47_glow.png") as Texture2D
	var flash_t: Texture2D = load(r47_dir + "desire_r47_flash.png") as Texture2D
	if body_t == null or glow_t == null or flash_t == null:
		push_warning("DesireVisual: the Run 47 extension's sheets are missing: not merged")
		return
	var m: Dictionary = _meta.duplicate()
	m["animations"] = anims
	var nn: Array = names.duplicate()
	nn.append_array(ext.get("frame_names", []) as Array)
	m["frame_names"] = nn
	var sk: Dictionary = (_meta.get("sockets", {}) as Dictionary).duplicate()
	sk.merge(ext.get("sockets", {}) as Dictionary, true)
	m["sockets"] = sk
	for v: Variant in (ext.get("tall_only", []) as Array):
		_x_tall[int(v)] = true
	_x_tex = {"body": body_t, "glow": glow_t, "flash": flash_t}
	_x_cols = int(ext.get("atlas_cols", 16))
	_x_base = names.size()
	x_phases = merged
	_meta_x = m
	if r47_warm:
		_x_warm(body_t)  # the first time a drawing of a sheet is on screen, DrawnOverlap and DesireFinale.body_span read the sheet back from the GPU (Run 26 L: 41-47 ms):
		_x_warm(flash_t)  # paid here, at the room's load, never in the middle of a fight


static var r47_warm: bool = true  ## tests and tools/r47f/warm_probe.gd turn it off to time the first-use read
static var _x_rids: Array[RID] = []  ## the sheets _x_warm put into the two image caches


## The same pre-read as Chain._warm_drawn_reads (Run 26 L), for one of the extension's sheets, into the same two caches (keyed by the sheet's RID).
static func _x_warm(t: Texture2D, true_form: bool = false) -> void:
	if t == null:
		return
	var rid: RID = t.get_rid()
	if DrawnOverlap._img_cache.has(rid) and DesireFinale._span_img.has(rid.get_id()):
		return
	if true_form:
		if not _x_true_rids.has(rid):
			_x_true_rids.append(rid)
	elif not _x_rids.has(rid):
		_x_rids.append(rid)
	var im: Image = t.get_image()
	if im == null:
		return
	var a: Image = im
	if a.is_compressed():
		a = a.duplicate() as Image
		a.decompress()
	if not DrawnOverlap._img_cache.has(rid):
		DrawnOverlap._img_cache[rid] = a
	if not DesireFinale._span_img.has(rid.get_id()):
		DesireFinale._span_img[rid.get_id()] = a  # both readers only get_pixel: one Image serves both (25 MB per sheet, not 50)


## True for a clip the extension replaced (its animation row carries "r47").
func is_r47_clip(a: StringName) -> bool:
	return bool(((_im().get("animations", {}) as Dictionary).get(String(a), {}) as Dictionary).get("r47", false))


## The clip's ext loop (per-tick atlas indices, first and last = the clip's last drawing), [] when it has none.
func r47_ext(a: StringName) -> Array:
	return ((_im().get("animations", {}) as Dictionary).get(String(a), {}) as Dictionary).get("ext", []) as Array


## A Run 47 clip fitted to `n` ticks of a move. `hf`/`ht` = the contract's hold range inside the clip (hf < 0: the clip's own r16 hold, else its end).
## The old rule held one drawing for every tick a move outlasted its clip, or squeezed every drawing (t * size / n); this one keeps the drawn clip 1:1:
##   n == size: the clip as drawn.
##   n  < size: ticks dropped from the HOLD range only, spread over its breathing drawings (tickmap_cut); no hold: dropped evenly.
##   n  > size: the clip as drawn up to the end of its hold range, then the extra ticks, then the rest of the clip as drawn. The extra ticks at the clip's END
##              are `k` whole turns of the clip's ext loop (eased to fit: the loop is sampled at the rate that makes k turns fit exactly, the last tick is the
##              loop's end = the clip's last drawing); inside a hold, or with no ext loop, the last two distinct drawings breathe 6 ticks each ending on the hold's last.
## Contract ticks never change: the result is exactly `n` long.
func r47_fit(a: StringName, n: int, hf: int, ht: int, cut_tail: bool) -> PackedInt32Array:
	var src: PackedInt32Array = tickmap(a)
	var size: int = src.size()
	var out: PackedInt32Array = PackedInt32Array()
	if size == 0 or n <= 0:
		return out
	if cut_tail:  # a cut clip plays its first ticks (a feint's wind-up, a recovery cut to a link)
		for t: int in n:
			out.append(src[mini(t, size - 1)])
		return out
	if n == size:
		return src
	var hold: Array = clip_keys(a).get("hold", []) as Array
	if n < size:
		var cut: int = size - n
		if hold.size() == 2 and int(hold[1]) - int(hold[0]) > cut:
			return tickmap_cut(a, cut)
		for t: int in n:
			out.append(src[mini(size - 1, t * size / n)])
		return out
	var d: int = n - size
	var h0: int = hf
	var h1: int = ht
	if h0 < 0:
		h0 = int(hold[0]) if hold.size() == 2 else size
		h1 = int(hold[1]) if hold.size() == 2 else size
	h0 = clampi(h0, 0, size)
	h1 = clampi(h1, h0, size)
	out.append_array(src.slice(0, h1))
	var xl: Array = r47_ext(a)
	if h1 >= size and xl.size() > 3 and int(xl[0]) == src[size - 1] and int(xl[xl.size() - 1]) == src[size - 1]:
		var body_l: Array = xl.slice(1)
		var l: int = body_l.size()
		var k: int = maxi(1, roundi(float(d) / float(l)))
		for j: int in d:
			out.append(int(body_l[(j * k * l / d) % l]))
		out[out.size() - 1] = int(body_l[l - 1])
	else:
		var last: int = src[h1 - 1] if h1 > 0 else src[0]
		var prev: int = last
		for j: int in range(h1 - 1, -1, -1):
			if src[j] != last:
				prev = src[j]
				break
		for j: int in d:  # counted from the end so the extra ticks finish on the hold's last drawing
			out.append(prev if ((d - 1 - j) / 6) % 2 == 1 else last)
	out.append_array(src.slice(h1))
	return out
# R47 end


## A MoveRunner callback: show the drawing `idx` (a drawing number of the sheet) for this tick.
func show_drawing(_a: StringName, idx: int) -> void:
	driven = true
	_update_lock()
	if form_lock != &"" and form == &"" and form_lock_on() and form_of(_a) == "tall":
		# Run 19 B: a MoveRunner drives a tall clip under the lock (lane A's phase-2 casts use look C's upright winged poses): the locked
		# form's own clip plays instead, from the tick this clip started
		var sw: StringName = locked_clip(_a)
		if _a != _drive_clip:
			_drive_clip = _a
			_drive_t = 0
		else:
			_drive_t += 1
		var m: PackedInt32Array = tickmap(sw)
		if not m.is_empty():
			idx = m[_drive_t % m.size()] if is_loop(sw) else m[mini(_drive_t, m.size() - 1)]
		_log_form(sw)
		_census_id = _a  # R47
	else:
		_drive_clip = &""
		_log_form(_a)
		_census_id = _a  # R47
	_show(idx)


## A MoveRunner callback: the move is over; back to idle.
func release() -> void:
	if driven:
		play(&"idle")


func _apply() -> void:
	var m: PackedInt32Array = tickmap(anim)
	if not m.is_empty():
		_show(m[mini(_t, m.size() - 1)])


## Run 18 A (GG, live on main: "it's on its knees but it's done in the sky so it looks weird"): in the air (the Fall, the tall form) no
## floor drawing ever shows: a kneeling, crouching or crawling drawing is replaced by the air idle's drawing of this moment. The finale sets
## `air_only`; GROUND_CLIPS are the clips drawn on a surface (a drawing an air clip also uses stays allowed).
const GROUND_CLIPS: Array[StringName] = [&"stagger_open", &"broken", &"downed", &"rise_hunger", &"spent_edge", &"crash_skid", &"feast_crash", &"vanish",
	&"rake_windup", &"rake_strike", &"rake_recover", &"rake_back_windup", &"rake_back_strike", &"rake_back_recover", &"grasp_windup", &"grasp_strike",
	&"grasp_recover", &"stoop_recover", &"stalk", &"evade_hop", &"drag_pull", &"stage_break", &"swoop_coil", &"swoop_coil_low", &"swoop_coil_high"]
const AIR_CLIPS: Array[StringName] = [&"fall_idle", &"drift", &"idle", &"calamity_idle", &"lance_point", &"fan_windup", &"fan_release", &"fan_recover",
	&"reach_windup", &"reach_strike", &"reach_recover", &"hurt", &"parried_reel", &"turn", &"veil_out", &"veil_in", &"fall_back", &"tumble"]
var air_only: bool = false
var air_swaps: int = 0  ## tests: floor drawings it refused in the air
static var _ground_set: Dictionary = {}


func is_ground_drawing(idx: int) -> bool:
	if _ground_set.is_empty():
		var air: Dictionary = {}
		for a: StringName in AIR_CLIPS:
			for v: int in tickmap(a):
				air[v] = true
		var anims: Dictionary = _im().get("animations", {}) as Dictionary
		for k: Variant in anims.keys():
			if String(k).begins_with("p1_") or String(k).begins_with("p3_"):
				for v: int in tickmap(StringName(String(k))):
					air[v] = true
		for g: StringName in GROUND_CLIPS:
			for v: int in tickmap(g):
				if not air.has(v):
					_ground_set[v] = true
		_ground_set[-1] = false  # built
	return bool(_ground_set.get(idx, false))


func _air_drawing() -> int:
	var m: PackedInt32Array = tickmap(&"p3_glide") if has_anim(&"p3_glide") else tickmap(&"fall_idle")
	if m.is_empty():
		return drawing
	return m[(Engine.get_physics_frames() / 1) % m.size()]


func _show(idx: int) -> void:
	# R47 begin: the ground set is look C's (drawing NUMBERS of r15's kneeling and crawling poses); the true form hovers and its own drawings carry other numbers, so with
	# the Fall row ON the true form is never "grounded" (Run 37 replaced true_impact's 64, true_spare_reach's 69/70, set_amber's 76/77/82 by the previous drawing)
	var grounded: bool = air_only and not (form == &"true" and x_phases.has("fall")) and is_ground_drawing(idx)
	# R47 end
	if grounded:
		air_swaps += 1
		idx = _air_drawing()
	if form_lock != &"" and form == &"" and form_lock_on() and is_tall_only(idx):
		lock_swaps += 1
		var sub: PackedInt32Array = tickmap(&"m_idle" if form_lock == &"monster" else &"p3_glide")
		if not sub.is_empty():
			idx = sub[(Engine.get_physics_frames()) % sub.size()]
	drawing = idx
	var c: Vector2i = cell()
	var cols: int = int(_im().get("atlas_cols", 13))
	var rect: Rect2 = Rect2(float((idx % cols) * c.x), float((idx / cols) * c.y), float(c.x), float(c.y))
	if _x_base >= 0 and _fm.is_empty():  # R47: an extension drawing sits on the extension sheet (its own columns); the glow sheet follows it
		if idx >= _x_base:
			var j: int = idx - _x_base
			rect = Rect2(float((j % _x_cols) * c.x), float((j / _x_cols) * c.y), float(c.x), float(c.y))
		glow.texture = _tex(&"glow")
	elif not _fm.is_empty() and int(_fm.get("xbase", -1)) >= 0:  # R47: the same for the true atlas's extension
		if idx >= int(_fm["xbase"]):
			var jt: int = idx - int(_fm["xbase"])
			var xc: int = int(_fm["xcols"])
			rect = Rect2(float((jt % xc) * c.x), float((jt / xc) * c.y), float(c.x), float(c.y))
		glow.texture = _tex(&"glow")
	body.region_rect = rect
	glow.region_rect = rect
	var an: Vector2i = anchor()
	var off: Vector2 = Vector2(float(-(c.x - an.x)) if flipped else float(-an.x), float(-an.y))
	# Run 19 B (B2 critic: the curled ball "held for about 7 identical frames, about 35 ticks"): while the transformation holds it folded
	# (ticks 107-135 of p1_transform) the cocoon twitches: a 1 px whole-sprite jolt on a stepped, uneven rhythm (never smooth)
	if anim == &"p1_transform" and _t >= 107 and _t < 135:
		off += Vector2(float([0, 1, 0, -1, 1, 0, 0, -1][(_t / 3) % 8]), float([0, 0, -1, 0, 0, 1, 0, 0][(_t / 3) % 8]))
	body.offset = off
	glow.offset = off
	body.flip_h = flipped
	glow.flip_h = flipped
	_apply_flash()
	if _census_on != 0:
		_census_log(idx)  # R47


func set_flipped(f: bool) -> void:
	if f != flipped:
		flipped = f
		_show(drawing)


func set_glow_visible(on: bool) -> void:
	_glow_on = on
	_apply_flash()


## A hit lands: its 1 px outline is lit white for `frames` ticks (Run 17 A: never the whole body).
func flash(frames: int = 2) -> void:
	_flash_f = frames
	_apply_flash()


func is_flashing() -> bool:
	return _flash_f > 0


func _apply_flash() -> void:
	if _flash_f > 0:
		body.texture = _tex(&"flash")
		glow.visible = false
	else:
		body.texture = _tex(&"body")
		glow.visible = _glow_on


## The tell: &"red" pulses the halo, eyes and veins toward red-gold every 2 frames (a dodge-only blow is coming), &"gold" pulses them bright
## gold (a parryable one is coming); &"" clears it.
func set_tell(kind: StringName) -> void:
	_tell = kind
	_tell_f = 0
	_apply_tell()


func _apply_tell() -> void:
	var on: bool = (_tell_f / 2) % 2 == 0
	match _tell:
		&"red":
			glow.self_modulate = RED_GLOW if on else rest_glow
		&"gold":
			glow.self_modulate = GOLD_GLOW if on else rest_glow
		_:
			glow.self_modulate = rest_glow
			_tell_f = 0


## Run 18 B (the ride shot): the highest drawn pixel of the drawing now shown in the world column `world_x` (global y), or INF where the
## column is empty. Read from the sheet itself (whole pixels; mirrored when flipped).
func top_at(world_x: float) -> float:
	if body.texture == null:
		return INF
	var img: Image = body.texture.get_image()
	if img == null:
		return INF
	var r: Rect2 = body.region_rect
	var tl: Vector2 = body.global_position + body.offset - (r.size * 0.5 if body.centered else Vector2.ZERO)
	var lx: int = int(floorf(world_x - tl.x))
	if flipped:
		lx = int(r.size.x) - 1 - lx
	if lx < 0 or lx >= int(r.size.x):
		return INF
	for y: int in int(r.size.y):
		if img.get_pixel(int(r.position.x) + lx, int(r.position.y) + y).a > 0.5:
			return tl.y + float(y)
	return INF


## A named socket of the drawing now shown, in global coordinates (mirrored when flipped). `feet` is the node's origin.
func socket(sock: StringName) -> Vector2:
	var names: Array = _im().get("frame_names", [])
	var sk: Dictionary = (_im().get("sockets", {}) as Dictionary).get(String(names[drawing]) if drawing < names.size() else "", {})
	var an: Vector2i = anchor()
	var p: Array = sk.get(String(sock), [an.x, an.y])
	var dx: float = float(p[0]) - float(an.x)
	return global_position + Vector2(-dx if flipped else dx, float(p[1]) - float(an.y)).round()
