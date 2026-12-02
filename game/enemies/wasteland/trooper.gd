class_name WlTrooper
extends ThrallLancer
## Run 31 W: the Wasteland's Trooper (docs/goal31/WASTELAND.md §4): a ration soldier, the Thrall Lancer's verb and numbers
## (data/enemies/wl_trooper.json) in a dust-khaki coat (assets/enemies/wl_trooper, a recolour). Coils 36 ticks, bayonet lunge; red, no parry.

## Run 41 lane E (item 4, F2 BOSSES > R41 SNOW EXAM also holds the Wasteland's new moves, OFF = Run 31 exactly): RISE STAB, the move only this ground makes. When a BLOWING column of heat (B's HotVent, group
## `hot_vent`) stands within 90 px of it and he is on a ledge 56-230 px over its feet, inside the column's width + 44 px, it walks into the column (first 14 ticks of the tell), levels the lance straight UP
## (40 ticks, crimson, no parry), hops and is carried up by the heat (the vent's own lift: 3000 px/s2 to 210 px/s) with the spear over its head: whoever stands on the column's top line is hit. It lets go at his
## height (or the column's top) and falls back: open for its recovery. Question: LOOK UP, step off the column's top line or strike it while it rises. A dormant or breathing-out vent: it never starts it.
const RISE_PX_S: float = 210.0
const LIFT_PX_S2: float = 3000.0
const BLOW: int = 2  ## HotVent.BLOW (duck-typed: the class lives with the Wasteland's rooms)

## Run 44 E (LADDERS slot 1; set only by a data/wasteland/spawns44.json "props" row, so place41 is Run 43): the FIRST lunge of a teach-room Trooper coils this many ticks (48),
## every later one the data's 36. A first-timer reads a tell in 22-34 ticks and needs ~12 more to leave the floor: 36 hit him 4 runs in 5 on place41's rise. 0 = off.
var first_tell_f: int = 0
var rises: int = 0  ## tests
var _col: Rect2 = Rect2()  ## the column in world px while a rise runs
var _vent: Node2D = null
var _lift_done: bool = false


func _think() -> void:
	if hero != null and cooldown_f <= 0 and is_on_floor() and SnowEnemies.fights_on():
		var v: Node2D = _rise_vent()
		if v != null:
			_vent = v
			_col = _col_of(v)
			_lift_done = false
			begin_attack(&"rise_stab")
			return
	super._think()


static func _col_of(v: Node2D) -> Rect2:
	var c: Rect2 = v.get(&"column") as Rect2
	return Rect2(v.global_position + c.position, c.size)


func _blowing(v: Node2D) -> bool:
	return v != null and is_instance_valid(v) and v.has_method(&"state") and int(v.call(&"state")) == BLOW


## The blowing column this move would use now, or null.
func _rise_vent() -> Node2D:
	for n: Node in get_tree().get_nodes_in_group(&"hot_vent"):
		var v: Node2D = n as Node2D
		if v == null or not _blowing(v):
			continue
		var cr: Rect2 = _col_of(v)
		var cx: float = cr.get_center().x
		if absf(global_position.x - cx) > 90.0 or absf(global_position.y - cr.end.y) > 30.0:
			continue
		var above: float = global_position.y - hero.global_position.y  # how far over its feet his feet are
		if above < 56.0 or above > minf(230.0, cr.size.y - 20.0):
			continue
		if absf(hero.global_position.x - cx) > cr.size.x * 0.5 + 44.0:
			continue
		return v
	return null


func min_tell() -> int:
	if first_tell_f > 0 and atk_id == &"lunge" and not tells_shown.has(&"lunge"):
		return maxi(first_tell_f, super.min_tell())
	return super.min_tell()


## The long first coil (first_tell_f > 36): the four sinking drawings over all but its last 20 ticks (7 each at 48), then the 3 / 4 tremble; nothing held over 12 ticks.
func _frame_index() -> int:
	if clip == &"coil" and state == &"tell" and first_tell_f > 0:
		var tf: int = maxi(int(atk.get("tell_f", 36)), min_tell())
		if tf > 36:
			if state_f < tf - 20:
				return mini(3, (state_f * 4) / maxi(1, tf - 20))
			return 3 if (state_f / 3) % 2 == 0 else 4
	return super._frame_index()


func _tell_tick(id: StringName, f: int) -> void:
	if id != &"rise_stab":
		super._tell_tick(id, f)
		return
	face_hero()
	var cx: float = _col.get_center().x
	velocity.x = clampf((cx - global_position.x) * 6.0, -60.0, 60.0) if f < 14 else 0.0


func _on_attack_start(id: StringName) -> void:
	if id != &"rise_stab":
		super._on_attack_start(id)
		return
	rises += 1
	velocity = Vector2(0.0, -300.0)  # the hop that takes it off the floor and into the heat


func _attack_tick(id: StringName, f: int) -> void:
	if id != &"rise_stab":
		super._attack_tick(id, f)
		return
	var cx: float = _col.get_center().x
	velocity.x = clampf((cx - global_position.x) * 6.0, -70.0, 70.0)
	if not _lift_done and (global_position.y <= hero.global_position.y - 6.0 or global_position.y <= _col.position.y + 6.0):
		_lift_done = true  # it has reached his height (or the column's top): it lets go
	if not _lift_done and _blowing(_vent) and _col.has_point(global_position + Vector2(0.0, -4.0)):
		velocity.y = maxf(velocity.y - LIFT_PX_S2 * DT, -RISE_PX_S)
	elif is_on_floor() and f > 8:
		velocity.x = 0.0
