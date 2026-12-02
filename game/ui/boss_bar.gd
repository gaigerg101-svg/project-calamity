class_name BossBar
extends Control
## The boss health bar (Night 02 B2): the boss's name over a bar at the top centre, native pixel font and whole-pixel rects only.
## A pale ghost trails the lost health by one pixel per frame; a notch marks the phase change. It appears when the fight starts
## (boss.started) and goes when it is over. During the plea (the boss kneels) the fill turns pale: nothing to hit any more.
## Works with anything that has `health` (a Health), `started` and `state`: the Golem today, Desire later.
## Night 02 B4: a TITLE CARD at the start of the fight: the boss's name in the pixel font at its native size (16) between two thin gold
## rules that grow from the middle, 90 physics ticks (1.5 s), a 2-tick flicker in and out (alpha is 0 or 255, never a fade). It plays
## once per bar, the first tick the fight has started (`boss.started`).

const W: int = 236
const H: int = 7
const TOP: int = 24
const INK: Color = Color("0b0912")
const DUSK: Color = Color("2e2742")
const RUST: Color = Color("7a2e3a")
const RUST_HI: Color = Color("7a3f48")
const GOLD: Color = Color("f2a93b")
const IVORY: Color = Color("d9cbb0")
const LAV: Color = Color("766c98")
const GHOST: Color = Color("d9cbb0")
const CARD_F: int = 90         ## the card's whole life by default, in physics ticks (1.5 s; F2 BOSS FEEL > NAME CARD)
const CARD_Y: int = 104        ## the name's top row on the 360 px screen
const CARD_RULE_HALF: int = 80 ## half the length of the plate and its rules, in px
const CARD_GROW_F: int = 10    ## ticks the rules take to grow from the middle
const GOLD_RULE: Color = Color("b08d57")  ## antique gold

## Run 11 lane C (FEEL_SPECS C11, F2 BOSS FEEL > R11 BOSS BAR TRAIL): the lost health shows as an ichor-orange CHUNK that holds TRAIL_HOLD_F
## ticks after the LAST hit (every hit resets the hold, so a combo builds one chunk you can read), then drains 1, 2, 3 ... up to
## TRAIL_MAX_STEP px a tick. The newly lost slice flashes cream for CHUNK_FLASH_F ticks (CHUNK_BIG_F for a slice of 1/40 of the bar or
## more). Under the bar, a 2 px gold POISE strip shows how close the boss is to a break; while its punish window is open
## (Events.boss_punish) the strip and the frame blink gold. Events.boss_phase blinks the phase notch for NOTCH_FLASH_F ticks.
const TRAIL_HOLD_F: int = 30
const TRAIL_MAX_STEP: int = 6
const CHUNK_FLASH_F: int = 4
const CHUNK_BIG_F: int = 8
const NOTCH_FLASH_F: int = 30
const TRAIL: Color = Color("e08a14")      ## ichor_2 (UiStyle.GOLD_MID)
const CHUNK: Color = Color("f8f2e0")      ## the palette's white (UiStyle.CREAM)
const POISE_GOLD: Color = Color("ffc934") ## ichor_3
const ROW_TRAIL: StringName = &"r11c_bar"

## The F2 row (BOSS FEEL tab, shared with the boss blows): how long the name card stays up.
static func register_f2() -> void:
	F2Tunables.add_toggle("BOSS FEEL", ROW_ONE_TITLE, "R29 ONE TITLE", "ON (Run 29 D, the text family; the Build 1 critic: two titles at once): the boss's name is only the spaced name over its bar; no second name plate in mid-screen. OFF: the Run 16 name plate at the fight's start too", true)
	F2Tunables.add_number("BOSS FEEL", &"boss_card_s", "NAME CARD (s)", "seconds the boss's name card stays up when the fight starts (0 = no card)", 0.0, 4.0, 0.25, 1.5)
	F2Tunables.add_toggle("BOSS FEEL", ROW_TRAIL, "R11 BOSS BAR TRAIL", "ON (Run 11): lost health holds as an orange chunk until your combo stops, the new slice flashes, a gold poise strip under the bar. OFF: the Run 10 pale ghost", true)


