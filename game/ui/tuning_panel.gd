class_name TuningPanel
extends Control
## F1 debug panel: a slider for every ranged TuningData value on the live hero.
## Edits re-derive gravity and jump speeds at once. "Save preset" writes the
## tuning to user://presets/ and, when run from the project folder, also to
## res://data/tuning/presets/ so GG's numbers can become the new defaults.
## F3 (anywhere, panel open or not) cycles the movement presets Classic / Crisp / Momentum / D2 Port and flashes
## the active one on screen. Dev tool only: it is not game UI, so it may use the default font.

const ROW_H: int = 11
const FONT_SIZE: int = 8
const PRESET_KEY: Key = KEY_F3
const INTERP_KEY: Key = KEY_F4  ## live play on a screen that is not 60/120/240 Hz: try physics interpolation

var hero: Hero
var _rows: VBoxContainer
var _derived: Label
var _status: Label
var _preset_label: Label
var _toast: Label
var _toast_f: int = 0
var _sliders: Dictionary[StringName, HSlider] = {}
var _values: Dictionary[StringName, Label] = {}


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg: PanelContainer = PanelContainer.new()
	bg.position = Vector2(4, 4)
	bg.size = Vector2(300, 352)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.08, 0.92)
	sb.set_content_margin_all(4)
	bg.add_theme_stylebox_override(&"panel", sb)
	add_child(bg)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 2)
	bg.add_child(col)
	col.add_child(_label("F1 TUNING  (live; F9 records a tape; F3 cycles the preset)"))
	_preset_label = _label("")
	col.add_child(_preset_label)
	_derived = _label("")
	col.add_child(_derived)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_child(_button("Save preset", _save))
	buttons.add_child(_button("Reset", _reset))
	buttons.add_child(_button("Respawn", _respawn))
	col.add_child(buttons)
	_status = _label("")
	col.add_child(_status)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(290, 270)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 1)
	scroll.add_child(_rows)
	# R54 begin
	if R54Ui.on():  # Run 54 Q (UI_AUDIT U2): the body font is wider than the 8 px default: the panel grows so no line is cut (372 of 640 px)
		bg.size.x = 372.0
		scroll.custom_minimum_size.x = 362.0
	# R54 end
	_build_rows()
	_toast = _label("")
	_toast.position = Vector2(8, 340)
	_toast.add_theme_color_override(&"font_color", Color(1.0, 0.95, 0.6))
	_toast.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0))
	_toast.add_theme_constant_override(&"outline_size", 3)
	_toast.visible = false
	add_child(_toast)
	Events.tuning_changed.connect(_on_tuning_changed)
	var hz: float = DisplayServer.screen_get_refresh_rate()
	if hz > 61.0 and absf(hz / 60.0 - roundf(hz / 60.0)) > 0.02:
		print("Display %.0f Hz is not a multiple of 60: frames will repeat unevenly. F4 tries physics interpolation." % hz)


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	# R59F begin
	if not (not R59Scope.title() or Loadout.test_mode) and (k.physical_keycode == KEY_F1 or k.physical_keycode == PRESET_KEY):  # Run 59 F (N16): F1 / F3 only with TEST MODE when R59 TITLE is ON
		return
	# R59F end
	if k.physical_keycode == KEY_F1:
		visible = not visible
		mouse_filter = Control.MOUSE_FILTER_PASS if visible else Control.MOUSE_FILTER_IGNORE
		_refresh()
	elif k.physical_keycode == PRESET_KEY and hero != null:
		cycle_preset()
	elif k.physical_keycode == INTERP_KEY:
		toggle_interpolation()


## F3: next preset; the sliders follow and a toast names it (so you can judge feel without the panel).
func cycle_preset() -> void:
	hero.cycle_preset()
	_flash("PRESET: %s   (F3 = next)" % hero.tuning.preset_name.to_upper())
	print("TuningPanel: preset -> ", hero.preset_id)


## F4: 60 Hz physics shown on a 144 Hz screen repeats each tick 2 or 3 times (uneven). Physics interpolation
## renders in between ticks (still snapped to whole pixels). Off by default; GG judges it on his own screen.
func toggle_interpolation() -> void:
	var tree: SceneTree = get_tree()
	tree.physics_interpolation = not tree.physics_interpolation
	var hz: float = DisplayServer.screen_get_refresh_rate()
	_flash("PHYSICS INTERPOLATION: %s   (screen %.0f Hz; F4 toggles)" % ["ON" if tree.physics_interpolation else "OFF", hz])
	print("TuningPanel: physics interpolation -> ", tree.physics_interpolation, " (screen ", hz, " Hz)")


