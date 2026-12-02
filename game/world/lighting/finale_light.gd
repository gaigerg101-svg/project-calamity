class_name FinaleLight
extends Node
## Run 13 lane D: the finale's light and weather (lane A owns the room, rooms/finale/finale.gd; this only reads it and lays light on top):
##   ALL       a LightRig on the room (his key, rim, 1 px pale outline, the true glow pass) that uses the room's own `dim` CanvasModulate, never a second one.
##   CHAMBER   the single high window throws a real light down the lane-A shaft (it follows the shaft's lean), and the polished floor mirrors her and him
##             (WetFloor across the chamber).
##   LEDGE     the sky goes from sunset to storm as her ledge health falls (SkyGrade on lane A's FallSky); lightning from half health down.
##   FALL      a night storm under the clouds: a dark sky so his outline and key carry him.
## Attach once from the room: FinaleLight.attach(self). F2 LIGHT > FINALE LIGHT (OFF: lane A's look as it is).

const ROW: StringName = &"r13d_finale_light"
const SKY_SHADER: String = "res://game/shaders/sky_grade.gdshader"
const SHAFT_DROP: int = ChamberDressing.AREA.y - 42  ## Run 16 C s3: 438: from the window (y 42) to the FLOOR. It stopped 32 px over the floor, so the light's pool hung on the wall as a blob and the last 32 px of the shaft were bare dither dots under a hard cut (critic, Build 1)
const LEAN_STEP: int = 8
const MOOD_EASE: float = 0.08  ## Run 15: a mood change eases (about 30 ticks), never a cut
const FLASH_STEPS: Array[float] = [0.0, 0.06, 0.14, 0.08, 0.14, 0.05]  ## Run 15: was up to 0.9 (a full-screen pale flash)
## Moods: top, horizon, cloud, rain, streak, line (sRGB palette colours).
const MOODS: Dictionary = {
	&"sunset": ["2e2273", "ffc890", "5b3d6e", "766c98", "ffc890", "f8f2e0"],  # Run 16 C s4: the cloud was 9a1d3c, the danger crimson's own ramp (critic B2); it is the violet yard_05 now, with the colour script on or off  # a bright horizon: he stands dark against it, outlined
	&"storm": ["1a1526", "8f8ab0", "23202b", "766c98", "b5b4d0", "f8f2e0"],  # light under the clouds at the horizon, black above
	&"fall": ["0b0912", "2e2742", "1a1526", "4a4166", "766c98", "b5b4d0"],
	&"opening": ["1a1526", "766c98", "4a4166", "8f8ab0", "b5b4d0", "f8f2e0"],  ## critic b3 ("the opening fall's flat purple"): a dawn falling into the world, rain kept visible
}

var room: Node2D = null
var rig: LightRig = null
var sky_mat: ShaderMaterial = null
var shaft: PointLight2D = null
var _mood_cur: Dictionary[StringName, Color] = {}
var _was_in_box: bool = false
var mood_k: float = 1.0  ## 1 = sunset, 0 = storm (the ledge; tests read it)
var stage_seen: StringName = &""
var _flash_f: int = 0
var _t: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _wet: WetFloor = null
var key_scale: float = 1.0  ## Run 13 A: a room may turn his key light down (the opening: 0.35)

