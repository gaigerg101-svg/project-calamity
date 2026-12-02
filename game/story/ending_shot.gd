class_name EndingShot
extends CinemaShot
## Run 19 lane B: THE BOTTOM, THE CHOICE AND BOTH ENDINGS (the brief, section 6; GG: "the final cuts of the two endings"), one drawn shot
## list that follows the ride down (RideShot). The Bottom is the Fall's own ground art (art/arenas/fall/ground/bottom.png: the god's ribs,
## the dawn lake, the shore), the sky is drawn bands, every cut waits for the music's beat, no fade to black anywhere.
##   0 BREAKOUT  out of the cloud above the Bottom: they fall into the frame, the view tilts down after them
##   1 IMPACT    they hit the shore: dust, a shake, it lies broken (true_impact_ground -> true_downed_ground); he is thrown clear and lands
##   2 CHOICE    near-silence; it breathes on the shore; two plain prompts, each a bar that fills while its button is held (1.5 s)
## KILL ("the cycle continues", ominous):
##   K0 he walks to it; K1 the blade comes up (held until the theme's impact); K2 the blade goes in (the song cuts); K3 close: his hair
##   goes white strand by strand; K4 the storm gets heavier, its body comes apart; K5 close: his eye lights in Desire's opal, its
##   halo-shape forms faintly behind him; K6 wide: he turns and walks away toward the academy, lightning; K7 the storm holds; K8 the card
## SPARE ("the good ending", a polished draft):
##   P0 he lowers the blade; P1 he catches it as it falls apart (the catch close-up); P2 it rises beside him and sets to amber; P3 the
##   storm breaks, the first sun reaches them; P4 hold, his hair stays dark (the Lullaby's outro); P5 the card in dawn colours
## Then Showcase.ending_done (back to the title). F2 FINALE > ENDINGS (DRAWN) (ON).

const ROW: StringName = &"r19b_endings_drawn"
const BOTTOM: String = "res://art/arenas/fall/ground/bottom.png"
const TRUE_SHEET: String = "res://assets/bosses/desire_true/desire.png"
const END_DIR: String = "res://assets/cutscenes/end/"
const RIDE_DIR: String = "res://assets/cutscenes/ride/"
const HERO_PL: String = "res://assets/approved/hero_pl/"
const RIG_SHADER: String = "res://game/actors/hero_awaken_rig.gdshader"
const MOTE: Color = Color("e8b66c")  ## the spare's light motes (warm sun, never Desire's parry gold)
const MOTE_HI: Color = Color("f6e2ae")
const GROUND: float = 562.0  ## the shore line in bottom.png
const IT_X: float = 650.0  ## where it lies
const HE_X: float = 520.0  ## where he lands (clear of its head: it lies with its head toward him)
const STAB_X: float = IT_X - 93.0  ## where he stands to drive the blade into it below its head (the plunge drawing's blade is 46 px ahead of his feet)
## Run 20 C (R3, GG: "the blade goes to the head"): he stands so the plunge drawing's blade (23 px ahead of his feet) goes down
## through its SKULL (the head of the mirrored lying drawing is 60 px left of its anchor); the caved head's drawing has the blade's stub there.
const KILL_X: float = IT_X - 66.0  ## Run 34 lead (DESIRE_BUGS bug 2): HEAD_AT.x - 23, the blade into the measured skull
const ICHOR: Color = Color("9a1d3c")  ## ferrum_2: its ichor (the lead's call: gold-crimson, no realistic viscera)
const ICHOR_D: Color = Color("4e1030")
const ICHOR_HI: Color = Color("e8b66c")  ## a rare wet glint in the spray
const HEAD_AT: Vector2 = Vector2(IT_X - 43.0, GROUND - 25.0)  ## its skull, where the blade goes in (the stage)
## Run 21 lead (RETIRE_LIST R21-4): the kill always goes to the head; F2 FINALE > THE KILL: TO THE HEAD and Run 19's plunge beside its head
## are gone (GG 13 Nov: "it's striking the ground next to it").
const HOLD_F: int = 90  ## 1.5 s to choose
# R63Z begin
const R63Z_K3_F: int = 40  ## Run 63 Z (Z1): K3 without the whitening: a short kneel over the blade (was 150 ticks of hair going white)
const R63Z_K6_F: int = 160  ## Run 63 Z (Z1): K6 without Seren: he walks away into the storm for 2.7 s (was 480 ticks, 8 s, for her to come in)
# R63Z end
const LYING_ANCHOR: Vector2i = Vector2i(87, 152)  ## the lying drawings' ground point (tools/r19b/end_assets.py measures it)
const KILL_HIT_S: float = 230.09  ## the theme's one massive impact (lane C measured 3:50.09); the blade uses Music.seconds_to_hit() itself
const COMMON: Array[int] = [72, 110, 1000000]
const KILL: Array[int] = [130, 70, 46, 150, 250, 210, 480, 200, 240]  ## K3 2.5 s (B2 critic: the close held ~5 s), K4 longer
const SPARE: Array[int] = [130, 150, 300, 320, 420, 240]
const DAWN: Array[Color] = [Color("221a3d"), Color("31244f"), Color("443060"), Color("5b3d6e"), Color("774a78"), Color("94587a"),
	Color("b0687a"), Color("c97f6e"), Color("dc9a64")]
const STORM: Array[Color] = [Color("0d1024"), Color("131833"), Color("1a2142"), Color("222b54"), Color("2c3764"), Color("394572"),
	Color("4a577f"), Color("5e6a90"), Color("767f9e")]
const SUN: Array[Color] = [Color("5b3d6e"), Color("774a78"), Color("94587a"), Color("b0687a"), Color("c97f6e"), Color("dc9a64"),
	Color("e8b66c"), Color("f0cf8c"), Color("f6e2ae")]
const RAIN_STORM: Color = Color("767f9e")
const RAIN_DAWN: Color = Color("b3a2c4")
const CARD_STORM: Array[Color] = [Color("b5b4d0"), Color("766c98"), Color("9a1d3c")]  ## letters, shadow, the rule
const CARD_DAWN: Array[Color] = [Color("f6e2ae"), Color("b0687a"), Color("e8b66c")]
const GOD: Array = [["god_ribs", 330.0, 120.0], ["god_skull", 150.0, 108.0]]  ## lane C's dead god pieces (tools/r19/dead_god.py's picks): x, height over the horizon
const AMBER: Color = Color("bf5700")  ## umbra_2: the amber it sets to
const HALO: Array[Color] = [Color("f4eee0"), Color("cdb2c0")]

static var test_hit_ticks: int = -1  ## captures / tests: the impact this many ticks after the blade comes up (no conductor)
static var auto_choice: StringName = &""  ## tests / the walkthrough: choose this (&"killed" / &"spared") once the prompts are up
# R48 begin: lane A, THE LYING BREATH (F2 DESIRE > R48 LYING BREATH, key r48_lying_breath, registered by lane F). ON: it breathes on the shore
# with a 7-drawing loop (assets/cutscenes/end/desire_lying_r48.png: the old poses 0..3 + 3 of Run 47's breath drawings that sit between them, played
# by the json's sequence with one hold per entry, 6/5 = 66 ticks a cycle as the old one). OFF: Run 47's 4-drawing ping-pong exactly (tests/r48_a_r47_fixtures_test).
const LYING_ROW: StringName = &"r48_lying_breath"
const LYING_ROW_DEFAULT: bool = false  ## the fallback while the row is unregistered (lane F registers it with the lead's default)
const LYING_R48: String = "desire_lying_r48"  ## tools/r48a/build_lying_r48.py (Run 47's loop: "desire_lying_r47")
var _lying_seq: Array = []  ## ON: the json's sequence (indices into the 7-cell sheet); empty = the old path
var _lying_holds: Array = []  ## ON: one hold per sequence entry (ticks)


static func lying_breath_on() -> bool:
	return F2Tunables.get_b(LYING_ROW, LYING_ROW_DEFAULT)


## The drawing of a sequence at tick s with ONE HOLD PER ENTRY (holds[i] ticks for seq[i]); looping or held on its last (`_seq` takes one hold).
static func _seq_holds(seq: Array, holds: Array, s: int, loop: bool) -> int:
	if seq.is_empty():
		return 0
	var total: int = 0
	for i: int in seq.size():
		total += maxi(1, int(holds[i]) if i < holds.size() else 1)
	var u: int = posmod(s, total) if loop else clampi(s, 0, total - 1)
	for i: int in seq.size():
		var h: int = maxi(1, int(holds[i]) if i < holds.size() else 1)
		if u < h:
			return int(seq[i])
		u -= h
	return int(seq[seq.size() - 1])


