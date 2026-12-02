class_name DeathFall
extends CanvasLayer
## Run 24 lane A (item 2): a death in a chain room reads as a short fall and a fade, then the room again from its door. Lane B owns the
## restart (Trials.on_death -> Chain.room_died: the same room reloads Chain.restart_after_s() later, 1.5 s); this is the look in that window:
##   * he falls where he died and stays down (Hero.death_hold: no respawn at the last safe ground, no control), his own death drawing
##     (data/anim/hero_pl/death.json, 30 ticks: he crumples and lies; no new body drawing);
##   * from tick FADE_FROM the screen goes to ink in an ordered dither (4 x 4 Bayer, 16 steps of FADE_STEP_F ticks: whole pixels, alpha
##     0 / 255 only), black by tick FADE_FROM + 16 * FADE_STEP_F (under 1.1 s), and holds black until the room is back;
##   * the new room's hero is there: the ink opens in OPEN_STEPS steps (whole steps, about 0.2 s) and this layer is gone.
## It lives on the tree's root (a scene change does not take it); it opens by itself after MAX_F ticks if no room came back.
## Run 24 A3 fix 3 (the playthrough probe: 41 pit respawns in the Cistern, each a 200-260 px teleport in plain sight): the BLINK, the same ink
## over a respawn at the last safe ground (a pit, a hazard, a death outside the chain): it shuts in 4 whole steps while he is frozen
## (black on tick BLINK_BLACK_F, before Tuning.hazard_freeze_f moves him), opens in 4 steps once he is back. The jump is never seen.

const FADE_FROM: int = 26  ## the death drawing is almost down: the fade starts
const FADE_STEP_F: int = 2
const OPEN_STEP_F: int = 2
const OPEN_STEP_LEVELS: int = 4
const OPEN_FROM: int = 6  ## the open starts this many ticks after the new hero appears (his first frame is drawn under the ink)
const MAX_F: int = 240  ## never stays shut longer than 4 s
const BLINK_STEP_F: int = 2  ## the blink shuts and opens 4 levels a step
const BLINK_BLACK_F: int = 10  ## the blink is ink on this tick (the respawn comes at hazard_freeze_f, 12)
const INK: Color = Color("0b0912")  ## DeathLid's ink
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

static var current: DeathFall = null
static var plays: int = 0  ## tests
static var black_at_f: int = -1  ## tests: the tick the screen was fully ink (from the death)
static var opened_at_f: int = -1  ## tests: the tick it was fully open again
static var blinks: int = 0  ## tests
static var blink_on: bool = true  ## the before/after capture turns it off (a fix, not a look: no F2 row)
static var _tex: Array[ImageTexture] = []

var f: int = 0
var level: int = 0  ## 0 = clear .. 16 = ink
var mode: StringName = &"fall"  ## fall (the fade comes down), wait (black, waiting for the room), open, done
var blink: bool = false  ## a respawn blink, not the chain's death
var _respawned: bool = false
var _black_f: int = BLINK_BLACK_F  ## the blink is ink on this tick: 2 ticks before the freeze ends and he is moved
var _hero: Node = null
var _face: Control
var _open_f: int = 0
# R59F begin
const R59_OPEN_F: int = 16  ## Run 59 F (N12): the ink opens in 16 ticks (0.27 s), one level a tick
const R59_BLINK_SHUT_F: int = 10  ## the blink shuts in 10 ticks, one or two levels a tick (was 4 whole steps)
var r59_slow: bool = false  ## FEEL > R59 FADES at this fade's start (R59Scope.fades())
# R59F end


## True when a death now is the chain's (the room restarts): the hero stays down and this look plays.
static func holds() -> bool:
	return Trials.chain_mode()


static func begin(tree: SceneTree, hero: Node) -> DeathFall:
	if current != null and is_instance_valid(current):
		return current  # a second death in the window does not stack
	plays += 1
	black_at_f = -1
	opened_at_f = -1
	var d: DeathFall = DeathFall.new()
	d.name = "DeathFall"
	d._hero = hero
	d.r59_slow = R59Scope.fades()  # R59F: Run 59 F (N12)
	tree.root.add_child(d)
	current = d
	return d


## The respawn blink (a pit, a hazard, a death outside the chain): ink over the jump to the last safe ground. Nothing when a death's fade
## is already up, or with no freeze to hide it in.
static func begin_blink(tree: SceneTree, hero: Node, freeze_f: int) -> DeathFall:
	if not blink_on or not Trials.active or freeze_f < BLINK_BLACK_F or (current != null and is_instance_valid(current)):
		return null  # the rooms only (TRIALS and the chain): the finale has its own death lid, the opening its own beats
	blinks += 1
	var d: DeathFall = DeathFall.new()
	d.name = "RespawnBlink"
	d._hero = hero
	d.blink = true
	d._black_f = maxi(BLINK_BLACK_F, freeze_f - 2)  # he is seen frozen over the pit first; the ink lands just before the move
	d.r59_slow = R59Scope.fades()  # R59F: Run 59 F (N12)
	tree.root.add_child(d)
	current = d
	return d


