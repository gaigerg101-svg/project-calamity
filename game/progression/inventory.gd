extends Node
## Run 09 contract (lead, Step 0). Lane C owns this file and finishes it (saving, the Grimoire, prices); lanes A and B only CALL it.
## The gear the hero owns and wears, and the Ichor purse. Reads data/gear.json (the only gear file). Autoload name: Inventory.
##
## API (stable for every lane):
##   item(id) -> Dictionary                 the gear.json row ({} = unknown)
##   items(slot = "") -> Array[Dictionary]  every row, or the rows that fit a slot (acc1/acc2/acc3 all take slot "acc")
##   owned() -> Array[StringName], owns(id) -> bool
##   equipped_in(slot) -> StringName        slot: weapon_main | weapon_alt | armor | boots | acc1 | acc2 | acc3 ("" = empty)
##   equip(id, slot = "") -> bool           puts an owned item in a slot (its own slot when "" ; the first free acc slot for "acc")
##   unequip(slot)
##   slot_locked(slot) -> bool, unlock_slot(slot) -> bool, slot_cost(slot) -> int   acc3 is locked until bought with Ichor
##   ichor() -> int, add_ichor(n), can_afford(cost) -> bool
##   buy(id) -> bool                        pays item.ichor_cost and owns it (test mode: free)
##   tier_of(weapon) -> int, upgrade(weapon) -> bool, upgrade_cost(weapon) -> int (-1 = at tier 8)
##   tier_row(weapon, tier = 0) -> Dictionary   the gear.json tier row (0 = the current tier)
##   looks() -> Array[Dictionary]           the `look` of every equipped item + "id" + "tier", for HeroVisual.set_gear
##   stat(name, default) -> float           summed stats of everything equipped (data/gear.json stats_known says sum or product)
##   wears(id) -> bool                      equipped in any slot
## Signals: ichor_changed(balance), equipped(slot, id), bought(id), upgraded(weapon, tier), gear_changed() (after any change).
## The old systems keep working: the weapon, the weapon tiers, the accessories and the purse are written through to Loadout
## (Loadout.weapon / tier:<w> / accessory:<i> / Loadout.ichor), which HeroCombat, AccessorySet and the old skill pages read.

signal ichor_changed(balance: int)
signal equipped(slot: StringName, id: StringName)
signal bought(id: StringName)
signal upgraded(weapon: StringName, tier: int)
signal gear_changed()

const DATA_PATH: String = "res://data/gear.json"
const PRODUCT_STATS: Array[StringName] = [&"run_speed_mult", &"accel_mult", &"damage_taken_mult", &"damage_mult", &"draw_speed_mult"]
const MAX_STATS: Array[StringName] = [&"flight_time"]

var _data: Dictionary = {}
var _rows: Dictionary[StringName, Dictionary] = {}
var _owned: Array[StringName] = []
var _eq: Dictionary[StringName, StringName] = {}
var _unlocked: Array[StringName] = []


func _ready() -> void:
	reset_to_defaults()
	_import_loadout.call_deferred()
	Chain.restore_outside.call_deferred()  # Run 24 B: a game closed mid-chain gets the player's own xp and purse back at once (whatever scene starts: the lab, the title)
	Loadout.changed.connect(func(key: StringName) -> void:  # Run 12 D: the Grimoire's LIMITED ICHOR OFF keeps the purse full
		if key == &"ichor":
			GrimoireToggles.refill())


## Run 09 C3: a saved game (or F2 / CHEATS) may already wear accessories through the old 2-slot Loadout. Those that are gear rows
## become owned and go into acc1 / acc2, so the Grimoire's slots show what he wears (once, at start; tests reset both).
func _import_loadout() -> void:
	var accs: Array = Loadout.accessories()
	for i: int in mini(accs.size(), 2):
		var id: StringName = StringName(str(accs[i]))
		if id == &"" or item(id).is_empty() or wears(id) or bool(item(id).get("hidden", false)):  # Run 11 D: hidden rows are not worn
			continue
		if not _owned.has(id):
			_owned.append(id)
		var slot: StringName = StringName(str(item(id).get("slot", "")))
		_eq[StringName("acc%d" % (i + 1)) if slot == &"acc" else slot] = id
	gear_changed.emit()