func _flash(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_f = 150


func _physics_process(_delta: float) -> void:
	if _toast_f > 0:
		_toast_f -= 1
		if _toast_f == 0:
			_toast.visible = false


func _on_tuning_changed() -> void:
	_sync_sliders()
	_refresh()


func _sync_sliders() -> void:
	if hero == null or hero.tuning == null:
		return
	for key: StringName in _sliders:
		_sliders[key].set_value_no_signal(float(hero.tuning.get(key)))


func _label(text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", FONT_SIZE)
	# R54 begin
	_r54_font(l)
	# R54 end
	return l


func _button(text: String, cb: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override(&"font_size", FONT_SIZE)
	# R54 begin
	_r54_font(b)
	# R54 end
	b.pressed.connect(cb)
	return b


func _build_rows() -> void:
	if hero == null or hero.tuning == null:
		return
	for p: Dictionary in hero.tuning.get_property_list():
		if int(p["hint"]) != PROPERTY_HINT_RANGE or (int(p["usage"]) & PROPERTY_USAGE_EDITOR) == 0:
			continue
		var key: StringName = StringName(p["name"])
		var parts: PackedStringArray = String(p["hint_string"]).split(",")
		var row: HBoxContainer = HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, ROW_H)
		var name_l: Label = _label(String(key))
		name_l.custom_minimum_size = Vector2(130, 0)
		name_l.tooltip_text = String(hero.tuning.sources.get(key, ""))
		name_l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(name_l)
		var s: HSlider = HSlider.new()
		s.min_value = float(parts[0])
		s.max_value = float(parts[1])
		s.step = float(parts[2]) if parts.size() > 2 else 1.0
		s.custom_minimum_size = Vector2(110, ROW_H)
		s.focus_mode = Control.FOCUS_NONE
		s.value = float(hero.tuning.get(key))
		s.value_changed.connect(_on_slider.bind(key, int(p["type"])))
		row.add_child(s)
		var v: Label = _label("")
		v.custom_minimum_size = Vector2(40, 0)
		row.add_child(v)
		_rows.add_child(row)
		_sliders[key] = s
		_values[key] = v
	_build_momentum_rows()
	_refresh()


## Run 13 E: the mana momentum numbers (F2 MANA rows) as sliders here too, so GG can tune a chain while playing.
func _build_momentum_rows() -> void:
	_rows.add_child(_label("MANA MOMENTUM"))
	for key: StringName in ManaMomentum.F1_ROWS:
		var r: Dictionary = F2Tunables.row(key)
		if r.is_empty():
			continue
		var row: HBoxContainer = HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, ROW_H)
		var name_l: Label = _label(String(r["label"]).to_lower())
		name_l.custom_minimum_size = Vector2(130, 0)
		name_l.tooltip_text = String(r["desc"])
		name_l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(name_l)
		var s: HSlider = HSlider.new()
		s.min_value = float(r["lo"])
		s.max_value = float(r["hi"])
		s.step = float(r["step"])
		s.custom_minimum_size = Vector2(110, ROW_H)
		s.focus_mode = Control.FOCUS_NONE
		s.value = F2Tunables.get_f(key, float(r["default"]))
		row.add_child(s)
		var v: Label = _label("%.2f" % s.value)
		v.custom_minimum_size = Vector2(40, 0)
		row.add_child(v)
		s.value_changed.connect(func(x: float) -> void:
			F2Tunables.set_value(key, x)
			v.text = "%.2f" % x)
		_rows.add_child(row)


func _on_slider(value: float, key: StringName, type: int) -> void:
	if type == TYPE_INT:
		hero.tuning.set(key, int(round(value)))
	else:
		hero.tuning.set(key, value)
	hero.tuning.derive()
	Events.tuning_changed.emit()


func _refresh() -> void:
	if hero == null or hero.tuning == null:
		return
	var t: TuningData = hero.tuning
	_preset_label.text = "PRESET: %s  (%s)   F3 cycles: Classic / Crisp / Momentum / D2 Port" % [t.preset_name, hero.preset_id]
	for key: StringName in _values:
		var val: Variant = t.get(key)
		_values[key].text = str(val) if val is int else "%.2f" % float(val)
	_derived.text = "apex %.1f px  short %.1f px  g %.0f  fall g %.0f\njump %.0f px/s  max fall %.0f  air %.0f px/s" % [
		t.apex_px, t.short_hop_px, t.gravity, t.fall_gravity, t.jump_speed, t.max_fall, t.air_speed]
	if t.jump_sustain_f > 0:
		_derived.text += "\nrise %d px/f x %d f (air jump %d f)  full jump in the air %.0f f" % [
			t.jump_sustain_px_f, t.jump_sustain_f, t.dj_sustain_f, t.full_airtime_f]


func _save() -> void:
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-")
	var copy: TuningData = hero.tuning.duplicate() as TuningData
	var paths: Array[String] = ["user://presets/hero_%s.tres" % stamp]
	if not OS.has_feature("template"):
		paths.append("res://data/tuning/presets/hero_%s.tres" % stamp)
	var saved: Array[String] = []
	for path: String in paths:
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		if ResourceSaver.save(copy, path) == OK:
			saved.append(ProjectSettings.globalize_path(path))
	_status.text = "saved: " + ", ".join(saved).get_file() if not saved.is_empty() else "save failed"
	print("TuningPanel: saved preset to ", saved)


func _reset() -> void:
	hero.load_preset(hero.preset_id)  # the sliders follow through Events.tuning_changed
	_status.text = "reset to preset %s" % hero.preset_id


func _respawn() -> void:
	hero.global_position = hero.last_safe_pos
	hero.velocity = Vector2.ZERO
	Events.hero_respawned.emit(hero.global_position)


# R54 begin
## Run 54 Q (UI_AUDIT U2, R54 UI): the panel's words in the body font at its native 16 (Run 53: the engine's default font at 8, anti-aliased).
func _r54_font(c: Control) -> void:
	if R54Ui.on():
		c.add_theme_font_override(&"font", UiStyle.body())
		c.add_theme_font_size_override(&"font_size", UiStyle.BODY_SIZE)
# R54 end
