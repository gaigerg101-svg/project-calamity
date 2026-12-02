class_name RotSerpent
extends Sapheart
## Run 36 lane B: THE ROT SERPENT (working name; GG names it), the Forest's new end boss (F2 BOSSES > FOREST BOSS > R36 FOREST BOSS; OFF = the Sapheart exactly).
## A worm of rotten wood: ONE head drawing (closed / open / hurt, baked at 13 angles each way, assets/bosses/r36_serpent/heads.png) and `segments` bark beads in
## three sizes that FOLLOW THE HEAD'S PATH (rule D1: the head records its trail, bead i sits exactly seg_d[i] px of path behind it; nothing here is a clip). It lives
## UNDER the floor (nothing below the floor line is drawn: the floor is its clip) and shows itself only when a move needs it. Moves (data/bosses/rot_serpent.json, every
## tell >= 24 ticks, a big one >= 36, a gap after each of >= 30: rules C6 / D2):
##   erupt   dives, runs under the floor to where he stands (a dust mound shows where), STOPS and cracks the floor at one x (the mark, 44 ticks), bursts out of it as
##           a column (hurts while it rises), then stands reared with its mouth open and its wounds lit: the punish window (D7)
##   lunge   surfaces at the far side, rears back and draws a crimson line along where it will bite (locked 16 ticks before), bites along the line, slumps (window)
##   burst   rears, its wounds swell for 46 ticks, then each lit wound spits one slow sap glob (a WarnedShot: spawn flash, an impact glow on the floor, a light)
##   spears  the floor cracks in a row of 7 (the first under him), root spears rise from the centre out (ForestHazards.Spike)
##   arch    two holes crack, it leaps out of one and over him into the other (stand under the middle)
## Weak points (D3): the head and an OPEN wound (a bead whose crack glows); every other bead takes `seg_damage_mult` with a spark. One shared health pool.
## Phase 2 at 50 %: the wounds ignite (a still moment), the gaps shrink to 0.6, the erupt adds a small burst; the tells never shorten (D5).
## The end is the Sapheart's: the last blow leaves it lying beaten (plea), ATTACK kills it (its wounds go dark bead by bead), HOLD INTERACT spares it (it sinks).

const R36_ROW: StringName = &"r36_forest_boss"
const DATA36: String = "res://data/bosses/rot_serpent.json"
const ART36: String = "res://assets/bosses/r36_serpent/"
const CELL: int = 192
const N_ANG: int = 13
const HEAD_AHEAD: float = 42.0  ## the head's mass lies this far ahead of its pivot (the neck)
const COLD: Color = Color("3b666a")

static var _d36: Dictionary = {}
static var _t36: Dictionary[String, Texture2D] = {}

# --- the body: the head's path, and the parts that follow it
var head: Vector2 = Vector2.ZERO  ## the neck's pivot (the head's drawing is centred on it)
var hdir: Vector2 = Vector2.RIGHT
var trail: PackedVector2Array = PackedVector2Array()  ## the head's path, oldest first
var trail_s: PackedFloat32Array = PackedFloat32Array()  ## the path length up to each sample
var n_seg: int = 12
var seg_pos: Array[Vector2] = []
var seg_r: Array[float] = []
var seg_d: Array[float] = []  ## path distance behind the head
var has_wound: Array[bool] = []
var dead: Array[bool] = []  ## the kill: a bead whose wound has gone out
var parts: Array[Hurtbox] = []  ## 0 = the head, 1 + i = bead i
var glows: Array[Node2D] = []
var mouth_open: bool = false
var hurt_f: int = 0
var flash_f: int = 0
var exposed: bool = false  ## the head hangs in a window: its wounds are lit, a head blow x head_exposed_mult
var wounds_lit: bool = false
var swell: float = 0.0  ## 0 .. 1: the wounds swelling before a burst
var sub: int = 0
var sub_f: int = 0
var mark_x: float = 0.0
var mark_x2: float = 0.0
var line_dir: Vector2 = Vector2.RIGHT
var line_locked: bool = false
var a0: Vector2 = Vector2.ZERO  ## a move's scratch: where it began
var contact_n: int = 0  ## how many beads hurt on touch (the head counts as one): 0 = nothing
var contact_marked: Array[Hurtbox] = []
var shots_made: int = 0
var spikes_made: int = 0
var table_log: Array[Dictionary] = []  ## tests: {id, start, tell_f, punish_f, damage, big} per move started
var phase2_started: bool = false
var _laid: bool = false  ## the plea: the body has been laid out flat along the floor behind the head
var embers: Array[Dictionary] = []  ## sparks off the lit wounds (phase 2, a swell, the ignition, a death): {p, v, life}
var amb_phase: float = 0.75  ## the ambient path: the head swims a sine through the floor (hump above it, trough under it)
var amb_dir: float = 1.0
var arc_s: float = 1.0  ## which way the current breach leans (+1 right)
var ignite_f: int = -1
var _seg_gate: int = -9999
var _any_gate: int = -9999  ## one blow counts once: a swing across the head, a wound and two beads lands ONE of them (the head first: it is the first hurtbox)
var _spare_t: float = 0.0
var _kill_i: int = -1
var _kill_fx: float = -1.0  ## Run 45 B: which way the head faces through its death (-1 = left)
var _plea_x36: float = -1.0
var _high_f: int = 0  ## Run 45 B anti-camping: ticks the hero has been high above the floor / far from the head / out of the old moves' reach
var _far_f: int = 0
var _out_f: int = 0
var _camp_next: StringName = &""
var ramp: bool = false  ## out of reach for long: it swims faster and rests less
var camp_log: Array[String] = []  ## tests
var _tube: SerpentTube = null  ## Run 45 B (F2 R45 SERPENT NEW BODY): the body as one continuous tube; null = Run 44's beads


# ------------------------------------------------------------------ data and rows
static func cfg() -> Dictionary:
	if _d36.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA36))
		_d36 = parsed if parsed is Dictionary else {}
	return _d36


static func mv(id: StringName) -> Dictionary:
	var base: Variant = (cfg().get("moves", {}) as Dictionary).get(String(id))
	if base is Dictionary:
		return base as Dictionary
	if tube_on():  # Run 45 B: the two moves the redesign adds (data/bosses/rot_serpent_r45.json)
		return (cfg45().get("moves", {}) as Dictionary).get(String(id), {}) as Dictionary
	return {}


const DATA45: String = "res://data/bosses/rot_serpent_r45.json"
static var _d45: Dictionary = {}


static func cfg45() -> Dictionary:
	if _d45.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA45))
		_d45 = parsed if parsed is Dictionary else {}
	return _d45


static func on() -> bool:
	return F2Tunables.get_b(R36_ROW, true)  # ON (lead, 19:50: head #2 beats the Sapheart still at 1x)


static func title() -> String:
	return String(cfg().get("name", "THE ROT SERPENT"))


const TUBE_ROW: StringName = &"r45b_serpent_new"


static func tube_on() -> bool:
	return F2Tunables.get_b(TUBE_ROW, true)


static func register_r36() -> void:
	F2Tunables.section_of_tab[TAB] = "BOSSES"
	F2Tunables.add_toggle(TAB, TUBE_ROW, "R45 SERPENT NEW BODY", "ON (Run 45 B, GG 22 Nov: gaps in the body, too much contrast): the Rot Serpent's body is one continuous scaled tube that follows its head on a smoothed path (no beads: no gap or overlap at any bend), in the head's own low-contrast grey-violet with moss and hot wound seams, tapering to a tail; its face is the same. OFF: Run 44's beads", true)
	F2Tunables.add_toggle(TAB, R36_ROW, "R36 FOREST BOSS", "ON (Run 36 B, GG 19 Nov, 'no more heart'): the Forest's end boss is the rot-root serpent: a worm of rotten wood that follows its head's path, erupts from the floor, lunges along a line it draws first, spits sap you weave through, raises root spears in a row it cracks first and leaps over the arena; its head and open wounds are the weak points. OFF: the Sapheart exactly", true)


static func art_tex(file: String) -> Texture2D:
	if _t36.has(file):
		return _t36[file]
	var t: Texture2D = null
	var path: String = ART36 + file
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	if t == null and FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null:
			t = ImageTexture.create_from_image(img)
	if t != null:
		_t36[file] = t
	return t


static func max_hp36() -> int:
	# R63B begin: B1 harder: its health (data/bosses/r63_bosses.json serpent.hp) with BOSSES > R63 FOREST + SNOW BOSS ON
	if R63BBoss.serpent_on():
		# R64B begin: P5 the body's contact costs 1 (BOSSES > R64 CONTACT): its health x hp_mult (data/bosses/r64_contact.json rot_serpent) to keep the band
		if R64Contact.on():
			return roundi(float(R63BBoss.part("serpent").get("hp", cfg().get("hp", 330))) * float(R64Contact.cfg(&"rot_serpent").get("hp_mult", 1.0)))
		# R64B end
		return int(R63BBoss.part("serpent").get("hp", cfg().get("hp", 330)))
	# R63B end
	return int(cfg().get("hp", 330))


func under_y() -> float:
	return floor_y + float(cfg().get("under_px", 40))


# ------------------------------------------------------------------ setup
func _ready() -> void:
	register_f2()
	register_r36()
	add_to_group(&"bosses")
	add_to_group(&"sapheart")
	z_index = -1
	# R58B begin: the head atlas loads with the boss
	_r58b_warm()
	# R58B end
	collision_layer = 0
	collision_mask = 0
	rng.seed = 36
	health.name = "Health"
	health.max_hp = max_hp36()
	health.floor_hp = int(cfg().get("plea_hp", 1))
	add_child(health)
	visual.name = "Visual"
	add_child(visual)
	n_seg = int(cfg().get("segments", 12))
	var every: int = int(cfg().get("wound_every", 3))
	var d: float = 10.0
	for i: int in n_seg:
		var size: int = 48 if i < 5 else (36 if i < 10 else 32)
		seg_r.append(float(size) * 0.5)
		if i > 0:
			d += 0.6 * (seg_r[i - 1] + seg_r[i])
		seg_d.append(d)
		seg_pos.append(Vector2.ZERO)
		has_wound.append(i % every == 1)
		dead.append(false)
	for k: int in n_seg + 1:
		var hb: Hurtbox = Hurtbox.new()
		hb.name = "Part%d" % k
		hb.team = &"enemy"
		hb.actor = self
		hb.on_hit = _part_hit.bind(k)
		hb.enabled = false
		add_child(hb)
		parts.append(hb)
		var g: Node2D = Node2D.new()
		g.set_script(ForestHazards.GLOW_SCRIPT)
		g.set(&"light_energy", 0.0)
		g.set(&"light_radius_px", 44)
		add_child(g)
		glows.append(g)
	# Sapheart's own nodes (built in its field initialisers) stay in the tree, inert, so nothing is left orphaned
	hurtbox.name = "UnusedHurtbox"
	hurtbox.enabled = false
	add_child(hurtbox)
	for n: Node in [body, bind_layer, slit_light, sweep_layer]:
		add_child(n)
	body.visible = false
	intro_f = int(cfg().get("intro_f", 90))
	for v: Variant in (cfg().get("opening_moves", []) as Array):
		opening_left.append(StringName(String(v)))
	var start: Vector2 = Vector2(rest.x, under_y())
	_reset_trail(start, Vector2.LEFT)
	set_state(&"intro")
	_place()


func _reset_trail(at: Vector2, back: Vector2) -> void:
	head = at
	hdir = -back
	trail = PackedVector2Array()
	trail_s = PackedFloat32Array()
	var total: float = seg_d[n_seg - 1] + 60.0
	var s: float = 0.0
	var step: float = 4.0
	var k: int = int(total / step)
	for j: int in range(k, -1, -1):  # oldest first: far behind the head along `back`
		trail.append(at + back * (float(j) * step))
		trail_s.append(s)
		s += step