## ON: the R48 lying sheet and its json (cell 160, the same anchor as LYING_ANCHOR); false (the old sheet stays) when the row is OFF or a file is missing.
func _load_lying_r48() -> bool:
	if not lying_breath_on():
		return false
	var png: String = END_DIR + LYING_R48 + ".png"
	var js: String = END_DIR + LYING_R48 + ".json"
	if not ResourceLoader.exists(png) or not FileAccess.file_exists(js):
		return false
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(js))
	if not (j is Dictionary):
		return false
	var seq: Array = (j as Dictionary).get("sequence", []) as Array
	var holds: Array = (j as Dictionary).get("holds", []) as Array
	if seq.is_empty() or holds.size() != seq.size():
		return false
	_tex["desire_lying"] = load(png)
	_lying_seq = seq
	_lying_holds = holds
	return true
# R48 end

var room: Node = null  ## the finale room (bookkeeping at the end), null in a capture
var result: StringName = &""
var kill_k: float = 0.0
var spare_k: float = 0.0
var prompts: bool = false
var sky_mode: int = 0  ## 0 dawn, 1 storm, 2 sun
var sky_k: float = 0.0  ## how far into that mode (bands lift)
var rain_k: float = 0.4
var flash_f: int = 0
var hair_limit: float = 0.0  ## 0..100: the whitening rank reached (tests)
var eye_bright: bool = false
var halo_k: float = 0.0
var amber_k: float = 0.0  ## the spare: how far it has set to amber (tests)
var card_k: float = 0.0
var blade_tick: int = -1  ## tests: t when the blade went in
var k1_angle: int = 0  ## the raised blade's wait: 0 the two at 2x, 1 his blade high at 2x, 2 the storm wide (tests)
var k1_cuts: int = 0  ## tests: cuts inside that wait
var _k1_next: int = 0
var desire: Sprite2D = null
var hero: Sprite2D = null
var hair: Sprite2D = null
var marks: Node2D = null  ## his eye, its halo-shape, the dust (on the stage)
var h_strip: String = ""
var h_i: int = 0
var d_i: int = 0
var he: Vector2 = Vector2(HE_X, GROUND)
var it: Vector2 = Vector2(IT_X, GROUND)
var he_flip: bool = true  ## he faces left (toward it after the ride, it is on his left) until set
var _tex: Dictionary = {}
var _meta: Dictionary = {}
var _rig: ShaderMaterial = null
var _mat_d: ShaderMaterial = null
var _mat_h: ShaderMaterial = null
var _dust: Array[Vector4] = []  ## x, y, vx, life
var _catch: HandCatchShot = null
var _bolt: PackedVector2Array = PackedVector2Array()
## Run 19 B (the lead, B1): the backdrop is a swappable layer set: lane C's painted Bottom (art/arenas/bottom/<dawn|storm|sun>/, the
## CinemaBackdrop contract: the shore at y 562 of bottom.png's frame) replaces the drawn bands as soon as its folder has layers.
const BACKDROP_DAWN: Array[String] = ["res://art/arenas/bottom/dawn", "res://art/arenas/bottom"]
const BACKDROP_STORM: Array[String] = ["res://art/arenas/bottom/storm"]
const BACKDROP_SUN: Array[String] = ["res://art/arenas/bottom/sun", "res://art/arenas/bottom/dawn_clear"]
var _bd_dawn: CinemaBackdrop = null
var _bd_storm: CinemaBackdrop = null
var _bd_sun: CinemaBackdrop = null
var _sun_L: Dictionary = {}
var _grounds: Dictionary = {}  ## backdrop -> its stage group (only the one on screen is visible)
var _ended: bool = false
## Run 20 C (R3; GG live 10:08: "the kill animation needs to be on the head, it's striking the ground next to it, and it can do a black
## and white impact, so not full gore, and then the hair changes"): the blade lands IN its skull (KILL_X), a 4-tick black-and-white impact
## frame on the hit (allowed for this one blow), a small burst of ichor (no pool, no split, no spatter), its halo cracks and its shards fall,
## a strike smear; then his hair whitens (K3, as before).
var blade_in: bool = false  ## tests: the blade is in its skull (the caved head shows)
var cave_t: int = -1  ## ticks since the blade went in (-1: not yet)
var bw_f: int = -1  ## the black-and-white impact frame: ticks into it (-1: off); 0-1 white on black, 2-3 black on white
var bw_seen: int = 0  ## tests: ticks the impact frame was on screen
var _bottom: Sprite2D = null
var _drops: Array[Vector4] = []  ## x, y, vx, vy (stage px)
var _drop_col: PackedInt32Array = PackedInt32Array()  ## 0 ichor, 1 dark, 2 glint
var _shards: Array[Vector4] = []  ## the halo's shards: x, y, vx, vy
var _shard_land: Array[bool] = []
var _hero_img: Dictionary = {}  ## strip -> Image (his silhouette, for the spatter that sticks to him)
var gore_under: Node2D = null
var gore_over: Node2D = null


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func register_f2() -> void:
	F2Tunables.add_toggle("FINALE", ROW, "ENDINGS (DRAWN)", "ON (Run 19): after the ride, a drawn Bottom: the impact, the choice (hold to kill / hold to spare), and both endings fully cut, then the title. OFF: Run 18's choice and endings in the world", true)


static var _prepared: EndingShot = null


## Build the Bottom ahead (during the ride or the Fall's last stage): held, warmed behind the world, hidden.
static func prepare(tree: SceneTree, finale_room: Node = null) -> void:
	if is_instance_valid(_prepared) or tree == null:
		return
	_prepared = EndingShot.new()
	_prepared.id = &"ending"
	_prepared.room = finale_room
	_prepared.held = true
	tree.root.add_child(_prepared)


static func play(tree: SceneTree, finale_room: Node = null) -> EndingShot:
	if is_instance_valid(_prepared) and _prepared.held:
		var p: EndingShot = _prepared
		_prepared = null
		p.room = finale_room
		p.release()
		return p
	var s: EndingShot = EndingShot.new()
	s.id = &"ending"
	s.room = finale_room
	tree.root.add_child(s)
	return s


func _build() -> void:
	shots = PackedInt32Array(COMMON)
	_meta = JSON.parse_string(FileAccess.get_file_as_string(END_DIR + "end.json")) as Dictionary if FileAccess.file_exists(END_DIR + "end.json") else {}
	for k: String in ["hero_walk", "hero_idle", "hero_stab"]:
		if ResourceLoader.exists(END_DIR + k + ".png"):
			_tex[k] = load(END_DIR + k + ".png")
			_tex[k + "_hair"] = load(END_DIR + k + "_hair.png")
	_tex["hero_land"] = load(HERO_PL + "hard_land.png")
	for gp: Array in [["god_ribs", "res://art/kit/src/pl19_god_ribs_0.png"], ["god_skull", "res://art/kit/src/pl19_god_skull_3.png"]]:
		if ResourceLoader.exists(String(gp[1])):
			_tex[String(gp[0])] = load(String(gp[1]))
	_tex["hero_ride_b"] = load(RIDE_DIR + "hero_ride_b.png")
	var sh: Shader = load("res://game/story/rim_light.gdshader") as Shader
	_mat_d = ShaderMaterial.new()
	_mat_d.shader = sh
	_mat_h = ShaderMaterial.new()
	_mat_h.shader = sh
	_bd_dawn = CinemaBackdrop.load_first(BACKDROP_DAWN)
	_bd_storm = CinemaBackdrop.load_first(BACKDROP_STORM)
	_bd_sun = CinemaBackdrop.load_first(BACKDROP_SUN)
	if _bd_sun != null:
		_sun_L = _bd_sun.take("02_sun")  # lane C's painted sun: this shot raises it itself (the first sun comes up behind the ridges)
	var bottom: Sprite2D = Sprite2D.new()
	_bottom = bottom
	bottom.name = "BottomArt"
	bottom.visible = _bd_dawn == null  # lane C's painted Bottom (its own shore and ribs) replaces Run 18's when it lands
	bottom.texture = load(BOTTOM) as Texture2D
	bottom.centered = false
	bottom.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.add_child(bottom)
	for bd: CinemaBackdrop in [_bd_dawn, _bd_storm, _bd_sun]:  # lane C's grounds: on the stage (they take the 2x with the fighters)
		if bd == null:
			continue
		var group: Node2D = Node2D.new()
		group.name = "Ground_" + bd.folder.get_file()
		for sp: Sprite2D in bd.stage_sprites():
			group.add_child(sp)
		stage.add_child(group)
		_grounds[bd] = group
	_tex["true"] = load(TRUE_SHEET)
	for extra: String in ["desire_small_a", "desire_small_b", "hero_catch"]:
		if ResourceLoader.exists(END_DIR + extra + ".png"):
			_tex[extra] = load(END_DIR + extra + ".png")
	if ResourceLoader.exists(END_DIR + "desire_lying.png"):
		_tex["desire_lying"] = load(END_DIR + "desire_lying.png")
	# R48 begin: lane A, the lying breath: ON swaps in the 7-drawing sheet and its sequence (OFF: nothing here runs)
	_load_lying_r48()
	# R48 end
	gore_under = Node2D.new()
	gore_under.name = "GoreUnder"
	gore_under.draw.connect(_draw_gore_under)
	stage.add_child(gore_under)
	desire = CinemaShot.strip_sprite(_tex["true"] as Texture2D, Vector2i(176, 168), Vector2i(73, 156))
	desire.material = _mat_d
	stage.add_child(desire)
	marks = Node2D.new()
	marks.name = "Marks"
	marks.draw.connect(_draw_marks)
	stage.add_child(marks)
	hero = CinemaShot.strip_sprite(_tex["hero_land"] as Texture2D, Vector2i(64, 64), Vector2i(32, 59))
	hero.material = _mat_h
	stage.add_child(hero)
	hair = Sprite2D.new()
	hair.centered = false
	hair.region_enabled = true
	hair.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rig = ShaderMaterial.new()
	_rig.shader = load(RIG_SHADER) as Shader
	_rig.set_shader_parameter(&"mode", 0)
	_rig.set_shader_parameter(&"limit", 0.0)
	hair.material = _rig
	hero.add_child(hair)
	_build_seren()
	gore_over = Node2D.new()
	gore_over.name = "GoreOver"
	gore_over.draw.connect(_draw_gore_over)
	stage.add_child(gore_over)
	_light(Color("cdb2c0"), Color("94587a"), 0.08)


