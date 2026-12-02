extends Node
## Run 06: the hero's loadout. Every system reads it (HeroCombat for the RMB alternate, the dash for its mode, the accessories, the HUD,
## the skill tree screen, F2 LOADOUT / TEST). Lane C owns this file and data/loadout.json.
##
## API (stable for lanes A and B):
##   weapon: StringName                  the equipped weapon (ferrum, arcanum, umbra, sagitta)
##   tier_of(w) -> int, path_of(w) -> StringName
##   rmb_of(w) -> StringName             the equipped RMB alternate id ("" = the weapon's base special)
##   dash_mode() -> StringName           dash, blink, hook, ram (an accessory may force one: Veil of the Hollow = blink)
##   has_accessory(id) -> bool           worn in one of the 2 slots
##   accessories() -> Array[StringName]  the 2 slots ("" = empty)
##   test_mode: bool                     every node, accessory, alternate and dash mode unlocked, free upgrades
##   set_value(key, value)               key: weapon, rmb_alt:<w>, dash_mode, accessory:<slot>, tier:<w>, path:<w>, test_mode
##   options(kind) -> Array              kind: rmb_alts:<w>, dash_modes, accessories (rows of data/loadout.json)
##   changed(key)                        signal after every real change
## Run 06 C1 additions:
##   dash_mode_for(hero) -> StringName   the mode in force for this hero: the selected one when it is unlocked (relics, test mode), else dash
##   is_unlocked(kind, id, hero) -> bool kind: dash_mode, rmb_alt (weapon in id as "weapon:alt"), accessory
##   rmb_alt_for(w) -> Dictionary        the data row of the equipped alternate ({} = the base special)
##   alt_attack(w) -> AttackData         the alternate's move (null = the base special)
##   cycle(kind) -> StringName           hotkey helper (rmb_alt, dash_mode, accessory0, accessory1): the next option, saved
##   apply_to(hero)                      weapon in slot A, the worn accessories on its AccessorySet (also called when anything changes)
##   persist / save_path                 the test seam: tests leave persist false (headless is false already) or point save_path at a temp file
##
## Run 22 B additions (the level bar; the HUD is the lead's: it only READS these):
##   level() -> int                 1 .. Levels.max_level() (always 1 with F2 SKILLS > R22 LEVELS OFF)
##   level_progress() -> float      0..1 towards the next level (1.0 at the top)
##   xp -> int                      the Ichor earned in total (saved with the loadout, key "xp")
##   xp_in_level() / xp_for_next()  the bar as numbers: earned since this level began / needed for the next (0 at the top)
##   add_xp(n)                      Ichor EARNED (Inventory.earn_ichor calls it; a spend or the SHOWCASE purse never does)
##   level_stat(stat) -> float      the sum of the level rewards (max_hp, max_mana, damage_pct, ...); Inventory.stat() adds max_hp / max_mana
##   level_damage_mult() -> float   1 + damage_pct / 100 (WeaponTiers.damage_mult multiplies it in)
##   leveled_up(level, card)        signal, once per level gained; xp_changed(xp, level) after every earn
##
## Saved in user://loadout.cfg (live play only: a real window and no tape). Tests never read or write GG's file.

signal changed(key: StringName)
## Run 22 B (GG F4): the level bar. leveled_up fires once per level gained (the card is "LEVEL 3: +10 MANA"); xp_changed after every Ichor earned.
signal leveled_up(level: int, card: String)
signal xp_changed(xp: int, level: int)
## Run 22 B (GG G8 / B1): a weapon tier was bought and he is on screen (the Grimoire is closed). Lane A's tier-up effect hangs on this.
signal tier_moment(weapon: StringName, tier: int)

const DATA_PATH: String = "res://data/loadout.json"
const SAVE_PATH: String = "user://loadout.cfg"
const SECTION: String = "loadout"
const SLOTS: int = 2
const ALT_DIR: String = "res://data/attacks/alt/"
## Which relic a dash mode is a part of (the relics stay unlocks; test mode unlocks everything).
const DASH_NEEDS: Dictionary[StringName, StringName] = {&"hook": &"line", &"ram": &"rampart"}

var weapon: StringName = &"ferrum"
var test_mode: bool = false
var moment: LevelUpMoment = null  ## Run 22 B: made in _ready
var xp: int = 0  ## Run 22 B: the Ichor EARNED in total (the level bar); never goes down when the purse is spent
var ichor: int = 12  ## the purse the skill screen spends (Run 06 C2; data/tree_pages.json says what a tier costs; test mode is free)
var persist: bool = false  ## live play turns it on in _ready; tests leave it off
var save_path: String = SAVE_PATH
# R61F begin
var r61_migrated: int = 0  ## Run 61 F (N8): loadout.cfg's r61_migrated (R61Menu.MIGRATION once its one-time TEST MODE reset ran)
var r61_test_reset: bool = false  ## Run 61 F: this launch turned a saved TEST MODE OFF (tests, the head's proof)
# R61F end
var autoapply: bool = false  ## a saved loadout exists: a hero that spawns gets it (Hero._ready asks apply_to)
var _tier: Dictionary = {}
var _crit_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _tier_seen: Dictionary = {}  ## Run 22 B: the last tier each weapon was seen at (a rise is a tier-up moment)
var _path: Dictionary = {}
var _rmb: Dictionary = {}
var _acc: Array[StringName] = [&"", &""]
var _dash: StringName = &"dash"
var _data: Dictionary = {}
var _alts: Dictionary[StringName, AttackData] = {}


func _ready() -> void:
	reset_to_defaults()
	persist = DisplayServer.get_name() != "headless" and not Bridge.playing
	if persist:
		load_saved()
	register_f2()
	changed.connect(_on_changed)
	xp_changed.connect(func(_xp: int, _lv: int) -> void: sync_f2())  # Run 22 B: the F2 level row follows the bar
	moment = LevelUpMoment.new()  # Run 22 B (GG F4): the level-up moment: the opal beam and burst, the one-line card, the chime
	moment.name = "LevelUpMoment"
	add_child(moment)
	leveled_up.connect(moment.play)
	get_tree().node_added.connect(_on_node_added)


