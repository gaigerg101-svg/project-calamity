class_name AcidGlob
extends Node2D
## Run 11 lane B: the Gullet Miner's acid glob and the puddle it leaves. The glob flies a gravity arc (px per tick), sweeps its path
## each tick; touching the hero's hurtbox is a RED blow (dodge it: a parry does not stop acid); touching the floor or a wall it bursts
## into an AcidPuddle on the floor below. Drawn in code from the enemy (acid) ramp, whole pixels, alpha 0 / 255. Goes to /World/Effects.

const ACID: Array[Color] = [Color("1f4420"), Color("3f9a2a"), Color("86e03a"), Color("d4ff86")]
const LIFE_F: int = 240

var owner_enemy: IchorEnemy = null
var vel: Vector2 = Vector2.ZERO
var gravity: float = 0.16
var age: int = 0
var damage: int = 1
var light_color: Color = Color("86e03a")
## Run 31 F (W's ask): the glob's colour ramp (dark..bright); a subclass may give its own (the Wasteland's amber). Default = ACID (Run 30).
var ramp: Array[Color] = ACID:
	set(v):
		ramp = v
		light_color = v[2]
var light_energy: float = 0.3
var light_radius_px: int = 10
var _pos: Vector2 = Vector2.ZERO
## Run 39 lane E (rules P1, P2, P9): the thrown looks. "" = Run 11's glob exactly. root_glob (the Burrow Maw: a knot of root that bursts into thorns where it lands), ore_chunk (the Gullet Miner: a
## tumbling chunk of ore that bounces ONCE), bomb (the Grenadier: an iron bomb that lands, sits on a fuse and blows). Each shows where it lands in ONE solid ring from the throw (never dotted, never blinking).
var look: StringName = &""
var bounced: bool = false
var rest: bool = false
var fuse_f: int = -1
var fuse_total: int = 45
var blast_f: int = -1
var landing: Array[Vector2] = []
var hit_hero: bool = false
const DANGER: Color = Color("c02a5a")  # the enemy danger ramp (warned_shot RED_MID), never a school step (combat_colors_test)
const HOT: Color = Color("ff5a5a")
const INK: Color = Color("12081a")
const ROOT: Array[Color] = [Color("2a1a14"), Color("6b4230"), Color("3f6a3a"), Color("86b04a")]
const ORE: Array[Color] = [Color("2a2230"), Color("5a4a58"), Color("8a7a80"), Color("b88a3a")]
const BOMB: Array[Color] = [Color("3b221f"), Color("6b4230"), Color("8a4410"), Color("b04c12")]
const BLAST_R: int = 26


static func spawn(tree: SceneTree, from: IchorEnemy, at: Vector2, v: Vector2, g: float) -> AcidGlob:
	var a: AcidGlob = AcidGlob.new()
	a.name = "AcidGlob"
	a.owner_enemy = from
	a.vel = v
	a.gravity = g
	a.damage = int(from.data.get("glob_dmg", 1)) if from != null else 1
	a._pos = at
	a.position = at.round()
	IchorDrop.layer(tree).add_child(a)
	return a


## Run 39 E: give the glob a thrown look (call right after spawn, while it is in the tree): predicts where it will land (the ring) once, by flying a copy of its own arc.
func set_look(l: StringName) -> void:
	look = l
	if l == &"bomb":
		light_color = BOMB[3]
	elif l == &"ore_chunk":
		light_color = ORE[3]
	elif l == &"root_glob":
		light_color = ROOT[3]
	fuse_total = int(owner_enemy.data.get("bomb_fuse_f", 45)) if is_instance_valid(owner_enemy) else 45
	landing = _predict()
	queue_redraw()


