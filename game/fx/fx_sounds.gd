class_name FxSounds
extends RefCounted
## Run 06 lane B (B3): the sound that goes with a sheet. FxSpawner.spawn_in calls on_spawn() for every sprite it makes; data/fx_sounds_r6b.json maps a sheet id
## to a sound id of data/attack_sounds.json (thunderclap, ground slam, feather burst, hard landing dust, ice shatter). This covers the effects lane C's
## accessories spawn by id and the landing dust, whoever asks for them. F2 FX > FX SOUNDS NEW (default ON). Sounds only through SoundCues.play_id, so every
## one is in SoundCues.id_log (and in a Bridge tape's event log) and gets round robin and +/-5% pitch from there.

const DATA_PATH: String = "res://data/fx_sounds_r6b.json"

static var _map: Dictionary = {}
static var _loaded: bool = false
static var played: Dictionary[StringName, int] = {}  ## sound id -> how many (tests read it)


static func register_f2() -> void:
	F2Tunables.add_toggle("FX", &"r6b_fx_sounds", "FX SOUNDS NEW", "ON: the thunderclap, the ground-slam shock, the feather burst, hard-landing dust and the ice shatter play their own sound when they spawn. OFF: silent", true)


static func on() -> bool:
	return F2Tunables.get_b(&"r6b_fx_sounds", true)


static func sound_for(sheet_id: StringName) -> StringName:
	if not _loaded:
		_loaded = true
		var f: FileAccess = FileAccess.open(DATA_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_map = parsed as Dictionary
	return StringName(str(_map.get(String(sheet_id), "")))


static func on_spawn(tree: SceneTree, sheet_id: StringName) -> void:
	var snd: StringName = sound_for(sheet_id)
	if snd == &"" or tree == null:
		return
	register_f2()
	if not on():
		return
	played[snd] = int(played.get(snd, 0)) + 1
	SoundCues.play_id(tree, snd)
