class_name IchorDrop
extends Node2D
## Run 09 C4: the Ichor loop's pickup. A broken straw dummy (or a lab enemy's death) drops Ichor as the picked gold shard
## (data/fx_picks.json row 10, pickups/crystal-shard). It hangs a moment, then flies to the hero's chest; on arrival the picked
## pickup flash plays on his chest (row 11, pickups/xp-orb), Inventory.add_ichor() pays and the "ichor_pickup" sound event plays.
## Buying or upgrading in the Grimoire plays row 12 (pickups/loot-beam) BEHIND him when the menu closes (the menu pauses the game
## and covers the screen, so the beam waits for him to be seen) plus the "buy_unlock" sound event (the Grimoire plays that one).
## Sheets: assets/ui/fx/ichor_{drop,pickup,unlock}.png + .json, the pick page's own exports (palette ichor, alpha 0/255), played at
## scale 1 by an AnimatedSprite2D built from the sheet's frame rects. Effects go to /World/Effects (else the current scene).

const SHEETS: Dictionary = {
	&"drop": ["res://assets/ui/fx/ichor_drop.png", "res://assets/ui/fx/ichor_drop.json", 15],
	&"drop_m": ["res://assets/ui/fx/ichor_drop_m.png", "res://assets/ui/fx/ichor_drop_m.json", 15],  # Run 12 D: three sizes (calamity/ichor-shard): never the same crystal twice in a row
	&"drop_s": ["res://assets/ui/fx/ichor_drop_s.png", "res://assets/ui/fx/ichor_drop_s.json", 15],
	&"pickup": ["res://assets/ui/fx/ichor_pickup.png", "res://assets/ui/fx/ichor_pickup.json", 20],
	&"unlock": ["res://assets/ui/fx/ichor_unlock.png", "res://assets/ui/fx/ichor_unlock.json", 20],
}
const CHEST: Vector2 = Vector2(0.0, -28.0)  ## the hero's chest from his feet (the PixelLab body is 48 px tall)
const HANG_F: int = 24  ## ticks the shard hangs where it dropped before it flies
const FLY_MAX_F: int = 60  ## it always arrives within this many ticks
const DUMMY_BREAK_ICHOR: int = 2  ## Ichor for breaking a straw dummy's poise (first guess, GG to tune)
const ENEMY_DEATH_ICHOR: int = 3

static var _frames: Dictionary = {}  ## sheet key -> SpriteFrames
static var beam_pending: bool = false  ## a buy / upgrade happened while the Grimoire was open: the beam plays when it closes
static var log_lines: Array[String] = []  ## "pickup +2 -> 14 on tick N" etc. (tests and the report read it)
## Run 12 D (GG: "several in a row just repeat the same animation stacked: they should come from all angles, some mirrored"): every drop
## gets the next golden-angle direction: it hangs drifting that way, flies in on an arc bending to one side, and its flash lands on the side
## of his chest it came from, every 2nd one mirrored (flip_h only, zero-mixel rule 2), each at its own playback speed.
const GOLDEN: float = 2.39996  ## radians: successive directions never line up
const DRIFT_PX: float = 12.0  ## how far a drop drifts while it hangs
const ARC_PX: float = 26.0  ## how far its flight bends off the straight line
const SPREAD_PX: Vector2 = Vector2(15.0, 14.0)  ## the flash sits this far off his chest, on the side it came from (his body is taller than wide)
static var _seq: int = 0
static var flashes: Array[Dictionary] = []  ## {offset, flip, speed} of the last flashes (tests)

var amount: int = 1
var hero: Node2D
var _sprite: AnimatedSprite2D
var _t: int = 0
var _from: Vector2 = Vector2.ZERO
var _k: int = 0  ## this drop's number
var _launch: Vector2 = Vector2.UP
var _line: Vector2 = Vector2.ZERO  ## where the straight flight is; the drawn position bends off it
var _dist0: float = 1.0
var _came_from: Vector2 = Vector2.UP


## Drops `n` Ichor at `pos` (world px) for the first hero in the tree. Returns the drop (null when there is no hero).
static func spawn(tree: SceneTree, pos: Vector2, n: int) -> IchorDrop:
	var h: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	if h == null:
		for c: Node in tree.root.find_children("*", "Hero", true, false):
			h = c as Node2D
			break
	if h == null:
		return null
	var d: IchorDrop = IchorDrop.new()
	d.name = "IchorDrop"
	d.amount = n
	d.hero = h
	d.position = pos.round()
	layer(tree).add_child(d)
	return d


static func layer(tree: SceneTree) -> Node:
	var fx: Node = tree.root.get_node_or_null(^"World/Effects")
	if fx == null:
		fx = tree.get_first_node_in_group(&"fx_layer")
	if fx == null:
		fx = tree.current_scene if tree.current_scene != null else tree.root
	return fx


## SpriteFrames for one of the three sheets (one row, frame rects from the sheet's JSON), cached.
static func frames(key: StringName) -> SpriteFrames:
	if _frames.has(key):
		return _frames[key] as SpriteFrames
	var def: Array = SHEETS[key] as Array
	var tex: Texture2D = load(String(def[0])) as Texture2D
	var js: Variant = JSON.parse_string(FileAccess.get_file_as_string(String(def[1])))
	var sf: SpriteFrames = SpriteFrames.new()
	sf.add_animation(&"play")
	sf.set_animation_speed(&"play", float(def[2]))
	sf.set_animation_loop(&"play", String(key).begins_with("drop"))
	if tex != null and js is Dictionary:
		for f: Variant in ((js as Dictionary).get("frames", []) as Array):
			var r: Dictionary = (f as Dictionary)["frame"] as Dictionary
			var at: AtlasTexture = AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"]))
			sf.add_frame(&"play", at)
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	_frames[key] = sf
	return sf