func reset_to_defaults() -> void:
	_data = _read()
	_rows.clear()
	for r: Variant in _data.get("items", []) as Array:
		var d: Dictionary = r as Dictionary
		_rows[StringName(str(d.get("id", "")))] = d
	_owned.clear()
	_eq.clear()
	for s: Variant in _data.get("slots", []) as Array:
		_eq[StringName(str(s))] = &""
	var st: Dictionary = _data.get("start", {}) as Dictionary
	for id: Variant in st.get("owned", []) as Array:
		_owned.append(StringName(str(id)))
	var eqd: Dictionary = st.get("equipped", {}) as Dictionary
	for s: Variant in eqd.keys():
		_eq[StringName(str(s))] = StringName(str(eqd[s]))
	_unlocked.clear()


func _read() -> Dictionary:
	if not FileAccess.file_exists(DATA_PATH):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	return v as Dictionary if v is Dictionary else {}


func item(id: StringName) -> Dictionary:
	if R48NoWings.gone(id) and _rows.has(id):  # Run 48 W (F2 AIR > R48 NO WINGS): the row is kept, read as hidden (every "hidden" check already skips it)
		var h: Dictionary = (_rows[id] as Dictionary).duplicate()
		h["hidden"] = true
		return h
	return _rows.get(id, {}) as Dictionary


func items(slot: StringName = &"") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in _rows:
		if R48NoWings.gone(id):
			continue  # Run 48 W: F2 AIR > R48 NO WINGS: no list offers the wings
		var r: Dictionary = _rows[id]
		if slot == &"" or _fits(r, slot):
			out.append(r)
	return out


func _fits(r: Dictionary, slot: StringName) -> bool:
	var s: String = String(slot)
	if s.begins_with("acc"):
		return str(r.get("slot", "")) == "acc"
	var fits: Array = r.get("fits", [r.get("slot", "")]) as Array
	return fits.has(s)


func owned() -> Array[StringName]:
	return _owned.duplicate()


func owns(id: StringName) -> bool:
	return _owned.has(id)


func equipped_in(slot: StringName) -> StringName:
	return _eq.get(slot, &"")


func wears(id: StringName) -> bool:
	return id != &"" and _eq.values().has(id) and not R48NoWings.gone(id)  # Run 48 W: F2 AIR > R48 NO WINGS: worn wings count as not worn


func slot_locked(slot: StringName) -> bool:
	var locked: Dictionary = _data.get("locked_slots", {}) as Dictionary
	return locked.has(String(slot)) and not _unlocked.has(slot) and not _test()


## Run 09 C3: the Ichor price of a locked slot (0 = not a locked slot).
func slot_cost(slot: StringName) -> int:
	var locked: Dictionary = _data.get("locked_slots", {}) as Dictionary
	return int((locked.get(String(slot), {}) as Dictionary).get("ichor_cost", 0))


func unlock_slot(slot: StringName) -> bool:
	if not slot_locked(slot):
		return true
	var c: int = int(((_data.get("locked_slots", {}) as Dictionary)[String(slot)] as Dictionary).get("ichor_cost", 0))
	if not _pay(c):
		return false
	_unlocked.append(slot)
	gear_changed.emit()
	return true


func equip(id: StringName, slot: StringName = &"") -> bool:
	var r: Dictionary = item(id)
	if r.is_empty() or not owns(id) or R48NoWings.gone(id):  # Run 48 W: F2 AIR > R48 NO WINGS: the wings never go on
		return false
	var s: StringName = slot
	if s == &"":
		s = StringName(str(r.get("slot", "")))
		if s == &"acc":
			s = &""
			for a: StringName in [&"acc1", &"acc2", &"acc3"]:
				if _eq.get(a, &"") == &"" and not slot_locked(a):
					s = a
					break
			if s == &"":
				s = &"acc1"
	if not _eq.has(s) or slot_locked(s) or not _fits(r, s):
		return false
	for other: StringName in _eq:  # one item lives in one slot
		if _eq[other] == id:
			_eq[other] = &""
	_eq[s] = id
	if not String(s).begins_with("form_"):  # Run 12 D: a form changes the drawing of a weapon, not which weapon is in hand
		_write_through()
	equipped.emit(s, id)
	gear_changed.emit()
	return true


