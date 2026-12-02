class_name HintTable
extends RefCounted
## Run 34 lane U (GG, class playtest 18 Nov: "too many words on screen"; the key hints floated in the air or over trunks): THE hint table.
## data/ui/hints.json holds every hint a player meets in one place: the drawn key caps ("caps": glyph actions + <= 3 words + where it stands),
## the unlock / reward cards ("cards"), the HUD keys card's words ("keys") and the Esc menu's lines ("esc"). The systems that draw a hint
## (OpeningKeyPrompt, StoryKeyPrompt, FootCaps, KitMoment, GapCap, the Mawroot, WeaponMoment, BigMoment, HeroHud's card, the pause menu) read it
## here while F2 FEEL > R34 SHORT HINTS is ON; OFF is Run 33 exactly (their own strings, the plate over his head).
## A "word" is a token with a letter in it: numbers, key glyphs and {action} slots are not words ("WELL STONE 2: +20 MANA" is 3).
## "stand": plant = planted on the floor ahead of him when it shows (a signpost in the world); thing = on the floor beside the thing it teaches
## (the Mawroot's parry); lip = on the floor at the gap's lip (the dash); weapon = one key ON each thing it picks (the awakening's three weapons). Numbers live in data/config.json "hints".

const PATH: String = "res://data/ui/hints.json"
const ROW: StringName = &"r34u_short_hints"
const STANDS: Array[String] = ["plant", "thing", "lip", "weapon"]