const ROW_ONE_TITLE: StringName = &"r29_one_title"


static func trail_on() -> bool:
	return F2Tunables.get_b(ROW_TRAIL, true)


## The card's life in physics ticks (F2).
static func card_len() -> int:
	if F2Tunables.get_b(ROW_ONE_TITLE, true):
		return 0  # one title: the bar's spaced name
	return maxi(0, roundi(F2Tunables.get_f(&"boss_card_s", float(CARD_F) / 60.0) * 60.0))


## Run 16 lane D: STAGE MARKS. A boss whose fight has stages (Desire: Events.boss_stage_changed, the lines in data/bosses/desire.json
## "stage_lines", 0.66 and 0.33 of its health) shows a mark at each line: an ivory tick through the bar with a small tooth above it. When its
## health crosses a line the mark blinks cream, taller, for MARK_FLASH_F ticks, then stays as a dim tick with no tooth (spent). A new phase
## (stage 0) sets them again. Whole-pixel rects, nothing round. The same node carries the boss's name card (BossNameCard) and makes the
## room's death lid (DeathLid).
const MARK_FLASH_F: int = 36
const FRAME_STEEL: Color = Color("766c98")  ## the bar's frame: steel, never bronze or gold (gold means parry)
const FRAME_STEEL_HI: Color = Color("b5b4d0")
const STAGE_DATA: String = "res://data/bosses/desire.json"
var marks: Array[float] = []  ## the stage lines as shares of its health (empty: no stages)
var stage: int = 0  ## the stage it is in: marks[0 .. stage - 1] are spent
var mark_flash: int = 0
var flash_i: int = -1
var name_card: BossNameCard = null
var lid: DeathLid = null

var boss: Node = null
var title: String = "THE CASTOFF"
var notch: float = 0.5  ## where the phase change is (a fraction of the bar), 0 = none

var card_f: int = -1  ## -1: not played yet, 0..CARD_F: playing, CARD_F: done
var _card: Label = Label.new()
var _label: Label = Label.new()
var _ghost: int = W - 2
var _last_fill: int = W - 2
var trail_px: int = W - 2  ## Run 11: the chunk's left edge... its right edge (the fill before the hits), whole pixels
var hold_left: int = 0     ## ticks the chunk still holds before it drains
var _drain_v: int = 0
var chunks: Array[Dictionary] = []  ## {lo, hi, age, life}: the newly lost slices that flash
var punish_open: bool = false
var combo_dmg: int = 0      ## Run 11: the health the current chunk holds (the combo's damage), shown right of the bar while it holds
var _combo_from_hp: int = -1
var _last_hp: int = -1
var notch_flash: int = 0
var _blink: int = 0


func _ready() -> void:
	register_f2()
	name = "BossBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.text = title
	_label.add_theme_font_override(&"font", DamageNumber.pixel_font())
	_label.add_theme_font_size_override(&"font_size", 16)
	_label.add_theme_color_override(&"font_color", IVORY)
	_label.add_theme_color_override(&"font_outline_color", INK)
	_label.add_theme_constant_override(&"outline_size", 3)
	_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_label.position = Vector2(float((640 - W) / 2), float(TOP - 17))
	add_child(_label)
	_card.text = title
	_card.add_theme_font_override(&"font", DamageNumber.pixel_font())
	_card.add_theme_font_size_override(&"font_size", 16)
	_card.add_theme_color_override(&"font_color", IVORY)
	_card.add_theme_color_override(&"font_outline_color", INK)
	_card.add_theme_constant_override(&"outline_size", 3)
	_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.position = Vector2(0.0, float(CARD_Y))
	_card.size = Vector2(640.0, 20.0)
	_card.visible = false
	add_child(_card)
	visible = false
	Events.boss_punish.connect(_on_boss_punish)
	Events.boss_phase.connect(_on_boss_phase)
	Events.boss_stage_changed.connect(_on_boss_stage)
	BossNameCard.add_name(title)
	name_card = BossNameCard.new()
	add_child(name_card)
	lid = DeathLid.new()  # its own canvas layer: it draws while this bar is hidden (the death moment hides the bar)
	lid.name = "DeathLid"
	add_child(lid)


