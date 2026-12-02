class_name DesireBurst
extends Node2D
## Run 16 lane A: what Desire's floor moves leave in the world (the Grasp's bursts, the Shed's quills), drawn in code as pixels until lane B's
## pale claws exist. The Build 2 critic failed the old one (a cream-white column of light 88 px tall that hid him, dashed bars for cracks, a
## dotted line): this one obeys the rules.
##   the tell   an irregular crack along the floor, 1 px, dark wine brightening to crimson as the burst nears. No bars, no caps, no dots.
##   the burst  a cluster of thin spikes NEVER taller than his waist, crimson-magenta with a 1 px white core (danger is the brightest
##              crimson, never cream), drawn BEHIND him. They rise in 3 ticks, stand, and sink in 5.
## Whole pixels only, no scaling or rotation. It hurts with a red blow (no parry) and sparks steel, not gold.

const CRIMSON: Color = Color(1.6, 0.28, 0.62, 1.0)  ## DesireFinale.DANGER
const CRIMSON_DARK: Color = Color(0.55, 0.1, 0.24, 1.0)
const WINE: Color = Color(0.35, 0.12, 0.18, 1.0)
const CORE: Color = Color(2.2, 2.0, 2.1, 1.0)
const CLAW: Texture2D = preload("res://assets/bosses/desire_r15/floor_claw.png")  ## lane B (r16b aa297f38): 7 drawings in 48 x 96 cells, the root on (24, 95); a pale hand 24 px tall with a crimson rim
const CLAW_STAND: Array[int] = [2, 3, 4, 3]
## Run 17 B (r17b 401b3309): the Grasp's TELL drawn: one claw's crack, 10 drawings in 48 x 96 cells on floor_claw's pivot (crack_1..5, then the
## palm eye opening eye_1..3, then the fingertips breaking the floor rise_1..2). Drawn by lane B for 44 ticks; played over this crack's own
## tell (40 ticks from the Grasp's lock on tick 10) by these end ticks. Loaded when it exists (main may not have it yet).
const CRACK_PATH: String = "res://assets/bosses/desire_r15/grasp_crack.png"
const CRACK_ENDS: Array[float] = [0.125, 0.25, 0.375, 0.5, 0.625, 0.7, 0.775, 0.875, 0.94, 1.0]  ## share of the tell at which each drawing ends
static var _crack: Texture2D = null
static var _crack_tried: bool = false


static func crack_tex() -> Texture2D:
	if not _crack_tried:
		_crack_tried = true
		if ResourceLoader.exists(CRACK_PATH):
			_crack = load(CRACK_PATH) as Texture2D
	return _crack

var tell_f: int = 30
var hold_f: int = 36
var half: float = 13.0
var height: float = 24.0
var damage: int = 1
var owner_node: Node = null
var age: int = 0
var erupted: bool = false
var hits: int = 0
var exempt: bool = false
var _marked: Array[Hurtbox] = []
var _shape: int = 0
var wave: bool = false  ## Run 20 B: one claw of Bone Eruption's running wave (read as a wave to jump, not a floor to leave)
var claw: bool = false  ## the Grasp: lane B's floor claw in place of the code-drawn spikes (the Shed's quills stay spikes)


static func spawn(tree: SceneTree, floor_pos: Vector2, from: Node, dmg: int, tell: int, hold: int, half_w: float, h: float) -> DesireBurst:
	var b: DesireBurst = DesireBurst.new()
	b.owner_node = from
	b.damage = dmg
	b.tell_f = tell
	b.hold_f = hold
	b.half = half_w
	b.height = minf(h, 28.0)  # never taller than his waist, whatever asks
	b._shape = absi(int(floor_pos.x)) % 7
	FxSpawner.fx_root(tree).add_child(b)
	b.global_position = floor_pos.round()
	return b


func _ready() -> void:
	add_to_group(DesireHazards.GROUP)
	add_to_group(LightRoom.EMISSIVE_GROUP)  # danger shows in the dark
	z_index = -2  # behind him, always


func beat_live() -> bool:
	return false


## The burst's rect now (global): `half` each side of its floor point, `height` up.
func rect() -> Rect2:
	return Rect2(global_position.x - half, global_position.y - height, half * 2.0, height)


func standing() -> bool:
	return erupted and age - tell_f <= hold_f


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(owner_node):
		queue_free()
		return
	age += 1
	queue_redraw()
	if age >= tell_f and not erupted:
		erupted = true
		Events.camera_shake.emit(1, 6)
	if standing():
		_hit()
	if erupted and age - tell_f > hold_f + 5:
		queue_free()


func despawn() -> void:
	queue_free()


