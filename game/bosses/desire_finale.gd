class_name DesireFinale
extends Desire
## Run 13 lane A: Desire in her finale (docs/design/FINALE.md): three stages, each with its own space and its own health, each ended by the verb it tested.
##   Chamber (phase 1)  behind the shield: any parry cracks it; Three Gifts; at 0 health the Last Gift repeats until it is parried.
##   Ledge   (phase 2)  in the air: dive-bomb, columns, sunburst, feathers, wing sweep, gale; the floor crumbles at her health shares; at 0 she lands at the cliff edge
##                      and offers a hook point on her chest. Left alone 8 s she dive-bombs and offers it again.
##   Fall    (phase 3)  shard ring, debris throw, wing slash, sky lance, grab and clash. Her health is the depth. Below 25% the attacks thin; below 10% she is spent.
## The room (rooms/finale/finale.gd) owns the transitions; this script owns her. The old arena still runs the plain Desire, untouched.
## Colour law: her halo and wings are ivory and wine; the halo goes gold only during a gold tell. Red means dodge.

signal last_gift_parried()
signal last_gift_tell(on: bool)  ## the room dims while the Last Gift gathers
signal ledge_ended()  ## her ledge health is gone: she is on her way to the cliff edge
signal crumble(share: float)  ## the ledge floor loses a section
signal half_way()  ## ledge at 50%: lightning
signal gale(dir: int, frames: int)
signal spent()  ## below 10%: she has stopped fighting
signal clashed()
signal phase_over(at_stage: StringName)  ## Run 19 A: 0 HP in any phase: everything is cleared; the room starts the next cutscene within END LEAD (<= 0.6 s)

const GIFTS: Array[StringName] = [&"gift1", &"gift2", &"gift3"]
const PIECES_PNG: String = "res://assets/approved/bosses/desire/pieces.png"
const PIECE_CELL: int = 96
const CHEST: Vector2 = Vector2(0.0, -52.0)

var stage: StringName = &"chamber"
var chest_ring: FinaleRing = FinaleRing.new()
var box: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)
var field: FallDebrisField = null
var ledge_floor_x: Callable = Callable()  ## (x) -> the nearest x that still has floor
var cliff_x: float = 0.0

var last_gift_on: bool = false
var gift_parries: int = 0
var gifts_healed: int = 0
var last_gifts: int = 0
var cracked_on: bool = false
var cracked_f: int = 0
var open_left: int = 0
var clashes: int = 0
var shards: Array[DesireFinaleHazards.Shard] = []
var gale_left: int = 0
var gale_dir: int = 1
var hook_on_f: int = 0
var fall_ranged_hits: int = 0
var fall_melee_hits: int = 0

var _fall_side: int = 1
var _side_f: int = 0
var _shard_i: int = 0
var _crumble_done: Array[float] = []
var _half_done: bool = false
var _dive_x: float = 0.0
var _rush_on: bool = false
var _sweep_at: int = -1
var _stagger_x: float = 0.0
var _since_crumble: int = 0
var calamity: bool = false  ## after transition 2: the broken form (lane B's clips) with her halo shards and wing pieces loose around her
var pieces: Node2D = Node2D.new()
var _halo: Array[Sprite2D] = []
var _wings: Array[Sprite2D] = []
## Run 15 A (docs/design/DESIRE_FIGHT.md): the parry reward and the sound hooks
const FTAB: String = "FINALE"
const RAKE_GAP: float = 58.0  ## px between its feet and his in the Rake and the Backhand: about 30 px of air between the two drawings
const BODY_GAP: float = 56.0  ## Run 16 A: when a blow is over its feet are at least this far from him (30 px of gap past the 26 px its drawing reaches toward him: at 30 he still stood in its arms on the Stoop's strip)
const DANGER: Color = Color(1.6, 0.28, 0.62, 1.0)  ## Run 16 A: the one danger colour (crimson-magenta, lifted over 1 so the 2D glow catches it)
var parry_streak: int = 0  ## parries in a row since he was last hit (3 = +1 HP, then 0)
var streak_heals: int = 0
var parry_opens: int = 0  ## parried gold blows that opened her
var parry_open_on: bool = false  ## the current "open" came from a parry (she takes the punish share)
var hooks: Array[StringName] = []  ## the sound hooks she asked for, oldest first (tests read it; nothing plays until GG picks)
var gifts_forced: bool = false  ## the Chamber's Three Gifts set-piece has been played at its health share (Run 15 A)
var shard_locks: int = 0  ## Run 16 A (the Fall on the brain, tests): shards whose aim has been fixed
var shard_launches: int = 0
var hurl_crack_tick: int = -1
var hurl_lock_tick: int = -1
var hurl_release_tick: int = -1
var hurl_v: Vector2i = Vector2i.ZERO
var lances: int = 0
var _glow_low: bool = false  ## her glow layer is at plain colour (no bloom) while she reels, kneels or tumbles
var _rest_glow_was: Color = Color.WHITE
var reach_glide_end_f: int = -1  ## the tick her Palm Reach glide stopped (tests: the read comes before the palm)
## Run 16 A (docs/design/DESIRE_FIGHT.md v2): the brain and the moves contract (data/bosses/desire_moves.json). Desire is "it".
var brain: DesireBrain = DesireBrain.new()
var phase_over_on: bool = false  ## Run 19 A: the phase's health is gone; nothing fights until the next stage starts
var phase_over_tick: int = -1  ## the physics frame it happened (the stress test's clock)
var phase_over_stage: StringName = &""
var tall: DesireTall = null
var sky: DesireSky = null  ## Run 18 A: phase 3, the winged monster circling him in the Fall (game/bosses/desire_sky.gd); state &"sky"
var crawl: DesireCrawl = null  ## Run 18 A: phase 2, the monster crawling the Cloister (game/bosses/desire_crawl.gd); runs while state is &"crawl"  ## Run 18 A: phase 1, the tall upright form (game/bosses/desire_tall.gd); runs while state is &"tall"
var move_id: StringName = &""  ## the contract move running now (&"" while a Run 15 attack runs or nothing does)
var mv: Dictionary = {}  ## that move's resolved numbers (DesireMoves.resolve)
var punish_on: bool = false  ## inside a move's punish window: it is open (the read, the punish share, Events.boss_punish)
var tell_log: Array[Dictionary] = []  ## every tell it started: {move, dx, framed, tick} (tests F8, the bots)
var lunge_to: float = 0.0  ## where the Snatch lands, fixed at its aim lock
var veils: int = 0
var stage_n: int = -1  ## the arena stage it last announced in this phase (Events.boss_stage_changed)
var _mv_map: PackedInt32Array = PackedInt32Array()
var _lunge_step: float = 0.0
var _swoop_y: float = 0.0  ## the height of the swoop now flying, fixed at its lock
var _swoop_from: float = 0.0
var _swoop_mid: float = 0.0
var _swoop_to: float = 0.0
var _starve_screamed: bool = false
var _lunge_pull: float = 0.0  ## px a tick it pulls back over the Snatch's first 12 ticks when it starts too close
var _veil_x: float = 0.0
var _hazard_wait: int = 0
var _place_blocked: bool = false  ## a wall stopped it on the way to its start spot (it veils instead)
var _gap_after_turn: int = 0  ## the wait the brain asked for, kept while it turns round to him
var _setpiece_breath: bool = false
var _volley_live: Array[Dictionary] = []  ## the Volley's feathers still on their way down from its wing tips to their lanes
var _hopped: bool = false  ## it has hopped back once to make room for the move it has planned
var _stage_break_due: bool = false  ## its health crossed a stage line: it screams at the next idle
var _flinch_f: int = 0  ## ticks of its hit reaction left
var feast_parries: int = 0
var starved: bool = false  ## Starving (the Hall's desperation move) has been played
var _feast_total: int = 3  ## swoops in the Feast now running (5 when it is Starving)
var grasp_spots: Array[float] = []  ## where the last Grasp burst (tests)
var volley_shots: int = 0
var cloister_marks: int = 0  ## floor marks the Cloister's moves have shown (tests)
var rain_feathers: int = 0
var clutch_throws: int = 0
var shed_spots: Array[float] = []
var tempest_lines: int = 0


func _ready() -> void:
	DesireHazards.red_sheets = true
	DesireMoves.finale_on = true
	super()
	DesireFinale.register_finale_f2()
	DesireTall.register_f2()
	DesireShot.register_f2()
	DesireCrawl.register_f2()
	DesireSky.register_f2()
	sky = DesireSky.new(self)
	tall = DesireTall.new(self)
	crawl = DesireCrawl.new(self)
	var pn: PushLast = PushLast.new()
	pn.name = "PushLast"
	add_child(pn)
	DesireBrain.register_f2()
	DesireMoves.register_moves_f2()
	brain.rng = rng
	brain.begin_phase(&"chamber")
	fight_started.connect(func() -> void: Events.boss_intro.emit(self, String(DesireMoves.data().get("name", "DESIRE"))))
	if Bridge.playing and Bridge.tape.has("desire_moves"):  # a capture tape: these moves, one after another
		for q: Variant in (Bridge.tape["desire_moves"] as Array):
			forced_queue.append(StringName(String(q)))
	director.register_f2(DesireMoves.TAB, &"desire_finale", DesireMoves.finale_director_table())
	runner.has_anim_cb = _has_anim_pose  # lane B's clips (three_gifts is one drawn chain cut into three moves), and Run 15's "pose:<attack>" chains
	runner.tickmap_cb = _tickmap_pose
	visual.set_tell(&"")
	_build_pieces()
	chest_ring.name = "ChestRing"
	chest_ring.position = CHEST
	chest_ring.anchor_radius = 18.0
	chest_ring.visible = false
	add_child(chest_ring)
	_set_stage_hp(&"chamber")


static func register_finale_f2() -> void:
	if F2Tunables.has(&"finale_chamber_hp"):
		return
	var f: Dictionary = DesireMoves.finale_json()
	F2Tunables.add_number(DesireMoves.TAB, &"finale_chamber_hp", "FINALE CHAMBER HP", "her health in the chamber (about 3 shield windows)", 20.0, 800.0, 10.0, float(f.get("chamber_hp", 150)))
	F2Tunables.add_number(DesireMoves.TAB, &"finale_ledge_hp", "FINALE LEDGE HP", "her health on the ledge", 20.0, 800.0, 10.0, float(f.get("ledge_hp", 180)))
	F2Tunables.add_number(DesireMoves.TAB, &"finale_fall_hp", "FINALE FALL HP", "her health in the fall: the depth runs with it", 20.0, 800.0, 10.0, float(f.get("fall_hp", 220)))
	var pr: Dictionary = f.get("parry", {}) as Dictionary
	F2Tunables.add_number(FTAB, &"finale_parry_open_f", "PARRY OPENS HER (ticks)", "Run 15: a parried gold blow staggers her this long: she does nothing and every hit lands", 0.0, 240.0, 6.0, float(pr.get("open_f", 90)))
	F2Tunables.add_number(FTAB, &"finale_parry_punish_pct", "OPEN PUNISH %", "Run 15: your damage while she is open (a parry, a clash, a stagger; 100 = normal)", 100.0, 250.0, 5.0, float(pr.get("punish_pct", 150)))
	F2Tunables.add_number(FTAB, &"finale_parry_streak", "PARRY STREAK", "Run 15: parries in a row (no hit taken between) that heal you", 0.0, 6.0, 1.0, float(pr.get("streak", 3)))
	F2Tunables.add_number(FTAB, &"finale_streak_heal", "STREAK HEAL (HP)", "Run 15: what a full parry streak heals (0 = off)", 0.0, 3.0, 1.0, float(pr.get("streak_heal", 1)))
	F2Tunables.add_number(FTAB, &"r19_shots_pct", "SHOTS ON IT % (R19)", "Run 19 (brief): your bolts, arrows and beams on Desire's three forms (the parry, the graze and the punish reward close play)", 10.0, 100.0, 5.0, 50.0)
	F2Tunables.add_number(FTAB, &"r19_sky_blade_pct", "SKY: BLADE % (R19)", "Run 19: your melee blows on the winged form in the Fall (it is in reach only in its punish windows)", 100.0, 250.0, 10.0, 170.0)
	F2Tunables.add_toggle(FTAB, &"r19_instant_end", "INSTANT PHASE END (R19)", "Run 19 (GG: 'killing it doesn't go straight to the next cutscene'): 0 health in any phase ends it at once (a short final-blow freeze, then the next cutscene within 0.6 s); the Last Snatch is its final attack below 10%, not a gate. Off: Run 18's gates", true)
	F2Tunables.add_number(FTAB, &"r19_end_slow_f", "FINAL BLOW FREEZE (ticks)", "Run 19: the per-fighter hit-stop on the blow that ends a phase (18-30 = 0.3-0.5 s; never a global time scale)", 18.0, 30.0, 1.0, 24.0)
	F2Tunables.add_number(FTAB, &"r19_end_lead_f", "PHASE END TO CUTSCENE (ticks)", "Run 19: ticks from 0 health to the next cutscene's start (the brief: at most 36 = 0.6 s)", 18.0, 36.0, 1.0, 28.0)
	F2Tunables.add_number(FTAB, &"r19_edge_auto_f", "EDGE FINISHER AUTO (ticks)", "Run 19: the Cloister's edge finisher plays itself this long after its prompt if he has not struck", 60.0, 240.0, 10.0, 120.0)
	F2Tunables.add_number(FTAB, &"finale_last_snatch_tries", "LAST SNATCH TRIES", "Run 18: Last Snatches that can go unparried; after them it is spent and the Hall leads on anyway (never a fight that cannot finish)", 1.0, 10.0, 1.0, 3.0)
	F2Tunables.add_number(FTAB, &"finale_chamber_ranged_pct", "CHAMBER SHOTS %", "Run 15: bolts, arrows and beams on her in the Chamber (the phase asks for the parry; melee is 100)", 10.0, 100.0, 5.0, float((f.get("chamber", {}) as Dictionary).get("ranged_pct", 50)))
	F2Tunables.add_toggle(FTAB, &"finale_lance_sheet", "LANCE SHEET", "Run 15 OFF (he was lost inside it): the sky lance is a hollow column, two edges and a sparse dither, 24 px. ON: Run 14's solid tiled sheet", false)
	F2Tunables.add_toggle(FTAB, &"finale_throw_line", "THROW LINE", "Run 15 OFF (DESIRE_FIGHT.md section 7: her arm points): ON shows Run 13's red line from her hand to him before a debris throw", false)
	for id: StringName in DesireMoves.FIGHT_ATTACKS:
		var j: Dictionary = DesireMoves.attack_json(id)
		var nm: String = String(id).to_upper().replace("_", " ")
		var fr: Dictionary = j.get("finale_frames", j) as Dictionary
		F2Tunables.add_number(FTAB, StringName("fin_%s_windup" % String(id)), nm + " WIND-UP (ticks)", "Run 15: her body's tell before the blow (GG: a longer tell, never a nerf)", 12.0, 160.0, 2.0, float(fr.get("startup_f", 40)))
		F2Tunables.add_number(FTAB, StringName("fin_%s_recover" % String(id)), nm + " RECOVERY (ticks)", "Run 15: the punish window after the blow", 0.0, 160.0, 2.0, float(fr.get("recovery_f", 40)))


func _set_stage_hp(s: StringName) -> void:
	var hp: int = Chain.desire_hp(int(F2Tunables.get_f(StringName("finale_%s_hp" % String(s)), 150.0)), &"sky" if s == &"fall" else &"")  # Run 24 B: x the chain's level multiplier
	health.max_hp = hp
	health.hp = hp


func _sync_f2() -> void:
	pass  # the old fight's one HP row must not rescale a stage's health


func _exit_tree() -> void:
	DesireHazards.red_sheets = false
	DesireMoves.finale_on = false
	super()


func _fight_music() -> void:
	Music.cue(&"p1_calm")


# ------------------------------------------------------------------ stages
func enter_ledge(ground_y: float, x_range: Vector2, at_x: float) -> void:
	phase_over_on = false
	stage = &"ledge"
	phase = 2
	started = true
	last_gift_on = false
	_clear_fight()
	_set_stage_hp(&"ledge")
	brain.begin_phase(&"ledge")
	stage_n = -1
	gifts_forced = false  # the Cloister has its own set-piece and desperation move
	_setpiece_breath = false
	starved = false
	_starve_screamed = false
	_stage_break_due = false
	shield_up = false
	shield.set_up(false)
	floor_y = ground_y
	bounds = x_range
	air_bounds = x_range
	cliff_x = x_range.y
	_fx = at_x
	_fy = ground_y - _hover_px()
	visible = true
	visual.visible = true
	air.open_wings()
	hurtbox.enabled = true
	while anchors.size() < _anchor_plan().size():
		_spawn_anchor(anchors.size())
	_snap()
	_enter_idle(60)


func enter_fall(area: Rect2, debris: FallDebrisField) -> void:
	phase_over_on = false
	stage = &"fall"
	phase = 3
	started = true
	fall_open_left = int(((DesireMoves.moves_raw().get("fall_r17", {}) as Dictionary).get("opening", {}) as Dictionary).get("ticks", 240))
	cracked_on = false
	_clear_fight()
	_set_stage_hp(&"fall")
	brain.begin_phase(&"fall")
	gifts_forced = false  # the Fall has its own set-piece (the Clash) and desperation move (the Rain of Shards)
	_setpiece_breath = false
	starved = false
	stage_n = -1
	shield_up = false
	shield.set_up(false)
	box = area
	field = debris
	calamity = true
	pieces.visible = true
	floor_y = area.end.y
	bounds = Vector2(area.position.x + 40.0, area.end.x - 40.0)
	_fx = area.get_center().x + 120.0
	_fy = area.get_center().y + 40.0
	visible = true
	visual.visible = true
	air.close_wings()  # the angel's wings are gone: her broken wing pieces hang at her back instead
	for a: DesireAnchor in anchors:
		if is_instance_valid(a):
			a.queue_free()
	anchors.clear()
	chest_ring.visible = not DesireSky.on()  # Run 18 A: no chest ring in the open sky (gold means parry only; the critic read it as debug)
	hurtbox.enabled = true
	_snap()
	_enter_idle(60)