## The stage lines of data/bosses/desire.json ("stage_lines"), highest first; [0.66, 0.33] when the key is absent.
static func stage_lines() -> Array[float]:
	var out: Array[float] = []
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(STAGE_DATA)) if FileAccess.file_exists(STAGE_DATA) else null
	var src: Array = (d as Dictionary).get("stage_lines", [0.66, 0.33]) as Array if d is Dictionary else [0.66, 0.33]
	for v: Variant in src:
		out.append(clampf(float(v), 0.0, 1.0))
	out.sort()
	out.reverse()
	return out


func _on_boss_stage(b: Node, _phase_id: StringName, n: int) -> void:
	if b != boss:
		return
	if marks.is_empty():
		marks = stage_lines()
	if n > stage and n >= 1 and n <= marks.size():
		mark_flash = MARK_FLASH_F
		flash_i = n - 1
	stage = n


## The bar's x of mark `i` (screen px).
func mark_x(i: int) -> int:
	return (640 - W) / 2 + 1 + roundi(float(W - 2) * marks[i])


func _exit_tree() -> void:
	if Events.boss_punish.is_connected(_on_boss_punish):
		Events.boss_punish.disconnect(_on_boss_punish)
	if Events.boss_phase.is_connected(_on_boss_phase):
		Events.boss_phase.disconnect(_on_boss_phase)
	if Events.boss_stage_changed.is_connected(_on_boss_stage):
		Events.boss_stage_changed.disconnect(_on_boss_stage)


func _on_boss_punish(b: Node, open: bool) -> void:
	if b == boss:
		punish_open = open


func _on_boss_phase(b: Node, _phase: int) -> void:
	if b == boss:
		notch_flash = NOTCH_FLASH_F


## The boss's health points now (-1 without a boss).
func boss_hp() -> int:
	if boss == null or not is_instance_valid(boss):
		return -1
	var h: Health = boss.get(&"health") as Health
	return h.hp if h != null else -1


## The boss's poise meter (0..1, 1 while broken), -1 when it has none or R11 BOSS POISE is off.
func poise_fill() -> float:
	if boss == null or not is_instance_valid(boss) or not Poise.boss_on():
		return -1.0
	var p: Poise = boss.get(&"poise") as Poise
	if p == null or p.max_value <= 0.0:
		return -1.0
	return p.fill()


## Run 18 B (the Build 1 critic: the ride shot and the choice with no HUD; the walkthrough m8 still showed the bar there: this rule put it
## back every tick): a scene that wants the bar gone sets this, and the bar stays off until it is cleared.
var scene_hidden: bool = false


func is_shown() -> bool:
	if scene_hidden:
		return false
	if HeroHud.death_active:  # Run 10 (critic b4): hidden while the death moment dims the screen
		return false
	return boss != null and is_instance_valid(boss) and bool(boss.get(&"started")) and boss.get(&"state") != &"done"


func fill_px() -> int:
	if boss == null or not is_instance_valid(boss):
		return 0
	var h: Health = boss.get(&"health") as Health
	if h == null:
		return 0
	return clampi(roundi(float(W - 2) * float(h.hp) / float(maxi(1, h.max_hp))), 0, W - 2)


## Is the title card on screen this tick? (the flicker in and out is 2 ticks of every other tick off)
func card_visible() -> bool:
	var n: int = card_len()
	if card_f < 0 or card_f >= n:
		return false
	if card_f < 6 and card_f % 2 == 0:
		return false
	if card_f > n - 7 and card_f % 2 == 1:
		return false
	return true


