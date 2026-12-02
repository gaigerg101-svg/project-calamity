class_name FrozenPilgrim
extends IchorEnemy
## Run 37 lane E, ENEMIES.md E1 (data/enemies/snow_pilgrim.json). A climber frozen mid-prayer: he walks the guide line behind a chest-high slab of ice. Question: JUMP.
## The slab stops every blow that lands on it from the front (a tink, no damage); his hooded head shows above it: a blow from above (the hero's feet above the slab's top) lands, so does
## one from behind (he turns slowly: turn_delay_f). At shove_range_px the seams of the slab glow crimson and he leans back (tell 30), then drives the slab forward 40 px: dodge it by stepping
## back or jumping. The slab is driven out and he is OPEN for the whole recovery (44 ticks): bait the shove, then strike.

var _turn_wait: int = 0
var shoves: int = 0  ## tests


func _setup() -> void:
	if not SnowEnemies.gate(self):
		return


func _think() -> void:
	if hero == null:
		return
	var want: int = 1 if hero_dx() > 0.0 else -1
	if want != facing:
		_turn_wait += 1
		velocity.x = 0.0
		if _turn_wait >= int(data.get("turn_delay_f", 30)):
			facing = want
			_turn_wait = 0
		return
	_turn_wait = 0
	if cooldown_f <= 0 and hero_dist() <= float(data.get("shove_range_px", 44)) and absf(hero.global_position.y - global_position.y) < (float(data.get("shove_dy_px", 50)) if SnowEnemies.fair_on() else 50.0) and SnowEnemies.ready():
		var a: Dictionary = attack_data(&"shove")
		SnowEnemies.claim(int(a.get("tell_f", 30)) + int(a.get("active_f", 8)))
		begin_attack(&"shove")
		return
	if hero_dist() > 28.0:
		walk_to_x(hero.global_position.x, 28.0)
		if SnowEnemies.hold_edge(self):  # Run 40 E: his ground ends here (a lip, a pit): he waits at the edge
			if state == &"move":
				set_state(&"idle")
			return
		if state != &"move":
			set_state(&"move")
	else:
		velocity.x = 0.0
		if state == &"move":
			set_state(&"idle")


## The slab blocks a blow from the front unless the hero is above its top (an air attack lands on the hood) or the slab is out (the recovery after a shove).
func _modify_damage(info: HitInfo) -> int:
	if state == &"recover" and bool(data.get("open_after_shove", true)):
		return info.damage
	if hero == null:
		return info.damage
	var above: bool = hero.global_position.y < global_position.y - float(data.get("slab_top_px", 32))
	if from_front(info) and not above:
		return -1
	return info.damage


func _on_attack_start(_id: StringName) -> void:
	shoves += 1


func _attack_tick(_id: StringName, f: int) -> void:
	velocity.x = float(facing) * float(atk.get("lunge_px_s", data.get("shove_lunge_px_s", 300))) if f < 7 else 0.0  # Run 45 M: the redone shove is drawn 27 px out, so the body slides less (atk lunge_px_s)


func _on_attack_end(_id: StringName) -> void:
	velocity.x = 0.0


## The Snow's death puff: solid ice shards, no ring (lead 05:00).
func _death_burst(at: Vector2) -> void:
	SnowEnemies.death_puff(get_parent(), at)
