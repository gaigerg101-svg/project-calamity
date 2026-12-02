class_name BeginRun
extends Node
## Run 19 lane C: the finale's music director and the end of a BEGIN run. Attached to every finale room (FinaleRoom._ready).
## GG's docs/design/MUSIC_PLAN.md: Desire's theme ("The Golden Invitation") scores the whole final fight, played out of order; the Lullaby
## carries the main motif and only returns for the spare. It reads the room's stage (rooms/finale/finale.gd: chamber, t1, walk, ledge,
## offer, t2, fall, freeze, choose, ending, over) and asks the conductor (Music) for the section that stage plays. A stage owns a FAMILY of
## sections: while the song is in it (a section flowing into the next, a loop) nothing changes; otherwise it jumps on the next beat. The
## cutscene never waits for the music. Sections: data/music/desire_map.json + finale_map.json (GG's finale_sections.json wins).
##   the entrance    entrance -> reveal (the first big hit: Desire's reveal and name card) -> p1_early (loops)
##   the Hall        p1_early; Desire under HALL_LATE of its health: p1_late (loops)
##   transformation  transform; the window breaking: near-silence on the next downbeat (window_break); the monster crashes out: phase 2
##                   slams in on a downbeat (transform_slam)
##   the Cloister    p2 (loops)
##   edge + drag     edge (the quiet section, jumped to out of order: the drop and the rain)
##   the Fall        p3 (loops; the peak is ~2:40-2:50)
##   the ride        ride (a build), which flows into the choice
##   the choice      choice (near-silent, looped until the player chooses)
##   kill            final_impact (the blade lands on its hit: Music.seconds_to_hit()), the fade, then the broken music box, the drone, the rain
##   spare           motif_resolve: the Lullaby's outro (the motif resolves)
## In a BEGIN run (Showcase.begin_run), END_CARD_S seconds after the ending's last stage ("over") the game goes back to the title.

const TAB: String = "MUSIC"
const HALL_LATE: float = 0.66
const FAMILIES: Dictionary[StringName, Array] = {
	&"hall": [&"entrance", &"reveal", &"p1_early", &"intro", &"rise", &"a"],
	&"hall_late": [&"p1_late", &"lift", &"b"],
	&"transform": [&"transform", &"breakdown"],
	&"cloister": [&"p2", &"rebuild", &"climax"],
	&"edge": [&"edge", &"final_hit"],
	&"fall": [&"p3", &"climax"],
	&"ride": [&"ride", &"choice", &"final_hit"],
	&"choice": [&"choice", &"outro"],
	&"kill": [&"impact", &"fade"],
	&"spare": [&"outro"],
}

var room: FinaleRoom = null
var want_log: Array[String] = []  ## every family asked for (tests, the timing log)
var end_f: int = 0  ## ticks the "over" stage has lasted
var _last_stage: StringName = &""
var _cut_breach: bool = false
var _cut_choice: bool = false
var _drop_played: bool = false
var _stage_f: int = 0
var chair_said: bool = false  ## Run 27 T (tests): the Headmaster's chair line was said


## Run 27 T, beat 9: in BEGIN's Hall (the chain, the story ON), Desire's line by his eye as the entrance plays: the empty chair.
func _chair_line(st: StringName) -> void:
	if chair_said or st != &"chamber" or not Chain.active or not Story.on():
		return
	if _stage_f < CHAIR_AT_F or room.hero == null or not is_instance_valid(room.hero) or StoryLines.busy():
		return  # never over the Processional's door line (it lands first)
	chair_said = true
	StoryLines.say("hall_chair", room.hero)


const CHAIR_AT_F: int = 50


static func attach(r: FinaleRoom) -> BeginRun:
	register_f2()
	var b: BeginRun = BeginRun.new()
	b.name = "BeginRun"
	b.room = r
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	b.add_to_group(Music.OWNER_GROUP)  # while a BeginRun is in the tree the conductor keeps playing (a retry reload keeps the song going)
	r.add_child(b)
	return b


static func register_f2() -> void:
	ChaseShot.register_f2()  # Run 20 C: F2 FINALE > PHASE 2 TO 3: THE CHASE
	GlassBurst.register_f2()  # Run 20 C: F2 FINALE > TRANSFORMATION EXIT: CUT + GLASS
	F2Tunables.add_toggle(TAB, &"r19_finale_music", "FINALE FOLLOWS THE FIGHT", "ON (Run 19, GG's music plan): Desire's theme scores the finale by stage (the entrance, the reveal, phase 1, the transformation's cut and slam, phase 2, the edge, the Fall, the ride, the choice, the kill's impact and broken music box; the spare's Lullaby outro). OFF: no conductor in the finale (the old Desire track)", true)
	F2Tunables.add_number(TAB, &"r19_end_card_s", "BEGIN: END CARD (s)", "in a BEGIN run, how long the ending's last shot and its card hold before the title comes back", 3.0, 30.0, 1.0, 9.0)


func _physics_process(_delta: float) -> void:
	if room == null or not is_instance_valid(room):
		return
	var st: StringName = room.stage
	if st != _last_stage:
		_last_stage = st
		end_f = 0
		_stage_f = 0
	_stage_f += 1
	_chair_line(st)
	_world_sounds(st)
	if F2Tunables.get_b(&"r19_finale_music", true):
		_music(st)
		if st == &"over" and room.result == &"killed" and _kill_started:
			_kill_tick()
	if st == &"over":
		end_f += 1
		if Showcase.begin_run and end_f == int(F2Tunables.get_f(&"r19_end_card_s", 9.0) * 60.0):
			Showcase.ending_done(get_tree(), room.result)