func unequip(slot: StringName) -> void:
	if _eq.get(slot, &"") == &"":
		return
	_eq[slot] = &""
	if not String(slot).begins_with("form_"):
		_write_through()
	equipped.emit(slot, &"")
	gear_changed.emit()


func ichor() -> int:
	return Loadout.ichor


## Run 22 B (GG F4): Ichor EARNED (an enemy's shards, a broken dummy): it fills the purse AND the level bar. add_ichor stays what pays,
## refunds and fills the SHOWCASE purse: those never level him up.
func earn_ichor(n: int) -> void:
	add_ichor(n)
	if n > 0:
		Loadout.add_xp(n)


func add_ichor(n: int) -> void:
	GrimoireToggles.note_pickup(n)  # Run 12 D: Ichor picked up while the purse is UNLIMITED counts towards the purse he gets back
	Loadout.ichor = maxi(0, Loadout.ichor + n)
	ichor_changed.emit(Loadout.ichor)
	GrimoireToggles.refill()


func can_afford(cost: int) -> bool:
	return _test() or Loadout.ichor >= cost


func _pay(cost: int) -> bool:
	if _test():
		return true
	if Loadout.ichor < cost:
		return false
	add_ichor(-cost)
	return true


func buy(id: StringName) -> bool:
	var r: Dictionary = item(id)
	if r.is_empty() or owns(id) or not needs_met(id) or R48NoWings.gone(id):  # Run 48 W: the wings are never sold
		return false
	if not _pay(int(r.get("ichor_cost", 0))):
		return false
	_owned.append(id)
	bought.emit(id)
	gear_changed.emit()
	return true


## Run 25 lane A: a reward (BEGIN's room rewards, Chain): owned for free, whatever the purse or test mode. False when already owned.
func give(id: StringName) -> bool:
	if item(id).is_empty() or owns(id) or R48NoWings.gone(id):  # Run 48 W: never a reward or loot
		return false
	_owned.append(id)
	bought.emit(id)
	gear_changed.emit()
	return true


## Run 25 lane A: the chain takes a reward back when it ends (it was never his outside BEGIN): off any slot, not owned.
func take(id: StringName) -> void:
	unwear(id)
	if _owned.has(id):
		_owned.erase(id)
		gear_changed.emit()


## Run 09 C3: the tier the game fights with (WeaponTiers: F2 / tapes / the tree), so the Grimoire's two halves agree.
func tier_of(weapon: StringName) -> int:
	return WeaponTiers.tier_of(weapon)


func tier_row(weapon: StringName, tier: int = 0) -> Dictionary:
	var t: int = tier if tier > 0 else tier_of(weapon)
	for row: Variant in item(weapon).get("tiers", []) as Array:
		if int((row as Dictionary).get("tier", 0)) == t:
			return row as Dictionary
	return {}


func upgrade_cost(weapon: StringName) -> int:
	var t: int = tier_of(weapon)
	if t >= 8:
		return -1
	return int(tier_row(weapon, t + 1).get("cost", 0))


func upgrade(weapon: StringName) -> bool:
	var c: int = upgrade_cost(weapon)
	if c < 0 or not _pay(c):
		return false
	var t: int = tier_of(weapon) + 1
	F2Tunables.set_value(StringName("tier_%s" % weapon), float(t))  # what WeaponTiers (and so combat) reads, as the tree does
	Loadout.set_value(StringName("tier:%s" % weapon), t)
	upgraded.emit(weapon, t)
	gear_changed.emit()
	return true


func looks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: StringName in _eq:
		var id: StringName = _eq[s]
		if id == &"" or R48NoWings.gone(id):
			continue  # Run 48 W: F2 AIR > R48 NO WINGS: no wing drawing on him
		var look: Dictionary = (item(id).get("look", {}) as Dictionary).duplicate(true)
		look["id"] = String(id)
		look["slot"] = String(s)
		look["tier"] = tier_of(id) if item(id).has("tiers") else 1
		out.append(look)
	return out


func stat(stat_name: StringName, default: float = 0.0) -> float:
	if stat_name == &"damage_taken_mult":
		return _stat(stat_name, default) * R35Assist.damage_mult()  # Run 35 U item 6: the assist setting (1.0 unless a player chose 50 % or 0 %)
	return _stat(stat_name, default)