## Live play only: the tape and the tests always start from the defaults.
func reset_to_defaults() -> void:
	_data = _read()
	var d: Dictionary = _data.get("defaults", {}) as Dictionary
	weapon = StringName(str(d.get("weapon", "ferrum")))
	_tier = (d.get("tier", {}) as Dictionary).duplicate()
	_path = (d.get("path", {}) as Dictionary).duplicate()
	_rmb = (d.get("rmb_alt", {}) as Dictionary).duplicate()
	_acc = [&"", &""]
	var a: Array = d.get("accessories", ["", ""]) as Array
	for i: int in mini(SLOTS, a.size()):
		_acc[i] = StringName(str(a[i]))
	_dash = StringName(str(d.get("dash_mode", "dash")))
	test_mode = bool(d.get("test_mode", false))
	ichor = int(d.get("ichor", 12))
	LevelUpMoment.room_key = 0  # Run 27 T: a fresh start has had no level card yet
	xp = int(d.get("xp", 0))
	_tier_seen = _tier.duplicate()
	autoapply = false


func _read() -> Dictionary:
	if not FileAccess.file_exists(DATA_PATH):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	return v as Dictionary if v is Dictionary else {}


# ------------------------------------------------------------------ saving
func save() -> bool:
	if not persist or save_path == "":
		return false
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value(SECTION, "weapon", String(weapon))
	cf.set_value(SECTION, "tier", _tier)
	cf.set_value(SECTION, "path", _path)
	cf.set_value(SECTION, "rmb_alt", _rmb)
	cf.set_value(SECTION, "accessories", [String(_acc[0]), String(_acc[1])])
	cf.set_value(SECTION, "dash_mode", String(_dash))
	cf.set_value(SECTION, "test_mode", test_mode)
	# R61F begin
	if R61Scope.menu():  # Run 61 F (N8): a file written with the main menu's toggle in play never has its TEST MODE reset again
		r61_migrated = maxi(r61_migrated, R61Menu.MIGRATION)
	if r61_migrated > 0:
		cf.set_value(SECTION, R61Menu.MIGRATED_KEY, r61_migrated)
	# R61F end
	cf.set_value(SECTION, "ichor", ichor)
	cf.set_value(SECTION, "xp", xp)
	return cf.save(save_path) == OK


## Reads the file at save_path (a missing or broken file changes nothing). Returns true when something was read.
func load_saved() -> bool:
	if save_path == "" or not FileAccess.file_exists(save_path):
		return false
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(save_path) != OK or not cf.has_section(SECTION):
		return false
	weapon = StringName(str(cf.get_value(SECTION, "weapon", String(weapon))))
	var t: Variant = cf.get_value(SECTION, "tier", _tier)
	if t is Dictionary:
		_tier = (t as Dictionary).duplicate()
	var p: Variant = cf.get_value(SECTION, "path", _path)
	if p is Dictionary:
		_path = (p as Dictionary).duplicate()
	var r: Variant = cf.get_value(SECTION, "rmb_alt", _rmb)
	if r is Dictionary:
		_rmb = (r as Dictionary).duplicate()
	var a: Variant = cf.get_value(SECTION, "accessories", [])
	if a is Array:
		for i: int in mini(SLOTS, (a as Array).size()):
			_acc[i] = StringName(str((a as Array)[i]))
	_dash = StringName(str(cf.get_value(SECTION, "dash_mode", String(_dash))))
	# R61F begin
	r61_migrated = int(cf.get_value(SECTION, R61Menu.MIGRATED_KEY, 0))
	if R61Scope.menu() and R61Menu.migrate_loadout(cf, SECTION):  # Run 61 F (N8, MIGRATIONS[24]'s companion): a saved TEST MODE is turned OFF once
		r61_migrated = R61Menu.MIGRATION
		r61_test_reset = true
	elif R61Scope.menu():
		r61_migrated = maxi(r61_migrated, R61Menu.MIGRATION)
	# R61F end
	test_mode = bool(cf.get_value(SECTION, "test_mode", test_mode))
	ichor = int(cf.get_value(SECTION, "ichor", ichor))
	xp = maxi(0, int(cf.get_value(SECTION, "xp", xp)))  # Run 22 B: an old file has none: level 1
	_tier_seen = _tier.duplicate()  # what was saved is not a tier-up
	_sanitize()
	autoapply = true
	return true


## Run 07 B0: an old saved loadout may name a weapon or an accessory that no menu offers any more (the bow, the daggers, the Thorn Sigil):
## the weapon goes back to the sword and the slot is emptied.
func _sanitize() -> void:
	if is_hidden("weapon", weapon):
		weapon = &"ferrum"
	for i: int in SLOTS:
		if is_hidden("accessory", _acc[i]):
			_acc[i] = &""


# ------------------------------------------------------------------ reading
func tier_of(w: StringName) -> int:
	return int(_tier.get(String(w), 1))


func path_of(w: StringName) -> StringName:
	return StringName(str(_path.get(String(w), "")))


func rmb_of(w: StringName) -> StringName:
	return StringName(str(_rmb.get(String(w), "")))


## The mode that is equipped (Veil of the Hollow forces Blink). Whether it is unlocked is dash_mode_for().
func dash_mode() -> StringName:
	if has_accessory(&"veil_hollow"):
		return &"blink"
	return _dash


## The mode in force for this hero: the equipped one when it is unlocked (its relic, or test mode), else the plain dash.
func dash_mode_for(hero: Object) -> StringName:
	var m: StringName = dash_mode()
	if m == &"dash" or is_unlocked(&"dash_mode", m, hero):
		return m
	return &"dash"


## The dash mode that was picked (dash_mode() answers Blink while Veil of the Hollow is worn, whatever was picked).
func selected_dash() -> StringName:
	return _dash


func has_accessory(id: StringName) -> bool:
	return id != &"" and _acc.has(id) and not R48NoWings.gone(id)  # Run 48 W: F2 AIR > R48 NO WINGS: a worn Seraph Wings counts as not worn


func accessories() -> Array[StringName]:
	return _acc.duplicate()


func options(kind: String) -> Array:
	if kind.begins_with("rmb_alts:"):
		return ((_data.get("rmb_alts", {}) as Dictionary).get(kind.trim_prefix("rmb_alts:"), []) as Array).duplicate(true)
	var rows: Array = (_data.get(kind, []) as Array).duplicate(true)
	if kind == "accessories":  # Run 07 B0: hidden rows (Thorn Sigil) are data only, no menu offers them
		rows = rows.filter(func(r: Variant) -> bool: return not is_hidden("accessory", StringName(str((r as Dictionary).get("id", "")))))
	return rows


