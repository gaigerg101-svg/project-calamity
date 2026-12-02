class_name TierUpMoment
extends RefCounted
## Run 22 lane B (GG G8 / B1 / F4: "tiers you can see"): buying a weapon tier in the Grimoire (the tier pips on a weapon page, the gear panel's UPGRADE
## button, the F2 slider in test mode excepted) plays a tier-up moment the moment the book closes and he is on screen:
##   * the weapon already wears its new colours and sparks (the paper doll reads WeaponTiers.tier_of every tick: a test pins that);
##   * a burst on him in the TIER's own colours (usable_colours: never gold or brown) and a one-line card "FERRUM TIER 3: CRIMSON EDGE";
##   * Loadout.tier_moment(weapon, tier) fires: lane A's tier-up effect hangs on that signal (data/fx_picks.json: a distinct pixelfx look per weapon,
##     nothing gold). While it is unwired, this class's own burst is the look (default_fx).
##   * a tier purchase replaces the gold unlock beam (IchorDrop.beam_pending is cleared when a tier-up played): gold means parry only.
## The sound is the Grimoire's own tier_up event (bands by tier), played at the click. F2 SKILLS > R22 TIER-UP MOMENT OFF = Run 21 (the gold beam).
## While the Grimoire is open (the tree is paused) the moment waits in `pending`; SkillTreeScreen.close() calls flush().

const ROW: StringName = &"r22b_tierup_moment"

static var pending: Array[Dictionary] = []  ## {weapon, tier} waiting for the book to close
static var plays: int = 0
static var last_card: String = ""
static var log_lines: Array[String] = []
static var default_fx: bool = true  ## lane A's effect, once wired to Loadout.tier_moment, sets this false


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


## A tier was bought (Loadout.changed "tier:<weapon>" with a higher tier). Plays now, or when the book closes.
static func note(weapon: StringName, tier: int) -> void:
	if not on() or Loadout.test_mode:
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.paused and SkillTreeScreen.books_open <= 0:
		return  # paused by something else (the F2 menu, the pause menu): no moment, and nothing waits for a book that is not open
	pending.append({"weapon": weapon, "tier": tier})
	if tree != null and not tree.paused:
		flush(tree)


## Plays every waiting tier-up on the hero (nothing when there is no hero: they are dropped, not kept for another room).
static func flush(tree: SceneTree) -> void:
	if pending.is_empty() or tree == null:
		return
	var items: Array[Dictionary] = pending.duplicate()
	pending.clear()
	var hero: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	if hero == null or not is_instance_valid(hero):
		return
	for it: Dictionary in items:
		play(tree, hero, StringName(str(it["weapon"])), int(it["tier"]))
	IchorDrop.beam_pending = false  # the tier-up replaces the gold unlock beam


static func card_text(weapon: StringName, tier: int) -> String:
	var wname: String = str(Inventory.item(weapon).get("name", String(weapon))).to_upper()
	return "%s TIER %d: %s" % [wname, tier, WeaponTiers.tier_name(weapon, tier).to_upper()]


## The burst's palette: four [head, arms, ring] rows from the tier's colours (lightest = head), rotated so the motes differ.
static func palette(weapon: StringName, tier: int) -> Array:
	var cols: Array[Color] = TierPreview.usable_colours(weapon, tier)
	for pad: Color in [Color("766c98"), Color("b5b4d0"), Color("f8f2e0")]:  # a tier of gold and ink (the top ones) falls back to the silver of the eye
		if cols.size() < 3:
			cols.append(pad)
	var n: int = cols.size()
	var out: Array = []
	for k: int in 4:
		out.append([cols[n - 1], cols[(k + n / 2) % n], cols[k % maxi(1, n / 2)]])
	return out


static func play(tree: SceneTree, hero: Node2D, weapon: StringName, tier: int) -> void:
	plays += 1
	last_card = card_text(weapon, tier)
	Loadout.tier_moment.emit(weapon, tier)
	if default_fx and Loadout.moment != null:
		Loadout.moment.burst(hero, tier, palette(weapon, tier))
	if Loadout.moment != null:
		Loadout.moment.say_card(last_card)
	log_lines.append("%s tier %d: %s" % [weapon, tier, last_card])