func _clear_fight() -> void:
	if state == &"tall" and tall != null:
		tall.stop()
		set_state(&"idle")
	if state == &"crawl" and crawl != null:
		crawl.stop()
		set_state(&"idle")
	if state == &"sky" and sky != null:
		sky.stop()
		set_state(&"idle")
	runner.exit()
	hitbox.deactivate()
	DesireHazards.clear(get_tree())
	for s: DesireHazards.Sigil in sigils:
		if is_instance_valid(s):
			s.despawn()
	sigils.clear()
	shards.clear()
	window_f = 0
	gale_left = 0
	visual.set_tell(&"")


## The room holds her for a beat (or hides her): nothing runs until the next stage starts.
func hold() -> void:
	_clear_fight()
	hurtbox.enabled = false
	chest_ring.visible = false
	set_state(&"held")


## Thrown through the chamber's back wall.
func thrown_out() -> void:
	_clear_fight()
	shield_up = false
	shield.set_up(false)
	hurtbox.enabled = false
	set_state(&"thrown")
	visual.play(&"hurt")


## Transition 2: the robe splits, the wings break, the halo shatters: the Calamity form (lane B's clips) from here on.
func break_apart() -> void:
	air.close_wings()
	calamity = true
	pieces.visible = true
	visual.play(&"calamity_idle")
	# GG, 11 Nov (Run 14): no ball or bubble on Desire, ever. The form-crack effect was a solid disc on her chest; her broken pieces and the flash carry the break.
	visual.flash(3)


func _hover_px() -> float:
	return float((DesireMoves.finale_json().get("ledge", {}) as Dictionary).get("hover_px", 124))


func _anchor_plan() -> Array:
	return []  # Run 18 A (GG: "no hooks anywhere" in phase 2; 05_cloister_overlap.png): no hook points over the Cloister


func _spawn_anchor(i: int) -> void:
	var host: Node = get_parent() if get_parent() != null else self
	anchors.append(DesireAnchor.spawn(host, anchor_position(i), true))


func _check_phase() -> bool:
	return false  # the room owns the phases


## The broken form loops its own idle.
func _play_loop(a: StringName) -> void:
	if _flinch_f > 0:
		_flinch_f -= 1  # Run 16 A: its hit reaction (the `hurt` clip) is not cut off by the idle loop
		return
	if calamity and (a == &"idle" or a == &"drift"):
		# Run 17 A (GG: "a lot of the animations don't work while in the sky"): in the Fall it is lane B's falling loop (8 drawings, hair and
		# cape blown up); the broken form's own idle stays for the Cloister
		a = &"fall_idle" if (stage == &"fall" and visual.has_anim(&"fall_idle")) else &"calamity_idle"
	super(a)


## The halo shards circle over her head; the jagged wing pieces hang at her back. 96 px cells, 16 baked angles (lane B), never rotated here.
func _build_pieces() -> void:
	pieces.name = "Pieces"
	pieces.visible = false
	pieces.show_behind_parent = true
	add_child(pieces)
	var tex: Texture2D = load(PIECES_PNG) as Texture2D
	if tex == null:
		return
	for i: int in 3:
		for list: Array in [[_halo, i], [_wings, 3 + i]]:
			var s: Sprite2D = Sprite2D.new()
			s.texture = tex
			s.region_enabled = true
			s.centered = true
			s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			s.region_rect = Rect2(0, int(list[1]) * PIECE_CELL, PIECE_CELL, PIECE_CELL)
			pieces.add_child(s)
			(list[0] as Array).append(s)


func _pieces_tick() -> void:
	if pieces.visible and DesireVisual.is_r15():
		pieces.visible = false  # Run 15 C (tiny edit in lane A's file): the Run 13 halo shards and wing pieces belong to the old body; the new one carries its own broken arc and rag-wings
	if not pieces.visible:
		return
	for i: int in _halo.size():
		var a: float = float(frame_n) * 0.03 + TAU * float(i) / 3.0
		var at: Vector2 = Vector2(cos(a) * 26.0, -96.0 + sin(a) * 7.0)
		_halo[i].position = at.round()
		var idx: int = posmod(roundi((a + PI * 0.5) / (TAU / 16.0)), 16)
		_halo[i].region_rect = Rect2(idx * PIECE_CELL, i * PIECE_CELL, PIECE_CELL, PIECE_CELL)
	var flap: int = 1 if (frame_n / 20) % 2 == 0 else 0
	var spots: Array[Vector2] = [Vector2(-34, -66), Vector2(34, -64), Vector2(-26, -40)]
	var angs: Array[int] = [14, 2, 12]
	for i: int in _wings.size():
		_wings[i].position = spots[i] + Vector2(0, flap if i != 1 else -flap)
		var ai: int = angs[i] if facing > 0 else posmod(8 - angs[i], 16)
		_wings[i].region_rect = Rect2(ai * PIECE_CELL, (3 + i) * PIECE_CELL, PIECE_CELL, PIECE_CELL)


## Counts what connected in the fall, for the bot. Shots do a share in the fall (FINALE: the ledge's rule carries on, at a little more): the sword and the rope must pay.
signal edge_struck  ## Run 18 A: at the Cloister's edge (cracked), a blow from him ends the phase (no chest-ring grapple: GG, no hooks)


## Run 18 A: the old phase-2 knockdown (a melee hit up close sets state `stagger`) would pull the monster out of its crawl mid-move (the
## Build 2 strips: frozen in its stalk while he cut at it): the crawl, the tall form and the sky have their own hit reactions.
func _melee_stagger_ok(info: HitInfo) -> bool:
	if state in [&"crawl", &"tall", &"sky"]:
		return false
	return super(info)


## Run 18 A: the tall form's body box (the walkthrough checks it with body_span); the crawler keeps Desire.BODY_RECT.
func body_rect() -> Rect2:
	if state == &"tall" or state == &"crawl" or state == &"sky":
		return Rect2(global_position + hurtbox.rect.position, hurtbox.rect.size)
	return super()


func _on_hit(info: HitInfo) -> bool:
	if state == &"crawl" and crawl.last_on:
		if not is_ranged(info):
			crawl.on_hurt()  # at the edge his blows count toward driving the blade in
		return crawl.open_f > 0
	if state == &"cracked" and stage == &"ledge":
		if cracked_f > 0 and not is_ranged(info):
			edge_struck.emit()
			return true
		return false
	var r19_chip: bool = state in [&"tall", &"crawl", &"sky"] and is_ranged(info)
	if r19_chip:
		# Run 19 A (brief: "the hero's ranged shots chip Desire at x0.5"): ONE share for the three forms (it was 0.5 x 0.75 in the Hall, 0.6 x the
		# old phase-2 halving in the Cloister); the base class still halves phase 2's shots, so the Cloister's is set against that
		var share: float = F2Tunables.get_f(&"r19_shots_pct", 50.0) / 100.0
		if state == &"crawl":
			share = F2Tunables.get_f(&"r19_crawl_shots_pct", 30.0) / 100.0
		if phase == 2:
			share /= maxf(0.01, F2Tunables.get_f(&"desire_ranged_pct", 50.0) / 100.0)
		info.damage = maxi(1, roundi(float(info.damage) * share))
	if state == &"sky" and not is_ranged(info):
		# Run 19 balance (the Fall: the blade styles reached 40-60% of its health before dying, in every retune; it is in reach only in its
		# punish windows): the blade bites harder in the air (F2 SKY: BLADE %)
		info.damage = maxi(1, roundi(float(info.damage) * F2Tunables.get_f(&"r19_sky_blade_pct", 170.0) / 100.0))
	if stage == &"chamber" and is_ranged(info) and not r19_chip:  # Run 15 A: the Chamber asks for the parry; shots chip (bot: ranged won it in 46 s at full damage)
		info.damage = maxi(1, roundi(float(info.damage) * F2Tunables.get_f(&"finale_chamber_ranged_pct", 50.0) / 100.0))
	if stage == &"ledge" and is_ranged(info) and DesireBrain.on():
		# Run 16 A: the old arena's phase-2 rule (desire.gd) halves every shot on the Cloister too: the ranged style won 0 of 5 there with half its
		# damage. The Cloister asks for movement, not the parry: its own share is ledge.ranged_pct (80), set here against that halving
		info.damage = maxi(1, roundi(float(info.damage) * float((DesireMoves.finale_json().get("ledge", {}) as Dictionary).get("ranged_pct", 80)) / maxf(1.0, F2Tunables.get_f(&"desire_ranged_pct", 50.0))))
	if state == &"tall" and is_ranged(info) and not r19_chip:
		info.damage = maxi(1, roundi(float(info.damage) * F2Tunables.get_f(&"tall_ranged_pct", 75.0) / 100.0))  # Run 18 A: the ranged style won 9 of 10 Hall runs
	if state == &"crawl" and is_ranged(info) and not r19_chip:
		info.damage = maxi(1, roundi(float(info.damage) * F2Tunables.get_f(&"crawl_ranged_pct", 60.0) / 100.0))  # Run 18 A: the ranged style won every Cloister run
	if stage == &"fall" and is_ranged(info) and not r19_chip:
		info.damage = maxi(1, roundi(float(info.damage) * float((DesireMoves.finale_json().get("fall", {}) as Dictionary).get("ranged_pct", 60)) / 100.0))
	if punish_on and state in [&"attack", &"tall", &"crawl", &"sky"]:  # Run 19 A: the forms' punish windows pay it too (it read only the old brain's state)  # Run 16 A: a move's own punish window pays the same share as a parry's
		info.damage = ceili(float(info.damage) * F2Tunables.get_f(&"finale_parry_punish_pct", 150.0) / 100.0)
	var was_idle: bool = state == &"idle"
	var landed: bool = super(info)
	if landed and state == &"tall":
		tall.on_hurt()
	if landed and state == &"crawl":
		crawl.on_hurt()
	if landed and state == &"sky":
		sky.on_hurt()
	if landed:
		brain.on_damage(info.damage)
		if is_ranged(info):
			brain.on_shot()
		if (stage == &"chamber" or (stage == &"ledge" and not brain.table().is_empty())) and DesireBrain.on() and was_idle and state == &"idle" and hero != null and not last_gift_on:
			_answer_hit(is_ranged(info))
	if landed and stage == &"fall":
		if is_ranged(info):
			fall_ranged_hits += 1
		else:
			fall_melee_hits += 1
	return landed


# ------------------------------------------------------------------ the tick
func _tick() -> void:
	# Run 18 A: no floor drawing in the air (GG, live on main). Lead (final critic): only while the tall form FIGHTS in the Hall: through the
	# transformation and the Cloister's landing the state is still "tall", and the guard swapped the monster's crouch for the tall idle.
	visual.air_only = stage == &"fall" or (state == &"tall" and stage == &"chamber" and not Beats.is_playing())
	super()
	if hero != null and started:
		brain.observe(hero.global_position.x, global_position.x)
	_stage_watch()
	if instant_end_here() and started and not phase_over_on and health.hp <= 0 and state in [&"tall", &"crawl", &"sky", &"idle", &"attack", &"open", &"stagger", &"hurt", &"spent"]:
		_check_end()  # Run 19 A: whatever took its last health (a reflect, a hazard, a shot), the phase ends this tick
		return
	if phase_over_on and state == &"held":
		_snap()
		return  # held on the final blow until the room's cutscene takes it
	if stage == &"ledge":
		_ledge_watch()
	_finale_state()
	_pieces_tick()
	var gold_now: bool = gold_blow()
	shield.use_sheet(&"world_desire_shield" if gold_now else &"world_desire_shield_ivory")
	shield.rest_modulate = Color(1.5, 1.4, 1.1, 1.0) if gold_now else Color(1.05, 1.05, 1.08, 1.0)
	shield.visible = not DesireBrain.on()  # Run 16 A (critic, Build 2: dotted gold and red lines on its body in a tell): that was the old shield's sheet. No shield is drawn in the new fight
	if stage == &"ledge":
		_crumble_clock()
	_gale_tick()
	_volley_tick()
	_hook_watch()
	_halo_off_when_low()
	_keep_gap()
	_gap_guard()  # (the push-out runs in PushLast, after everything else has moved this tick)
	_snap()


## Run 17 A: the push-out runs AFTER every body has moved this tick (the hero walks in at priority 0; this at 100), so he is never drawn inside
## it: a wall, not a nudge one tick late (the Build 2 critic: still inside in stills 0150, 0170, 0190).
class PushLast:
	extends Node
	func _ready() -> void:
		# Run 20 B (the lane check: 44-193 drawn px shared in the Cloister while he swung at it): after HIS visual too (it picks this tick's
		# drawing at 100: an attack drawing reaches farther than the walk), so the drawn check reads the drawing that will be on screen
		process_physics_priority = 105
	func _physics_process(_delta: float) -> void:
		var d: DesireFinale = get_parent() as DesireFinale
		if d != null and d.is_physics_processing():
			d._push_hero_out()


## Run 17 A (GG: "the hero must never end up inside Desire's body"): the overlap push-out. When his body overlaps its core (PUSH_HALF px
## each side of its x, from its feet to 80 px up) he is pushed out sideways PUSH_PX a tick, toward the side he is on, through the physics so
## a wall stops him; when a wall stops him it is IT that slides away instead (inside its bounds), and if neither can move he goes out the
## other side. Never while he dashes (dashing through it stays a way out), never while it is veiled or its blow is live (the hit reads
## true), never in a beat. Counted in `pushes` (tests).
const PUSH_HALF: float = 30.0
const PUSH_PX: float = 16.0  ## a wall: more than he runs plus its stalk, so walking in is undone the same tick (the lead's god-mode walker kept walking in at 6 and 10)
var _push_seen_x: float = 0.0
var _claw_hold: int = 0
const CLAW_HOLD_F: int = 2
const PUSH_FAST_PX: float = 64.0  ## Run 18 A: during its live blow he is out in one tick (GG's 05_cloister_overlap: never on top of it)
var pushes: int = 0
static var push_on: bool = true  ## tests measure the overlap with it off
static var push_debug: bool = false


func overlaps_hero() -> bool:
	return not body_span().is_equal_approx(Vector2.ZERO) and _inside_span(body_span())


## Run 19 A (the lead's drawn-silhouette check: 127 ticks of his drawn body inside the tall form's hem while the 6 px core passed): his DRAWN
## body is about 22 px wide (cloak, legs, the bent knee), so the wall reads that, not the 12 px hurt core.
const HERO_DRAWN_HALF: float = 11.0


func _inside_span(sp: Vector2) -> bool:
	var hx: float = hero.global_position.x
	return hx + HERO_DRAWN_HALF > sp.x + 1.0 and hx - HERO_DRAWN_HALF < sp.y - 1.0  # any of his drawn body more than 1 px into its drawn body


## Run 17 A (the lead's walkthrough, stills 0144 and 0164: he stood inside its long, low COIL; the core of 30 px missed it): the x range, in
## world px, of its DRAWN body at his height (the opaque pixels of the drawing on screen, in the rows his body covers, trimmed of the loose
## hair, rag and feather tips: a column counts only with 3 opaque pixels or more). ZERO when nothing of it is at his height. Cached per
## drawing, side and height band.
static var _span_cache: Dictionary = {}
static var _span_img: Dictionary = {}  ## texture rid -> Image


func body_span() -> Vector2:
	if hero == null or not is_instance_valid(hero) or visual == null or not visual.visible or visual.body.texture == null:
		return Vector2.ZERO
	var hp: Vector2 = hero.global_position
	var me: Vector2 = global_position
	var top: int = int(hp.y - Hero.BODY_H - me.y)  # rows relative to its feet (anchor)
	var bot: int = int(hp.y - me.y)
	var key: String = "%d|%d|%d|%d" % [visual.drawing, int(visual.flipped), top / 4, bot / 4]
	var rel: Vector2
	if _span_cache.has(key):
		rel = _span_cache[key]
	else:
		var tex: Texture2D = visual.body.texture
		var rid: int = tex.get_rid().get_id()
		if not _span_img.has(rid):
			var im: Image = tex.get_image()
			if im == null:
				return Vector2.ZERO
			im = im.duplicate() as Image
			if im.is_compressed():
				im.decompress()
			_span_img[rid] = im
		var img: Image = _span_img[rid] as Image
		var reg: Rect2 = visual.body.region_rect
		var an: Vector2i = visual.anchor()
		var lo: int = 9999
		var hi: int = -9999
		for cx: int in int(reg.size.x):
			var n: int = 0
			for ry: int in range(maxi(0, an.y + top), mini(int(reg.size.y), an.y + bot)):
				if img.get_pixel(int(reg.position.x) + cx, int(reg.position.y) + ry).a > 0.5:
					n += 1
			if n >= 3:
				var rx: int = (an.x - 1 - cx) if visual.flipped else (cx - an.x)
				lo = mini(lo, rx)
				hi = maxi(hi, rx)
		rel = Vector2.ZERO if lo > hi else Vector2(float(lo), float(hi + 1))
		_span_cache[key] = rel
	if rel.is_equal_approx(Vector2.ZERO):
		return Vector2.ZERO
	return Vector2(me.x + rel.x, me.x + rel.y)


## Run 19 A (the lead's drawn-silhouette walkthrough: the Snatch, the Scythe, the Stoop and the Plunge carried its drawn body INTO him,
## 53-219 shared pixels): its body never advances into his. When its own move this tick (a glide, a dive, a sweep, a drift; not a blink:
## under 40 px) brought its drawn body onto his and it was not on him before, it stops where it was (its blow's box still reaches him
## from there: the hit and the parry are unchanged). When he walked in, the push below moves him out.
var _prev_body: Vector2 = Vector2(INF, INF)
var _was_over: bool = false
var body_stops: int = 0  ## tests


func _stop_at_him() -> void:
	var now: Vector2 = Vector2(_fx, _fy)
	if push_on and hero != null and started and state in [&"tall", &"crawl", &"sky"] and visual.visible and _prev_body.x != INF:
		var step: float = now.distance_to(_prev_body)
		# Run 20 B (r18_a_step0 Snatch from -180: 3 ticks inside; the Last Snatch glides 34-45 px a tick): a glide is never a blink, whatever
		# its step
		var gliding: bool = state == &"tall" and tall.move in [&"snatch", &"last_snatch"] and tall.t >= tall.wind_ticks(tall.move)
		if step > 0.0 and (step < 40.0 or gliding) and not _was_over and overlaps_hero():
			_fx = _prev_body.x
			_fy = _prev_body.y
			_snap()
			body_stops += 1
	_prev_body = Vector2(_fx, _fy)