## Every row of a kind, hidden ones too (tools and tests; the menus use options()).
func options_all(kind: String) -> Array:
	if kind.begins_with("rmb_alts:"):
		return options(kind)
	return (_data.get(kind, []) as Array).duplicate(true)


## Run 07 B0 (GG, 9 Nov): what a player cannot pick. kind "weapon": the bow and the daggers while HeroCombat.showcase_only is on (the locked
## rule: hidden until after Dec 2). kind "accessory": the ids in data/loadout.json "hidden" (Thorn Sigil). Data stays; only the offers go.
func is_hidden(kind: String, id: StringName) -> bool:
	match kind:
		"weapon":
			return HeroCombat.showcase_only and HeroCombat.HIDDEN_TYPES.has(id)
		"accessory":  # Run 09: an id with no row (the retired Thorn Sigil in an old save) counts as hidden, so the slot empties
			if R48NoWings.gone(id):
				return true  # Run 48 W: F2 AIR > R48 NO WINGS: never offered, and a saved slot empties (_sanitize)
			return id != &"" and (((_data.get("hidden", {}) as Dictionary).get("accessories", []) as Array).has(String(id)) 				or not (_data.get("accessories", []) as Array).any(func(r: Variant) -> bool: return str((r as Dictionary).get("id", "")) == String(id)))
	return false


## The weapons a player can pick, in key order (Ferrum, Arcanum; all four when showcase_only is off).
func shown_weapons() -> Array[StringName]:
	var out: Array[StringName] = []
	for w: StringName in WEAPONS:
		if not is_hidden("weapon", w):
			out.append(w)
	return out


## What is available. Test mode opens everything. The relics stay unlocks: Hook needs the Leviathan Line, Ram the Rampart Sigil, a
## right-click alternate needs the weapon's special node; Blink, accessories and the plain dash are always there.
func is_unlocked(kind: StringName, id: StringName, hero: Object = null) -> bool:
	if test_mode:
		return true
	match kind:
		&"dash_mode":
			if not DASH_NEEDS.has(id):
				return true
			return hero != null and "relics" in hero and bool((hero.get("relics") as RelicSet).has(DASH_NEEDS[id]))
		&"rmb_alt":
			if id == &"":
				return true
			var w: StringName = StringName(String(id).get_slice(":", 0))
			var def: Dictionary = SkillTree.special_def(w)
			return def.is_empty() or SkillTree.is_unlocked(def["id"])
	return true


func rmb_alt_for(w: StringName) -> Dictionary:
	var id: StringName = rmb_of(w)
	if id == &"":
		return {}
	for row: Variant in options("rmb_alts:" + String(w)):
		if StringName(str((row as Dictionary).get("id", ""))) == id:
			return row as Dictionary
	return {}


## The equipped alternate's move (data/attacks/alt/<id>.tres, AttackData.alt_of = the base special). null = the base special.
func alt_attack(w: StringName) -> AttackData:
	var row: Dictionary = rmb_alt_for(w)
	if row.is_empty():
		return null
	var aid: StringName = StringName(str(row.get("attack", "")))
	if aid == &"":
		return null
	if not _alts.has(aid):
		var p: String = ALT_DIR + String(aid) + ".tres"
		if not ResourceLoader.exists(p):
			return null
		_alts[aid] = load(p) as AttackData
	return _alts[aid]


# ------------------------------------------------------------------ writing
func set_value(key: String, value: Variant) -> void:
	var parts: PackedStringArray = key.split(":")
	var before: Variant = _get_raw(key)
	match parts[0]:
		"weapon":
			weapon = StringName(str(value))
		"rmb_alt":
			_rmb[parts[1]] = str(value)
		"dash_mode":
			_dash = StringName(str(value))
		"accessory":
			_acc[clampi(int(parts[1]), 0, SLOTS - 1)] = StringName(str(value))
		"tier":
			_tier[parts[1]] = int(value)
		"path":
			_path[parts[1]] = str(value)
		"test_mode":
			test_mode = bool(value)
		"ichor":
			ichor = maxi(0, int(value))
		_:
			push_error("Loadout.set_value: unknown key %s" % key)
			return
	if before == _get_raw(key):
		return
	save()
	changed.emit(StringName(key))
	_apply_everywhere(parts[0])


func _get_raw(key: String) -> Variant:
	var parts: PackedStringArray = key.split(":")
	match parts[0]:
		"weapon": return weapon
		"rmb_alt": return _rmb.get(parts[1], "")
		"dash_mode": return _dash
		"accessory": return _acc[clampi(int(parts[1]), 0, SLOTS - 1)]
		"tier": return _tier.get(parts[1], 1)
		"path": return _path.get(parts[1], "")
		"test_mode": return test_mode
		"ichor": return ichor
	return null


## Run 06 C2: what a purchase takes from the purse. False when it cannot be paid. Test mode: free.
func spend(n: int) -> bool:
	if n <= 0 or test_mode:
		return true
	if ichor < n:
		return false
	set_value("ichor", ichor - n)
	return true


func can_afford(n: int) -> bool:
	return n <= 0 or test_mode or ichor >= n


func add_ichor(n: int) -> void:
	set_value("ichor", ichor + n)


# ------------------------------------------------------------------ Run 22 B: the level bar (GG F4)
const F2_LEVELS: StringName = &"r22b_levels"
const F2_MOMENT: StringName = &"r22b_levelup_moment"
const F2_LEVEL: StringName = &"r22b_level_test"
const F2_RING2: StringName = &"r22b_levels_ring2"


## Headless runs are the test gate, where every suite shares one process: a kill in one suite must not hand the next a level (more health, more mana).
## So the bar stays at 0 in a headless run unless a test opts in (the r22_b suites do, and put it back). Live play and the windowed walks are never headless.
var xp_in_headless: bool = false


## F2 SKILLS > R22 LEVELS (default ON). OFF = Run 21: no bar, no level stats, no moment, and no Ichor counts towards a level.
func levels_on() -> bool:
	if not xp_in_headless and DisplayServer.get_name() == "headless":
		return false
	if in_story():
		return false
	return F2Tunables.get_b(F2_LEVELS, true)