# ------------------------------------------------------------------ Run 27 T: Seren in both endings (BEGIN with the story ON)
## Kill: as he walks away toward the academy she comes in from the left, sees the white hair, stops, steps back with her hand on her sword
## (lane S's clip step_back) and says end_kill; he walks past her into the storm. Spare: in the dawn hold she walks in, finds him, sits
## beside him (sit) and says end_spare. Her line starts on the music's next beat (CinemaShot.beat_wait). Lane S's game/npc/seren.tscn.
const SEREN_SCENE: String = "res://game/npc/seren.tscn"
var seren: Node2D = null
var seren_marks: Array[String] = []  ## tests: "in", "stop", "step_back", "line", "sit"
var _seren_line_at: int = -1
const SEREN_HE_X: float = 400.0  ## where he stops in the kill, facing her
const SEREN_AT_X: float = 320.0  ## where she stops (80 px from him: the drawings never meet)
const SEREN_STOP_F: float = 400.0
const SEREN_WIDE: Vector2 = Vector2(380.0, 450.0)
const BREATH_F: int = 36  ## her held drawing breathes 1 px up and down (a hold, never a freeze)
var _seren_rest_y: float = GROUND
var _seren_hold: bool = false


## A held last drawing breathes: 1 px every BREATH_F ticks.
func _seren_breathe(s: int) -> void:
	if seren == null or not _seren_hold:
		return
	seren.position.y = _seren_rest_y - (1.0 if (s / BREATH_F) % 2 == 1 else 0.0)


static func seren_on() -> bool:
	# R63Z begin
	return Chain.active and Story.on() and not R63ZLast.no_seren()  # Z1 (the lead): her end beat teases a fight that does not exist: not played
	# R63Z end


func _build_seren() -> void:
	if not seren_on():
		return
	if ResourceLoader.exists(SEREN_SCENE):
		seren = (load(SEREN_SCENE) as PackedScene).instantiate() as Node2D
	else:
		seren = StoryScene._StandIn.new()
	seren.name = "Seren"
	seren.visible = false
	stage.add_child(seren)


func _seren_play(c: StringName) -> void:
	if seren != null and seren.has_method(&"play"):
		seren.call(&"play", c)


func _seren_face(d: int) -> void:
	if seren != null and seren.has_method(&"face"):
		seren.call(&"face", d)


## Her line on the next beat at or after tick `s0` of the shot.
func _seren_line(id: String, s: int, s0: int) -> void:
	if s == s0:
		_seren_line_at = s0 + CinemaShot.beat_wait()
	if s == _seren_line_at and seren != null:
		seren_marks.append("line")
		StoryLines.say(id, seren, 2.6)


func _seren_kill(m: int, s: int) -> void:
	if seren == null:
		return
	match m:
		6:  # he walks away to the left; she comes in from the left toward him
			if s == 120:
				seren.visible = true
				seren.position = Vector2(250.0, GROUND)
				_seren_face(1)
				_seren_play(&"walk")  # she has no run clip (the lead cut it): a quick walk
				seren_marks.append("in")
			if s > 120 and s <= 230:
				seren.position.x = roundf(lerpf(250.0, SEREN_AT_X, float(s - 120) / 110.0))
			if s == 231:
				_seren_play(&"idle")
				seren_marks.append("stop")
			if s == 300:
				_seren_play(&"step_back")  # he comes near; she sees the white hair: a step back, her hand on her sword
				seren_marks.append("step_back")
			if s > 300 and s <= 312:
				seren.position.x = SEREN_AT_X - float((s - 300) / 3)
			if s == 360:
				_seren_hold = true  # step_back's last drawing holds, breathing
				_seren_rest_y = GROUND
			_seren_breathe(s)
			_seren_line("end_kill", s, 330)
		7, 8:  # they stand in the storm; she holds step_back's last drawing (her hand on the hilt), breathing
			seren.visible = true
			_seren_hold = true
			_seren_breathe(s + 1000 * m)


func _seren_spare(m: int, s: int) -> void:
	if seren == null:
		return
	var at: float = STAB_X - 30.0
	match m:
		4:  # the dawn hold: she finds him and sits beside him
			if s == 70:
				seren.visible = true
				seren.position = Vector2(STAB_X - 150.0, GROUND)
				_seren_face(1)
				_seren_play(&"walk")
				seren_marks.append("in")
			if s > 70 and s <= 230:
				seren.position.x = roundf(lerpf(STAB_X - 150.0, at, float(s - 70) / 160.0))
			if s == 231:
				_seren_play(&"idle")
				seren_marks.append("stop")
			if s == 250:
				_seren_play(&"sit")
				seren_marks.append("sit")
			if s == 300:
				_seren_hold = true  # the sit's last drawing holds beside him, breathing (the critic: 82 frozen frames)
				_seren_rest_y = GROUND
			_seren_breathe(s)
			_seren_line("end_spare", s, 270)
		5:
			seren.visible = true
			seren.position.x = at
			_seren_hold = true
			_seren_rest_y = GROUND
			_seren_breathe(s + 5000)


func _light(rim: Color, tint: Color, k: float) -> void:
	for m: ShaderMaterial in [_mat_d, _mat_h]:
		m.set_shader_parameter(&"rim_col", rim)
		m.set_shader_parameter(&"tint", tint)
		m.set_shader_parameter(&"tint_k", k)
		m.set_shader_parameter(&"light_dir", Vector2(1.0, -1.0))


## No skip before the choice is made (attack is the kill button); after it, the base rule (once seen, a fresh press).
func _skip_pressed() -> bool:
	if result == &"" or shot <= 2:
		return false
	return super()


## Choose (the room's hold, a test, the walkthrough). Ignored before the prompts or after a choice.
func choose(r: StringName) -> void:
	if result != &"" or shot != 2:
		return
	result = r
	prompts = false
	shots[2] = st + 1  # the choice shot ends now; the ending's shots follow
	shots.append_array(PackedInt32Array(KILL if r == &"killed" else SPARE))
	# R63Z begin
	if r == &"killed" and R63ZLast.no_white_hair():  # Z1: K3 (his hair goes white) is a short kneel over the blade: no white hair
		shots[shots.size() - KILL.size() + 3] = R63Z_K3_F
		if not seren_on():
			shots[shots.size() - KILL.size() + 6] = R63Z_K6_F  # Z1 (the lead, 03:10): K6 alone (no Seren comes) is a short walk away, not 8 s
	# R63Z end
	GameState.record_desire(r)
	if r == &"spared":
		_room_stage(&"ending", r)  # lane C: the motif resolves (the Lullaby's outro)
	# a kill moves the room to "ending" when the blade comes up (K1): lane C's impact section then plays, and the blade waits for its hit


func _room_stage(st: StringName, r: StringName = &"") -> void:
	if room != null and is_instance_valid(room) and room.has_method(&"cinema_stage"):
		room.call(&"cinema_stage", st, r)


