class_name R63Grades
extends RefCounted
## Run 63 G (G1 tally, G2 results card; STORY > R63 GRADES; GG 1 Dec ~22:00: "medals for areas like a tally on top right like what medal you
## have in that area with points ... after boss it should have a cool animation or garphic before next area on time, some stas, grades").
## The rules page: docs/goal63/G_RULES.md (v2: the critic's ten fixes, docs/goal63/CRITIC_G.md); every number: data/ui/r63_grades.json.
## Medals BONE / SILVER / OPAL (gold = parry only), grades C / B / A / S. HOME VALLEY is not graded (no tally there).
## One tree-level watcher (R63Grades.watch(tree), called with the place names: every new game, CONTINUE and JUMP TO path) listens to Events
## (kills, spawns, parries, hits, deaths), reads GameState.boss_results for the four route bosses' ends, keeps each AREA's sheet
## (R62Titles.area_of: the map's areas), draws the tally top right and opens the results card after a route boss and at the Forest's exit.
## Every kill / find / wave / gift pays ONCE PER GAME per key, saved with the score (a quit + CONTINUE that brings foes back pays nothing).
## Hooks for other lanes (no-ops with the row OFF): wave_cleared(room, i, n) (K / W), boss_beat_done(id) (B), found(id), upgrade_found(key)
## (Kit.unlock), chapter_card(tree) (Z). Row OFF = nothing is created, nothing is saved.

const ROW: StringName = R63Scope.ROW_GRADES  ## STORY > R63 GRADES (registered by R63Scope; read through on())
const DATA: String = "res://data/ui/r63_grades.json"
const WATCH_NAME: String = "R63GradesWatch"
const MEDALS: Array[String] = ["BONE", "SILVER", "OPAL"]
const ART: String = "res://art/ui/r63/grades/medal_%s_%d.png"  ## lane A's drawings (8 = the tally's pip, 32 = the card's stamp); stand-ins drawn here
const UNGRADED: Array[String] = ["", "home"]  ## the yard is a lesson place: every lesson is gated, nothing to rush past
## Ramps (dark .. light). OPAL = his eye's cycle (silver-white, cyan, violet, rose); never gold.
const BONE_RAMP: Array[Color] = [Color("4a3b2e"), Color("9c8a6c"), Color("e2d4b2"), Color("fff6e0")]
const SILVER_RAMP: Array[Color] = [Color("363c52"), Color("7a8298"), Color("c2c8d8"), Color("f2f4fa")]
const OPAL_RAMP: Array[Color] = [Color("eef4ff"), Color("8fe8ff"), Color("b89cff"), Color("ffb3d6")]
## GameState.boss_results ids -> the area whose boss it is.
const BOSS_AREAS: Dictionary = {"forest": "deep", "rimefang": "snow", "machine": "wasteland", "eye": "wasteland", "r59_boss": "cairnspire"}
const DEEP_JSON: String = "res://rooms/forest/deep_encounters.json"
const WL_JSON: String = "res://data/wasteland/spawns44.json"
const FOREST_JSON: String = "res://rooms/forest/forest.json"
const WL_GAUNTLETS: String = "res://data/wasteland/r63_gauntlets.json"  ## lane W's W4 (WORLD > R63 WASTELAND): read when it exists and its row is ON

static var save_path: String = "user://r63_grades.cfg"  ## this game's sheets (CONTINUE keeps them; a new game clears them). Tests: user://tests/
static var bests_path: String = "user://r63_bests.cfg"  ## the best sheet per area: kept through a new game (G4). Tests: user://tests/
static var data_path: String = DATA
static var watch_always: bool = false  ## tests: the watcher runs outside a BEGIN run
static var force_on: bool = false  ## tests / probes: the row as ON without F2
static var no_best: bool = false  ## G4: a refight or a travel visit shows its score and writes no best
static var events: Array[String] = []  ## "<area> <what> <points>" per scoring event, newest last (tests, the walk)
static var cards: Array[String] = []  ## every results card opened ("<area>" / "chapter"), in order
static var here: String = ""  ## the area he is in ("" = none / not graded)
static var sheets: Dictionary = {}  ## area id -> its sheet (Dictionary)
static var streak_n: int = 0
static var card_up: Node = null
static var medal_ups: Array[String] = []  ## "<area> <MEDAL>" each time an area's medal climbs (tests, the walk, S's sound)


## The bus for R63Grades' signals (a static class cannot declare one): medal_up(area: String, medal: int) when an area's medal climbs.
class Bus extends RefCounted:
	signal medal_up(area: String, medal: int)


static var bus: Bus = Bus.new()
static var _data: Dictionary = {}
static var _placed: Dictionary = {}  ## area -> [foes, waves, last waves, finds] read from the placement files (cached)
static var _loaded: bool = false
static var _watcher: Node = null
static var _dirty: bool = false


static func on() -> bool:
	if force_on:
		return true
	return R63Scope.grades()


static func data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(data_path):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
		if v is Dictionary:
			_data = v as Dictionary
	return _data


static func pts(key: String) -> int:
	return int((data().get("points", {}) as Dictionary).get(key, 0))


static func num(key: String, fallback: float) -> float:
	return float(data().get(key, fallback))


static func area_data(id: String) -> Dictionary:
	return (data().get("areas", {}) as Dictionary).get(id, {}) as Dictionary


static func graded(id: String) -> bool:
	return not (id in UNGRADED) and not area_data(id).is_empty()


static func has_boss(id: String) -> bool:
	return id in BOSS_AREAS.values()


## The area's sheet (made on first use).
static func sheet(id: String) -> Dictionary:
	_load()
	if not sheets.has(id):
		sheets[id] = {"score": 0, "kills": 0, "hits": 0, "parries": 0, "deaths": 0, "best_streak": 0, "finds": 0, "waves": 0, "clean": 0,
			"upgrades": 0, "time_f": 0, "attempt_f": 0, "boss": false, "done": false, "card": false, "skipped": false, "tainted": false,
			"paid": {}, "seen": {}}
	return sheets[id] as Dictionary