## Run 16 C s3 (critic B2: "with plates off the Hall does not change between stages"): the Hall's wall is near black, so a tint cannot show on it;
## LIGHT can, drawn the way the window's shaft is: an ordered dither. Five fans of lamp light along the back wall (the colour script's "lamps":
## the world's ichor_1, never the parry's gold) and one wine-red wedge through the window for after it breaks. (Pass 1 used round light
## pools: on stone this dark they were faint dark-red discs, the very thing the critic keeps finding.)
## Session 4 (the lead: "dim orange triangles with no source"): each is a small wall LAMP now (an iron bracket and a flame of a few px) with a
## short pool of light under it; the wine wedge is half as wide.
##   s0  five lamps, warm            s1  they go out one every 20 ticks until two are left, and those turn to the cold key
##   s2  one left; the wine light    s3  the last lamp stays (it is what shows through the breach from the Lip)
const LAMP_X: Array[int] = [120, 496, 688, 880, 1024]  ## px along the Hall (the window's shaft is at 304; the breach's hole starts at 1038)
const LAMP_Y: int = 330  ## the flame, px down the Hall's 480: 150 px over the floor, over the fighters' heads
const LAMP_DROP: int = 64  ## the pool under a lamp
const BAYER16: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const LAMP_OUT_F: int = 20
const LAMPS_LIT: Array[int] = [5, 2, 1, 1]  ## by the Hall's stage
const LAMP_ORDER: Array[int] = [4, 1, 2, 0, 3]  ## the order they are kept: the first (the one by the breach) is the last one lit
const WINE_E: Array[float] = [0.0, 0.0, 0.6, 1.0]  ## the wine wedge's strength by the Hall's stage
var lamps: Array[Lamp] = []
var lamps_lit: int = 5  ## tests
var wine: DitherCone = null
var wine_k: float = 0.0  ## 0..1, eased (tests)
## Run 16 C s4 (critic B3: "with plates off the Hall's stages change only the shafts on a black wall until s3"): the back wall itself takes the
## stage's light. A grade cannot show on stone this dark (it only multiplies downward), so the wall's own picture is lit: cold at s1 (the lamps
## dying), wine from s2 (the broken window). Values over 1 lift a channel; the stone stays far under the fighters' values.
## Pass 2 (own still, sheet_hall_stages.png of the first take): at 1.9 and 2.6 the wall was a royal blue room and then a crimson one, brighter
## than anything behind a fighter may be and in the danger colour's family. These are a quarter of that: a cast on dark stone, not a colour.
const WALL_TINT: Array[Color] = [Color(1.0, 1.0, 1.0), Color(0.88, 1.0, 1.28), Color(1.32, 0.92, 1.06), Color(1.32, 0.92, 1.06)]
var wall_tint: Color = Color.WHITE  ## eased (tests)
var _lamp_f: int = 0
var _lamp_col: Color = Color.WHITE


static func register_f2() -> void:
	pass  # Run 22: its F2 rows retired (RETIRE_LIST R22-L*)


static func attach(r: Node2D) -> FinaleLight:
	register_f2()
	var f: FinaleLight = r.get_node_or_null(^"FinaleLight") as FinaleLight
	if f == null:
		f = FinaleLight.new()
		f.name = "FinaleLight"
		f.room = r
		r.add_child(f)
	return f


func _ready() -> void:
	_rng.seed = 13
	var dim: Variant = room.get(&"dim")
	rig = LightRig.new()
	rig.name = "Lighting"
	rig.room_modulate = dim as CanvasModulate
	rig.ambient = Color.WHITE  # a room without its own `dim` (the opening): the rig's CanvasModulate stays white
	rig.no_back_wall = true  # the sky is lane A's canvas layer behind the world: the labs' flat wall would cover it (critic b3: the opening went flat)
	rig.hero_fill = 1.0
	rig.lift = 0.24  # Run 19 C: without the outline his values a step up so he still reads on the dark stone (art checks: Hall contrast 0.26 at 0.15)
	# Run 19 C (the B1 critic: "a pale 1 px lavender rim around his entire silhouette reads like a body aura"; GG: no body aura): no all-round
	# outline; his rim stays on the side that faces the light. F2 LIGHT > NO HERO OUTLINE (OFF: Run 13's 0.55 outline)
	rig.hero_outline = 0.0
	rig.hero_outline_color = Color("b5b4d0")
	rig.rim_color = Color("f8f2e0")
	room.add_child(rig)
	# Run 19 C: a 1 px rim on his lit side only, at 0.4 (rim test: proofs/r19/c/rim; the B2 critic still read the full rim down his whole
	# back as a body aura); his lifted values (lift 0.24) keep him readable on the dark stone. Kept every tick (_physics_process): the rig
	# builds his material after this
	rig.hero_rim_strength = 0.4
	var sky: Variant = room.get(&"sky")
	if sky is CanvasItem:
		sky_mat = ShaderMaterial.new()
		sky_mat.shader = load(SKY_SHADER) as Shader
		(sky as CanvasItem).material = sky_mat
	_chamber()
	if room is FinaleRoom:  # the opening attaches FinaleLight too: the Hall's shafts, pools and candles must not draw over the sky fall
		WorldTouches.attach(room)  # Run 18 C: the small lights and weather (F2 WORLD)
		FighterRim.attach(room as FinaleRoom)  # Run 19 C: Desire's rim of the space's main light (F2 WORLD > DESIRE RIM LIGHT)


