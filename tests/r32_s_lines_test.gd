extends GdUnitTestSuite
## Run 32 S (GG 18 Nov: "the dialog is so AI like", "why is there selling a goat"): every first-act line (lines.json beat 1-13, every
## lore.json line) is 12 words or fewer, DRAFT, and the goat is gone. Rewritten against docs/goal32/WORLD_BIBLE.md.

const LORE: String = "res://data/story/lore.json"
const MAX_WORDS: int = 12


func _rows(path: String) -> Dictionary:
	return (JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary).get("lines", {}) as Dictionary


func _first_act() -> Dictionary:
	var out: Dictionary = {}
	var own: Dictionary = _rows(StoryLines.DATA)
	for k: Variant in own.keys():
		var r: Dictionary = own[k] as Dictionary
		if r.has("beat") and int(r.get("beat", 99)) <= 13:
			out[k] = r
	var lore: Dictionary = _rows(LORE)
	for k: Variant in lore.keys():
		out[k] = lore[k]
	return out


func test_every_first_act_line_is_twelve_words_or_fewer() -> void:
	var rows: Dictionary = _first_act()
	assert_int(rows.size()).override_failure_message("the first act has its lines").is_greater(60)
	for k: Variant in rows.keys():
		var t: String = str((rows[k] as Dictionary).get("text", ""))
		var words: int = t.split(" ", false).size()
		assert_int(words).override_failure_message("%s: %d words (> %d): %s" % [k, words, MAX_WORDS, t]).is_less_equal(MAX_WORDS)


func test_every_first_act_line_is_draft_and_the_goat_is_gone() -> void:
	var rows: Dictionary = _first_act()
	for k: Variant in rows.keys():
		var r: Dictionary = rows[k] as Dictionary
		assert_str(str(r.get("tag", ""))).override_failure_message("%s is not DRAFT" % k).is_equal("DRAFT")
		assert_str(str(r.get("text", "")).to_lower()).override_failure_message("%s still talks goats" % k).not_contains("goat")


## Leftover 2 (main, 12:00): the rest of the first act through the Sapheart (the awakening, the Forest and the Deep, the boss, the card)
## is in the checked set by name, so a line moved out of its beat still counts.
const FOREST_TO_CARD: Array[String] = ["awaken_hush", "awaken_1", "awaken_2", "awaken_offer", "awaken_mana", "awaken_pick", "awaken_after",
	"forest_seren", "mono_forest", "forest_parry", "forest_ichor", "forest_shrine", "forest_dash", "forest_roots_mono",
	"sap_before", "sap_kill", "sap_spare", "sap_gift", "mono_kill", "mono_spare", "card_later", "card_cairnspire"]


func test_the_forest_awakening_and_cards_are_first_act() -> void:
	var rows: Dictionary = _first_act()
	for k: String in FOREST_TO_CARD:
		assert_bool(rows.has(k)).override_failure_message("%s is not checked as first act" % k).is_true()
		var t: String = str((rows.get(k, {}) as Dictionary).get("text", ""))
		assert_int(t.split(" ", false).size()).override_failure_message("%s: %s" % [k, t]).is_less_equal(MAX_WORDS)
	for k: String in ForestLevel.EDGE_LINES:
		assert_bool(rows.has(k)).override_failure_message("the Forest's edge line %s" % k).is_true()
	for k: Variant in ForestLevel.KIT_LINES.values():
		assert_bool(rows.has(str(k))).override_failure_message("the Forest's kit line %s" % k).is_true()
