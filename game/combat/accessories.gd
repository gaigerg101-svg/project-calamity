class_name AccessorySet
extends RefCounted
## The hero's accessories (docs/design/ACCESSORIES_V3.md section 3). Day 01 C2 builds the two showcase picks as playtest toggles:
##   A1 Mirror-Tongue Brooch (&"brooch"): a gold parry sends the shot back at whoever fired it; the parry window is 7 f, not 8.
##   A2 Open Vial (&"open_vial"): hold the vial button VIAL_POUR_F frames to pour a vial charge on the ground instead of drinking
##       it: AWAKE_F frames Awakened (the awakened look, every hit a crit = CRIT_MULT damage). The charge is gone (no heal from it).
## The other nine are listed (PLANNED) so the playtest menu can show them greyed. HeroCombat owns one set (hero.combat.accessories)
## and applies the rules; this class only keeps what is worn.
##
## Public API (for the playtest menu):
##   set_accessory(id, on) -> bool   false = unknown or not built yet (nothing changes)
##   has_accessory(id) -> bool       worn now
##   is_built(id) -> bool            built = can be toggled; planned ones are greyed
##   ids() -> Array[StringName]      every accessory id, A1 to A11 in order
##   display_name(id) -> String      the placeholder name from the design doc
##   changed(id, on)                 signal on every real change

signal changed(id: StringName, on: bool)

const BROOCH: StringName = &"brooch"
const OPEN_VIAL: StringName = &"open_vial"
const BUILT: Array[StringName] = [&"brooch", &"open_vial"]
## Run 06 C1 (V3_RUN_06.md table C1): the six loadout accessories (2 slots, worn through Loadout, never the F2 ACCESSORIES rows). Their behaviour:
##   ember_greaves  +12% run speed (Hero reads speed_mult)            seraph_wings  double jump = a wing flap, and glide (RelicSet)
##   veil_hollow    the dash is Blink (Loadout.dash_mode)              (Thorn Sigil retired, Run 09 R9: GG cut the thorns finisher)
##   storm_choker   a perfect parry releases a violet thunderclap      grave_lantern a hard landing is a ground-slam shock
const LOADOUT: Array[StringName] = [&"ember_greaves", &"seraph_wings", &"veil_hollow", &"storm_choker", &"grave_lantern"]
const EMBER_SPEED_MULT: float = 1.12
const PLANNED: Array[StringName] = [&"wisp_lantern", &"glass_halo", &"grudge_ledger", &"quick_draw_cord", &"fletching",
	&"parry_chalk", &"second_circle", &"shadow_hem", &"unfinished_sonnet"]
const NAMES: Dictionary[StringName, String] = {
	&"brooch": "Mirror-Tongue Brooch", &"open_vial": "Open Vial", &"wisp_lantern": "Wanting-Wisp Lantern",
	&"glass_halo": "Glass Halo", &"grudge_ledger": "Grudge Ledger", &"quick_draw_cord": "Quick-Draw Cord",
	&"fletching": "Rope-Maker's Fletching", &"parry_chalk": "Parry Chalk", &"second_circle": "Second Circle",
	&"shadow_hem": "Shadow Hem", &"unfinished_sonnet": "Unfinished Sonnet",
	&"ember_greaves": "Ember Greaves", &"seraph_wings": "Seraph Wings", &"veil_hollow": "Veil of the Hollow",
	&"storm_choker": "Storm Choker", &"grave_lantern": "Grave Lantern",
}
## A1: the Brooch's parry window (the design's cost: one frame shorter than the base 8 f).
const BROOCH_PARRY_F: int = 7  ## Night 01: the whole window. Night 02 A3: the perfect window is BROOCH_PARRY_COST_F frames shorter instead
const BROOCH_PARRY_COST_F: int = 1
## A2: frames the vial button is held to pour (a shorter press is a drink), Awakened frames (8 s), crit damage multiplier.
const VIAL_POUR_F: int = 20
const AWAKE_F: int = 480
const CRIT_MULT: float = 1.5
const VIAL_MAX: int = 3

var _on: Dictionary[StringName, bool] = {}


func set_accessory(id: StringName, on: bool) -> bool:
	if not BUILT.has(id) and not LOADOUT.has(id):
		return false
	if has_accessory(id) == on:
		return true
	_on[id] = on
	changed.emit(id, on)
	return true


func has_accessory(id: StringName) -> bool:
	return _on.get(id, false) and not R48NoWings.gone(id)  # Run 48 W: F2 AIR > R48 NO WINGS (no wing feathers on the double jump)


func is_built(id: StringName) -> bool:
	return BUILT.has(id) or LOADOUT.has(id)


## Run 06 C1: the run speed factor of what is worn (Ember Greaves +12 %).
## Run 09 B3: with F2 FX > EMBER GREAVES NEW (default) the numbers are data: the product of the `run_speed_mult` stats of everything
## equipped in Inventory (data/gear.json: Ember Greaves 1.2), plus the greaves' own when they are worn only through the old slots.
func speed_mult() -> float:
	if not F2Tunables.get_b(&"r9b_greaves", true):
		return EMBER_SPEED_MULT if has_accessory(&"ember_greaves") else 1.0
	return _gear_mult(&"run_speed_mult")


## Run 09 B3: the ground acceleration factor (Ember Greaves 1.4 in data/gear.json); 1.0 with the F2 row OFF.
func accel_mult() -> float:
	if not F2Tunables.get_b(&"r9b_greaves", true):
		return 1.0
	return _gear_mult(&"accel_mult")


func _gear_mult(stat: StringName) -> float:
	var v: float = Inventory.stat(stat, 1.0)
	if has_accessory(&"ember_greaves") and not Inventory.wears(&"ember_greaves"):
		v *= float((Inventory.item(&"ember_greaves").get("stats", {}) as Dictionary).get(String(stat), 1.0))
	return v


func ids() -> Array[StringName]:
	var out: Array[StringName] = BUILT.duplicate()
	out.append_array(PLANNED)
	return out


func display_name(id: StringName) -> String:
	return NAMES.get(id, String(id))


## Every worn id (for logs and the Bridge state).
func worn() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in BUILT:
		if has_accessory(id):
			out.append(id)
	return out