## The landing points of its arc (the first floor it meets, and for the ore chunk the floor after its one bounce), by the same steps _physics_process takes.
func _predict() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var p: Vector2 = _pos
	var v: Vector2 = vel
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var bounces: int = 0
	for _i: int in 240:
		v.y += gravity
		var to: Vector2 = p + v
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(p, to, Actor.L_WORLD | (Actor.L_ONEWAY if v.y > 0.0 else 0))
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			if (hit["normal"] as Vector2).y < -0.5:
				out.append((hit["position"] as Vector2).round())
				if look == &"ore_chunk" and bounces == 0:
					bounces += 1
					v = Vector2(v.x * 0.8, -absf(v.y) * 0.5)
					p = (hit["position"] as Vector2) + Vector2(0.0, -1.0)
					continue
			break
		p = to
	return out


func _ready() -> void:
	add_to_group(&"light_sources")
	add_to_group(&"enemy_shots")


func _physics_process(_delta: float) -> void:
	if look == &"bomb" and (rest or blast_f >= 0):
		_bomb_tick()
		return
	age += 1
	if age > LIFE_F:
		queue_free()
		return
	vel.y += gravity
	var from: Vector2 = _pos
	var to: Vector2 = from + vel
	# the hero
	var sweep: Rect2 = Rect2(from - Vector2(4, 4), Vector2(8, 8)).merge(Rect2(to - Vector2(4, 4), Vector2(8, 8)))
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team != &"hero" or not hb.is_inside_tree():
			continue
		if sweep.intersects(hb.global_rect()):
			var info: HitInfo = HitInfo.new()
			info.attacker = owner_enemy if is_instance_valid(owner_enemy) else null
			info.damage = damage
			info.team = &"enemy"
			info.kind = &"red"
			info.parryable = false
			info.source_pos = from
			info.contact = to.round()
			info.knockback = Vector2(signf(vel.x) * 140.0, -100.0)
			# R55D begin: lane D (Run 55, RULES R5): the knock stops at an edge (R55AttackSets.edge_stop: SnowEnemies.edge_knock for a shot too)
			R55AttackSets.edge_stop(hb, info)
			# R55D end
			if hb.receive(info):
				if is_instance_valid(owner_enemy):
					owner_enemy.damage_dealt += damage
				hit_hero = true
				_splash(to, false)
				return
	# the world
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, to, Actor.L_WORLD | (Actor.L_ONEWAY if vel.y > 0.0 else 0))
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		if look != &"" and (hit["normal"] as Vector2).y < -0.5:
			if look == &"ore_chunk" and not bounced:
				bounced = true  # the chunk bounces ONCE: half the height, four fifths of the run, then it breaks where it lands
				_pos = (hit["position"] as Vector2) + Vector2(0.0, -1.0)
				vel = Vector2(vel.x * 0.8, -absf(vel.y) * 0.5)
				position = _pos.round()
				queue_redraw()
				return
			if look == &"bomb" and not rest:
				rest = true  # it lands and sits: the fuse counts down in the ring
				_pos = (hit["position"] as Vector2) + Vector2(0.0, -4.0)
				position = _pos.round()
				vel = Vector2.ZERO
				fuse_f = fuse_total
				landing = [(hit["position"] as Vector2).round()]
				queue_redraw()
				return
		_splash(hit["position"] as Vector2, true)
		return
	_pos = to
	position = _pos.round()
	queue_redraw()


## Bursts here; on the floor (or above it, within 64 px) a puddle forms.
func _splash(at: Vector2, on_world: bool, free_after: bool = true) -> void:
	if look == &"bomb" and free_after:
		_explode(at)  # a bomb that hits something blows there, the blast then puts the ground afire (the puddle)
		return
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(at + Vector2(0, -2), at + Vector2(0, 64), Actor.L_WORLD | Actor.L_ONEWAY)
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty() and (hit["normal"] as Vector2).y < -0.5:
		# R55D begin: lane D (Run 55, BUGS_D D5, lane A's walk): a glob whose thrower was killed in its flight hands on null, never a freed enemy (a SCRIPT ERROR)
		var pud: AcidPuddle = AcidPuddle.spawn(get_tree(), owner_enemy if is_instance_valid(owner_enemy) else null, (hit["position"] as Vector2).round())
		# R55D end
		pud.ramp = ramp
		pud.light_color = ramp[1]
		pud.look = look
		if look == &"" and EnemyFx.play(get_tree(), &"enemy_acid", (hit["position"] as Vector2).round()):  # pick 48: the splash that ends in the puddle line
			pud.hidden_f = AcidPuddle.FX_F  # the drawn puddle takes over when the effect has ended
		if look == &"" and EnemyFx.nature_on():
			EnemyFx.play(get_tree(), EnemyFx.spit_land_id(), (hit["position"] as Vector2).round())  # Run 22 C (D4) / Run 25 C2: where it lands (R25 ENEMY FX: its own splash crown)
	elif on_world:
		pass  # a wall: just the splash
	if is_instance_valid(owner_enemy):
		owner_enemy.play_sound(&"splat")
	if free_after:
		queue_free()