func _push_trail() -> void:
	var n: int = trail.size()
	var last: Vector2 = trail[n - 1]
	var d: float = last.distance_to(head)
	if d < 0.75:
		return
	trail.append(head)
	trail_s.append(trail_s[n - 1] + d)
	if trail.size() > 900:
		trail = trail.slice(300)
		trail_s = trail_s.slice(300)


## The position `back` px of path behind the head.
func at_back(back: float) -> Vector2:
	var n: int = trail.size()
	var target: float = trail_s[n - 1] - back
	if target <= trail_s[0]:
		return trail[0]
	var lo: int = 0
	var hi: int = n - 1
	while hi - lo > 1:
		var mid: int = (lo + hi) / 2
		if trail_s[mid] >= target:
			hi = mid
		else:
			lo = mid
	var span: float = trail_s[hi] - trail_s[lo]
	var u: float = 0.0 if span <= 0.0001 else (target - trail_s[lo]) / span
	return trail[lo].lerp(trail[hi], u)


# ------------------------------------------------------------------ the head's movement
func _step_to(target: Vector2, speed: float) -> bool:
	var dv: Vector2 = target - head
	var dist: float = dv.length()
	if dist <= speed:
		_move(target, dv)
		return true
	_move(head + dv / dist * speed, dv)
	return false


func _move(to: Vector2, want_dir: Vector2) -> void:
	if want_dir.length() > 0.5:
		hdir = hdir.lerp(want_dir.normalized(), 0.3).normalized()
	head = to
	_push_trail()


func face(dir: Vector2) -> void:
	if dir.length() > 0.01:
		hdir = hdir.lerp(dir.normalized(), 0.35).normalized()


## Sparks off the lit wounds: `n` of them from every wound above the floor, flying out and up.
func _ember_burst(n: int) -> void:
	for i: int in n_seg:
		if not has_wound[i] or seg_pos[i].y > floor_y - 4.0:
			continue
		for _k: int in maxi(1, n / maxi(1, n_seg / 3)):
			embers.append({"p": seg_pos[i] + Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0)), "v": Vector2(rng.randf_range(-0.9, 0.9), rng.randf_range(-1.4, -0.4)), "life": rng.randi_range(26, 44)})
	while embers.size() > 90:
		embers.pop_front()


func _step_embers() -> void:
	if (phase >= 2 or swell > 0.3 or state == &"ignite") and tick % 6 == 0:
		for i: int in n_seg:
			if has_wound[i] and not dead[i] and wounds_lit and seg_pos[i].y < floor_y - 4.0 and embers.size() < 60:
				embers.append({"p": seg_pos[i] + Vector2(rng.randf_range(-5.0, 5.0), -4.0), "v": Vector2(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.7, -0.3)), "life": rng.randi_range(22, 36)})
	var keep: Array[Dictionary] = []
	for e: Dictionary in embers:
		e["p"] = (e["p"] as Vector2) + (e["v"] as Vector2)
		e["v"] = (e["v"] as Vector2) * 0.985 + Vector2(0.0, -0.01)
		e["life"] = int(e["life"]) - 1
		if int(e["life"]) > 0:
			keep.append(e)
	embers = keep


## Is any bead (or the head) still above the floor line?
func any_visible() -> bool:
	if head.y - float(CELL) * 0.5 < floor_y:
		return true
	for i: int in n_seg:
		if seg_pos[i].y - seg_r[i] < floor_y:
			return true
	return false


func is_under() -> bool:
	return head.y >= floor_y + 18.0


func hero_pos() -> Vector2:
	return hero.global_position if hero != null else Vector2(head.x, floor_y)


func clamp_x(x: float) -> float:
	return clampf(x, bounds.x + 30.0, bounds.y - 30.0)


# ------------------------------------------------------------------ the tick
func breath() -> int:
	var g: Array = cfg().get("gap_f", [70, 52]) as Array
	var b: int = roundi(lerpf(float(g[1]), float(g[0]), clampf(hp_ratio(), 0.0, 1.0)))
	if phase >= 2:
		b = roundi(float(b) * float(cfg().get("p2_gap_mult", 0.6)))
	# R63B begin: B1 harder: more moves a minute (no tell shortened)
	if R63BBoss.serpent_on():
		b = roundi(float(b) * float(R63BBoss.part("serpent").get("gap_mult", 1.0)))
	# R63B end
	return b


func _tick() -> void:
	_find_hero()
	match state:
		&"intro":
			_tick_intro()
		&"idle":
			_tick_idle()
		&"attack":
			_tick_attack()
		&"ignite":
			_tick_ignite()
		&"plea":
			_tick_plea()
		&"kill":
			_tick_kill()
		&"spare":
			_tick_spare()
		&"done":
			pass
	state_f += 1
	_step_embers()
	if hurt_f > 0:
		hurt_f -= 1
	if flash_f > 0:
		flash_f -= 1
	if tube_on():
		_track_camp()
	_place()
	# R63B begin: B1: the body hurts on touch (MOMENTS S1 / S2)
	if R63BBoss.serpent_on():
		_r63_body_tick()
	# R63B end


# R63B begin
## Run 63 lane B, B1 (GG: "you can just wlak through tail and it doenst do contact damage"): with BOSSES > R63 FOREST + SNOW BOSS ON every bead of the
## body above the floor hurts on touch in the swim and in every move (1, knockback away from the bead, the hero's own i-frames gate repeats).
## The telegraph is BY HUMP (the critic's S1 / S2): the head's every rise out of the floor starts a hump's clock at that x; every bead that later rises
## at the same crossing (the body follows the head's fixed trail) belongs to that hump. From the head's rise the hump's beads draw a DITHERED crimson-
## magenta edge; after `arm_f` (30) ticks the edge is solid and the hump hurts, its rising foot included. Not in the intro, the ignite (the phase's
## tell) or the death. The head in the swim hurts on the same clock (the lead's call, 00:55); in a move it hurts as before (`_contact`).
signal contact_armed(bead: int)
var r63_start: PackedInt32Array = PackedInt32Array()  ## per bead: the tick its hump's clock started (the head's rise at that crossing); -1 under the floor
var r63_cross: Array[Vector2] = []  ## the head's recent rises out of the floor: (x, tick), newest last
var r63_head_up: bool = false
var r63_head_start: int = -1  ## the tick the head last rose out of the floor (-1 while it is under)
var r63_pushes: int = 0  ## tests / readers: touches that only pushed him (touch_mode "walk_into" / "push" / "push_only")
var r63_last_hurt: int = -99999  ## touch_mode "push": the tick of the last touch that cost a point
var r63_live: bool = false  ## the body hurts this tick (the tube draws the edge only while live)
var r63_marked: Array[Hurtbox] = []
var r63_contact_log: Array[Dictionary] = []  ## tests / readers: {t, bead, edge_f (ticks the edge had been drawn), state, move}


func r63_arm_f() -> int:
	return int(R63BBoss.part("serpent").get("arm_f", 30))


## 0 no edge, 1 the dithered edge (its hump's clock runs), 2 armed (solid edge, hurts)
func r63_edge(i: int) -> int:
	if not r63_live or i < 0 or i >= r63_start.size() or r63_start[i] < 0:
		return 0
	# R64B begin: GG live 09:0x "all the bosses need a constant active hitbox": with BOSSES > R64 CONTACT every part above the floor hurts in every
	# state the fight runs (no hump clock, no quiet coil): its rim is solid
	if R64Contact.on():
		return 2
	# R64B end
	if r63_quiet():
		return 1  # the coil a move leaves lying / the body sinking after its head: drawn as warning only, it does not hurt
	return 2 if tick - r63_start[i] >= r63_arm_f() else 1


func r63_quiet() -> bool:
	return (state == &"idle" and state_f < int(R63BBoss.part("serpent").get("quiet_f", 60))) or (state == &"attack" and sub == 0)


func r63_armed(i: int) -> bool:
	return r63_edge(i) == 2


## A touch of the body (the lead's lever, 02:55: "the stagger after a touch lets a move land"): 1 HP, the push to the open side, NO stagger lock (he
## keeps control at once) and `touch_iframes_f` (60) of FULL invulnerability with his own hurt blink. A touch that would empty his HP goes through
## the ordinary blow (the death look, the death card). With data serpent.touch_stagger true: the ordinary blow every time (Run 63's first cut).
func _r63_touch(rect: Rect2, at: Vector2, dmg: int, push: Vector2, armed_f: int = 0) -> bool:
	if hero == null or hero.invulnerable:
		return false
	var hr: Rect2 = Rect2()
	var found: bool = false
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb != null and hb.enabled and hb.team == &"hero" and hb.is_inside_tree():
			hr = hb.global_rect()
			found = true
			break
	if not found or not rect.intersects(hr):
		return false
	var c: Dictionary = R63BBoss.part("serpent")
	# R63B the lead's final call (04:50): "push" = the body is solid and pushes him out to the open side (no stagger, no damage) EXCEPT walking into a
	# rising or travelling hump whose edge has been solid >= solid_hurt_f (30) ticks: 1 HP, at most once per hurt_every_f (240) ticks; "push_only" = never
	# any damage. armed_f: ticks the part has been armed (-1 = not armed, or the resting coil / sinking body: push only)
	var mode: String = String(c.get("touch_mode", "any"))
	if mode == "push" or mode == "push_only":
		var rel0: Vector2 = at - hero.global_position
		var into0: bool = (absf(hero.velocity.x) > 20.0 and signf(hero.velocity.x) == signf(rel0.x)) or (hero.velocity.y > 40.0 and rel0.y > -10.0)
		var hurt: bool = mode == "push" and into0 and armed_f >= r63_arm_f() + int(c.get("solid_hurt_f", 30)) \
				and tick - r63_last_hurt >= int(c.get("hurt_every_f", 240))
		if not hurt:
			hero.velocity.x = push.x
			r63_pushes += 1
			return false
		r63_last_hurt = tick
	# the floor version (the lead, 02:55; GG's sentence literally: "you can just wlak through tail"): with touch_mode "walk_into" a touch costs only when
	# HE moves into the body (his own velocity toward the part, or he lands on it); when the body comes to him it only pushes him out
	if String(c.get("touch_mode", "any")) == "walk_into":
		var rel: Vector2 = at - hero.global_position
		var into: bool = (absf(hero.velocity.x) > 20.0 and signf(hero.velocity.x) == signf(rel.x)) or (hero.velocity.y > 40.0 and rel.y > -10.0)
		if not into:
			hero.velocity.x = push.x
			r63_pushes += 1
			return false
	if bool(c.get("touch_stagger", false)) or hero.hp - dmg <= 0:
		return ForestHazards.hit_hero(get_tree(), rect, self, dmg, at, push, r63_marked)
	hero.hp -= dmg
	hero.velocity = Vector2(push.x, minf(hero.velocity.y, push.y * 0.6))
	hero.hurt_iframes = true
	hero._hurt_safe_until = hero.tick + int(c.get("touch_iframes_f", 60))
	R35Combat.hurt_feel(hero)
	FxSpawner.spawn_in(get_tree(), &"hit_spark", (rect.intersection(hr).get_center()).round(), 1, 0.0)
	Events.hero_hurt.emit(hero.global_position, dmg)
	return true


## The knockback's way (the lead's lever): toward the side with less of the edged body within 140 px of him (the arena's middle when cornered).
func _r63_open_side() -> float:
	var hx: float = hero_pos().x
	var left: int = 0
	var right: int = 0
	for i: int in n_seg:
		if r63_edge(i) == 0 or absf(seg_pos[i].x - hx) > 140.0:
			continue
		if seg_pos[i].x < hx:
			left += 1
		else:
			right += 1
	if hx < bounds.x + 60.0:
		return 1.0
	if hx > bounds.y - 60.0:
		return -1.0
	if left == right:
		return signf((bounds.x + bounds.y) * 0.5 - hx + 0.01)
	return 1.0 if left > right else -1.0


