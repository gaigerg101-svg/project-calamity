class_name R54Ui
extends RefCounted
## Run 54 lane Q (the UI half; docs/goal54/UI_AUDIT.md): the UI audit's fixes, each behind WORLD > R54 UI (R54Scope.ui(): never in the finale).
##   U1 the hint / disabled text colour: UiStyle.DIM (766c98) is 3.7:1 on the menus' NIGHT plate and 2.9:1 on DUSK (WCAG: 4.5:1 for body text). Text drawn
##      through UiStyle in DIM takes the palette's next lavender up, DIM_TEXT (9a8cb8: 5.8:1 on NIGHT, 4.6:1 on DUSK); lines and boxes keep DIM.
##   U2 the F1 tuning panel (and its F3 preset toast, shown in play) was the engine's default font at 8 px (anti-aliased, 6 px capitals, a second font):
##      the body font at its native 16 like every other screen.
##   U4 the F2 test menu draws its own hints (its DIM const, the same 766c98): its 8 DIM text draws ask text_col too.
##   U3 the Tab screen's page tabs: the page's name sat on the tab's own frame (its capitals at +40..+47 in a 48 px tab whose plate ends at +45): +37.

const DIM_TEXT: Color = Color("9a8cb8")  ## art/palette.json: the lavender next above DIM

static var _frame: int = -1
static var _on: bool = false


## R54Scope.ui(), read once a frame (text is drawn hundreds of times a frame; the scope walks the tree).
static func on() -> bool:
	var f: int = Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_on = R54Scope.ui()
	return _on


## Tests: forget the cached frame.
static func reset_for_test() -> void:
	_frame = -1
	_on = false


## U1: the colour a text is drawn in.
static func text_col(c: Color) -> Color:
	if c == UiStyle.DIM and on():
		return DIM_TEXT
	return c


## U3: the y of a page tab's name inside its tab (Run 38: +40).
static func tab_label_y() -> float:
	return 37.0 if on() else 40.0


## The WCAG contrast ratio of two colours (tests and the audit).
static func contrast(a: Color, b: Color) -> float:
	var la: float = _lum(a)
	var lb: float = _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _lum(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)


static func _lin(v: float) -> float:
	return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