func _push_hero_out() -> void:
	_stop_at_him()
	var moved_x: float = global_position.x - _push_seen_x
	_push_seen_x = global_position.x
	if not push_on or hero == null or not started or not is_instance_valid(hero) or not hero.is_inside_tree():
		_was_over = false
		return
	_push_core(moved_x)
	# R64B begin: P5 (GG 2 Dec + live "a constant active hitbox"; BOSSES > R64 CONTACT): its DRAWN body in every form in play (tall, crawl, sky, its
	# moves, stagger, open, cracked) costs 1 on touch through the shared rule before the solid body clears him: R64Contact.tick_drawn (12 shared px),
	# the push out, 90 ticks of grace (data desire). Exempt: a beat, his input locked, held / thrown (the cutscene grips), spent (the end)
	if R64Contact.on() and visual.visible and not Beats.is_playing() and not hero.input.is_locked() and not (state in [&"held", &"thrown", &"spent", &"idle"]):
		r64.tick_drawn(hero, self)
	# R64B end
	_resolve_drawn()
	_was_over = overlaps_hero() if (visual.visible and state in [&"tall", &"crawl", &"sky"]) else false


## Run 19 A (the lead's walkthrough on B1: his up-slash carried him into its feet, he stood in its claws; it reads BOTH drawn silhouettes,
## every sprite under Desire, and fails at 40 shared pixels for more than 2 ticks): the last word each tick, with the walkthrough's own
## reader (DrawnOverlap). 30+ of its drawn pixels on his: when HE moved this tick (a jump, an up-slash, a dash, a walk) he goes back out the
## way he came, and his speed into it stops; when he did not, he goes out sideways, away from its middle, up to 64 px (a wall stops him).
const DRAWN_PX: int = 24
# R64B begin
var r64: R64Contact = R64Contact.new(&"desire")  ## Run 64 B, P5: the shared touch rule (BOSSES > R64 CONTACT)
# R64B end
var drawn_shared: int = 0  ## tests: the last tick's shared pixels
var drawn_resolves: int = 0
var drawn_fail_log: Array[Dictionary] = []  ## tests: ticks it could not clear him
var _hero_prev: Vector2 = Vector2(INF, INF)


func _yield_from_hero() -> bool:
	var me0: Vector2 = Vector2(_fx, _fy)
	var away: Vector2 = (global_position + Vector2(0.0, -48.0)) - (hero.global_position + Vector2(0.0, -24.0))
	away = away.normalized() if away.length() > 0.5 else Vector2(float(facing), -0.5).normalized()
	# away from him first; at the frame's edge (the clamp holds it there: the spare walk pinned him 3 s) up, down, then across him
	for dirv: Vector2 in [away, Vector2(0.0, -1.0), Vector2(0.0, 1.0), Vector2(-signf(away.x) if absf(away.x) > 0.01 else 1.0, 0.0)]:
		for step: float in [8.0, 16.0, 24.0, 32.0, 40.0, 56.0]:
			_fx = me0.x + dirv.x * step
			_fy = me0.y + dirv.y * step
			sky._keep_in_view()
			_snap()
			if DrawnOverlap.shared(self, hero) < DRAWN_PX:
				sky.vel = dirv * 2.0
				return true
	_fx = me0.x
	_fy = me0.y
	_snap()
	return false


## The nearest clear spot for him, tried in order: back along his own step (1-3 steps), down (in the air: under it), then sideways away
## from its middle, then the other way (8-80 px; walls stop him). True when one cleared him.
func _clear_hero(p0: Vector2, dv: Vector2) -> bool:
	if dv.length() > 0.5 and dv.length() < 48.0:
		for k: int in [1, 2, 3]:
			hero.global_position = p0 - dv * float(k)
			if DrawnOverlap.shared(self, hero) < DRAWN_PX:
				return true
	if not hero.is_on_floor():
		for dy: float in [8.0, 16.0, 24.0, 36.0, 48.0]:
			hero.global_position = p0
			hero.move_and_collide(Vector2(0.0, dy))
			if DrawnOverlap.shared(self, hero) < DRAWN_PX:
				return true
	var side: float = signf(p0.x - global_position.x) if absf(p0.x - global_position.x) >= 1.0 else float(-facing)
	for sd: float in [side, -side]:
		for dx: float in [8.0, 16.0, 24.0, 32.0, 48.0, 64.0, 80.0, 104.0, 128.0, 152.0]:
			hero.global_position = p0
			hero.move_and_collide(Vector2(sd * dx, 0.0))
			if DrawnOverlap.shared(self, hero) < DRAWN_PX:
				return true
	return false


func _resolve_drawn() -> void:
	if hero == null or not is_instance_valid(hero) or not push_on or not started:
		return
	var hp0: Vector2 = hero.global_position
	# Run 19 A (the lead's walk on B2: 345 px under the kneeling monster): in EVERY state where its body is drawn in play (its forms, held
	# on the final blow, the edge finisher's reel, stagger, open, spent), not only while a form ticks
	if state in [&"intro", &"transition", &"withdraw", &"done", &"thrown"] or not visual.visible or not is_visible_in_tree() or Beats.is_playing():
		_hero_prev = hp0
		drawn_shared = 0
		return
	if _held_now:
		_hero_prev = hp0
		return  # its blow is meeting him THIS tick (Run 19 A: it read the counter, which stays at 2 through the rest of a live sweep, so a
		# Rake or a Scythe sweep that had met him was never resolved: the final walk's 5 Cloister events): the hit or his parry decides first (2 ticks at most: the walkthrough allows 2)
	drawn_shared = DrawnOverlap.shared(self, hero)
	if drawn_shared >= DRAWN_PX:
		drawn_resolves += 1
		var dv: Vector2 = hp0 - _hero_prev if _hero_prev.x != INF else Vector2.ZERO
		# the winged form YIELDS (the lead's walk: he was pinned 3 s in the Fall against it): it flies off him, up to 40 px, inside the view;
		# only what that cannot clear moves him
		# Run 20 B (the lane check walk: "stuck 3 s" in the Fall: he swung at it, the wider drawn read made it fly off every swing, his blows
		# never landed and he chased it into the frame's edge): when HE moved into it, he steps back out (as on the ground); it yields only
		# when it came onto him
		var into: bool = dv.length() > 0.5 and dv.dot(global_position + Vector2(0.0, -40.0) - hp0) > 0.0
		if state == &"sky" and sky != null and not into and _yield_from_hero():
			pass
		elif not _clear_hero(hp0, dv):
			hero.global_position = hp0
		if dv.y < -0.5:
			hero.velocity.y = maxf(hero.velocity.y, 30.0)  # he was rising into it: he stops and drops
		if absf(dv.x) > 0.5 and signf(dv.x) == signf(global_position.x - hp0.x):
			hero.velocity.x = 0.0
		drawn_shared = DrawnOverlap.shared(self, hero)
		if drawn_shared >= DRAWN_PX and drawn_fail_log.size() < 40:
			drawn_fail_log.append({"tick": Engine.get_physics_frames(), "move": String(move_id), "anim": String(visual.anim), "hero": String(hero.state), "dv": dv, "shared": drawn_shared, "hitstop": hero.hitstop_f})
	_hero_prev = hero.global_position


var _held_now: bool = false  ## the push-out held him on a live blow this tick (the hit or his parry decides first)


func _push_core(moved_x: float) -> void:
	_held_now = false
	# (the lead's walkthrough, overlap_01..05: he stood inside it through the Last Snatch, when its hurtbox is off: the wall does not care
	# whether it can be hurt, only whether it is there)
	if state in [&"intro", &"transition", &"withdraw", &"done", &"spent", &"thrown", &"held"] or not visual.visible or not is_visible_in_tree():
		return
	# Run 18 A (GG's 05_cloister_overlap.png: the hero drawn on top of its diving body): the wall holds in every phase and through its blows.
	# A live blow still reads true: he is only moved once it can no longer hurt him (he is invulnerable after its hit, or it has missed him).
	# A dash still goes THROUGH it (a way out): it is carried on out the far side the way he dashes, never back.
	var dashing: bool = hero.state == &"dash" or hero.dash_iframes
	var live: Rect2 = Rect2()
	if hitbox != null and hitbox.active:
		live = hitbox.global_rect()
	elif (state == &"tall" and tall.strike_rect.has_area()) or (state == &"crawl" and crawl.strike_rect.has_area()) or (state == &"sky" and sky.strike_rect.has_area()):
		live = tall.strike_rect if state == &"tall" else (crawl.strike_rect if state == &"crawl" else sky.strike_rect)
		var touched: bool = tall.strike_touched if state == &"tall" else (crawl.strike_touched if state == &"crawl" else sky.strike_touched)
		if not touched and _inside_span(body_span()) and _claw_hold < CLAW_HOLD_F:
			_claw_hold += 1
			_held_now = true
			return  # the glide has not met him yet: its blow (or his parry) decides first, for 2 ticks at most
	if not live.has_area():
		_claw_hold = 0
	elif not dashing:
		# HALLFIX (the walkthrough, god mode: he is ALWAYS invulnerable, so the push took him off the Last Snatch's claw before he could parry
		# it and the Hall never ended): while the blow's own box is on him he stays where it meets him (its hit or his parry decides)
		var me: Rect2 = Rect2(hero.global_position.x - Hero.HALF_W, hero.global_position.y - Hero.BODY_H, Hero.HALF_W * 2.0, Hero.BODY_H)
		# (two ticks at most: the hit or the parry is decided on the tick of contact; an invulnerable hero is not held inside it after that)
		if live.intersects(me) and _claw_hold < CLAW_HOLD_F:
			_claw_hold += 1
			_held_now = true
			return
	var sp: Vector2 = body_span()
	if sp.is_equal_approx(Vector2.ZERO) or not _inside_span(sp):
		return
	# out by the nearer edge of its drawn body (a long coil: the near end), PUSH_PX a tick
	var hx: float = hero.global_position.x
	var to_lo: float = hx - (sp.x - 1.0 - HERO_DRAWN_HALF)  # 2 px past the 1 px it tolerates: whole pixels never leave him on the line
	var to_hi: float = (sp.y + 1.0 + HERO_DRAWN_HALF) - hx
	# away from its middle (the side he is on): it turns to face him, and its drawing (longer on its front) flips with it, so "the nearer"
	# end flips too and he was pushed back and forth for ever (the step0 test: 20 ticks inside)
	var dx0: float = hx - global_position.x
	var side: float = signf(dx0) if absf(dx0) >= 1.0 else (-1.0 if to_lo <= to_hi else 1.0)
	var vx: float = moved_x
	if dashing:
		side = float(hero.dash_dir)
	elif absf(vx) > 3.0:  # its body is sweeping through him (a lunge, a glide): out behind it, never shoved along in front of its blow
		side = -signf(vx)
	# its own blow carries it through him faster than PUSH_PX (the Snatch, a dive): then he goes out the whole way in one tick (Run 18 A)
	var cap: float = PUSH_FAST_PX  # the whole way out this tick (16 px a tick left him inside for 6-8 ticks while its body slid on)
	var want: float = minf(cap, maxf(1.0, to_lo if side < 0.0 else to_hi))
	var before: float = hero.global_position.x
	hero.move_and_collide(Vector2(side * want, 0.0))
	var moved: float = absf(hero.global_position.x - before)
	if moved < want - 0.5:
		var nx: float = _fx - side * (want - moved)
		if nx >= bounds.x and nx <= bounds.y:
			_fx = nx  # a wall stops him: it slides away instead
		else:
			hero.move_and_collide(Vector2(-side * PUSH_PX * 1.5, 0.0))  # cornered with it on the wall: out the other side
	pushes += 1


## Run 17 A (the lead's walkthrough, Cloister stills 0186-0190: it hovered over a crumbled gap, out of his reach, and he waited at the edge
## 3+ s): outside its moves it never stays over a gap for more than GAP_HOLD_F ticks; after that it drifts to the nearest deck, 4 px a tick
## (a gap of 80 px is crossed in 10 ticks: over the gap 70 ticks at most, under the 90 of the rule).
const GAP_HOLD_F: int = 60
var over_gap_f: int = 0  ## ticks it has been over a gap outside a move (tests)
var over_gap_max: int = 0


func _gap_guard() -> void:
	if stage != &"ledge" or hero == null or not started or not ledge_floor_x.is_valid() or state == &"attack":
		over_gap_f = 0
		return
	var near: float = float(ledge_floor_x.call(_fx))
	if absf(near - _fx) <= 24.0:
		over_gap_f = 0
		return
	over_gap_f += 1
	over_gap_max = maxi(over_gap_max, over_gap_f)
	if over_gap_f > GAP_HOLD_F:
		_fx = clampf(move_toward(_fx, near, 4.0), bounds.x, bounds.y)


## True while a node is inside the arena's x range (a feather that left the Hall no longer holds the next move back).
func _on_view(n: Node2D) -> bool:
	return n.global_position.x >= bounds.x - 80.0 and n.global_position.x <= bounds.y + 80.0


## Run 16 A (critic, Build 3: he stood inside it in the Maul, for 50 ticks after the Stoop landed, in the Clutch): once a blow is over (its
## recovery, its open states, its idle) it does not stay on him: it slides off to BODY_GAP px, away from him. Never during a tell or a blow.
func _keep_gap() -> void:
	if hero == null or not started or not DesireBrain.on() or stage == &"fall" or not (state in [&"attack", &"idle", &"open", &"stagger"]):
		return
	if state == &"attack":
		var off: int = int(mv.get("hit_off", -1))
		if move_id == &"" or off < 0 or runner.frame <= off or (StringName(String(mv.get("base", ""))) == &"feast" and not bool(mv.get("last", true))):
			return
	var dx: float = _fx - hero.global_position.x
	if absf(dx) >= BODY_GAP or absf(hero.global_position.y - global_position.y) > 60.0:
		return
	var nx: float = _fx + (1.0 if dx >= 0.0 else -1.0) * 4.0
	if nx >= bounds.x and nx <= bounds.y:
		_fx = nx




## Run 15 A (lead, on the parry sheet: "a big orange-gold glowing DISC beside her head" while she kneels open): her halo light is a pool fixed
## 76 px over her feet; when she reels, kneels or tumbles her head is not there, and the pool reads as a ball. Off in those states.
## Applied on the state change itself too: a parry's hit-stop pauses her tick for 8 ticks, and the disc must not show in them.
func set_state(s: StringName) -> void:
	super(s)
	if visual != null and halo_light != null:
		_halo_off_when_low()


## The glow layer (her halo arc's HDR bloom) is also brought down to plain colour while she is low, so it cannot bloom into a disc.
func _halo_off_when_low() -> void:
	# Run 16 A (strip pass 2: a round pool of light hung 76 px over its feet while it coiled on the floor): during a contract move the halo's light
	# sits on the drawing's own `halo` socket (lane B's sheets carry one); every other time it is where it always was.
	var at: Vector2 = Vector2(-1.0, -76.0)
	if move_id != &"" and _drawing_has(&"halo"):
		at = visual.socket(&"halo") - global_position
	halo_light.position = at
	# ... and it is OFF for the whole of a contract move (the Feast's strip: an orange pool at its head while it hung in its coil). The arc's own
	# gold or crimson on the glow layer is the tell; a round pool of light is not.
	var low: bool = punish_on or move_id != &"" or state in [&"open", &"stagger", &"hurt", &"cracked", &"spent", &"thrown"]
	if low:
		halo_light.base_energy = 0.0
		halo_light.energy = 0.0
	if low != _glow_low:
		_glow_low = low
		if low:
			_rest_glow_was = visual.rest_glow
			visual.rest_glow = Color(1.0, 1.0, 1.0, 1.0)
		else:
			visual.rest_glow = _rest_glow_was
		visual.glow.self_modulate = visual.rest_glow


func _finale_state() -> void:
	match state:
		&"tall":
			tall.tick()
		&"crawl":
			crawl.tick()
		&"sky":
			sky.tick()
		&"thrown":
			_fx += 16.0
			if state_f >= 26:
				visible = false
				set_state(&"held")
		&"cracked":
			_tick_cracked()
		&"open":
			open_left -= 1
			if parry_open_on and visual.finished and visual.anim != &"stagger_open" and visual.has_anim(&"stagger_open"):
				visual.play(&"stagger_open")
			if open_left <= 0:
				parry_open_on = false
				Events.boss_punish.emit(self, false)
				visual.play(&"calamity_idle" if calamity else &"idle")
				_enter_idle(40)
		&"spent":
			_tick_spent()


func _ledge_watch() -> void:
	if state == &"cracked" or cracked_on:
		return
	var share: float = hp_ratio()
	if not _half_done and share <= 0.5:
		_half_done = true
		half_way.emit()
	for v: Variant in ((DesireMoves.finale_json().get("ledge", {}) as Dictionary).get("crumble_at", []) as Array):
		var th: float = float(v)
		if share <= th and not _crumble_done.has(th):
			_crumble_done.append(th)
			_since_crumble = 0
			crumble.emit(th)


## The colour law on her shield (critic, end of Run 13): gold only from a gold attack's tell to the end of its strike; a feather or shard still in the
## air afterwards does not keep it gold. Ivory every other tick.
func gold_blow() -> bool:
	if visual._tell == &"gold":
		return true
	if not runner.running or runner.data == null:
		return false
	if StringName(String(DesireMoves.attack_json(attack_id).get("kind", "red"))) != &"gold":
		return false
	var f: int = runner.frame
	return f >= runner.data.startup_f and f < runner.data.startup_f + runner.data.active_f


## The floor does not wait for damage alone: a section goes at least every `crumble_every_f` ticks (a hero who only dodges still loses floor).
func _crumble_clock() -> void:
	if cracked_on or state == &"cracked":
		return
	_since_crumble += 1
	var every: int = int((DesireMoves.finale_json().get("ledge", {}) as Dictionary).get("crumble_every_f", 1800))
	if _since_crumble >= every and _crumble_done.size() < 3:
		_since_crumble = 0
		_crumble_done.append(-1.0 - float(_crumble_done.size()))
		crumble.emit(hp_ratio())


func _gale_tick() -> void:
	if gale_left <= 0 or hero == null:
		return
	gale_left -= 1
	var step: Vector2 = Vector2(float(gale_dir), 0.0)
	var off_edge: bool = hero.is_on_floor() and not hero.test_move(hero.global_transform.translated(step * 8.0), Vector2(0.0, 4.0))
	if hero.input.enabled and not off_edge and not hero.test_move(hero.global_transform, step):  # the wind leans on him; it never blows him off a ledge
		hero.global_position.x += float(gale_dir) * float(DesireMoves.attack_json(&"gale").get("push_px_f", 1))