func _stat(stat_name: StringName, default: float) -> float:
	var product: bool = PRODUCT_STATS.has(stat_name)
	var biggest: bool = MAX_STATS.has(stat_name)
	var v: float = 1.0 if product else default
	var seen: bool = false
	for s: StringName in _eq:
		var id: StringName = _eq[s]
		if id == &"":
			continue
		if String(s).begins_with("form_"):
			continue  # Run 12 D: a weapon form's numbers apply only to that weapon (WeaponForms), never as worn stats
		if bool(item(id).get("hidden", false)):
			continue  # Run 11 D: a hidden row (the Quick-Draw Cord, the Fletching: now bow skill nodes) gives nothing while worn
		var st: Dictionary = item(id).get("stats", {}) as Dictionary
		if not st.has(String(stat_name)):
			continue
		var x: float = float(st[String(stat_name)])
		if product:
			v *= x
		elif biggest:
			v = x if not seen else maxf(v, x)
		else:
			v += x
		seen = true
	for own: StringName in _owned:  # Run 12 D: a consumable (the Well Stones) counts for good once bought
		if str(item(own).get("slot", "")) == "consumable":
			var cs: Dictionary = item(own).get("stats", {}) as Dictionary
			if cs.has(String(stat_name)):
				v += float(cs[String(stat_name)])
				seen = true
	# Run 11 D (GG's answer 1): an owned skill node with "stats" (data/skill_nodes.json: QUICK DRAW, FLETCHING) counts like worn gear
	for n: Dictionary in SkillNodes.all():
		var ns: Dictionary = n.get("stats", {}) as Dictionary
		if ns.is_empty() or not ns.has(String(stat_name)) or not SkillNodes.is_owned(n["id"]):
			continue
		var y: float = float(ns[String(stat_name)])
		if product:
			v *= y
		elif biggest:
			v = y if not seen else maxf(v, y)
		else:
			v += y
		seen = true
	if stat_name == &"run_speed_mult":  # Run 22 B ring 2 (F2 R22 LEVEL RING 2, default OFF): the level's run speed %
		v *= 1.0 + Loadout.level_stat(&"move_speed_pct") / 100.0
	if stat_name == &"max_hp" or stat_name == &"max_mana":  # Run 22 B (GG F4): the level rewards count like worn gear
		var lv: float = Loadout.level_stat(stat_name)
		if lv != 0.0:
			v += lv
			seen = true
	var r38: float = R38Nodes.stat_add(stat_name)  # Run 38 U: the HEART (+1 max_hp) and WELL (+4 mana_regen) nodes once bought
	if r38 != 0.0:
		v += r38
		seen = true
	return v if (seen or product) else default


func _test() -> bool:
	return Loadout.test_mode


## Run 12 D: the form of a weapon he holds (&"" = the base weapon).
func form_of(weapon: StringName) -> StringName:
	return _eq.get(StringName("form_%s" % weapon), &"")


## Run 12 D: takes an item off, whatever slot it is in.
func unwear(id: StringName) -> void:
	for s: StringName in _eq:
		if _eq[s] == id:
			unequip(s)
			return


## Run 12 D: can this consumable be bought yet (its "needs" row is owned)?
func needs_met(id: StringName) -> bool:
	var n: StringName = StringName(str(item(id).get("needs", "")))
	return n == &"" or owns(n)


## The old systems read Loadout: the main weapon and the accessories (acc1, acc2 -> the 2 old slots; boots count as an accessory
## for the old AccessorySet so Ember Greaves keeps working until lane B moves it). Lane C may change how, not that it happens.
func _write_through() -> void:
	var w: StringName = _eq.get(&"weapon_main", &"")
	if w != &"" and Loadout.weapon != w:
		Loadout.set_value(&"weapon", w)
	var accs: Array[StringName] = []
	for s: StringName in [&"boots", &"acc1", &"acc2", &"acc3"]:
		var id: StringName = _eq.get(s, &"")
		if id != &"" and Loadout.options("accessories").any(func(o: Variant) -> bool: return str((o as Dictionary).get("id", "")) == String(id)):
			accs.append(id)
	for i: int in Loadout.SLOTS:
		var want: StringName = accs[i] if i < accs.size() else &""
		if Loadout.accessories()[i] != want:
			Loadout.set_value(StringName("accessory:%d" % i), want)