## The bomb blows: everyone within BLAST_R px across and 30 px up of the spot takes one red blow (not parryable), the ground burns (the puddle), the blast draws for 10 ticks.
func _explode(at: Vector2) -> void:
	blast_f = 0
	rest = false
	vel = Vector2.ZERO
	position = at.round()
	_pos = at
	if not hit_hero:
		for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
			var hb: Hurtbox = n as Hurtbox
			if hb == null or not hb.enabled or hb.team != &"hero" or not hb.is_inside_tree():
				continue
			var r: Rect2 = hb.global_rect()
			if absf(r.get_center().x - at.x) <= float(BLAST_R) and r.end.y >= at.y - 30.0 and r.position.y <= at.y + 6.0:
				var info: HitInfo = HitInfo.new()
				info.attacker = owner_enemy if is_instance_valid(owner_enemy) else null
				info.damage = damage
				info.team = &"enemy"
				info.kind = &"red"
				info.parryable = false
				info.source_pos = at
				info.contact = r.get_center().round()
				info.knockback = Vector2(signf(r.get_center().x - at.x + 0.01) * 160.0, -130.0)
				# R55D begin: lane D (Run 55, RULES R5): the knock stops at an edge (R55AttackSets.edge_stop: SnowEnemies.edge_knock for a shot too)
				R55AttackSets.edge_stop(hb, info)
				# R55D end
				if hb.receive(info) and is_instance_valid(owner_enemy):
					owner_enemy.damage_dealt += damage
	_splash(at, true, false)
	queue_redraw()


func _bomb_tick() -> void:
	if blast_f >= 0:
		blast_f += 1
		if blast_f >= 10:
			queue_free()
			return
		queue_redraw()
		return
	fuse_f -= 1
	if fuse_f <= 0:
		_explode(_pos)
		return
	queue_redraw()


## Run 39 XE (GG: the first blast read as a flat crimson rectangle): the blast is DRAWN. A star of seven rays from its heart (long and short in turn, 2 px at the root and 1 px at the tip, ink under every
## pixel), a jagged crack along the floor both ways with two branches, and the heart white for the first two ticks only (ticks 0-1). Danger crimson, solid whole pixels (alpha 0 / 255), no block, no
## dots in a row; 10 ticks: the rays grow in 5 and pull back in the last 3, and the burnt ground (the puddle) takes over.
const BLAST_RAYS: Array[Vector3] = [Vector3(0.0, 26.0, 0.0), Vector3(30.0, 17.0, 0.0), Vector3(60.0, 22.0, 0.0), Vector3(90.0, 26.0, 0.0), Vector3(120.0, 22.0, 0.0), Vector3(150.0, 17.0, 0.0), Vector3(180.0, 26.0, 0.0)]
const CRACK_JAG: Array[int] = [0, 0, 1, 1, 2, 2, 1, 1, 0, 1, 1, 2, 2, 1]
const BLAST_WHITE: Color = Color("fff4ea")