# ------------------------------------------------------------------ the live placement (MAX)
## [foes, waves, last waves, finds] the placement files hold for the area (the Deep's encounters and caches, the Wasteland's spawns). Areas
## whose foes stream in from scenes (the Forest, the Snow) count what really appeared: foes(id) takes the larger of the two.
static func placed(id: String) -> Array[int]:
	if _placed.has(id):
		return _placed[id] as Array[int]
	var out: Array[int] = [0, 0, 0, 0]
	if id == "deep" and FileAccess.file_exists(DEEP_JSON):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DEEP_JSON)) as Dictionary
		for v: Variant in (d.get("encounters", []) as Array):
			var e: Dictionary = v as Dictionary
			var ws: Array = e.get("waves", []) as Array
			for w: Variant in ws:
				out[0] += (w as Array).size()
			if float(e.get("gate_x", -1.0)) >= 0.0:
				out[1] += ws.size()
				out[2] += 1
		out[3] = (d.get("caches", []) as Array).size()
	elif id == "forest" and FileAccess.file_exists(FOREST_JSON):  # the Forest's chunks (rooms/forest/forest.json): each chunk scene's `enemies` list
		var fd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOREST_JSON)) as Dictionary
		for c: Variant in (fd.get("chunks", []) as Array):
			var cp: String = String((c as Dictionary).get("path", "")) if c is Dictionary else ""
			if cp == "" or not ResourceLoader.exists(cp):
				continue
			var ps: PackedScene = load(cp) as PackedScene  # its SceneState (an exported build keeps no .tscn text)
			var st: SceneState = ps.get_state() if ps != null else null
			if st == null or st.get_node_count() == 0:
				continue
			for pi: int in st.get_node_property_count(0):
				if st.get_node_property_name(0, pi) == &"enemies":
					var ev: Variant = st.get_node_property_value(0, pi)
					out[0] += (ev as Array).size() if ev is Array else 0
	elif id == "wasteland" and FileAccess.file_exists(WL_JSON):
		var w2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WL_JSON)) as Dictionary
		out[0] = (w2.get("spawns", []) as Array).size()
		if R63Scope.wasteland() and FileAccess.file_exists(WL_GAUNTLETS):  # W4 (lane W): three gauntlets (waves) and two standing adds on place44
			var g: Variant = JSON.parse_string(FileAccess.get_file_as_string(WL_GAUNTLETS))
			if g is Dictionary:
				var arenas: Variant = (g as Dictionary).get("place44", [])
				var list: Array = (arenas as Dictionary).values() if arenas is Dictionary else (arenas as Array if arenas is Array else [])
				for a: Variant in list:
					var ws: Array = (a as Dictionary).get("waves", []) as Array if a is Dictionary else []
					for w: Variant in ws:
						out[0] += (w as Array).size() if w is Array else 0
					out[1] += ws.size()
					out[2] += 1 if not ws.is_empty() else 0
				var adds: Variant = ((g as Dictionary).get("adds", {}) as Dictionary).get("place44", []) if (g as Dictionary).get("adds", {}) is Dictionary else []
				out[0] += (adds as Array).size() if adds is Array else 0
	_placed[id] = out
	return out


static func foes(id: String) -> int:
	return maxi(placed(id)[0], (sheet(id).get("seen", {}) as Dictionary).size())


static func gifts(id: String) -> Array:
	return area_data(id).get("gifts", []) as Array


## The area's 100 % line: every foe's KILL, every WAVE (+ the last), every FIND, every GIFT, its BOSS (kill + no-hit bonus), TIME. STREAK,
## PARRY and CLEAN are on top.
static func max_of(id: String) -> int:
	if not graded(id):
		return 1
	var p: Array[int] = placed(id)
	var m: int = foes(id) * pts("kill")
	m += maxi(p[1], int(sheet(id).get("waves", 0))) * pts("wave") + p[2] * pts("wave_last")
	m += maxi(p[3], int(sheet(id).get("finds", 0))) * pts("find") + gifts(id).size() * pts("upgrade")
	if has_boss(id):
		m += pts("boss") + pts("boss_nohit")
	m += pts("time")
	return maxi(1, m)


static func ratio(id: String) -> float:
	return float(int(sheet(id).get("score", 0))) / float(max_of(id))


## The share of the area's foes he killed (1.0 with none).
static func kill_share(id: String) -> float:
	var n: int = foes(id)
	return 1.0 if n <= 0 else float(int(sheet(id).get("kills", 0))) / float(n)


static func finds_all(id: String) -> bool:
	return int(sheet(id).get("finds", 0)) >= placed(id)[3]


## 0 BONE, 1 SILVER (ratio >= 60 % and >= 75 % of the foes killed), 2 OPAL (ratio >= 85 %, every find, <= 1 death).
static func medal_of(r: float, share: float, all_finds: bool, deaths: int) -> int:
	var md: Dictionary = data().get("medal", {}) as Dictionary
	if r >= float(md.get("opal", 0.85)) and all_finds and deaths <= int(md.get("opal_deaths", 1)) and share >= float(md.get("kill_share", 0.75)):
		return 2
	if r >= float(md.get("silver", 0.6)) and share >= float(md.get("kill_share", 0.75)):
		return 1
	return 0


static func medal(id: String) -> int:
	return medal_of(ratio(id), kill_share(id), finds_all(id), int(sheet(id).get("deaths", 0)))


## C / B / A follow the medal; S = OPAL at >= 100 % with 0 deaths.
static func grade_of(m: int, r: float, deaths: int) -> String:
	if m == 2 and r >= float((data().get("medal", {}) as Dictionary).get("s", 1.0)) and deaths == 0:
		return "S"
	return String(["C", "B", "A"][clampi(m, 0, 2)])


static func grade(id: String) -> String:
	return grade_of(medal(id), ratio(id), int(sheet(id).get("deaths", 0)))


## Points to the area he is in (or `id`). Never below 0. Logged; the sheet is saved within a second.
static func add(points: int, what: String, id: String = "") -> void:
	var a: String = id if id != "" else here
	if not graded(a):
		return
	var s: Dictionary = sheet(a)
	if bool(s.get("done", false)) and not what.begins_with("time"):
		return  # the area is closed (its card shown): a fight's tail after it pays nothing
	s["score"] = maxi(0, int(s["score"]) + points)
	events.append("%s %s %d" % [a, what, points])
	print("R63G_EV %s %s %d -> %d" % [a, what, points, int(s["score"])])  # one line per scoring event (the walks' logs)
	if events.size() > 400:
		events.remove_at(0)
	_dirty = true
	if _watcher != null and is_instance_valid(_watcher):
		_watcher.call(&"gained", points, what)


static func bump(key: String, by: int = 1, id: String = "") -> void:
	var a: String = id if id != "" else here
	if not graded(a):
		return
	var s: Dictionary = sheet(a)
	s[key] = int(s.get(key, 0)) + by
	_dirty = true


