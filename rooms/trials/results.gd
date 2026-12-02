class_name TrialsResults
extends Node2D
## Run 22 lane C: the Trials' results card, after the last room: names and numbers only (ROOMS, TIME, KILLS, ICHOR, LEVEL, DEATHS), then any
## key goes back to the title (`Trials.back_to_title`). The numbers are Trials.stats, filled by the rooms (kills and Ichor from
## Events.enemy_died, deaths from Events.hero_died, the level from lane B's Loadout.level()).

const GUARD_F: int = 36  ## ticks before a key leaves the card (the press that ended the last blow is not the press that leaves)
const AUTO_F: int = 600  ## ticks (10 s) before the card goes back on its own (bots, a walk-away)
const PANEL: Rect2 = Rect2(170, 46, 300, 268)  ## Run 23 lead: 32 px taller for the BEST lines (was 62, 236)
const BEST_PATH: String = "user://trials_best.cfg"  ## Run 23 lead: the best time (a whole run) and the most kills, kept between runs
const NIGHT: Color = Color("100d18")

var f: int = 0
var left: bool = false
var rows: Array[Array] = []  ## [label, value] as drawn (tests read them)
var _face: _Face = null
var best: Dictionary = {}  ## Run 23 lead: record_best()'s answer for this run (the old bests and what was beaten)
static var best_path: String = BEST_PATH  ## tests point this at a temp file (never GG's folder)


func _ready() -> void:
	var bg: CanvasLayer = CanvasLayer.new()
	bg.layer = -100
	var rect: ColorRect = ColorRect.new()
	rect.color = NIGHT
	rect.size = Vector2(640, 360)
	bg.add_child(rect)
	add_child(bg)
	var ui: CanvasLayer = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	best = record_best(Trials.stats, best_path)
	rows = build_rows(Trials.stats, best)
	_face = _Face.new()
	_face.card = self
	_face.size = Vector2(640, 360)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ui.add_child(_face)


## The card's rows from the run's stats. Time as M:SS; numbers as they are.
static func build_rows(s: Dictionary, b: Dictionary = {}) -> Array[Array]:
	var t: int = int(roundf(float(s.get("time_s", 0.0))))
	var out: Array[Array] = []
	out.append(["ROOMS", "%d / %d" % [int(s.get("rooms", 0)), Trials.room_count()]])
	out.append(["TIME", "%d:%02d" % [t / 60, t % 60], _best_line(b, "time")])
	out.append(["KILLS", str(int(s.get("kills", 0))), _best_line(b, "kills")])
	out.append(["ICHOR", str(int(s.get("ichor", 0)))])
	var lv_now: int = int(s.get("level", Trials.level_now()))
	var lv_start: int = int(s.get("level_start", lv_now))
	var lv_next: String = ""  # Run 22 B (the lead): where the run took him (start -> end) and what the next level gives (names and numbers only)
	if Loadout.levels_on():
		lv_next = "TOP LEVEL" if lv_now >= Levels.max_level() else "NEXT  " + Levels.card(lv_now + 1, Loadout.ring2_on())
	out.append(["LEVEL", ("%d -> %d" % [lv_start, lv_now]) if lv_start != lv_now else str(lv_now), lv_next])
	out.append(["DEATHS", str(int(s.get("deaths", 0)))])
	return out


## Run 23 lead: the small line under TIME / KILLS: "NEW BEST" (lit) when this run beat the old one, else "BEST n". Empty with no record yet.
static func _best_line(b: Dictionary, key: String) -> String:
	if b.is_empty():
		return ""
	if bool(b.get(key + "_beaten", false)):
		var was: int = int(b.get("old_" + key, -1))
		if was < 0:
			return "NEW BEST"
		return "NEW BEST  (WAS %s)" % (_mmss(was) if key == "time" else str(was))
	var keep: int = int(b.get("old_" + key, -1))
	if keep < 0:
		return ""
	return "BEST  " + (_mmss(keep) if key == "time" else str(keep))