func _draw_blast() -> void:
	var b: int = blast_f
	var grow: float = clampf(float(b + 1) / 5.0, 0.0, 1.0)
	var pull: float = 1.0 if b < 7 else clampf(float(10 - b) / 3.0, 0.0, 1.0)
	var heart: Vector2 = Vector2(0.0, -9.0)
	# the crack in the floor: a jagged fissure both ways (ink under, danger above), two branches that fork down
	var cw: int = int(round(float(BLAST_R) * grow * pull))
	for i: int in range(-cw, cw + 1):
		var jy: int = CRACK_JAG[(absi(i) * 5 + 3) % CRACK_JAG.size()]
		draw_rect(Rect2(i, jy + 1, 1, 1), INK)
		draw_rect(Rect2(i, jy, 1, 1), HOT if absi(i) < 4 and b < 5 else DANGER)
	for bx: int in [-13, 10]:
		if absi(bx) < cw:
			for j: int in 6:
				var xj: int = bx + (j % 2) * (1 if bx > 0 else -1)
				draw_rect(Rect2(xj + 1, 2 + j, 1, 1), INK)
				draw_rect(Rect2(xj, 2 + j, 1, 1), DANGER)
	# the star: seven rays, solid, from the heart (never a ring, never dots)
	for r: Vector3 in BLAST_RAYS:
		var ang: float = deg_to_rad(r.x)
		var dir: Vector2 = Vector2(cos(ang), -sin(ang))
		var ln: int = int(round(r.y * grow * pull))
		var steep: bool = absf(dir.y) > absf(dir.x)
		for k: int in range(1, ln + 1):
			var p: Vector2 = (heart + dir * float(k)).round()
			draw_rect(Rect2(p + Vector2(1, 1), Vector2.ONE), INK)
			if k < 15:
				draw_rect(Rect2(p + (Vector2(1, 0) if steep else Vector2(0, 1)), Vector2.ONE), INK if b > 5 else DANGER)
			var c: Color = DANGER
			if k < 15:
				c = HOT
			if b < 2 and k < 10:
				c = BLAST_WHITE  # the white ticks: the first two ticks only
			if k == ln and b >= 2:
				c = HOT
			draw_rect(Rect2(p, Vector2.ONE), c)
	# the heart: a small cross (white at ticks 0-1, then hot, then danger), never a block
	var hc: Color = BLAST_WHITE if b < 2 else (HOT if b < 6 else DANGER)
	draw_rect(Rect2(heart + Vector2(-2, 0), Vector2(5, 1)), hc)
	draw_rect(Rect2(heart + Vector2(0, -2), Vector2(1, 5)), hc)
	draw_rect(Rect2(heart + Vector2(-1, -1), Vector2(3, 3)), hc if b < 4 else DANGER)