## In the fall, a hero hanging on her is shaken off after a moment (she is open only when she is open).
func _hook_watch() -> void:
	if hero == null or stage != &"fall":
		return
	var g: Grapple = hero.grapple
	if g.attached() and g.anchor_node == chest_ring and state != &"open":
		hook_on_f += 1
		if hook_on_f >= int((DesireMoves.finale_json().get("fall", {}) as Dictionary).get("hook_shakeoff_f", 90)):
			hook_on_f = 0
			g.release(&"lost")
			hero.leave_grapple()
	else:
		hook_on_f = 0


func _tick_idle() -> void:
	if stage == &"chamber" and DesireTall.on() and started and tall != null:
		set_state(&"tall")  # Run 18 A: the Hall is the tall form's (it floats, follows, casts; no crawling)
		tall.begin()
		return
	if stage == &"fall" and DesireSky.on() and started and sky != null:
		set_state(&"sky")  # Run 18 A: the Fall circles him (6 readable attacks)
		sky.begin()
		return
	if stage == &"ledge" and DesireCrawl.on() and started and crawl != null:
		set_state(&"crawl")  # Run 18 A: the Cloister is the monster's (it crawls, leaps, no hooks)
		crawl.begin()
		return
	if stage == &"chamber":
		_chamber_idle()
		return
	if stage == &"ledge" and hero != null and DesireBrain.on() and not brain.table().is_empty():
		_hover_follow()  # Run 16 A: the Cloister on the brain: it hovers at its height and plans, places and goes as in the Hall
		_brain_idle()
		return
	if hero == null:
		return
	if stage == &"fall" and DesireBrain.on() and not brain.table().is_empty():
		DesireFall.idle(self)  # Run 16 A: the Fall on the brain (game/bosses/desire_fall.gd): no Run 15 picker left in it
		return
	_face_hero()
	if not F2Tunables.get_b(&"desire_ai", true):
		_play_loop(&"idle")
		return
	if stage == &"ledge":
		_ledge_move()
	else:
		_fall_move(float((DesireMoves.finale_json().get("fall", {}) as Dictionary).get("move_px_f", 2)))
	_play_loop(&"drift")
	if gap_f > 0:
		gap_f -= 1
		return
	choose_attack()


func _want_stop() -> bool:
	if DesireBrain.on() and not forced_stop:
		return false  # Run 16 A: the time stop's floor sigils are read from effects, not from its body: not in the new fight (DESIRE_FIGHT.md 3.4)
	return false if last_gift_on or stage != &"chamber" else super()


func _hover_follow() -> void:
	var want: float = floor_y - _hover_px() + (1.0 if (frame_n / 30) % 2 == 0 else 0.0)
	_fy = move_toward(_fy, want, 3.0)


## Between attacks she drifts to `near_px` of him and backs off inside `back_px` (Run 15: the hall is 608 px wide; 180 / 110, was 130 / 90), and keeps the stop-time rule.
func _chamber_idle() -> void:
	if hero == null:
		return
	if DesireBrain.on():
		_brain_idle()
		return
	_face_hero()
	if not F2Tunables.get_b(&"desire_ai", true):
		_play_loop(&"idle")
		return
	if _want_stop():
		begin_stop()
		return
	var ch: Dictionary = DesireMoves.finale_json().get("chamber", {}) as Dictionary
	var dist: float = absf(hero.global_position.x - global_position.x)
	var step: float = float(ch.get("approach_px_f", 1.4))
	if dist > float(ch.get("near_px", 130)) and gap_f > 0:
		_move(float(facing) * step)
		_play_loop(&"drift")
	elif dist < float(ch.get("back_px", 110)) and gap_f > 0:
		_move(-float(facing) * step * 0.9)
		_play_loop(&"drift")
	else:
		_play_loop(&"idle")
	if gap_f > 0:
		gap_f -= 1
		return
	choose_attack()


func _ledge_move() -> void:
	_hover_follow()
	var side: float = float((DesireMoves.finale_json().get("ledge", {}) as Dictionary).get("side_px", 104))  # critic: within ~140 px of him, not a speck in the sky
	var want: float = hero.global_position.x + float(1 if _fx >= hero.global_position.x else -1) * side
	want = clampf(want, bounds.x + 40.0, bounds.y - 40.0)
	_fx = move_toward(_fx, want, 3.0)


func _fall_move(px: float) -> void:
	_side_f += 1
	if _side_f >= 200:
		_side_f = 0
		_fall_side = -_fall_side
	var want_x: float = hero.global_position.x + float(_fall_side) * 150.0
	if want_x < box.position.x + 60.0 or want_x > box.end.x - 60.0:
		_fall_side = -_fall_side
		want_x = hero.global_position.x + float(_fall_side) * 150.0
	want_x = clampf(want_x, box.position.x + 60.0, box.end.x - 60.0)
	var want_y: float = clampf(hero.global_position.y + 10.0, box.position.y + 196.0, box.end.y - 60.0)  # her head and wings stay clear of the boss bar
	var gap: Vector2 = global_position - hero.global_position
	if gap.length() < 76.0:  # she never parks on him: too close, she backs off along the line between them (faster than she drifts)
		var away: Vector2 = gap.normalized() if gap.length() > 1.0 else Vector2(float(_fall_side), 0.0)
		want_x = clampf(global_position.x + away.x * 40.0, box.position.x + 60.0, box.end.x - 60.0)
		want_y = clampf(global_position.y + away.y * 40.0, box.position.y + 196.0, box.end.y - 60.0)
		px *= 2.0
	_fx = move_toward(_fx, want_x, px)
	_fy = move_toward(_fy, want_y, px)


func choose_attack() -> void:
	if last_gift_on:
		start_attack(&"last_gift")
		return
	if stage == &"chamber" and not gifts_forced and hp_ratio() <= float((DesireMoves.finale_json().get("chamber", {}) as Dictionary).get("gifts_at", 0.5)):
		gifts_forced = true  # DESIRE_FIGHT.md section 4: the Three Gifts set-piece comes first at 50%, then joins her list
		start_attack(&"gift1")
		return
	director.table = unlocked_table()
	var mine: int = 0
	for e: Dictionary in director.table:
		if (e.get("phases", []) as Array).has(phase):
			mine += 1
	if mine <= 1:
		director.history.clear()  # one pattern alone may repeat (the director's no-third-repeat rule would fall back to the OLD arena's tele / fan / pillars)
	super()


## Run 15 A (DESIRE_FIGHT.md rule 5): an attack joins her list when her health share falls to its `unlock` (1 = from the start), one at a time.
func unlocked_table() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var share: float = hp_ratio()
	var raw: Array = DesireMoves.data().get("finale_director", []) as Array
	var all: Array[Dictionary] = DesireMoves.finale_director_table()
	for i: int in all.size():
		var unlock: float = float((raw[i] as Dictionary).get("unlock", 1.0)) if i < raw.size() else 1.0
		if share <= unlock + 0.0001:
			out.append(all[i])
	return out


func start_attack(id: StringName) -> void:
	_end_punish()
	if DesireMoves.has_move(id) and DesireMoves.built(id):
		_start_move(id)
		return
	if id == &"last_gift":
		last_gifts += 1
	move_id = &""
	mv = {}
	if id == &"gift1":
		gift_parries = 0
	_rush_on = false
	super(id)
	_log_tell(id)
	Events.boss_move_started.emit(self, id)  # Run 16 A: the Run 15 attacks announce themselves too (the camera, the bots)


func _on_attack_finished(a: AttackData) -> void:
	_end_punish()
	var was_veil: bool = move_id == &"veil"
	var was_quiet: bool = move_id in [&"evade_hop", &"stage_break"]
	var was_turn: bool = move_id == &"turn"
	var was_denial: bool = move_id != &"" and bool(brain.entry(move_id).get("denial", false))
	var was_blow: bool = move_id != &"" and not was_quiet and not was_turn and move_id != &"veil"
	var was_feast: bool = move_id != &"" and StringName(String(mv.get("base", ""))) == &"feast" and not bool(mv.get("last", true))
	var was_grab: bool = move_id != &"" and StringName(String(mv.get("base", ""))) == &"grab"
	var fall_brain: bool = stage == &"fall" and DesireBrain.on() and not brain.table().is_empty()
	if move_id == &"last_gift":
		last_gift_tell.emit(false)
	move_id = &""
	if stage == &"chamber" and DesireBrain.on():
		_fy = floor_y  # a move that left the floor (the Feast) ends on it
	if was_feast and state == &"attack":
		_feast_pass(int(mv.get("pass", 1)) + 1)  # the next swoop: no gap, its coil is the tell
		return
	if state == &"attack" and attack_id in [&"gift1", &"gift2"]:
		start_attack(&"gift2" if attack_id == &"gift1" else &"gift3")
		return
	if state == &"attack" and cracked_on:
		_cracked_return()
		return
	super(a)
	if (stage == &"chamber" or (stage == &"ledge" and not brain.table().is_empty()) or fall_brain) and state == &"idle" and DesireBrain.on() and not last_gift_on:
		# after a denial move (the Grasp) the next plan follows on a link, not a breath: the floor it took from him is the set-up
		gap_f = _gap_after_turn if was_turn else (4 if was_veil else (8 if was_quiet else (brain.link_f() if (was_denial and brain.plan.is_empty()) else brain.after_move())))  # Run 16 A: the brain's tempo (a link inside a flurry, a breath after it), not the old 66-126 tick gap
		var in_string: bool = not brain.plan.is_empty() and bool(brain.plan[0].get("in_string", false))  # a string's rhythm is not broken by a turn
		if was_blow and not in_string and stage != &"fall" and hero != null and visual.has_anim(&"turn") and (1 if hero.global_position.x >= global_position.x else -1) != facing and absf(hero.global_position.x - global_position.x) > 2.0:
			# the blow carried it past him: it turns round to him with lane B's turn clip (a real turn through the front, 10 ticks; the clip ends on
			# the mirrored drawings, and the idle that follows flips it) instead of flipping in one tick
			_gap_after_turn = gap_f
			_run_move(DesireMoves.simple(&"turn", &"turn", visual.anim_ticks(&"turn")), false, true)
	if fall_brain and was_grab and state == &"idle":
		gap_f = maxi(gap_f, int((DesireMoves.move_json(&"grab").get("after", {}) as Dictionary).get("breath_ticks", 60)))  # lane E: nothing of its is live for 60 ticks after the Clash (the backdrop turns)
	if stage == &"fall" and state == &"idle" and not fall_brain:
		var fg: Array = (DesireMoves.finale_json().get("fall", {}) as Dictionary).get("gap_f", [22, 48]) as Array
		gap_f = Desire.pace_gap(rng.randi_range(int(fg[0]), int(fg[1])))  # it starts at its worst: attacks close together
	if stage == &"fall" and state == &"idle" and hp_ratio() <= float((DesireMoves.finale_json().get("fall", {}) as Dictionary).get("thin_at", 0.25)):
		gap_f = roundi(float(gap_f) * float((DesireMoves.finale_json().get("fall", {}) as Dictionary).get("thin_gap_mult", 2.0)))
	if last_gift_on and state == &"idle":
		gap_f = 30


# ------------------------------------------------------------------ her blows
func _attack_events() -> void:
	if move_id != &"":
		if runner.running:
			_move_events(runner.frame)
		return
	super()
	if not runner.running:
		return
	var f: int = runner.frame
	var j: Dictionary = DesireMoves.attack_json(attack_id)
	match attack_id:
		&"reach":
			_reach_events(f, j)
		&"gift1", &"gift2", &"gift3":
			_gift_events(f, j)
		&"last_gift":
			_last_gift_events(f)
		&"dive_bomb":
			_dive_events(f, j)
		&"wing_sweep", &"wing_slash":
			_band_events(f, j)
			if f == _sweep_at and FxSpawner.has_fx(&"finale_wing_sweep"):
				FxSpawner.spawn_in(get_tree(), &"finale_wing_sweep", visual.socket(&"chest"), facing, 0.0)
		&"gale":
			_gale_events(f, j)
		&"shard_ring":
			_shard_events(f, j)
		&"debris_throw":
			_throw_events(f, j)
		&"sky_lance":
			_lance_events(f, j)
		&"grab":
			_grab_events(f, j)


## Run 15 A, the Palm Reach (the template attack): she leans away, the halo goes gold, she glides in and STOPS stop_before_f ticks before the palm.
## Sound: two silent hooks. Camera: a small shake on the palm; the punish window is announced with Events.boss_punish.
func _reach_events(f: int, j: Dictionary) -> void:
	var d: AttackData = runner.data
	var lean_f: int = int(j.get("lean_f", 22))
	var glide_end: int = d.startup_f - int(j.get("stop_before_f", 5))
	if f == 1:
		hook(&"dsr_reach_windup")
		reach_glide_end_f = -1
	if hero == null:
		return
	if f < lean_f:
		_fx = clampf(_fx - float(facing) * float(j.get("lean_px_f", 0.5)), bounds.x, bounds.y)  # she leans away first
	elif f == lean_f:
		_face_hero()
		runner.facing = facing
		visual.set_tell(&"gold")
	if f >= lean_f and f < glide_end:
		var want: float = clampf(hero.global_position.x - float(facing) * float(j.get("stand_off_px", 50)), bounds.x, bounds.y)
		var left: int = maxi(1, glide_end - f)
		var step: float = minf(absf(want - _fx) / float(left), float(j.get("glide_max_px_f", 8.0)))
		_fx = move_toward(_fx, want, step)
	if f == glide_end:
		reach_glide_end_f = f
	if f >= d.startup_f and f < d.startup_f + d.active_f:
		hitbox.activate(reach_rect(), facing)  # lane C's claw reaches about 60 px past her feet: the blow is where the hand is
	if f == d.startup_f:
		hook(&"dsr_reach_hit")
		Events.camera_shake.emit(int(j.get("shake_px", 2)), int(j.get("shake_f", 8)))
		if FxSpawner.has_fx(&"finale_gift_palm"):
			FxSpawner.spawn_in(get_tree(), &"finale_gift_palm", visual.socket(&"palm"), facing, 0.0)


## Run 15 A: the Palm Reach's blow, facing-local: from her chest to 14 px past her hand (socket "palm"), never shorter than the data's rect.
func reach_rect() -> Rect2:
	var r: Array = ((DesireMoves.attack_json(&"reach").get("hit_rects", [[6, -76, 60, 72]]) as Array)[0]) as Array
	var base: Rect2 = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	var hand: Vector2 = visual.socket(&"palm") - global_position
	var reach_x: float = hand.x * float(facing) + 14.0
	if reach_x > base.end.x:
		base.size.x = reach_x - base.position.x
	return base


## Run 15 A: a sound GG has not picked yet (DESIRE_FIGHT.md section 9). Nothing plays; Beats' log and hers keep it.
func hook(id: StringName) -> void:
	hooks.append(id)
	if hooks.size() > 64:
		hooks.pop_front()
	Beats.hook_log.append(id)
	if Beats.hook_log.size() > 64:
		Beats.hook_log.pop_front()
	Beats.sound_hook.emit(&"desire", id)


## Run 15 A: "pose:<attack>" = her wind-up, strike and recovery poses (data "poses": [name, fallback] each) laid end to end over the attack's own
## startup / active / recovery ticks. A drawn pose is stretched to fit; a missing one falls back to an old clip ("clip@tick") or one held drawing ("#103").
func _has_anim_pose(a: StringName) -> bool:
	return true if (String(a).begins_with("pose:") or String(a).begins_with("move:")) else visual.has_anim_ext(a)


func _tickmap_pose(a: StringName) -> PackedInt32Array:
	var s: String = String(a)
	if s.begins_with("move:"):
		return _mv_map  # Run 16 A: a contract move's clips, laid out when it started
	if not s.begins_with("pose:"):
		return visual.tickmap_ext(a)
	var id: StringName = StringName(s.substr(5))
	var d: AttackData = runner.data if runner.data != null else DesireMoves.build(id)
	return pose_tickmap(id, [d.startup_f, d.active_f, d.recovery_f])


func pose_tickmap(id: StringName, lens: Array) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var poses: Array = DesireMoves.attack_json(id).get("poses", []) as Array
	for i: int in mini(lens.size(), poses.size()):
		var n: int = int(lens[i])
		var p: Array = poses[i] as Array
		var pose: StringName = StringName(String(p[0]))
		var fb: String = String(p[1]) if p.size() > 1 else "#0"
		# R47 begin: a Run 47 pose clip is fitted by the hold-range rule (hf < 0: the clip's own hold), not stretched
		if visual.is_r47_clip(pose):
			out.append_array(visual.r47_fit(pose, n, -1, -1, false))
			continue
		# R47 end
		if visual.has_anim(pose):
			var m: PackedInt32Array = visual.tickmap(pose)
			for t: int in n:
				out.append(m[mini(m.size() - 1, t * m.size() / maxi(1, n))] if not m.is_empty() else 0)
		elif fb.begins_with("#"):
			for t: int in n:
				out.append(int(fb.substr(1)))
		else:
			var m2: PackedInt32Array = visual.tickmap_ext(StringName(fb))
			for t: int in n:
				out.append(m2[mini(m2.size() - 1, t)] if not m2.is_empty() else 0)
	return out


## Three stepping palms, each pushed further: she glides in during the tell so the palm lands.
func _gift_events(f: int, j: Dictionary) -> void:
	var d: AttackData = runner.data
	if hero != null and f < d.startup_f:
		var want: float = hero.global_position.x - float(facing) * 54.0
		_fx = clampf(move_toward(_fx, want, float(j.get("lunge_px_f", 5))), bounds.x, bounds.y)
	if f == d.startup_f and FxSpawner.has_fx(&"finale_gift_palm"):
		FxSpawner.spawn_in(get_tree(), &"finale_gift_palm", visual.socket(&"palm"), facing, 0.0)


func _last_gift_events(f: int) -> void:
	if f == 1:  # the runner hands out frame 1 first (it advances before the events run)
		last_gift_tell.emit(true)
	if f == runner.data.startup_f + runner.data.active_f:
		last_gift_tell.emit(false)
	if f == runner.data.startup_f:
		Events.camera_shake.emit(3, 10)
		if FxSpawner.has_fx(&"finale_last_gift"):
			FxSpawner.spawn_in(get_tree(), &"finale_last_gift", visual.socket(&"palm"), facing, 0.0)


