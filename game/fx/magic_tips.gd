class_name MagicTips
extends RefCounted
## Run 07 B: the hand point of every drawing of a full-body magic clip (data/anim/hero_pl/<clip>.json "tips", cell px). The shot, the palm rune and the beam leave the hand
## that is on screen, so an up-forward cast fires from the raised hand, not from a fixed point. HeroPLVisual.socket() asks for cast_r / cast_l while such a clip is held.
## tip() answers px from the hero's origin (the clip's anchor = the feet), facing right; Vector2.INF when the clip has no tips.

static var _cache: Dictionary = {}


static func _info(clip: StringName) -> Dictionary:
	if not _cache.has(clip):
		var d: Dictionary = {}
		var path: String = "res://data/anim/hero_pl/%s.json" % String(clip)
		if FileAccess.file_exists(path):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if v is Dictionary and (v as Dictionary).has("tips") and (v as Dictionary).has("anchor"):
				d = v as Dictionary
		_cache[clip] = d
	return _cache[clip] as Dictionary


static func tip(clip: StringName, frame: int) -> Vector2:
	var info: Dictionary = _info(clip)
	if info.is_empty():
		return Vector2.INF
	var tips: Array = info["tips"] as Array
	if tips.is_empty():
		return Vector2.INF
	var tp: Array = tips[clampi(frame, 0, tips.size() - 1)] as Array
	var an: Array = info["anchor"] as Array
	return Vector2(float(tp[0]) - float(an[0]), float(tp[1]) - float(an[1]))


## The drawing (clip frame) the move shows on `tick` (0 = its first), from the clip's holds.
static func drawing_at(clip: StringName, tick: int) -> int:
	var info: Dictionary = _info(clip)
	if info.is_empty():
		return 0
	var t: int = 0
	var holds: Array = info.get("holds", []) as Array
	for i: int in holds.size():
		t += int(holds[i])
		if tick < t:
			return i
	return maxi(0, holds.size() - 1)