## A one-shot of `key` at `pos`; behind = drawn under the hero (z -1 against his 0), as the brief asks for the unlock beam.
static func play_once(tree: SceneTree, key: StringName, pos: Vector2, behind: bool = false, follow: Node2D = null) -> AnimatedSprite2D:
	var s: AnimatedSprite2D = AnimatedSprite2D.new()
	s.name = "Ichor_%s" % key
	s.sprite_frames = frames(key)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = true
	s.z_index = -1 if behind else 1
	if follow != null and is_instance_valid(follow):
		follow.add_child(s)  # rides on him (the pickup flash, the beam): local position from his feet
		s.position = pos
		if behind:
			s.z_as_relative = true
			s.show_behind_parent = true
	else:
		layer(tree).add_child(s)
		s.global_position = pos.round()
	s.animation_finished.connect(s.queue_free)
	s.play(&"play")
	return s


## The beam behind him after a buy or an upgrade (now, or when the Grimoire closes).
static func unlock_beam(tree: SceneTree) -> void:
	beam_pending = false
	var h: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	if h == null:
		for c: Node in tree.root.find_children("*", "Hero", true, false):
			h = c as Node2D
			break
	if h == null:
		return
	var tex_h: float = 158.0
	play_once(tree, &"unlock", Vector2(0.0, -tex_h * 0.5 + 4.0), true, h)  # the beam stands on his feet
	log_lines.append("unlock beam behind the hero on frame %d" % Engine.get_process_frames())


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	_from = position
	z_index = 1
	_k = _seq
	_seq += 1
	var a: float = float(_k) * GOLDEN
	_launch = Vector2(cos(a), sin(a) * 0.7 - 0.3).normalized()
	_sprite.flip_h = _k % 2 == 1
	_sprite.sprite_frames = frames([&"drop_m", &"drop_s", &"drop"][_k % 3])
	_sprite.play(&"play")
	_sprite.frame = (_k * 11) % maxi(1, _sprite.sprite_frames.get_frame_count(&"play"))  # each in its own part of the sway


func _physics_process(_delta: float) -> void:
	if hero == null or not is_instance_valid(hero):
		queue_free()
		return
	_t += 1
	var hang_f: int = R38Nodes.magnet_hang(HANG_F)  # Run 38 U: the MAGNET node (12 ticks once bought)
	if _t <= hang_f:
		var q: float = float(_t) / float(hang_f)
		position = (_from + _launch * DRIFT_PX * (1.0 - (1.0 - q) * (1.0 - q))).round()  # it drifts out its own way, slowing
		_line = position
		return
	var f: int = _t - hang_f
	var target: Vector2 = IchorTarget.aim(hero)  # Run 22 B: the HUD counter where it is shown, else his chest
	var counter: bool = IchorTarget.counter_shown(hero)
	if f == 1:
		_dist0 = maxf(1.0, _line.distance_to(target))
	var k: float = clampf(float(f) / 18.0, 0.0, 1.0)
	var step: float = IchorTarget.step(lerpf(2.0, 9.0, k * k), (target - _line).length(), FLY_MAX_F - f, hero)  # slow start, fast arrival
	var to: Vector2 = target - _line
	if to.length() <= step or f >= FLY_MAX_F:
		_came_from = (global_position - target)
		_arrive()
		return
	_line += to.normalized() * step
	var left: float = clampf(to.length() / _dist0, 0.0, 1.0)  # 1 at the start .. 0 at his chest
	var side: float = 1.0 if _k % 2 == 0 else -1.0
	var bend: float = sin(left * PI) * ARC_PX * (0.6 + 0.4 * sin(float(_k) * 1.7)) * side
	var at: Vector2 = _line + to.normalized().orthogonal() * bend
	var hp: Vector2 = hero.global_position
	if not counter and at.y < hp.y - 36.0 and absf(at.x - hp.x) < 20.0:  # critic b2: never across his head: round it on the side it came from
		at.x = hp.x + (20.0 if _from.x >= hp.x else -20.0)
	global_position = at.round()


func _arrive() -> void:
	var tree: SceneTree = get_tree()
	var dir: Vector2 = _came_from.normalized() if _came_from.length() > 0.5 else _launch
	var off: Vector2 = (Vector2(dir.x * SPREAD_PX.x, dir.y * SPREAD_PX.y) * (0.6 + 0.4 * absf(sin(float(_k) * 2.3)))).round()
	if not IchorTarget.arrived(hero, amount):  # Run 22 B: on the HUD counter the number ticks up instead of the flash on his chest
		var fl: AnimatedSprite2D = play_once(tree, &"pickup", CHEST + off, true, hero)  # pass 2: behind him: six at once covered his face
		fl.flip_h = _k % 2 == 1
		fl.speed_scale = 0.85 + 0.1 * float(_k % 4)
		flashes.append({"offset": off, "flip": fl.flip_h, "speed": fl.speed_scale})
		if flashes.size() > 24:
			flashes.pop_front()
	Inventory.earn_ichor(amount)  # Run 22 B: earned Ichor also fills the level bar
	SoundCues.play_id(tree, &"ichor_pickup")
	var line: String = "pickup +%d -> %d on physics tick %d" % [amount, Inventory.ichor(), Engine.get_physics_frames()]
	log_lines.append(line)
	print("[ichor] " + line)
	queue_free()
