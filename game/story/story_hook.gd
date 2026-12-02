class_name StoryHook
extends RefCounted
## Run 57 lane S (GG 29 Nov 20:59: "my partner needs to understand what has been built and where we can add real dialogue and short
## cutscenes"): the named places where the partner's words go. A hook is an EMPTY, named line key: the game calls `StoryHook.fire(key, ...)`
## at its moment; while data/story/lines.json has no text for that key nothing is said and NOTHING is added to the tree (no node, group,
## meta or child), so a hook is a no-op on both sides of every row. When the partner writes the line (the same file and schema as every
## other line: who, text, want, s), the existing line system says it (StoryLines.say: the speaker's own place and style). A short cutscene
## can hang on the same key: a beat file data/beats/<key>.json plays through Beats (the existing cutscene steps) when it exists.
## The hooks, their places and what press shows each: data/story/hooks.json and docs/goal57/HOOKS.md. Never called in the finale.
## No words are written here: every key below is empty until the partner fills it.

const DATA: String = "res://data/story/hooks.json"
const BEATS_DIR: String = "res://data/beats/%s.json"

static var log: Array[String] = []  ## every fire, in order (tests, the walk): "<key>" or "<key>:said" / "<key>:beat"
static var fired: Dictionary = {}  ## key -> times fired this run (once-only hooks read it)
static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(DATA):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_data = v as Dictionary if v is Dictionary else {}
	return _data


## Every hook key, in the file's order.
static func keys() -> Array[String]:
	var out: Array[String] = []
	for k: Variant in (data().get("hooks", {}) as Dictionary).keys():
		out.append(String(k))
	return out


static func spec(key: StringName) -> Dictionary:
	return (data().get("hooks", {}) as Dictionary).get(String(key), {}) as Dictionary


## The hook `key` at its moment. `speaker` stands under the words (the hero for his thoughts and for Desire's voice; `other` for anyone else,
## e.g. a boss or a soldier, chosen by the line's "who"). Once-only hooks ("once": true in hooks.json) fire one time a run. True when
## something was said or played. In the finale it does nothing (R57Scope.finale()): the hook does nothing there.
static func fire(key: StringName, speaker: Node2D = null, other: Node2D = null) -> bool:
	if R57Scope.finale():
		return false
	# R62T begin
	if R62Lines.no_dialogue():
		return false  # Run 62 T (D1, STORY > R62 NO DIALOGUE): the partner's hooks stay in the code, unused
	# R62T end
	var k: String = String(key)
	if bool(spec(key).get("once", true)) and fired.has(k):
		return false
	fired[k] = int(fired.get(k, 0)) + 1
	log.append(k)
	var did: bool = false
	if StoryLines.text(k) != "":
		var who: String = String(StoryLines.row(k).get("who", "mono"))
		var at: Node2D = speaker if (who == "mono" or who == "desire" or other == null) else other
		if at != null and is_instance_valid(at) and at.is_inside_tree() and StoryLines.say(k, at) != null:
			log.append(k + ":said")
			did = true
	if FileAccess.file_exists(BEATS_DIR % k) and speaker != null and is_instance_valid(speaker):
		if Beats.play(StringName(k), {"hero": speaker}):
			log.append(k + ":beat")
			did = true
	return did


## The hook after `seconds` (a SceneTreeTimer: no node is added to the tree), e.g. a thought a moment after he arrives somewhere.
static func fire_in(key: StringName, speaker: Node2D, seconds: float, other: Node2D = null) -> void:
	if speaker == null or not speaker.is_inside_tree():
		return
	var t: SceneTree = speaker.get_tree()
	var sw: WeakRef = weakref(speaker)
	var ow: WeakRef = weakref(other) if other != null else null
	t.create_timer(seconds, false, true).timeout.connect(func() -> void:
		var s: Node2D = sw.get_ref() as Node2D
		if s != null and s.is_inside_tree():
			StoryHook.fire(key, s, (ow.get_ref() as Node2D) if ow != null else null))


## A new BEGIN (Story.begin) or a test: every once-only hook may fire again.
static func reset() -> void:
	fired.clear()
	log.clear()
	_data = {}