## Run 22 B: the story chain (the title, the opening, the landing room, the finale: rooms/showcase and rooms/finale, the same set that has no Ichor counter and
## no damage numbers) is played at the stats it was tuned at: no level bonuses, no xp, no card there. The Trials, the labs and the Enemy Hall carry the levels.
## data/levels.json "story_off": false lifts it. The answer is cached per scene.
var _story_scene: Node = null
var _story_now: bool = false


func in_story() -> bool:
	if not bool(Levels.data().get("story_off", true)) or not is_inside_tree():
		return false
	var cs: Node = get_tree().current_scene
	if cs == null:
		return false
	if cs != _story_scene:
		_story_scene = cs
		_story_now = DamageNumber.story_scene(get_tree())
	return _story_now


## F2 SKILLS > R22 LEVEL-UP MOMENT (default ON): the drawn burst, the card and the chime. OFF: the level still counts, silently.
func moment_on() -> bool:
	return levels_on() and F2Tunables.get_b(F2_MOMENT, true)


## F2 SKILLS > R22 LEVEL RING 2 (default OFF): the second ring of level rewards, crit chance and run speed (data/levels.json "ring2").
func ring2_on() -> bool:
	return levels_on() and F2Tunables.get_b(F2_RING2, false)


func level() -> int:
	return Levels.level_for_xp(xp) if levels_on() else 1


## 0..1 of the way to the next level (1.0 at the top, 0.0 with levels off): the HUD's bar.
func level_progress() -> float:
	return Levels.progress(xp) if levels_on() else 0.0


## Ichor earned since this level began, and what this level needs in all (0 at the top level): "14 / 20" under the bar.
func xp_in_level() -> int:
	return maxi(0, xp - Levels.xp_at(level())) if levels_on() else 0


func xp_for_next() -> int:
	var lv: int = level()
	if not levels_on() or lv >= Levels.max_level():
		return 0
	return Levels.xp_at(lv + 1) - Levels.xp_at(lv)


## Ichor EARNED (an enemy's shards, a dummy: Inventory.earn_ichor). Fills the bar; every level crossed fires leveled_up once.
func add_xp(n: int) -> void:
	if n <= 0 or not levels_on():
		return
	var before: int = Levels.level_for_xp(xp)
	xp += n
	var after: int = Levels.level_for_xp(xp)
	save()
	xp_changed.emit(xp, after)
	if after > before:
		_levels_applied()  # the stats first (the hero's max health and mana follow), then the moment
		for lv: int in range(before + 1, after + 1):
			leveled_up.emit(lv, Levels.card(lv, ring2_on()))


## F2 TEST and tests: jump to a level without the moment (the stats follow).
func set_level(lv: int) -> void:
	xp = Levels.xp_at(clampi(lv, 1, Levels.max_level()))
	save()
	xp_changed.emit(xp, level())
	_levels_applied()


## Test seam: does _hero_spawned() ask for a re-apply right now? (1 yes, 0 no)
func _hero_spawned_calls_gear_changed() -> int:
	return 1 if xp > 0 else 0


## A hero spawned: the new scene is current by now, so he reads the level stats again (or drops them, in the story). Nothing to say at xp 0.
func _hero_spawned() -> void:
	if xp > 0:
		_levels_applied()


func _levels_applied() -> void:
	if is_inside_tree() and has_node(^"/root/Inventory"):
		(get_node(^"/root/Inventory") as Node).emit_signal(&"gear_changed")  # Hero._apply_gear_stats re-reads max_hp (a gain heals by the gain)


## The sum of one stat over the levels reached: max_hp, max_mana, damage_pct (and the second ring's crit_pct, move_speed_pct).
func level_stat(stat: StringName) -> float:
	if levels_on():
		return Levels.stat_sum(level(), stat, ring2_on())
	if Chain.active and levels_carried() and in_story():  # Run 24 B: BEGIN's finale plays at the chain's arrival level (no xp, no card there)
		return Levels.stat_sum(Levels.level_for_xp(xp), stat, F2Tunables.get_b(F2_RING2, false))
	return 0.0


## Run 24 B: the levels count at all (F2 SKILLS > R22 LEVELS on; a headless run only when a test opts in). The chain's arrival level reads it.
func levels_carried() -> bool:
	if not xp_in_headless and DisplayServer.get_name() == "headless":
		return false
	return F2Tunables.get_b(F2_LEVELS, true)


## Ring 2: the chance (0..1) that a hero hit is a crit (x MoveRunner.crit_mult, the crit impact). 0 with ring 2 off. `roll` < 0 = a real roll;
## a test passes its own.
func crit_roll(roll: float = -1.0) -> bool:
	var chance: float = level_stat(&"crit_pct") / 100.0
	if chance <= 0.0:
		return false
	return (_crit_rng.randf() if roll < 0.0 else roll) < chance


func level_damage_mult() -> float:
	return 1.0 + level_stat(&"damage_pct") / 100.0


## The next option of a kind (the cycle hotkeys and the F2 rows): rmb_alt (the weapon in hand), dash_mode, accessory0, accessory1.
## Only unlocked options are visited. Returns the new id.
func cycle(kind: StringName, hero: Object = null) -> StringName:
	var ids: Array[StringName] = []
	var cur: StringName = &""
	var key: String = ""
	match kind:
		&"rmb_alt":
			key = "rmb_alt:" + String(weapon)
			for row: Variant in options("rmb_alts:" + String(weapon)):
				var rid: StringName = StringName(str((row as Dictionary).get("id", "")))
				if is_unlocked(&"rmb_alt", StringName("%s:%s" % [weapon, rid]), hero):
					ids.append(rid)
			cur = rmb_of(weapon)
		&"dash_mode":
			key = "dash_mode"
			for row: Variant in options("dash_modes"):
				var did: StringName = StringName(str((row as Dictionary).get("id", "")))
				if is_unlocked(&"dash_mode", did, hero):
					ids.append(did)
			cur = _dash
		&"accessory0", &"accessory1":
			var slot: int = 0 if kind == &"accessory0" else 1
			key = "accessory:%d" % slot
			ids.append(&"")
			for row: Variant in options("accessories"):
				var aid: StringName = StringName(str((row as Dictionary).get("id", "")))
				if aid != _acc[1 - slot]:
					ids.append(aid)
			cur = _acc[slot]
		_:
			return &""
	if ids.is_empty():
		return cur
	var at: int = ids.find(cur)
	var nxt: StringName = ids[(at + 1) % ids.size()] if at >= 0 else ids[0]
	set_value(key, String(nxt))
	return nxt