func _music(role: StringName, fallback: StringName) -> void:
	var m: Node = CinemaShot.music()
	if m == null or not m.has_method(&"play_section"):
		return
	var sec: StringName = StringName(m.call(&"section_for_role", role)) if m.has_method(&"section_for_role") else role
	if m.has_method(&"has_section") and not bool(m.call(&"has_section", sec)):
		sec = fallback
	if sec == &"" or (m.has_method(&"has_section") and not bool(m.call(&"has_section", sec))):
		return
	m.call(&"play_section", sec)


func _music_cut() -> void:
	var m: Node = CinemaShot.music()
	if m != null and m.has_method(&"cut_to_silence"):
		m.call(&"cut_to_silence", false)


## Ticks until the playing section's marked hit (lane C: Music.seconds_to_hit, the impact's blow at 3:50.09); -1 when there is none.
func _ticks_to_hit() -> int:
	var m: Node = CinemaShot.music()
	if m == null or not m.has_method(&"seconds_to_hit"):
		return -1
	var sec: float = float(m.call(&"seconds_to_hit"))
	return int(roundf(sec * 60.0)) if sec >= 0.0 else -1


func _on_shot(n: int) -> void:
	smash = 1
	match n:
		0:
			cam = Vector2(600.0, 300.0)
		2:
			cam = Vector2(600.0, 470.0)
			# R63Z begin
			if R63ZLast.auto_choice() != &"":  # Z1 (the lead, 02:30): no choice shot at all: its own ending at once, no near-silence
				R63ZLast.note("auto_kill")
				choose(R63ZLast.auto_choice())
			else:
				_room_stage(&"choose")  # lane C: near-silence while the player chooses
			# R63Z end
	if result == &"killed":
		match n - 3:
			1:
				smash = 2
				_room_stage(&"ending", result)  # lane C cues the theme's impact section now; the blade waits for its hit (below)
			2:
				smash = 2
				blade_tick = t
			3:
				smash = 2
			5:
				smash = 2
			6:
				sky_mode = 1
				smash = 2  # the lead (walk b1a): a medium shot of him walking away while the lightning shows the god
	elif result == &"spared":
		match n - 3:
			1:
				smash = 2  # the catch, drawn in the scene (the B1 critic: drop the reused hand-catch close-up)
			3:
				sky_mode = 2
				sky_k = 0.0
	_shot_tick(n, 0)


func _shot_tick(n: int, s: int) -> void:
	var L: float = float(shots[n])
	var k: float = CinemaShot.ease_k(float(s), minf(L, 600.0))
	if flash_f > 0:
		flash_f -= 1
	match n:
		0:  # out of the cloud: they fall into the frame
			cam = Vector2(600.0, lerpf(300.0, 440.0, k))
			var fall: float = clampf(float(s) / L, 0.0, 1.0)
			it = Vector2(lerpf(560.0, IT_X, fall), lerpf(250.0, GROUND - 30.0, fall * fall))
			_show_desire(36 + (t / 4) % 4, true)
			he = it + Vector2(-9.0, -61.0)  # on its shoulders (the ride's seat on the dive drawing, mirrored)
			_show_hero("hero_ride_b", (t / 4) % 6, true)
		1:  # the impact
			if s == 0:
				it.x = IT_X  # Run 34 lead: the fall's lerp stops short of IT_X (~648.75); the kill aims at IT_X
				it.y = GROUND
				_dust_burst(it.x, 26)
			var shake: int = 3 - s / 3 if s < 9 else 0
			cam = Vector2(600.0 + float(shake * (1 if s % 2 == 0 else -1)), 470.0)
			_show_desire(_seq([40, 41, 42, 43, 44, 45, 46, 47], s, 4, false), true)
			var u: float = clampf(float(s) / 34.0, 0.0, 1.0)  # thrown clear: an arc to where he lands
			he = Vector2(lerpf(it.x - 9.0, HE_X, u), lerpf(GROUND - 61.0, GROUND, u * u) - 30.0 * sin(u * PI))
			if s < 34:
				_show_hero("hero_ride_b", 0, true)
			else:
				he = Vector2(HE_X, GROUND)
				_show_hero("hero_land", mini((s - 34) / 6, 3), false)
		2:  # the choice
			he = Vector2(HE_X, GROUND)
			_show_lying(s)
			if s < 40:
				_show_hero("hero_land", 3, false)
			else:
				_show_hero("hero_idle", (s / 10) % 8, false)
			# R63Z begin
			var r63z: StringName = R63ZLast.auto_choice()  # Z1 (row ON, the last fight): no KILL / SPARE prompts; its own ending at once
			prompts = s >= 50 and result == &"" and r63z == &""
			if r63z != &"" and result == &"" and s >= 50:
				R63ZLast.note("auto_kill")
				choose(r63z)
			# R63Z end
			if prompts:
				_choice_input()
				if auto_choice != &"" and s >= 80:
					choose(auto_choice)
	if result == &"killed" and n >= 3:
		_kill_tick(n - 3, s, L)
		_seren_kill(n - 3, s)
	elif result == &"spared" and n >= 3:
		_spare_tick(n - 3, s, L)
		_seren_spare(n - 3, s)
	_dust_tick()
	_gore_tick()
	marks.queue_redraw()


func _choice_input() -> void:
	var a: bool = Input.is_action_pressed(&"attack_a")
	var g: bool = Input.is_action_pressed(&"grapple")
	kill_k = clampf(kill_k + (1.0 / float(HOLD_F) if a and not g else -2.0 / float(HOLD_F)), 0.0, 1.0)
	spare_k = clampf(spare_k + (1.0 / float(HOLD_F) if g and not a else -2.0 / float(HOLD_F)), 0.0, 1.0)
	if kill_k >= 1.0:
		choose(&"killed")
	elif spare_k >= 1.0:
		choose(&"spared")


