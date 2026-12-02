class_name VotiveRam
extends IchorEnemy
## Run 38 lane E, ENEMIES.md E6 (data/enemies/snow_ram.json). A ram the pass bound to a bronze stake as an offering and the cold kept alive. Question: REACH: the chain draws the line
## between safe and not. It paces within a few px of its stake and never leaves the chain (leash_px each way). When the hero stands within engage_px of the STAKE (the chain's reach
## plus its horns) it stamps with crimson eyes and horn-tips (the tell, 40 ticks, the head drops), then charges toward his side to the END of its chain, whether he is there or not (the
## charge is a path, not a chase); the chain snaps taut, it is yanked up short and hangs in it, OPEN for 70 ticks (x2 damage). Answer: stay beyond the chain and shoot or cast it;
## or bait the charge (dash through it, jump it) and cut it while it hangs. F2 FX > R38 SNOW RAM (default ON since Run 39: played in S2, S3 and S5 at person pace, 0.3-1.0 hits a room from it; OFF = the spawn stays an empty marker).

const ROW: StringName = &"r38e_snow_ram"
const IRON: Color = Color("8a7a80")
const BRONZE_HI: Color = Color("b88a3a")
const BRONZE_LO: Color = Color("7a5a2a")
const INK: Color = Color("12081a")

var stake_x: float = 0.0
var charges: int = 0  ## tests
var yanks: int = 0  ## tests
var chain_layer: Node2D = null
var _dir: int = 1
var _end_x: float = 0.0
var _pace_dir: float = 1.0
var _pace_t: int = 0


static func register_f2() -> void:
	F2Tunables.section_of_tab[Rimefang.TAB] = "BOSSES"
	F2Tunables.add_toggle(Rimefang.TAB, ROW, "R38 SNOW RAM", "ON (Run 38 E, GG 20 Nov: 'ADD ONE MORE ENEMY'): the Votive Ram (a ram bound to a bronze stake: it charges to the END of its chain, whether you are there or not, then hangs in the chain, open) stands where lane W's layout places it. OFF: the spawn stays an empty marker", true)


static func enabled() -> bool:
	return F2Tunables.get_b(ROW, true)


func _setup() -> void:
	register_f2()
	if not SnowEnemies.gate(self):
		return
	if not enabled():
		set_physics_process(false)
		visible = false
		queue_free.call_deferred()  # F2 R38 SNOW RAM OFF: the spawn stands empty
		return
	var key: String = String(get_meta(&"snow_key", ""))  # "<chunk>:<spawn id>" (SnowItems._spawn)
	for sid: Variant in (IchorEnemy.load_data(&"snow_ram").get("skip_ids", []) as Array):
		if key.ends_with(":" + String(sid)):
			set_physics_process(false)
			visible = false
			queue_free.call_deferred()  # an inert spawn (data/enemies/snow_ram.json skip_ids): the marker stays empty
			return
	stake_x = global_position.x
	chain_layer = Node2D.new()
	chain_layer.name = "Chain"
	chain_layer.show_behind_parent = true
	chain_layer.draw.connect(_draw_chain)
	add_child(chain_layer)


func leash() -> float:
	return float(data.get("leash_px", 110))


func _tick() -> void:
	super._tick()
	if is_inside_tree() and stake_x != 0.0:
		var lo: float = stake_x - leash()
		var hi: float = stake_x + leash()
		if global_position.x < lo or global_position.x > hi:
			global_position.x = clampf(global_position.x, lo, hi)  # the chain holds it, in a charge and after a blow alike
			_kb = 0.0
			velocity.x = 0.0
		if chain_layer != null:
			chain_layer.queue_redraw()


func _think() -> void:
	velocity.x = 0.0
	if hero == null:
		return
	var adx: float = absf(hero.global_position.x - stake_x)
	var near: bool = adx <= float(data.get("engage_px", 150)) + 90.0
	if near:
		face_hero()
	if cooldown_f <= 0 and adx <= float(data.get("engage_px", 150)) and absf(hero.global_position.y - global_position.y) < float(data.get("dy_px", 70)) and is_on_floor() and SnowEnemies.ready():
		var a: Dictionary = attack_data(&"charge")
		SnowEnemies.claim(int(a.get("tell_f", 40)) + 30)
		begin_attack(&"charge")
		return
	# it paces within a few px of the stake (back to it after a charge)
	var off: float = global_position.x - stake_x
	if absf(off) > 26.0:
		velocity.x = -signf(off) * speed()
		if not near:
			facing = 1 if velocity.x > 0.0 else -1
		if state != &"move":
			set_state(&"move")
		return
	_pace_t += 1
	if _pace_t % 90 == 0:
		_pace_dir = -_pace_dir
	var st: float = idle_step()
	velocity.x = st * _pace_dir
	if st != 0.0:
		if not near:
			facing = 1 if velocity.x > 0.0 else -1
		if state != &"move":
			set_state(&"move")
	elif state == &"move":
		set_state(&"idle")