func _physics_process(_delta: float) -> void:
	# R64R begin
	if R64Scope.polish():
		R64BossTitle.bar_tick(self)  # Run 64 R (P4, FEEL > R64 POLISH): the boss's big title in its entrance (the one place that calls it)
	# R64R end
	var show_it: bool = is_shown()
	if show_it != visible:
		visible = show_it
	if show_it and card_f < 0:
		card_f = 0  # the fight has just started: the card
		_card.text = title
		if card_len() > 0 and is_inside_tree():
			SoundCues.play(get_tree(), &"name_card")  # Night 02 S1: the plate stinger (F2 SOUND > BOSS NAME CARD)
	if card_f >= 0 and card_f < card_len():
		card_f += 1
	_card.visible = show_it and card_visible()
	if not show_it:
		return
# R54 begin

	_r54_marks_tick()

# R54 end
	var f: int = fill_px()
	_tick_trail(f)
	if f > _last_fill:
		_ghost = f
	_last_fill = f
	if _ghost > f:
		_ghost -= 1
	queue_redraw()


## Run 11: the chunk. A drop of the fill (a hit) resets the hold and adds a flashing slice; after the hold it drains, faster each tick.
func _tick_trail(f: int) -> void:
	_blink += 1
	if notch_flash > 0:
		notch_flash -= 1
	if mark_flash > 0:
		mark_flash -= 1
	if f > _last_fill:  # healed / a new fight
		trail_px = f
	var hp: int = boss_hp()
	if _last_hp >= 0 and hp < _last_hp:
		if trail_px <= _last_fill or _combo_from_hp < 0:  # no chunk was holding: a new combo starts
			_combo_from_hp = _last_hp
		combo_dmg = _combo_from_hp - hp
	_last_hp = hp
	if f < _last_fill:
		hold_left = TRAIL_HOLD_F
		_drain_v = 0
		var lost: int = _last_fill - f
		var life: int = CHUNK_BIG_F if lost * 40 >= W - 2 else CHUNK_FLASH_F
		chunks.append({"lo": f, "hi": _last_fill, "age": 0, "life": life})
	var keep: Array[Dictionary] = []
	for c: Dictionary in chunks:
		c["age"] = int(c["age"]) + 1
		if int(c["age"]) <= int(c["life"]):
			keep.append(c)
	chunks = keep
	if hold_left > 0:
		hold_left -= 1
	elif trail_px > f:
		_drain_v = mini(_drain_v + 1, TRAIL_MAX_STEP)
		trail_px = maxi(f, trail_px - _drain_v)
	if trail_px < f:
		trail_px = f
	if trail_px <= f and hold_left <= 0:  # the chunk is gone: the combo is over
		_combo_from_hp = -1
		combo_dmg = 0


## The two gold rules of the title card: they grow from the middle in whole pixels, 1 px thick, above and below the name.
func card_rule_len() -> int:
	return clampi(roundi(float(CARD_RULE_HALF) * float(card_f) / float(CARD_GROW_F)), 0, CARD_RULE_HALF) if card_visible() else 0