func _chamber() -> void:
	var d: Variant = room.get(&"dressing")
	if not (d is Node2D):
		return
	var dn: Node2D = d as Node2D
	shaft = PointLight2D.new()
	shaft.name = "WindowLight"
	shaft.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shaft.color = Color("f8f2e0")
	shaft.energy = 0.55
	shaft.height = 60.0
	shaft.blend_mode = Light2D.BLEND_MODE_ADD
	dn.add_child(shaft)
	for lean: int in range(-64, 65, LEAN_STEP):  # every picture once, now, so a lean step never hitches
		SkyShaft.shaft_texture(SHAFT_DROP, 10, 34, lean)
	_lamp_col = ColourScript.named("ichor_1")
	for x: int in LAMP_X:
		var l: Lamp = Lamp.new()
		l.name = "Lamp%d" % x
		l.drop = LAMP_DROP
		l.position = Vector2(float(x), float(LAMP_Y))
		l.col = _lamp_col
		dn.add_child(l)
		lamps.append(l)
	wine = DitherCone.new()  # a wide wedge from the broken window, over the shaft
	wine.name = "WineLight"
	wine.drop = ChamberDressing.AREA.y - ChamberDressing.SHAFT_TOP
	wine.top_half = 14  # session 4: half as wide (it covered a third of the screen)
	wine.bottom_half = 76
	wine.dens = [6, 4, 2]  # the palette's wine is dark: at the lamps' 3 / 2 / 1 of 16 it could not be seen on this wall (own still); still under 4 pixels in 10
	wine.position = Vector2(float(ChamberDressing.WINDOW_X), float(ChamberDressing.SHAFT_TOP))
	wine.visible = false
	dn.add_child(wine)
	var floor_y: float = float(room.get(&"FLOOR_Y")) if room.get(&"FLOOR_Y") != null else 304.0
	_wet = WetFloor.mark(room, floor_y, [Vector2(dn.global_position.x + 8.0, dn.global_position.x + float(ChamberDressing.AREA.x - 8))])  # Run 15 A: the whole wide hall (was 360 px)
	_wet.x_range = Vector2(dn.global_position.x, float(FinaleRoom.LIP_END))  # Run 16 C: the Hall's floor and the Lip (the same floor carried outside), nothing east of it
	_wet.x_range.y = FinaleRoom.BREACH.end.x  # Run 19 C (the B3 joins pass: under the breach, the mirror over the Lip read as a flat lavender block): the polish stops at the wall
	_wet.polish = true  # Run 19 C: gloss rows, no dotted noise
	_wet.depth_px = 30.0  # a polished floor: her reflection reaches further down than a puddle's
	_wet.lit_cap = 0.12  # critic b3: her baked-gold shield made a gold pool on the floor