func _hit() -> void:
	var r: Rect2 = rect()
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team != &"hero" or _marked.has(hb) or not hb.is_inside_tree():
			continue
		var hr: Rect2 = hb.global_rect()
		if not r.intersects(hr):
			continue
		_marked.append(hb)
		var info: HitInfo = HitInfo.new()
		info.attacker = owner_node
		info.damage = damage
		info.team = &"enemy"
		info.kind = &"red"
		info.parryable = false
		info.source_pos = global_position
		var o: Rect2 = r.intersection(hr)
		info.contact = (o.position + o.size * 0.5).round()
		info.knockback = Vector2(0.0, -160.0)
		info.hitstop_f = BossRunner.hitstop_frames()
		if hb.receive(info):
			hits += 1
			BossRunner.hit_shake()
			if hb.actor is Actor:
				(hb.actor as Actor).add_hitstop(info.hitstop_f)
			var spr: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), &"hit_impact_steel", info.contact, 1, 0.0)
			if spr != null:
				spr.z_index = -1


func _draw() -> void:
	var hw: int = int(half) + 3
	if not erupted and wave:
		# Run 20 B (the Build 1 critic: the wave's cracks, one 48 px crack drawing per claw 28 px apart, read as a row of dashes, a dotted
		# line): each claw of the wave draws its 28 px stretch of ONE continuous jagged crack, its shape taken from the world x so the
		# stretches join, wine brightening to crimson as its own claw nears (the wave's progress runs along the line)
		var k2: float = clampf(float(age) / float(maxi(1, tell_f)), 0.0, 1.0)
		var col2: Color = WINE.lerp(CRIMSON, k2 * k2)
		var steps2: Array[int] = [0, 0, -1, -1, -1, 0, 1, 1, 0, -1, 0, 0, 1, 0]
		var gx: int = int(global_position.x)
		for dx2: int in range(-15, 15):
			var y2: int = steps2[posmod(gx + dx2, steps2.size())]
			draw_rect(Rect2(dx2, y2 - 1, 1, 2), col2)
		if k2 > 0.85 and (age / 2) % 2 == 0:
			draw_rect(Rect2(-1, -3, 2, 2), CORE)
		return
	if not erupted and claw and crack_tex() != null:
		var u: float = clampf(float(age) / float(maxi(1, tell_f)), 0.0, 1.0)
		var i: int = 0
		while i < CRACK_ENDS.size() - 1 and u > CRACK_ENDS[i]:
			i += 1
		draw_texture_rect_region(crack_tex(), Rect2(-24.0, -95.0, 48.0, 96.0), Rect2(float(i) * 48.0, 0.0, 48.0, 96.0))
		return
	if not erupted:
		# the crack: a jagged 1 px line that grows out from the middle and brightens; two short splinters off it. Its shape comes from where it is.
		var k: float = clampf(float(age) / float(maxi(1, tell_f)), 0.0, 1.0)
		var reach: int = maxi(2, int(float(hw) * minf(1.0, 0.35 + k)))
		var col: Color = WINE.lerp(CRIMSON, k * k)
		var steps: Array[int] = [0, 0, -1, -1, 0, 1, 0, -1, 0, 0, 1, 1, 0, -1]
		for dx: int in range(-reach, reach + 1):
			var y: int = steps[posmod(dx + _shape * 3, steps.size())]
			draw_rect(Rect2(dx, y - 1, 1, 1), col)
		if k > 0.8 and (age / 2) % 2 == 0:
			draw_rect(Rect2(-1, -2, 2, 1), CORE)  # the last ticks: a white glint at its heart
		return
	# the burst: thin spikes, crimson with a white core, no taller than his waist
	var t: int = age - tell_f
	if claw:
		var fr: int = 0 if t < 2 else 1
		if t >= hold_f + 3:
			fr = 6
		elif t >= hold_f:
			fr = 5
		elif t >= 4:
			fr = CLAW_STAND[((t - 4) / 6) % CLAW_STAND.size()]
		draw_texture_rect_region(CLAW, Rect2(-24.0, -95.0, 48.0, 96.0), Rect2(float(fr) * 48.0, 0.0, 48.0, 96.0))
		return
	var grow: float = clampf(float(t) / 3.0, 0.0, 1.0)
	var sink: float = clampf(float(hold_f + 5 - t) / 5.0, 0.0, 1.0)
	var top: float = height * minf(grow, sink)
	var xs: Array[int] = [-int(half) + 2, -int(half * 0.35), int(half * 0.3), int(half) - 3]
	var hs: Array[float] = [0.62, 1.0, 0.8, 0.5]
	for i: int in xs.size():
		var h: int = int(top * hs[(i + _shape) % hs.size()])
		if h < 2:
			continue
		var x: int = xs[i]
		draw_rect(Rect2(x - 1, -h + 3, 3, h - 3), CRIMSON_DARK)  # its dark edge
		draw_rect(Rect2(x - 1, -h + 4, 1, h - 4), CRIMSON)
		draw_rect(Rect2(x + 1, -h + 4, 1, h - 4), CRIMSON)
		draw_rect(Rect2(x, -h, 1, h), CRIMSON)  # the tip is one pixel
		draw_rect(Rect2(x, -h + 2, 1, maxi(1, h - 4)), CORE)  # the 1 px white core
