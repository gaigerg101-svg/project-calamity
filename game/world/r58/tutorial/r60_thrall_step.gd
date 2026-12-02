class_name R60ThrallStep
extends R58Trainers.Piece
## Run 60 O (STORY > R60 OPENING, docs/goal60/OPENING_PAPER.md section 3; the critic's B3-B5, the lead's rulings 1-2 of 00:53 / 01:22): the yard's
## FIRST LIVING FOE, a Root Thrall (`forest_root_thrall`, the Forest's own kind: he meets it again there) standing in its training ring in the
## ATTACK room. It stands still in the ring from the room's first frame (a training opponent, not a monster loose in the school) and wakes only
## when its step is lit (lamp 2 done). Its tell is its own (a 36-tick coil, then a 100 px red lunge that cannot be parried): jump the low blade,
## then hit it in its 54-tick stand. It never takes him under 1 HP, drops no Ichor, pays no xp, never leaves its room, and a lesson restart
## rebuilds it whole (never two). A lunge that hits him shows the JUMP caps by his feet (the late press told why: UI only, no words).
## The judge "felled" (R58Lessons) counts its death; the probe reads the metas dodges / lunge_hits.

const SCENE: String = "res://game/enemies/forest/root_thrall.tscn"
const POSTS: String = "res://assets/world/tutorial58/r60o_ring_posts.png"  ## lane D's two posts and their sagging rope (38 x 13, PixelLab in context), behind it
const HP: int = 4  ## two empty-handed blows (2 + 2): a training foe (the lead: "1-2 hits to die")
const RING_W: float = 64.0
const OPAL: Color = Color("e8f4ff")  ## the ring's chalk (opal-white, never gold)
const OPAL_DIM: Color = Color("9fb8d8")
const STAKE: Color = Color("4a3a30")
const LEASH_IN: float = 24.0  ## its x stays inside its room: x0 + 24 .. x0 + 600 (the critic's H2)
const LEASH_OUT: float = 600.0

var hero: Hero = null
var room_x0: float = 0.0
# R61O begin
var leash_lo: float = LEASH_IN  ## room-local x bounds of its leash (NEXT 1: the ring across the pit sets them)
var leash_hi: float = LEASH_OUT
var _r61_warned: bool = false
var _r61_warn_t: int = 0
const R61_WARN_F: int = 50  ## the danger mark's ticks as he enters / as it wakes
# R61O end
var enemy: IchorEnemy = null
var felled: bool = false
var dodges: int = 0
var lunge_hits: int = 0
var spawns: int = 0  ## tests: one per build (never two alive)
var _lunge: bool = false
var _lunge_near: bool = false
var _lunge_hurt: bool = false
var _lunge_air: bool = false


func _init(i: String = "thrall") -> void:
	super("thrall", i)


func _ready() -> void:
	super()
	remove_from_group(&"r58t_grey")  # its ring is its own drawing (lane Y's kit has no thrall piece: hiding greys must not hide the ring)
	add_to_group(&"r60_thrall_step")
	set_meta(&"dodges", 0)
	set_meta(&"lunge_hits", 0)
	Events.enemy_died.connect(_on_enemy_died)
	Events.hero_hurt.connect(_on_hero_hurt)
	_build.call_deferred()


func _build() -> void:
	if felled or not is_inside_tree():
		return
	if enemy != null and is_instance_valid(enemy):
		return
	# R63W begin: the readers of Run 63 (round 1, 3 of 3: "an unexplained red-marked figure by the gate"): with WORLD > R63 YARD ON it is not in
	# the room until its lamp is the lit one (one idea at a time); then it rises in its ring (its red mark as it wakes, Run 61's)
	if R63Yard.on() and not lit:
		return
	# R63W end
	var ps: PackedScene = load(SCENE) as PackedScene
	if ps == null:
		return
	var e: IchorEnemy = ps.instantiate() as IchorEnemy
	e.name = "R60Thrall"
	e.wake_px = 1.0  # asleep (it stands in its ring) until its step is lit
	get_parent().add_child(e)
	e.global_position = global_position
	e.health.max_hp = HP
	e.health.hp = HP
	e.ichor_drop = 0  # the critic's B5: no Ichor, no xp in the yard
	e.data["ichor_burst"] = false
	e.facing = -1
	enemy = e
	spawns += 1


func _on_enemy_died(e: Node2D, _pos: Vector2, _ichor: int) -> void:
	if e == enemy and e != null:
		felled = true
		done = true


func _on_hero_hurt(_pos: Vector2, _dmg: int) -> void:
	if _lunge:
		_lunge_hurt = true