func _physics_process(_delta: float) -> void:
	_t += 1
	if rig != null and rig.hero_mat != null and rig.hero_rim_strength < 0.999:
		rig.hero_mat.set_shader_parameter(&"rim_strength", rig.hero_rim_strength)  # Run 19 C: the rig builds his material late; keep the dim rim
		rig.hero_mat.set_shader_parameter(&"rim_px", 1)
	var st: StringName = StringName(str(room.get(&"stage")))
	stage_seen = st
	var in_chamber: bool = st == &"chamber" or st == &"t1" or st == &""
	if shaft != null:
		var lean: int = int(room.get(&"dressing").get(&"_lean")) if room.get(&"dressing") != null else 0
		var lq: int = clampi(roundi(float(lean) / float(LEAN_STEP)) * LEAN_STEP, -64, 64)
		shaft.texture = SkyShaft.shaft_texture(SHAFT_DROP, 10, 34, lq)
		# Run 16 C: the hall is 480 tall now (was 272) and the light covers the whole shaft: from the window (y 42) to the floor, its pool on the marble
		# + 11: the picture has 22 px of pool under the column, so its middle is 11 px under the column's middle (the column used to end 11 px short)
		shaft.position = Vector2(float(ChamberDressing.WINDOW_X) + float(lq) * 0.5, 42.0 + float(SHAFT_DROP) * 0.5 + 11.0).round()
		shaft.enabled = in_chamber
	_colour_script_tick(st)
	if _wet != null:
		# Run 16 C: one world: the Hall's floor and the Lip keep their mirror while they can be in shot (it used to switch off the moment the wall
		# broke, and the floor's bright edge line came on); only the fall is too far below to see it
		_wet.visible = not (st == &"fall" or st == &"freeze" or st == &"choose" or st == &"ending" or st == &"over")
		var bv: Variant = room.get(&"breach_view")
		if bv is BreachView and (bv as BreachView).outside:
			_wet.visible = false  # Run 19 C (the B3 joins pass): from the Lip the tower's face covers the Hall; its mirror (a CanvasLayer) drew over it
	var falling: bool = st == &"fall" or st == &"freeze" or st == &"choose" or room.get(&"desire") == null  # the opening is a fall all through
	rig.hero_key_energy = (0.35 if falling else 0.0) * key_scale
	if sky_mat == null:
		return
	var mood: Array = MOODS[&"fall"] if room.get(&"desire") != null else MOODS[&"opening"]
	var other: Array = mood
	mood_k = 1.0
	var in_box: bool = st == &"t2" and room.get(&"hero") != null and FinaleRoom.FALL_BOX.has_point((room.get(&"hero") as Node2D).global_position)
	if (st == &"ledge" or st == &"walk" or st == &"offer" or st == &"t2") and not in_box:
		mood_k = _ledge_share()
		mood = MOODS[&"storm"]
		other = MOODS[&"sunset"]
	var keys: Array[StringName] = [&"top", &"horizon", &"cloud", &"rain", &"streak", &"line"]
	# Run 16 C: with the colour script on, the flat sky's top, horizon and cloud are the stage's own (data/colour_script.json), already blended
	# by the script; what stands behind the fighters is capped at lavender. Rain, streaks and lines keep the mood's.
	var scripted: Array[Color] = _scripted_sky()
	# Run 15 (critic B1: "the hard cut to sunset" in T2, the sunset-to-night cut after T4's cloud): the sky eases to its new mood over about half a
	# second instead of switching on a stage change. Inside the fall box (under T4's cloud) the mood is the fall's at once.
	var snap: bool = _mood_cur.is_empty() or (in_box != _was_in_box and scripted.is_empty())  # Run 16 C s4: with the script on nothing snaps at the fall box: the tilt has already blended the sky
	_was_in_box = in_box
	for i: int in keys.size():
		var want: Color = Color(String(mood[i])).lerp(Color(String(other[i])), mood_k)
		if i < scripted.size():
			want = scripted[i]
		var c: Color = want if snap else (_mood_cur.get(keys[i], want) as Color).lerp(want, MOOD_EASE)
		_mood_cur[keys[i]] = c
		sky_mat.set_shader_parameter(keys[i], Vector3(c.r, c.g, c.b))
	# lightning: the storm half of the ledge and the fall; never more than one every 2 s
	var storm: float = 1.0 - mood_k if mood != other else 0.8
	if _flash_f > 0:
		_flash_f -= 1
	elif storm > 0.5 and _t % 30 == 0 and _rng.randf() < storm * 0.12 * storm_boost and not falling and mood != other:  # Run 15: the Ledge only (its sky never fills the screen); never the fall, the ending or the opening
		_flash_f = 5
		_strike()
	# Run 15 (critic B1, hard fail: "t120 is a full-screen pale grey flash"): the fall's sky fills the screen, so no lightning there at all; on the Ledge
	# the sky only lifts a little (it never whitens). GG: no full-screen flashes.
	sky_mat.set_shader_parameter(&"flash", FLASH_STEPS[clampi(_flash_f, 0, 5)])