func _kill_tick(m: int, s: int, L: float) -> void:
	var k: float = CinemaShot.ease_k(float(s), L)
	if m < 4:
		_show_dead(s)
		_mat_d.set_shader_parameter(&"dissolve", 0.0)
	elif m == 4:
		_show_dead(s)
		_mat_d.set_shader_parameter(&"dissolve", floorf(k * 8.0) / 8.0)  # its body comes apart in the storm, in whole-pixel steps
	else:
		desire.visible = false
	match m:
		0:  # he walks to it
			he = Vector2(lerpf(HE_X, KILL_X, k), GROUND)
			he_flip = false
			_show_hero("hero_walk", (t / 8) % 8, false)
			cam = Vector2(lerpf(600.0, 620.0, k), 470.0)
			rain_k = 0.45
		1:  # the blade comes up, held until the theme's hit (Music.seconds_to_hit), 1 s without a conductor
			var hit: int = _ticks_to_hit()
			if hit < 0 and test_hit_ticks > 0:
				hit = test_hit_ticks - s  # captures / tests without a conductor: the wait as the song would hold it
			if hit >= 0:
				shots[shot] = clampi(s + hit, 24, 300)
			# Run 19 B (the lead, walk b2pre: the raised blade held a near-still 2x for 6-7 s while it waited for the impact): the wait
			# lives. It cuts between three angles on the music's beats (every >= 72 ticks): the two of them at 2x, the storm wide at 1x
			# (a lightning on that cut), his raised blade high at 2x; the blade trembles (1 px, every 6 ticks), its chest heaves (its
			# lying breath), the rain grows heavier.
			if s == 0:
				k1_angle = 0
				_k1_next = 72 + CinemaShot.beat_wait()
			elif s >= _k1_next:
				k1_angle = [2, 0, 1][k1_angle]  # 0 -> 2 -> 1 -> 0
				k1_cuts += 1
				_k1_next = s + 72 + CinemaShot.beat_wait()
				if k1_angle == 2:
					_lightning()
			he = Vector2(KILL_X + (1.0 if s > 12 and (s / 6) % 2 == 1 else 0.0), GROUND)
			_show_hero("hero_stab", 0 if s < 10 else (1 if (s / 10) % 3 != 2 else 0), false)  # he lifts the blade over his head and holds it, his grip shifting (Run 20 C, critic B1: no 1.2 s still drawing)
			rain_k = lerpf(0.45, 0.8, clampf(float(s) / 300.0, 0.0, 1.0))
			match k1_angle:
				0:
					smash = 2
					cam = Vector2(KILL_X, GROUND) + Vector2(26.0, -40.0)
				1:
					smash = 2
					cam = Vector2(KILL_X, GROUND) + Vector2(-30.0, -50.0)  # his raised blade against the storm, him low right (Run 20 C, critic B1: framed lower, no empty band over it)
				_:
					smash = 1
					cam = Vector2(610.0, 470.0)
		2:  # the blade goes in
			# Run 20 C (R3): the blade comes down INTO ITS SKULL on the hit: the drop (2 ticks, a strike smear), the blade in on tick 2,
			# a 4-tick black-and-white impact frame, a small burst of ichor, its halo cracks and its shards fall; a short shake. Then
			# the kneel, his hands on the hilt.
			_show_hero("hero_stab", 4 if s < 2 else (5 if s < 14 else _n("hero_stab") - 1), false)
			smash = 2  # the blow is close, whatever angle the wait ended on
			if s == 2:
				_blade_in()
			var sh: int = (3 - s / 3) if s >= 2 and s < 11 else 0
			cam = he + Vector2(26.0 + float(sh * (1 if s % 2 == 0 else -1)), -36.0)
		3:  # his hair goes white, strand by strand (one strand's step every 3 ticks; GameState.hair_whiteness at the end)
			_show_hero("hero_stab", _n("hero_stab") - 1, false)
			cam = he + Vector2(24.0, -34.0)
			hair_limit = clampf(float(s - 20) / (L - 50.0) * 100.0, 0.0, 100.0)
			hair_limit = floorf(hair_limit / 3.0) * 3.0
			# R63Z begin
			if R63ZLast.no_white_hair():  # Z1: his hair stays dark
				hair_limit = 0.0
			elif s == int(L) - 1:
				GameState.awaken(GameState.AWAKEN_MAX_VISIBLE)
				hair_limit = 100.0
			# R63Z end
			rain_k = lerpf(0.45, 0.6, k)
		4:  # the storm gets heavier; its body comes apart
			_show_hero("hero_stab", _n("hero_stab") - 1, false)  # Run 20 C: he stays knelt over the blade, breathing (no still hold)
			# R63Z begin
			hair_limit = 0.0 if R63ZLast.no_white_hair() else 100.0  # Z1: his hair stays dark
			# R63Z end
			cam = Vector2(610.0, 470.0)
			sky_mode = 1
			sky_k = k
			rain_k = lerpf(0.6, 1.0, k)
			if s == 60:
				_lightning()
		5:  # his eye lights in its opal; the halo-shape forms behind him
			he = Vector2(KILL_X, GROUND)
			_show_hero("hero_idle", (s / 10) % 8, true)  # Run 20 C: 10 (12 held 13 across the cut)
			cam = he + Vector2(0.0, -36.0)
			eye_bright = true
			halo_k = k
			desire.visible = false
		6:  # he turns and walks away, toward the academy; lightning shows the god in the clouds
			desire.visible = false
			eye_bright = false
			halo_k = maxf(0.0, 1.0 - k * 3.0) * 0.6
			he_flip = true
			if seren != null:  # Run 27 T (the critic, end_kill): Seren comes; he stops short of her (>= 40 px) and stands, the cut lands on a still pose
				var u: float = clampf(float(s) / SEREN_STOP_F, 0.0, 1.0)
				he = Vector2(lerpf(KILL_X, SEREN_HE_X, u * (2.0 - u)), GROUND).round()
				if s < SEREN_STOP_F:
					_show_hero("hero_walk", (t / 9) % 8, true)
				else:
					_show_hero("hero_idle", (s / 10) % 8, true)
			else:
				he = Vector2(lerpf(KILL_X, 380.0, clampf(float(s) / L, 0.0, 1.0)), GROUND)
				_show_hero("hero_walk", (t / 9) % 8, true)
			cam = he + Vector2(-30.0, -44.0)  # 2x: he walks into the left of the frame toward the academy, the storm ahead of him
			if s == 90 or s == 300:
				_lightning()
		7:  # the storm holds: he is gone into it (Run 27: with Seren there, he stands facing her, both in the storm, wide)
			if seren != null:
				he = Vector2(SEREN_HE_X, GROUND)
				_show_hero("hero_idle", (s / 10) % 8, true)
				cam = SEREN_WIDE
			else:
				he = Vector2(380.0 - float(s) * 0.5, GROUND)
				_show_hero("hero_walk", (t / 9) % 8, true)
				hero.visible = he.x > 300.0
				cam = Vector2(520.0, 440.0)
		8:  # the card
			card_k = clampf(float(s) / 40.0, 0.0, 1.0)
			if seren != null:
				_show_hero("hero_idle", (s / 10) % 8, true)
				cam = SEREN_WIDE
			else:
				hero.visible = false
				cam = Vector2(520.0, 440.0)


func _spare_tick(m: int, s: int, L: float) -> void:
	var k: float = CinemaShot.ease_k(float(s), L)
	match m:
		0:  # he lowers the blade: he walks to it, raises it, lowers it
			_show_lying(s)
			he_flip = false
			if s < 60:
				he = Vector2(lerpf(HE_X, STAB_X, float(s) / 60.0), GROUND)
				_show_hero("hero_walk", (t / 8) % 8, false)
			elif s < 90:
				_show_hero("hero_stab", 1 if (s >= 70 and s < 80) else 0, false)  # Run 20 C: he raises the blade and lowers it (10 ticks a drawing)
			else:
				_show_hero("hero_idle", (s / 10) % 8, false)
			cam = Vector2(620.0, 470.0)
		1:  # it tries to rise and comes apart; he drops to a knee and catches it (its head in his cupped hands)
			he = Vector2(STAB_X + 14.0, GROUND)
			_show_hero("hero_catch" if _tex.has("hero_catch") else "hero_idle", 0, false)
			_show_lying(s)
			_mat_d.set_shader_parameter(&"dissolve", floorf(clampf(float(s) / L, 0.0, 1.0) * 4.0) / 10.0)  # it falls apart, in steps
			cam = Vector2(STAB_X + 40.0, 520.0)
		2:  # it shrinks toward its true form A (drawn steps, never a scale) and sets to amber beside him on the shore
			he = Vector2(STAB_X + 14.0, GROUND)
			_show_hero("hero_catch" if _tex.has("hero_catch") else "hero_idle", 0, false)
			smash = 2
			cam = Vector2(STAB_X + 40.0, 520.0)
			if s < 50:
				_show_lying(s)
				_mat_d.set_shader_parameter(&"dissolve", 0.4 + floorf(float(s) / 50.0 * 3.0) / 10.0)
			elif s < 130 or not _tex.has("desire_small_b"):
				_show_small("desire_small_a", s)
				if s < 74:  # the smaller form gathers out of the pieces (whole clumps, 4 steps), no pop from the big body
					_mat_d.set_shader_parameter(&"dissolve", floorf(float(74 - s) / 6.0) * 0.2)
			else:
				_show_small("desire_small_b", s)
				if s < 142:
					_mat_d.set_shader_parameter(&"dissolve", floorf(float(142 - s) / 6.0) * 0.25)
			if s == 50 or s == 130:
				_dust_burst(it.x - 20.0, 8)
			amber_k = floorf(clampf((float(s) - 150.0) / (L - 170.0), 0.0, 1.0) * 6.0) / 6.0
			_amber(amber_k)
		3:  # the storm breaks: the clouds part, the rain thins, the first sun
			_show_small("desire_small_b", 0)
			_amber(1.0)
			_show_hero("hero_idle", (s / 10) % 8, false)
			sky_mode = 2
			sky_k = k
			rain_k = lerpf(0.4, 0.0, k)
			_light(Color("f6e2ae").lerp(Color("cdb2c0"), 1.0 - k), Color("e8b66c"), 0.08 + 0.1 * k)
			_amber(1.0)
			cam = Vector2(600.0, lerpf(470.0, 450.0, k))
		4:  # hold, close: the first sun on the two of them; his hair stays dark
			_show_small("desire_small_b", 0)
			_amber(1.0)
			_show_hero("hero_idle", (s / 10) % 8, false)
			smash = 2
			cam = Vector2(STAB_X + 40.0, 516.0)
			rain_k = 0.0
		5:
			_show_small("desire_small_b", 0)
			_amber(1.0)
			_show_hero("hero_idle", (s / 10) % 8, false)
			smash = 1
			cam = Vector2(600.0, 450.0)
			card_k = clampf(float(s) / 40.0, 0.0, 1.0)


## It sets to amber (the spare): its colours lean flat toward the amber ramp by k (whole steps), a warm rim.
func _amber(k: float) -> void:
	amber_k = k
	_mat_d.set_shader_parameter(&"lean_flat", 0.0)  # spare10: a flat lean made it an orange ball; its own shading kept (hair, wings read)
	_mat_d.set_shader_parameter(&"tint", AMBER)
	_mat_d.set_shader_parameter(&"tint_k", 0.5 * k)
	if k > 0.0:
		_mat_d.set_shader_parameter(&"rim_col", Color("ffc890"))