static func _mmss(sec: int) -> String:
	return "%d:%02d" % [sec / 60, sec % 60]


## Run 23 lead: compares this run with the kept bests, saves the better ones, and answers what was beaten. The time counts only for a whole run
## (every room cleared); the kills for any run. A first record counts as beaten (lit), with no "was".
static func record_best(s: Dictionary, path: String) -> Dictionary:
	var cfg: ConfigFile = ConfigFile.new()
	var _err: Error = cfg.load(path)  # a missing file is a first run
	var old_time: int = int(cfg.get_value("best", "time_s", -1))
	var old_kills: int = int(cfg.get_value("best", "kills", -1))
	var t: int = int(roundf(float(s.get("time_s", 0.0))))
	var kills: int = int(s.get("kills", 0))
	var whole: bool = int(s.get("rooms", 0)) >= Trials.room_count()
	var out: Dictionary = {"old_time": old_time, "old_kills": old_kills, "time_beaten": false, "kills_beaten": false}
	if whole and t > 0 and (old_time < 0 or t < old_time):
		out["time_beaten"] = true
		cfg.set_value("best", "time_s", t)
	if kills > 0 and (old_kills < 0 or kills > old_kills):
		out["kills_beaten"] = true
		cfg.set_value("best", "kills", kills)
	if bool(out["time_beaten"]) or bool(out["kills_beaten"]):
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var _e2: Error = cfg.save(path)
	return out


func _physics_process(_d: float) -> void:
	f += 1
	if f % 6 == 0 and _face != null:
		_face.queue_redraw()
	if f >= AUTO_F:
		dismiss()


func _input(event: InputEvent) -> void:
	if f < GUARD_F or left:
		return
	var key: InputEventKey = event as InputEventKey
	var go: bool = (key != null and key.pressed and not key.echo) or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed)
	if go:
		dismiss()


## Back to the title (also the test seam).
func dismiss() -> void:
	if left:
		return
	left = true
	Trials.back_to_title(get_tree())


class _Face extends Control:
	var card: TrialsResults = null

	func _draw() -> void:
		if card == null:
			return
		var r: Rect2 = TrialsResults.PANEL
		UiStyle.panel(self, r)
		# Run 23 lead (the critic: "the title drawn across the top edge"): the header sits inside the frame's inner border, its rule stops short of it
		UiStyle.header(self, Vector2(r.position.x + 20.0, r.position.y + 16.0), "THE TRIALS", int(r.size.x) - 40)
		var lit: Color = EyeTrail.opal_at(card.f)[1] as Color  # a beaten best glows in the eye's opal (never gold)
		var y: float = r.position.y + 46.0
		for row: Array in card.rows:
			UiStyle.text(self, Vector2(r.position.x + 44.0, y), String(row[0]), UiStyle.SOFT)
			var sub: String = String(row[2]) if row.size() > 2 else ""
			UiStyle.text_right(self, Vector2(r.end.x - 44.0, y), String(row[1]), lit if sub.begins_with("NEW BEST") else UiStyle.CREAM)
			if sub != "":  # a small line under the row (the LEVEL row's next bonus, Run 23: the BEST lines)
				UiStyle.text(self, Vector2(r.position.x + 44.0, y + 11.0), sub, lit if sub.begins_with("NEW BEST") else UiStyle.DIM, false)
				y += 11.0
			draw_rect(Rect2(r.position.x + 44.0, y + 14.0, r.size.x - 88.0, 1.0), UiStyle.CLOTH)
			y += 23.0
		if card.f >= TrialsResults.GUARD_F:  # Run 23 lead (the critic saw no key line: it blinked fully off): always shown, it pulses dim / soft
			UiStyle.text_mid(self, Vector2(r.get_center().x, r.end.y - 22.0), "PRESS ANY KEY", UiStyle.SOFT if (card.f / 30) % 2 == 0 else UiStyle.DIM)
