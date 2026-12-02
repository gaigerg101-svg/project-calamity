class_name Blip
extends RefCounted
## Run 31 lane S (GG decision 4, research A §3): a short sound per speaker as a line types, Undertale-style but our own (synthesised by
## tools/blips/make_blips.py, no samples). Every 3rd letter, never on spaces or punctuation, at least 60 ms apart, on its own "Blips" bus
## at -12 dB (made at run time under SFX), one voice at a time (one player per line; a new line ends the old one). The narrator (still),
## cards, notices and his own thoughts (mono: he has no mouth) are silent. A line row's "voice" overrides its "who" (each villager their own).
## F2 SOUND > R31 BLIPS (ON). OFF = Run 30 (silent words). GG decides "keep or lower" (it is over the ~3/s rule by his own ask).

const F2_ROW: StringName = &"r31s_blips"
const BUS: StringName = &"Blips"
const BUS_DB: float = -12.0
const EVERY: int = 3
const GAP_MS: int = 60
const SKIP: String = " \t\n.,!?;:'\"-()…—"
## voice -> [sound, pitch]
const VOICES: Dictionary = {
	"seren": ["res://audio/sfx/blip/blip_seren.wav", 1.0],
	"corvin": ["res://audio/sfx/blip/blip_corvin.wav", 1.0],
	"desire": ["res://audio/sfx/blip/blip_desire.wav", 1.0],
	"soldier": ["res://audio/sfx/blip/blip_soldier.wav", 1.0],
	"v_wood": ["res://audio/sfx/blip/blip_v_wood.wav", 1.0],
	"v_goat": ["res://audio/sfx/blip/blip_v_goat.wav", 1.0],
	"v_lamp": ["res://audio/sfx/blip/blip_v_lamp.wav", 1.0],
	"v_kid": ["res://audio/sfx/blip/blip_v_kid.wav", 1.0],
	"villager": ["res://audio/sfx/blip/blip_villager.wav", 1.0],
}

static var last_ms: int = -100000
static var played: Array[String] = []  ## tests: the voice of every blip played (capped)
static var now_ms_override: int = -1  ## tests: a fixed clock


static func register_f2() -> void:
	if F2Tunables.has(F2_ROW):
		return
	F2Tunables.add_toggle("SOUND", F2_ROW, "R31 BLIPS", "ON (Run 31, GG decision 4: Undertale/Deltarune-style character blips): a short sound of each speaker's own as their words type (every 3rd letter, none on spaces or punctuation, >= 60 ms apart, own bus at -12 dB, one voice). Seren quick and high, Corvin low and slow, each villager their own, Desire soft and breathy; the narrator, cards and his thoughts silent. OFF: Run 30 (silent words)", true)


static func on() -> bool:
	return F2Tunables.get_b(F2_ROW, true)


static func voice_for(row: Dictionary) -> String:
	var v: String = str(row.get("voice", row.get("who", "")))
	return v if VOICES.has(v) else ""


## True when letter `ch`, the `n`-th counted letter of the line (1-based), should blip (pure: tests).
static func wants(ch: String, n: int) -> bool:
	if ch == "" or SKIP.contains(ch):
		return false
	return (n - 1) % EVERY == 0


static func is_letter(ch: String) -> bool:
	return ch != "" and not SKIP.contains(ch)


static func _now() -> int:
	return now_ms_override if now_ms_override >= 0 else int(Engine.get_physics_frames() * 1000 / 60)  # game time (60 Hz ticks): tapes and tests match play


static func bus() -> StringName:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var i: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_volume_db(i, BUS_DB)
		AudioServer.set_bus_send(i, &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master")
	return BUS


## Plays `voice` on `player` if the 60 ms gap allows. True when it played.
static func play(player: AudioStreamPlayer, voice: String) -> bool:
	if voice == "" or not on():
		return false
	var t: int = _now()
	if t - last_ms < GAP_MS:
		return false
	last_ms = t
	if played.size() < 400:
		played.append(voice)
	if player == null:
		return true
	var spec: Array = VOICES[voice] as Array
	if player.stream == null:
		player.stream = load(str(spec[0])) as AudioStream
		player.bus = bus()
		player.max_polyphony = 1
	player.pitch_scale = float(spec[1]) * randf_range(0.97, 1.03)
	player.play()
	return true


static func reset_for_test() -> void:
	last_ms = -100000
	played.clear()
	now_ms_override = -1