const SHAFT_IVORY: Color = Color("f8f2e0")
var cue_f: int = 0  ## ticks left of the colour script's cue on the Hall's window shaft (tests)
var _cue_color: Color = Color.WHITE
var _cs: ColourScript = null


## Run 16 C: the colour script in the PLAIN game (no plates, no paintings): light and colour are not backgrounds. Each tick the stage's colours,
## as the script has blended them, go to what the plain rooms already have: the Hall's window shaft and its dust take the key light's colour;
## the hero's rim and outline take the key's (never darker than steel at 60%); his key light takes it too; the flat sky bands take the sky's
## top, horizon and fog (_scripted_sky). The grade of the whole picture is the script's own job (PostGrade's tint). The one cue per change
## lights the window's shaft in the Hall and the sky layer alone outside: never the whole screen.
func _colour_script_tick(_st: StringName) -> void:
	if _cs == null:
		_cs = room.get(&"colour") as ColourScript
		if _cs != null:
			_cs.cue_fired.connect(_on_cue)
	# Run 16 C (critic B1: "a faint dark-red round disc about 180 px across centred on Desire"; GG: nothing round on Desire, ever). Measured with
	# tools/r16/c_disc.py: the disc is Desire's halo light, a round BandedLight pool of 60 px radius that rides on its halo (game/bosses/desire.gd).
	# In the finale it is switched off: its tells are read from its body, and its halo arc is its own drawn pixels.
	var dz: Variant = room.get(&"desire")
	if dz is Desire and (dz as Desire).halo_light != null:
		(dz as Desire).halo_light.enabled = false
	var d: Variant = room.get(&"dressing")
	var use: bool = _cs != null and ColourScript.on()
	var key: Color = SHAFT_IVORY
	if use:
		key = _cs.now(&"chamber")[1]
	if cue_f > 0:
		cue_f -= 1
		key = _cue_color
	if shaft != null:
		shaft.color = key
	if d is ChamberDressing:
		(d as ChamberDressing).shaft_col = key
		(d as ChamberDressing).shaft_lo = key.darkened(0.25)
		(d as ChamberDressing).mote_col = _cs.now(&"chamber")[4].lightened(0.35) if use else key
	_hall_lamps_tick(use, key)
	if use and rig != null:
		var here: Color = _cs.now(_cs.phase)[1]
		var rim: Color = ColourScript.rim_for(here)
		rig.hero_outline_color = rim
		rig.hero_key_color = here
		if _flash_f > 3:  # 2 ticks
			rim = ColourScript.named("white")  # storm light: while the sky is lit by a stroke his rim takes it (light on him, never on the whole screen)
			rig.hero_outline_color = rim
		if rig.hero_mat != null:
			rig.hero_mat.set_shader_parameter(&"rim_color", rim)


## Run 16 C s4: the storm's own lightning (the Ledge's random stroke) lights ONE layer of the Cloister's stack, its far sky, for STRIKE_F ticks
## (the plates or a painting; the plain sky bands lift through the sky shader's lash), and while it does the dead god stands on the horizon
## even at the first stage, where the storm still hides it: the lightning is what shows it. Never the whole screen, never in the fall.
## Run 17 C (session 5, the lead: the Cloister's storm worsens with its health): lightning comes this many times as often (the room sets it
## by the Cloister's stage: 1, 1.8, 2.6, 1)
var storm_boost: float = 1.0
const STRIKE_F: int = 5  # as long as the sky's own flash (FLASH_STEPS)
var strikes: int = 0  ## tests


func _strike() -> void:
	strikes += 1
	var st: Variant = room.get(&"arena_ledge")
	if st is ArenaStack and is_instance_valid(st):
		(st as ArenaStack).strike(STRIKE_F)


