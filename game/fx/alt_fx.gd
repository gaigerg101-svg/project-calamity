class_name AltFx
extends RefCounted
## Run 06 lane B (B2): the pixelfx look of the ten RMB alternates (data/attacks/alt/*.tres, made by lane C on the base moves' old effects).
## HeroCombat._start_special hands the equipped alternate to apply(); it returns a COPY with the fields of data/alt_fx_r6b.json set over it (fx_id,
## fx_offset, projectile_id ...), so lane C can regenerate the alt files without losing the look. Visual fields only: timing, boxes and damage stay lane C's.
## F2 FX > ALT FX NEW (default ON). OFF = the base move's old effect, exactly as lane C made it.

const DATA_PATH: String = "res://data/alt_fx_r6b.json"

static var _rows: Dictionary = {}
static var _loaded: bool = false
static var _cache: Dictionary = {}  ## alternate id -> the AttackData copy with the look applied
static var applied: int = 0  ## how many times a look was handed out (tests read it)


static func register_f2() -> void:
	F2Tunables.add_toggle("FX", &"r6b_alt_fx", "ALT FX NEW", "ON: the ten right-click alternates use their pixelfx looks (spin slash, heavy cleave, scythe reap, rune pillar, star fall, void orb, grasping hands, life steal, ice lance, spirit arrow). OFF: the base move's old effect", true)


static func on() -> bool:
	return F2Tunables.get_b(&"r6b_alt_fx", true)


## data/alt_fx_r6b.json as a Dictionary (alternate id -> {AttackData field: value}).
static func rows() -> Dictionary:
	if not _loaded:
		_loaded = true
		var f: FileAccess = FileAccess.open(DATA_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_rows = parsed as Dictionary
	return _rows


## The alternate with its pixelfx look. Returns `alt` itself when the look is OFF or the alternate has no row.
static func apply(alt: AttackData) -> AttackData:
	if alt == null or not on():
		return alt
	var row: Variant = rows().get(String(alt.id))
	if not row is Dictionary:
		return alt
	if not _cache.has(alt.id):
		var d: AttackData = alt.duplicate() as AttackData
		for k: Variant in (row as Dictionary):
			var field: String = str(k)
			if field.begins_with("_"):
				continue
			if field == "events":  # the sound table: Array[Dictionary] of {frame, sound, db, on_hit}; a non-empty table replaces the base move's sfx fields
				d.events = _events((row as Dictionary)[k] as Array)
				continue
			d.set(field, _coerce(d.get(field), (row as Dictionary)[k]))
		_cache[alt.id] = d
	applied += 1
	return _cache[alt.id] as AttackData


static func _events(rows_in: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Variant in rows_in:
		var ed: Dictionary = e as Dictionary
		var one: Dictionary = {"db": float(ed.get("db", 0.0)), "frame": int(ed.get("frame", 0)), "sound": StringName(str(ed.get("sound", "")))}
		if ed.has("on_hit"):
			one["on_hit"] = bool(ed["on_hit"])
		out.append(one)
	return out


static func _coerce(current: Variant, v: Variant) -> Variant:
	match typeof(current):
		TYPE_STRING_NAME:
			return StringName(str(v))
		TYPE_STRING:
			return str(v)
		TYPE_INT:
			return int(v)
		TYPE_FLOAT:
			return float(v)
		TYPE_BOOL:
			return bool(v)
		TYPE_VECTOR2:
			var a: Array = v as Array
			return Vector2(float(a[0]), float(a[1]))
		TYPE_PACKED_STRING_ARRAY:
			var s: PackedStringArray = PackedStringArray()
			for e: Variant in (v as Array):
				s.append(str(e))
			return s
		TYPE_PACKED_INT32_ARRAY:
			var n: PackedInt32Array = PackedInt32Array()
			for e: Variant in (v as Array):
				n.append(int(e))
			return n
		TYPE_PACKED_FLOAT32_ARRAY:
			var fl: PackedFloat32Array = PackedFloat32Array()
			for e: Variant in (v as Array):
				fl.append(float(e))
			return fl
	return v