func _r63_body_tick() -> void:
	var c: Dictionary = R63BBoss.part("serpent")
	var arm: int = r63_arm_f()
	if r63_start.size() != n_seg:
		r63_start.resize(n_seg)
		r63_start.fill(-1)
	var up: bool = head.y < floor_y - 2.0
	if up and not r63_head_up:
		r63_cross.append(Vector2(head.x, float(tick)))
		if r63_cross.size() > 12:
			r63_cross.pop_front()
		r63_head_start = tick
	elif not up:
		r63_head_start = -1
	r63_head_up = up
	for i: int in n_seg:
		var above: bool = seg_pos[i].y < floor_y - 2.0
		if not above:
			r63_start[i] = -1
			continue
		if r63_start[i] >= 0:
			if tick - r63_start[i] == arm:
				contact_armed.emit(i)
			continue
		# it rises now: the hump of the head's nearest earlier rise at this x (else its own clock starts now)
		var st: int = tick
		var best: float = 48.0
		for k: int in range(r63_cross.size() - 1, -1, -1):
			var cr: Vector2 = r63_cross[k]
			if absf(cr.x - seg_pos[i].x) < best and int(cr.y) <= tick:
				best = absf(cr.x - seg_pos[i].x)
				st = int(cr.y)
		r63_start[i] = st
	r63_live = started and hero != null and state in [&"idle", &"attack"]
	# R64B begin: GG live: a constant active hitbox: the phase change (ignite) too; exempt only the approach (his input is locked), the plea, the death
	if R64Contact.on():
		r63_live = started and hero != null and state in [&"idle", &"attack", &"ignite"]
	# R64B end
	r63_marked.clear()  # the hero's own i-frames gate a second touch
	if not r63_live:
		return
	# R64B begin: P5 the shared rule (BOSSES > R64 CONTACT, R64Contact): an ARMED bead above the floor (its hump's edge solid: arm_f after the head rose
	# there) or the armed head in the swim costs 1, pushes him out, 60 ticks of grace to everything; then Run 63's push below for every other part
	if R64Contact.on() and _r64_body(c):
		return
	# R64B end
	var mode: String = String(c.get("touch_mode", "any"))
	var pushing: bool = mode == "push" or mode == "push_only"  # the lead's final call (04:50): the body is solid and pushes him out
	if not pushing and not r63_contact_log.is_empty() and tick - int(r63_contact_log[r63_contact_log.size() - 1]["t"]) < int(c.get("grace_f", 90)):
		return  # after a touch the body lets him out (grace_f): one touch costs one point, never a chain against the body
	# the lead's lever (01:45; reading 1 traced: 14 of 32 touches in the first 60 ticks after a move, 7 in a move's dive): the body hurts while a hump
	# rises or travels, never the coil a move leaves lying for quiet_f ticks, never the body sinking after its head in a move's first leg (sub 0)
	if r63_quiet() and not pushing:
		return
	var dmg: int = int(c.get("contact_damage", 1))
	var kn: Array = c.get("knock", [140, -160]) as Array
	var rk: float = float(c.get("hit_r_k", 0.82))
	var open_s: float = _r63_open_side()
	for i: int in n_seg:
		if pushing:
			if r63_start[i] < 0:
				continue  # push modes: every part above the floor is solid
		elif not r63_armed(i):
			continue
		var p: Vector2 = seg_pos[i]
		var r: float = seg_r[i] * rk
		var rect: Rect2 = Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0)
		if rect.end.y > floor_y:
			rect.size.y = maxf(0.0, floor_y - rect.position.y)  # only what shows above the floor
		if rect.size.y <= 0.0:
			continue
		if _r63_touch(rect, p, dmg, Vector2(open_s * float(kn[0]), float(kn[1])), (tick - r63_start[i]) if r63_armed(i) else -1):
			r63_contact_log.append({"t": tick, "bead": i, "edge_f": tick - r63_start[i], "state": String(state), "move": String(attack_id), "sub": sub, "state_f": state_f,
				"last": String(last_attack), "up_f": tick - r63_start[i]})
			return
	# the head in the SWIM (the lead's call: it hurts there too), on its own hump's clock: its neck (bead 0) shows the same edge from the same rise
	if state == &"idle" and r63_head_start >= 0 and tick - r63_head_start >= arm:
		var hc: Vector2 = head + hdir * (HEAD_AHEAD * 0.6)
		var hr: Rect2 = Rect2(hc - Vector2(24.0, 18.0), Vector2(48.0, 36.0))
		if hr.end.y > floor_y:
			hr.size.y = maxf(0.0, floor_y - hr.position.y)
		if hr.size.y > 0.0 and _r63_touch(hr, hc, dmg, Vector2(open_s * float(kn[0]), float(kn[1])), (tick - r63_head_start) if not r63_quiet() else -1):
			r63_contact_log.append({"t": tick, "bead": -1, "edge_f": tick - r63_head_start, "state": String(state), "move": ""})
# R63B end


# R64B begin
## Run 64 lane B, P5: the serpent's body through the shared rule (R64Contact, one instance). GG live (09:0x): "all the bosses need a constant active
## hitbox": the parts are EVERY drawn bead above the floor (radius x hit_r_k, only what shows above it) and the head while it shows, in every state the
## fight runs (swim, every move's legs, the ignite); the rim is solid on all of it. Exempt, named: the approach (his input is locked), the plea, the
## death, and a part under the floor (truly gone).
var r64: R64Contact = R64Contact.new(&"rot_serpent")


var r64_ids: Array[int] = []  ## r64_parts(): the bead of each part (-1 = the head)


## The body this tick as global rects (probes read the same list the rule reads).
func r64_parts() -> Array[Rect2]:
	var rk: float = float(R63BBoss.part("serpent").get("hit_r_k", 0.82))
	var parts: Array[Rect2] = []
	var ids: Array[int] = []
	if r63_start.size() != n_seg:
		r64_ids = ids
		return parts
	for i: int in n_seg:
		if r63_start[i] < 0:
			continue  # under the floor: the only part of the body that is truly gone
		var p: Vector2 = seg_pos[i]
		var r: float = seg_r[i] * rk
		var rect: Rect2 = Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0)
		if rect.end.y > floor_y:
			rect.size.y = maxf(0.0, floor_y - rect.position.y)  # only what shows above the floor
		if rect.size.y > 0.0:
			parts.append(rect)
			ids.append(i)
	if head.y < floor_y - 2.0:  # the head, in every state (GG live: a constant active hitbox), while it shows above the floor
		var hc: Vector2 = head + hdir * (HEAD_AHEAD * 0.6)
		var hr: Rect2 = Rect2(hc - Vector2(24.0, 18.0), Vector2(48.0, 36.0))
		if hr.end.y > floor_y:
			hr.size.y = maxf(0.0, floor_y - hr.position.y)
		if hr.size.y > 0.0:
			parts.append(hr)
			ids.append(-1)
	r64_ids = ids
	return parts


## Actor skips the whole tick during hit-stop (his blow froze it): the body stays live through those frames too (GG: a constant active hitbox).
func _physics_process(delta: float) -> void:
	var frozen: bool = hitstop_f > 0
	super(delta)
	if frozen and r63_live and R64Contact.on() and R63BBoss.serpent_on():
		_r64_body({})


func _r64_body(_c: Dictionary) -> bool:
	var parts: Array[Rect2] = r64_parts()
	var ids: Array[int] = r64_ids
	if not r64.tick(hero, parts):
		return false
	var k: int = int(r64.log[r64.log.size() - 1]["part"])
	var bead: int = ids[k] if k >= 0 and k < ids.size() else -1
	var up: int = (tick - r63_start[bead]) if bead >= 0 else ((tick - r63_head_start) if r63_head_start >= 0 else 0)
	r63_contact_log.append({"t": tick, "bead": bead, "edge_f": up, "state": String(state), "move": String(attack_id), "sub": sub, "state_f": state_f,
		"last": String(last_attack), "up_f": up, "r64": true, "air": not hero.is_on_floor(), "vx": roundi(hero.velocity.x), "dy": roundi(floor_y - hero.global_position.y)})
	return true
# R64B end


## Run 45 B anti-camping (research rules 1-3): a hero high on a ledge for 2.5 s, or far from the head for 3 s, makes the NEXT move one that reaches him (the root lance, the seed spray,
## the sap burst aimed at where he stands); out of reach for 3 s the head swims faster and rests less until he comes down. There is no safe wall: the spears and the erupt follow his x.
func _track_camp() -> void:
	if hero == null or not started or state in [&"intro", &"ignite", &"plea", &"kill", &"spare", &"done"]:
		_high_f = 0
		_far_f = 0
		_out_f = 0
		ramp = false
		return
	var c: Dictionary = cfg45().get("camp", {}) as Dictionary
	var hp: Vector2 = hero_pos()
	_high_f = _high_f + 1 if hp.y < floor_y - float(c.get("high_dy", 80)) else 0
	_far_f = _far_f + 1 if absf(hp.x - head.x) > float(c.get("far_dx", 520)) else 0
	_out_f = _out_f + 1 if hp.y < floor_y - float(c.get("out_of_reach_dy", 130)) else 0
	ramp = _out_f >= int(c.get("ramp_after_f", 180))
	# R63B begin: B1: the camp answer comes sooner (MOMENTS S3, S7: the ledge); row OFF: today's 150 / 180
	var high_lim: int = int(c.get("high_f", 150))
	var far_lim: int = int(c.get("far_f", 180))
	if R63BBoss.serpent_on():
		high_lim = int(R63BBoss.part("serpent").get("camp_high_f", high_lim))
		far_lim = int(R63BBoss.part("serpent").get("camp_far_f", far_lim))
	if _camp_next == &"" and (_high_f >= high_lim or _far_f >= far_lim):
		_camp_next = _reach_move()
		camp_log.append("camp_high" if _high_f >= high_lim else "camp_far")
	# R63B end


func _reach_move() -> StringName:
	var moves: Array = (cfg45().get("camp", {}) as Dictionary).get("reach_moves", ["root_lance"]) as Array
	var i: int = int(tick / 7) % moves.size()
	if StringName(String(moves[i])) == last_attack:
		i = (i + 1) % moves.size()
	return StringName(String(moves[i]))


func _tick_intro() -> void:
	mouth_open = false
	# Run 36 item 5: in the room's approach (intro_f 250, the camera on the arena's middle) it BREACHES once, in view: up out of the ground in an arc, hangs with its mouth open
	# (the first sight of it), and goes back down: one beat inside the approach's 4 s, no cutscene of its own
	var t0: int = int(cfg().get("entrance_at", 160))
	# R58B begin: the 3 s entrance (R58 BOSS STANDARD): the breach at 0.72 of its tick, inside the 180-tick approach
	var r58b_short: bool = r58b_on() and intro_f >= 170 and intro_f < 200
	if r58b_short:
		t0 = roundi(float(t0) * 0.72)
	if (intro_f >= 200 or r58b_short) and state_f >= t0:
	# R58B end
		var tt: int = state_f - t0
		var rise: int = 20
		var hang: int = 38
		var down: int = 26
		# R58B begin: the 3 s entrance: the breach's rise, hang and way down at 0.72 too (it ends by tick 176 of 180)
		if r58b_short:
			rise = 14
			hang = 27
			down = 19
		# R58B end
		var half: float = 70.0
		var top: float = floor_y - 92.0
		if tt < rise:
			var v: float = float(tt) / float(rise)
			var p: Vector2 = Vector2(rest.x + half * v, lerpf(under_y(), top, 1.0 - (1.0 - v) * (1.0 - v)))
			_move(p, p - head)
		elif tt < rise + hang:
			mouth_open = true
			wounds_lit = true
			var sw: float = roundf(sin(float(tt) * 0.12) * 2.0)
			_move(Vector2(rest.x + half + sw, top), Vector2(-1.0, 0.1))
			if tt == rise:
				_ember_burst(24)
		elif tt < rise + hang + down:
			wounds_lit = false
			var v2: float = float(tt - rise - hang) / float(down)
			var p2: Vector2 = Vector2(rest.x + half + half * v2, lerpf(top, under_y(), v2 * v2))
			_move(p2, p2 - head)
	if state_f >= intro_f:
		started = true
		for hb: Hurtbox in parts:
			hb.enabled = true
		fight_started.emit()
		GameState.music_cue.emit(&"golem_fight")
		gap_f = 40
		wounds_lit = phase >= 2
		_resume_swim(1.0 if head.x < (bounds.x + bounds.y) * 0.5 else -1.0)
		set_state(&"idle")
		state_f = -1