func _dive_events(f: int, j: Dictionary) -> void:
	var d: AttackData = runner.data
	var rise_f: int = int(j.get("rise_f", 12))
	if f == 1:  # the runner hands out frame 1 first (it advances before the events run)
		hurtbox.enabled = false
		air.close_wings()
	# Run 15 A (DESIRE_FIGHT.md dive_hang): she shoots up to hang_px over the floor, which keeps her in the top of the frame (she was 420 px up,
	# out of the frame for the whole wind-up), then slides over his spot and hangs there, head down: the shape at the top edge is the read.
	var hang_y: float = floor_y - float(j.get("hang_px", 200))
	if f < rise_f:
		_fy = move_toward(_fy, hang_y, float(j.get("climb_px_f", 20)))
		if hero != null:  # she rises over him, never off to the side (she stays near him and in the frame)
			_fx = clampf(move_toward(_fx, hero.global_position.x, float(j.get("slide_px_f", 24))), bounds.x, bounds.y)
	if f == rise_f and hero != null:
		_dive_x = hero.global_position.x
		if ledge_floor_x.is_valid():
			_dive_x = float(ledge_floor_x.call(_dive_x))
		_dive_x = clampf(_dive_x, bounds.x, bounds.y)
		facing = 1 if hero.global_position.x >= _fx else -1
		runner.facing = facing
		DesireFinaleHazards.FloorMark.spawn(get_tree(), Vector2(_dive_x, floor_y), 26, d.startup_f - rise_f + 2)  # a mark on the floor that stays until she lands, not a line through him
	if f >= rise_f and f < d.startup_f - 3:
		_fy = hang_y
		_fx = move_toward(_fx, _dive_x, float(j.get("slide_px_f", 24)))
	if f >= d.startup_f - 3 and f < d.startup_f:
		_fx = _dive_x
		_fy = lerpf(_fy, floor_y, 0.6)
	if f == d.startup_f:
		_fy = floor_y
		hurtbox.enabled = true
		air.open_wings()
		Events.camera_shake.emit(4, 12)
		if FxSpawner.has_fx(&"finale_dive_impact"):
			FxSpawner.spawn_in(get_tree(), &"finale_dive_impact", Vector2(_fx, floor_y), facing, 0.0)


func _band_events(f: int, j: Dictionary) -> void:
	if f != 1 or hero == null:
		return
	var d: AttackData = runner.data
	var cut_dir: int = 1 if hero.global_position.x >= global_position.x else -1
	var y: float = hero.global_position.y - 23.0
	var x0: float
	var w: int
	if stage == &"fall":
		x0 = box.position.x
		w = int(box.size.x)
	else:
		w = 720
		x0 = global_position.x - 360.0
	DesireFinaleHazards.Band.spawn(get_tree(), Vector2(x0, y), w, int(j.get("band_h", 54)), cut_dir, self, DesireMoves.damage_of(attack_id), d.startup_f, d.active_f)
	_sweep_at = d.startup_f


func _gale_events(f: int, j: Dictionary) -> void:
	if f == 1:  # the runner hands out frame 1 first (it advances before the events run)
		gale_dir = 1 if rng.randf() < 0.5 else -1
		gale.emit(gale_dir, runner.data.startup_f + int(j.get("blow_f", 120)))
	if f == runner.data.startup_f:
		gale_left = int(j.get("blow_f", 120))


func _shard_events(f: int, j: Dictionary) -> void:
	var d: AttackData = runner.data
	var n: int = int(j.get("shards", 6))
	if f == 1:  # the runner hands out frame 1 first (it advances before the events run)
		fan_landed = false
		shards.clear()
		_shard_i = 0
		for i: int in n:
			shards.append(DesireFinaleHazards.Shard.make(get_tree(), self, TAU * float(i) / float(n), float(j.get("orbit_px", 34)), float(j.get("speed_px_f", 3.5)), int(j.get("life_f", 140)), DesireMoves.damage_of(&"shard_ring"), int(j.get("reflect_damage", 14))))
		if FxSpawner.has_fx(&"finale_shard_ring"):
			FxSpawner.spawn_in(get_tree(), &"finale_shard_ring", visual.socket(&"chest"), facing, 0.0)
	var every: int = maxi(1, d.active_f / maxi(1, n))
	if f >= d.startup_f and (f - d.startup_f) % every == 0 and _shard_i < shards.size() and hero != null:
		var s: DesireFinaleHazards.Shard = shards[_shard_i]
		_shard_i += 1
		fan_landed = false
		if is_instance_valid(s):
			s.launch(hero.global_position + Vector2(0.0, -24.0))


func _throw_events(f: int, j: Dictionary) -> void:
	var d: AttackData = runner.data
	if hero == null or field == null:
		return
	var from: Vector2 = global_position + Vector2(float(facing) * 30.0, -60.0)
	var line_f: int = int(j.get("line_f", 26))
	if f == d.startup_f - line_f and F2Tunables.get_b(&"finale_throw_line", false):  # Run 15 A: her arm points; the line through him is off
		DesireFinaleHazards.TellLine.spawn(get_tree(), from, hero.global_position + Vector2(0.0, -24.0), line_f)
	if f == d.startup_f:
		var to: Vector2 = hero.global_position + Vector2(0.0, -24.0) - from
		var speed: float = float(j.get("speed_px_f", 7))
		var v: Vector2i = Vector2i((to.normalized() * speed).round())
		var flight: int = ceili(to.length() / speed) + 12
		var w: int = int(j.get("width", 88))
		var p: FallDebris = field.add_thrown(from - Vector2(float(w) * 0.5, 6.0), v, flight, w)
		DesireFinaleHazards.Thrown.spawn(get_tree(), p, self, DesireMoves.damage_of(&"debris_throw"), 1 if v.x >= 0 else -1)
		if FxSpawner.has_fx(&"finale_debris_throw"):
			FxSpawner.spawn_in(get_tree(), &"finale_debris_throw", from, facing, 0.0)


func _lance_events(f: int, j: Dictionary) -> void:
	if f != 1 or hero == null:
		return
	var d: AttackData = runner.data
	DesireFinaleHazards.Lance.spawn(get_tree(), Vector2(hero.global_position.x, box.position.y), int(box.size.y), int(j.get("half", 18)), self, DesireMoves.damage_of(&"sky_lance"), d.startup_f, d.active_f)


func _grab_events(f: int, j: Dictionary) -> void:
	var d: AttackData = runner.data
	if hero == null or f >= d.startup_f or f < int(j.get("rush_from_f", 20)):
		return
	var px: float = float(j.get("rush_px_f", 6))
	var want: Vector2 = hero.global_position + Vector2(-float(facing) * 44.0, 0.0)
	_fx = clampf(move_toward(_fx, want.x, px), bounds.x, bounds.y)
	_fy = move_toward(_fy, want.y, px)


# ------------------------------------------------------------------ parries
func _on_hero_parried(_victim: Node, hit: HitInfo, _perfect: bool) -> void:
	if hit == null or hit.attacker != self:
		return
	_streak_add()
	brain.on_parry()
	if state == &"tall":
		tall.on_parried(hit)
		return
	if state == &"crawl":
		crawl.on_parried(hit)
		return
	if state == &"sky":
		sky.on_parried(hit)
		return
	if attack_id == &"last_gift" and last_gift_on and state == &"attack":
		last_gift_on = false
		_stage_won()
		last_gift_tell.emit(false)
		last_gift_parried.emit()
		return
	if move_id != &"" and state == &"attack" and hit.projectile == null and StringName(String(mv.get("base", ""))) == &"feast" and not bool(mv.get("last", true)):
		feast_parries += 1  # a parried swoop is knocked off its line; the Feast goes on from where it is, and the last parry opens it
		var n: int = int(mv.get("pass", 1))
		runner.exit()
		add_hitstop(6)
		hook(&"dsr_parried")
		_feast_pass(n + 1)
		return
	if move_id != &"" and state == &"attack" and hit.projectile == null and StringName(String(mv.get("base", ""))) == &"grab":
		_clash()  # the Fall's set-piece on the contract: parried, they clash and it hangs open (180 ticks)
		gap_f = maxi(gap_f, 60)
		return
	if move_id != &"" and state == &"attack" and hit.projectile == null and StringName(String(mv.get("kind", "red"))) == &"gold":
		begin_parry_open()  # Run 16 A: every gold body blow of the contract opens it when parried
		return
	if attack_id == &"grab" and state == &"attack":
		_clash()
		return
	if attack_id == &"reach" and state == &"attack" and hit.projectile == null:
		begin_parry_open()
		return
	if attack_id in GIFTS and state == &"attack":
		gift_parries += 1
		if gift_parries == 3 and parry_streak == 0:
			gifts_healed += 1  # the chain's third parry completed a streak (Run 15: the streak heals, not the chain)
	if not shield_up:
		return
	if hit.projectile != null:
		hit.projectile.set(&"credited", true)
	crack_shield()


## Run 15 A (DESIRE_FIGHT.md section 2): each parry of her blows counts; a full streak heals him. A hit on him resets it (_on_hero_hurt).
func _streak_add() -> void:
	parry_streak += 1
	var need: int = int(F2Tunables.get_f(&"finale_parry_streak", 3.0))
	if need > 0 and parry_streak >= need:
		parry_streak = 0
		var heal: int = int(F2Tunables.get_f(&"finale_streak_heal", 1.0))
		# R63Z begin
		if R63ZLast.in_finale():  # Z1 (the lead, 00:40): no heal in the last fight, the parry streak's included
			heal = 0
		# R63Z end
		if heal > 0 and hero != null:
			hero.hp = mini(hero.hp + heal, hero.max_hp)
			streak_heals += 1
			hook(&"dsr_streak_heal")


func _on_hero_hurt(pos: Vector2, damage: int) -> void:
	super(pos, damage)
	parry_streak = 0
	brain.on_hero_hit()


func _on_attack_exited(a: AttackData, at: int) -> void:
	super(a, at)
	_end_punish()
	if move_id == &"veil":
		visual.visible = true
		halo_light.visible = true
	move_id = &""


# ------------------------------------------------------------------ Run 16 A: the brain's idle (plan, place, go) and the contract moves
## The Chamber between blows: it waits out its link or its breath (circling him), decides what comes next, goes to that move's start band
## (stalking, or the Veil when that is too far or it is out of the frame) and only then starts the tell (F8).
func _brain_idle() -> void:
	_face_hero()
	if not F2Tunables.get_b(&"desire_ai", true):
		_play_loop(&"idle")
		return
	var dist: float = absf(hero.global_position.x - global_position.x)
	var mid_string: bool = not brain.plan.is_empty() and bool(brain.plan[0].get("in_string", false))  # a string is one rhythm: a hit does not pause it
	if gap_f > 0 or (brain.mercy() and not mid_string and not last_gift_on):
		gap_f = maxi(0, gap_f - 1)
		_circle(dist)
		return
	if last_gift_on and brain.plan.is_empty():  # the phase's end: it goes to its range and winds up the Last Snatch, again and again, until it is parried
		brain.plan.append({"move": &"last_gift", "link": 0, "in_string": false, "cut": -1})
		brain.place_f = 0
	if forced_next != &"" or (not forced_queue.is_empty() and brain.plan.is_empty()):  # tests and tapes (the queue gives one move at a time)
		var fid: StringName = forced_next if forced_next != &"" else forced_queue.pop_front()
		forced_next = &""
		brain.record(DesireMoves.base_of(fid), hp_ratio())
		brain.plan.clear()
		if (DesireMoves.move_json(fid).get("sequence", []) as Array).is_empty():
			brain.plan.append({"move": fid, "link": 0, "in_string": false, "cut": -1})
			brain.place_f = 0
		else:
			_plan_sequence(fid)  # a string's id: its hits in their authored order
	if _stage_break_due and brain.plan.is_empty():
		_stage_break_due = false  # a stage line was crossed: it arches back and screams (no blow), the arena changes with it
		_run_move(DesireMoves.simple(&"stage_break", &"stage_break", 40), false)
		return
	var sp: Dictionary = (DesireMoves.brain_json().get("setpiece", {}) as Dictionary).get(String(stage), {}) as Dictionary
	var sp_id: StringName = StringName(String(sp.get("id", "")))
	if not gifts_forced and brain.plan.is_empty() and DesireMoves.built(sp_id) and hp_ratio() <= float(sp.get("at", 0.5)):
		if not _setpiece_breath:  # a held breath before it (critic, Build 2): it circles for a second, then lifts
			_setpiece_breath = true
			gap_f = 60
			return
		gifts_forced = true  # the phase's set-piece, forced once at half health: the Feast in the Hall, the Tempest on the Cloister
		brain.record(sp_id, hp_ratio())
		start_attack(sp_id)
		return
	var dp: Dictionary = (DesireMoves.brain_json().get("desperation", {}) as Dictionary).get(String(stage), {}) as Dictionary
	if stage == &"ledge" and gifts_forced and not starved and brain.plan.is_empty() and not dp.is_empty() and hp_ratio() <= float(dp.get("at", 0.2)) and health.hp > 0:
		starved = true  # the Falling Star, once at a fifth of its health: three Stoops in a row, then it is stuck for 90 ticks
		_plan_sequence(StringName(String(dp.get("id", ""))))
		return
	if stage == &"chamber" and gifts_forced and not starved and brain.plan.is_empty() and hp_ratio() <= float(dp.get("at", 0.2)) and health.hp > 0 and DesireMoves.built(&"feast"):
		if not _starve_screamed:  # it screams first (no blow): the whole thing is announced, 100 ticks before the first swoop
			_starve_screamed = true
			_run_move(DesireMoves.simple(&"stage_break", &"stage_break", 40), false)
			return
		starved = true  # Starving, once at a fifth of its health: the Feast with five swoops and a longer crash. No new drawings
		brain.record(&"feast", hp_ratio())
		feast_parries = 0
		_feast_total = int(DesireMoves.move_json(&"starve").get("passes_n", 5))
		_feast_pass(1)
		return
	if not brain.plan.is_empty() and bool(brain.plan[0].get("in_string", false)):
		var step: Dictionary = brain.plan.pop_front()  # a later hit of a string: from where it stands, in its authored order
		_start_move(StringName(String(step["move"])), int(step.get("cut", -1)), int(step.get("rec", -1)))
		return
	brain.hazards_alive = false
	var early: bool = stage == &"chamber" and hp_ratio() > 0.33  # Run 17 A (brief): never a second new threat in the first two health stages
	for hz: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		if hz is DesireBurst or hz is DesireHazards.Pillar or hz is DesireHazards.Sigil or hz is DesireHazards.SunPulse:
			brain.hazards_alive = true  # floor hazards; a feather already in the air is not a tell (except early in the Hall)
		elif early and hz is DesireHazards.Feather and not (hz as DesireHazards.Feather).reflected and _on_view(hz as Node2D):
			brain.hazards_alive = true
	if brain.hazards_alive and _hazard_wait < 150 and stage == &"chamber":  # (on the Cloister the Shed's quills stand for 150 ticks: only a second denial move waits for them)
		_hazard_wait += 1  # F4: one tell at a time; what it left in the world goes first
		_circle(dist)
		return
	_hazard_wait = 0
	if brain.plan.is_empty():
		var wall: float = minf(hero.global_position.x - bounds.x, bounds.y - hero.global_position.x) + 40.0
		_hopped = false
		brain.make_plan(hp_ratio(), brain.situation(dist, hero.global_position.y - (global_position.y - 40.0), wall))
		if brain.plan.is_empty():
			gap_f = 20
			return
	var id: StringName = StringName(String(brain.plan[0]["move"]))
	var band: Vector2 = brain.band_of(id)
	var framed: bool = in_frame()
	var c: Dictionary = DesireMoves.brain_json()
	var cut: int = int(brain.plan[0].get("cut", -1))
	var rec: int = int(brain.plan[0].get("rec", -1))
	# In its band it goes. Once it has made room for this plan (one hop, or one Veil) it goes from wherever he has let it get to: it never hops or
	# veils twice for one move (the human bot: a player who follows it turned the Last Snatch into 57 Veils in a row).
	if framed and ((dist >= band.x and dist <= band.y) or (_hopped and dist <= band.y + 60.0)):
		brain.plan.pop_front()
		_hopped = false
		_start_move(id, cut, rec)
		return
	brain.place_f += 1
	var far_edge: float = minf(minf(band.y, 300.0), F2Tunables.get_f(&"brain_frame_px", 500.0)) - 12.0  # never further than the frame allows
	var want: float = clampf(dist, minf(band.x + 12.0, far_edge), far_edge)
	var off: float = absf(dist - want)
	var late: bool = brain.place_f >= int(c.get("place_max_f", 90))
	# The Veil: its spot is too far to stalk to, it is out of the frame, a wall is in its way (it landed in his corner), or he will not let it get there.
	if dist < band.x and band.x - dist <= 90.0 and brain.place_f > 4 and not _hopped and not _place_blocked:
		# he is hugging it and its move wants room: it hops back out of his reach (14 ticks) and goes, instead of backing off for a second and a
		# half and veiling (the human bot: 16 Veils a run against a player who stays close)
		_hopped = true
		_run_move(DesireMoves.simple(&"evade_hop", &"evade_hop", int((DesireMoves.brain_json().get("hit_answer", {}) as Dictionary).get("hop_f", 14))), false)
		return
	var shot: bool = brain.shot_at() and off > 100.0  # he is shooting it from range: it does not walk into the fire, it veils in
	if brain.place_f > 8 and not _hopped and DesireMoves.built(&"veil") and (off > F2Tunables.get_f(&"brain_veil_px", 360.0) or (not framed and (off > 60.0 or brain.place_f > 40)) or _place_blocked or late or shot):
		if shot:
			brain.shots.clear()
		_place_blocked = false
		brain.place_f = 0
		_hopped = true  # it has made its room: after this Veil it goes
		var side: float = -1.0 if hero.global_position.x < global_position.x else 1.0  # by default it comes out on the side it is already on ...
		if brain.running():
			side = -side  # ... but a runner is cut off: it unwraps on the side he is running to
		var mid: float = clampf((band.x + far_edge) * 0.5, minf(110.0, far_edge), 280.0)
		_veil_x = hero.global_position.x - side * mid
		if _veil_x < bounds.x or _veil_x > bounds.y:
			_veil_x = hero.global_position.x + side * mid
		_veil_x = clampf(_veil_x, bounds.x, bounds.y)
		start_attack(&"veil")
		return
	if (late or (_hopped and brain.place_f > 30)) and framed:  # no Veil to use, or it has already made room once: it goes from where it is
		brain.plan.pop_front()
		_start_move(id, cut, rec)
		return
	var dir: float = float(facing) if dist > want else -float(facing)
	if off > 1.0:
		var before: float = _fx
		_move(dir * minf(brain.stalk_px(), off))
		_place_blocked = absf(_fx - before) < 0.01
	_play_loop(&"stalk" if visual.has_anim(&"stalk") else &"drift")


