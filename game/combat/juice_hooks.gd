class_name JuiceHooks
extends RefCounted
## Run 45 W (GG 22 Nov: "more camera shakes, more compositing"): the places the camera did not move and should have, through the ONE shake door (Juice.shake(&"light" | &"heavy" | &"boss_kill")):
##   * a HEAVY enemy dying shakes heavy (4 px / 10 ticks), a medium one light (2 / 6), a light one never (a mashed crowd of small things stays still);
##   * a perfect parry shakes light (the Impact system already freezes both sides; the screen answers once);
##   (a 20-tick gap between two hook shakes and Juice's own spam gate keep a crowd quiet).
## Windowed games only (a headless suite never sees a hook: its shake counts stay its own). `data/config.json` "r45w" "juice_hooks": false turns the hooks off; the numbers are the same file's shake_*.
## Installed once by the Loadout autoload's setup (every entry path).

const SEC: String = "r45w"
const GAP_F: int = 20

static var installed: bool = false
static var last_f: int = -1000
static var fired: Array[String] = []  ## tests / the report: "<what>:<weight>"


static func on() -> bool:
	return CombatConfig.get_b(SEC, "juice_hooks", true)


static func install() -> void:
	if installed or DisplayServer.get_name() == "headless":
		return
	installed = true
	Events.enemy_died.connect(_on_enemy_died)
	Events.parried.connect(_on_parried)


static func _gap_ok() -> bool:
	var now: int = Engine.get_physics_frames()
	if now - last_f < GAP_F:
		return false
	last_f = now
	return true


static func weight_of_death(weight: StringName) -> StringName:
	match weight:
		&"heavy":
			return &"heavy"
		&"medium":
			return &"light"
	return &""


static func _on_enemy_died(enemy: Node2D, _pos: Vector2, _ichor: int) -> void:
	if not on() or enemy == null:
		return
	var w: StringName = weight_of_death(StringName(String(enemy.get(&"weight")))) if enemy.get(&"weight") != null else &""
	if w == &"" or not _gap_ok():
		return
	fired.append("death:" + String(w))
	Juice.shake(w)


static func _on_parried(_victim: Node, _hit: HitInfo, perfect: bool) -> void:
	if not on() or not perfect or not _gap_ok():
		return
	fired.append("parry:light")
	Juice.shake(&"light")
