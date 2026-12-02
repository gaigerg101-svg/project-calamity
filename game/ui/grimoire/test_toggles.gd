class_name GrimoireToggles
extends RefCounted
## Run 12 lane D (GG, 10 Nov: "Grimoire (Tab), bottom right, two toggles: allow all upgrades and limited Ichor, to test both ways").
## Two switches drawn bottom right of the Grimoire, left of the UNLOCK ALL button. They work like a pair:
##   ALLOW ALL UPGRADES ON   test mode: every node, item and tier is ready and free (the UNLOCK ALL button shows). LIMITED ICHOR reads OFF.
##   LIMITED ICHOR ON        real prices, and the purse is only the Ichor he picked up: the game as it ships. ALLOW ALL UPGRADES goes OFF.
##   both OFF                real prices and the real order (prerequisites, tiers one by one), but the purse never runs dry: it is
##                           kept at UNLIMITED_PURSE, so the paths can be tried without farming. Turning LIMITED back ON gives back the
##                           purse he had (plus what he picked up meanwhile).
## ALLOW ALL UPGRADES is the same state as Esc > CHEATS > TEST MODE (Loadout.test_mode, F2 row loadout_test_mode). LIMITED ICHOR lives
## for the session (it starts ON: the game as it is).

const UNLIMITED_PURSE: int = 999
const F2_TEST: StringName = &"loadout_test_mode"

static var _limited: bool = true
static var _kept_purse: int = -1  ## the real purse while it is topped up (-1 = not topped up)
static var _busy: bool = false


static func allow_all() -> bool:
	return Loadout.test_mode


## True when prices are real and the purse is only what he has (ALLOW ALL off and LIMITED on).
static func limited() -> bool:
	return _limited and not Loadout.test_mode


## The purse is kept full: real prices, unlimited Ichor (both switches off).
static func unlimited() -> bool:
	return not _limited and not Loadout.test_mode


static func set_allow_all(on: bool) -> void:
	Loadout.set_value("test_mode", on)
	F2Tunables.set_value(F2_TEST, on)  # the same state as Esc > CHEATS > TEST MODE
	refill()


static func set_limited(on: bool) -> void:
	if on:
		if Loadout.test_mode:
			set_allow_all(false)
		_limited = true
		if _kept_purse >= 0:
			var back: int = _kept_purse
			_kept_purse = -1
			_busy = true
			Loadout.set_value("ichor", back)
			_busy = false
			Inventory.ichor_changed.emit(Loadout.ichor)
		return
	if Loadout.test_mode:
		set_allow_all(false)
	_limited = false
	refill()


static func toggle(which: StringName) -> void:
	match which:
		&"allow_all":
			set_allow_all(not allow_all())
		&"limited":
			set_limited(not limited())


## Keeps the purse full while it is unlimited (called after every purse change: Inventory.add_ichor, Loadout.changed "ichor").
static func refill() -> void:
	if _busy or not unlimited():
		return
	if Loadout.ichor >= UNLIMITED_PURSE:
		return
	if _kept_purse < 0:
		_kept_purse = Loadout.ichor
	_busy = true
	Loadout.set_value("ichor", UNLIMITED_PURSE)
	_busy = false
	Inventory.ichor_changed.emit(Loadout.ichor)


## Ichor picked up while the purse is unlimited still counts: it is added to the purse he gets back.
static func note_pickup(n: int) -> void:
	if n > 0 and _kept_purse >= 0:
		_kept_purse += n


## Tests: back to the start state (LIMITED on, nothing kept).
static func reset_for_test() -> void:
	_limited = true
	_kept_purse = -1
	_busy = false


## The text of the Grimoire's purse, top right.
static func purse_text() -> String:
	if Loadout.test_mode:
		return "TEST MODE"
	if unlimited():
		return "UNLIMITED ICHOR"
	return "%d ICHOR" % Inventory.ichor()