func _tick_idle() -> void:
	mouth_open = false
	exposed = false
	wounds_lit = phase >= 2
	# between moves it SWIMS: the head follows a sine through the floor (a hump above it, a trough under it), so the body is a train of arches (a sea serpent),
	# never a pole; nothing hurts in this swim (contact_n 0): it is the gap
	_swim()
	if gap_f > 0:
		gap_f -= 1
		return
	if tick - last_hit_tick < int(cfg().get("hurt_quiet_f", 36)) and state_f < 120:
		return
	if not trough():
		return  # wait for the head to be under the floor: a move starts from the trough
	start_attack(choose_attack())


## The ambient swim: x advances `swim_speed`, y follows a sine (up 72 px over the floor, down `under_px`); it turns round in a trough near an arena wall.
func _swim() -> void:
	var spd: float = float(cfg().get("swim_speed", 2.6))
	if ramp and tube_on():
		spd *= float((cfg45().get("camp", {}) as Dictionary).get("ramp_swim", 1.5))
	var lam: float = float(cfg().get("swim_lambda", 250.0))
	if (head.x > bounds.y - 70.0 and amb_dir > 0.0) or (head.x < bounds.x + 70.0 and amb_dir < 0.0):
		if trough():
			amb_dir = -amb_dir
	amb_phase = fposmod(amb_phase + spd / lam, 1.0)
	var sv: float = sin(amb_phase * TAU)
	var y: float = floor_y - sv * 72.0 if sv > 0.0 else floor_y - sv * float(cfg().get("under_px", 100))
	_move(Vector2(head.x + amb_dir * spd, y), Vector2(amb_dir * spd, y - head.y))


## The head is under the floor (a trough of the swim, or any move's underground leg).
func trough() -> bool:
	return head.y >= floor_y + 30.0


## After a move: the swim resumes from where the head is, heading `dir`, at the trough.
func _resume_swim(dir: float) -> void:
	amb_dir = dir
	amb_phase = 0.75


func choose_attack() -> StringName:
	if not forced_queue.is_empty():
		return forced_queue.pop_front()
	if not opening_left.is_empty():
		return opening_left.pop_front()
	if tube_on() and _camp_next != &"":
		var camp_id: StringName = _camp_next
		_camp_next = &""
		_high_f = 0
		_far_f = 0
		return camp_id
	var ids: Array[StringName] = []
	var ws: Array[float] = []
	var keys: Array = (cfg().get("moves", {}) as Dictionary).keys()
	if tube_on():
		keys.append_array((cfg45().get("moves", {}) as Dictionary).keys())
	for k: Variant in keys:
		var id: StringName = StringName(String(k))
		if id == last_attack:
			continue
		ids.append(id)
		ws.append(float(mv(id).get("weight", 2)) * (0.5 if id == last_attack else 1.0))
	var total: float = 0.0
	for w: float in ws:
		total += w
	var r: float = rng.randf() * total
	for i: int in ids.size():
		r -= ws[i]
		if r <= 0.0:
			return ids[i]
	return ids[ids.size() - 1]


func start_attack(id: StringName) -> void:
	var j: Dictionary = mv(id)
	if id == last_attack:
		repeat_n += 1
	else:
		repeat_n = 0
	last_attack = id
	attack_id = id
	set_state(&"attack")
	sub = 0
	sub_f = 0
	contact_n = 0
	contact_marked.clear()
	line_locked = false
	table_log.append({"id": String(id), "start": tick, "tell_f": int(j.get("tell_f", 0)), "punish_f": int(j.get("punish_f", 0)), "damage": int(j.get("damage", 1)), "big": bool(j.get("big", false))})
	move_started.emit(id)


func _end_attack() -> void:
	_resume_swim(1.0 if head.x < (bounds.x + bounds.y) * 0.5 else -1.0)
	contact_n = 0
	exposed = false
	mouth_open = false
	swell = 0.0
	wounds_lit = phase >= 2
	gap_f = int(mv(attack_id).get("punish_f", 40)) + breath()
	if ramp and tube_on():
		gap_f = maxi(int(mv(attack_id).get("punish_f", 40)), roundi(float(gap_f) * float((cfg45().get("camp", {}) as Dictionary).get("ramp_gap", 0.6))))
	set_state(&"idle")
	state_f = -1
	attack_id = &""


func _next(s: int) -> void:
	sub = s
	sub_f = 0


func _tick_attack() -> void:
	sub_f += 1
	match attack_id:
		&"erupt":
			_t_erupt(mv(&"erupt"))
		&"lunge":
			_t_lunge(mv(&"lunge"))
		&"burst":
			_t_burst(mv(&"burst"))
		&"spears":
			_t_spears(mv(&"spears"))
		&"arch":
			_t_arch(mv(&"arch"))
		&"root_lance":
			_t_shoot(mv(&"root_lance"), &"lance")
		&"seed_spray":
			_t_shoot(mv(&"seed_spray"), &"spray")
		_:
			_end_attack()
	_contact()


## Sub-state 0 of every move: go under the floor first (it is hidden while it repositions).
func _dive(speed: float) -> bool:
	return _step_to(Vector2(head.x, under_y()), speed)


func _t_erupt(j: Dictionary) -> void:
	var half: float = float(j.get("half", 90.0))
	var top: float = floor_y - float(j.get("rear_h", 96))
	match sub:
		0:
			if _dive(6.0):
				_next(1)
		1:  # runs under the floor to where he stands; the dust mound shows it
			var arrived: bool = _step_to(Vector2(clamp_x(hero_pos().x), under_y()), float(j.get("travel_speed", 6.5)))
			if arrived or sub_f >= int(j.get("travel_max_f", 70)):
				mark_x = head.x
				arc_s = 1.0 if mark_x < (bounds.x + bounds.y) * 0.5 else -1.0
				mark_x2 = clamp_x(mark_x + arc_s * half * 2.0)
				_next(2)
		2:  # the mark: the floor cracks at one x; colour from colour_f, hot for the last 12; the head waits, shivering
			var tell: int = int(j.get("tell_f", 44))
			_step_to(Vector2(mark_x + float((sub_f / 2) % 2) * 1.0, under_y()), 2.0)
			if sub_f == 1:
				Events.camera_shake.emit(1, 6)
			if sub_f >= tell:
				mouth_open = true
				_next(3)
				Events.camera_shake.emit(2, 10)
				FxSpawner.spawn_in(get_tree(), R29Fx.pick(&"dust_land", &"r29f_root_burst"), Vector2(mark_x, floor_y), 1, 0.0)
		3:  # the breach: up out of the crack and over, along a curve (the first half of a parabola: upright at the crack, level at the top); it hurts while it rises
			var rise: int = int(j.get("rise_f", 22))
			var v: float = clampf(float(sub_f) / float(rise), 0.0, 1.0)
			contact_n = 6 if sub_f <= rise + int(j.get("active_f", 8)) else 0  # the head and the first five beads out of the crack hurt; the arch overhead does not
			var p: Vector2 = Vector2(mark_x + arc_s * half * v, lerpf(under_y(), top, 1.0 - (1.0 - v) * (1.0 - v)))
			_move(p, p - head)
			if sub_f >= rise:
				_next(4)
				exposed = true
				wounds_lit = true
				contact_n = 0
		4:  # the window: it hangs at the top, mouth open, wounds lit, turned toward him (D7)
			var apex: Vector2 = Vector2(mark_x + arc_s * half, top)
			_move(apex + Vector2(roundf(sin(float(sub_f) * 0.09) * 3.0), roundf(sin(float(sub_f) * 0.13) * 2.0)), hero_pos() - head)
			if phase >= 2 and sub_f == 12:
				_burst_wounds(cfg().get("burst_small", {}) as Dictionary, int((cfg().get("burst_small", {}) as Dictionary).get("count", 3)))
			if sub_f >= int(j.get("window_f", 56)):
				exposed = false
				mouth_open = false
				_next(5)
		5:  # it comes down into the far hole in an arc (the second half of the parabola)
			var down: int = int(j.get("sink_f", 28))
			var v2: float = clampf(float(sub_f) / float(down), 0.0, 1.0)
			var apex2: Vector2 = Vector2(mark_x + arc_s * half, top)
			var p2: Vector2 = Vector2(apex2.x + arc_s * half * v2, lerpf(apex2.y, under_y(), v2 * v2))
			_move(p2, p2 - head)
			if sub_f >= down:
				_end_attack()


func _t_lunge(j: Dictionary) -> void:
	match sub:
		0:
			if _dive(6.0):
				_next(1)
		1:  # to the far side of the arena from him
			var hx: float = hero_pos().x
			var mid: float = (bounds.x + bounds.y) * 0.5
			var side: float = 1.0 if hx < mid else -1.0
			var tx: float = clamp_x(hx + side * 250.0)
			if _step_to(Vector2(tx, under_y()), float(j.get("travel_speed", 8.0))) or sub_f >= 70:
				mark_x = head.x
				a0 = Vector2(head.x, under_y())
				_next(2)
		2:  # surfaces at his height in a curve, turning to him
			var yy: float = clampf(hero_pos().y - 14.0, floor_y - 100.0, floor_y - 26.0)
			var rise: int = int(j.get("rise_f", 18))
			var k: float = clampf(float(sub_f) / float(rise), 0.0, 1.0)
			var lean: float = 1.0 if hero_pos().x > mark_x else -1.0
			var pr: Vector2 = Vector2(mark_x + lean * 50.0 * k, lerpf(under_y(), yy, 1.0 - (1.0 - k) * (1.0 - k)))
			_move(pr, hero_pos() - head)
			if sub_f == 1:
				FxSpawner.spawn_in(get_tree(), R29Fx.pick(&"dust_land", &"r29f_root_burst"), Vector2(mark_x, floor_y), 1, 0.0)
			if sub_f >= rise:
				_next(3)
		3:  # the tell: it draws the line (crimson from colour_f, locked lock_f ticks in), cocks back a little
			var tell: int = int(j.get("tell_f", 40))
			var lock: int = int(j.get("lock_f", 28))
			if sub_f < lock:
				line_dir = (hero_pos() + Vector2(0.0, -14.0) - (head + hdir * HEAD_AHEAD)).normalized()
			elif sub_f == lock:
				line_locked = true
			face(line_dir)
			_move(head - line_dir * 0.25, line_dir)
			if sub_f >= tell:
				_next(4)
				a0 = head
				Events.camera_shake.emit(1, 5)
		4:  # the bite along the locked line
			var spd: float = float(j.get("speed", 11.0))
			contact_n = 2
			_move(head + line_dir * spd, line_dir)
			if head.distance_to(a0) >= float(j.get("reach", 440.0)) or head.x < bounds.x - 20.0 or head.x > bounds.y + 20.0:
				contact_n = 0
				mouth_open = true
				exposed = true
				wounds_lit = true
				_next(5)
		5:  # slumped: the window
			if sub_f >= int(j.get("window_f", 44)):
				exposed = false
				mouth_open = false
				_next(6)
		6:  # it goes back into the floor along a curve, the body slithering in behind it
			if sub_f == 1:
				a0 = head
				arc_s = 1.0 if line_dir.x >= 0.0 else -1.0
			var kd: float = clampf(float(sub_f) / 34.0, 0.0, 1.0)
			var pd: Vector2 = Vector2(a0.x + arc_s * 90.0 * kd, lerpf(a0.y, under_y(), kd * kd))
			_move(pd, pd - head)
			if sub_f >= 34:
				_end_attack()


