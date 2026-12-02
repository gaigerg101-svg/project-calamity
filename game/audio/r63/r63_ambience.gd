class_name R63Ambience
extends Node
## Run 63 lane S (SOUND > R63 AMBIENCE, R63Audio.ambience(): needs R63 SFX; OFF until GG hears it): GG's four ambience beds (audio/sfx/el63
## amb_*: his files, looped as they are, each take levelled by a gain in data/audio/r63_sfx.json "ambience") under the music at
## ambience.db (-18 dB), by the music director's zone (Music.ost.zone(): the Snow, the Forest, the Wasteland, the halls), an equal-power 2 s
## crossfade between two players when the place changes, silence where no bed is named (the title, the yard, the finale). R60SfxHost makes
## this node while the row is ON and frees it when the row goes OFF (OFF: no node).

const EVERY_S: float = 0.5

var zone_override: StringName = &"x"  ## tests: &"x" = read Music.ost
var want: StringName = &""  ## the bed wanted now (an event id, &"" = none)
var log: Array[String] = []  ## "<t> <bed>" every change (tests)
var _a: AudioStreamPlayer = null
var _b: AudioStreamPlayer = null
var _cur: AudioStreamPlayer = null  ## the player fading in (or holding)
var _fade: float = 1.0  ## 0..1 of the crossfade in flight
var _t: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in 2:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "Amb%d" % i
		p.bus = &"SFX"
		p.volume_db = -80.0
		add_child(p)
		if i == 0:
			_a = p
		else:
			_b = p


static func table() -> Dictionary:
	return R63Sfx.data().get("ambience", {}) as Dictionary


## The bed for a zone (ambience.zones), &"" for none.
static func bed_for(z: StringName) -> StringName:
	return StringName(String((table().get("zones", {}) as Dictionary).get(String(z), "")))


func _process(dt: float) -> void:
	_clock += dt
	_t += dt
	if _t >= EVERY_S:
		_t = 0.0
		var z: StringName = zone_override if zone_override != &"x" else (Music.ost.zone() if Music.ost != null else &"")
		var w: StringName = bed_for(z)
		if w != want:
			want = w
			log.append("%.1f %s" % [_clock, String(w)])
			_switch(w)
	var xs: float = maxf(0.1, float(table().get("xfade_s", 2.0)))
	_fade = minf(1.0, _fade + dt / xs)
	var base: float = float(table().get("db", -18.0))
	for p: AudioStreamPlayer in [_a, _b]:
		if p == null or not p.playing:
			continue
		var g: float = float(p.get_meta(&"take_db", 0.0)) + base
		var amp: float = sin(_fade * PI * 0.5) if p == _cur else cos(_fade * PI * 0.5)
		p.volume_db = g + linear_to_db(maxf(amp, 0.0001))
		if p != _cur and _fade >= 1.0:
			p.stop()


func _switch(bed: StringName) -> void:
	var nxt: AudioStreamPlayer = _b if _cur == _a else _a
	_fade = 0.0
	_cur = nxt
	nxt.stop()
	if bed == &"":
		return
	var e: Dictionary = R63Sfx.event(bed)
	var files: Array = e.get("files", []) as Array
	if files.is_empty():
		return
	var i: int = randi() % files.size()
	var st: AudioStreamWAV = load(String(files[i])) as AudioStreamWAV if ResourceLoader.exists(String(files[i])) else null
	if st == null:
		return
	if st.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD  # his "seamless loop" take, looped whole
		st.loop_begin = 0
		st.loop_end = int(st.get_length() * float(st.mix_rate))
	var fdb: Array = e.get("files_db", []) as Array
	nxt.set_meta(&"take_db", float(fdb[i]) if i < fdb.size() else 0.0)
	nxt.stream = st
	nxt.volume_db = -80.0
	nxt.play(randf() * maxf(0.0, st.get_length() - 1.0))