func _physics_process(_d: float) -> void:
	if hero == null or not is_instance_valid(hero):
		hero = get_tree().get_first_node_in_group(&"hero") as Hero
	# R63W begin
	if R63Yard.on() and lit and not felled and (enemy == null or not is_instance_valid(enemy)):
		_build()
		_r61_warned = false  # its red mark as it wakes (Run 61's), at once
	# R63W end
	if enemy == null or not is_instance_valid(enemy) or enemy.dead:
		return
	# R61O begin: the readers of Run 61 (3 of 3: "enemy? friend? ghost?"): as he enters its room, and again as it wakes, it turns to him and
	# shows the kit's red danger mark (its tell's own mark: crimson-magenta) for R61_WARN_F ticks: a foe, before it ever moves
	if R61Scope.yard() and hero != null:
		var in_room: bool = hero.global_position.x >= room_x0 and hero.global_position.x < room_x0 + 640.0
		_r61_warn_t += 1
		var asleep: bool = enemy.wake_px > 0.0
		# while it stands asleep in its ring and he is in its room the mark stands at full strength (shown again each R61_WARN_F ticks:
		# the lead's look: ATTACK's still caught it faded), and once more as it wakes
		if in_room and (not _r61_warned or (lit and asleep) or (asleep and _r61_warn_t >= R61_WARN_F)):
			_r61_warned = true
			_r61_warn_t = 0
			enemy.facing = -1 if hero.global_position.x < enemy.global_position.x else 1
			if enemy.tell_mark != null:
				enemy.tell_mark.show_tell(&"red", Vector2(8.0, -30.0), 8)  # full size within 6 ticks (the same strength in every room)
	# R61O end
	if lit and enemy.wake_px > 0.0:
		enemy.wake_px = 0.0  # its step is lit: it wakes
	# R61O begin: the ring's own leash (NEXT 1: across a pit); Run 60's room-wide leash otherwise
	var x: float = clampf(enemy.global_position.x, room_x0 + leash_lo, room_x0 + leash_hi)
	# R61O end
	if x != enemy.global_position.x:
		enemy.global_position.x = x
		enemy.velocity.x = 0.0
	if hero != null and hero.hp < 2 and not hero.invulnerable:
		hero.hp = 2  # B5: its blow lands (flash, knock) but never takes him under 1 HP (the RedBag's rule)
	var lunging: bool = enemy.state == &"attack"
	if lunging and not _lunge:
		_lunge = true
		_lunge_hurt = false
		_lunge_air = false
		_lunge_near = hero != null and absf(hero.global_position.x - enemy.global_position.x) <= 160.0
	if _lunge and hero != null and not hero.is_on_floor():
		_lunge_air = true
	if _lunge and not lunging:
		_lunge = false
		if _lunge_near:
			if _lunge_hurt:
				lunge_hits += 1
				set_meta(&"lunge_hits", lunge_hits)
				FootCaps.show_for(hero, "jump")  # the lead's ruling 2: a hit by the lunge is told why (the JUMP caps by his feet)
			else:
				dodges += 1
				set_meta(&"dodges", dodges)
				set_meta(&"dodge_how", "jump" if _lunge_air else ("dash" if hero.state == &"dash" else "away"))


## A lesson restart: the room's hazards back to their first phase: a live Thrall is freed and a fresh one stands in the ring (never two).
func reset_phase() -> void:
	if felled:
		return
	if enemy != null and is_instance_valid(enemy):
		enemy.get_parent().remove_child(enemy)
		enemy.free()
	enemy = null
	_lunge = false
	_build()


func _exit_tree() -> void:
	if Events.enemy_died.is_connected(_on_enemy_died):
		Events.enemy_died.disconnect(_on_enemy_died)
	if Events.hero_hurt.is_connected(_on_hero_hurt):
		Events.hero_hurt.disconnect(_on_hero_hurt)


## The ring: an opal chalk oval on the floor, dithered (alpha 0 or 255), two stakes at its ends; lit = the chalk at full opal.
func _draw() -> void:
	var c: Color = OPAL if (lit or done) else OPAL_DIM
	var hw: float = RING_W * 0.5
	draw_rect(Rect2(-hw, -1.0, RING_W, 1.0), c)  # a solid chalk line (a dotted row reads as a debug mark: the walk's dotted-line check)
	draw_rect(Rect2(-hw + 4.0, -2.0, RING_W - 8.0, 1.0), STAKE)
	if ResourceLoader.exists(POSTS) and not R61Scope.yard():  # R61O: the readers of Run 61 read the drawn posts as a white block at its feet (row ON: the stakes)
		draw_texture(load(POSTS) as Texture2D, Vector2(-19.0, -13.0))  # lane D's drawn posts and rope (its bottom row on the floor line)
		return
	for sx: float in [-hw - 3.0, hw + 1.0]:
		draw_rect(Rect2(sx, -18.0, 2.0, 18.0), STAKE)
		draw_rect(Rect2(sx, -19.0, 2.0, 1.0), c)
