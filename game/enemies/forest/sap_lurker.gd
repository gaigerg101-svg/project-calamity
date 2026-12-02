class_name SapLurker
extends IchorEnemy
## Run 42 lane E, enemy 1 (docs/goal42/ITER_E.md; data forest_sap_lurker.json; sheet assets/enemies/forest/sap_lurker, tools/r42e/e_lurker_art.py). A pool of resin with a thorn-root tendril.
## Question: WHERE TO STAND. Rooted, never chases. When he stands within engage_px of the pool (and not more than dy_px above it) the tell starts: the pool goes amber -> crimson, the tendril rears
## (40 ticks), a solid crimson line on the floor marks the width of the eruption from tick 8 (rule P9); the pool erupts in thorns across its whole width and 72 px up (16 ticks); then the tendril hangs
## open, its bulb split (60 ticks): every blow does x2 (open_mult). Never parryable (crimson). F2 BOSSES > R42 NEW ENEMIES (OFF: it frees itself in its first _ready).

const AMBER: Color = Color("b05a10")
const HOT: Color = Color("ff5a5a")
const DANGER: Color = Color("e0314a")

var erupts: int = 0  ## tests
var mark: Node2D = Node2D.new()


func _ready() -> void:
	if not R42Enemies.gate(self):
		mark.free()
		return
	super._ready()


func _setup() -> void:
	speed_px_s = 0.0
	light_color = AMBER
	light_energy = 0.3
	light_radius_px = 36
	mark.name = "Reach"
	mark.draw.connect(_draw_mark)
	add_child(mark)
	if motes != null:
		motes.color = aura_color


func _think() -> void:
	velocity.x = 0.0
	if hero == null:
		return
	face_hero()
	var engage: float = float(data.get("engage_px", 70))
	var up: float = global_position.y - hero.global_position.y  # how high his feet are over the pool
	if cooldown_f <= 0 and hero_dist() <= engage and up < float(data.get("dy_px", 96)) and up > -40.0:
		begin_attack(&"geyser")
		return
	if state != &"idle":
		set_state(&"idle")


func _tick() -> void:
	super._tick()
	if dead:
		mark.visible = false
		return
	# the pool's light: dim amber at rest (below the danger colour), crimson and brighter through the tell (danger is the brightest thing)
	var warn: bool = state == &"tell" and state_f >= 8
	light_color = DANGER if (warn or state == &"attack") else AMBER
	light_energy = 0.7 if (warn or state == &"attack") else 0.3
	mark.visible = warn or state == &"attack"
	mark.queue_redraw()


func _on_attack_start(_id: StringName) -> void:
	erupts += 1
	if r45_on:  # Run 45 M (GG: ground effects are brown dirt smoke): the eruption throws dirt along the pool's width
		for dx: int in [-26, 0, 26]:
			R45mFx.play(get_tree(), &"dirt_smoke", global_position + Vector2(float(dx), 2.0), 1 if dx >= 0 else -1)


func _draw_mark() -> void:
	if not mark.visible:
		return
	var r: Array = attack_data(&"geyser").get("rect", [-30, -72, 60, 72]) as Array
	var hot: bool = state == &"attack" or (state == &"tell" and state_f >= int(attack_data(&"geyser").get("tell_f", 40)) - 8)
	R42Enemies.draw_reach(mark, float(r[0]), float(r[0]) + float(r[2]), hot)


## Hanging open (the whole recovery) every blow does x2.
func _modify_damage(info: HitInfo) -> int:
	if state == &"recover":
		return roundi(float(info.damage) * float(data.get("open_mult", 2.0)))
	return info.damage


func open_now() -> bool:
	return state == &"recover"