func _on_tell_start(_id: StringName) -> void:
	velocity.x = 0.0
	if hero != null:
		_dir = 1 if hero.global_position.x >= stake_x else -1
		facing = _dir
	_end_x = stake_x + float(_dir) * leash()


func _tell_tick(_id: StringName, _f: int) -> void:
	velocity.x = 0.0
	if _dir != facing:
		facing = _dir


func _on_attack_start(_id: StringName) -> void:
	charges += 1
	velocity.x = float(_dir) * float(data.get("charge_px_s", 330))


## The charge runs to the chain's end and no farther: at the end the chain snaps taut, the hit is over and it is yanked up short (the recovery clip hangs it in the chain, open).
func _attack_tick(_id: StringName, f: int) -> void:
	velocity.x = float(_dir) * float(data.get("charge_px_s", 330))
	var at_end: bool = (_dir > 0 and global_position.x >= _end_x - 2.0) or (_dir < 0 and global_position.x <= _end_x + 2.0)
	if at_end or f + 1 >= int(atk.get("active_f", 56)):
		global_position.x = clampf(global_position.x, stake_x - leash(), stake_x + leash())
		velocity.x = 0.0
		_kb = -float(_dir) * 90.0  # a small snap back as the chain goes taut
		hitbox.deactivate()
		yanks += 1
		set_state(&"recover")
		_on_attack_end(atk_id)


## Hanging in the chain (the whole recovery) it is open: full damage times yank_dmg_mult.
func _modify_damage(info: HitInfo) -> int:
	if state == &"recover":
		return roundi(float(info.damage) * float(data.get("yank_dmg_mult", 2.0)))
	return info.damage


## True while it hangs in the chain (tests, the bot).
func open_now() -> bool:
	return state == &"recover"


func _draw_chain() -> void:
	if dead or stake_x == 0.0 or chain_layer == null:
		return
	var floor_pt: Vector2 = Vector2(stake_x - global_position.x, 0.0)
	# the bronze stake: a post with a ring at its top
	chain_layer.draw_rect(Rect2(floor_pt + Vector2(-2, -19), Vector2(5, 19)), INK)
	chain_layer.draw_rect(Rect2(floor_pt + Vector2(-1, -18), Vector2(3, 18)), BRONZE_LO)
	chain_layer.draw_rect(Rect2(floor_pt + Vector2(0, -18), Vector2(1, 18)), BRONZE_HI)
	chain_layer.draw_rect(Rect2(floor_pt + Vector2(-3, -21), Vector2(7, 3)), INK)
	chain_layer.draw_rect(Rect2(floor_pt + Vector2(-2, -20), Vector2(5, 1)), BRONZE_HI)
	var top: Vector2 = floor_pt + Vector2(0.0, -18.0)
	var ca: Array = data.get("chain_at", [15, -28]) as Array
	var collar: Vector2 = Vector2(float(facing) * float(ca[0]), float(ca[1]))
	var total: float = leash() + 18.0
	var d: float = top.distance_to(collar)
	var sag: float = clampf(sqrt(maxf(0.0, total * total - d * d)) * 0.5, 0.0, 26.0)
	if state == &"attack" or state == &"recover":
		sag = minf(sag, 4.0)  # taut in the charge, hanging in the yank
	var n: int = maxi(8, int(d))
	var prev: Vector2 = top.round()
	for i: int in range(1, n + 1):
		var t: float = float(i) / float(n)
		var p: Vector2 = top.lerp(collar, t) + Vector2(0.0, sin(t * PI) * sag)
		p = p.round()
		# a continuous line (never dots): iron with a bronze link catching the light every third pixel
		_line(prev, p)
		prev = p


func _line(a: Vector2, b: Vector2) -> void:
	var steps: int = int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
	for k: int in range(0, maxi(1, steps) + 1):
		var q: Vector2 = a.lerp(b, float(k) / float(maxi(1, steps))).round()
		var link: bool = int(q.x + q.y) % 3 == 0
		chain_layer.draw_rect(Rect2(q + Vector2(0, 1), Vector2.ONE), INK)
		chain_layer.draw_rect(Rect2(q + Vector2(0, -1), Vector2.ONE), INK)
		chain_layer.draw_rect(Rect2(q, Vector2.ONE), BRONZE_HI if link else IRON)


## The Snow's death puff: solid ice shards, no ring (lead 05:00).
func _death_burst(at: Vector2) -> void:
	SnowEnemies.death_puff(get_parent(), at)
