class_name R57BossBar
extends BossBar
## Run 57 lane D: the Iron Procession's health bar (BOSS_DESIGN.md section 3: the notches at 60 % and 25 %; section 6: the turret and the pod have
## their own health). Lane W's arena builds it (by path, res://game/ui/r57_boss_bar.gd, when the file exists) exactly where it builds a BossBar today:
## `bar.boss = boss; bar.title = ...`. Everything BossBar does stays (the name, the trail chunk, the poise strip, the card, the death lid); added:
##   * BOTH phase lines as Run 16's stage marks (a tooth over each line still ahead, a dim tick once crossed, the cream blink when the health
##     crosses one), read from the boss's data "phase_lines" ([0.6, 0.25] by default), its health read as the fill is;
##   * under the bar, one small bar per PART (the turret on the right half, the pod on the left half) from the boss's `parts` dictionary
##     ({id: {hp, max, broken}}): its fill, a 2-tick cream slice on a part hit, a 12-tick cream blink then a dark broken tick when it breaks.
## Whole-pixel rects only; no translucency (zero-mixel rule 3).

const PART_W: int = 56
const PART_H: int = 2
const PART_GAP: int = 6
const PART_COL: Color = Color("b8a58a")  ## a dull brass-bone (never the parry's gold)
const PART_HI: Color = Color("f8f2e0")
const PART_BROKEN: Color = Color("2e2742")
const BREAK_FLASH_F: int = 12

var part_ids: Array[StringName] = [&"pod", &"turret"]  ## left, right
var _part_last: Dictionary = {}
var _part_flash: Dictionary = {}
var _lines: Array[float] = []
var _ratio: float = 1.0
var _plea_f: int = 0
const PLEA_SLIVER_W: int = 2
const PLEA_BLINK_F: int = 30  ## the sliver: on 20 ticks, off 10


func plea_shown() -> bool:
	return boss != null and is_instance_valid(boss) and boss.get(&"state") in [&"plea", &"plea_in"]


func _ready() -> void:
	super._ready()
	notch = 0.0
	_lines = _phase_lines()
	marks = _lines.duplicate()
	_ratio = _hp_ratio()


func _phase_lines() -> Array[float]:
	var out: Array[float] = []
	var src: Array = [0.6, 0.25]
	# R58B begin: a boss that declares its own lines (the Rot Serpent's r54_phase_lines: its one ignite line at 0.5) is read first (R58 BOSS STANDARD)
	if boss != null and is_instance_valid(boss) and boss.has_method(&"r54_phase_lines"):
		for v0: Variant in (boss.call(&"r54_phase_lines") as Array):
			out.append(clampf(float(v0), 0.0, 1.0))
		out.sort()
		out.reverse()
		return out
	# R58B end
	if boss != null and is_instance_valid(boss) and boss.has_method(&"data"):
		var d: Variant = boss.call(&"data")
		if d is Dictionary:
			src = (d as Dictionary).get("phase_lines", src) as Array
	for v: Variant in src:
		out.append(clampf(float(v), 0.0, 1.0))
	out.sort()
	out.reverse()
	return out


func _hp_ratio() -> float:
	var h: Health = boss.get(&"health") as Health if boss != null and is_instance_valid(boss) else null
	return float(h.hp) / float(maxi(1, h.max_hp)) if h != null else 1.0


## part id -> [hp, max, broken]
func part_state(id: StringName) -> Array:
	if boss == null or not is_instance_valid(boss):
		return []
	var parts: Variant = boss.get(&"parts")
	if not (parts is Dictionary) or not (parts as Dictionary).has(id):
		return []
	var p: Dictionary = (parts as Dictionary)[id] as Dictionary
	return [int(p.get("hp", 0)), maxi(1, int(p.get("max", 1))), bool(p.get("broken", false))]


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not visible:
		return
	# both stage marks, from the health (as BossBar._r54_marks_tick does for a boss that declares its lines)
	var r: float = _hp_ratio()
	var spent: int = 0
	for i: int in marks.size():
		if r <= marks[i]:
			spent += 1
			if _ratio > marks[i]:
				mark_flash = MARK_FLASH_F
				flash_i = i
	stage = spent
	_ratio = r
	# the PLEA (the lead 03:40: a full white bar at 1 health read as "full"): no chunk, no trail; the bar reads EMPTY, one last crimson sliver
	# blinks at its left end and the name dims to lavender (drawn in _draw)
	if plea_shown():
		chunks.clear()
		trail_px = fill_px()
		hold_left = 0
		mark_flash = 0  # both lines are long crossed: no cream blink over the empty bar
		_plea_f += 1
	else:
		_plea_f = 0
	for id: StringName in part_ids:
		var st: Array = part_state(id)
		if st.is_empty():
			continue
		var was: Array = _part_last.get(id, st) as Array
		if bool(st[2]) and not bool(was[2]):
			_part_flash[id] = BREAK_FLASH_F
		elif int(st[0]) < int(was[0]):
			_part_flash[id] = maxi(int(_part_flash.get(id, 0)), 2)
		elif int(_part_flash.get(id, 0)) > 0:
			_part_flash[id] = int(_part_flash[id]) - 1
		_part_last[id] = st
	queue_redraw()


func _draw() -> void:
	super._draw()
	if not visible:
		return
	var x0: int = (640 - W) / 2
	if plea_shown():
		draw_rect(Rect2(x0, TOP, W, H), UiStyle.HP_RAMP[0] if HeroHud.r10_on() else DUSK)  # empty (the marks are redrawn over it below)
		if _plea_f % PLEA_BLINK_F < 20:
			draw_rect(Rect2(x0 + 1, TOP + 1, PLEA_SLIVER_W, H - 2), UiStyle.HP_RAMP[2])
		if HeroHud.r10_on():
			BossNameCard.spaced(self, 320.0, float(TOP - 14), title.to_upper(), LAV)  # the same glyphs over the ivory ones: the name dims
		for mi: int in marks.size():
			var mx: int = mark_x(mi)
			draw_rect(Rect2(mx - 1, TOP - 1, 3, H + 2), INK)
			draw_rect(Rect2(mx, TOP - 1, 1, H + 2), LAV)
	var y: int = TOP + H + 6
	for i: int in part_ids.size():
		var st: Array = part_state(part_ids[i])
		if st.is_empty():
			continue
		var px: int = x0 + (0 if i == 0 else W - PART_W)
		draw_rect(Rect2(px - 1, y - 1, PART_W + 2, PART_H + 2), INK)
		var fl: int = int(_part_flash.get(part_ids[i], 0))
		if bool(st[2]):
			var c: Color = PART_HI if fl > 0 and (fl / 3) % 2 == 0 else PART_BROKEN
			draw_rect(Rect2(px, y, PART_W, PART_H), c)
			continue
		var w: int = roundi(float(PART_W) * float(st[0]) / float(st[1]))
		if w > 0:
			draw_rect(Rect2(px, y, w, PART_H), PART_HI if fl > 0 else PART_COL)