func _t_burst(j: Dictionary) -> void:
	var half: float = float(j.get("half", 80.0))
	var top: float = floor_y - float(j.get("rear_h", 88))
	match sub:
		0:
			if _dive(6.0):
				_next(1)
		1:  # to a spot well away from him, then up and over toward the middle
			var hx: float = hero_pos().x
			var mid: float = (bounds.x + bounds.y) * 0.5
			var tx: float = clamp_x(hx + (170.0 if hx < mid else -170.0))
			if _step_to(Vector2(tx, under_y()), float(j.get("travel_speed", 7.0))) or sub_f >= 70:
				mark_x = head.x
				arc_s = 1.0 if mark_x < mid else -1.0
				_next(2)
		2:
			var rise: int = int(j.get("rise_f", 22))
			var v: float = clampf(float(sub_f) / float(rise), 0.0, 1.0)
			var p: Vector2 = Vector2(mark_x + arc_s * half * v, lerpf(under_y(), top, 1.0 - (1.0 - v) * (1.0 - v)))
			_move(p, p - head)
			if sub_f == 1:
				FxSpawner.spawn_in(get_tree(), R29Fx.pick(&"dust_land", &"r29f_root_burst"), Vector2(mark_x, floor_y), 1, 0.0)
			if sub_f >= rise:
				mouth_open = true
				_next(3)
		3:  # the wounds swell (the tell), then they spit one after another (each shows its spawn flash first)
			var tell: int = int(j.get("tell_f", 46))
			var apex: Vector2 = Vector2(mark_x + arc_s * half, top)
			_move(apex + Vector2(roundf(sin(float(sub_f) * 0.1) * 2.0), 0.0), hero_pos() - head)
			wounds_lit = true
			exposed = true
			swell = clampf(float(sub_f) / float(tell), 0.0, 1.0)
			if sub_f == tell:
				_burst_wounds(j, -1)
				_next(4)
		4:
			var apex3: Vector2 = Vector2(mark_x + arc_s * half, top)
			_move(apex3, hero_pos() - head)
			swell = maxf(0.0, swell - 0.04)
			if sub_f >= 30 + int(j.get("stagger_f", 9)) * 3:
				exposed = false
				mouth_open = false
				wounds_lit = phase >= 2
				_next(5)
		5:
			var down: int = 28
			var v2: float = clampf(float(sub_f) / float(down), 0.0, 1.0)
			var apex2: Vector2 = Vector2(mark_x + arc_s * half, top)
			var p2: Vector2 = Vector2(apex2.x + arc_s * half * v2, lerpf(apex2.y, under_y(), v2 * v2))
			_move(p2, p2 - head)
			if sub_f >= down:
				_end_attack()


## Every lit wound that is above the floor spits one glob toward a spot near him (never exactly at him: weave through it). `limit` -1 = all.
func _burst_wounds(j: Dictionary, limit: int) -> void:
	var xs: Array[float] = [-1.0, 1.0, -0.4, 0.4, -0.7, 0.7]
	var made: int = 0
	var order: Array[int] = []
	for i: int in n_seg:
		if has_wound[i] and seg_pos[i].y < floor_y - 6.0:
			order.append(i)
	if order.is_empty():
		order.append(0)
	var spread: float = float(j.get("spread_px", 70))
	for q: int in order.size():
		if limit >= 0 and made >= limit:
			break
		var i: int = order[q]
		var from: Vector2 = seg_pos[i] if i < n_seg and has_wound[i] else head
		var tx: float = clampf(hero_pos().x + xs[q % xs.size()] * spread, bounds.x + 16.0, bounds.y - 16.0)
		var warn: int = int(j.get("warn_f", 16)) + q * int(j.get("stagger_f", 9))
		var T: float = 70.0 + float(q) * 6.0
		var g: float = float(j.get("grav", 0.034))
		var ty: float = floor_y
		if tube_on() and hero_pos().y < floor_y - 40.0:
			ty = hero_pos().y  # he is up on a ledge: the lob is aimed at the ledge
		var v: Vector2 = Vector2((tx - from.x) / T, (ty - from.y) / T - 0.5 * g * T)
		var spd: float = float(j.get("speed", 1.7))
		if v.length() > spd * 2.2:
			v = v.normalized() * spd * 2.2
		var sap_look: StringName = ShotLooks.look_of(&"forest_rot_serpent") if ShotLooks.enabled() else &""  # M's note: the sap lob draws its own look (data/shot_looks.json: sap_dart), never the shared small round dart
		WarnedShot.spawn(get_parent(), from.round(), v, g, warn, int(j.get("damage", 1)), self, floor_y, Rect2(bounds.x - 40.0, -200.0, bounds.y - bounds.x + 80.0, 700.0), sap_look)
		made += 1
		shots_made += 1


## The two shooting moves of the redesign (same shape as the burst: dive, away from him, up and over, a tell with the head hanging in its window, the shot, down): `kind` &"lance" = ROOT LANCES
## (3-5 thin straight lances along crimson paths that show for `warn_f` ticks first: they reach any height) or &"spray" = a fan of SEEDS lobbed high (they arc over the arena: a ledge is in their way).
func _t_shoot(j: Dictionary, kind: StringName) -> void:
	var half: float = float(j.get("half", 80.0))
	var top: float = floor_y - float(j.get("rear_h", 96))
	match sub:
		0:
			if _dive(6.0):
				_next(1)
		1:
			var hx: float = hero_pos().x
			var mid: float = (bounds.x + bounds.y) * 0.5
			var tx: float = clamp_x(hx + (190.0 if hx < mid else -190.0))
			if _step_to(Vector2(tx, under_y()), float(j.get("travel_speed", 7.0))) or sub_f >= 70:
				mark_x = head.x
				arc_s = 1.0 if mark_x < mid else -1.0
				_next(2)
		2:
			var rise: int = int(j.get("rise_f", 22))
			var v: float = clampf(float(sub_f) / float(rise), 0.0, 1.0)
			var p: Vector2 = Vector2(mark_x + arc_s * half * v, lerpf(under_y(), top, 1.0 - (1.0 - v) * (1.0 - v)))
			_move(p, p - head)
			if sub_f == 1:
				FxSpawner.spawn_in(get_tree(), R29Fx.pick(&"dust_land", &"r29f_root_burst"), Vector2(mark_x, floor_y), 1, 0.0)
			if sub_f >= rise:
				mouth_open = true
				_next(3)
		3:
			var tell: int = int(j.get("tell_f", 48))
			var apex: Vector2 = Vector2(mark_x + arc_s * half, top)
			_move(apex + Vector2(roundf(sin(float(sub_f) * 0.1) * 2.0), 0.0), hero_pos() - head)
			wounds_lit = true
			exposed = true
			swell = clampf(float(sub_f) / float(tell), 0.0, 1.0)
			if kind == &"lance" and sub_f == tell - int(j.get("warn_f", 24)):
				_fire_lances(j)
			if sub_f == tell:
				if kind == &"spray":
					_fire_spray(j)
				_next(4)
		4:
			var apex3: Vector2 = Vector2(mark_x + arc_s * half, top)
			_move(apex3, hero_pos() - head)
			swell = maxf(0.0, swell - 0.04)
			if sub_f >= 34:
				exposed = false
				mouth_open = false
				wounds_lit = phase >= 2
				_next(5)
		5:
			var down: int = 28
			var v2: float = clampf(float(sub_f) / float(down), 0.0, 1.0)
			var apex2: Vector2 = Vector2(mark_x + arc_s * half, top)
			var p2: Vector2 = Vector2(apex2.x + arc_s * half * v2, lerpf(apex2.y, under_y(), v2 * v2))
			_move(p2, p2 - head)
			if sub_f >= down:
				_end_attack()


func _mouth_pos() -> Vector2:
	return head + hdir * (HEAD_AHEAD + 6.0)


## 3-5 root lances from the mouth, fanned round the line to where he stands NOW (the aim is locked here, `warn_f` ticks before they leave): each shows its crimson path first.
func _fire_lances(j: Dictionary) -> void:
	var cnt: Array = j.get("count", [3, 5]) as Array
	var n: int = rng.randi_range(int(cnt[0]), int(cnt[1]))
	var fan: float = deg_to_rad(float(j.get("fan_deg", 12)))
	var mouth: Vector2 = _mouth_pos()
	var base: float = (hero_pos() + Vector2(0.0, -22.0) - mouth).angle()
	for k: int in n:
		var ang: float = base + (float(k) - float(n - 1) * 0.5) * fan
		var l: RimefangHazards.Lance = RimefangHazards.Lance.new()
		l.style = 1
		l.look = String(j.get("look", ""))
		l.vel = Vector2.from_angle(ang) * float(j.get("speed", 6.6))
		l.warn_f = int(j.get("warn_f", 24))
		l.damage = int(j.get("damage", 1))
		l.owner_node = self
		l.bounds = Rect2(bounds.x - 40.0, -200.0, bounds.y - bounds.x + 80.0, 700.0)
		l.floor_y = floor_y
		l._pos = mouth
		l.line_to = mouth + l.vel.normalized() * 900.0
		get_parent().add_child(l)
		shots_made += 1


## A fan of seeds lobbed from the mouth toward his side, from a flat throw to a near-vertical one (they reach the height of a ledge), each its own warn and its own landing glow.
func _fire_spray(j: Dictionary) -> void:
	var n: int = int(j.get("count", 7))
	var lo: float = deg_to_rad(float(j.get("arc_lo", 30)))
	var hi: float = deg_to_rad(float(j.get("arc_hi", 80)))
	var dirx: float = 1.0 if hero_pos().x >= head.x else -1.0
	var mouth: Vector2 = _mouth_pos()
	for k: int in n:
		var u: float = float(k) / float(maxi(1, n - 1))
		var ang: float = lerpf(lo, hi, u)
		var spd: float = float(j.get("speed", 4.2)) * lerpf(1.15, 0.85, u)
		var v: Vector2 = Vector2(dirx * cos(ang) * spd, -sin(ang) * spd)
		WarnedShot.spawn(get_parent(), mouth.round(), v, float(j.get("grav", 0.05)), int(j.get("warn_f", 18)) + k * int(j.get("stagger_f", 5)), int(j.get("damage", 1)), self, floor_y,
				Rect2(bounds.x - 40.0, -200.0, bounds.y - bounds.x + 80.0, 700.0), StringName(String(j.get("look", ""))))
		shots_made += 1


func _t_spears(j: Dictionary) -> void:
	match sub:
		0:
			if _dive(6.0):
				_next(1)
		1:  # the row: marked at once, rising from the middle (under him) outward
			var n: int = int(j.get("count", 7))
			var step: float = float(j.get("step_px", 46))
			var cx: float = hero_pos().x
			var tell: int = int(j.get("tell_f", 42))
			for k: int in n:
				var off: int = k - n / 2
				var x: float = cx + float(off) * step
				if x < bounds.x + 12.0 or x > bounds.y - 12.0:
					continue
				var rank: int = absi(off)
				ForestHazards.Spike.spawn(get_parent(), x, floor_y, tell + rank * int(j.get("link_f", 6)), j, self)
				spikes_made += 1
			mark_x = cx
			_next(2)
		2:  # the head runs under the row's middle meanwhile (a dust mound follows it)
			_step_to(Vector2(lerpf(head.x, mark_x, 0.05), under_y()), 3.0)
			var done_at: int = int(j.get("tell_f", 42)) + (int(j.get("count", 7)) / 2) * int(j.get("link_f", 6)) + 4 + int(j.get("active_f", 10)) + int(j.get("lie_f", 28)) - 20
			if sub_f >= done_at:
				_end_attack()