# ------------------------------------------------------------------ Run 06 C3: test mode hotkeys and the dummy
## While TEST MODE is on (Esc > Settings > TEST MODE, or F2 > TEST): F7 cycles the right-click alternate of the weapon in hand, F8 the dash mode,
## F10 accessory slot 1 (Shift+F10 slot 2), F5 spawns a training dummy in front of the hero. Free keys: F1 F2 F3 F4 F6 F9 and G are the game's.
const HOTKEY_RMB: Key = KEY_F7
const HOTKEY_DASH: Key = KEY_F8
const HOTKEY_ACC: Key = KEY_F10
const HOTKEY_DUMMY: Key = KEY_F5
const DUMMY_GROUP: StringName = &"test_dummy"
const DUMMY_KEEP: int = 3


func _unhandled_key_input(event: InputEvent) -> void:
	if not test_mode:
		return
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and not hotkey(k.physical_keycode, k.shift_pressed).is_empty():
		get_viewport().set_input_as_handled()


## One test hotkey. Returns the message it showed ("" = not one of ours). Also the test seam: no key event needed.
func hotkey(code: Key, shift: bool = false) -> String:
	if not test_mode:
		return ""
	var hero: Object = get_tree().get_first_node_in_group(&"hero")
	var msg: String = ""
	match code:
		HOTKEY_RMB:
			var rid: StringName = cycle(&"rmb_alt", hero)
			msg = "RIGHT CLICK: %s" % _name_of("rmb_alts:" + String(weapon), rid)
		HOTKEY_DASH:
			msg = "DASH: %s" % _name_of("dash_modes", cycle(&"dash_mode", hero))
		HOTKEY_ACC:
			var slot: int = 1 if shift else 0
			msg = "ACCESSORY %d: %s" % [slot + 1, _name_of("accessories", cycle(&"accessory%d" % slot, hero))]
		HOTKEY_DUMMY:
			if spawn_dummy() != null:
				msg = "DUMMY"
			else:
				msg = "NO HERO TO PUT A DUMMY IN FRONT OF"
	if msg != "":
		TestToast.say(get_tree(), msg)
	return msg


## A training dummy 96 px in front of the hero (the last DUMMY_KEEP stay, older ones go).
func spawn_dummy() -> Node2D:
	var hero: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	if hero == null or hero.get_parent() == null:
		return null
	var dir: float = -1.0 if int(hero.get("facing")) < 0 else 1.0
	var d: StrawDummy = StrawDummy.new()
	d.add_to_group(DUMMY_GROUP)
	d.position = hero.position + Vector2(dir * 96.0, 0.0)
	hero.get_parent().add_child(d)
	var old: Array[Node] = get_tree().get_nodes_in_group(DUMMY_GROUP)
	while old.size() > DUMMY_KEEP:
		old.pop_front().queue_free()
	return d


## Run 07 B0: the name (upper case) of what is equipped, for the Esc > CHEATS page: kind rmb_alt (the weapon in hand), dash_mode, accessory0, accessory1.
func equipped_name(kind: StringName) -> String:
	match kind:
		&"rmb_alt":
			return _name_of("rmb_alts:" + String(weapon), rmb_of(weapon))
		&"dash_mode":
			return _name_of("dash_modes", _dash)
		&"accessory0":
			return _name_of("accessories", _acc[0])
		&"accessory1":
			return _name_of("accessories", _acc[1])
	return ""


## Run 07 B0: the cheats that must be re-applied every tick (god mode, infinite mana, no cooldowns) reach every hero from here.
func _physics_process(_delta: float) -> void:
	if is_inside_tree():
		CheatsRuntime.tick(get_tree())


# ------------------------------------------------------------------ wiring
## Puts the loadout on a hero: the worn accessories on its AccessorySet and (with_weapon) the weapon in slot A. Safe to call any time.
## The hero's own weapon keys (1-4, the wheel) write back here, so the loadout always names the weapon in hand.
func apply_to(hero: Object, with_weapon: bool = true) -> void:
	if hero == null or not ("combat" in hero):
		return
	var c: Object = hero.get("combat") as Object
	if c == null:
		return
	if hero is Hero and not hero.has_node(^"AccessoryEffects"):
		var fx: AccessoryEffects = AccessoryEffects.new()
		hero.add_child(fx)
		fx.setup(hero as Hero)
	if not c.has_meta(&"loadout_synced"):
		c.set_meta(&"loadout_synced", true)
		c.connect(&"weapon_changed", _on_hero_weapon)
	if is_hidden("weapon", weapon):  # Run 07 B0: the bow and the daggers are not offered (a saved or scripted pick falls back to the sword)
		weapon = &"ferrum"
	if with_weapon and (c.get("weapon") as StringName) != weapon and weapon in HeroCombat.ALL_TYPES:
		if test_mode:
			c.call(&"set_slot", &"a", weapon)
		else:
			c.call(&"select_weapon", weapon)
	for w: StringName in WEAPONS:  # Run 06 C2: the saved path picks go back into the upgrade paths (the skill screen's choice)
		var pw: StringName = path_of(w)
		if pw != &"" and UpgradePaths.picks.get(w, &"") != pw:
			UpgradePaths.pick(w, pw)
	var set_: AccessorySet = c.get("accessories") as AccessorySet
	if set_ != null:
		for id: StringName in AccessorySet.LOADOUT:
			set_.set_accessory(id, has_accessory(id))


func _on_hero_weapon(w: StringName) -> void:
	if w != weapon and w in HeroCombat.ALL_TYPES:
		weapon = w
		save()
		changed.emit(&"weapon")


func _apply_everywhere(key: String = "") -> void:
	if not is_inside_tree():
		return
	for h: Node in get_tree().get_nodes_in_group(&"hero"):
		apply_to(h, key == "weapon")


func _on_changed(key: StringName) -> void:
	sync_f2()
	if String(key).begins_with("tier:"):  # Run 22 B: a tier that went UP is a tier-up moment (a purchase, in the Grimoire)
		var w: String = String(key).get_slice(":", 1)
		var t: int = tier_of(StringName(w))
		if t > int(_tier_seen.get(w, 1)):
			TierUpMoment.note(StringName(w), t)
		_tier_seen[w] = t


