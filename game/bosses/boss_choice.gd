class_name BossChoice
extends RefCounted
## Run 29 lane F (GG decision 4): ONE kill/spare input for every boss, as data (data/bosses/choice.json). At a boss's plea (it lies beaten,
## no timer): any blow of his (ATTACK) ends it; HOLDING INTERACT within range for hold_f ticks spares it. No spare item, no seed.
## A boss calls BossChoice.spare_tick(hero, boss_pos, held_f, own_data) each plea tick and BossChoice.prompts(canvas, at) to draw the caps.

const PATH: String = "res://data/bosses/choice.json"

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH)) as Dictionary
	return _cfg


## Ticks of holding INTERACT that spare: the boss's own "spare_hold_f" if it sets one, else the shared rule.
static func hold_f(own: Dictionary = {}) -> int:
	return int(own.get("spare_hold_f", cfg().get("spare_hold_f", 60)))


static func range_px(own: Dictionary = {}) -> float:
	return float(own.get("spare_range_px", cfg().get("spare_range_px", 110)))


## The spare's hold counter after this tick: +1 while he holds INTERACT near the boss (and his input is live), else 0.
static func spare_tick(hero: Hero, boss_pos: Vector2, held: int, own: Dictionary = {}) -> int:
	if hero == null or not is_instance_valid(hero):
		return 0
	var near: bool = hero.global_position.distance_to(boss_pos) <= range_px(own)
	var action: StringName = StringName(String(cfg().get("spare_action", "interact")))
	return held + 1 if (near and hero.input.held(action) and hero.input.enabled) else 0


## True when the hold has reached the spare.
static func spared(held: int, own: Dictionary = {}) -> bool:
	return held >= hold_f(own)


## The two key caps (the kill's button and the spare's), stacked at `at` on `ci` (the boss's canvas). Keys come from the input map.
static func prompts(ci: CanvasItem, at: Vector2, own: Dictionary = {}) -> void:
	UiStyle.prompt(ci, at, _key(String(cfg().get("kill_action", "attack_a"))), String(own.get("prompt_kill", cfg().get("prompt_kill", "END IT"))))
	UiStyle.prompt(ci, at + Vector2(0.0, 18.0), _key(String(cfg().get("spare_action", "interact"))), String(own.get("prompt_spare", cfg().get("prompt_spare", "HOLD: SPARE IT"))))


## The first key of an input action as a short cap ("LMB", "Q").
static func _key(action: String) -> String:
	if not InputMap.has_action(action):
		return action.to_upper()
	for e: InputEvent in InputMap.action_get_events(action):  # the mouse first (Terraria aim: he attacks with the mouse)
		if e is InputEventMouseButton:
			return "LMB" if (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT else "RMB"
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey:
			var k: InputEventKey = e as InputEventKey
			var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			return OS.get_keycode_string(code).to_upper()
	return action.to_upper()