## The Hall's lamps and the wine light for the Hall's stage (see LAMP_X). With the colour script off: five warm lamps, no wine light.
func _hall_lamps_tick(use: bool, key: Color) -> void:
	if lamps.is_empty():
		return
	var stage_n: int = 0
	if use and _cs.tracks.has(&"chamber"):
		stage_n = clampi((_cs.tracks[&"chamber"] as ColourScript.Track).stage, 0, 3)
	var want: int = LAMPS_LIT[stage_n]
	if lamps_lit < want:
		lamps_lit = want  # a restart, or the script switched off: at once
		_lamp_f = 0
	elif lamps_lit > want:
		_lamp_f += 1
		if _lamp_f >= LAMP_OUT_F:  # one lamp every 20 ticks: you see them go
			_lamp_f = 0
			lamps_lit -= 1
	var in_hall: bool = shaft != null and shaft.enabled
	var warm: Color = ColourScript.named("ichor_1")
	_lamp_col = _lamp_col.lerp(warm if stage_n == 0 else key, 0.03)  # "the lamps dying to cold": the ones left take the cold key
	var dr: Variant = room.get(&"dressing")
	var art: bool = dr is ChamberDressing and (dr as ChamberDressing).art  # Run 17 C (the lead, bake-off note 3): the painted Hall has its own chandeliers; the dotted lamp cones go
	for i: int in lamps.size():
		lamps[i].col = _lamp_col
		lamps[i].lit = LAMP_ORDER.find(i) < lamps_lit  # a dead lamp keeps its bracket
		lamps[i].visible = not art
	wall_tint = wall_tint.lerp(WALL_TINT[stage_n], 0.04)
	var bw: Variant = room.get(&"back_wall")
	if bw is Sprite2D:
		# Run 17 C (session 5, walk_pre8: the breach's edge showed as wine-red bricks): with the painted Hall the plain back wall is only
		# seen round the breach: it stays dark stone, never tinted
		(bw as Sprite2D).modulate = Color(0.62, 0.6, 0.7) if art else wall_tint
	var bv: Variant = room.get(&"breach_view")
	if bv is BreachView:  # the last lamp, seen through the breach from the Lip
		(bv as BreachView).lamp_on = lamps_lit > 0
		(bv as BreachView).lamp_col = _lamp_col
	var we: float = WINE_E[stage_n]
	wine_k = we if absf(wine_k - we) < 0.01 else lerpf(wine_k, we, 0.04)
	wine.modulate = ColourScript.named("desire_wine")  # the palette's own wine, whole pixels: it comes on, it never fades in
	wine.visible = in_hall and wine_k > 0.05 and not art  # Run 17 C: the painted s2 hall carries its own storm light; the dotted wine column read as a red bar


## A wall lamp: an iron bracket with a cup, and in it a flame of a few px (col: the world's ichor_1 at its own low value, or the cold key it
## dies to). t is the flame's middle. Whole pixels, flat colours.
static func draw_lamp(ci: CanvasItem, at: Vector2, col: Color, lit: bool) -> void:
	var iron: Color = ChamberDressing.StoneShell.EDGE
	ci.draw_rect(Rect2(at.x - 3.0, at.y + 3.0, 7.0, 1.0), iron)  # the cup's rim
	ci.draw_rect(Rect2(at.x - 2.0, at.y + 4.0, 5.0, 1.0), iron)
	ci.draw_rect(Rect2(at.x, at.y + 5.0, 1.0, 6.0), iron)  # the arm
	ci.draw_rect(Rect2(at.x - 2.0, at.y + 10.0, 5.0, 1.0), iron)  # its foot on the wall
	if lit:
		ci.draw_rect(Rect2(at.x - 1.0, at.y, 3.0, 3.0), col)
		ci.draw_rect(Rect2(at.x, at.y - 2.0, 1.0, 2.0), col)


## One lamp on the Hall's wall: the bracket always, the flame and a short pool of its light (an ordered dither on the wall's own pixels,
## three densities, thinner in its last quarter) while it is lit.
class Lamp:
	extends Node2D
	var drop: int = 64
	var top_half: int = 6
	var bottom_half: int = 26
	var dens: Array[int] = [3, 2, 1]  ## pixels of 16 by zone
	var lit: bool = true:
		set(v):
			if v != lit:
				lit = v
				queue_redraw()
	var col: Color = Color.WHITE:
		set(v):
			if absf(v.r - col.r) + absf(v.g - col.g) + absf(v.b - col.b) > 0.004:
				col = v
				queue_redraw()

	func _draw() -> void:
		if lit:
			pool(true)
		FinaleLight.draw_lamp(self, Vector2.ZERO, col, lit)

	## The pool's lit pixels (and, from _draw, draws them): it starts under the bracket's foot.
	func pool(paint: bool) -> int:
		var n: int = 0
		for y: int in range(12, 12 + drop):
			var k: float = float(y - 12) / float(drop)
			var half: int = int(lerpf(float(top_half), float(bottom_half), k))
			var thin: int = 1 if k > 0.75 else 0
			var row: int = (y & 3) * 4
			for x: int in range(-half, half):
				var off: int = absi(x)
				var zone: int = 0 if off < half * 4 / 10 else (1 if off < half * 7 / 10 else 2)
				if FinaleLight.BAYER16[row + (x & 3)] < dens[zone] - thin:
					n += 1
					if paint:
						draw_rect(Rect2(x, y, 1, 1), col)
		return n


