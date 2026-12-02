class_name NpcArt
extends RefCounted
## Run 27 lane S: the story people's drawings (Seren, Corvin): assets/npc/<id>/<id>.png + <id>.json in the enemies' sheet format (cell, anchor,
## clips: {row, frames, fps, loop, holds?}). Loaded into an EnemyArt so SerenSpar (an IchorEnemy) and the NPC scenes share one reader.
## holds (optional, per clip): ticks each drawing stands (the rig's timing); without it, 60 / fps ticks each.

static var _cache: Dictionary = {}  ## id -> EnemyArt


static func base_of(id: StringName) -> String:
	# R56A begin (WORLD > R56 FIRST-MINUTES ANIM: Seren's standing clips on rigid parts, tools/r56a/idle56.py; a sheet made from seren28's)
	if id == &"seren" and Story.seren28() and R56Scope.anim() and ResourceLoader.exists("res://assets/npc/seren56/seren56.png"):
		return "res://assets/npc/seren56/seren56"
	if id == &"corvin28" and R56Scope.anim() and ResourceLoader.exists("res://assets/npc/corvin56/corvin56.png"):  # Corvin seated / standing, the same way
		return "res://assets/npc/corvin56/corvin56"
	if String(id).begins_with("villager") and R56Scope.anim() and ResourceLoader.exists("res://assets/npc/%s56/%s56.png" % [id, id]):  # the town's people
		return "res://assets/npc/%s56/%s56" % [id, id]
	# R56A end
	if id == &"seren" and Story.seren28():  # Run 28 O: Seren's two fixes (a new look: F2 STORY > R28 SEREN, OFF until judged)
		return "res://assets/npc/seren28/seren28"
	return "res://assets/npc/%s/%s" % [id, id]


static func exists(id: StringName) -> bool:
	var b: String = base_of(id)
	return ResourceLoader.exists(b + ".png") and FileAccess.file_exists(b + ".json")


## The drawings of `id`, or null when they do not exist yet.
static func get_for(id: StringName) -> EnemyArt:
	var key: String = base_of(id)  # Run 28: keyed by the drawing's file (a look switch changes it)
	if _cache.has(key):
		return _cache[key] as EnemyArt
	if not exists(id):
		return null
	var a: EnemyArt = EnemyArt.new()
	a.id = id
	var b: String = base_of(id)
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(b + ".json"))
	if not (meta is Dictionary):
		return null
	var m: Dictionary = meta
	var c: Array = m.get("cell", [64, 64])
	a.cell = Vector2i(int(c[0]), int(c[1]))
	var an: Array = m.get("anchor", [a.cell.x / 2, a.cell.y])
	a.anchor = Vector2i(int(an[0]), int(an[1]))
	var sheet: Image = (load(b + ".png") as Texture2D).get_image()
	if sheet.is_compressed():
		sheet.decompress()
	sheet.convert(Image.FORMAT_RGBA8)
	var cm: Dictionary = m.get("clips", {})
	for name_var: Variant in cm.keys():
		var cd: Dictionary = cm[name_var]
		var row: int = int(cd.get("row", 0))
		var frames: Array[Texture2D] = []
		for i: int in int(cd.get("frames", 1)):
			var img: Image = sheet.get_region(Rect2i(i * a.cell.x, row * a.cell.y, a.cell.x, a.cell.y))
			frames.append(ImageTexture.create_from_image(img))
		# the story people are human: no Ichor outline and no white flash of their own (hits flash through HitFeedback), so the flash and
		# aura layers share the drawings (the per-pixel bake of both cost ~400 ms on the street's first frame: the critic's 425.7 ms)
		a.clips[StringName(String(name_var))] = {"frames": frames, "flash": frames, "aura": frames,
			"fps": int(cd.get("fps", 10)), "loop": bool(cd.get("loop", true)), "holds": cd.get("holds", [])}
	a.ok = not a.clips.is_empty()
	_cache[key] = a
	return a


## The drawing of `clip` at tick t, by its holds when it has them (else the clip's fps).
## Builds every story person's drawings now (the title or the home calls it, so the street's first frame does not).
static func warm() -> void:
	for id: StringName in [&"seren", &"corvin"]:
		get_for(id)


static func index_at(art: EnemyArt, clip: StringName, t: int) -> int:
	var cd: Dictionary = art.clips.get(clip, {}) as Dictionary
	var holds: Array = cd.get("holds", []) as Array
	var n: int = art.frame_count(clip)
	if holds.size() != n or n == 0:
		return art.frame_at(clip, t)
	var total: int = 0
	for h: Variant in holds:
		total += maxi(int(h), 1)
	var tt: int = t % total if bool(cd.get("loop", true)) else mini(t, total - 1)
	for i: int in n:
		tt -= maxi(int(holds[i]), 1)
		if tt < 0:
			return i
	return n - 1