## The cells of a solid closed ellipse outline (rx, ry in px): every column and every row of the ellipse has its cells, so the line has no gap (tests read it: never dotted).
static func ring_cells(rx: int, ry: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if rx < 2 or ry < 1:
		return out
	for xi: int in range(-rx, rx + 1):
		var yy: int = roundi(float(ry) * sqrt(maxf(0.0, 1.0 - pow(float(xi) / float(rx), 2.0))))
		out.append(Vector2i(xi, yy))
		out.append(Vector2i(xi, -yy))
	for yi: int in range(-ry, ry + 1):
		var xx: int = roundi(float(rx) * sqrt(maxf(0.0, 1.0 - pow(float(yi) / float(ry), 2.0))))
		out.append(Vector2i(xx, yi))
		out.append(Vector2i(-xx, yi))
	return out


## A solid ellipse outline drawn from ring_cells (1 px, no gaps): ink under it, danger above. `c` is local.
func _ring(c: Vector2, rx: int, ry: int, col: Color) -> void:
	for cell: Vector2i in ring_cells(rx, ry):
		draw_rect(Rect2(c + Vector2(cell) + Vector2(0.0, 1.0), Vector2.ONE), INK)
	for cell2: Vector2i in ring_cells(rx, ry):
		draw_rect(Rect2(c + Vector2(cell2), Vector2.ONE), col)


func _draw_thrown() -> void:
	# the landing rings first (under the body): one solid ring on the floor where it will land (the ore chunk's second landing smaller), from the throw
	if blast_f < 0:
		for i: int in landing.size():
			var c: Vector2 = landing[i] - position
			if look == &"bomb":
				_ring(c, BLAST_R, 7, DANGER)
				if rest:
					var step: int = clampi(int(ceil(4.0 * float(fuse_f) / float(maxi(1, fuse_total)))), 1, 4)
					_ring(c, int(BLAST_R * step / 4), int(7 * step / 4), HOT)
			elif i == 0 or not bounced:
				_ring(c, 11 if i == 0 else 7, 4 if i == 0 else 3, DANGER)
	var t: int = age / 4
	if look == &"root_glob":
		# a knot of root: bark core, moss belly, four thorns that turn as it tumbles, the thorn tips danger-crimson
		draw_rect(Rect2(-4, -4, 9, 9), INK)
		draw_rect(Rect2(-3, -3, 7, 7), ROOT[1])
		draw_rect(Rect2(-2, -2, 5, 5), ROOT[2])
		draw_rect(Rect2(-1, -1, 2, 2), ROOT[3])
		var tips: Array[Vector2] = [Vector2(0, -7), Vector2(7, 0), Vector2(0, 7), Vector2(-7, 0)]
		for k: int in 4:
			var tp: Vector2 = tips[(k + t) % 4]
			var inner: Vector2 = (tp * 0.7).round()
			draw_rect(Rect2(inner, Vector2(1, 2) if absf(tp.x) < 1.0 else Vector2(2, 1)), ROOT[1])
			draw_rect(Rect2(tp.round() + Vector2(1.0 if tp.x > 0.0 else 0.0, 1.0 if tp.y > 0.0 else 0.0), Vector2(1, 2) if absf(tp.x) < 1.0 else Vector2(2, 1)), DANGER)
	elif look == &"ore_chunk":
		# an irregular chunk of ore (three silhouettes that tumble), slate faces, bronze veins, the face that leads the flight lit danger-crimson
		var shape: int = t % 3
		var w: int = 10 if shape != 1 else 9
		var h: int = 9 if shape != 2 else 10
		draw_rect(Rect2(-w / 2 - 1, -h / 2 - 1, w + 2, h + 2), INK)
		draw_rect(Rect2(-w / 2, -h / 2, w, h), ORE[1])
		draw_rect(Rect2(-w / 2 + 1, -h / 2, w - 2, 2), ORE[2])
		draw_rect(Rect2(-w / 2 + (shape + 1), 0, 2, 1), ORE[3])
		draw_rect(Rect2(w / 2 - 3, h / 2 - 3, 1, 2), ORE[3])
		var lead: int = 1 if vel.x >= 0.0 else -1
		draw_rect(Rect2(w / 2 * lead - (1 if lead > 0 else 0), -h / 2 + 1, 1, h - 2), DANGER)
		draw_rect(Rect2(-w / 2 + (0 if lead < 0 else 0), h / 2, w, 1), ORE[0])
	elif look == &"bomb":
		if blast_f >= 0:
			_draw_blast()
			return
		# an iron bomb (11 x 11 body, 18 px with its fuse: it reads at 1x): ink outline, dark body with a bronze rim light, a danger band, a fuse stub whose spark flickers white and amber every three ticks
		draw_rect(Rect2(-5, -4, 11, 9), INK)
		draw_rect(Rect2(-4, -5, 9, 11), INK)
		draw_rect(Rect2(-4, -4, 9, 9), BOMB[0])
		draw_rect(Rect2(-3, -3, 7, 7), BOMB[1])
		draw_rect(Rect2(-3, -3, 3, 3), BOMB[2])
		draw_rect(Rect2(-3, -3, 1, 1), BOMB[3])
		draw_rect(Rect2(2, -1, 1, 4), DANGER)
		draw_rect(Rect2(0, -8, 2, 3), BOMB[1])
		var sp_hot: bool = (age / 3 + maxi(0, fuse_total - fuse_f)) % 2 == 0
		draw_rect(Rect2(-1, -11, 4, 2), Color("ffd8c0") if sp_hot else BOMB[3])
		draw_rect(Rect2(0, -12, 2, 1), HOT)


func _draw() -> void:
	if look != &"":
		_draw_thrown()
		return
	# b2 critic: a 9 x 7 glob (twice the old one) with a bright core, and a dotted trail of where it has been (its arc reads)
	draw_rect(Rect2(-4, -2, 9, 5), ramp[0])
	draw_rect(Rect2(-3, -3, 7, 7), ramp[0])
	draw_rect(Rect2(-3, -2, 7, 5), ramp[1])
	draw_rect(Rect2(-2, -3, 5, 7), ramp[1])
	draw_rect(Rect2(-2, -2, 3, 3), ramp[2])
	draw_rect(Rect2(-1, -1, 1, 1), ramp[3])
	for i: int in range(1, 5):
		var back: Vector2 = (-vel * float(i) * 2.2).round()
		draw_rect(Rect2(back, Vector2(2, 2) if i < 3 else Vector2.ONE), ramp[2] if i < 3 else ramp[1])


class AcidPuddle extends Node2D:
	var owner_enemy: IchorEnemy = null
	var left_f: int = 240
	var width: int = 30
	var dmg: int = 1
	var every_f: int = 45
	var t: int = 0
	var _cd: int = 0
	var hits: int = 0
	const FX_F: int = 160  ## ticks the pick-48 splash plays (82 frames at 30 fps): the drawn puddle waits under it
	var hidden_f: int = 0
	static var _hero_cd_until: int = -1  ## puddles share one cooldown: standing in two at once hurts no faster than one
	var light_color: Color = Color("3f9a2a")
	var ramp: Array[Color] = AcidGlob.ACID  ## Run 31 F: its glob's ramp (set when the glob bursts)
	var look: StringName = &""  ## Run 39 E: root_glob = a patch of thorns that erupt in 10 ticks; ore_chunk = a heap of grit; bomb = scorched ground
	var light_energy: float = 0.2
	var light_radius_px: int = 14

	static func spawn(tree: SceneTree, from: IchorEnemy, at: Vector2) -> AcidPuddle:
		var p: AcidPuddle = AcidPuddle.new()
		p.name = "AcidPuddle"
		p.owner_enemy = from
		if from != null:
			p.left_f = int(from.data.get("puddle_f", 240))
			p.width = int(from.data.get("puddle_w", 30))
			p.dmg = int(from.data.get("puddle_dmg", 1))
			p.every_f = int(from.data.get("puddle_every_f", 45))
		p.position = at
		IchorDrop.layer(tree).add_child(p)
		return p

	func _ready() -> void:
		add_to_group(&"light_sources")
		add_to_group(&"acid_puddles")
		z_index = -1

	func rect() -> Rect2:
		return Rect2(global_position + Vector2(-width * 0.5, -6.0), Vector2(width, 6.0))

	func _physics_process(_delta: float) -> void:
		t += 1
		left_f -= 1
		if left_f <= 0:
			queue_free()
			return
		if _cd > 0:
			_cd -= 1
		elif Engine.get_physics_frames() >= AcidPuddle._hero_cd_until:
			for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
				var hb: Hurtbox = n as Hurtbox
				if hb == null or not hb.enabled or hb.team != &"hero":
					continue
				var hr: Rect2 = hb.global_rect()
				var feet: Rect2 = Rect2(hr.position.x, hr.end.y - 4.0, hr.size.x, 5.0)
				if feet.intersects(rect()):
					var info: HitInfo = HitInfo.new()
					info.attacker = owner_enemy if is_instance_valid(owner_enemy) else null
					info.damage = dmg
					info.team = &"enemy"
					info.kind = &"red"
					info.source_pos = global_position
					info.contact = feet.get_center().round()
					info.knockback = Vector2(0.0, -140.0)
					AcidPuddle._hero_cd_until = Engine.get_physics_frames() + every_f
					if hb.receive(info):
						hits += 1
						if is_instance_valid(owner_enemy):
							owner_enemy.damage_dealt += dmg
					_cd = every_f
		if t % 6 == 0:
			queue_redraw()

	func _draw() -> void:
		if look != &"":
			_draw_look()
			return
		if t < hidden_f:
			return
		if left_f < 30 and (t / 2) % 2 == 0:
			return  # it blinks out (no fade)
		var w: float = float(width)
		draw_rect(Rect2(-w * 0.5, -2, w, 2), ramp[1])
		draw_rect(Rect2(-w * 0.5 + 2.0, -3, w - 4.0, 1), ramp[2])
		draw_rect(Rect2(-w * 0.5 + 1.0, 0, w - 2.0, 1), ramp[0])
		# bubbles rising and popping
		for i: int in 3:
			var k: int = (t + i * 17) % 40
			if k < 24:
				var bx: float = -w * 0.5 + 4.0 + float((i * 11 + t / 40 * 7) % maxi(int(w) - 8, 1))
				draw_rect(Rect2(Vector2(bx, -4.0 - float(k / 8)), Vector2.ONE), ramp[3] if k < 16 else ramp[2])

	## Run 39 E: the landed shot's ground: thorns (they erupt, tall to short from the middle, the tips danger-crimson), a heap of ore grit, scorched amber ground. Solid pixels, no dots in a row, the
	## last 30 ticks it sinks a pixel at a time (no blinking).
	func _draw_look() -> void:
		var w: int = width
		var sink: int = clampi((30 - left_f) / 8, 0, 3) if left_f < 30 else 0
		if look == &"root_glob":
			var grow: int = mini(t, 10)
			var hs: Array[int] = [5, 9, 13, 16, 12, 17, 11, 14, 8, 6]
			var n: int = 7
			for i: int in n:
				var cx: int = int(round(-float(w) * 0.5 + 3.0 + float(i) * (float(w) - 6.0) / float(n - 1)))
				var hh: int = maxi(0, hs[(i * 3) % hs.size()] * grow / 10 - sink * 2)
				if hh <= 0:
					continue
				for y: int in hh:
					var wd: int = 3 if y < hh * 2 / 5 else (2 if y < hh * 4 / 5 else 1)
					draw_rect(Rect2(cx - wd / 2 - 1, -1 - y, wd + 2, 1), AcidGlob.INK)
					draw_rect(Rect2(cx - wd / 2, -1 - y, wd, 1), AcidGlob.ROOT[1] if y < hh / 2 else AcidGlob.ROOT[2])
				draw_rect(Rect2(cx, -hh - 1, 1, 1), AcidGlob.DANGER)
			draw_rect(Rect2(-w * 0.5, 0, w, 1), AcidGlob.ROOT[0])
		elif look == &"ore_chunk":
			var hw: int = w / 2
			draw_rect(Rect2(-hw, -3 + sink, w, 3 - sink), AcidGlob.ORE[0])
			draw_rect(Rect2(-hw + 2, -4 + sink, w - 4, 1), AcidGlob.ORE[1])
			draw_rect(Rect2(-hw + 5, -5 + sink, 5, 1), AcidGlob.ORE[2])
			draw_rect(Rect2(-3, -3 + sink, 2, 1), AcidGlob.ORE[3])
			draw_rect(Rect2(6, -2 + sink, 2, 1), AcidGlob.DANGER)
		else:
			draw_rect(Rect2(-w * 0.5, -2, w, 2), AcidGlob.BOMB[1])
			draw_rect(Rect2(-w * 0.5 + 2.0, -3, w - 4.0, 1), AcidGlob.BOMB[2])
			draw_rect(Rect2(-w * 0.5 + 4.0, -4, w - 8.0, 1), AcidGlob.BOMB[3])
			draw_rect(Rect2(-w * 0.5 + 1.0, 0, w - 2.0, 1), AcidGlob.BOMB[0])