func _draw() -> void:
	var half: int = card_rule_len()
	if half > 0:
		draw_rect(Rect2(320 - half, CARD_Y - 4, half * 2, 26), INK)  # a solid dark plate (never translucent) so the name reads on a bright sky too
		draw_rect(Rect2(320 - half, CARD_Y - 4, half * 2, 1), GOLD_RULE)
		draw_rect(Rect2(320 - half, CARD_Y + 21, half * 2, 1), GOLD_RULE)
	var x0: int = (640 - W) / 2
	var r10: bool = HeroHud.r10_on()  # Run 10 lane D: the one UI style (F2 MENU > R10 HUD OFF = the Night 02 bar)
	_label.visible = not r10
	if r10:
		# Run 16 D (the Build 2 critic: the leather-and-bronze plate read close to the parry's gold; the name was in another font than the card):
		# a steel frame (ink, a lavender line, a pale top edge, an ivory tick at each end) and the name in the card's own lettering.
		draw_rect(Rect2(x0 - 4, TOP - 4, W + 8, H + 8), INK)
		draw_rect(Rect2(x0 - 3, TOP - 3, W + 6, H + 6), FRAME_STEEL)
		draw_rect(Rect2(x0 - 3, TOP - 3, W + 6, 1), FRAME_STEEL_HI)
		draw_rect(Rect2(x0 - 2, TOP - 2, W + 4, H + 4), INK)
		draw_rect(Rect2(x0 - 6, TOP + 1, 2, H - 2), IVORY)
		draw_rect(Rect2(x0 + W + 4, TOP + 1, 2, H - 2), IVORY)
		BossNameCard.spaced(self, 320.0, float(TOP - 14), title.to_upper(), IVORY)
	draw_rect(Rect2(x0 - 1, TOP - 1, W + 2, H + 2), INK)
	draw_rect(Rect2(x0, TOP, W, H), UiStyle.HP_RAMP[0] if r10 else DUSK)
	var inner: int = W - 2
	var plea: bool = boss != null and is_instance_valid(boss) and boss.get(&"state") in [&"plea", &"plea_in", &"kill", &"spare"]
	var f: int = fill_px()
	var r11: bool = trail_on()
	if r11:
		if punish_open and (_blink / 4) % 2 == 0:  # the punish window: the frame blinks gold
			draw_rect(Rect2(x0 - 1, TOP - 1, W + 2, H + 2), POISE_GOLD)
			draw_rect(Rect2(x0, TOP, W, H), UiStyle.HP_RAMP[0] if r10 else DUSK)
		if trail_px > f:
			draw_rect(Rect2(x0 + 1 + f, TOP + 1, trail_px - f, H - 2), TRAIL)
		for c: Dictionary in chunks:
			var lo: int = maxi(int(c["lo"]), 0)
			var hi: int = mini(int(c["hi"]), inner)
			if hi > lo:
				draw_rect(Rect2(x0 + 1 + lo, TOP + 1, hi - lo, H - 2), CHUNK)
	elif _ghost > f:
		draw_rect(Rect2(x0 + 1 + f, TOP + 1, _ghost - f, H - 2), GHOST)
	if f > 0 and r10 and not plea:  # Run 10 (critic b2): the HUD's bright red ramp and a cream leading edge: readable the whole duel
		draw_rect(Rect2(x0 + 1, TOP + 1, f, H - 2), UiStyle.HP_RAMP[2])
		draw_rect(Rect2(x0 + 1, TOP + 1, f, 1), UiStyle.HP_RAMP[3])
		draw_rect(Rect2(x0 + 1, TOP + H - 2, f, 1), UiStyle.HP_RAMP[1])
		draw_rect(Rect2(x0 + f, TOP + 1, 1, H - 2), UiStyle.CREAM)
		var phase2b: bool = int(boss.get(&"phase")) >= 2 if boss.get(&"phase") != null else false
		if phase2b:
			draw_rect(Rect2(x0 + 1, TOP + H - 2, f, 1), GOLD)
	elif f > 0:
		draw_rect(Rect2(x0 + 1, TOP + 1, f, H - 2), LAV if plea else RUST)
		if not plea:
			draw_rect(Rect2(x0 + 1, TOP + 1, f, 1), RUST_HI)
			var phase2: bool = int(boss.get(&"phase")) >= 2 if boss.get(&"phase") != null else false
			if phase2:
				draw_rect(Rect2(x0 + 1, TOP + H - 2, f, 1), GOLD)  # the Ichor shows through once the chest is cracked
	if notch > 0.0:
		var nx: int = x0 + 1 + roundi(float(inner) * notch)
		var nc: Color = IVORY
		if r11 and notch_flash > 0:  # Run 11: the phase change blinks the notch gold, taller
			nc = POISE_GOLD if (notch_flash / 3) % 2 == 0 else CHUNK
			draw_rect(Rect2(nx - 1, TOP - 3, 3, H + 6), INK)
			draw_rect(Rect2(nx, TOP - 2, 1, H + 4), nc)
		else:
			draw_rect(Rect2(nx, TOP - 1, 1, H + 2), nc)
	for mi: int in marks.size():  # Run 16 D: the stage marks
		var mx: int = mark_x(mi)
		var spent: bool = stage > mi
		if mark_flash > 0 and flash_i == mi and (mark_flash / 3) % 2 == 0:  # just crossed: cream, taller
			draw_rect(Rect2(mx - 1, TOP - 5, 3, H + 10), INK)
			draw_rect(Rect2(mx, TOP - 4, 1, H + 8), CHUNK)
			continue
		draw_rect(Rect2(mx - 1, TOP - 1, 3, H + 2), INK)  # ink sides: it reads on the red fill and on the empty bar
		draw_rect(Rect2(mx, TOP - 1, 1, H + 2), LAV if spent else IVORY)
		if not spent:  # the tooth above the bar: 3 px, then 1 px
			draw_rect(Rect2(mx - 2, TOP - 5, 5, 3), INK)
			draw_rect(Rect2(mx - 1, TOP - 4, 3, 1), IVORY)
			draw_rect(Rect2(mx, TOP - 3, 1, 2), IVORY)
	# Run 18 A (GG's 07_cloister_break.png): no damage number beside the bar and no stagger word under it; a stagger shows on its body only
	var pf: float = poise_fill() if r11 else -1.0
	if pf >= 0.0 and not plea:  # Run 11: the poise strip, 2 px under the bar
		var sy: int = TOP + H + 1
		draw_rect(Rect2(x0, sy, W, 2), INK)
		var pw: int = clampi(roundi(float(W - 2) * pf), 0, W - 2)
		var broken: bool = punish_open or pf >= 1.0
		var pc: Color = POISE_GOLD
		if broken:
			pc = POISE_GOLD if (_blink / 4) % 2 == 0 else CHUNK
		if pw > 0:
			draw_rect(Rect2(x0 + 1, sy, pw, 2), pc)