## True the first time `key` is paid in the area this game (and marks it paid).
static func pay_once(key: String, id: String = "") -> bool:
	var a: String = id if id != "" else here
	if not graded(a):
		return false
	var paid: Dictionary = sheet(a)["paid"] as Dictionary
	if paid.has(key):
		return false
	paid[key] = true
	return true


## K / W (W5): a sealed room's wave was cleared (wave_i from 0; the last is waves_n - 1). Once per game per room and wave.
static func wave_cleared(room_id: String, wave_i: int, waves_n: int) -> void:
	if not on() or not graded(here) or not pay_once("wave:%s:%d" % [room_id, wave_i]):
		return
	bump("waves")
	add(pts("wave"), "wave %s %d/%d" % [room_id, wave_i + 1, waves_n])
	if wave_i >= waves_n - 1:
		add(pts("wave_last"), "wave_last %s" % room_id)


## B (B6): the kill beat has ended: the results card opens now.
static func boss_beat_done(boss_id: StringName) -> void:
	if not on() or _watcher == null or not is_instance_valid(_watcher):
		return
	_watcher.call(&"beat_done", boss_id)


## A find (a cache, a secret) picked up: once per id per game.
static func found(find_id: String) -> void:
	if not on() or not pay_once("find:" + find_id):
		return
	bump("finds")
	add(pts("find"), "find %s" % find_id)


## A gift of the area's list (data "gifts": Kit keys) was given: once per game. Tab buys pay nothing (never called for them).
static func upgrade_found(key: String) -> void:
	if not on() or not graded(here) or not (key in gifts(here)) or not pay_once("gift:" + key):
		return
	bump("upgrades")
	add(pts("upgrade"), "gift %s" % key)


## Z: the chapter's end (after the last fight): the chapter's card (every graded area summed).
static func chapter_card(tree: SceneTree) -> R63Card:
	if not on() or tree == null:
		return null
	_load()
	var any: bool = false
	for k: Variant in sheets.keys():
		any = any or graded(String(k))
	if not any:
		return null  # no area of this game was scored (a JUMP TO to the ending, a test): no card, the ending goes on at once
	if graded(here) and _watcher != null and is_instance_valid(_watcher):
		_watcher.call(&"close_area", here)
	var c: R63Card = R63Card.new()
	c.chapter = true
	cards.append("chapter")
	tree.root.add_child(c)
	return c


# ------------------------------------------------------------------ save
static func save() -> void:
	_dirty = false
	var c: ConfigFile = ConfigFile.new()
	for k: Variant in sheets.keys():
		c.set_value("areas", String(k), sheets[k])
	c.save(save_path)


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var c: ConfigFile = ConfigFile.new()
	if c.load(save_path) == OK and c.has_section("areas"):
		for k: String in c.get_section_keys("areas"):
			var v: Variant = c.get_value("areas", k, {})
			if v is Dictionary:
				sheets[k] = v


## The best sheet per area (kept through a new game).
static func bests() -> Dictionary:
	var out: Dictionary = {}
	var c: ConfigFile = ConfigFile.new()
	if c.load(bests_path) == OK and c.has_section("best"):
		for k: String in c.get_section_keys("best"):
			out[k] = c.get_value("best", k, {})
	return out


## A best is written only from a whole story pass of the area: never after SKIP ROOM, TEST MODE, a cheat, a refight or a travel visit.
static func record_best(id: String) -> bool:
	if not graded(id) or no_best:
		return false
	var s: Dictionary = sheet(id)
	if bool(s.get("skipped", false)) or bool(s.get("tainted", false)):
		return false
	var old: Dictionary = bests().get(id, {}) as Dictionary
	if not old.is_empty() and int(old.get("score", 0)) >= int(s.get("score", 0)):
		return false
	var c: ConfigFile = ConfigFile.new()
	c.load(bests_path)
	c.set_value("best", id, {"score": int(s["score"]), "grade": grade(id), "medal": medal(id), "time_f": int(s.get("time_f", 0))})
	c.save(bests_path)
	return true


## The chapter's result (the FINISHED title line, the profile): every graded area's sheet summed, the same gates as an area's.
## {"score", "max", "medal", "grade", "done" (areas finished), "n" (graded areas)}
static func chapter_result() -> Dictionary:
	var score: int = 0
	var mx: int = 0
	var foes_n: int = 0
	var kills: int = 0
	var deaths: int = 0
	var all_finds: bool = true
	var done: int = 0
	_load()
	for k: Variant in sheets.keys():
		var id: String = String(k)
		if not graded(id):
			continue
		var s: Dictionary = sheets[k] as Dictionary
		score += int(s.get("score", 0))
		mx += max_of(id)
		foes_n += foes(id)
		kills += int(s.get("kills", 0))
		deaths += int(s.get("deaths", 0))
		all_finds = all_finds and finds_all(id)
		done += 1 if bool(s.get("done", false)) else 0
	var r: float = float(score) / float(maxi(1, mx))
	var m: int = medal_of(r, 1.0 if foes_n <= 0 else float(kills) / float(foes_n), all_finds, deaths)
	var n: int = 0
	for id: Variant in (data().get("areas", {}) as Dictionary).keys():
		n += 1 if graded(String(id)) else 0
	return {"score": score, "max": mx, "medal": m, "grade": grade_of(m, r, deaths), "done": done, "n": n}


## G3: the medal a map emblem wears: this game's when the area is finished, else the best (with R63 PROFILE ON); -1 = none.
static func map_medal(id: String) -> int:
	if not on() or not graded(id):
		return -1
	_load()
	if sheets.has(id) and bool((sheets[id] as Dictionary).get("done", false)):
		return medal(id)
	var b: Dictionary = bests().get(id, {}) as Dictionary
	if R63Scope.profile() and not b.is_empty():
		return int(b.get("medal", 0))
	return -1


## G3: the map panel's line for the area: "A  8 850" (this game's finished sheet, else BEST and the best), "" = none.
static func map_line(id: String) -> String:
	if map_medal(id) < 0:
		return ""
	if sheets.has(id) and bool((sheets[id] as Dictionary).get("done", false)):
		return "%s  %s" % [grade(id), points_text(int(sheet(id).get("score", 0)))]
	var b: Dictionary = bests().get(id, {}) as Dictionary
	return "BEST %s  %s" % [String(b.get("grade", "C")), points_text(int(b.get("score", 0)))]


## A new game: no sheet (the bests stay); the watcher on.
static func begin(tree: SceneTree) -> void:
	if R63Profile.continuing:  # G4: a FINISHED CONTINUE or a travel goes through a new game's setup: this game's sheets stay
		_load()
		watch(tree)
		return
	sheets.clear()
	streak_n = 0
	here = ""
	no_best = false
	_loaded = true
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	watch(tree)


