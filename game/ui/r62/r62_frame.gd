class_name R62Frame
extends RefCounted
## Run 62 F (D5, STORY > R62 CONCISE, asked through R62Scope.concise(); and Esc > MAP through lane M's R62Map with STORY > R62 MAP).
## GG 1 Dec ~16:00: "game will be concise and easy to udnerstand ... how can we make other things more ocncise".
##   The word table: data/ui/r62_words.json "replace" = {before: after} for UI words drawn through UiStyle (text, width and everything built
##       on them: buttons, prompts, headers, key lines) and the Esc lines; one table, so the same word means the same thing everywhere and GG can
##       edit it. A line that goes is cut at its source (asked through concise()), never mapped to "" (its plate would stay). docs/goal62/WORDS.md
##       lists every string on the route, before -> after.
##   Esc > MAP: a row in the pause menu (after RESUME) only when R62Map.available(tree); pressing it opens the map over the pause menu
##       (the map pauses the world itself, remembers the paused state and restores it; Esc on the map closes only the map).
## OFF: Run 61's words and menus exactly.

const WORDS_PATH: String = "res://data/ui/r62_words.json"
const MAP_ID: StringName = &"r62_map"
const MAP_LABEL: String = "MAP"
const MAP_REFUSED: String = "NO MAP HERE"

static var _words: Dictionary = {}
static var _loaded: bool = false
static var log: Array[String] = []  ## tests: "map open", "map refused"


# ------------------------------------------------------------------ the word table
static func reload() -> void:
	_loaded = true
	_words = {}
	if not FileAccess.file_exists(WORDS_PATH):
		return
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(WORDS_PATH))
	if not v is Dictionary:
		return
	for sec: String in ["replace", "same_word"]:  # replace: shorter; same_word: one name for one thing
		var d: Variant = (v as Dictionary).get(sec, null)
		if d is Dictionary:
			_words.merge(d as Dictionary, true)


static func words() -> Dictionary:
	if not _loaded:
		reload()
	return _words


## The word a player reads for `s`: the table's after with the row ON, `s` itself otherwise (and for any string the table does not hold).
static func w(s: String) -> String:
	if s == "" or not R62Scope.concise():
		return s
	var t: Dictionary = words()
	return String(t[s]) if t.has(s) else s


# ------------------------------------------------------------------ the screens
## The Esc page is its buttons: no PAUSED, no line about the row under the cursor, no footer; an ask or an answer is one or two words.
static func esc_lean() -> bool:
	return R62Scope.concise()


## The title: no "DEMO 3   THE SHOWCASE" line; the corner keeps one small version word ("V0.1").
static func title_lean() -> bool:
	return R62Scope.concise()


## "V0.1 SHOWCASE" -> "V0.1" (the first word of the build's version).
static func version_word(v: String) -> String:
	return v.get_slice(" ", 0) if title_lean() else v


## Tab: every page but GEAR says what the book is in three lines, where MOVE's legend stood (the lit ring = can buy, the tick = owned).
const TAB_LINES: Array[String] = ["ICHOR BUYS THE LIT ONES", "ENTER OR CLICK: BUY", "Q  E: PAGES    TAB: CLOSE"]
const TAB_LINES_Y: float = 280.0


static func tab_lines_on() -> bool:
	return R62Scope.concise()


# ------------------------------------------------------------------ Esc > MAP (lane M's map)
## The MAP row is offered (the row ON, a hero in an area of the route: lane M's rules; a fight does not hide it).
static func map_ok(tree: SceneTree) -> bool:
	return tree != null and R62Scope.map() and R62Map.available(tree)


## Opens the map over the pause menu (lane M: the world stays paused under it and its state comes back on close; Esc on the map closes
## only the map). False when it cannot open now (a line under the buttons then).
static func open_map(tree: SceneTree) -> bool:
	var ok: bool = tree != null and R62Map.open_from(tree)
	log.append("map open" if ok else "map refused")
	return ok