# R54 begin


# Lane B (BUGS_B B5; R54 BOSS FIXES; the finale's bar is untouched: it sets notch 0 and has its own stage marks). The single phase notch sat at 0.5
# for every boss and nothing ever blinked it (no boss sends Events.boss_phase), while Rimefang and the Sapheart change at 66 / 33 % and the Serpent at
# 50 %: the bar promised a change where none came. A boss that declares its own lines (`r54_phase_lines() -> Array`, shares of its health, from its data)
# gets Run 16's stage marks instead of the notch, at its own lines: a tooth over each line still ahead, a dim tick once crossed, the cream blink for
# MARK_FLASH_F ticks on the tick its health crosses one (read from its health, as the fill is).
var _r54_lines_on: bool = false
var _r54_ratio: float = 1.0


func _r54_hp_ratio() -> float:
	var h: Health = boss.get(&"health") as Health if boss != null and is_instance_valid(boss) else null
	return float(h.hp) / float(maxi(1, h.max_hp)) if h != null else 1.0


func _r54_marks_tick() -> void:
	if boss == null or not is_instance_valid(boss):
		return
	if not _r54_lines_on:
		if not R54Scope.boss_fixes() or notch <= 0.0 or not marks.is_empty() or not boss.has_method(&"r54_phase_lines"):
			return
		var lines: Array = boss.call(&"r54_phase_lines") as Array
		if lines.is_empty():
			return
		for v: Variant in lines:
			marks.append(clampf(float(v), 0.0, 1.0))
		marks.sort()
		marks.reverse()
		notch = 0.0
		_r54_lines_on = true
		_r54_ratio = _r54_hp_ratio()
	var r: float = _r54_hp_ratio()
	var spent: int = 0
	for i: int in marks.size():
		if r <= marks[i]:
			spent += 1
			if _r54_ratio > marks[i]:
				mark_flash = MARK_FLASH_F
				flash_i = i
	stage = spent
	_r54_ratio = r

# R54 end
