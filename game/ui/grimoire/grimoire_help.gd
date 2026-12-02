class_name GrimoireHelp
extends RefCounted
## Run 13 lane E (GG: "what each upgrade does and why ... the start of the game will need to explain how things work. Cut nothing"): the words and
## the preview of every Grimoire item (data/grimoire_help.json) and the first-time guide's seen flag. (Run 22 B1: the F2 SKILLS > GRIMOIRE HELP row and its OFF side are retired, GG 13 Nov.)
## The seen flag lives in user://grimoire_seen.cfg, in live play only: a headless run or a tape never shows the guide and never writes the file.

const PATH: String = "res://data/grimoire_help.json"
const SEEN_PATH: String = "user://grimoire_seen.cfg"
## Run 22 B (GG asked for this help four times and may never have seen it): the guide is "seen" only at this version. A file written before Run 22 has the
## flag without a version, so the guide (and the new i / L keys it names) shows once more on the next first open, dismissable; never touched otherwise.
const SEEN_VERSION: int = 2

static var _data: Dictionary = {}
static var seen: bool = false
static var _seen_read: bool = false
static var persist: bool = true  ## a still or a test sets it false: the flag stays in memory


static func _ensure() -> void:
	if not _data.is_empty():
		return
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if v is Dictionary:
		_data = v as Dictionary


## The help row of a Grimoire node: {what?, why?, demo?}; {} when it has none.
static func row(n: Dictionary) -> Dictionary:
	_ensure()
	if n.is_empty():
		return {}
	var nodes: Dictionary = _data.get("nodes", {}) as Dictionary
	var generic: Dictionary = _data.get("generic", {}) as Dictionary
	var kind: StringName = n.get("kind", &"")
	match kind:
		&"snode":
			var el: StringName = n.get("element", &"")
			if el != &"":
				return generic.get("element_%s" % el, {}) as Dictionary
			return nodes.get(String(n["sid"]), {}) as Dictionary
		&"skill":
			return nodes.get(String(n["id"]).trim_prefix("skill:"), {}) as Dictionary
		&"dash":
			return nodes.get("dash_" + String(n["id"]).trim_prefix("dash:"), {}) as Dictionary
		&"acc":
			return nodes.get(String(n["id"]).trim_prefix("acc:"), {}) as Dictionary
		&"gitem":
			return nodes.get(String(n["item"]), {}) as Dictionary
		&"gslot":
			return nodes.get("slot_" + String(n["slot"]), {}) as Dictionary
		&"tier":
			return generic.get("tier_path" if n.get("path", &"") != &"" else "tier", {}) as Dictionary
		&"gform_base", &"gupgrade", &"gturn":
			return generic.get(String(kind), {}) as Dictionary
	return {}


static func why(n: Dictionary) -> String:
	return str(row(n).get("why", ""))


static func what(n: Dictionary, fallback: String) -> String:
	return str(row(n).get("what", fallback))


const REAL_DIR: String = "res://assets/skill_previews/r13e/"


## Run 13 E: the recorded before/after strip of an upgrade (tools/r13e_mod_strips.gd: 32 frames, 16 without it then 16 with it), "" when there is none.
static func real_strip(n: Dictionary) -> String:
	if n.is_empty() or n.get("kind", &"") != &"snode":
		return ""
	var p: String = REAL_DIR + String(n["sid"]) + ".png"
	return p if ResourceLoader.exists(p) else ""


static func demo(n: Dictionary) -> Dictionary:
	return row(n).get("demo", {}) as Dictionary


static func _live() -> bool:
	return persist and DisplayServer.get_name() != "headless" and not Bridge.playing


## True the first time the Grimoire opens in live play.
static func first_time() -> bool:
	if not _live():
		return false
	if not _seen_read:
		_seen_read = true
		seen = read_seen(SEEN_PATH)
	return not seen


## Is the guide seen at this version in the file at `path`? (A missing file, or one from before Run 22, is not.)
static func read_seen(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(path) != OK:
		return false
	return bool(cf.get_value("grimoire", "seen", false)) and int(cf.get_value("grimoire", "seen_v", 0)) >= SEEN_VERSION


static func mark_seen() -> void:
	seen = true
	if not _live():
		return
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("grimoire", "seen", true)
	cf.set_value("grimoire", "seen_v", SEEN_VERSION)
	cf.save(SEEN_PATH)