func _t_arch(j: Dictionary) -> void:
	match sub:
		0:
			if _dive(6.0):
				_next(1)
		1:  # to the entry hole: one side of him
			var hx: float = hero_pos().x
			var half: float = float(j.get("half_span", 130.0))
			var mid: float = (bounds.x + bounds.y) * 0.5
			var side: float = -1.0 if hx > mid else 1.0
			var xa: float = clamp_x(hx - side * half)
			var xb: float = clamp_x(hx + side * half)
			if _step_to(Vector2(xa, under_y()), float(j.get("travel_speed", 8.0))) or sub_f >= 80:
				mark_x = head.x
				mark_x2 = xb if absf(xb - head.x) > 80.0 else head.x + side * 2.0 * half
				mark_x2 = clamp_x(mark_x2)
				_next(2)
		2:  # both holes crack
			var tell: int = int(j.get("tell_f", 44))
			_step_to(Vector2(mark_x + float((sub_f / 2) % 2), under_y()), 2.0)
			if sub_f >= tell:
				mouth_open = true
				a0 = Vector2(mark_x, under_y())
				_next(3)
				Events.camera_shake.emit(2, 10)
				FxSpawner.spawn_in(get_tree(), R29Fx.pick(&"dust_land", &"r29f_root_burst"), Vector2(mark_x, floor_y), 1, 0.0)
		3:  # the leap: a parabola from hole to hole
			var arc: int = int(j.get("arc_f", 78))
			var u: float = clampf(float(sub_f) / float(arc), 0.0, 1.0)
			var apex_total: float = float(j.get("apex", 104)) + float(cfg().get("under_px", 40))
			var nx: float = lerpf(mark_x, mark_x2, u)
			var ny: float = under_y() - 4.0 * apex_total * u * (1.0 - u)
			contact_n = n_seg + 1
			_move(Vector2(nx, ny), Vector2(nx - head.x, ny - head.y))
			if absf(u - 0.5) < 0.12:
				exposed = true
				wounds_lit = true
			else:
				exposed = false
			if sub_f == arc:
				FxSpawner.spawn_in(get_tree(), R29Fx.pick(&"dust_land", &"r29f_root_burst"), Vector2(mark_x2, floor_y), 1, 0.0)
				Events.camera_shake.emit(2, 8)
				contact_n = 0
				exposed = false
				mouth_open = false
				_next(4)
		4:
			arc_s = 1.0 if mark_x2 > mark_x else -1.0
			if sub_f >= 20:
				_end_attack()


# ------------------------------------------------------------------ what touches him
func _contact() -> void:
	if contact_n <= 0 or hero == null:
		return
	var dmg: int = int(mv(attack_id).get("damage", 1))
	# R63B begin: the critic's note: hit_hero marks him BEFORE receive(), so a dash's i-frames through a bite made the whole move harmless: with the row
	# ON a touch marks him only when it landed
	# (02:05, reading: with it ON the bite hit the bot 14 times in 8 fights: a dash THROUGH the bite is its counter by design, so its i-frames keep
	# the whole bite harmless as today; the hook stays for a later read: `r63_mark_landed` in data)
	var mk: Array[Hurtbox] = contact_marked.duplicate() if R63BBoss.serpent_on() and bool(R63BBoss.part("serpent").get("r63_mark_landed", false)) else contact_marked
	var hb: Rect2 = Rect2(head + hdir * HEAD_AHEAD - Vector2(33.0, 25.0), Vector2(66.0, 50.0))
	if head.y < floor_y + 6.0 and ForestHazards.hit_hero(get_tree(), hb, self, dmg, head, Vector2(signf(hdir.x) * 140.0, -150.0), mk):
		contact_marked = mk  # row OFF: the same array (today)
		return
	for i: int in mini(contact_n - 1, n_seg):
		var p: Vector2 = seg_pos[i]
		if p.y - seg_r[i] >= floor_y:
			continue
		var r: float = seg_r[i] * 0.82
		if ForestHazards.hit_hero(get_tree(), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), self, dmg, p, Vector2(signf(hero_pos().x - p.x) * 120.0, -150.0), mk):
			contact_marked = mk
			return
	# R63B end


# ------------------------------------------------------------------ its hurt
func _part_hit(info: HitInfo, idx: int) -> bool:
	if state in [&"intro", &"kill", &"spare", &"done"]:
		return false
	if state == &"plea":
		if idx == 0:
			_begin_kill()
		return idx == 0
	if state == &"ignite":
		return true
	if tick < _any_gate:
		return true
	var is_head: bool = idx == 0
	var wound: bool = idx > 0 and has_wound[idx - 1] and wounds_lit
	var mult: float = 1.0
	if is_head:
		mult = float(cfg().get("head_exposed_mult", 1.5)) if exposed else 1.0
	elif not wound:
		mult = float(cfg().get("seg_damage_mult", 0.35))
	if not is_head and not wound:
		if tick < _seg_gate:
			return true  # one swing across several beads counts once
		_seg_gate = tick + int(cfg().get("seg_gate_f", 6))
	var dealt: int = health.take(maxi(1, roundi(float(info.damage) * mult)))
	_any_gate = tick + int(cfg().get("any_gate_f", 8))
	if dealt > 0:
		hits_taken += 1
		last_hit_tick = tick
		# R58B begin: which part flashes (the head or the struck bead)
		_r58b_flash_part = idx
		# R58B end
		if is_head:
			hurt_f = 8
		if HitFeedback.on():
			HitFeedback.apply(get_tree(), self, info, {&"dealt": dealt, &"no_number": true, &"no_flash": not (is_head or wound)})
		if not is_head and not wound:
			FxSpawner.spawn_in(get_tree(), &"hit_spark", info.contact, 1, 0.0)  # the bark takes it with a spark: no shield, no bubble
	if health.hp <= int(cfg().get("plea_hp", 1)) and state != &"plea":
		_begin_plea()
	elif phase == 1 and not phase2_started and hp_ratio() <= float(cfg().get("p2_at", 0.5)) and state != &"ignite":
		_begin_ignite()
	return true


func feedback_flash(tail: int, _gold: bool) -> void:
	flash_f = mini(tail, 2)


func feedback_jitter_target() -> Node2D:
	return null


func hp_ratio() -> float:
	return float(health.hp) / float(maxi(1, health.max_hp))


# ------------------------------------------------------------------ phase 2: the wounds ignite
func _begin_ignite() -> void:
	phase2_started = true
	ForestHazards.clear(get_tree())
	set_state(&"ignite")
	state_f = -1
	ignite_f = 0
	health.invulnerable = true
	contact_n = 0
	exposed = false
	HitFeedback.phase_beat(self)
	R35Combat.boss_moment(self, &"phase")


func _tick_ignite() -> void:
	ignite_f += 1
	mouth_open = true
	wounds_lit = true
	swell = 1.0 if (ignite_f / 6) % 2 == 0 else 0.6
	# it rears where it is (under the floor: it comes up in the middle first)
	var mid: float = (bounds.x + bounds.y) * 0.5
	var top: float = floor_y - 90.0
	if ignite_f < 24:
		_step_to(Vector2(lerpf(head.x, mid, 0.08), under_y()), 6.0)
	elif ignite_f < 44:
		_step_to(Vector2(head.x, top), 6.0)
	else:
		_move(Vector2(head.x + roundf(sin(float(ignite_f) * 0.5) * 1.0), top), Vector2.UP)
	if ignite_f == 44:
		Events.camera_shake.emit(2, 10)
		_ember_burst(36)
	if ignite_f >= int(cfg().get("ignite_f", 96)):
		phase = 2
		health.invulnerable = false
		phase_changed.emit(2)
		swell = 0.0
		set_state(&"idle")
		state_f = -1
		gap_f = 40


# ------------------------------------------------------------------ the end: it lies beaten, the same choice as the Sapheart's
func _begin_plea() -> void:
	ForestHazards.clear(get_tree())
	contact_n = 0
	exposed = false
	swell = 0.0
	_plea_x36 = _pick_plea_x()
	# R61B begin
	if R61Scope.no_choice():
		r61b_no_plea += 1
		_begin_kill()  # Run 61 B (N22, SNOW BOSS > R61 NO CHOICE): no plea at all (no plea state, no drop cue: the choice music never starts): its own death
		return
	# R61B end
	set_state(&"plea")
	state_f = -1
	hold_f = 0
	mouth_open = true
	wounds_lit = false
	GameState.music_cue.emit(&"drop")
	R35Combat.boss_moment(self, &"plea")


# R61B begin
var r61b_no_plea: int = 0  ## tests: plea starts skipped by R61 NO CHOICE
# R61B end


func _pick_plea_x() -> float:
	var hx: float = hero_pos().x
	var mid: float = (bounds.x + bounds.y) * 0.5
	return clamp_x(hx + (200.0 if hx < mid else -200.0))


func plea_spot() -> Vector2:
	if _plea_x36 < 0.0:
		_plea_x36 = _pick_plea_x()
	return Vector2(_plea_x36, floor_y - 22.0)


func _tick_plea() -> void:
	mouth_open = true
	exposed = false
	if tick < r35_still_until:
		return
	# it comes up where it will lie, head low on the floor, the body trailing behind it
	var spot: Vector2 = plea_spot()
	if absf(head.x - spot.x) > 3.0 and head.y > floor_y:
		_step_to(Vector2(spot.x, under_y()), 7.0)
	else:
		_step_to(spot, 3.0)
	if not _laid and head.distance_to(spot) < 4.0:
		_laid = true
		var back: Vector2 = Vector2(1.0 if spot.x < (bounds.x + bounds.y) * 0.5 else -1.0, 0.0)  # the body lies toward the arena's middle
		_reset_trail(spot, back)
	if BossDeath.on() and _laid:
		# Run 45 B: beaten, the head lies low on the floor looking away from its body, jaw shut (the old plea left it pointing straight up: "it stays up")
		face(Vector2(-1.0 if spot.x < (bounds.x + bounds.y) * 0.5 else 1.0, 0.32))
	if hero == null:
		return
	hold_f = BossChoice.spare_tick(hero, head, hold_f, cfg())
	if BossChoice.spared(hold_f, cfg()):
		_begin_spare()


func _begin_kill() -> void:
	if hero != null and absf(plea_spot().x - hero.global_position.x) < 92.0:
		_plea_x36 = _pick_plea_x()
	set_state(&"kill")
	state_f = -1
	result = &"killed"
	for hb: Hurtbox in parts:
		hb.enabled = false
	# R63B begin: B6 the last blow (20 ticks of hit-stop, the 2x smash, the ichor rain, then G's card): row OFF makes nothing
	R63BKillBeat.play(self, &"forest")
	# R63B end
	ForestHazards.clear(get_tree())
	_kill_i = n_seg
	GameState.music_cue.emit(&"killed")
	if BossDeath.on():
		_kill_fx = -1.0 if hdir.x < 0.0 else 1.0  # the side its head faces, kept for the whole collapse
		_death = BossDeath.begin(self, &"rot_serpent", hero)  # Run 45 B: freeze, every shot gone, the hero safe, a heavy shake + a light flash
		_death.control_returned.connect(_death_over)
	else:
		Events.camera_shake.emit(3, 16)


## Run 45 B: the drawn collapse (the death's poses on their ticks): 0 it rears back, jaw gaping, the beads going dark tail first; 1 the head droops, the face slack; 2 it lies
## down in the floor, every light out; then the dither eats it from the floor up into Ichor. The idle drawing is never shown again.
func _tick_kill_serpent() -> void:
	_death.tick()
	var spot: Vector2 = plea_spot()
	var pz: int = _death.pose_index()
	mouth_open = pz == 0
	# the head TURNS on its neck (the body lies flat behind it and never stands: a rise would fold the recorded path on itself and leave a stack of beads): 0 it throws its head
	# up and back, 1 it droops, 2 it rests on the stone, jaw slack
	var fx: float = _kill_fx
	match pz:
		0:
			_step_to(spot + Vector2(0.0, -10.0), 2.0)
			face(Vector2(fx * 0.45, -0.89))
		1:
			_step_to(spot + Vector2(0.0, -2.0), 1.5)
			face(Vector2(fx * 0.8, 0.6))
		_:
			_step_to(spot + Vector2(0.0, 6.0), 0.8)
			face(Vector2(fx * 0.97, 0.26))
	if state_f % 4 == 0 and _kill_i >= 0:
		_kill_i -= 1
		if _kill_i >= 0:
			dead[_kill_i] = true
			FxSpawner.spawn_in(get_tree(), &"hit_spark", seg_pos[_kill_i].round(), 1, 0.0)  # a bead gives up: a burst of bark
			for _k: int in 5:
				embers.append({"p": seg_pos[_kill_i] + Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 4.0)), "v": Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-1.1, -0.2)), "life": rng.randi_range(18, 34)})
	if pz >= 1 and _kill_i >= 0 and state_f % 2 == 0:  # nothing wound-lit survives the second pose
		for i: int in n_seg:
			dead[i] = true
		_kill_i = -1
	# R58B begin: R58 BOSS STANDARD: the drawn death leaves a HUSK that stays on the floor (the dead face, the body laid flat and cold): no dissolve into Ichor
	if not r58b_on():
		_death.apply_dissolve(self, floor_y, 132.0)
	if _death.gone:
		visible = r58b_on()
		set_state(&"done")
	# R58B end


