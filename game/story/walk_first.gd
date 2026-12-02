class_name WalkFirst
extends RefCounted
## Run 31 lane S (GG decision 1, note 9: "slower ... the ability to walk ... start running if you're holding a direction long enough").
## In BEGIN's story and the Forest (the walk-first zone: home, town, yard, road, the Forest's rooms and the Sapheart) a held direction walks
## at wf_walk_px_s (120); after wf_hold_s (0.4 s) held it ramps to wf_run_px_s (210) over wf_ramp_s (0.2 s). A release longer than
## wf_keep_s (0.15 s) drops him back to walk; a turn (or a release) inside wf_keep_s keeps the run, so a fight never drops him to walk.
## The finale, THE HALL and TRIALS keep Run 30's feel exactly (out of scope). F1 sliders: tuning_data.gd "Run 31 walk first".
## F2 FEEL > R31 WALK FIRST (ON); OFF = Run 30 exactly (a key press runs at once).

const F2_ROW: StringName = &"r31s_walk_first"
const SCOPE_WHERE: Array[StringName] = [&"story", &"opening", &"forest"]

static var _story: bool = false  ## a BEGIN story run is under way (Chain.start with the story on; Chain.leave clears it)
static var force: int = -1  ## tests: 1 / 0 overrides scope() (-1 = ask the run)


static func register_f2() -> void:
	if F2Tunables.has(F2_ROW):
		return
	F2Tunables.add_toggle("FEEL", F2_ROW, "R31 WALK FIRST", "ON (Run 31, GG note 9 / decision 1): in BEGIN's story and the Forest a held direction walks (F1 wf_walk_px_s 120), and after 0.4 s held (wf_hold_s) ramps to a run of 210 px/s (wf_run_px_s) over 0.2 s (wf_ramp_s); a release over 0.15 s (wf_keep_s) walks again, a quick turn keeps the run; no sprint there. THE HALL, TRIALS and the finale keep Run 30's feel. OFF (default since GG 18 Nov: \"go back to the previous movement\"): Run 30 (a key press runs at once, 240 px/s)", false)


static func on() -> bool:
	return F2Tunables.get_b(F2_ROW, false)


## A fresh BEGIN story run (Chain.start).
static func begin() -> void:
	_story = true


static func leave() -> void:
	_story = false


## True where the hero walks first: the row ON, inside a BEGIN story run, and the chain in the story, its opening or the Forest.
static func scope() -> bool:
	if force >= 0:
		return force == 1
	if not _story or not on() or not Chain.active:
		return false
	return SCOPE_WHERE.has(Chain.where)


## 0 while walking, ramping to 1 (the run) after `held_s` of a held direction. Pure (tests).
static func factor(held_s: float, hold_s: float, ramp_s: float) -> float:
	if held_s < hold_s:
		return 0.0
	if ramp_s <= 0.0:
		return 1.0
	return clampf((held_s - hold_s) / ramp_s, 0.0, 1.0)