## A fan of light on a wall as an ordered dither: white pixels, drawn once; the owner colours it with modulate and shows or hides it.
## Three densities (core, middle, rim), thinner in its last quarter. The pattern is on the node's own whole pixels, so it lies on the wall.
class DitherCone:
	extends Node2D
	var drop: int = 200
	var top_half: int = 5
	var bottom_half: int = 46
	var dens: Array[int] = [3, 2, 1]  ## pixels of 16 by zone
	func _draw() -> void:
		pixels(true)

	## Its lit pixels (and, from _draw, draws them).
	func pixels(paint: bool) -> int:
		var lit_px: int = 0
		for y: int in drop:
			var k: float = float(y) / float(drop)
			var half: int = int(lerpf(float(top_half), float(bottom_half), k))
			var thin: int = 1 if k > 0.75 else 0
			var row: int = (y & 3) * 4
			for x: int in range(-half, half):
				var off: int = absi(x)
				var zone: int = 0 if off < half * 4 / 10 else (1 if off < half * 7 / 10 else 2)
				if FinaleLight.BAYER16[row + (x & 3)] < dens[zone] - thin:
					lit_px += 1
					if paint:
						draw_rect(Rect2(x, y, 1, 1), Color.WHITE)
		return lit_px


func _on_cue(phase_id: StringName, stage_n: int, layer: StringName) -> void:
	var cue: Dictionary = ColourScript.row(phase_id, stage_n).get("cue", {}) as Dictionary
	if phase_id == &"chamber":
		cue_f = maxi(int(cue.get("f", 2)), 2)
		_cue_color = ColourScript.named(String(cue.get("colour", "white")))
	else:
		_flash_f = 5  # the sky layer alone lifts for 5 ticks (FLASH_STEPS: it never whitens)
		if phase_id == &"ledge" and layer == &"far":
			_strike()  # the Cloister's own cue is a stroke of lightning: at its 66% it is what shows the dead god


## The sky's top, horizon and cloud from the colour script for the phase the fight is in (empty: the script is off, or the room has none).
func _scripted_sky() -> Array[Color]:
	var none: Array[Color] = []
	if _cs == null or not ColourScript.on() or _cs.phase == &"":
		return none
	var c: Array[Color] = _cs.now(_cs.phase if _cs.phase != &"chamber" else &"ledge")  # from inside the Hall the sky is only seen through the breach: the Cloister's
	if _cs.pan_k > 0.0 and _cs.phase == &"ledge":  # C3's tilt: the Cloister's sky goes to the Fall's over the pan, one picture all the way down
		var f: Array[Color] = _cs.now(&"fall")
		var mix: Array[Color] = []
		for i: int in c.size():
			mix.append(c[i].lerp(f[i], _cs.pan_k))
		c = mix
	return [c[2], ColourScript.capped(c[3]), ColourScript.capped(c[4].darkened(0.15))]


## Her ledge health share, 1 .. 0 (sunset at full health, storm at none).
func _ledge_share() -> float:
	var d: Variant = room.get(&"desire")
	if not (d is Node):
		return 1.0
	var h: Variant = (d as Node).get(&"health")
	if h is Node and (h as Node).get(&"max_hp") != null and float((h as Node).get(&"max_hp")) > 0.0:
		return clampf(float((h as Node).get(&"hp")) / float((h as Node).get(&"max_hp")), 0.0, 1.0)
	return 1.0