## The 17 dither steps as 4 x 4 tiles (step k: the Bayer cells under k are ink).
static func tile(k: int) -> ImageTexture:
	if _tex.is_empty():
		for s: int in 17:
			var img: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
			for i: int in 16:
				img.set_pixel(i % 4, i / 4, INK if BAYER[i] < s else Color(0, 0, 0, 0))
			_tex.append(ImageTexture.create_from_image(img))
	return _tex[clampi(k, 0, 16)]


func _ready() -> void:
	layer = 54  # over the HUD (50) and the level card (52), under the finale's death lid (55)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_face = Control.new()
	_face.size = Vector2(640.0, 360.0)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_face.draw.connect(_draw_face)
	add_child(_face)
	if blink:
		Events.hero_respawned.connect(_on_respawned)


func _exit_tree() -> void:
	if current == self:
		current = null
	if Events.hero_respawned.is_connected(_on_respawned):
		Events.hero_respawned.disconnect(_on_respawned)


func _on_respawned(_p: Vector2) -> void:
	_respawned = true


func _physics_process(_delta: float) -> void:
	f += 1
	var was: int = level
	if blink:
		_blink_tick()
		if level != was:
			_face.queue_redraw()
		return
	match mode:
		&"fall":
			if f >= FADE_FROM:
				level = mini(16, (f - FADE_FROM) / FADE_STEP_F + 1)
			if level >= 16:
				mode = &"wait"
				black_at_f = f
			if _back():
				mode = &"open"  # the room came back before the fade finished (a short window): open from here
		&"wait":
			if _back() or f >= MAX_F:
				mode = &"open"
		&"open":
			_open_f += 1
			# R59F begin
			if r59_slow:  # Run 59 F (N12, FEEL > R59 FADES): the ink opens one level a tick (0.27 s), not four whole steps in 8 ticks (the snap)
				if _open_f > OPEN_FROM:
					level = maxi(0, 16 - (_open_f - OPEN_FROM) * 16 / R59_OPEN_F)
			# R59F end
			elif _open_f > OPEN_FROM and (_open_f - OPEN_FROM) % OPEN_STEP_F == 0:
				level = maxi(0, level - OPEN_STEP_LEVELS)  # four whole steps: 16, 12, 8, 4, clear
			if level <= 0:
				opened_at_f = f
				mode = &"done"
				queue_free()
	if mode != &"open" and f >= MAX_F + 30:
		queue_free()
	if level != was:
		_face.queue_redraw()


## The blink: 4 / 8 / 12 / 16 on the 4 even ticks up to _black_f; black until he is back at the safe ground; then 2 ticks and 12 / 8 / 4 / 0.
func _blink_tick() -> void:
	match mode:
		&"fall":
			var from_f: int = _black_f - 3 * BLINK_STEP_F
			level = clampi(((f - from_f) / BLINK_STEP_F + 1) * 4, 0, 16) if f >= from_f else 0
			# R59F begin
			if r59_slow:  # Run 59 F (N12): the blink shuts over R59_BLINK_SHUT_F ticks in 16 levels (black on the same tick: the respawn's tick is a hero number)
				var from_r59: int = _black_f - R59_BLINK_SHUT_F + 1
				level = clampi((f - from_r59 + 1) * 16 / R59_BLINK_SHUT_F, 0, 16) if f >= from_r59 else 0
			# R59F end
			if level >= 16:
				mode = &"wait"
				black_at_f = f
			if _respawned:
				mode = &"open"
		&"wait":
			if _respawned or f >= MAX_F or not is_instance_valid(_hero):
				mode = &"open"
		&"open":
			_open_f += 1
			# R59F begin
			if r59_slow:  # Run 59 F (N12): the blink opens one level a tick
				if _open_f > 2:
					level = maxi(0, 16 - (_open_f - 2) * 16 / R59_OPEN_F)
			# R59F end
			elif _open_f > 2 and (_open_f - 2) % BLINK_STEP_F == 0:
				level = maxi(0, level - 4)
			if level <= 0:
				opened_at_f = f
				mode = &"done"
				queue_free()
	if f >= MAX_F + 30:
		queue_free()


## The room is back: the hero that died is gone and a new one stands in the room.
func _back() -> bool:
	if is_instance_valid(_hero) and (_hero as Node).is_inside_tree():
		return false
	var h: Node = get_tree().get_first_node_in_group(&"hero")
	return h != null and is_instance_valid(h) and h != _hero


func _draw_face() -> void:
	if level <= 0:
		return
	_face.draw_texture_rect(tile(level), Rect2(0.0, 0.0, 640.0, 360.0), true)