## Its breath: it keeps 150-220 px from him and watches. No blow can start from here.
func _circle(dist: float) -> void:
	var c: Array = DesireMoves.brain_json().get("circle_px_ledge" if stage == &"ledge" else "circle_px", [150, 220]) as Array
	var step: float = 3.0 if stage == &"ledge" else brain.stalk_px() * 0.6  # on the Cloister it keeps up with him as Run 15's hover did
	if dist > float(c[1]):
		_move(float(facing) * step)
		_play_loop(&"stalk" if visual.has_anim(&"stalk") else &"drift")
	elif dist < float(c[0]):
		_move(-float(facing) * step)
		_play_loop(&"stalk" if visual.has_anim(&"stalk") else &"drift")
	else:
		_play_loop(&"idle")


## F8: it is inside the camera's view (less a margin) and within TELL FRAME px of him across.
func in_frame() -> bool:
	if hero == null:
		return false
	var c: Dictionary = DesireMoves.brain_json()
	if absf(hero.global_position.x - global_position.x) > F2Tunables.get_f(&"brain_frame_px", float(c.get("frame_px", 500))):
		return false
	var cam: Camera2D = get_viewport().get_camera_2d() if get_viewport() != null else null
	if cam == null:
		return true
	var mid: Vector2 = cam.get_screen_center_position()
	var half: Vector2 = Vector2(320.0, 180.0) - Vector2.ONE * float(c.get("frame_pad_px", 24))
	var p: Vector2 = global_position + Vector2(0.0, -40.0)
	return absf(p.x - mid.x) <= half.x and absf(p.y - mid.y) <= half.y


func _log_tell(id: StringName) -> void:
	tell_log.append({"move": id, "dx": absf(hero.global_position.x - global_position.x) if hero != null else 0.0, "framed": in_frame(), "tick": frame_n})
	if tell_log.size() > 64:
		tell_log.pop_front()


## A contract move begins: its numbers are resolved (variant, F2 rows), its drawings laid over its ticks, and its tell announced.
func _start_move(id: StringName, rec_cut: int = -1, rec_set: int = -1) -> void:
	if not (DesireMoves.has_move(id) and DesireMoves.built(id)):
		start_attack(id)  # a Run 15 attack (tests and tapes still force them)
		return
	if id == &"last_gift":
		last_gifts += 1  # counted here: the brain starts contract moves without going through start_attack
		# Run 18 A (HALLFIX, the lead: "never a fight that can't finish"): after LAST SNATCH TRIES that were not parried it does not come
		# again: it is spent, and the phase leads on as if it had been parried (a player who cannot parry still sees the whole fight)
		if last_gift_on and stage == &"chamber" and last_gifts > int(F2Tunables.get_f(&"finale_last_snatch_tries", 3.0)):
			last_gift_on = false
			_stage_won()
			last_gift_tell.emit(false)
			last_gift_parried.emit()
			return
	if id == &"feast":
		feast_parries = 0
		_feast_total = 3
		_feast_pass(1)
		return
	# Run 17 A (the Rake landed 0-6%: a jump on the rhythm always cleared it): sometimes it holds its COCKED pose a beat longer (0, 6 or 12
	# ticks; the tell only ever grows, the mark still shows 30+ ticks before the blow). Reading its arm, not counting, is the answer.
	var extra: int = 0
	if id == &"rake" and stage == &"chamber":
		extra = ([0, 6, 12] as Array[int])[rng.randi() % 3]
	_run_move(DesireMoves.resolve(id, rec_cut, rec_set, extra), true)


## Plan an authored sequence (a string, the Falling Star): its hits in order. A hit that is not the last has its recovery cut (to the next hit's link,
## or to its own "recovery_cut_to"); the last may carry its own recovery ("recovery").
func _plan_sequence(id: StringName) -> void:
	var seq: Array = DesireMoves.move_json(id).get("sequence", []) as Array
	brain.plan.clear()
	for si: int in seq.size():
		var sd: Dictionary = seq[si]
		var last: bool = si + 1 >= seq.size()
		var cut: int = -1 if last else int(sd.get("recovery_cut_to", (seq[si + 1] as Dictionary).get("link", 8)))
		var mid: StringName = StringName(String(sd.get("move", "")))
		brain.plan.append({"move": mid, "link": int(sd.get("link", 0)), "in_string": si > 0, "cut": cut, "rec": int(sd.get("recovery", -1)) if last else -1})
		brain.record(DesireMoves.base_of(mid), hp_ratio())
	brain.place_f = 0


## Run a resolved move (DesireMoves.resolve / simple / resolve_pass): its drawings laid over its ticks, the runner started, and (for a blow) its
## tell announced with Events.boss_move_started. Its hop, its turn and its scream are not announced: they are not tells.
func _run_move(m: Dictionary, announce: bool, keep_facing: bool = false) -> void:
	runner.exit()
	var id: StringName = m["id"]
	move_id = id
	mv = m
	attack_id = id
	attacks_started[id] = int(attacks_started.get(id, 0)) + 1
	if not keep_facing:
		_face_hero()
	set_state(&"attack")
	visual.set_tell(&"")
	_rush_on = false
	_lunge_step = 0.0
	_lunge_pull = 0.0
	_mv_map = move_tickmap(mv)
	runner.start(DesireMoves.build_move(mv), facing)
	if announce:
		_log_tell(id)
		Events.boss_move_started.emit(self, id)


## One swoop of the Feast (DesireMoves.resolve_pass): low, high, low. The last one ends in the crash, where it lies open.
func _feast_pass(n: int) -> void:
	var starving: bool = _feast_total > 3
	var heights: Array = DesireMoves.move_json(&"starve").get("pass_heights", []) as Array
	var high: bool = (String(heights[n - 1]) == "high") if (starving and n - 1 < heights.size()) else n % 2 == 0
	_run_move(DesireMoves.resolve_pass(n, high, n >= _feast_total, int(DesireMoves.move_json(&"starve").get("recovery_ticks", 90)) if starving else -1, "starve" if starving else "feast", int(DesireMoves.move_json(&"starve").get("coil_ticks", 40)) if starving else -1), true)


## True on the move's tick `t` (the runner hands out frame 1 first, so a tick-0 event fires on frame 1).
func _at(f: int, t: int) -> bool:
	return f == maxi(t, 1)


## What it does on each tick of a contract move; WHEN is the contract's (data/bosses/desire_moves.json).
func _move_events(f: int) -> void:
	for s: Variant in (mv["sounds"] as Array):
		if _at(f, int((s as Array)[0])):
			hook((s as Array)[1] as StringName)  # silent until GG picks
	for cv: Variant in (mv["cameras"] as Array):
		var cd: Dictionary = cv
		if _at(f, int(cd.get("tick", 0))) and String(cd.get("op", "")) == "shake":
			Events.camera_shake.emit(int(cd.get("px", 1)), int(cd.get("ticks", 6)))
	var kind: StringName = StringName(String(mv["kind"]))
	if int(mv["tint_from"]) >= 0 and kind != &"none":  # F9: gold only on a gold blow, crimson on a red one; the colour waits for the body (F2)
		if _at(f, int(mv["tint_from"])):
			visual.set_tell(&"gold" if kind == &"gold" else &"red")
		if f == int(mv["tint_to"]):
			visual.set_tell(&"")
	if int(mv["punish_from"]) >= 0 and f == int(mv["punish_from"]):
		_begin_punish()
	var total: int = int(mv["total"])
	if int(mv["hit_off"]) >= 0 and int(mv["recovery"]) >= 24 and f == total - 10 and hero != null and not visual.has_anim(&"turn"):
		# it comes up out of its recovery already turning to him (it used to get up facing away and flip a tick later). Lane B's `turn` clip
		# replaces this when it lands.
		_face_hero()
		runner.facing = facing
	match StringName(String(mv["base"])):
		&"lunge", &"last_gift":
			_lunge_events(f)
		&"veil":
			_veil_events(f)
		&"rake", &"rake_back":
			_rake_events(f)
		&"grasp":
			_grasp_events(f)
		&"volley":
			_volley_events(f)
		&"feast":
			_feast_events(f)
		&"evade_hop":
			var ha: Dictionary = DesireMoves.brain_json().get("hit_answer", {}) as Dictionary
			_fx = clampf(_fx - float(facing) * float(ha.get("hop_px", 70)) / float(maxi(1, total)), bounds.x, bounds.y)
		_:
			if not DesireFall.events(self, StringName(String(mv["base"])), f):  # the Fall's moves (game/bosses/desire_fall.gd)
				DesireCloister.events(self, StringName(String(mv["base"])), f)  # the Cloister's moves (game/bosses/desire_cloister.gd)
	_danger_marks(f)


## Run 17 A: the Hall's danger marks, at the exact size of each blow's hitbox, from the contract's `mark_from` (30+ ticks before the blow) until
## it is live. They follow its aim until the lock, then stay fixed: what is marked is what will hurt.
var danger_mark: DesireFinaleHazards.DangerMark = null
var marks_shown: Array[Dictionary] = []  ## tests: {move, from, active, rects}


var _mark_hold: bool = false
## Run 17 A (brief: the Fall opens with 3-5 s of steering left and right with nothing attacking): ticks of that opening still to run.
var fall_open_left: int = 0  ## the Rake's mark stays up for its Backhand (one mark, two sweeps)


func _danger_marks(f: int) -> void:
	var base: StringName = StringName(String(mv["base"]))
	if base == &"rake_back":
		if f >= int(mv["hit_on"]) and is_instance_valid(danger_mark):
			danger_mark.queue_free()  # the second sweep has landed: the shared mark goes
			danger_mark = null
			_mark_hold = false
		return
	if _mark_hold and base != &"rake":  # the string broke off before its Backhand: the held mark goes
		_mark_hold = false
		if is_instance_valid(danger_mark):
			danger_mark.queue_free()
		danger_mark = null
	var from: int = int(mv.get("mark_from", -1))
	if from < 0 or not (stage in [&"chamber", &"ledge", &"fall"]) or bool(mv.get("feint", false)):
		return
	var hit_on: int = int(mv["hit_on"])
	var lock: int = int(mv.get("aim_lock", -1))
	var until: int = hit_on + (14 if base == &"volley" else (8 * 4 + rain_fall_f() + 2 if base == &"rain" else 0))
	if f == from:
		if is_instance_valid(danger_mark):
			danger_mark.queue_free()
		_mark_hold = base == &"rake" and not brain.plan.is_empty() and StringName(String(brain.plan[0].get("move", ""))) == &"rake_back"
		danger_mark = DesireFinaleHazards.DangerMark.spawn(get_tree(), danger_rects(base, f), (until - from) + (120 if _mark_hold else 0), DesireFinaleHazards.DangerMark.shape_for(base), facing if base != &"plunge" else (1 if (mv["aim"] as Vector2).x >= _fx else -1) if mv.has("aim") else facing)  # Run 18 A: in the shape of its attack, never a box
		marks_shown.append({"move": mv["id"], "from": f, "active": hit_on, "rects": danger_mark.rects.duplicate()})
	elif is_instance_valid(danger_mark) and f > from and f < until and (lock < 0 or f <= lock):
		danger_mark.set_rects(danger_rects(base, f))
		if not marks_shown.is_empty():
			marks_shown[-1]["rects"] = danger_mark.rects.duplicate()
	if f >= until and is_instance_valid(danger_mark) and not _mark_hold:
		danger_mark.queue_free()
		danger_mark = null


## How many ticks a Shedding Rain feather takes from its release to the deck (the mark stays until the last one lands).
func rain_fall_f() -> int:
	var hz: Dictionary = ((mv["hazards"] as Array)[0]) as Dictionary if mv.has("hazards") and not (mv["hazards"] as Array).is_empty() else {}
	return ceili(maxf(1.0, floor_y - global_position.y + 30.0) / maxf(0.5, float(hz.get("fall_px_t", 3.0)))) if stage == &"ledge" else 0