static func watch(tree: SceneTree) -> void:
	if tree == null or not on() or tree.root.get_node_or_null(NodePath(WATCH_NAME)) != null:
		return
	if _watcher != null and is_instance_valid(_watcher) and not _watcher.is_queued_for_deletion():
		return
	var w: _Watch = _Watch.new()
	w.name = WATCH_NAME
	_watcher = w
	tree.root.add_child.call_deferred(w)


static func reset_for_test() -> void:
	sheets.clear()
	_placed.clear()
	_loaded = false
	_data = {}
	events.clear()
	cards.clear()
	medal_ups.clear()
	card_up = null
	here = ""
	streak_n = 0
	watch_always = false
	force_on = false
	no_best = false
	if _watcher != null and is_instance_valid(_watcher):
		_watcher.free()
	_watcher = null


## "3:12" from ticks.
static func clock(f: int) -> String:
	var s: int = f / 60
	return "%d:%02d" % [s / 60, s % 60]


## "4 600": thousands with a space.
static func points_text(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func ramp(m: int) -> Array[Color]:
	return OPAL_RAMP if m == 2 else (SILVER_RAMP if m == 1 else BONE_RAMP)


static func medal_hit_tex(m: int) -> Texture2D:
	return UiStyle.tex("res://art/ui/r63/grades/medal_%s_32_hit.png" % MEDALS[clampi(m, 0, 2)].to_lower())


## Through UiStyle.tex (a cached reference): a texture loaded in _draw and dropped after it is freed before the frame renders: a white quad.
static func medal_tex(m: int, size: int) -> Texture2D:
	return UiStyle.tex(ART % [MEDALS[clampi(m, 0, 2)].to_lower(), size])


## The 8x8 pip (lane A's drawing, or the hand-pixel stand-in: a round stone, ink edge, a light top-left, the ramp's dark bottom-right;
## OPAL's four quarters in the eye's cycle, turning with `t`).
static func draw_pip(ci: CanvasItem, at: Vector2, m: int, t: int = 0) -> void:
	var tx: Texture2D = medal_tex(m, 8)
	if tx != null:
		ci.draw_texture(tx, at)
		return
	const MASK: Array[String] = ["..####..", ".######.", "########", "########", "########", "########", ".######.", "..####.."]
	var r: Array[Color] = ramp(m)
	for y: int in 8:
		for x: int in 8:
			if MASK[y][x] != "#":
				continue
			var edge: bool = x == 0 or y == 0 or x == 7 or y == 7 or MASK[y][x - 1] != "#" or MASK[y][x + 1] != "#" or MASK[y - 1][x] != "#" or MASK[y + 1][x] != "#"
			var col: Color = UiStyle.INK if edge else r[1]
			if not edge:
				if m == 2:
					col = OPAL_RAMP[(int(x >= 4) + int(y >= 4) * 2 + t / 20) % 4]
				elif x + y <= 4:
					col = r[3]
				elif x + y >= 10:
					col = r[0]
				else:
					col = r[2] if x + y <= 6 else r[1]
			ci.draw_rect(Rect2(at + Vector2(x, y), Vector2(1, 1)), col)


## A 5x7 letter drawn in k x k blocks (the card's big grade: authored pixels, never a scaled font).
const LETTERS: Dictionary = {
	"S": [".###.", "#...#", "#....", ".###.", "....#", "#...#", ".###."],
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
	"C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."]}


static func draw_letter(ci: CanvasItem, at: Vector2, ch: String, k: int, col: Color) -> void:
	var rows: Array = LETTERS.get(ch, []) as Array
	for pass_i: int in 2:
		for y: int in rows.size():
			var row: String = String(rows[y])
			for x: int in row.length():
				if row[x] == "#":
					var off: Vector2 = Vector2(1, 1) if pass_i == 0 else Vector2.ZERO
					ci.draw_rect(Rect2(at + Vector2(x * k, y * k) + off, Vector2(k, k)), UiStyle.INK if pass_i == 0 else col)


## The card's grade: the 5x7 letter in k x k blocks (k 8 = 40 x 56), the top two rows in the ramp's light, the rest its mid (OPAL: the eye's
## cycle turning), a 2 px ink shadow; `step` 1 / 2 / 3 = a third / two thirds / all of its blocks (a 4x4 ordered dither on the block grid).
static func draw_big_letter(ci: CanvasItem, at: Vector2, ch: String, k: int, m: int, t: int, step: int) -> void:
	var rows: Array = LETTERS.get(ch, []) as Array
	var r: Array[Color] = ramp(m)
	var cut: int = step * 16 / 3
	for pass_i: int in 2:
		for y: int in rows.size():
			var row: String = String(rows[y])
			for x: int in row.length():
				if row[x] != "#" or (step < 3 and UiStyle.BAYER4[(y % 4) * 4 + (x % 4)] >= cut):
					continue
				var col: Color = UiStyle.INK
				if pass_i == 1:
					if m == 2:
						col = OPAL_RAMP[(x + y + t / 8) % 4]
					else:
						col = r[3] if y < 2 else r[2]
				var off: Vector2 = Vector2(2, 2) if pass_i == 0 else Vector2.ZERO
				ci.draw_rect(Rect2(at + Vector2(x * k, y * k) + off, Vector2(k, k)), col)
				if pass_i == 1 and m != 2:
					ci.draw_rect(Rect2(at + Vector2(x * k, y * k + k - 1), Vector2(k, 1)), r[1])  # each block's own shade line: the letter reads as cut stone


## The tally's 14 px pip: lane A's medal_<m>_14.png, else a round stone drawn here in the medal's ramp (OPAL: four quarters turning).
static func draw_pip14(ci: CanvasItem, at: Vector2, m: int, t: int) -> void:
	var tx: Texture2D = medal_tex(m, 14)
	if tx != null:
		ci.draw_texture(tx, at)
		return
	var r: Array[Color] = ramp(m)
	var c: Vector2 = Vector2(6.5, 6.5)
	for y: int in 14:
		for x: int in 14:
			var d: float = Vector2(x, y).distance_to(c)
			if d > 7.0:
				continue
			var col: Color = UiStyle.INK
			if d <= 5.9:
				if m == 2:
					col = OPAL_RAMP[(int(x >= 7) + int(y >= 7) * 2 + t / 20) % 4]
				elif x + y <= 8:
					col = r[3]
				elif x + y >= 17:
					col = r[0]
				else:
					col = r[2] if x + y <= 12 else r[1]
				if d > 4.9 and m != 2:
					col = r[1] if x + y <= 13 else r[0]
			ci.draw_rect(Rect2(at + Vector2(x, y), Vector2(1, 1)), col)