## Segment by segment, tail first: a bead's wound goes dark (its light dies), the last is the head's eye.
func _tick_kill() -> void:
	if _death != null:
		_tick_kill_serpent()
		return
	mouth_open = true
	var spot: Vector2 = plea_spot()
	_step_to(spot, 3.0)
	if state_f % 7 == 0 and _kill_i >= 0:
		_kill_i -= 1
		if _kill_i >= 0:
			dead[_kill_i] = true
			FxSpawner.spawn_in(get_tree(), &"hit_spark", seg_pos[_kill_i].round(), 1, 0.0)  # a bead gives up: a burst of bark
			for _k: int in 6:
				embers.append({"p": seg_pos[_kill_i] + Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 4.0)), "v": Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-1.1, -0.2)), "life": rng.randi_range(18, 34)})
			if _kill_i % 3 == 0:
				Events.camera_shake.emit(1, 4)
	if state_f == 24:
		GameState.record_sapheart(&"killed")
		fight_over.emit(&"killed")
		Events.boss_defeated.emit(self, &"killed")
	if state_f >= 170:
		set_state(&"done")


func _begin_spare() -> void:
	set_state(&"spare")
	state_f = -1
	result = &"spared"
	for hb: Hurtbox in parts:
		hb.enabled = false
	ForestHazards.clear(get_tree())
	GameState.record_sapheart(&"spared")
	GameState.music_cue.emit(&"spared")
	_fx_once(&"r29f_spare_bloom", head + Vector2(0.0, -10.0), 1, true)


func _tick_spare() -> void:
	mouth_open = false
	_spare_t = minf(1.0, float(state_f) / 90.0)
	if state_f > 40:
		_step_to(Vector2(head.x, under_y()), 1.5)
	if state_f == 90:
		fight_over.emit(&"spared")
		Events.boss_defeated.emit(self, &"spared")
	if state_f >= 150:
		set_state(&"done")


func set_done(res: StringName) -> void:
	result = res
	started = false
	for hb: Hurtbox in parts:
		hb.enabled = false
	set_state(&"done")
	if res == &"killed":
		_plea_x36 = (bounds.x + bounds.y) * 0.5 + 120.0
		var spot: Vector2 = plea_spot()
		_reset_trail(spot, Vector2.LEFT)
		_laid = true
		mouth_open = true
		for i: int in n_seg:
			dead[i] = true
		_kill_i = -1
		if BossDeath.on():
			# R58B begin: with R58 BOSS STANDARD its husk lies where it died (was `visible = false`: it dissolved into Ichor; the arena empty on re-entry)
			visible = r58b_on()
			# R58B end
	else:
		_spare_t = 1.0
		_reset_trail(Vector2(rest.x, under_y()), Vector2.LEFT)
	_place()


# ------------------------------------------------------------------ placing: beads on the path, hurtboxes, lights
func _place() -> void:
	global_position = Vector2(roundf(head.x), roundf(minf(head.y, floor_y - 40.0)))
	for i: int in n_seg:
		seg_pos[i] = at_back(seg_d[i])
	var started_now: bool = started and state not in [&"kill", &"spare", &"done"]
	var hp0: Hurtbox = parts[0]
	var hc: Vector2 = head + hdir * HEAD_AHEAD
	hp0.global_position = hc.round()
	hp0.rect = Rect2(-33.0, -25.0, 66.0, 50.0)
	hp0.enabled = started_now and head.y < floor_y + 6.0
	for i: int in n_seg:
		var hb: Hurtbox = parts[i + 1]
		var r: float = seg_r[i] * 0.85
		hb.global_position = seg_pos[i].round()
		hb.rect = Rect2(-r, -r, r * 2.0, r * 2.0)
		hb.enabled = started_now and seg_pos[i].y - seg_r[i] < floor_y - 2.0
	if state == &"plea":
		hp0.enabled = true
	# lights: the eye, and every wound
	var eye_e: float = 0.0 if (state in [&"kill", &"done"] or dead[0]) else (0.7 if mouth_open else 0.5)
	if head.y > floor_y + 20.0:
		eye_e = 0.0
	elif BossDeath.on() and state in [&"plea", &"spare"]:
		eye_e = 0.12  # Run 45 B: beaten, the eye a dying coal
	glows[0].global_position = (head + hdir * (HEAD_AHEAD + 6.0)).round()
	glows[0].set(&"light_energy", eye_e)
	glows[0].set(&"light_color", Color(1.0, 0.55, 0.25))
	for i: int in n_seg:
		var gl: Node2D = glows[i + 1]
		gl.global_position = seg_pos[i].round()
		var e: float = 0.0
		if has_wound[i] and not dead[i] and seg_pos[i].y < floor_y + 4.0:
			e = (0.55 + 0.45 * swell) if wounds_lit else 0.14
		gl.set(&"light_energy", e)
		gl.set(&"light_color", Color(1.0, 0.3, 0.2))
	if tube_on():
		if _tube == null:
			_tube = SerpentTube.make(self)
			add_child(_tube)
		_tube.refresh()
	elif _tube != null:
		_tube.queue_free()
		_tube = null
	queue_redraw()


# ------------------------------------------------------------------ drawing
func head_column() -> int:
	var left: bool = hdir.x < 0.0
	var ang: float = rad_to_deg(atan2(hdir.y, absf(hdir.x)))
	var k: int = clampi(roundi((ang + 90.0) / 15.0), 0, N_ANG - 1)
	return (N_ANG if left else 0) + k


func head_row() -> int:
	if hurt_f > 0 or (state in [&"kill", &"done"] and dead[0]):
		return 2
	return 1 if mouth_open else 0


## Run 45 B (F2 R45 BOSS DEATH): which face the head wears, [sheet, row]: sheet 0 = heads.png (closed / open / hurt), sheet 1 = heads_death.png (beaten / slack / dead / the hurt
## recoil: the kept face with its glow put out and the round neck cross-section cut away, so a rearing head shows no banded disc, tools/r45b/serpent_death_heads.py). The plea and the spared exit are BEATEN (jaw shut, eye dim: never the grin); the kill is the hurt face,
## then slack, then dead. OFF = Run 44's choice.
func face_row() -> Vector2i:
	if BossDeath.on() and art_tex("heads_death.png") != null:
		if state == &"plea" or state == &"spare":
			return Vector2i(1, 0)
		if state == &"kill" and _death != null:
			var pz: int = _death.pose_index()
			return Vector2i(1, 3) if pz == 0 else Vector2i(1, 1 if pz == 1 else 2)  # row 3 = the hurt face, its neck disc cut
		if state == &"done" and result == &"killed":
			return Vector2i(1, 2)
	return Vector2i(0, head_row())


func _draw() -> void:
	_draw_body()


func _draw_body() -> void:
	var gp: Vector2 = global_position
	var fl: float = floor_y
	# a travelling worm shows a mound of dust on the floor above it
	if is_under() and started and state in [&"idle", &"attack"] and not (attack_id == &"spears"):
		_draw_mound(Vector2(head.x, fl) - gp)
	# the cracks of the moves that open the floor
	if state == &"attack":
		var j: Dictionary = mv(attack_id)
		if attack_id == &"erupt" and sub == 2:
			_draw_mark(mark_x, sub_f, int(j.get("tell_f", 44)), gp)
		elif attack_id == &"arch" and sub == 2:
			_draw_mark(mark_x, sub_f, int(j.get("tell_f", 44)), gp)
			_draw_mark(mark_x2, sub_f, int(j.get("tell_f", 44)), gp)
		elif attack_id == &"lunge" and sub == 3:
			_draw_line(gp, int(j.get("colour_f", 8)))
	if state == &"intro":
		for b: int in beat_at:
			if state_f >= b and state_f < b + 7:
				_draw_mark(rest.x, 24, 30, gp)
	var tint: Color = Color(1.7, 1.7, 1.7, 1.0) if flash_f > 0 else Color.WHITE
	if _spare_t > 0.0:
		tint = Color.WHITE.lerp(Color(0.72, 0.95, 0.95, 1.0), _spare_t)
	# the beads, tail first (Run 44's body; the new one is the tube node behind this drawing)
	for k: int in (0 if _tube != null else n_seg):
		var i: int = n_seg - 1 - k
		var size: int = int(seg_r[i] * 2.0)
		var t: Texture2D = art_tex("seg%d.png" % size)
		if t == null:
			continue
		var p: Vector2 = seg_pos[i].round()
		var top: float = p.y - float(size) * 0.5
		var vis_h: float = minf(float(size), fl - top)
		if vis_h <= 0.0:
			continue
		var frame: int = 0
		if has_wound[i]:
			frame = 2 if (dead[i] or not wounds_lit) else 1
		var col: Color = tint
		if has_wound[i] and frame == 1:
			var pulse: float = 1.0 + 0.35 * swell + (0.12 if (tick / 6) % 2 == 0 else 0.0)
			col = Color(pulse, pulse * 0.92, pulse * 0.9, 1.0) * tint
		draw_texture_rect_region(t, Rect2(Vector2(p.x - float(size) * 0.5, top) - gp, Vector2(float(size), vis_h)), Rect2(float(frame * size), 0.0, float(size), vis_h), col)
	for e: Dictionary in embers:
		var ep: Vector2 = (e["p"] as Vector2).round() - gp
		var lf: int = int(e["life"])
		var ec: Color = Color("f2a93b") if lf > 18 else (Color("e0314a") if lf > 9 else Color("5a1e2e"))
		draw_rect(Rect2(ep, Vector2(1, 2) if lf > 9 else Vector2(1, 1)), ec)
	# the head
	var face: Vector2i = face_row()
	# R58B begin: the head on its rig (BOSSES > R58 BOSS STANDARD): the drawn wind-up, strike, window, recover and hurt rows; the breach at a crack
	if face.x == 0 and r58b_on():
		_r58b_draw_breach(gp, fl)
		_r58b_draw_head(gp, fl, tint)
		return
	# R58B end
	var ht: Texture2D = art_tex("heads_death.png" if face.x == 1 else "heads.png")
	if ht != null:
		var hp: Vector2 = head.round()
		var top_h: float = hp.y - float(CELL) * 0.5
		var vis: float = minf(float(CELL), fl - top_h)
		if vis > 0.0:
			var col_i: int = head_column()
			draw_texture_rect_region(ht, Rect2(Vector2(hp.x - float(CELL) * 0.5, top_h) - gp, Vector2(float(CELL), vis)), Rect2(float(col_i * CELL), float(face.y * CELL), float(CELL), vis), tint)


func _draw_mound(at: Vector2) -> void:
	var c_hi: Color = Color("75646f")
	var c_lo: Color = Color("383345")
	var w: int = 22 + (tick / 3) % 3 * 2
	draw_rect(Rect2(at + Vector2(-w / 2, -2), Vector2(w, 2)), c_lo)
	draw_rect(Rect2(at + Vector2(-w / 2 + 4, -4), Vector2(w - 8, 2)), c_hi)
	draw_rect(Rect2(at + Vector2(-3 + (tick / 4) % 5 - 2, -6), Vector2(3, 2)), c_hi)