func _music(st: StringName) -> void:
	match st:
		&"chamber":
			var late: bool = room.desire != null and room.desire.health != null and room.desire.health.max_hp > 0 				and float(room.desire.health.hp) / float(room.desire.health.max_hp) <= HALL_LATE
			if late:
				_want(&"hall_late", Music.section_for_role(&"hall_late"))
			elif not Music.conductor_playing():
				_want(&"hall", Music.section_for_role(&"entrance") if Beats.current() == &"finale_intro" else Music.section_for_role(&"hall"))
			else:
				_want(&"hall", Music.section_for_role(&"hall"))
		&"t1":
			_want(&"transform", Music.section_for_role(&"transform"))
			if room.breached and not _cut_breach:
				_cut_breach = true
				Music.cue(&"window_break")  # near-silence on the next downbeat as the window breaks
				want_log.append("cut:breach")
		&"walk", &"ledge", &"offer":
			if _cut_breach and not _slammed:
				_slammed = true
				Music.cue(&"transform_slam")  # it crashes out: the theme slams back in on a downbeat
				want_log.append("slam")
				_requested = Music.section_for_role(&"cloister")
				_requested_f = 60
			_want(&"cloister", Music.section_for_role(&"cloister"))
		&"t2":
			if ChaseShot.on() and not ChaseShot.leaping:
				_want(&"cloister", Music.section_for_role(&"cloister"))  # Run 20 C (R2): the chase rides phase 2's last bars
			else:
				_want(&"edge", Music.section_for_role(&"edge"))  # the leap is on a downbeat: the quiet section starts as they drop
		&"fall":
			_want(&"fall", Music.section_for_role(&"fall"))
		&"freeze":
			_want(&"ride", Music.section_for_role(&"ride"))
		&"choose":
			_want(&"choice", Music.section_for_role(&"choice"))
		&"ending":
			if room.result == &"spared":
				if not _spare_done:
					_spare_done = true
					Music.cue(&"motif_resolve")
					want_log.append("motif_resolve")
			elif room.result == &"killed":
				_kill_tick()


## Run 19 lane C: the world's sound hooks (data/music/cues.json sfx_*; silent until GG names a file). The storm's is ArenaStack.set_stage.
func _world_sounds(st: StringName) -> void:
	if st == &"t1" and room.breached and not _snd.has(&"break"):
		_snd[&"break"] = true
		Music.cue(&"sfx_window_break")
	elif (st == &"walk" or st == &"ledge" or st == &"offer") and _snd.has(&"break") and not _snd.has(&"slam"):
		_snd[&"slam"] = true
		Music.cue(&"sfx_transform_slam")
	elif st == &"t2" and not _snd.has(&"edge"):
		_snd[&"edge"] = true
		Music.cue(&"sfx_edge_crack")
	elif st == &"over" and not _snd.has(&"shore") and not Events.hero_landed.is_connected(_on_landed):
		Events.hero_landed.connect(_on_landed, CONNECT_ONE_SHOT)


func _on_landed(_p: Vector2, _speed: float) -> void:
	if room != null and is_instance_valid(room) and room.stage == &"over" and not _snd.has(&"shore"):
		_snd[&"shore"] = true
		Music.cue(&"sfx_shore_impact")


var _snd: Dictionary[StringName, bool] = {}


## The kill: the impact section at once (lane B's blade lands on Music.seconds_to_hit()); when the song has played out (the fade), the
## broken music box; when that has played out, the drone and the rain stay.
func _kill_tick() -> void:
	if not _kill_started:
		_kill_started = true
		Music.cue(&"final_impact")
		want_log.append("final_impact")
		return
	if not _kill_broken and not Music.conductor_playing():
		_kill_broken = true
		_kill_f = 0
		Music.cue(&"kill_break")
		want_log.append("kill_break")
	elif _kill_broken and not _kill_drone:
		_kill_f += 1
		if _kill_f >= KILL_DRONE_AFTER_F:
			_kill_drone = true
			Music.cue(&"drone")
			Music.cue(&"rain")
			want_log.append("drone+rain")


const KILL_DRONE_AFTER_F: int = 330  ## the music box plays about 5.5 s
var _slammed: bool = false
var _spare_done: bool = false
var _kill_started: bool = false
var _kill_broken: bool = false
var _kill_drone: bool = false
var _kill_f: int = 0


func _want(family: StringName, first: StringName) -> void:
	_want_set(FAMILIES[family], first)


func _want_set(names: Array, first: StringName) -> void:
	if not Music.has_section(first):
		return
	if Music.conductor_playing() and names.has(Music.current_section()):
		return
	if _requested == first and _requested_f > 0:
		_requested_f -= 1  # asked already: it lands on the next beat
		return
	_requested = first
	_requested_f = 40
	want_log.append(String(first))
	Music.play_section(first, F2Tunables.get_f(&"mus_xfade_ms", 150.0) / 1000.0)


func _force(name: StringName) -> void:
	if Music.has_section(name):
		_requested = name
		_requested_f = 40
		want_log.append(String(name))
		Music.play_section(name, F2Tunables.get_f(&"mus_xfade_ms", 150.0) / 1000.0)


var _requested: StringName = &""
var _requested_f: int = 0