## The spare: its smaller drawn forms (desire_small_a, desire_small_b), set on the shore beside him, a 1 px breath.
func _show_small(name: String, s: int) -> void:
	var tex: Texture2D = _tex.get(name, null) as Texture2D
	if tex == null:
		_show_lying(0)
		return
	_mat_d.set_shader_parameter(&"dissolve", 0.0)
	var md: Dictionary = _meta.get(name, {}) as Dictionary
	var cell: Array = md.get("cell", [tex.get_width(), tex.get_height()]) as Array
	var an: Array = md.get("anchor", [tex.get_width() / 2, tex.get_height() - 1]) as Array
	desire.texture = tex
	desire.set_meta(&"cell", Vector2i(int(cell[0]), int(cell[1])))
	desire.set_meta(&"anchor", Vector2i(int(an[0]), int(an[1])))
	CinemaShot.show_cell(desire, 0, true)
	d_i = 200 if name.ends_with("a") else 201
	desire.position = Vector2(STAB_X + 44.0, GROUND + float((s / 12) % 2 if amber_k < 1.0 else 0)).round()  # Run 20 C: it breathes until it has set
	desire.visible = true


## Run 20 C (R3): it lies on the shore breathing until the blade is in; then its breath stops (its first lying drawing; the drip from
## the wound and the falling shards move over it).
func _show_dead(s: int) -> void:
	if not blade_in:
		_show_lying(s)
		return
	_show_lying(0)
	CinemaShot.show_cell(desire, 0, true)
	d_i = 100


func _blade_in() -> void:
	blade_in = true
	cave_t = 0
	# the spray: droplets out of the split, mostly up and back toward him (the blade came from his side), a few the other way
	bw_f = 0
	for i: int in 16:
		var h: int = (i * 7919 + 104729) % 997
		var toward: float = -1.0 if i % 5 != 0 else 1.0
		var spd: float = 1.0 + float(h % 23) * 0.08
		var up: float = 1.2 + float((h / 7) % 19) * 0.12
		_drops.append(Vector4(HEAD_AT.x + float(h % 5 - 2), HEAD_AT.y - 6.0, toward * spd * (0.4 + float(h % 3) * 0.3), -up))
		_drop_col.append(2 if i % 9 == 0 else (1 if i % 3 == 0 else 0))
	# the halo: it was over its head; it cracks now and its shards fly on tick 4
	_dust_burst(HEAD_AT.x, 8)


func _gore_tick() -> void:
	if cave_t < 0:
		return
	cave_t += 1
	if bw_f >= 0:
		bw_f += 1  # 1-2 white on black, 3-4 black on white, then the colours come back
		if bw_f > 4:
			bw_f = -1
		else:
			bw_seen += 1
		_apply_bw()
	if cave_t == 4:
		for i: int in 9:
			var a: float = deg_to_rad(200.0 + float(i) * 17.0)
			_shards.append(Vector4(HEAD_AT.x + cos(a) * 11.0, HEAD_AT.y - 20.0 + sin(a) * 4.0, cos(a) * (1.2 + float(i % 3) * 0.5), -1.6 - float(i % 4) * 0.5))
			_shard_land.append(false)
	for i: int in range(_drops.size() - 1, -1, -1):
		var d: Vector4 = _drops[i]
		d.x += d.z
		d.y += d.w
		d.w += 0.22
		if d.y >= GROUND:  # GG (10:08): "not full gore": a drop that lands is gone (no splats, no pool, nothing sticks to him)
			_drops.remove_at(i)
			_drop_col.remove_at(i)
		else:
			_drops[i] = d
	for i: int in _shards.size():
		if _shard_land[i]:
			continue
		var p: Vector4 = _shards[i]
		p.x += p.z
		p.y += p.w
		p.w += 0.2
		if p.y >= GROUND - 1.0:
			p.y = GROUND - 1.0
			_shard_land[i] = true
		_shards[i] = p
	gore_under.queue_redraw()
	gore_over.queue_redraw()


## The black-and-white impact frame (GG 10:08, this blow only): the two of them flat white on black for 2 ticks, then flat black on
## white for 2, the ground and the sky gone; then the colours come back. Whole pixels, the materials' own flat lean (no shader of its own).
func _apply_bw() -> void:
	var on_bw: bool = bw_f >= 0
	var white_on_black: bool = bw_f >= 0 and bw_f <= 2
	for m: ShaderMaterial in [_mat_d, _mat_h]:
		if on_bw:
			m.set_shader_parameter(&"tint", Color("f4eee0") if white_on_black else Color("0b0912"))
			m.set_shader_parameter(&"tint_k", 1.0)
			m.set_shader_parameter(&"lean_flat", 1.0)
			m.set_shader_parameter(&"rim_on", 0.0)
		else:
			m.set_shader_parameter(&"lean_flat", 0.0)
			m.set_shader_parameter(&"rim_on", 1.0)
	if not on_bw:
		_light(Color("cdb2c0"), Color("94587a"), 0.08)
	hair.visible = hair.visible and not on_bw
	if is_instance_valid(_bottom):
		_bottom.visible = not on_bw and _bd_dawn == null
	for g: Variant in _grounds.keys():
		if on_bw:
			(_grounds[g] as Node2D).visible = false


## Is his drawing on screen opaque at `off` from his feet? (the spray that hits him sticks to him, never in the air beside him)
func _hero_px(off: Vector2) -> bool:
	var tex: Texture2D = hero.texture
	if tex == null:
		return false
	var key: String = tex.resource_path
	if not _hero_img.has(key):
		_hero_img[key] = tex.get_image()
	var img: Image = _hero_img[key] as Image
	var r: Rect2 = hero.region_rect
	var an: Vector2 = -hero.offset
	var lx: int = int(off.x + an.x)
	if hero.flip_h:
		lx = int(r.size.x) - 1 - lx
	var ly: int = int(off.y + an.y)
	if lx < 0 or ly < 0 or lx >= int(r.size.x) or ly >= int(r.size.y):
		return false
	return img.get_pixel(int(r.position.x) + lx, int(r.position.y) + ly).a > 0.5


func _gore_col(i: int) -> Color:
	return ICHOR_HI if i == 2 else (ICHOR_D if i == 1 else ICHOR)


## Under its body: nothing since GG's 10:08 note (no pool, no splats); kept for the F2 alternative.
func _draw_gore_under() -> void:
	pass


## Over everything: the spray in the air, the ichor on him (only where his drawing is), the halo and its shards, the strike smear.
func _draw_gore_over() -> void:
	if bw_f >= 0:
		return  # the impact frame is silhouettes only
	# its halo over its head until the blade: a thin cracked ellipse arc (ivory), then a crack across it, then shards
	if result == &"killed" and shot >= 3 and shot <= 3 + 4 and desire.visible:
		var hc: Vector2 = HEAD_AT + Vector2(0.0, -20.0)
		if cave_t < 4:
			for a: int in range(0, 360, 4):
				if a > 250 and a < 268:
					continue  # its old crack
				if cave_t >= 0 and a > 80 and a < 100:
					continue  # the blade's crack
				var p: Vector2 = (hc + Vector2(cos(deg_to_rad(float(a))) * 12.0, sin(deg_to_rad(float(a))) * 4.0)).round()
				gore_over.draw_rect(Rect2(p, Vector2(2.0, 1.0)), HALO[0] if a < 180 else HALO[1])
		for i: int in _shards.size():
			var q: Vector4 = _shards[i]
			var col: Color = HALO[1] if _shard_land[i] and cave_t > 90 else HALO[0]
			gore_over.draw_rect(Rect2(Vector2(q.x, q.y).round(), Vector2(3.0 if i % 2 == 0 else 2.0, 1.0)), col)
			gore_over.draw_rect(Rect2(Vector2(q.x, q.y + 1.0).round(), Vector2(1.0, 1.0)), Color("0b0912"))
	for i: int in _drops.size():
		var d: Vector4 = _drops[i]
		var big: bool = i % 4 == 0
		gore_over.draw_rect(Rect2(Vector2(d.x, d.y).round(), Vector2(2.0 if big else 1.0, 2.0 if big else 1.0)), _gore_col(_drop_col[i]))
	# the wound where the blade went in, and one slow drip from it down to the shore (it keeps the still body alive, never a pool)
	if blade_in and desire.visible and result == &"killed" and shot <= 3 + 4:
		gore_over.draw_rect(Rect2(HEAD_AT + Vector2(-1.0, -6.0), Vector2(3.0, 2.0)), ICHOR_D)
		var dy: float = float((cave_t / 3) % 24)
		gore_over.draw_rect(Rect2(HEAD_AT + Vector2(1.0, -4.0 + dy), Vector2(1.0, 2.0)), ICHOR)
	# the strike smear: the blade's fall from over his head into the skull (2 ticks): a pale band down its path
	if result == &"killed" and shot == 3 + 2 and st < 3:
		var x0: float = he.x + 22.0
		gore_over.draw_rect(Rect2(x0 - 1.0, he.y - 70.0, 3.0, 50.0), Color("f4eee0"))
		gore_over.draw_rect(Rect2(x0 + 2.0, he.y - 66.0, 1.0, 44.0), Color("cdb2c0"))