## The 32 px stamp (lane A's drawing, or a ring in the medal's ramp drawn in whole pixels).
static func draw_stamp(ci: CanvasItem, at: Vector2, m: int, t: int) -> void:
	var tx: Texture2D = medal_tex(m, 32)
	if tx != null:
		ci.draw_texture(tx, at)
		return
	var r: Array[Color] = ramp(m)
	var c: Vector2 = Vector2(15.5, 15.5)
	for y: int in 32:
		for x: int in 32:
			var d: float = Vector2(x, y).distance_to(c)
			if d > 15.6:
				continue
			var col: Color = UiStyle.INK
			if d <= 14.6:
				col = r[2] if d >= 12.0 else r[1]
				if d < 12.0 and (x + y) < 26:
					col = r[2] if m != 2 else OPAL_RAMP[(int(x >= 16) + int(y >= 16) * 2 + t / 12) % 4]
				elif d < 12.0 and m == 2:
					col = OPAL_RAMP[(int(x >= 16) + int(y >= 16) * 2 + t / 12 + 2) % 4]
				if d >= 12.0 and (x + y) > 34:
					col = r[0]
				if d >= 11.0 and d < 12.0:
					col = UiStyle.INK
			ci.draw_rect(Rect2(at + Vector2(x, y), Vector2(1, 1)), col)