## Where each Hall blow will hurt, in world space (the same numbers its hitbox and hazards use).
func danger_rects(base: StringName, f: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var fy: float = global_position.y
	var fc: float = float(facing)
	match base:
		&"lunge", &"last_gift":
			var r: Rect2 = (mv["rects"] as Array)[0]["rect"] as Rect2 if not (mv["rects"] as Array).is_empty() else Rect2(16, -50, 56, 42)
			var to: float = lunge_to
			if f < int(mv["aim_lock"]) and hero != null:  # its aim until the lock: the same rule the lock uses
				var ahead: float = (hero.global_position.x - _fx) * fc
				var travel: float = clampf(ahead + F2Tunables.get_f(&"mv_lunge_overshoot", 96.0), 60.0, F2Tunables.get_f(&"mv_lunge_max_travel", 360.0))
				to = clampf(_fx + fc * travel, bounds.x, bounds.y)
				if ahead > 80.0 and absf(to - hero.global_position.x) < 70.0:
					to = clampf(hero.global_position.x - fc * 64.0, bounds.x, bounds.y)
			var a: float = _fx + fc * r.position.x
			var b: float = to + fc * (r.position.x + r.size.x)
			out.append(Rect2(minf(a, b), fy + r.position.y, absf(b - a), r.size.y))
		&"rake":
			var r: Rect2 = (mv["rects"] as Array)[0]["rect"] as Rect2 if not (mv["rects"] as Array).is_empty() else Rect2(4, -30, 76, 30)
			var gap: float = absf(hero.global_position.x - _fx) if hero != null else 999.0
			var step: float = clampf(gap - RAKE_GAP, 0.0, float((mv["motion"] as Dictionary).get("step_in_px", 24)))
			var a: float = _fx + fc * r.position.x
			var b: float = _fx + fc * (r.position.x + r.size.x + step)
			if _mark_hold:  # the Backhand comes after it: one mark for both sweeps (it steps in again, its arm a little higher)
				var bm: Dictionary = DesireMoves.move_json(&"rake_back")
				var br: Array = (((bm.get("hitboxes", []) as Array)[0]) as Dictionary).get("rect", [4, -34, 76, 34]) as Array
				var bstep: float = float((bm.get("motion", {}) as Dictionary).get("step_in_px", 24))
				b = _fx + fc * (maxf(r.position.x + r.size.x + step, float(br[0]) + float(br[2]) + step + bstep))
				out.append(Rect2(minf(a, b), fy + minf(r.position.y, float(br[1])), absf(b - a), maxf(r.size.y, float(br[3]))))
			else:
				out.append(Rect2(minf(a, b), fy + r.position.y, absf(b - a), r.size.y))
		&"grasp":
			var hz: Dictionary = ((mv["hazards"] as Array)[0]) as Dictionary if not (mv["hazards"] as Array).is_empty() else {}
			var r: Array = hz.get("rect", [-13, -40, 26, 40]) as Array
			for x: float in grasp_spots:
				out.append(Rect2(x + float(r[0]), floor_y + float(r[1]), float(r[2]), float(r[3])))
		&"plunge":  # its line through the air: the blow's box at each step along it, from where it coils to where it ends
			var r4: Rect2 = (mv["rects"] as Array)[0]["rect"] as Rect2 if not (mv["rects"] as Array).is_empty() else Rect2(16, -50, 56, 42)
			var mo4: Dictionary = mv["motion"] as Dictionary
			var from4: Vector2 = Vector2(_fx, _fy)
			var aim4: Vector2 = (mv["aim"] as Vector2) if mv.has("aim") else ((hero.global_position + Vector2(0.0, 5.0)) if hero != null else from4)
			var line4: Vector2 = aim4 - from4
			var reach4: float = minf(line4.length() + float(mo4.get("overshoot_px", 60)), float(mo4.get("max_travel_px", 340)))
			var dir4: Vector2 = line4.normalized() if line4.length() > 1.0 else Vector2(float(facing), 0.0)
			var fc4: float = 1.0 if dir4.x >= 0.0 else -1.0
			# Run 17 A (the lead, walk_final2: "a staircase of stacked bars"): one continuous diagonal band. 4 px columns across what the blow's box
			# sweeps, each column the box's height at the point of the line above it: the same footprint, drawn as one slanted glow
			var end4: Vector2 = from4 + dir4 * reach4
			var bx0: float = minf(from4.x, end4.x) + (r4.position.x if fc4 > 0.0 else -r4.position.x - r4.size.x)
			var bx1: float = maxf(from4.x, end4.x) + (r4.position.x + r4.size.x if fc4 > 0.0 else -r4.position.x)
			var span4: float = maxf(1.0, absf(end4.x - from4.x))
			var cx4: float = floorf(bx0)
			while cx4 < bx1:
				# where the box's leading part is over this column: the point of the line whose box covers it (clamped to the ends)
				var lead: float = r4.position.x + r4.size.x * 0.5
				var t4: float = clampf(((cx4 + 2.0 - fc4 * lead) - from4.x) / (end4.x - from4.x) if absf(end4.x - from4.x) > 0.5 else 0.0, 0.0, 1.0)
				var py: float = from4.y + (end4.y - from4.y) * t4
				out.append(Rect2(cx4, py + r4.position.y, minf(4.0, bx1 - cx4), r4.size.y))
				cx4 += 4.0
			if span4 < 8.0:  # it dives straight down or up: one tall box over the whole path
				out.clear()
				out.append(Rect2(bx0, minf(from4.y, end4.y) + r4.position.y, bx1 - bx0, absf(end4.y - from4.y) + r4.size.y))
		&"lance":  # the hollow column where it will stand: his x at the lock, the full height of the fall's box
			var hz5: Dictionary = ((mv["hazards"] as Array)[0]) as Dictionary if not (mv["hazards"] as Array).is_empty() else {}
			var half5: float = float(hz5.get("half_px", 12))
			var lx: float = float(mv["lx"]) if mv.has("lx") else (hero.global_position.x if hero != null else _fx)
			out.append(Rect2(lx - half5, box.position.y, half5 * 2.0, box.size.y))
		&"stoop":  # the dive's path: from where it hangs down to the deck at its landing spot (the spear 28 px wide, slanting dive_side_px)
			var mo: Dictionary = mv["motion"] as Dictionary
			var r: Rect2 = (mv["rects"] as Array)[0]["rect"] as Rect2 if not (mv["rects"] as Array).is_empty() else Rect2(-14, -58, 28, 58)
			var tx: float = (mv["to"] as Vector2).x if mv.has("to") else (hero.global_position.x if hero != null else _fx)
			var side: float = float(mv.get("side", 1.0))
			var x_lo: float = minf(tx, tx + side * float(mo.get("dive_side_px", 36))) + r.position.x
			var x_hi: float = maxf(tx, tx + side * float(mo.get("dive_side_px", 36))) + r.position.x + r.size.x
			var top: float = floor_y - float(mo.get("hang_px", 128)) + r.position.y
			out.append(Rect2(x_lo, top, x_hi - x_lo, floor_y - top))
		&"scythe":  # the wing's edge, carried travel_px along its line at its height
			var mo2: Dictionary = mv["motion"] as Dictionary
			var r2: Rect2 = (mv["rects"] as Array)[0]["rect"] as Rect2 if not (mv["rects"] as Array).is_empty() else Rect2(0, -32, 70, 24)
			var a2: float = _fx + fc * r2.position.x
			var b2: float = _fx + fc * (r2.position.x + r2.size.x + float(mo2.get("travel_px", 320)))
			out.append(Rect2(minf(a2, b2), global_position.y + r2.position.y, absf(b2 - a2), r2.size.y))
		&"rain":  # a column for each drop, from where it is let go down to its spot on the deck
			var hz3: Dictionary = ((mv["hazards"] as Array)[0]) as Dictionary if not (mv["hazards"] as Array).is_empty() else {}
			var fr3: Array = hz3.get("rect", [-7, -9, 14, 18]) as Array
			var xs: Array = mv["xs"] as Array if mv.has("xs") else []
			if xs.is_empty() and hero != null:
				var n3: int = int(hz3.get("count", 5))
				var from_side: float = 1.0 if _fx >= hero.global_position.x else -1.0
				for i: int in n3:
					xs.append(hero.global_position.x + from_side * (float(n3 - 1) * 0.5 - float(i)) * float(hz3.get("spacing_px", 60)))
			var top3: float = global_position.y - 20.0
			for x3: Variant in xs:
				if DesireCloister._has_deck(self, float(x3)):
					out.append(Rect2(float(x3) + float(fr3[0]), top3, float(fr3[2]), floor_y - top3))
		&"volley":
			var hz: Dictionary = ((mv["hazards"] as Array)[0]) as Dictionary if not (mv["hazards"] as Array).is_empty() else {}
			var hs: Array = hz.get("heights", [-8, -16, -24]) as Array
			var fr: Array = hz.get("rect", [-7, -5, 14, 10]) as Array
			var top: float = floor_y + float(hs[hs.size() - 1]) + float(fr[1])
			var bot: float = floor_y + float(hs[0]) + float(fr[1]) + float(fr[3])
			var org: Array = hz.get("origin", [30, -62]) as Array
			var ox: float = _fx + fc * float(org[0])
			var x0: float = ox + fc * float(int(hz.get("level_px", 70)))
			var x1: float = bounds.y + 60.0 if facing > 0 else bounds.x - 60.0
			out.append(Rect2(minf(x0, x1), top, absf(x1 - x0), bot - top))
			# the dive from the wing tip to the lanes (it was unmarked: the mobile style was hit there, close in)
			var dtop: float = global_position.y + float(org[1]) + float(fr[1])
			out.append(Rect2(minf(ox, x0) - 7.0, dtop, absf(x0 - ox) + 14.0, bot - dtop))
	return out


## The Rake and its Backhand: a flat arc at ankle height. It faces him until its arm is cocked (the lock), then steps in with the swing. The Backhand
## keeps the Rake's facing: it is the same arm coming back.
func _rake_events(f: int) -> void:
	var hit_on: int = int(mv["hit_on"])
	var hit_off: int = int(mv["hit_off"])
	if StringName(String(mv["base"])) == &"rake" and f <= maxi(1, int(mv["aim_lock"])) and hero != null:
		_face_hero()
		runner.facing = facing
	# The two silhouettes never merge (critic, Build 2: the Maul played standing inside him): its body stays GAP px from his. It leans back in
	# the wind-up if he walks into it, and its step into the swing stops short of him.
	var gap: float = absf(hero.global_position.x - _fx) if hero != null else 999.0
	if f < hit_on - 1 and gap < RAKE_GAP:
		_fx = clampf(_fx - float(facing) * minf(2.0, RAKE_GAP - gap), bounds.x, bounds.y)
	if f >= hit_on - 1 and f < hit_off - 1:  # one tick ahead of the hit check (see the Snatch)
		var step: float = float((mv["motion"] as Dictionary).get("step_in_px", 24)) / float(maxi(1, hit_off - hit_on))
		_fx = clampf(_fx + float(facing) * clampf(gap - RAKE_GAP, 0.0, step), bounds.x, bounds.y)


## The Grasp: at the lock the floor cracks where he stands and to both sides (the marks), on the slam they burst. Nothing bursts within 40 px of
## its own body: beside it is safe, and it is stuck by its arms while they stand. (The burst is drawn with the Run 15 column until claws are drawn.)
func _grasp_events(f: int) -> void:
	if f < int(mv["aim_lock"]) and hero != null:
		_face_hero()
		runner.facing = facing
	if f != int(mv["aim_lock"]) or hero == null:
		return
	var hz: Dictionary = ((mv["hazards"] as Array)[0]) as Dictionary if not (mv["hazards"] as Array).is_empty() else {}
	var r: Array = hz.get("rect", [-13, -84, 26, 84]) as Array
	# Run 17 A: ONE band of claws under him (count x spacing px, 130 wide), clamped inside the arena and shifted off its own body, so the way out
	# is to run out of it, dash through it before the burst, or stand on a balcony tier above it (it was 3 claws 88 px apart: 0% landed)
	var n: int = int(hz.get("count", 3))
	var sp: float = float(hz.get("spacing_px", 88))
	var half: float = sp * float(n - 1) * 0.5
	var c: float = clampf(hero.global_position.x, bounds.x - 30.0 + half, bounds.y + 30.0 - half)
	var keep_off: float = 56.0 + float(r[2]) * 0.5  # Run 17: a pocket beside its body is safe (it pushes him out of its body at ~30 px, so 40 left him no floor between: 71% on the parry style)
	if absf(c - global_position.x) < half + keep_off:
		var away: float = 1.0 if c >= global_position.x else -1.0
		var c2: float = global_position.x + away * (half + keep_off)
		if c2 - half >= bounds.x - 30.0 and c2 + half <= bounds.y + 30.0:
			c = c2
	var offs: Array[float] = []
	for k: int in n:
		offs.append(c - half + sp * float(k) - hero.global_position.x)
	var placed: Array[float] = []
	for o: float in offs:
		var x: float = hero.global_position.x + o
		if x < bounds.x - 30.0 or x > bounds.y + 30.0 or absf(x - global_position.x) < keep_off:
			continue
		var dup: bool = false
		for p: float in placed:
			if absf(p - x) < sp * 0.5:  # Run 17: the band's claws are 26 px apart (30 dropped every other one)
				dup = true
		if dup:
			continue
		placed.append(x)
		# Critic, Build 2 (hard fail: a cream column of light that hid him, dashed bars, a dotted line): a crack, then crimson spikes no taller than his
		# waist, behind him (game/bosses/desire_burst.gd), until lane B's pale claws are drawn
		DesireBurst.spawn(get_tree(), Vector2(x, floor_y), self, int(runner.data.damage), int(mv["hit_on"]) - int(mv["aim_lock"]), int(hz.get("stand_ticks", 36)), float(r[2]) * 0.5, float(-int(r[1]))).claw = true  # Run 17: 26 x 40 px each, from the contract
	grasp_spots = placed


## The Volley: three feathers (five below half), each aimed a little ahead of where he is going. Gold: parry one and it flies back.
func _volley_events(f: int) -> void:
	if f < int(mv["hit_on"]) and hero != null:
		_face_hero()
		runner.facing = facing
	var hz: Dictionary = ((mv["hazards"] as Array)[0]) as Dictionary if not (mv["hazards"] as Array).is_empty() else {}
	var five: bool = mv["id"] == &"volley_five"
	var n: int = 5 if five else int(hz.get("count", 3))
	var rel: Array = hz.get("release", [40, 46, 52]) as Array
	var every: int = maxi(1, int(rel[1]) - int(rel[0])) if rel.size() > 1 else 6  # tight: one jump, one dash or one parry answers the whole volley
	var i: int = (f - int(mv["hit_on"])) / every if f >= int(mv["hit_on"]) else -1
	if i < 0 or i >= n or (f - int(mv["hit_on"])) % every != 0 or hero == null:
		return
	if i == 0:
		fan_landed = false
	var org: Array = hz.get("origin", [30, -62]) as Array
	var origin: Vector2 = global_position + Vector2(float(facing) * float(org[0]), float(org[1]))
	# They fly LEVEL, a ladder of three heights over the floor (the strip: three on one line read as one feather; the bot: a feather aimed down
	# from its wing is at a different height wherever he has moved to, so a jump went into it). Level, low and tight: one jump clears the lot.
	var hs: Array = hz.get("heights", [-8, -16, -24]) as Array
	var lane_y: float = floor_y + float(hs[i % hs.size()])
	var speed: float = F2Tunables.get_f(&"mv_volley_speed", float(hz.get("speed_px_t", 6.4)))
	# It leaves the wing tip on the snap (critic, Build 2: they came out of the floor in front of it), dives to its lane over level_px and then flies level
	var drop: Vector2 = Vector2(float(hz.get("level_px", 70)), lane_y - origin.y)
	var deg: float = clampf(rad_to_deg(atan2(drop.y, drop.x)), 0.0, 45.0)
	var live: DesireHazards.Feather = DesireHazards.Feather.spawn(get_tree(), origin, facing, deg, speed, int(hz.get("life_ticks", 170)), int(runner.data.damage), self)
	_volley_live.append({"f": live, "at": frame_n + ceili(drop.length() / maxf(speed, 0.1)), "y": lane_y, "speed": speed})
	volley_shots += 1


## The Volley's feathers level off into their lanes once they are down from the wing tips.
func _volley_tick() -> void:
	for i: int in range(_volley_live.size() - 1, -1, -1):
		var e: Dictionary = _volley_live[i]
		var fo: Variant = e["f"]
		if not is_instance_valid(fo) or (fo as DesireHazards.Feather).reflected:  # Run 17 A: check BEFORE the cast (a freed feather made the cast fail every tick and cut the rest of its tick short: it stopped moving)
			_volley_live.remove_at(i)
			continue
		var fe: DesireHazards.Feather = fo as DesireHazards.Feather
		if frame_n >= int(e["at"]):
			fe.vel = Vector2(signf(fe.vel.x) * float(e["speed"]), 0.0)
			fe._pos.y = float(e["y"])
			fe._set_art()
			_volley_live.remove_at(i)


## The Feast, one swoop: it lifts (the first time) or turns and coils at the end of the last pass, low or high; at the lock its line is fixed
## (through him, up to pass_px, inside the arena); it flies on the hit ticks; after the last pass it ploughs into the floor.
func _feast_events(f: int) -> void:
	var w: int = int(mv["windup"])
	var s: int = int(mv["strike"])
	var mo: Dictionary = mv["motion"] as Dictionary
	var high: bool = bool(mv["high"])
	var high_px: float = float(mo.get("high_px", 84))  # how far over HIS floor the high swoop flies (84: it clears a standing hero by about 34 px; it was 62 and clipped him)
	if f < int(mv["aim_lock"]) and hero != null:
		_face_hero()
		runner.facing = facing
		if int(mv["pass"]) == 1:  # it takes its place at the edge of the frame on its side of him, and lifts
			var side: float = 1.0 if _fx >= hero.global_position.x else -1.0
			var spot: float = clampf(hero.global_position.x + side * 250.0, bounds.x, bounds.y)
			_fx = move_toward(_fx, spot, 9.0)  # fast: a player who walks after it must not keep it close (the swoop's timing is read from its distance)
			_fy = move_toward(_fy, floor_y - 60.0, 4.0)
		else:
			_fy = move_toward(_fy, floor_y - (high_px if high else 0.0) - 30.0, 5.0)  # the coil hangs a little over its line
	if f == int(mv["aim_lock"]):
		# Its line is fixed here. "Low" and "high" are measured from the floor HE stands on (the human bot: the high swoop hit a hero who stood on
		# raised floor by a wall 9 times: it cleared the Hall's floor, not his).
		var ground: float = floor_y
		if hero != null and hero.is_on_floor():
			ground = clampf(hero.global_position.y, floor_y - 200.0, floor_y)
		_swoop_y = ground - (high_px if high else 0.0)
		var to: float = clampf(_fx + float(facing) * float(mo.get("pass_px", 520)), bounds.x, bounds.y)
		if hero != null:
			# It never leaves the camera's view in a move (the lead, on the Feast's strip: it flew out past the edge and turned off screen). Each swoop
			# ends at most eyond_px past him, so he and its turn point always fit in one frame with room at both edges.
			var ahead: float = (hero.global_position.x - _fx) * float(facing)
			var reach: float = maxf(ahead, 0.0) + float(mo.get("beyond_px", 210))
			to = clampf(_fx + float(facing) * minf(reach, float(mo.get("pass_px", 520))), bounds.x, bounds.y)
		if bool(mv["last"]) and hero != null:
			# the crash: it must not end on top of him. Its slide adds 1.5 steps; if that leaves it within 90 px of him it carries on past him to
			# 110 px, or (a wall) stops 110 px short.
			var hx: float = hero.global_position.x
			var end: float = to + (to - _fx) / float(maxi(1, s)) * 1.5
			if absf(end - hx) < 90.0:
				var past: float = hx + float(facing) * 110.0
				end = past if (past >= bounds.x and past <= bounds.y) else hx - float(facing) * 110.0
				to = _fx + (end - _fx) / (1.0 + 1.5 / float(maxi(1, s)))
		_lunge_step = (to - _fx) / float(maxi(1, s))
		# Its claws reach where he stood at the lock on the SAME tick whatever the distance (6 ticks into the flight), then it carries on to its turn
		# point: the swoop is timed from its launch, not from how far away it happened to be (the human bot was hit 0 to 17 ticks into it).
		_swoop_from = _fx
		_swoop_to = to
		_swoop_mid = _fx
		if hero != null and (hero.global_position.x - _fx) * float(facing) > 70.0:
			_swoop_mid = hero.global_position.x - float(facing) * 64.0
	if f > int(mv["aim_lock"]) and f < w - 1:
		_fy = move_toward(_fy, _swoop_y, 6.0)
	if f >= w - 1 and f < w + s - 1:  # one tick ahead of the hit check (see the Snatch)
		_fy = _swoop_y
		var k: int = f - (w - 1) + 1  # 1 .. s
		if _swoop_mid != _swoop_from and k <= 6:
			_fx = lerpf(_swoop_from, _swoop_mid, float(k) / 6.0)
		elif _swoop_mid != _swoop_from:
			_fx = lerpf(_swoop_mid, _swoop_to, float(k - 6) / float(maxi(1, s - 6)))
		else:
			_fx = clampf(_fx + _lunge_step, bounds.x, bounds.y)
	elif f >= w + s:
		_fy = move_toward(_fy, floor_y, 16.0)
		if f < w + s + 10:
			_fx = clampf(_fx + _lunge_step * 0.15, bounds.x, bounds.y)

## The Snatch (the bar move). It may still turn to him until it draws its arms back (tick 10); at the aim lock the landing spot is fixed: where he
## stands then plus the overshoot, inside the arena and its reach. From the lock it cannot turn or re-aim (F11). It travels on the hit ticks.
func _lunge_events(f: int) -> void:
	if bool(mv["feint"]):
		if f >= int(mv["windup"]):  # the hop back out of the coil
			_fx = clampf(_fx - float(facing) * 40.0 / float(maxi(1, int(mv["recovery"]))), bounds.x, bounds.y)
		return
	var hit_on: int = int(mv["hit_on"])
	var hit_off: int = int(mv["hit_off"])
	if f == 1 and mv["base"] == &"last_gift":
		last_gift_tell.emit(true)  # the room dims while the Last Snatch gathers
	if f < 10 and hero != null:
		_face_hero()
		runner.facing = facing
	if f == 1 and hero != null:  # started on top of him (the last hit of the Maul, a player who followed its hop): it pulls back as it draws its arms
		_lunge_pull = clampf(100.0 - absf(hero.global_position.x - _fx), 0.0, 70.0) / 12.0
	if f <= 12 and _lunge_pull > 0.0:
		_fx = clampf(_fx - float(facing) * _lunge_pull, bounds.x, bounds.y)
	if f == int(mv["aim_lock"]):
		var ahead: float = ((hero.global_position.x - _fx) * float(facing)) if hero != null else 120.0
		var travel: float = clampf(ahead + F2Tunables.get_f(&"mv_lunge_overshoot", 96.0), 60.0, F2Tunables.get_f(&"mv_lunge_max_travel", 360.0))
		lunge_to = clampf(_fx + float(facing) * travel, bounds.x, bounds.y)
		if hero != null and ahead > 80.0 and absf(lunge_to - hero.global_position.x) < 70.0:
			# a wall (or its reach) would stop it on top of him: it lands short instead, claws on him, its body clear of his (the strip: he stood
			# inside its drawing for the whole recovery). Cornered, it does not push through him.
			lunge_to = clampf(hero.global_position.x - float(facing) * 64.0, bounds.x, bounds.y)
		_lunge_step = (lunge_to - _fx) / float(maxi(1, hit_off - hit_on))
	# The runner checks the hitbox BEFORE this tick's events move it, so the travel runs one tick ahead of the hit ticks: the blow is checked at
	# every place it reaches, the last one included (the human bot: cornered, its claws landed on him one tick after the hitbox had gone off, and
	# the Last Snatch could neither hit nor be parried).
	if f >= hit_on - 1 and f < hit_off - 1:
		_fx = clampf(_fx + _lunge_step, bounds.x, bounds.y)
	elif f >= hit_off and f < hit_off + 8:
		_fx = clampf(_fx + float(facing) * float((mv["motion"] as Dictionary).get("skid_px", 10)) / 8.0, bounds.x, bounds.y)


## The Veil: the teleport as two clips. It never hurts and nothing can hurt it while it is thin; it unwraps at the spot the brain chose, facing him.
func _veil_events(f: int) -> void:
	if f == int(mv["hurtbox_off"]):
		hurtbox.enabled = false
	if f == int(mv["windup"]):
		visual.visible = false
		halo_light.visible = false
		veils += 1
		_fx = _veil_x
	if f == int(mv["windup"]) + int(mv["strike"]):
		_face_hero()
		runner.facing = facing
		visual.visible = true
		halo_light.visible = true
	if f == int(mv["hurtbox_on"]):
		hurtbox.enabled = true


## True when the drawing now shown carries the named socket (DesireVisual.socket answers with its feet when it does not).
func _drawing_has(sock: StringName) -> bool:
	var meta: Dictionary = DesireVisual.meta()
	var names: Array = meta.get("frame_names", []) as Array
	if visual.drawing < 0 or visual.drawing >= names.size():
		return false
	return ((meta.get("sockets", {}) as Dictionary).get(String(names[visual.drawing]), {}) as Dictionary).has(String(sock))


## Hit while it was idle, stalking or breathing (DESIRE_FIGHT.md 2.5): it flinches (the `hurt` clip), and by the brain's dice it hops back out of
## reach, or answers with its close move at its full tell, or carries on. A shot never makes it hop: the shot read (the Veil in) answers those.
func _answer_hit(ranged: bool) -> void:
	_flinch_f = 10
	visual.play(&"hurt")
	if ranged:
		return
	var dist: float = absf(hero.global_position.x - global_position.x)
	match brain.answer_hit(dist):
		&"hop":
			brain.plan.clear()
			_flinch_f = 0
			_run_move(DesireMoves.simple(&"evade_hop", &"evade_hop", int((DesireMoves.brain_json().get("hit_answer", {}) as Dictionary).get("hop_f", 14))), false)
		&"counter":
			var opener: StringName = StringName(String(((DesireMoves.brain_json().get("strings", {}) as Dictionary).get(String(stage), {}) as Dictionary).get("opener", "")))
			if opener != &"" and DesireMoves.built(opener) and not brain.mercy():
				brain.plan.clear()
				brain.record(opener, hp_ratio())
				brain.plan.append({"move": opener, "link": 0, "in_string": false, "cut": -1})
				brain.place_f = 0
				gap_f = 0


func _begin_punish() -> void:
	if punish_on:
		return
	punish_on = true
	Events.boss_punish.emit(self, true)
	_halo_off_when_low()


func _end_punish() -> void:
	if not punish_on:
		return
	punish_on = false
	Events.boss_punish.emit(self, false)


## The drawing for every tick of a contract move: its clips end to end. A clip lane B has drawn at the contract's length is used tick for tick; a
## shorter variant drops ticks from the clip's HOLD drawing; a clip not drawn yet falls back to the nearest Run 15 pose (desire.json >
## finale.brain.fallback_clips), stretched.
func move_tickmap(m: Dictionary) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var fb: Dictionary = DesireMoves.brain_json().get("fallback_clips", {}) as Dictionary
	var last: int = visual.drawing
	for sv: Variant in (m["segs"] as Array):
		var seg: Dictionary = sv
		var n: int = int(seg["ticks"])
		var clip: StringName = StringName(String(seg["clip"]))
		# R47 begin: a Run 47 clip (its row is ON) is fitted to the move's ticks by the hold-range / ext-loop rule: the drawn clip 1:1, ticks dropped from its
		# hold only, extra ticks on its ext loop; never one held drawing, never every drawing squeezed. Same ticks, tells and timings.
		if clip != &"" and visual.is_r47_clip(clip):
			out.append_array(visual.r47_fit(clip, n, int(seg["hold_from"]), int(seg["hold_to"]), bool(seg.get("cut_tail", false))))
			last = out[out.size() - 1]
			continue
		# R47 end
		var src: PackedInt32Array = PackedInt32Array()
		var exact: bool = false
		if clip != &"" and visual.has_anim(clip):
			src = visual.tickmap(clip)
			exact = src.size() == int(seg["base_ticks"])
		elif clip != &"" and fb.has(String(clip)) and visual.has_anim(StringName(String(fb[String(clip)]))):
			src = visual.tickmap(StringName(String(fb[String(clip)])))
		if src.is_empty():
			for t: int in n:
				out.append(last)
			continue
		if exact and bool(seg.get("cut_tail", false)):
			for t: int in n:
				out.append(src[mini(t, src.size() - 1)])
		elif exact:
			var hf: int = int(seg["hold_from"])
			var ht: int = int(seg["hold_to"])
			var d: int = n - src.size()  # ticks to add to (or drop from) the hold
			for t: int in n:
				var st: int = t
				if t >= hf and t < ht + d:
					st = mini(t, ht - 1)  # inside the hold, longer or shorter than drawn
				elif t >= hf:
					st = t - d
				out.append(src[clampi(st, 0, src.size() - 1)])
		else:
			var span: int = int(seg["base_ticks"]) if bool(seg.get("cut_tail", false)) else n  # a cut clip plays its first ticks, it is not squeezed
			for t: int in n:
				out.append(src[mini(src.size() - 1, t * src.size() / maxi(1, span))])
		last = out[out.size() - 1]
	return out


## Events.boss_stage_changed: stage 0 when a phase begins, 1 and 2 as its health crosses the stage lines (desire.json > stage_lines), 3 when it is won.
func _stage_watch() -> void:
	if not started or state in [&"held", &"thrown", &"intro"] or stage_n >= 3:
		return
	var n: int = 0
	for l: Variant in (DesireMoves.data().get("stage_lines", [0.66, 0.33]) as Array):
		if hp_ratio() <= float(l):
			n += 1
	if stage_n < 0:
		stage_n = 0
		Events.boss_stage_changed.emit(self, stage, 0)
	while stage_n < n:
		stage_n += 1
		_stage_break_due = (stage == &"chamber" or (stage == &"ledge" and not brain.table().is_empty())) and DesireBrain.on() and health.hp > 0
		Events.boss_stage_changed.emit(self, stage, stage_n)


func _stage_won() -> void:
	if stage_n == 3:
		return
	stage_n = 3
	Events.boss_stage_changed.emit(self, stage, 3)


## Run 15 A: a parried gold blow (the Palm Reach, and every melee gold blow built from it) staggers her: a reel, then she sinks open; no attack, no
## move, every hit lands at the punish share. The punish window is announced to the camera (Events.boss_punish) and to the HUD.
func begin_parry_open(frames: int = -1) -> void:
	parry_opens += 1
	parry_open_on = true
	runner.exit()
	hitbox.deactivate()
	visual.set_tell(&"")
	open_left = frames if frames > 0 else int(F2Tunables.get_f(&"finale_parry_open_f", 90.0))
	hurtbox.enabled = true
	set_state(&"open")
	visual.play(&"parried_reel" if visual.has_anim(&"parried_reel") else &"hurt")
	add_hitstop(8)
	if hero != null:
		hero.add_hitstop(8)
	Events.camera_shake.emit(2, 8)
	Events.boss_punish.emit(self, true)
	hook(&"dsr_parried")


func _clash() -> void:
	clashes += 1
	runner.exit()
	hitbox.deactivate()
	visual.set_tell(&"")
	add_hitstop(10)
	if hero != null:
		hero.add_hitstop(10)
	if FxSpawner.has_fx(&"finale_clash"):
		FxSpawner.spawn_in(get_tree(), &"finale_clash", visual.socket(&"chest"), facing, 0.0)
	Beats.play(&"finale_clash", {"boss": self})
	open_left = int((DesireMoves.finale_json().get("fall", {}) as Dictionary).get("open_f", 180))
	hurtbox.enabled = true
	set_state(&"open")
	visual.play(&"clash")
	Events.boss_punish.emit(self, true)
	clashed.emit()
	if hero != null and hero.fall_frame != null:
		hero.fall_frame.hold_clip(&"clash", 40)


## A poise break in the fall opens her the same way a clash does (there is no floor to knock her onto). On the ledge she is knocked onto floor that is
## still there, never into a gap.
func begin_stagger(frames: int = -1) -> void:
	if stage != &"fall":
		_stagger_x = float(ledge_floor_x.call(_fx)) if (stage == &"ledge" and ledge_floor_x.is_valid()) else _fx
		super(frames)
		return
	staggers += 1
	runner.exit()
	hitbox.deactivate()
	visual.set_tell(&"")
	open_left = frames if frames > 0 else 90
	hurtbox.enabled = true
	set_state(&"open")
	visual.play(&"hurt")


# ------------------------------------------------------------------ the end of each stage
func _tick_stagger() -> void:
	if stage == &"ledge":
		_fx = move_toward(_fx, _stagger_x, 10.0)
	super()


static func instant_end() -> bool:
	return F2Tunables.get_b(&"r19_instant_end", true)


## Run 19 A: the instant end runs on the shipped forms (the R18 tall form, monster and winged Fall); the pre-Run 18 phases behind their OFF
## switches keep their old endings (their own suites pin them).
func instant_end_here() -> bool:
	if not instant_end():
		return false
	match stage:
		&"chamber":
			return DesireTall.on()
		&"ledge":
			return DesireCrawl.on()
		&"fall":
			return DesireSky.on()
	return false


func _check_end() -> bool:
	if instant_end_here():
		if phase_over_on:
			return true
		if health.hp > 0 or not started or not (stage in [&"chamber", &"ledge", &"fall"]):
			return false
		end_phase()
		return true
	if stage == &"fall":
		if state != &"spent" and hp_ratio() <= float((DesireMoves.finale_json().get("fall", {}) as Dictionary).get("spent_at", 0.1)):
			begin_spent()
			return true
		return false
	if health.hp > 0 or last_gift_on or cracked_on:
		return false
	if stage == &"ledge" and state == &"crawl":
		cracked_on = true  # Run 18 A: the monster's end at the deck's edge (DesireCrawl.begin_last): the Last Lunge, parry, drive the blade in
		HitFeedback.phase_beat(self)
		crawl.begin_last()
		ledge_ended.emit()
		return true
	if stage == &"chamber" and state == &"tall":
		last_gift_on = true  # Run 18 A: the tall form's Last Snatch (DesireTall.begin_last), parried: the window breaks
		HitFeedback.phase_beat(self)
		Music.cue(&"cut")
		tall.begin_last()
	elif stage == &"chamber":
		begin_last_gift()
	else:
		begin_cracked()
	return true


## Run 19 A (GG: "killing it doesn't go straight to the next cutscene", "low health takes too long", "it sometimes bugs out"): 0 health in
## any phase ends it NOW, whatever is happening. Everything that could still hurt or hold him is cleared (every shot, mark, hazard, hitbox,
## tell, punish window, the form's own move), both fighters freeze on the final blow (per entity, FINAL BLOW FREEZE ticks), and
## `phase_over` tells the room, which starts the next cutscene END LEAD ticks after this one (rooms/finale/finale.gd _phase_end_tick).
func end_phase() -> void:
	if phase_over_on:
		return
	phase_over_on = true
	phase_over_tick = Engine.get_physics_frames()
	phase_over_stage = stage
	health.hp = 0
	clear_for_transition()
	var slow: int = int(F2Tunables.get_f(&"r19_end_slow_f", 24.0))
	add_hitstop(slow)
	if hero != null and is_instance_valid(hero):
		hero.add_hitstop(slow)
	HitFeedback.phase_beat(self)
	add_hitstop(slow)  # phase_beat's own freeze is shorter: the final blow's is this one
	Music.cue(&"cut")
	_stage_won()
	# its body takes the blow in its own form's drawing (the cutscene takes it from there)
	match stage:
		&"chamber":
			visual.play(&"p1_stagger" if visual.has_anim(&"p1_stagger") else &"hurt")
		&"ledge":
			visual.play(&"parried_reel" if visual.has_anim(&"parried_reel") else &"hurt")
		&"fall":
			visual.play(&"p3_stagger" if visual.has_anim(&"p3_stagger") else (&"p3_hurt" if visual.has_anim(&"p3_hurt") else &"hurt"))
	phase_over.emit(stage)


## Run 19 A: the clear-everything of a transition (the brief: "all shots, telegraphs, hurt states ... the hero never dies during a transition";
## the hero's half is the room's). Desire is left held: no form ticks, no hurtbox, no hitbox, no tell.
func clear_for_transition() -> void:
	if tall != null:
		tall.stop()
		tall.last_snatch = false
	if crawl != null:
		crawl.stop()
		crawl.last_on = false
		crawl.leap = {}
		crawl.surface = &"deck"
		crawl.strike_rect = Rect2()
	if sky != null:
		sky.stop()
		sky.strike_rect = Rect2()
	if tall != null:
		tall.strike_rect = Rect2()
	DesireShot.clear_all(get_tree())
	runner.exit()
	hitbox.deactivate()
	DesireHazards.clear(get_tree())
	for sg: DesireHazards.Sigil in sigils:
		if is_instance_valid(sg):
			sg.despawn()
	sigils.clear()
	shards.clear()
	_volley_live.clear()
	window_f = 0
	gale_left = 0
	if danger_mark != null and is_instance_valid(danger_mark):
		danger_mark.queue_free()
	danger_mark = null
	_end_punish()
	parry_open_on = false
	last_gift_on = false
	cracked_on = false
	move_id = &""
	attack_id = &""
	visual.set_tell(&"")
	visual.afterimage = false
	hurtbox.enabled = false
	chest_ring.visible = false
	last_gift_tell.emit(false)
	set_state(&"held")


## The chamber's last blow: the shield is gone, nothing can hurt her, and the Last Gift repeats until it is parried.
func begin_last_gift() -> void:
	HitFeedback.phase_beat(self)
	last_gift_on = true
	last_gifts = 0
	brain.plan.clear()
	runner.exit()
	hitbox.deactivate()
	DesireHazards.clear(get_tree())
	shield_up = false
	shield.set_up(false)
	window_f = 0
	hurtbox.enabled = false
	Music.cue(&"cut")
	_enter_idle(30)
	hurtbox.enabled = false


## The ledge's last blow: she glides to the cliff edge and cracks; the anchors fade; one hook point shines on her chest.
func begin_cracked() -> void:
	HitFeedback.phase_beat(self)
	_stage_won()
	cracked_on = true
	runner.exit()
	hitbox.deactivate()
	DesireHazards.clear(get_tree())
	_drop_anchor_hook()
	for a: DesireAnchor in anchors:
		if is_instance_valid(a):
			a.queue_free()
	anchors.clear()
	air.close_wings()
	ledge_ended.emit()
	# (the form-crack disc on her chest is gone: GG, 11 Nov, "remove the bubble ... in all Desire fights")
	_cracked_return()


## The anchors fade: a hero hanging on one drops (a hold on a freed ring would hang in the air for ever).
func _drop_anchor_hook() -> void:
	if hero == null or not hero.grapple.attached() or hero.grapple.anchor_kind != &"ring":
		return
	var n: Node = hero.grapple.anchor_node
	if n != null and is_instance_valid(n) and n != chest_ring and n.get_parent() is DesireAnchor:
		hero.grapple.release(&"lost")
		hero.leave_grapple()


func _cracked_return() -> void:
	hurtbox.enabled = false
	cracked_f = 0
	set_state(&"cracked")
	visual.play(&"hurt")


func _tick_cracked() -> void:
	_face_hero()
	var want_x: float = cliff_x - 24.0
	_fx = move_toward(_fx, want_x, 8.0)
	_fy = move_toward(_fy, floor_y, 6.0)
	if absf(_fx - want_x) < 1.0 and absf(_fy - floor_y) < 1.0:
		chest_ring.visible = false  # Run 18 A: no chest-ring grapple in the Cloister (GG: no hooks); a blow on it at the edge ends the phase
		hurtbox.enabled = true
		cracked_f += 1
		if cracked_f >= int((DesireMoves.finale_json().get("ledge", {}) as Dictionary).get("offer_wait_f", 480)):
			chest_ring.visible = false
			start_attack(&"stoop" if (DesireBrain.on() and DesireMoves.built(&"stoop")) else &"dive_bomb")


func begin_spent() -> void:
	F2Tunables.add_number(FTAB, &"r20_spent_drop", "SPENT DROP SPEED", "Run 20: px a tick it falls away below him when spent (<= 10% in the Fall). 1 = Run 19 (it hung beside him for seconds)", 1.0, 8.0, 0.5, 4.0)
	if state == &"sky" and sky != null:
		sky.stop()
	_stage_won()
	runner.exit()
	hitbox.deactivate()
	DesireHazards.clear(get_tree())
	shards.clear()
	hurtbox.enabled = false
	chest_ring.visible = false
	visual.set_tell(&"")
	set_state(&"spent")
	if not visual.enter_true_form():  # Run 16 B: spent, look C changes into its true form (F2 DESIRE > TRUE FORM)
		visual.play(&"tumble")
	spent.emit()


## Spent, she tumbles BELOW him (FINALE: "You are above her. One Dive reaches her."): she drifts under his x and stays a body or two lower, above the updraft.
func _tick_spent() -> void:
	var want_x: float = clampf(hero.global_position.x if hero != null else box.get_center().x, box.position.x + 60.0, box.end.x - 60.0)
	var want_y: float = clampf((hero.global_position.y if hero != null else 200.0) + 110.0, box.position.y + 200.0, box.end.y - 24.0)
	# Run 20 lead (the final walk: at <= 10% it hung beside him for 3 s while his blade "hit" a body that cannot be hurt): spent, it drops
	# away below him at once (F2 FINALE > SPENT DROP SPEED; 1 = Run 19's slow drift), so the dive is the only thing left to do
	var drop: float = F2Tunables.get_f(&"r20_spent_drop", 4.0)
	_fx = move_toward(_fx, want_x, 1.5 * maxf(1.0, drop * 0.5))
	_fy = move_toward(_fy, want_y, drop)
	if visual.finished:
		# Run 17 C (C4, lane B's true_dive): once its change is seen, the true form plunges below him (its last dive) and he dives after it
		var dive: bool = visual.form == &"true" and visual.has_anim(&"true_dive")
		visual.play(&"true_dive" if dive else (&"idle" if visual.form == &"true" else &"tumble"))  # look C turns over and over, spent


func log_state() -> Dictionary:
	var d: Dictionary = super.log_state()
	d["stage"] = String(stage)
	d["streak"] = parry_streak
	d["opens"] = parry_opens
	d["move"] = String(move_id)
	d["aggr"] = snappedf(brain.aggr, 0.01)
	d["punish"] = punish_on
	return d