## It lies broken on the shore: its own lying drawings (assets/cutscenes/end/desire_lying.png, breathing) when they exist, else the
## true form's downed drawings.
func _show_lying(s: int) -> void:
	var lt: Texture2D = _tex.get("desire_lying", null) as Texture2D
	if lt == null:
		_show_desire(_seq([47, 48, 49, 50, 51, 52, 53, 54], s, 12, true), true)
		return
	desire.texture = lt
	desire.set_meta(&"cell", Vector2i(160, 160))
	desire.set_meta(&"anchor", LYING_ANCHOR)
	var n: int = maxi(1, lt.get_width() / 160)
	# R48 begin: lane A, the lying breath: ON plays the json's sequence with its per-entry holds on the 7-cell sheet (n = 7 from its width)
	if not _lying_seq.is_empty():
		d_i = 100 + _seq_holds(_lying_seq, _lying_holds, s, true) % n
		CinemaShot.show_cell(desire, d_i - 100, true)
		desire.position = it.round()
		desire.visible = true
		return
	# R48 end
	d_i = 100 + _seq([0, 1, 2, 3, 2, 1] if n >= 4 else [0], s, 11, true) % n  # Run 20 C: 11 (12 held 13 ticks across a cut)
	CinemaShot.show_cell(desire, d_i - 100, true)
	desire.position = it.round()
	desire.visible = true


## The drawing of a sequence at tick s, `hold` ticks each; looping or held on its last.
static func _seq(seq: Array, s: int, hold: int, loop: bool) -> int:
	var i: int = s / maxi(1, hold)
	return int(seq[i % seq.size()]) if loop else int(seq[mini(i, seq.size() - 1)])


func _n(strip: String) -> int:
	return int((_meta.get(strip, {}) as Dictionary).get("n", 1))


func _show_desire(i: int, flip: bool) -> void:
	d_i = i
	desire.visible = true
	desire.texture = _tex["true"] as Texture2D
	desire.set_meta(&"cell", Vector2i(176, 168))
	desire.set_meta(&"anchor", Vector2i(73, 156))
	CinemaShot.show_cell(desire, i, flip, 8)
	desire.position = it.round()


func _show_hero(strip: String, i: int, flip: bool) -> void:
	h_strip = strip
	h_i = i
	he_flip = flip
	var tex: Texture2D = _tex.get(strip, null) as Texture2D
	if tex == null:
		tex = _tex["hero_land"] as Texture2D
		strip = "hero_land"
	var cell: Vector2i = Vector2i(64, 64)
	var an: Vector2i = Vector2i(32, 59)
	if _meta.has(strip):
		var md: Dictionary = _meta[strip] as Dictionary
		cell = Vector2i(int((md["cell"] as Array)[0]), int((md["cell"] as Array)[1]))
		an = Vector2i(int((md["anchor"] as Array)[0]), int((md["anchor"] as Array)[1]))
	elif strip == "hero_ride_b":
		an = Vector2i(28, 59)
	hero.texture = tex
	hero.set_meta(&"cell", cell)
	hero.set_meta(&"anchor", an)
	CinemaShot.show_cell(hero, i, flip)
	# Run 20 C (R1: "the endings: no long still holds"): his one-drawing holds (the kneel over the blade, the catch) breathe: his whole
	# drawing rises 1 px every 10 ticks (his shoulders; the blade, at 1x, with him)
	var bob: float = 0.0
	if strip == "hero_catch" or (strip == "hero_stab" and i == _n("hero_stab") - 1):
		bob = float((t / 10) % 2)
	hero.position = (he - Vector2(0.0, bob)).round()
	hero.visible = true
	# the hair overlay: the same drawing of the mask strip, white up to the reached rank (hero_awaken_rig.gdshader, mode 0)
	var mk: Texture2D = _tex.get(strip + "_hair", null) as Texture2D
	hair.visible = mk != null and hair_limit > 0.0
	if mk != null:
		hair.texture = mk
		hair.region_rect = hero.region_rect
		hair.offset = hero.offset
		hair.flip_h = hero.flip_h
		_rig.set_shader_parameter(&"mask_tex", mk)
		_rig.set_shader_parameter(&"limit", hair_limit)


## His eye on this drawing (end.json), stage px; INF when the strip has none.
func _eye() -> Vector2:
	var md: Dictionary = _meta.get(h_strip, {}) as Dictionary
	var eyes: Array = md.get("eyes", []) as Array
	if h_i >= eyes.size():
		return Vector2.INF
	var e: Array = eyes[h_i] as Array
	var cell: Vector2i = hero.get_meta(&"cell") as Vector2i
	var ex: float = float(e[0])
	if hero.flip_h:
		ex = float(cell.x) - 1.0 - ex
	return hero.position + hero.offset + Vector2(ex, float(e[1]))


func _draw_marks() -> void:
	if bw_f >= 0:
		return  # Run 20 C: the impact frame is silhouettes only
	# its halo-shape, faint, behind his head: a thin broken arc over him, never round, never a bubble (ordered dither by halo_k)
	if halo_k > 0.01 and hero.visible:
		# a thin SOLID arc that grows from both sides toward the top as it forms (never dithered: no dotted line), a gap at the top
		var c: Vector2 = he + Vector2(0.0, -46.0)
		var reach: float = 80.0 * clampf(halo_k, 0.0, 1.0)  # degrees from each end
		for a: int in range(190, 351, 1):
			var from_end: float = minf(float(a - 190), float(350 - a))
			if from_end > reach or (a >= 262 and a <= 278):
				continue
			var p: Vector2 = (c + Vector2(cos(deg_to_rad(float(a))) * 22.0, sin(deg_to_rad(float(a))) * 9.0)).round()
			marks.draw_rect(Rect2(p, Vector2.ONE), HALO[1] if halo_k < 0.6 else HALO[0])
	# his lit eye: one pixel in the opal hue (brighter with its 4 arms once it lights in Desire's opal)
	var e: Vector2 = _eye()
	if e != Vector2.INF and hero.visible:
		var hc: Array = EyeTrail.opal_at(t * (3 if eye_bright else 1))
		marks.draw_rect(Rect2(e, Vector2.ONE), hc[0] as Color)
		if eye_bright:
			for o: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				marks.draw_rect(Rect2(e + o, Vector2.ONE), hc[1] as Color)
	for d: Vector4 in _dust:
		var r: int = int(3.0 + (30.0 - d.w) * 0.4)
		var col: Color = Color("b8a58a") if d.w > 12.0 else Color("766c98")
		marks.draw_rect(Rect2(Vector2(d.x, d.y).round() - Vector2(r, 1), Vector2(r, 2)), col)


func _dust_burst(x: float, n: int) -> void:
	for i: int in n:
		var dir: float = -1.0 if i % 2 == 0 else 1.0
		_dust.append(Vector4(x + dir * float(i % 7), GROUND - float(i % 5), dir * (0.8 + float(i % 4) * 0.5), 30.0))


func _dust_tick() -> void:
	for i: int in range(_dust.size() - 1, -1, -1):
		var d: Vector4 = _dust[i]
		d.x += d.z
		d.y -= 0.3
		d.w -= 1.0
		if d.w <= 0.0:
			_dust.remove_at(i)
		else:
			_dust[i] = d


func _lightning() -> void:
	flash_f = 8
	_bolt.clear()
	var x: float = 120.0 + float((t * 97) % 400)
	var y: float = 0.0
	while y < 200.0:
		_bolt.append(Vector2(x, y))
		x += float(((int(y) * 31 + t) % 9) - 4)
		y += 6.0


func _on_skip() -> void:
	if result == &"":
		result = &"spared" if auto_choice == &"spared" else &"killed"
		GameState.record_desire(result)
	# R63Z begin
	if result == &"killed" and not R63ZLast.no_white_hair():  # Z1: a skip never whitens his hair either
		GameState.awaken(GameState.AWAKEN_MAX_VISIBLE)
		hair_limit = 100.0
	# R63Z end
	card_k = 1.0
	if is_instance_valid(_catch):
		_catch.queue_free()