# ------------------------------------------------------------------ the watcher
class _Watch extends Node:
	var _scene_id: int = 0
	var _since_kill: int = 100000
	var _fight: bool = false
	var _fight_idle: int = 0
	var _fight_kills: int = 0
	var _fight_hurt: int = 0
	var _fight_parries: int = 0
	var _boss_on: bool = false
	var _boss_hits: int = 0
	var _boss_parries: int = 0
	var _results_seen: Dictionary = {}
	var _card_wait: int = -1
	var _card_area: String = ""
	var _scene_path: String = ""
	var _occ: Dictionary = {}  ## spawn spot -> times a foe appeared there in this scene instance (wave 2 at wave 1's spot is a new key)
	var _save_f: int = 0
	var tally: _Tally = null

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		Events.enemy_died.connect(_on_kill)
		Events.enemy_spawned.connect(_on_spawn)
		Events.parried.connect(_on_parry)
		Events.hero_hurt.connect(_on_hurt)
		Events.hero_died.connect(_on_died)
		Events.hit_landed.connect(_on_hit)
		Events.boss_defeated.connect(_on_boss_defeated)
		_results_seen = GameState.boss_results.duplicate()  # CONTINUE: the bosses already met never pay again
		tally = _Tally.new()
		add_child(tally)
		var fe: String = OS.get_environment("CALAMITY_R63G_FIGHTER")  # a probe of the rules only (tools/r63g): never set in a player's game
		_fighter = fe != "" and fe != "0"
		_fighter_px = 140.0 if fe == "1" else maxf(60.0, fe.to_float())

	## The "fight everything" probe (env CALAMITY_R63G_FIGHTER=1 under a walk bot that does not fight): every foe that comes within 140 px of
	## him dies through its own die() (Events.enemy_died), so the walk's path is scored as a fighter's. Off in every real game.
	var _fighter: bool = false
	var _fighter_px: float = 140.0  ## the probe's reach (env value: "1" = 140 px, a number = that many px)

	func _fighter_tick() -> void:
		var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
		if h == null:
			return
		for e: Node in get_tree().get_nodes_in_group(&"enemies"):
			if e is IchorEnemy and not (e as IchorEnemy).dead and (e as Node2D).is_visible_in_tree() and (e as Node2D).global_position.distance_to(h.global_position) <= _fighter_px:
				var hp: Health = (e as IchorEnemy).health
				hp.take(hp.hp)
				(e as IchorEnemy).die()

	func _exit_tree() -> void:
		if R63Grades._watcher == self:
			R63Grades._watcher = null

	func _physics_process(_d: float) -> void:
		if not R63Grades.on() or (not Chain.active and not Story.active and not R63Grades.watch_always):
			R63Grades.save()
			queue_free()
			return
		_read_skips()  # before a scene change moves `here`: the skip belongs to the area he skipped in
		var cs: Node = get_tree().current_scene
		if cs != null and cs.get_instance_id() != _scene_id:
			_scene_id = cs.get_instance_id()
			_scene_path = cs.scene_file_path
			_occ.clear()
			_enter(R62Titles.area_of(_scene_path))
		_read_bosses()
		if _card_wait > 0:
			_card_wait -= 1
			if _card_wait == 0:
				_open_card(_card_area)
		_save_f += 1
		if R63Grades._dirty and _save_f >= 60:
			_save_f = 0
			R63Grades.save()
		if get_tree().paused or not R63Grades.graded(R63Grades.here):
			return
		var s: Dictionary = R63Grades.sheet(R63Grades.here)
		s["time_f"] = int(s["time_f"]) + 1
		s["attempt_f"] = int(s.get("attempt_f", 0)) + 1
		if _fighter and _save_f % 6 == 0:
			_fighter_tick()
		if Loadout.test_mode or F2Tunables.get_b(CheatsPage.GOD, false) or F2Tunables.get_f(CheatsPage.DAMAGE_X, 1.0) > 1.0:
			s["tainted"] = true  # TEST MODE or a cheat: the score shows, no best is written
		var boss_now: bool = not get_tree().get_nodes_in_group(&"bosses").is_empty()
		if boss_now and not _boss_on:
			_boss_on = true
			_boss_hits = 0
			_boss_parries = 0
		_since_kill += 1
		if _since_kill > int(R63Grades.num("streak_f", 180.0)):
			R63Grades.streak_n = 0
		if _fight:
			_fight_idle += 1
			if _fight_idle >= int(R63Grades.num("fight_idle_f", 180.0)):
				_end_fight()

	## A scene of another area: the last one closes (its time, its best; the Forest's card at its exit), this one opens.
	func _enter(id: String) -> void:
		if id == R63Grades.here:
			return
		var was: String = R63Grades.here
		_end_fight()
		if R63Grades.graded(was):
			close_area(was)
			if not R63Grades.has_boss(was) and not bool(R63Grades.sheet(was).get("card", false)) and R63Grades.graded(id) and not R63Grades.no_best:  # a travel visit (G4) leaves without a card
				_open_card(was)  # no boss there: its card at the exit, before the next area's title (the title waits while the world is paused)
		R63Grades.here = id
		R63Grades.streak_n = 0
		_boss_on = false
		if R63Grades.graded(id):
			R63Grades.sheet(id)["attempt_f"] = 0
		R63Grades._dirty = true

	## The area is done: TIME pays (500 at or under PAR, down to 0 at 2 x PAR) only when >= 75 % of its foes died; a boss-only area times the
	## winning attempt. Its best is written (a story pass only). Once.
	func close_area(id: String) -> void:
		var s: Dictionary = R63Grades.sheet(id)
		if bool(s.get("done", false)):
			return
		s["done"] = true
		var par_f: float = float(R63Grades.area_data(id).get("par_s", 600)) * 60.0
		var boss_only: bool = R63Grades.foes(id) == 0
		var t: float = float(int(s.get("attempt_f" if boss_only else "time_f", 0)))
		if R63Grades.kill_share(id) >= float((R63Grades.data().get("medal", {}) as Dictionary).get("kill_share", 0.75)):
			var bonus: int = roundi(float(R63Grades.pts("time")) * clampf(2.0 - t / par_f, 0.0, 1.0))
			if bonus > 0:
				R63Grades.add(bonus, "time %s" % R63Grades.clock(int(t)), id)
		var prev: Dictionary = R63Grades.bests().get(id, {}) as Dictionary
		s["prev_best"] = int(prev.get("score", -1))  # the card: NEW BEST, or the best to beat
		s["new_best"] = R63Grades.record_best(id) and not prev.is_empty()
		R63Grades.save()

	func gained(points: int, _what: String) -> void:
		if tally != null:
			tally.pop(points)

	func _start_fight() -> void:
		if not _fight:
			_fight = true
			_fight_kills = 0
			_fight_hurt = 0
			_fight_parries = 0
		_fight_idle = 0

	## A fight ends after fight_idle_f quiet ticks: CLEAN (on top) when every foe near him is dead and he took no hit.
	func _end_fight() -> void:
		if not _fight:
			return
		_fight = false
		if _fight_kills < 1 or _fight_hurt > 0 or _boss_on:
			return
		var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
		if h != null:
			for e: Node in get_tree().get_nodes_in_group(&"enemies"):
				if e is IchorEnemy and not (e as IchorEnemy).dead and (e as Node2D).global_position.distance_to(h.global_position) <= 320.0:
					return
		R63Grades.bump("clean")
		R63Grades.add(R63Grades.pts("clean"), "clean %d" % _fight_kills)
		if tally != null:
			tally.clean()

	## The spawn key: the scene, the spot (8 px), and how many foes were KILLED at that spot before in this scene instance. A standing foe the
	## stream puts down and places again (not killed) keeps its key; the next wave's foe at a killed one's spot is a new key; a quit + CONTINUE
	## (a new scene instance) starts the count again, so a foe brought back meets its paid key.
	func _key_for(e: Node2D) -> String:
		for mk: StringName in [&"forest_key", &"snow_key", &"wl_key"]:  # the places' own stable keys ("s2:1", "<chunk>:<id>"): the stream and CONTINUE meet them again
			if e.has_meta(mk):
				return "%s:%s" % [_scene_path.get_file().get_basename(), String(e.get_meta(mk))]
		var spot: String = "%s:%d,%d" % [_scene_path.get_file().get_basename(), roundi(e.global_position.x / 8.0), roundi(e.global_position.y / 8.0)]
		e.set_meta(&"r63_spot", spot)
		return "%s#%d" % [spot, int(_occ.get(spot, 0))]

	func _on_spawn(e: Node2D) -> void:
		var a: String = R63Grades.here
		if not R63Grades.graded(a) or e == null or e.has_meta(&"r63_key"):
			return
		var k: String = _key_for(e)
		e.set_meta(&"r63_key", k)
		(R63Grades.sheet(a)["seen"] as Dictionary)[k] = true

	func _on_hit(attacker: Node, victim: Node, _pos: Vector2, _dmg: int) -> void:
		if attacker != null and attacker.is_in_group(&"hero") and victim != null and victim.is_in_group(&"enemies"):
			_start_fight()

	func _on_kill(e: Node2D, _pos: Vector2, _ichor: int) -> void:
		var a: String = R63Grades.here
		if not R63Grades.graded(a):
			return
		_start_fight()
		_fight_kills += 1
		var k: String = ""
		if e != null:
			if not e.has_meta(&"r63_key"):
				_on_spawn(e)  # a foe that never announced itself: keyed where it died
			k = String(e.get_meta(&"r63_key", ""))
			var spot: String = String(e.get_meta(&"r63_spot", ""))
			if spot != "":
				_occ[spot] = int(_occ.get(spot, 0)) + 1  # the next foe at this spot (a wave) is a new key
		if k == "":
			k = "anon#%d" % int(R63Grades.sheet(a).get("kills", 0))
		if not R63Grades.pay_once("kill:" + k):
			return  # a foe brought back (a quit + CONTINUE, a lantern): no pay, no streak
		R63Grades.bump("kills")
		R63Grades.add(R63Grades.pts("kill"), "kill")
		if _since_kill <= int(R63Grades.num("streak_f", 180.0)):
			R63Grades.streak_n += 1
		else:
			R63Grades.streak_n = 1
		_since_kill = 0
		var s: Dictionary = R63Grades.sheet(a)
		s["best_streak"] = maxi(int(s.get("best_streak", 0)), R63Grades.streak_n)
		if R63Grades.streak_n >= 2:
			R63Grades.add(mini(R63Grades.pts("streak_step") * (R63Grades.streak_n - 1), R63Grades.pts("streak_cap")), "streak %d" % R63Grades.streak_n)

	## PARRY (on top): at most parry_cap a fight and parry_cap a boss attempt.
	func _on_parry(_victim: Node, _hit: HitInfo, perfect: bool) -> void:
		if not R63Grades.graded(R63Grades.here):
			return
		R63Grades.bump("parries")
		var cap: int = R63Grades.pts("parry_cap")
		if _boss_on:
			if _boss_parries >= cap:
				return
			_boss_parries += 1
		else:
			_start_fight()
			if _fight_parries >= cap:
				return
			_fight_parries += 1
		R63Grades.add(R63Grades.pts("parry") + (R63Grades.pts("parry_perfect") if perfect else 0), "parry")

	func _on_hurt(_pos: Vector2, _dmg: int) -> void:
		if not R63Grades.graded(R63Grades.here):
			return
		R63Grades.bump("hits")
		R63Grades.streak_n = 0
		_boss_hits += 1
		if _fight or not get_tree().get_nodes_in_group(&"enemies").is_empty():
			_start_fight()
			_fight_hurt += 1

	## DEATH: -100; nothing is rolled back (a foe paid stays paid). A boss's attempt starts again.
	func _on_died(_pos: Vector2) -> void:
		if not R63Grades.graded(R63Grades.here):
			return
		R63Grades.bump("deaths")
		_fight = false
		R63Grades.streak_n = 0
		_boss_hits = 0
		_boss_parries = 0
		R63Grades.sheet(R63Grades.here)["attempt_f"] = 0
		R63Grades.add(R63Grades.pts("death"), "death")

	## The four route bosses all record their end in GameState.boss_results (the serpent and Rimefang through Events.boss_defeated, the
	## machine in r57_arena, the Headmaster in r59_route): a new "killed" pays BOSS (+ the no-hit bonus: boss_nohit less boss_hit_cost a hit);
	## "skipped" (SKIP ROOM) marks the area: no best.
	func _read_bosses() -> void:
		if GameState.boss_results.size() == _results_seen.size():
			return
		for k: Variant in GameState.boss_results.keys():
			if _results_seen.has(k):
				continue
			var res: StringName = StringName(GameState.boss_results[k])
			_results_seen[k] = res
			_boss_end(String(k), res)

	## Rimefang's current fight (RimefangR46 / R49) is not in GameState.R59_SCRIPTS, so its end never reaches boss_results: Events.boss_defeated
	## is read too (the boss id from its script's name). Either source pays once (the "boss:<id>" key).
	## Esc > SKIP ROOM anywhere in an area (R61Skip.log grows with anything but a refusal): that area writes no best (the critic's 9).
	var _skips_seen: int = -1

	func _read_skips() -> void:
		var n: int = R61Skip.log.size()
		if _skips_seen < 0:
			_skips_seen = n
			return
		if n <= _skips_seen:
			_skips_seen = n  # a test cleared the log
			return
		for i: int in range(_skips_seen, n):
			if R61Skip.log[i] != "refused" and R63Grades.graded(R63Grades.here):
				R63Grades.sheet(R63Grades.here)["skipped"] = true
				print("R63G skip in %s: no best for it this game" % R63Grades.here)
		_skips_seen = n

	func _on_boss_defeated(boss: Node, result: StringName) -> void:
		var bid: StringName = _boss_id(boss)
		if bid == &"" or bid == &"desire":
			return
		_boss_end(String(bid), &"killed" if result == &"defeated" else result)

	## The GameState.boss_results id of a boss node: its `boss_id`, else its script's file (R59_SCRIPTS, then the name's start).
	static func _boss_id(boss: Node) -> StringName:
		if boss == null:
			return &""
		var v: Variant = boss.get(&"boss_id")
		if v != null and (v is String or v is StringName) and StringName(v) != &"":
			return StringName(v)
		var sc: Script = boss.get_script() as Script
		while sc != null:
			var f: String = sc.resource_path.get_file()
			if GameState.R59_SCRIPTS.has(f):
				return StringName(GameState.R59_SCRIPTS[f])
			if f.begins_with("rimefang"):
				return &"rimefang"
			if f.begins_with("desire"):
				return &"desire"
			if f.begins_with("r59_boss") or f.begins_with("headmaster"):
				return &"r59_boss"
			sc = sc.get_base_script()
		return &""

	func _boss_end(k: String, res: StringName) -> void:
		var id: String = String(R63Grades.BOSS_AREAS.get(k, ""))
		if not R63Grades.graded(id) or id != R63Grades.here:
			return  # a boss's end counts where its fight is (a JUMP TO, a test or a record written from elsewhere opens no card, pays nothing)
		var s: Dictionary = R63Grades.sheet(id)
		if res == &"skipped":
			s["skipped"] = true
			return
		if bool(s.get("boss", false)) or not R63Grades.pay_once("boss:" + k, id):
			return
		s["boss"] = true
		R63Grades.add(R63Grades.pts("boss"), "boss %s" % k, id)
		var nh: int = maxi(0, R63Grades.pts("boss_nohit") - R63Grades.pts("boss_hit_cost") * _boss_hits)
		if nh > 0:
			R63Grades.add(nh, "boss hits %d" % _boss_hits, id)
		_boss_on = false
		if id == "cairnspire" and R63Scope.last_fight():
			print("R63_CARD_SKIP cairnspire (R63 LAST FIGHT ON: the door follows; the chapter's card at the end)")
			return  # Z's last fight follows the Headmaster: the chapter's card at the end says it all
		_card_area = id
		_card_wait = int(R63Grades.num("card_wait_beat_f" if R63Scope.boss_fs() or R63Scope.boss_wh() else "card_wait_f", 90.0))

	func beat_done(_bid: StringName) -> void:
		if _card_wait > 0:
			_card_wait = 1

	func _open_card(id: String) -> void:
		_card_wait = -1
		if id == "" or not R63Grades.graded(id):
			return
		var s: Dictionary = R63Grades.sheet(id)
		if bool(s.get("card", false)):
			return
		s["card"] = true
		close_area(id)
		var c: R63Card = R63Card.new()
		c.area = id
		R63Grades.cards.append(id)
		get_tree().root.add_child(c)


