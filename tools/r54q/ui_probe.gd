extends Node
## Run 54 lane Q: the UI probe (filled from the lead's stub). Opens every screen with REAL key events (Esc, Tab, F2 through Input.parse_input_event; this
## node runs with PROCESS_MODE_ALWAYS, so a paused tree never stops it), saves a still per screen at 1x and 3x under --out=<dir>, and measures each:
##   text    every visible Label / Button / RichTextLabel / LineEdit: font size (native px; POLISH.md: body >= 6), the font file, clipped (its text is wider
##           than its box with no wrap, or its box leaves the 640 x 360 screen), contrast (WCAG ratio of its font colour against the most common other colour
##           in its box on the 1x still; 4.5:1 text, 3:1 for 12 px and up);
##   boxes   overlaps: two visible plates (Panel, PanelContainer, NinePatchRect, ColorRect, TextureRect, >= 8 x 8, not one inside the other, not siblings)
##           that cross by more than 16 px2 (GG 18 Nov: "dialog Q overlap");
##   reach   every visible button: keyboard (focus_mode != NONE) and mouse (mouse_filter != IGNORE);
##   latency frames from the key press to the screen's first new control, and from the closing press to its last one gone (< 0.1 s = 6 frames);
##   prompts every text that names DASH / GRAPPLE / PARRY carries the real key (SHIFT / E / F);
##   style   the fonts and the plate styles in use per screen.
## Text drawn in code (draw_string: the HUD's key lines, StoryLines) is outside the control tree: the stills are its record (the audit reads them by eye).
## --rows=off,on (default): every screen once with WORLD > R54 UI OFF, once ON (stills <screen>_<off|on>.png). Writes <out>/ui_probe.json and ends with ONE line:
##   "UI_PROBE PASS <n> screens ..." or "UI_PROBE FAIL <why>".
##   python tools/godot_slot.py --timeout 280 -- --path . --resolution 640x360 --windowed --audio-driver Dummy --fixed-fps 60 res://tools/r54q/ui_probe.tscn -- --out=<abs dir>

const SNOW: String = "res://rooms/snow/trail.tscn"
const FOREST: String = "res://rooms/forest/forest.tscn"
const WASTE: String = "res://rooms/wasteland/place44.tscn"
const TITLE: String = "res://rooms/showcase/title.tscn"
const LAB: String = "res://rooms/test/movement_lab.tscn"
const VIEW: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)
const TEXT_CLASSES: Array[String] = ["Label", "Button", "RichTextLabel", "LineEdit", "CheckBox", "CheckButton", "OptionButton"]
const PLATE_CLASSES: Array[String] = ["Panel", "PanelContainer", "NinePatchRect", "ColorRect", "TextureRect"]

var out_dir: String = ""
var results: Array[Dictionary] = []
var fails: Array[String] = []
var room: Node = null
var _pass: String = "off"
var _t_start: int = 0
var _done: bool = false
const CAP_MS: int = 200000


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.split("=", true, 1)[1]
	return d


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.test_mode = true  # Run 59 flip: UI > R59 TITLE ON by default puts F1 / F2 / F3 behind TEST MODE; this tool presses them
	F2Tunables.register_r54()
	out_dir = _arg("out", ProjectSettings.globalize_path("user://r54q_ui"))
	DirAccess.make_dir_recursive_absolute(out_dir)
	_t_start = Time.get_ticks_msec()
	_run.call_deferred()


## The watchdog: a screen that never comes back (a hang inside a room) still ends the run inside the lane check's 280 s, with what was measured.
func _process(_d: float) -> void:
	if not _done and Time.get_ticks_msec() - _t_start > CAP_MS:
		_done = true
		fails.append("watchdog: %d s, stuck after %s_%s" % [CAP_MS / 1000, String(results.back()["screen"]) if not results.is_empty() else "-", _pass])
		_finish()


func _run() -> void:
	for p: String in _arg("rows", "off,on").split(",", false):
		_pass = p
		F2Tunables.set_value(F2Tunables.R54_UI, p == "on")
		await _pass_all()
	if _done:
		return
	_done = true
	_finish()