func _draw_mark(x: float, f: int, tell: int, gp: Vector2) -> void:
	var hot: bool = f >= tell - 12
	var dim: bool = f < 8
	var half: int = 8 + mini(10, f / 3)
	var a: Vector2 = Vector2(x, floor_y) - gp
	draw_rect(Rect2(a + Vector2(-half - 3, 0), Vector2(half * 2 + 6, 1)), ForestHazards.RED_LO)
	ForestHazards.draw_crack(self, x - gp.x - float(half), x - gp.x + float(half), floor_y - gp.y, int(x) % 7, hot and not dim)
	if hot:
		draw_rect(Rect2(a + Vector2(-2, -3), Vector2(4, 1)), ForestHazards.RED_HOT)


func _draw_line(gp: Vector2, colour_f: int) -> void:
	if sub_f < colour_f:
		return
	var from: Vector2 = head + hdir * HEAD_AHEAD
	var reach: float = float(mv(&"lunge").get("reach", 440.0))
	var hot: bool = line_locked
	var d: Vector2 = line_dir
	var n: int = int(reach)
	for k: int in range(10, n, 1):
		var p: Vector2 = (from + d * float(k)).round() - gp
		var body: Color = ForestHazards.RED_HOT if hot else ForestHazards.RED_MID
		if k % 9 > 5 and not hot:
			continue
		draw_rect(Rect2(p, Vector2(2, 2)), body)
		draw_rect(Rect2(p + Vector2(-1, -1), Vector2(4, 4)), ForestHazards.RED_LO if k % 2 == 0 else Color(0, 0, 0, 0))
# R54 begin


## Run 54 lane B (B5): the boss bar's mark at its own phase line (rot_serpent.json p2_at: the ignite at 0.5).
static func r54_phase_lines() -> Array:
	return [float(cfg().get("p2_at", 0.5))]

# R54 end
# R58B begin


## Run 58 lane B (item 2, docs/goal58/BOSS_STD.md section 1 v2): the Rot Serpent's head on a rig, behind BOSSES > R58 BOSS STANDARD (R58Scope.boss_std()).
## OFF draws today's heads.png exactly (r58b_on() false: none of this runs). Nothing here moves a path, a hurtbox, a tick or a number: it chooses
## which DRAWING shows (data/bosses/r58_serpent_head.json rows of assets/bosses/r36_serpent/r58_heads.png, tools/r58b/serpent58.py) and how the
## tube is shaded (serpent_tube.gd's r58 uniforms).
const R58B_HEAD_DATA: String = "res://data/bosses/r58_serpent_head.json"
const R58B_HYST_DEG: float = 10.5  ## the angle column changes only 3 deg past the midpoint (the review's #12: no pop at each 15 deg)
static var _r58b_hd: Dictionary = {}
static var _r58b_tex: Texture2D = null
var _r58b_col: int = -1
var _r58b_flash_part: int = -1  ## the struck part of the last blow: 0 the head, 1 + i bead i


static func r58b_data() -> Dictionary:
	if _r58b_hd.is_empty() and FileAccess.file_exists(R58B_HEAD_DATA):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(R58B_HEAD_DATA))
		_r58b_hd = v as Dictionary if v is Dictionary else {}
	return _r58b_hd


## The atlas loaded with the boss (its _ready), not on its first draw mid-fight.
func _r58b_warm() -> void:
	if r58b_on():
		queue_redraw()


static func r58b_on() -> bool:
	if not R58Scope.boss_std():
		return false
	if _r58b_tex == null:
		var path: String = String(r58b_data().get("sheet", ""))
		if path != "" and ResourceLoader.exists(path):
			_r58b_tex = load(path) as Texture2D
	return _r58b_tex != null


func _r58b_rows(pose: String) -> Array:
	return ((r58b_data().get("rows", {}) as Dictionary).get(pose, [0]) as Array)


func _r58b_pick(pose: String, i: int) -> int:
	var rows: Array = _r58b_rows(pose)
	return int(rows[clampi(i, 0, rows.size() - 1)])


## 0..1 through the running move's tell (the wind-up), -1 outside one. The same sub-states and ticks the moves already count.
func r58b_tell() -> float:
	if state != &"attack":
		return -1.0
	var tell: float = float(maxi(1, int(mv(attack_id).get("tell_f", 40))))
	match attack_id:
		&"lunge", &"burst", &"root_lance", &"seed_spray":
			if sub == 3:
				return clampf(float(sub_f) / tell, 0.0, 1.0)
		&"erupt", &"arch", &"spears":
			if sub == 2:
				return clampf(float(sub_f) / tell, 0.0, 1.0)
	return -1.0


## The head's drawing now (a row of the sheet): every hold <= 12 ticks (the wind-up is stretched over its own tell: 40-54 ticks / 5 drawings).
func r58b_head_row() -> int:
	if state == &"intro":  # the entrance's breach: the rise winds up, the hang roars (strike / window), the way down recovers
		var short: bool = intro_f < 200
		var tt: int = state_f - roundi(float(cfg().get("entrance_at", 160)) * (0.72 if short else 1.0))
		var ri: int = 14 if short else 20
		var ha: int = ri + (27 if short else 38)
		var dn: int = ha + (19 if short else 26)
		if tt >= 0 and tt < ri:
			return _r58b_pick("windup", tt * 5 / ri)
		if tt >= ri and tt < ha:
			return _r58b_pick("strike", (tt / 6) % 2) if tt < ri + 12 else _r58b_pick("window", (tt / 8) % 2)
		if tt >= ha and tt < dn:
			return _r58b_pick("recover", mini(2, (tt - ha) * 3 / maxi(1, dn - ha)))
	if hurt_f > 0:
		return _r58b_pick("hurt", (8 - hurt_f) / 4)
	if state == &"ignite":
		if ignite_f < 44:
			return _r58b_pick("windup", ignite_f * 5 / 44)
		return _r58b_pick("strike", (ignite_f / 6) % 2)  # the roar
	if state == &"attack":
		var p: float = r58b_tell()
		if p >= 0.0 and attack_id in [&"lunge", &"burst", &"root_lance", &"seed_spray"]:
			return _r58b_pick("windup", mini(4, int(p * 5.0)))
		match attack_id:
			&"lunge":
				if sub == 4:
					return _r58b_pick("strike", (sub_f / 6) % 2)
				if sub == 5:
					return _r58b_pick("window", (sub_f / 8) % 2)
				if sub == 6:
					return _r58b_pick("recover", mini(2, sub_f * 3 / 34))
			&"burst", &"root_lance", &"seed_spray":
				if sub == 4:
					return _r58b_pick("strike", sub_f / 6) if sub_f < 12 else _r58b_pick("window", (sub_f / 8) % 2)
				if sub == 5:
					return _r58b_pick("recover", mini(2, sub_f * 3 / 28))
			&"erupt":
				if sub == 3:
					# R63B begin: Run 62 H's strike_2 (r62next_h a476c55fa, taken by lane B): the breach plays smear -> maw -> thrown back instead of a
					# 6-tick flicker; which drawing only (no tick, no hurtbox); the atlas's old cells are identical, so the row OFF draws today's
					if R63BBoss.serpent_on():
						return _r58b_pick("strike", 1 if sub_f < 6 else (0 if sub_f < 14 else 2))
					# R63B end
					return _r58b_pick("strike", (sub_f / 6) % 2)
				if sub == 4:
					return _r58b_pick("window", (sub_f / 8) % 2)
				if sub == 5:
					return _r58b_pick("recover", mini(2, sub_f * 3 / 28))
			&"arch":
				if sub == 3:
					return _r58b_pick("strike", (sub_f / 6) % 2)
				if sub == 4:
					return _r58b_pick("recover", mini(2, sub_f * 3 / 20))
	return _r58b_pick("idle", (tick / 8) % 2)


## The angle column with hysteresis (13 columns, -90..+90 deg facing right; left = the same cell flipped).
func r58b_column() -> int:
	var ang: float = rad_to_deg(atan2(hdir.y, absf(hdir.x)))
	var target: int = clampi(roundi((ang + 90.0) / 15.0), 0, N_ANG - 1)
	if _r58b_col < 0 or absf(ang - (-90.0 + 15.0 * float(_r58b_col))) > R58B_HYST_DEG:
		_r58b_col = target
	return _r58b_col


func _r58b_draw_head(gp: Vector2, fl: float, tint: Color) -> void:
	if tick < 4:  # the atlas's first draw in the room's first ticks (its empty bottom-right pixel, under the floor), never on the breach mid-entrance
		var tsz: Vector2 = _r58b_tex.get_size()
		draw_texture_rect_region(_r58b_tex, Rect2(Vector2(0.0, fl + 60.0) - gp, Vector2.ONE), Rect2(tsz - Vector2.ONE, Vector2.ONE))
	var hp: Vector2 = head.round()
	var top_h: float = hp.y - float(CELL) * 0.5
	var vis: float = minf(float(CELL), fl - top_h)
	if vis <= 0.0:
		return
	var col: Color = tint
	if flash_f > 0:
		col = Color(2.6, 2.6, 2.6, 1.0) if _r58b_flash_part == 0 else Color.WHITE  # only the struck part flashes, brighter than today's 1.7 on a dark head
	# the packed atlas (tools/r58b/serpent58.py --pack): the cell's opaque box [x, y, w, h, ox, oy]; the floor clips it
	var pk: Array = (r58b_data().get("packed", {}) as Dictionary).get("%d_%d" % [r58b_head_row(), r58b_column()], []) as Array
	if pk.size() < 6:
		return
	var oy: float = float(pk[5])
	var vh: float = minf(float(pk[3]), fl - (top_h + oy))
	if vh <= 0.0:
		return
	var src: Rect2 = Rect2(float(pk[0]), float(pk[1]), float(pk[2]), vh)
	var dst: Rect2 = Rect2(Vector2(hp.x - float(CELL) * 0.5 + float(pk[4]), top_h + oy) - gp, Vector2(float(pk[2]), vh))
	if hdir.x < 0.0:
		draw_set_transform(Vector2(2.0 * (hp.x - gp.x), 0.0), 0.0, Vector2(-1.0, 1.0))  # flip_h about the head's x (whole pixels: no scale but the mirror)
		draw_texture_rect_region(_r58b_tex, dst, src, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_texture_rect_region(_r58b_tex, dst, src, col)


## The breach's drawing (erupt and arch, their tell under the floor): the wind-up rows over the tell; -1 when no breach shows.
func r58b_breach_row() -> int:
	var p: float = r58b_tell()
	if p < 0.0 or not (attack_id in [&"erupt", &"arch"]):
		return -1
	return _r58b_pick("windup", mini(4, int(p * 5.0)))


## The review's #1: erupt and arch wind up UNDER the floor for 44 ticks: the tell is drawn ON the walk line at the crack: the snout and the crest break the
## floor, rising 2 -> 10 px over the tell in its own wind-up drawings (5, <= 9 ticks each), at the same mark position and ticks.
func _r58b_draw_breach(gp: Vector2, fl: float) -> void:
	if state != &"attack" or not (attack_id in [&"erupt", &"arch"]) or sub != 2:
		return
	var p: float = r58b_tell()
	if p < 0.0:
		return
	var k: int = mini(4, int(p * 5.0))
	var row: int = r58b_breach_row()
	var pk: Array = (r58b_data().get("packed", {}) as Dictionary).get("%d_0" % row, []) as Array  # column 0: the head pointing straight up
	if pk.size() < 6:
		return
	var h: float = minf(2.0 + 2.0 * float(k), float(pk[3]))
	var xs: Array[float] = [mark_x]
	if attack_id == &"arch":
		xs.append(mark_x2)
	for x: float in xs:
		var src: Rect2 = Rect2(float(pk[0]), float(pk[1]), float(pk[2]), h)  # its top h px: the snout and the crest breaking the floor
		draw_texture_rect_region(_r58b_tex, Rect2(Vector2(roundf(x) - float(CELL) * 0.5 + float(pk[4]), fl - h) - gp, Vector2(float(pk[2]), h)), src)
# R58B end
