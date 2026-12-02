class_name GlacierTortoise
extends IchorEnemy
## Run 42 lane E, enemy 2 (docs/goal42/ITER_E.md; data/enemies/snow_tortoise.json; sheet assets/enemies/snow/tortoise, tools/r42e/e_tort_art.py). A tortoise of black glacier ice. Question: FLANK.
## Its shell takes no blow from the front (_modify_damage -1: a steel tink, the same spark every blocked blow gets, so he learns "go around", not "my sword is broken"); its rump (a blow from
## behind) and, while it hangs out after a snap, its head (x2) are open. It walks at him shell first and turns only after he has stood behind it turn_f (40) ticks. Within engage_px in front it
## pulls its head in (the tell, 36 ticks: slit eyes crimson, steam, the cracks crimson; a solid crimson line on the ground from tick 8 shows how far the head will reach), then the head snaps out
## 62 px (12 ticks) and hangs out (60 ticks, x2). F2 BOSSES > R42 NEW ENEMIES (OFF: it frees itself in its first _ready); the Snow's own row (R37 SNOW ENEMIES) gates it too.

var snaps: int = 0  ## tests
var tinks: int = 0  ## tests: blows the shell turned away
var turns: int = 0  ## tests
var _behind_f: int = 0
var _met: bool = false
var mark: Node2D = Node2D.new()


func _ready() -> void:
	if not R42Enemies.gate(self):
		mark.free()
		return
	super._ready()


func _setup() -> void:
	if not SnowEnemies.gate(self):
		return
	light_color = Color("e0821a")
	light_energy = 0.25
	light_radius_px = 26
	mark.name = "Reach"
	mark.draw.connect(_draw_mark)
	add_child(mark)


func _think() -> void:
	velocity.x = 0.0
	if hero == null:
		return
	var dx: float = hero.global_position.x - global_position.x
	if not _met:
		_met = true
		facing = 1 if dx >= 0.0 else -1
	var in_front: bool = signf(dx) == float(facing) or absf(dx) < 8.0
	if not in_front:
		_behind_f += 1  # a slow turn: it knows he is there, and takes turn_f ticks to bring its shell round
		if _behind_f >= int(data.get("turn_f", 40)):
			facing = -facing
			turns += 1
			_behind_f = 0
		if state != &"idle":
			set_state(&"idle")
		return
	_behind_f = 0
	var adx: float = absf(dx)
	if cooldown_f <= 0 and adx <= float(data.get("engage_px", 92)) and absf(hero.global_position.y - global_position.y) < float(data.get("dy_px", 50)) and is_on_floor() and SnowEnemies.ready():
		var a: Dictionary = attack_data(&"snap")
		SnowEnemies.claim(int(a.get("tell_f", 36)) + int(a.get("active_f", 12)) + 20)
		begin_attack(&"snap")
		return
	if adx > float(data.get("stop_px", 56)):
		velocity.x = float(facing) * speed()
		if SnowEnemies.hold_edge(self):
			velocity.x = 0.0
	if absf(velocity.x) > 1.0:
		if state != &"move":
			set_state(&"move")
	elif state == &"move":
		set_state(&"idle")


func _tick() -> void:
	super._tick()
	if dead:
		mark.visible = false
		return
	var t: int = int(attack_data(&"snap").get("tell_f", 36))
	mark.visible = (state == &"tell" and state_f >= 8) or state == &"attack"
	mark.queue_redraw()
	# Run 43 E (the lead: the tell must stay the brightest thing): the seams' glow goes from dim amber to the dodge red through the tell and the strike
	light_color = Color("ff3b2f") if mark.visible else Color("e0821a")
	if mark.visible and R54EnemyGold.cue_gold(self):
		light_color = Color("ffc934")  # Run 54 E: a gold beat's seams glow the parry gold, never the dodge red
	light_energy = 0.6 if mark.visible else 0.25


func _on_tell_start(_id: StringName) -> void:
	velocity.x = 0.0


func _on_attack_start(_id: StringName) -> void:
	snaps += 1


## From behind: the rump takes the blow whole. In front: the shell turns it away, except the head while it hangs out (x2).
func _modify_damage(info: HitInfo) -> int:
	if not from_front(info):
		return info.damage
	if state == &"recover":
		return roundi(float(info.damage) * float(data.get("open_mult", 2.0)))
	return -1


func _on_blocked(info: HitInfo) -> void:
	tinks += 1
	super._on_blocked(info)


func shell_open_front() -> bool:
	return state == &"recover"


func _draw_mark() -> void:
	if not mark.visible:
		return
	var r: Array = attack_data(&"snap").get("rect", [22, -32, 42, 22]) as Array
	var f: float = float(facing)
	var hot: bool = state == &"attack" or (state == &"tell" and state_f >= int(attack_data(&"snap").get("tell_f", 36)) - 8)
	var a: float = f * float(r[0])
	var b: float = f * (float(r[0]) + float(r[2]))
	R42Enemies.draw_reach(mark, a, b, hot, 7, R54EnemyGold.cue_gold(self))  # Run 54 E: gold on a gold beat
