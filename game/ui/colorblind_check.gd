class_name ColorblindCheck
extends RefCounted
## Run 35 lane U, item 4: the colour-blind simulation for tests (Machado, Oliveira and Fernandes 2009, severity 1.0, in linear RGB: the same matrices as tools/r34/colorblind.py).
## Rule (docs/goal34/COLORBLIND.md, GAG "no essential information by colour alone"): a state or a bar must read apart from its background by BRIGHTNESS and SHAPE, never by gold.
## `ratio()` is the WCAG luminance ratio of two colours as seen through a simulation.

const DEUTERANOPIA: Array[float] = [0.367322, 0.860646, -0.227968, 0.280085, 0.672501, 0.047413, -0.011820, 0.042940, 0.968881]
const PROTANOPIA: Array[float] = [0.152286, 1.052583, -0.204868, 0.114503, 0.786281, 0.099216, -0.003882, -0.048116, 1.051998]


## `c` as the given kind (&"deuteranopia", &"protanopia", anything else = normal) sees it (sRGB in, sRGB out).
static func simulate(c: Color, kind: StringName) -> Color:
	var m: Array[float] = DEUTERANOPIA if kind == &"deuteranopia" else (PROTANOPIA if kind == &"protanopia" else [])
	if m.is_empty():
		return Color(c.r, c.g, c.b, 1.0)
	var l: Color = Color(c.r, c.g, c.b, 1.0).srgb_to_linear()
	var out: Color = Color(
		clampf(m[0] * l.r + m[1] * l.g + m[2] * l.b, 0.0, 1.0),
		clampf(m[3] * l.r + m[4] * l.g + m[5] * l.b, 0.0, 1.0),
		clampf(m[6] * l.r + m[7] * l.g + m[8] * l.b, 0.0, 1.0), 1.0)
	return out.linear_to_srgb()


## Relative luminance (0-1) of an sRGB colour.
static func luminance(c: Color) -> float:
	var l: Color = Color(c.r, c.g, c.b, 1.0).srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


## The luminance ratio (>= 1) of `a` and `b` as `kind` sees them.
static func ratio(a: Color, b: Color, kind: StringName) -> float:
	var ya: float = luminance(simulate(a, kind))
	var yb: float = luminance(simulate(b, kind))
	return (maxf(ya, yb) + 0.05) / (minf(ya, yb) + 0.05)