func _on_finish() -> void:
	if _ended:
		return
	_ended = true
	var tree: SceneTree = get_tree()
	if room != null and is_instance_valid(room) and room.has_method(&"cinema_ending_done"):
		room.call(&"cinema_ending_done", result)
	if tree != null:
		Showcase.ending_done(tree, result)


# ------------------------------------------------------------------ screen space
func _draw_back() -> void:
	if bw_f >= 0:
		back.draw_rect(Rect2(0.0, 0.0, float(W), float(H)), Color("0b0912") if bw_f <= 2 else Color("f4eee0"))
		return
	if _bd_dawn != null:
		var storm_on: bool = (sky_mode == 1 and sky_k > 0.5) or (result == &"killed" and shot >= 3 + 5)
		var sun_on: bool = sky_mode == 2 and sky_k > 0.5
		var bd: CinemaBackdrop = _bd_storm if storm_on and _bd_storm != null else (_bd_sun if sun_on and _bd_sun != null else _bd_dawn)
		back.draw_rect(Rect2(0.0, 0.0, float(W), float(H)), Color("1a1526"))  # under everything: no hole between a far layer and the 2x ground
		var lit: Color = Color(1.45, 1.45, 1.6, 1.0) if flash_f > 0 else Color.WHITE
		if sky_mode == 2 and sky_k > 0.2:
			# the first sun (the brief: "the storm breaks, and the first sun reaches them"): a drawn disc rising behind the far ridges, its
			# rings stepped (whole pixels), between lane C's sky and its far layer
			bd.draw(back, cam, t, 0.0, W, H, 1.0, lit, "10_", "", true)
			# spare11: at stage x the sun sat off the frame in the 2x hold; it is far, so its x is the screen's (left of the pair's
			# light, inside both the wide and the 2x), and it rises a little with the view
			var sp: Vector2 = Vector2(420.0, 520.0 - 150.0 * sky_k - cam.y * 0.6 + float(H) * 0.3).round()
			if not _sun_L.is_empty():
				# lane C's painted sun (its layer's place at parallax), rising out from behind the far ridges as the storm breaks
				var par: float = float(_sun_L["par"])
				var lp: Vector2 = Vector2(float(_sun_L["x"]), float(_sun_L["y"])) - cam * par + Vector2(float(W) * 0.5, float(H) * 0.5) * par
				lp.y += 60.0 * (1.0 - sky_k)
				back.draw_texture(_sun_L["tex"] as Texture2D, lp.round())
			else:
				var r: float = 10.0 + 6.0 * sky_k
				back.draw_circle(sp, r + 6.0, Color("e8b66c"))
				back.draw_circle(sp, r + 3.0, Color("f0cf8c"))
				back.draw_circle(sp, r, Color("fff08a"))
			bd.draw(back, cam, t, 0.0, W, H, 1.0, lit, "", "10_", true)
		else:
			bd.draw(back, cam, t, 0.0, W, H, 1.0, lit, "", "", true)
		for g: Variant in _grounds.keys():
			(_grounds[g] as Node2D).visible = g == bd  # lightning lifts the storm sky (C's hazed god shows in its far layer)
		if flash_f > 4 and _bolt.size() > 1:
			for i2: int in _bolt.size() - 1:
				back.draw_line(_bolt[i2], _bolt[i2 + 1], Color("d0c8ff"))
		return
	var cols: Array[Color] = []
	var n: int = DAWN.size()
	var storm_k: float = sky_k if sky_mode == 1 else 0.0
	if result == &"killed" and shot >= 3 + 5:
		storm_k = 1.0
	for i: int in n:  # the storm comes in band by band from the top (never a blend)
		if sky_mode == 2:
			cols.append(SUN[i] if float(n - 1 - i) < sky_k * float(n) else DAWN[i])
		else:
			cols.append(STORM[i] if float(i) < storm_k * float(n) else DAWN[i])
	var lift: float = (sky_k * 60.0) if sky_mode == 2 else 0.0
	var horizon: float = 300.0 - (cam.y - 440.0) * 0.3
	if flash_f > 0:  # lightning: the sky two bands brighter for a few ticks (never a full-screen flash)
		var lit: Array[Color] = []
		for i: int in cols.size():
			lit.append(STORM[mini(i + 3, n - 1)] if result == &"killed" else cols[mini(i + 2, n - 1)])
		cols = lit
	CinemaShot.bands(back, cols, lift, horizon)
	if sky_mode == 2 and sky_k > 0.3:  # the first sun over the lake
		var r: float = 8.0 + 14.0 * sky_k
		var sp: Vector2 = Vector2(560.0, horizon - 10.0 - 30.0 * sky_k)
		back.draw_circle(sp, r + 3.0, Color("f0cf8c"))
		back.draw_circle(sp, r, Color("fff08a"))
	if flash_f > 4 and _bolt.size() > 1:
		for i: int in _bolt.size() - 1:
			back.draw_line(_bolt[i], _bolt[i + 1], Color("d0c8ff"))


func _draw_front() -> void:
	if bw_f >= 0:
		return  # the impact frame: no rain
	# rain: slanted whole-pixel streaks, heavier with the storm
	var n: int = int(rain_k * 170.0)
	var col: Color = RAIN_STORM if (sky_mode == 1 or result == &"killed") else RAIN_DAWN
	for i: int in n:
		var x: int = posmod(i * 137 + t * 3, W + 40) - 20
		var y: int = posmod(i * 59 + t * 11, H + 20) - 10
		var ln: int = 5 + i % 4
		for kk: int in ln:
			front.draw_rect(Rect2(float(x - kk / 3), float(y + kk), 1.0, 1.0), col)
	# Run 19 B (B3, spare12: the sun's long hold was a still picture): once the storm breaks, a few motes of warm light drift up through
	# the first sun (whole pixels, each its own hashed place, speed and sway; 1 px, a few 2 px), thicker as the sun climbs
	if result == &"spared" and sky_mode == 2:
		var motes: int = int(28.0 * clampf(sky_k, 0.0, 1.0))
		for i2: int in motes:
			var hsh: int = (i2 * 7919 + 31337) % 9973
			var spd: float = 0.18 + float(hsh % 7) * 0.05
			var mx: float = float((hsh * 37) % W) + 6.0 * sin(float(t) * 0.02 + float(hsh % 13))
			var my: float = fposmod(float((hsh * 53) % H) - float(t) * spd, float(H - 80)) + 40.0
			var big: bool = hsh % 5 == 0
			front.draw_rect(Rect2(roundf(mx), roundf(my), 2.0 if big else 1.0, 2.0 if big else 1.0), MOTE_HI if big else MOTE)


## The prompts and the card: over the bars, never scaled by a 2x.
func _draw_over() -> void:
	if prompts:
		_draw_prompt(Vector2(150.0, 300.0), "HOLD %s  TO KILL" % CinemaShot.key_name(&"attack_a"), kill_k, Color("e0314a"))
		_draw_prompt(Vector2(490.0, 300.0), "HOLD %s  TO SPARE" % CinemaShot.key_name(&"grapple"), spare_k, Color("f0cf8c"))
	if card_k > 0.0:
		var cc: Array[Color] = CARD_STORM if result == &"killed" else CARD_DAWN
		var title: String = "PROJECT CALAMITY"
		var f: Font = UiStyle.title()
		var size: int = 32  # the blackletter at twice its native 16 (an integer multiple: crisp)
		var w: float = float(UiStyle.width(title, f, size))
		var shown: int = int(ceilf(card_k * float(title.length())))
		# the letters come in from the middle out (the name card's way), never a fade
		var half: int = title.length() / 2
		var vis: String = ""
		for i: int in title.length():
			vis += title[i] if absi(i - half) * 2 < shown + 1 else " "
		var at: Vector2 = Vector2(roundf(320.0 - w * 0.5), 96.0 if result == &"spared" else 150.0)
		UiStyle.text(bars_c, at + Vector2(2, 2), vis, cc[1], false, f, size)
		UiStyle.text(bars_c, at, vis, cc[0], false, f, size)
		var rw: int = int(w * 0.55 * card_k)
		bars_c.draw_rect(Rect2(320.0 - float(rw), (142.0 if result == &"spared" else 196.0), float(rw * 2), 1.0), cc[2])


func _draw_prompt(mid: Vector2, label: String, k: float, fill: Color) -> void:
	UiStyle.text_mid(bars_c, mid, label, Color("f4eee0"))
	var bw: float = 120.0
	bars_c.draw_rect(Rect2(mid.x - bw * 0.5, mid.y + 12.0, bw, 3.0), Color("2e2742"))
	bars_c.draw_rect(Rect2(mid.x - bw * 0.5, mid.y + 12.0, roundf(bw * k), 3.0), fill)
