class_name R60Mute
extends RefCounted
## Run 60 lane S (A6): the mute becomes a pair. Today (Run 40, GG "mute game") data/config.json lead.mute_all mutes EVERY bus, Master included, and
## lead.music_off mutes Music. With SOUND > R60 SFX or MUSIC > R60 MUSIC ON (R60Scope.sfx() / .music()) GameSettings asks this file instead, bus by
## bus, BY NAME (the lead's rule, 03:39; the flags at the flip: mute_all stays true, music_off becomes false):
##   * Master: audible (either row is ON whenever this file is asked);
##   * SFX and every other effect bus: audible iff R60 SFX is ON; with it OFF, today's rule (muted while mute_all);
##   * Music and any bus whose sends reach Music (lane M's MusicWorld): with R60 MUSIC ON, audible iff music_off is false (mute_all is ignored for
##     Music exactly as it is for SFX); with R60 MUSIC OFF, today's rule (muted while music_off or mute_all);
##   * Blips (the dialogue blips; sends to SFX): muted while mute_all is true, whatever the rows say (dialogue stays GG's);
##   * a slider at 0 mutes its bus, always.
## Both rows OFF: active() is false and GameSettings runs its Run 59 lines unchanged (everything muted while mute_all). Never rebuilds, reorders or adds
## a bus effect; never reads or writes a bus volume except to read a slider back.

const DIALOGUE_BUSES: Array[String] = ["Blips"]


static func active() -> bool:
	return R60Scope.sfx() or R60Scope.music()


## True when `bus_name` (slider `linear`, 0..1) must be muted while active().
static func muted(bus_name: String, linear: float) -> bool:
	if linear <= 0.001:
		return true
	var mute_all: bool = GameSettings.mute_all_for_run()
	if bus_name in DIALOGUE_BUSES:
		return mute_all
	if bus_name == "Master":
		return false
	if _reaches_music(bus_name):
		if R60Scope.music():
			return GameSettings.music_off_for_run()
		return GameSettings.music_off_for_run() or mute_all
	if R60Scope.sfx():
		return false
	return mute_all


static func _reaches_music(bus_name: String) -> bool:
	var name: String = bus_name
	for _i: int in 8:
		if name == "Music":
			return true
		var i: int = AudioServer.get_bus_index(name)
		if i < 0:
			return false
		name = String(AudioServer.get_bus_send(i))
		if name == "" or name == "Master":
			return false
	return false


## Every bus to its row-ON state (by name; the slider is read back from the bus's own volume). Nothing when both rows are OFF.
static func apply() -> void:
	if not active():
		return
	for i: int in AudioServer.bus_count:
		var n: String = String(AudioServer.get_bus_name(i))
		AudioServer.set_bus_mute(i, muted(n, db_to_linear(AudioServer.get_bus_volume_db(i))))
