shader_type canvas_item;
// Run 19 lane B: a 1 px RIM LIGHT on a sprite in a drawn cutscene: an opaque pixel whose neighbour toward the light is empty takes the
// light's colour (whole pixels, alpha stays 0 / 255, no blur). `rim_on` 0 = off. The sprite's own colours are also stepped toward
// `tint` by `tint_k` (the moment's light: night violet, dawn rose, sun gold), one flat lean, never a gradient.
uniform vec4 rim_col : source_color = vec4(1.0, 0.85, 0.6, 1.0);
uniform vec2 light_dir = vec2(1.0, -1.0);  // toward the light, in texture pixels (x right, y down)
uniform float rim_on = 1.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tint_k = 0.0;
uniform float flash = 0.0;  // 1: the whole body is the rim colour's lightest (a hit / lightning), alpha kept
uniform float lean_flat = 0.0;
uniform float desat = 0.0;  // Run 30 S (the awakening take 3: "colour truly leaving, not darkening"): 0..1 toward its own luma, brightness kept
uniform float dissolve = 0.0;  // 0..1: a hashed share of its 2x2 clumps gone (it comes apart in whole pixels, never a fade)  // 1: the colours lean flat toward `tint` (clouds lit by the dawn), 0: toward tint x their own brightness

void fragment() {
	// Run 19 B (tools/r19b/shader_probe: in Godot 4 a canvas shader's COLOR already holds texture x modulate; multiplying by the texture
	// again SQUARED every sprite: (128, 64, 32) drew as (58, 0, 0)): COLOR alone (a rect drawn through this keeps its colour too)
	vec4 c = COLOR;
	// Run 19 B (spare10 sheet: a checker dither read as a dotted mesh over its whole body): it comes apart in CLUMPS of 2x2 texture
	// pixels, each clump gone at its own hashed share, so no regular pattern or dotted row ever shows
	vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE / 2.0);
	float hsh = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	if (dissolve > 0.0 && hsh < dissolve) {
		c.a = 0.0;
	}
	if (c.a < 0.5) {
		COLOR = vec4(0.0);
	} else {
		vec3 target = lean_flat > 0.5 ? tint.rgb : tint.rgb * max(max(c.r, c.g), c.b);
		vec3 rgb = mix(c.rgb, target, tint_k);
		if (desat > 0.0) {
			float l = dot(rgb, vec3(0.299, 0.587, 0.114));
			rgb = mix(rgb, vec3(l), desat);
		}
		if (rim_on > 0.5) {
			vec2 d = sign(light_dir) * TEXTURE_PIXEL_SIZE;
			float nx = texture(TEXTURE, UV + vec2(d.x, 0.0)).a;
			float ny = texture(TEXTURE, UV + vec2(0.0, d.y)).a;
			if ((light_dir.x != 0.0 && nx < 0.5) || (light_dir.y != 0.0 && ny < 0.5)) {
				rgb = rim_col.rgb;
			}
		}
		if (flash > 0.5) {
			rgb = mix(rgb, rim_col.rgb, 0.85);
		}
		COLOR = vec4(rgb, 1.0);
	}
}