static var _data: Dictionary = {}
static var _loaded: bool = false


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("FEEL", ROW, "R34 SHORT HINTS", "ON (Run 34, GG's class playtest: too many words, hints floating in the air): every hint comes from data/ui/hints.json, at most hints.max_words (3) words plus the key the keys card shows (LMB, SHIFT); key caps stand on the floor beside the thing they teach (planted hints.plant_px ahead of him, never within hints.clear_px of his body; the Mawroot's parry beside it, the dash at the gap's lip) instead of over his head; the awakening's pick puts 1 2 3 on the three weapons after 4 s; a missed shrine gets a Q TOUCH cap; each unlock holds him up to 0.9 s (never near an enemy) as its cap appears; the keys card, the unlock cards, the Esc lines and the toasts are cut to their shortest. OFF: Run 33's text, no stops, the plate over his head", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func reload() -> void:
	_loaded = true
	_data = {}
	if not FileAccess.file_exists(PATH):
		return
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if v is Dictionary:
		_data = v as Dictionary


static func data() -> Dictionary:
	if not _loaded:
		reload()
	return _data


static func section(name: String) -> Dictionary:
	var s: Variant = data().get(name, {})
	return s if s is Dictionary else {}


static func max_words() -> int:
	return CombatConfig.get_i("hints", "max_words", 3)


## How far ahead of him (px) a planted cap stands.
static func plant_px() -> float:
	return CombatConfig.get_f("hints", "plant_px", 56.0)


## Half the width of his drawing with the weapon out in front (px: the 48 px body and its blade) and the clear gap a cap keeps from it: a plate never touches his body (the lead, 02:50: >= 4 px).
static func body_half() -> float:
	return CombatConfig.get_f("hints", "body_half_px", 34.0)


## Extra distance a cap stands out when planted: he is still sliding (an unlock stop, a landing) and must not run into it.
static func slide_px() -> float:
	return CombatConfig.get_f("hints", "slide_px", 8.0)


static func clear_px() -> float:
	return CombatConfig.get_f("hints", "clear_px", 4.0)


## The cap for `id`: {keys: Array, words: String, stand: String, arrows: bool}, {} when the table has none.
static func cap(id: String) -> Dictionary:
	var c: Variant = section("caps").get(id, {})
	return c as Dictionary if c is Dictionary else {}


static func has_cap(id: String) -> bool:
	return not cap(id).is_empty()


## The cap's actions as StringNames (the caps draw each action's own binding).
static func cap_keys(id: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for k: Variant in (cap(id).get("keys", []) as Array):
		out.append(StringName(String(k)))
	return out


static func cap_words(id: String) -> String:
	return String(cap(id).get("words", ""))


static func stand_of(id: String) -> String:
	return String(cap(id).get("stand", "plant"))


## A word of the 3-word rule: a token with a letter. Key glyph slots ("{jump}") do not count.
static func word_count(text: String) -> int:
	var n: int = 0
	for tok: String in text.split(" ", false):
		if tok.begins_with("{") and tok.ends_with("}"):
			continue
		var has_letter: bool = false
		for i: int in tok.length():
			var c: String = tok.substr(i, 1)
			if c.to_upper() != c.to_lower():
				has_letter = true
				break
		if has_letter:
			n += 1
	return n


## A card's text with its {action} slots replaced by the key bound now ("GRAPPLE {grapple}" -> "GRAPPLE E") and {item} by `item`.
static func fill(text: String, item: String = "") -> String:
	var out: String = text.replace("{item}", item)
	var guard: int = 0
	while out.contains("{") and guard < 8:
		var a: int = out.find("{")
		var b: int = out.find("}", a)
		if b < 0:
			break
		var action: String = out.substr(a + 1, b - a - 1)
		out = out.substr(0, a) + OpeningKeyPrompt.glyph(StringName(action)) + out.substr(b + 1)
		guard += 1
	return out


## The card for `id` (ON: the table's, filled); OFF or no row: `old` (Run 33's line, exactly).
static func card(id: String, old: String, item: String = "") -> String:
	if not on():
		return old
	var t: String = String(section("cards").get(id, ""))
	return fill(t, item) if t != "" else old


## One word of the HUD keys card ("attack" -> "ATTACK"), `old` with the row OFF.
static func key_word(id: String, old: String) -> String:
	if not on():
		return old
	return String(section("keys").get(id, old))


## An Esc menu line: section "esc", key `id`; `old` with the row OFF or no entry.
static func esc(id: String, old: String) -> String:
	if not on():
		return old
	return String(section("esc").get(id, old))


## Where the floor is under (x, y_from): the y of the first world / one-way surface below, or `fallback` when the ray hits nothing.
static func floor_y(world: World2D, x: float, y_from: float, mask: int, exclude: Array[RID], fallback: float) -> float:
	if world == null:
		return fallback
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(x, y_from), Vector2(x, y_from + 600.0), mask, exclude)
	var hit: Dictionary = world.direct_space_state.intersect_ray(q)
	return float((hit["position"] as Vector2).y) if not hit.is_empty() else fallback


## Every problem in the table (the test fails on a non-empty list): a cap over max_words, no keys, a key that is not an action, a bad stand,
## a card over max_words once its slots are filled with one letter.
static func problems() -> Array[String]:
	var out: Array[String] = []
	var mx: int = max_words()
	var caps: Dictionary = section("caps")
	for id: Variant in caps:
		var c: Dictionary = caps[id] as Dictionary
		var w: String = String(c.get("words", ""))
		if word_count(w) > mx or w == "":
			out.append("cap %s: '%s' is %d words (max %d)" % [id, w, word_count(w), mx])
		var ks: Array = c.get("keys", []) as Array
		if ks.is_empty():
			out.append("cap %s: no keys" % id)
		for k: Variant in ks:
			if not InputMap.has_action(StringName(String(k))):
				out.append("cap %s: '%s' is not an input action" % [id, k])
		if not STANDS.has(String(c.get("stand", ""))):
			out.append("cap %s: stand '%s' is not one of %s" % [id, c.get("stand", ""), STANDS])
	var cards: Dictionary = section("cards")
	for id: Variant in cards:
		var t: String = String(cards[id]).replace("{item}", "ANCHOR GREAVES" if String(id) == "in_grimoire" else "")
		if word_count(t) > mx:
			out.append("card %s: '%s' is %d words (max %d)" % [id, t, word_count(t), mx])
	var tab: Dictionary = section("tab")  # Run 34 U item 3: the simple Tab's rows
	var tmax: int = CombatConfig.get_i("hints", "tab_max_words", 6)
	var rows: Array = (tab.get("powers", []) as Array).duplicate()
	for w: Variant in (tab.get("weapons", {}) as Dictionary):
		rows.append((tab["weapons"] as Dictionary)[w])
	rows.append(tab.get("unarmed", {}))
	for k: Variant in (tab.get("upgrade_text", {}) as Dictionary):
		var ut: String = String((tab["upgrade_text"] as Dictionary)[k])
		if word_count(ut) > tmax:
			out.append("tab upgrade_text %s: '%s' is over %d words" % [k, ut, tmax])
	for r: Variant in rows:
		var rd: Dictionary = r as Dictionary
		var label: String = String(rd.get("id", rd.get("name", "?")))
		if word_count(String(rd.get("text", ""))) > tmax:
			out.append("tab %s: '%s' is over %d words" % [label, rd.get("text", ""), tmax])
		if word_count(String(rd.get("name", ""))) > mx or String(rd.get("name", "")) == "":
			out.append("tab %s: name '%s' is over %d words" % [label, rd.get("name", ""), mx])
		for a: Variant in (rd.get("keys", []) as Array):
			if not InputMap.has_action(StringName(String(a))):
				out.append("tab %s: '%s' is not an input action" % [label, a])
		if not ResourceLoader.exists(String(rd.get("icon", ""))):
			out.append("tab %s: icon '%s' does not exist" % [label, rd.get("icon", "")])
	for id: Variant in section("esc"):  # the Esc menu lines: <= 6 words (a footer carries three key names)
		var ew: String = String(section("esc")[id])
		if word_count(ew) > CombatConfig.get_i("hints", "esc_max_words", 6):
			out.append("esc %s: '%s' is over the esc word limit" % [id, ew])
	for id: Variant in section("keys"):
		var kw: String = String(section("keys")[id])
		if word_count(kw) > mx:
			out.append("keys %s: '%s' is over %d words" % [id, kw, mx])
	return out
