class_name RelicSet
extends RefCounted
## Which movement relics the hero carries (night 01 block E). ONE place every relic reads:
##   hero.relics.has(&"rampart")
## The F2 lab menu toggles them, a Bridge tape sets them with a "relics" key in its header
## (["rampart", "sigh"]), the unlock ceremony turns "sigh" on. Nothing else keeps relic state.
## `built` is false for relics a later block fills (the menu greys those rows).

signal changed(id: StringName, on: bool)

const IDS: Array[StringName] = [&"rampart", &"sigh", &"line", &"wings", &"talons"]
const INFO: Dictionary[StringName, Dictionary] = {
	&"rampart": {"name": "RAMPART SIGIL", "blurb": "the dash is a ram", "built": true},
	&"sigh": {"name": "BOTTLED SIGH", "blurb": "jump again in the air", "built": true},
	&"line": {"name": "LEVIATHAN LINE", "blurb": "grapple hook: pull, hold, slingshot", "built": true},
	&"wings": {"name": "ICHOR WINGS", "blurb": "hold jump in the air to glide", "built": true},
	&"talons": {"name": "GARGOYLE TALONS", "blurb": "wall grip and wall jump", "built": false},
}

var _on: Dictionary[StringName, bool] = {}


## Day 02: relics that start ON when a person plays a lab (GG: "E did nothing", the hook started off). Not in a headless
## run (the tests), so a test still starts with none.
static func live_default(id: StringName) -> bool:
	return id == &"line" and DisplayServer.get_name() != "headless"


## A lab calls this once after its hero exists. Never for a tape (Bridge.playing: a tape sets its own relics in its header) and
## never when `--relics=` names the set.
static func apply_live_defaults(h: Hero) -> void:
	if Bridge.playing or Bridge.cmdline().has("relics"):
		return
	for id: StringName in IDS:
		if live_default(id) and h.relics.is_built(id):
			h.relics.set_on(id, true)


## Night 02 A2: a relic that has a skill node (data/skills.json) is only on while that node is unlocked (UNLOCK ALL counts), so a
## locked skill is really off in play. `_on` stays what the menu, a tape or the ceremony set.
func has(id: StringName) -> bool:
	# Run 06 C1: Seraph Wings (a loadout accessory) is a double jump (the Sigh's) and a glide (the Wings'), whatever is unlocked
	if (id == &"sigh" or id == &"wings") and Loadout.has_accessory(&"seraph_wings"):
		return true
	return _on.get(id, false) and SkillTree.relic_allowed(id)


func set_on(id: StringName, on: bool) -> void:
	if not (id in IDS):
		push_warning("RelicSet: unknown relic '%s'" % id)
		return
	if has(id) == on:
		return
	_on[id] = on
	changed.emit(id, on)


func toggle(id: StringName) -> bool:
	set_on(id, not has(id))
	return has(id)


func is_built(id: StringName) -> bool:
	return bool(INFO.get(id, {}).get("built", false))


func display_name(id: StringName) -> String:
	return String(INFO.get(id, {}).get("name", String(id).to_upper()))


func blurb(id: StringName) -> String:
	return String(INFO.get(id, {}).get("blurb", ""))


## The relics that are on, in IDS order.
func ids_on() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in IDS:
		if has(id):
			out.append(id)
	return out


## Exactly these relics on (a tape header or --relics=a,b). Unknown names are ignored with a warning.
func set_from(ids: Array) -> void:
	var want: Dictionary[StringName, bool] = {}
	for v: Variant in ids:
		var id: StringName = StringName(String(v).strip_edges())
		if id != &"" and id in IDS:
			want[id] = true
		elif id != &"":
			push_warning("RelicSet: unknown relic '%s' in %s" % [id, ids])
	for id: StringName in IDS:
		set_on(id, want.has(id))


func clear() -> void:
	set_from([])


## "rampart,sigh" or "all" -> list.
static func parse(text: String) -> Array[StringName]:
	var out: Array[StringName] = []
	if text.strip_edges() == "all":
		for id: StringName in IDS:
			if bool(INFO[id]["built"]):
				out.append(id)
		return out
	for part: String in text.split(",", false):
		out.append(StringName(part.strip_edges()))
	return out