## The tally, top right: the medal so far (A's 14 px pip), its NAME and the points; a +N rises under it for 30 ticks. The lead (03:40, GG: "find
## more ways to encorage players"): a STREAK plate beside it while a streak lives (x2, x3 ...), fading out by dither when it breaks; NO HIT +100
## under it when a fight ends clean; a MEDAL UP moment when the area's medal climbs (the pip's flash ring, the name blinking, R63G_MEDAL_UP in the
## log and R63Grades.medal_up for a sound). Hidden under a big title, a card, the pause and in an area with no grade. Layer 45: under the
## titles (56), the goal plate (46) and the menus.
class _Tally extends CanvasLayer:
	const X_RIGHT: int = 634
	const Y_TOP: int = 4
	const STREAK_FADE_F: int = 18
	const CLEAN_F: int = 70
	const MEDAL_UP_F: int = 48
	var _c: Control = null
	var _t: int = 0
	var _pop: int = 0
	var _pop_f: int = 0
	var _streak_shown: int = 0  ## the streak on the plate (kept while it fades)
	var _streak_fade: int = 0  ## ticks of the fade left (0 = full or gone)
	var _clean_f: int = 0
	var _medal_seen: int = -1
	var _area_seen: String = ""
	var _medal_up_f: int = 0

	func _ready() -> void:
		layer = 45
		name = "R63Tally"
		process_mode = Node.PROCESS_MODE_ALWAYS
		_c = Control.new()
		_c.size = Vector2(640.0, 360.0)
		_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_c.draw.connect(_draw_tally)
		add_child(_c)

	func pop(points: int) -> void:
		_pop = points if _pop_f <= 0 else _pop + points
		_pop_f = 30

	## A fight ended clean (R63Grades._Watch._end_fight): NO HIT +100 under the tally.
	func clean() -> void:
		_clean_f = CLEAN_F

	func shown() -> bool:
		var a: String = R63Grades.here
		if not R63Grades.on() or not R63Grades.graded(a) or get_tree().paused:
			return false
		if R62Titles.up() or (R63Grades.card_up != null and is_instance_valid(R63Grades.card_up)):
			return false
		return true

	func _process(_d: float) -> void:
		_t += 1
		var live: bool = not get_tree().paused
		if _pop_f > 0 and live:
			_pop_f -= 1
		if _clean_f > 0 and live:
			_clean_f -= 1
		if _medal_up_f > 0 and live:
			_medal_up_f -= 1
		# the streak plate: up while >= 2, a fade when it breaks
		var n: int = R63Grades.streak_n
		if n >= 2:
			_streak_shown = n
			_streak_fade = 0
		elif _streak_shown >= 2 and _streak_fade == 0:
			_streak_fade = STREAK_FADE_F
		if _streak_fade > 0 and live:
			_streak_fade -= 1
			if _streak_fade == 0:
				_streak_shown = 0
		# the medal climbs: the moment
		var a: String = R63Grades.here
		if R63Grades.graded(a):
			var m: int = R63Grades.medal(a)
			if a != _area_seen:
				_area_seen = a
				_medal_seen = m
			elif m > _medal_seen:  # only a medal higher than any shown this visit (an area whose foes appear as he goes can dip and climb back)
				_medal_seen = m
				_medal_up_f = MEDAL_UP_F
				R63Grades.medal_ups.append("%s %s" % [a, R63Grades.MEDALS[m]])
				print("R63G_MEDAL_UP %s %s" % [a, R63Grades.MEDALS[m]])
				R63Grades.bus.medal_up.emit(a, m)
		visible = shown()
		if visible:
			_c.queue_redraw()

	func _draw_tally() -> void:
		var a: String = R63Grades.here
		var s: Dictionary = R63Grades.sheet(a)
		var txt: String = R63Grades.points_text(int(s.get("score", 0)))
		var m: int = R63Grades.medal(a)
		var name_w: String = R63Grades.MEDALS[m]  # the lead (03:05): "what medal you have in that area" in words: BONE 1 700
		var w: int = UiStyle.width(txt)
		var nw: int = UiStyle.width(name_w)
		var x0: int = X_RIGHT - w - nw - 8 - 18  # the pip, the name, the points
		var pr: Rect2 = Rect2(x0 - 4, Y_TOP - 2, X_RIGHT - x0 + 6, 18)  # its own plate: the HUD's plate_9s has gold rivets (gold = parry only)
		_plate(pr, R63Grades.ramp(m)[2] if _medal_up_f > 0 and (_medal_up_f / 4) % 2 == 0 else UiStyle.CLOTH)
		R63Grades.draw_pip14(_c, Vector2(x0, Y_TOP), m, _t)
		if _medal_up_f > MEDAL_UP_F - 12:  # the pip's burst: a square ring flying out 2 px a tick
			var g: int = 2 + (MEDAL_UP_F - _medal_up_f) * 2
			var rc: Color = R63Grades.ramp(m)[3]
			var c0: Vector2 = Vector2(x0, Y_TOP)
			_c.draw_rect(Rect2(c0 - Vector2(g, g), Vector2(14 + g * 2, 1)), rc)
			_c.draw_rect(Rect2(c0 + Vector2(-g, 13 + g), Vector2(14 + g * 2, 1)), rc)
			_c.draw_rect(Rect2(c0 - Vector2(g, g), Vector2(1, 14 + g * 2)), rc)
			_c.draw_rect(Rect2(c0 + Vector2(13 + g, -g), Vector2(1, 14 + g * 2)), rc)
		var mc: Color = R63Grades.ramp(m)[2] if m != 2 else R63Grades.OPAL_RAMP[(_t / 20) % 4]
		if _medal_up_f > 0 and (_medal_up_f / 6) % 2 == 0:
			mc = UiStyle.CREAM
		UiStyle.text(_c, Vector2(x0 + 18, Y_TOP + 3), name_w, mc)
		UiStyle.text(_c, Vector2(X_RIGHT - w - 1, Y_TOP + 3), txt, UiStyle.CREAM)
		# under the tally, one line at a time (nothing stacks): NO HIT +100 wins over a +N
		if _clean_f > 0:
			if _clean_f < CLEAN_F - 20 or (_clean_f / 4) % 2 == 0:
				UiStyle.text_right(_c, Vector2(X_RIGHT - 1, Y_TOP + 19), "NO HIT +%d" % R63Grades.pts("clean"), R63Grades.ramp(m)[3] if m != 2 else UiStyle.CREAM)
		elif _pop_f > 0 and _pop != 0:
			var rise: int = (30 - _pop_f) / 6
			var pt: String = ("+" if _pop > 0 else "") + R63Grades.points_text(_pop)
			UiStyle.text_right(_c, Vector2(X_RIGHT - 1, Y_TOP + 19 - rise), pt, UiStyle.SOFT if _pop > 0 else UiStyle.WARN)
		# the streak plate, left of the tally: x3 (its own plate), dithered out when it breaks
		if _streak_shown >= 2:
			var st: String = "x%d" % _streak_shown
			var sw: int = UiStyle.width(st)
			var sr: Rect2 = Rect2(pr.position.x - sw - 14, Y_TOP - 2, sw + 10, 18)
			_plate(sr, UiStyle.CLOTH)
			var hot: Color = R63Grades.ramp(m)[3] if _streak_shown >= 4 else UiStyle.CREAM
			UiStyle.text(_c, Vector2(sr.position.x + 5, Y_TOP + 3), st, hot)
			if _streak_fade > 0:
				UiStyle.dither_rect(_c, sr, UiStyle.INK, 16 - (_streak_fade * 16) / STREAK_FADE_F)

	func _plate(r: Rect2, edge: Color) -> void:
		_c.draw_rect(r, UiStyle.INK)
		_c.draw_rect(r.grow(-1.0), edge)
		_c.draw_rect(r.grow(-2.0), UiStyle.NIGHT)