## A saved loadout (live play) goes onto every hero that spawns, once its own _ready has built the combat and its accessory set.
func _on_node_added(n: Node) -> void:
	if autoapply and n is Hero:
		n.ready.connect(apply_to.bind(n), CONNECT_ONE_SHOT)
	if n is Hero:
		_hero_spawned.call_deferred()
		# R61B begin
		n.ready.connect(r61b_keep_hand.bind(n), CONNECT_ONE_SHOT)  # after apply_to (connected first): BEGIN's class weapon in every new room
		# R61B end


# R61B begin
static var r61b_repairs: int = 0  ## tests and the N11 probe: new heroes whose hand this put right
static var r61b_off: bool = false  ## the N11 probe's red run (`--fix=0`): the repair skipped, as on v3-r60-final


## Run 61 B (N11, GG 1 Dec: "sometimes game will keep with you base attack no mana attacks when you switch rooms"): a plain defect fix, no row.
## Every room builds a NEW hero whose hand is HeroCombat's default (the sword); only apply_to put the loadout's weapon back, and only when
## `autoapply` was set at BOOT (a loadout file existed): a fresh profile's first session lost magic or the bow at the first scene change after
## the pick, and a saved one lost it once the Tab book's paging wrote an unowned page here (select_weapon refuses it). Inside BEGIN's chain,
## once a class is picked, the new hero holds the loadout's weapon when he owns it, else the class's weapon (and the loadout is set to it).
func r61b_keep_hand(h: Node) -> void:
	if r61b_off or not Chain.active or Story.picked == &"" or not (h is Hero) or not is_instance_valid(h):
		return
	var c: HeroCombat = (h as Hero).combat
	if c == null:
		return
	if c.weapon == weapon and Progression.unlocked(c.weapon):
		return
	for w: StringName in [weapon, Story.weapon_of(Story.picked)]:
		if not (w in HeroCombat.ALL_TYPES):
			continue
		if c.weapon == w and Progression.unlocked(w):
			break
		if c.select_weapon(w):
			r61b_repairs += 1
			break
	if c.weapon != weapon and Progression.unlocked(c.weapon) and c.weapon in HeroCombat.ALL_TYPES:
		weapon = c.weapon  # the loadout names the weapon in his hand again (the Tab book opens on it)
		save()
# R61B end


# ------------------------------------------------------------------ F2: tabs LOADOUT and TEST (sections PLAYER and CHEATS, the table is main's)
const TAB: String = "LOADOUT"
const TEST_TAB: String = "TEST"
const F2_WEAPON: StringName = &"loadout_weapon"
const F2_RMB: StringName = &"loadout_rmb"
const F2_DASH: StringName = &"loadout_dash"
const F2_ACC: Array[StringName] = [&"loadout_acc1", &"loadout_acc2"]
const F2_TEST: StringName = &"loadout_test_mode"
const F2_TEST_TIER: StringName = &"loadout_test_tier"
const F2_DUMMY: StringName = &"loadout_test_dummy"
const F2_ICHOR: StringName = &"loadout_ichor"
const WEAPONS: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta", &"umbra"]