func _finish() -> void:
	var t0: int = _t_start
	var f: FileAccess = FileAccess.open(out_dir.path_join("ui_probe.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"screens": results, "fails": fails}, " "))
		f.close()
	var names: Array[String] = []
	var worst_px: int = 99
	var low_contrast: int = 0
	var overlaps: int = 0
	var slow: int = 0
	for r: Dictionary in results:
		names.append("%s_%s" % [String(r["screen"]), String(r["pass"])])
		worst_px = mini(worst_px, int(r.get("min_font_px", 99)))
		low_contrast += int(r.get("low_contrast", 0))
		overlaps += int(r.get("overlaps", 0))
		if int(r.get("open_f", 0)) > 6 or int(r.get("close_f", 0)) > 6:
			slow += 1
	var line: String = "%d screens in %d s: min font %d px, low-contrast texts %d, overlaps %d, slow open/close %d [%s]" % [results.size(), (Time.get_ticks_msec() - t0) / 1000, worst_px, low_contrast, overlaps, slow, ", ".join(names)]
	if fails.is_empty():
		print("UI_PROBE PASS " + line)
	else:
		print("UI_PROBE FAIL %s; %s" % ["; ".join(fails), line])
	get_tree().quit(0 if fails.is_empty() else 1)


func _pass_all() -> void:
	# the HUD in each area
	await _load(FOREST)
	await _frames(90)
	await _screen("hud_forest")
	await _load(WASTE)
	await _frames(90)
	await _screen("hud_wasteland")
	await _load(SNOW)
	await _frames(90)
	await _screen("hud_snow")
	# Esc: the pause menu, then its settings page (Down, Enter: SETTINGS is the second row), then Esc until the room shows again
	var img0: Image = await _img()
	var open_f: int = await _press_open(KEY_ESCAPE, img0, "Esc")
	await _frames(4)
	var pause_img: Image = await _img()
	await _screen("pause", {}, open_f)
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	await _frames(10)
	var set_img: Image = await _img()
	if _diff(set_img, pause_img) > 0.05:
		await _screen("settings")
	var close_f: int = await _press_away(KEY_ESCAPE, set_img)
	await _back_to_room(img0)
	_note_close("pause", close_f)
	# Tab: the skill screen
	img0 = await _img()
	open_f = await _press_open(KEY_TAB, img0, "Tab")
	await _frames(4)
	var tab_img: Image = await _img()
	await _screen("tab", {}, open_f)
	close_f = await _press_away(KEY_TAB, tab_img)
	_note_close("tab", close_f)
	await _back_to_room(img0)
	# F2: the test menu
	img0 = await _img()
	open_f = await _press_open(KEY_F2, img0, "F2")
	await _frames(4)
	var f2_img: Image = await _img()
	await _screen("f2", {}, open_f)
	close_f = await _press_away(KEY_F2, f2_img)
	_note_close("f2", close_f)
	await _back_to_room(img0)
	# a story line over the HUD (the words are drawn in the world: the still is the record)
	var hero: Node2D = room.get_node_or_null(^"Hero") as Node2D if room != null else null
	if hero != null:
		StoryLines.say("still_world", hero, 3.0)
		await _frames(50)
		await _screen("dialog")
		# the level card
		var before: Dictionary = _visible_ids()
		Loadout.leveled_up.emit(Loadout.level() + 1, "")
		await _frames(40)
		await _screen("level_card", before)
		# death
		await _frames(120)
		for i: int in 12:
			if hero.has_method(&"take_hit"):
				hero.set(&"invulnerable", false)
				hero.call(&"take_hit", 99, hero.global_position + Vector2(20.0, 0.0))
			await _frames(2)
		await _frames(30)
		await _screen("death")
	# F1: the tuning panel in the movement lab (a dev panel GG uses; its F3 preset toast shows in play)
	await _load(LAB)
	await _frames(60)
	img0 = await _img()
	open_f = await _press_open(KEY_F1, img0, "F1")
	await _frames(4)
	var f1_img: Image = await _img()
	await _screen("f1", {}, open_f)
	close_f = await _press_away(KEY_F1, f1_img)
	_note_close("f1", close_f)
	await _back_to_room(img0)
	# the title
	await _load(TITLE)
	await _frames(120)
	await _screen("title")
	_free_room()


# ------------------------------------------------------------------ driving
func _load(path: String) -> void:
	print("R54Q LOAD %s %s" % [path.get_file(), _pass])
	_free_room()
	get_tree().paused = false
	SnowRoom.spawn_on = false
	var ps: PackedScene = load(path) as PackedScene
	if ps == null:
		fails.append("cannot load " + path)
		return
	room = ps.instantiate()
	get_tree().root.add_child(room)
	get_tree().current_scene = room


func _free_room() -> void:
	if room != null and is_instance_valid(room):
		room.free()
	room = null
	get_tree().paused = false


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _key(code: Key, down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _img() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


## The share of pixels (every 4th column and row) that differ between two stills.
func _diff(a: Image, b: Image) -> float:
	if a == null or b == null or a.get_size() != b.get_size():
		return 1.0
	var n: int = 0
	var d: int = 0
	for y: int in range(0, a.get_height(), 4):
		for x: int in range(0, a.get_width(), 4):
			n += 1
			var p: Color = a.get_pixel(x, y)
			var q: Color = b.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.08:
				d += 1
	return float(d) / float(maxi(1, n))


func _tap(code: Key) -> void:
	_key(code, true)
	await _frames(2)
	_key(code, false)
	await _frames(2)


## Presses `code`; frames until the screen differs from `ref` by more than 20 % (a screen opened). 0 + a fail when nothing opens in 40 frames.
func _press_open(code: Key, ref: Image, what: String) -> int:
	_key(code, true)
	for f: int in 40:
		var im: Image = await _img()
		if f == 1:
			_key(code, false)
		if _diff(im, ref) > 0.2:
			_key(code, false)
			return f + 1
	_key(code, false)
	if what != "F1":  # the F1 panel lives only where a room adds it (the lab); its absence is not a fail
		fails.append("%s: %s opened nothing in 40 frames" % [_pass, what])
	return 0


## Presses `code`; frames until the screen differs from the open screen `open_img` by more than 20 % (it closed). -1 = it stayed.
func _press_away(code: Key, open_img: Image) -> int:
	_key(code, true)
	for f: int in 40:
		var im: Image = await _img()
		if f == 1:
			_key(code, false)
		if _diff(im, open_img) > 0.2:
			_key(code, false)
			return f + 1
	_key(code, false)
	return -1


## Esc (at most 3 presses) until the room looks like `room_img` again (under 30 % changed), then unpaused.
func _back_to_room(room_img: Image) -> void:
	for i: int in 3:
		var im: Image = await _img()
		if _diff(im, room_img) < 0.3:
			break
		await _tap(KEY_ESCAPE)
		await _frames(8)
	get_tree().paused = false
	await _frames(4)


func _press_button(words: Array) -> bool:
	for c: Control in _controls():
		if c is BaseButton and c.is_visible_in_tree():
			var t: String = String(c.get(&"text")).to_upper()
			for w: Variant in words:
				if t.contains(String(w)):
					(c as BaseButton).pressed.emit()
					return true
	return false


func _note_close(screen: String, f: int) -> void:
	for i: int in range(results.size() - 1, -1, -1):
		if String(results[i]["screen"]) == screen and String(results[i]["pass"]) == _pass:
			results[i]["close_f"] = f
			return


# ------------------------------------------------------------------ measuring
func _controls() -> Array[Control]:
	var out: Array[Control] = []
	for n: Node in get_tree().root.find_children("*", "Control", true, false):
		out.append(n as Control)
	return out


func _visible_ids() -> Dictionary:
	var d: Dictionary = {}
	for c: Control in _controls():
		if c.is_visible_in_tree():
			d[c.get_instance_id()] = true
	return d


func _new_visible(before: Dictionary) -> Array[Control]:
	var out: Array[Control] = []
	for c: Control in _controls():
		if c.is_visible_in_tree() and not before.has(c.get_instance_id()):
			out.append(c)
	return out


func _all_visible() -> Array[Control]:
	var out: Array[Control] = []
	for c: Control in _controls():
		if c.is_visible_in_tree():
			out.append(c)
	return out


func _screen(name: String, before: Dictionary = {}, open_f: int = -1) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var base: String = out_dir.path_join("%s_%s" % [name, _pass])
	img.save_png(base + ".png")
	var big: Image = img.duplicate() as Image
	big.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	big.save_png(base + "_x3.png")
	var scope: Array[Control] = _new_visible(before) if not before.is_empty() else _all_visible()
	var r: Dictionary = {"screen": name, "pass": _pass, "still": base + ".png", "controls": scope.size(), "open_f": open_f, "close_f": -1}
	var min_px: int = 99
	var fonts: Dictionary = {}
	var plates: Dictionary = {}
	var low: Array[String] = []
	var clipped: Array[String] = []
	var no_key: Array[String] = []
	var no_mouse: Array[String] = []
	var prompts: Array[String] = []
	var texts: int = 0
	for c: Control in scope:
		var cls: String = c.get_class()
		var tv: Variant = c.get(&"text")
		var txt: String = String(tv) if tv is String else ""
		if TEXT_CLASSES.has(cls) and txt.strip_edges() != "":
			texts += 1
			var fsz: int = c.get_theme_font_size(&"font_size")
			var fnt: Font = c.get_theme_font(&"font")
			min_px = mini(min_px, fsz)
			fonts[(fnt.resource_path if fnt != null and fnt.resource_path != "" else "(default)") + " " + str(fsz)] = true
			var gr: Rect2 = c.get_global_rect()
			if not VIEW.encloses(gr.grow(-1.0)):
				clipped.append("%s off-screen %s" % [txt.left(24), str(gr)])
			elif c is Label and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and fnt != null:
				var w: float = fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
				if w > gr.size.x + 1.0 and (c as Label).clip_text:
					clipped.append("%s (%d > %d px)" % [txt.left(24), roundi(w), roundi(gr.size.x)])
			var col: Color = c.get_theme_color(&"font_color")
			var cr: float = _contrast(img, gr, col)
			if cr > 0.0 and cr < (3.0 if fsz >= 12 else 4.5):
				low.append("%s %.1f:1" % [txt.left(24), cr])
			var up: String = txt.to_upper()
			for pair: Array in [["DASH", "SHIFT"], ["GRAPPLE", "E"], ["PARRY", "F"]]:
				if up.contains(String(pair[0])) and not _names_key(up, String(pair[1])):
					prompts.append(txt.left(40))
		if c is BaseButton:
			if c.focus_mode == Control.FOCUS_NONE:
				no_key.append(txt.left(20) if txt != "" else String(c.name))
			if c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
				no_mouse.append(txt.left(20) if txt != "" else String(c.name))
		if PLATE_CLASSES.has(cls):
			var sb: StyleBox = c.get_theme_stylebox(&"panel") if cls.begins_with("Panel") else null
			plates[cls + (":" + sb.get_class() if sb != null else "")] = true
	r["texts"] = texts
	r["min_font_px"] = min_px
	r["fonts"] = fonts.keys()
	r["plates"] = plates.keys()
	r["low_contrast"] = low.size()
	r["low_contrast_list"] = low.slice(0, 8)
	r["clipped"] = clipped.slice(0, 8)
	r["no_keyboard"] = no_key.slice(0, 8)
	r["no_mouse"] = no_mouse.slice(0, 8)
	r["prompt_mismatch"] = prompts.slice(0, 8)
	var ov: Array[String] = _overlaps(scope)
	r["overlaps"] = ov.size()
	r["overlap_list"] = ov.slice(0, 8)
	r["r54_ui_on"] = R54Ui.on()
	r["dim_to"] = R54Ui.text_col(Color("766c98")).to_html(false)
	r["where"] = R54Scope.where()
	results.append(r)
	print("R54Q UI %s %s ui_on=%s dim_to=%s where=%d controls=%d texts=%d min_px=%d low=%d clipped=%d overlaps=%d no_key=%d no_mouse=%d prompts=%d open_f=%d" % [name, _pass, str(r["r54_ui_on"]), String(r["dim_to"]), int(r["where"]), scope.size(), texts, min_px, low.size(), clipped.size(), ov.size(), no_key.size(), no_mouse.size(), prompts.size(), open_f])


func _names_key(up: String, key: String) -> bool:
	var toks: PackedStringArray = up.replace("[", " ").replace("]", " ").replace(":", " ").replace("/", " ").split(" ", false)
	for t: String in toks:
		if t == key or (key == "SHIFT" and (t == "LSHIFT" or t == "L-SHIFT")):
			return true
	return false


## WCAG contrast of `col` against the most common colour in `r` that is not near it (channel differences summed under 0.19). 0 = not measurable.
func _contrast(img: Image, r: Rect2, col: Color) -> float:
	var x0: int = clampi(int(r.position.x), 0, img.get_width() - 1)
	var y0: int = clampi(int(r.position.y), 0, img.get_height() - 1)
	var x1: int = clampi(int(r.end.x), 0, img.get_width())
	var y1: int = clampi(int(r.end.y), 0, img.get_height())
	if x1 - x0 < 2 or y1 - y0 < 2:
		return 0.0
	var counts: Dictionary = {}
	for y: int in range(y0, y1):
		for x: int in range(x0, x1):
			var p: Color = img.get_pixel(x, y)
			if absf(p.r - col.r) + absf(p.g - col.g) + absf(p.b - col.b) < 0.19:
				continue
			var k: int = p.to_rgba32()
			counts[k] = int(counts.get(k, 0)) + 1
	if counts.is_empty():
		return 0.0
	var best: int = 0
	var bn: int = -1
	for k: Variant in counts:
		if int(counts[k]) > bn:
			bn = int(counts[k])
			best = int(k)
	var bg: Color = Color.hex(best)
	var la: float = _lum(col)
	var lb: float = _lum(bg)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _lum(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)


func _lin(v: float) -> float:
	return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)


func _overlaps(scope: Array[Control]) -> Array[String]:
	var plates: Array[Control] = []
	for c: Control in scope:
		if PLATE_CLASSES.has(c.get_class()) and c.size.x >= 8.0 and c.size.y >= 8.0 and c.modulate.a > 0.0 and c.self_modulate.a > 0.0:
			if c is ColorRect and (c as ColorRect).color.a <= 0.0:
				continue
			plates.append(c)
	var out: Array[String] = []
	for i: int in plates.size():
		for j: int in range(i + 1, plates.size()):
			var a: Control = plates[i]
			var b: Control = plates[j]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a) or a.get_parent() == b.get_parent():
				continue
			var x: Rect2 = a.get_global_rect().intersection(b.get_global_rect())
			if x.get_area() > 16.0:
				out.append("%s x %s (%d px2)" % [a.get_path(), b.get_path(), roundi(x.get_area())])
	return out