func _ids_of(kind: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for row: Variant in options(kind):
		out.append(StringName(str((row as Dictionary).get("id", ""))))
	return out


func _name_of(kind: String, id: StringName) -> String:
	for row: Variant in options(kind):
		if StringName(str((row as Dictionary).get("id", ""))) == id:
			return str((row as Dictionary).get("name", String(id))).to_upper()
	return "NONE" if id == &"" else String(id).to_upper()


## The F2 rows. Numbers pick by position (0 = the first / none); the INFO rows below them say what is equipped. The rows never persist
## (this autoload saves user://loadout.cfg itself): a row's value is always the loadout's.
func register_f2() -> void:
	for id: StringName in [F2_WEAPON, F2_RMB, F2_DASH, F2_ACC[0], F2_ACC[1], F2_TEST, F2_TEST_TIER, F2_DUMMY, F2_ICHOR]:
		F2Tunables.mark_transient(id)
	var n_weapons: int = shown_weapons().size()  # Run 07 B0: sword + magic only (the bow and the daggers come back with HeroCombat.showcase_only = false)
	F2Tunables.add_number(TAB, F2_WEAPON, "WEAPON", "0 Ferrum sword, 1 Arcanum magic" + (", 2 Sagitta bow, 3 Umbra daggers" if n_weapons > 2 else ""), 0.0, float(n_weapons - 1), 1.0,
		float(WEAPONS.find(weapon)), Callable(self, &"_f2_weapon"))
	F2Tunables.add_number(TAB, F2_RMB, "RIGHT CLICK ALTERNATE", "0 = the weapon's own special, then its alternates (see the line below)", 0.0, 3.0, 1.0,
		float(_rmb_index()), Callable(self, &"_f2_rmb"))
	F2Tunables.add_number(TAB, F2_DASH, "DASH MODE", "0 Dash, 1 Blink (teleport), 2 Hook (yank to a ring or enemy), 3 Ram (breaks cracked walls). Hook and Ram need their relic (or TEST MODE)", 0.0, 3.0, 1.0,
		float(maxi(0, _ids_of("dash_modes").find(_dash))), Callable(self, &"_f2_dash"))
	for slot: int in SLOTS:
		var acc_names: PackedStringArray = ["0 none"]
		var acc_ids: Array[StringName] = _ids_of("accessories")
		for i: int in acc_ids.size():
			acc_names.append("%d %s" % [i + 1, _name_of("accessories", acc_ids[i]).capitalize()])
		F2Tunables.add_number(TAB, F2_ACC[slot], "ACCESSORY %d" % (slot + 1), ", ".join(acc_names), 0.0, float(acc_ids.size()), 1.0,
			float(_acc_index(slot)), Callable(self, &"_f2_acc%d" % (slot + 1)))
	F2Tunables.add_toggle(TEST_TAB, F2_TEST, "TEST MODE", "unlocks every alternate, dash mode and node so any attack can be tried (the relics stay as they are)", test_mode,
		Callable(self, &"_f2_test"))
	F2Tunables.add_number(TEST_TAB, F2_TEST_TIER, "TEST TIER", "the tier (1-8) of the weapon in hand; the skill screen has the same slider in test mode", 1.0, 8.0, 1.0,
		float(TreePages.tier(weapon)), Callable(self, &"_f2_test_tier"))
	F2Tunables.add_toggle(TEST_TAB, F2_DUMMY, "SPAWN DUMMY", "switch ON to put a training dummy in front of the hero (it switches itself off again; F5 does the same in test mode)", false,
		Callable(self, &"_f2_dummy"))
	F2Tunables.add_number(TEST_TAB, F2_ICHOR, "ICHOR", "the purse the skill screen spends (test mode makes everything free anyway)", 0.0, 999.0, 1.0, float(ichor),
		Callable(self, &"_f2_ichor"))
	F2Tunables.add_toggle("SKILLS", F2_LEVELS, "R22 LEVELS", "ON (Run 22, GG F4: a level-up moment): the Ichor you EARN fills a level bar; each level gives one small stat (health, mana, damage %: data/levels.json). OFF: Run 21 (no bar, no level stats, no moment)", true)
	F2Tunables.add_toggle("SKILLS", F2_MOMENT, "R22 LEVEL-UP MOMENT", "ON: a level-up plays a short drawn moment (an opal burst behind him, a one-line card, a chime; play never stops for more than 30 ticks). OFF: the level still counts, silently", true)
	F2Tunables.add_toggle("SKILLS", TierUpMoment.ROW, "R22 TIER-UP MOMENT", "ON (Run 22, GG G8 / B1): buying a weapon tier plays a moment when the book closes: a burst in the tier's own colours, a one-line card, no gold beam. OFF: Run 21 (the gold unlock beam)", true)
	F2Tunables.add_toggle("SKILLS", TierPreview.ROW, "R22 TIER PREVIEW", "ON: the Grimoire shows the next tier's damage and reach (now > at the tier) and its colour chips before you buy. OFF: the tier's own words only", true)
	F2Tunables.add_toggle("SKILLS", IchorTarget.ROW, "R22 ICHOR TO THE COUNTER", "ON (Run 22, GG F4): an Ichor shard flies to the counter at the top left (where the HUD shows it) and the number counts up with a soft tick, instead of flying to his chest. OFF: Run 21", true)
	F2Tunables.add_toggle("SKILLS", F2_RING2, "R22 LEVEL RING 2", "OFF (default: it changes how he feels, GG decides): a second reward on some levels, crit chance (the chance a hit is a crit, x1.5) and run speed (data/levels.json ring2). ON: they count", false)
	F2Tunables.mark_transient(F2_LEVEL)
	F2Tunables.add_number(TEST_TAB, F2_LEVEL, "R22 LEVEL", "the hero's level 1-10 (a jump: no moment, the stats follow; data/levels.json)", 1.0, float(Levels.max_level()), 1.0, float(level()),
		Callable(self, &"_f2_level"))
	F2Tunables.add_info(TEST_TAB, &"loadout_test_keys", "TEST HOTKEYS", "F7 RIGHT CLICK  F8 DASH  F10 / SHIFT F10 ACCESSORY  F5 DUMMY", "work while TEST MODE is on")
	CheatsPage.register_f2()  # Run 07 B0: GOD MODE, INFINITE MANA, NO COOLDOWNS, FINISHERS (the Esc > CHEATS page reads and writes these rows)
	GroundFog.register_f2()
	WindowShafts.register_f2()  # Run 30 A: WORLD > R30 WINDOW LIGHT
	R31Places.register_f2()  # Run 31 A: WORLD > R31 FIRST ACT PLACES
	R30BridgeSwap.register_f2()  # Run 30 A: WORLD > R30 BRIDGE  # Run 30 A: WORLD > R30 GROUND FOG (setup, never lazily)
	Sapheart.register_f2()  # Run 29 F: WORLD > R29 SAPHEART SPEC and the FOREST BOSS rows at setup (the route reads them before the arena loads)
	# Run 45 W: the one tree has no F2 row any more (R38TreeFace is the only face); R38 NODES stays a row, registered here in every entry path
	PowerTeach.register_f2()  # Run 45 W: F2 WORLD > R45 POWER TEACH (an unlock never pauses him, the hook shrine takes by walking, the ring marks): registered in every entry path
	LockTrunk.register_f2()  # Run 45 W: F2 WORLD > R45 ARENA LOCKS (the gates are grown trunks in dirt)
	JuiceHooks.install()  # Run 45 W: a heavy enemy's death and a perfect parry shake the camera (windowed games only; data/config.json r45w juice_hooks)
	R38Nodes.register_f2()
	R38Wings.register_f2()  # Run 38 U: AIR > R38 WINGS
	R48NoWings.register_f2()  # Run 48 W (GG 24 Nov: "remove wings in this game"): AIR > R48 NO WINGS at setup
	R42Enemies.register_f2()  # Run 43 E: BOSSES > R42 NEW ENEMIES, R42 WARDEN'S EYE and R43 DRAWN SOLDIERS at setup (they registered lazily at the first spawn)
	# R57 begin
	R57Scope.register_f2()  # Run 57 lead: BOSSES > R57 WASTELAND BOSS and WORLD > R57 MOONSHOT at setup, OFF
	# R57 end
	# R58 begin
	R58Scope.register_f2()  # Run 58 lead: WORLD > R58 TUTORIAL, BOSSES > R58 BOSS STANDARD and FEEL > R58 FLOW at setup, OFF
	# R58 end
	# R59 begin
	R59Scope.register_f2()  # Run 59 lead: WORLD > R59 TUTORIAL PASS, FEEL > R59 FADES, STORY > R59 TALK KEY / R59 TITLE / R59 PATH, SNOW BOSS (BOSSES) > R59 FINAL BOSS at setup, OFF
	# R59 end
	# R60 begin
	R60Scope.register_f2()  # Run 60 lead: STORY > R60 OPENING / R60 FRAME / R60 CHECKPOINTS, SKILLS > R60 UPGRADES, SOUND > R60 SFX, MUSIC > R60 MUSIC at setup, OFF
	# R60 end
	# R61 begin
	R61Scope.register_f2()  # Run 61 lead: STORY > R61 YARD / R61 MENU, FEEL > R61 DEATH / R61 FEEL, SNOW BOSS (BOSSES) > R61 NO CHOICE, WORLD > R61 ROUTE / R61 SNOW, SOUND > R61 SFX at setup, OFF
	# R61 end
	# R62 begin
	R62Scope.register_f2()  # Run 62 lead: STORY > R62 NO DIALOGUE / R62 MAP / R62 CONCISE, WORLD > R62 TITLES, SNOW BOSS (BOSSES) > R62 BOSS ENDS at setup, OFF
	# R62 end
	# R63 begin
	R63Scope.register_f2()  # Run 63 lead: FEEL > R63 COMBAT, SKILLS > R63 THREE WEAPONS, WORLD > R63 YARD / SNOW / WASTELAND / BEACONS / LIGHT, SNOW BOSS (BOSSES) > R63 FOREST + SNOW BOSS / WAR + HALL BOSS, STORY > R63 LAST FIGHT / GRADES / PROFILE at setup, OFF
	# R63 end
	# R64 begin
	R64Scope.register_f2()  # Run 64 R: FEEL > R64 POLISH, SNOW BOSS (BOSSES) > R64 CONTACT at setup, OFF
	# R64 end
	# R63K begin
	R63Combat.register_f2()  # Run 63 K: FEEL > R63 ATTACK PACE, R63 ENEMY HP (X), R63 HURT SLOW (X) / (S) at setup (numbers; they act only with R63 COMBAT ON)
	# R63K end
	# R58Y begin
	R58Ridge.register_f2()  # Run 58 Y: WORLD > R58 RIDGE at setup, OFF (the Snow Ridge's new bands: docs/goal58/RIDGE_PLAN.md)
	# R58Y end
	RimefangR46.register_r46()  # Run 46 F: SNOW BOSS > R46 NEW FIGHT at setup (R's chain hook reads it before the arena loads)
	F2Tunables.register_r48()  # Run 48 F: DESIRE > R48 LYING BREATH, R48 FLINCH and CAMERA > R48 SETTLE at setup (shown from the title screen)
	sync_f2()


func _f2_weapon(v: Variant) -> void:
	var shown: Array[StringName] = shown_weapons()
	set_value("weapon", shown[clampi(roundi(float(v)), 0, shown.size() - 1)])


func _f2_rmb(v: Variant) -> void:
	_set_rmb_index(roundi(float(v)))


func _f2_dash(v: Variant) -> void:
	set_value("dash_mode", _ids_of("dash_modes")[clampi(roundi(float(v)), 0, 3)])


func _f2_acc1(v: Variant) -> void:
	_set_acc_index(0, roundi(float(v)))


func _f2_acc2(v: Variant) -> void:
	_set_acc_index(1, roundi(float(v)))


func _f2_test(v: Variant) -> void:
	set_value("test_mode", bool(v))


func _f2_test_tier(v: Variant) -> void:
	var t: int = clampi(roundi(float(v)), 1, 8)
	if TreePages.tier(weapon) != t:
		TreePages.set_tier(weapon, t)


func _f2_dummy(v: Variant) -> void:
	if bool(v) and is_inside_tree():
		spawn_dummy()
		call_deferred(&"_dummy_row_off")  # a button: it springs back


func _dummy_row_off() -> void:
	F2Tunables.set_value(F2_DUMMY, false)


func _f2_level(v: Variant) -> void:
	var lv: int = clampi(roundi(float(v)), 1, Levels.max_level())
	if lv != level():
		set_level(lv)


func _f2_ichor(v: Variant) -> void:
	var n: int = clampi(roundi(float(v)), 0, 999)  # Run 11 D: was 99, which cut a bigger purse (the 200 Ichor SHOWCASE start, enemy drops) back to 99 on every sync
	if n != ichor:
		set_value("ichor", n)


func _rmb_index() -> int:
	var ids: Array[StringName] = _ids_of("rmb_alts:" + String(weapon))
	return maxi(0, ids.find(rmb_of(weapon)))


func _set_rmb_index(i: int) -> void:
	var ids: Array[StringName] = _ids_of("rmb_alts:" + String(weapon))
	if not ids.is_empty():
		set_value("rmb_alt:" + String(weapon), ids[clampi(i, 0, ids.size() - 1)])


func _acc_index(slot: int) -> int:
	return maxi(0, _ids_of("accessories").find(_acc[slot]) + 1) if _acc[slot] != &"" else 0


func _set_acc_index(slot: int, i: int) -> void:
	var ids: Array[StringName] = _ids_of("accessories")
	set_value("accessory:%d" % slot, &"" if i <= 0 or i > ids.size() else ids[i - 1])


## After any change: the F2 numbers follow the loadout and the INFO rows say what is equipped.
func sync_f2() -> void:
	if not F2Tunables.has(F2_WEAPON):
		return
	_f2_set(F2_WEAPON, float(WEAPONS.find(weapon)))
	_f2_set(F2_RMB, float(_rmb_index()))
	_f2_set(F2_DASH, float(maxi(0, _ids_of("dash_modes").find(_dash))))
	for slot: int in SLOTS:
		_f2_set(F2_ACC[slot], float(_acc_index(slot)))
	_f2_set(F2_TEST, test_mode)
	_f2_set(F2_TEST_TIER, float(TreePages.tier(weapon)))
	_f2_set(F2_ICHOR, float(ichor))
	_f2_set(F2_LEVEL, float(level()))
	var alts: PackedStringArray = []
	for id: StringName in _ids_of("rmb_alts:" + String(weapon)):
		alts.append(_name_of("rmb_alts:" + String(weapon), id))
	F2Tunables.add_info(TAB, &"loadout_info_rmb", "ALTERNATES OF THIS WEAPON", " / ".join(alts), "in the order of the number above: the first is the weapon's own special")
	F2Tunables.add_info(TAB, &"loadout_info_now", "EQUIPPED", "%s | %s | %s | %s + %s" % [String(weapon).to_upper(), _name_of("rmb_alts:" + String(weapon), rmb_of(weapon)),
		_name_of("dash_modes", dash_mode()), _name_of("accessories", _acc[0]), _name_of("accessories", _acc[1])], "weapon | right click | dash | the two accessories")


func _f2_set(id: StringName, v: Variant) -> void:
	if F2Tunables.value(id) != v:
		F2Tunables.set_value(id, v)
