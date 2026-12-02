shader_type canvas_item;
render_mode blend_add, unshaded;
// Run 36 lane L (the lead 19:50: "fog lives LOW"): a GROUND PATCH of mist, one rectangle `size` px per patch, additive, whole pixels, three flat steps (GroundFog's accepted rule) with a 1 px dithered edge.
// Dense at the bottom (hugging the ground), thinning upward to an IRREGULAR top edge (the edge height wanders along x with two slow sines), tapering to nothing at both ends so each patch is
// an island of mist with gaps between patches, never a ribbon. `scroll` = whole pixels of drift under the rect; `tint` is the patch's colour (the glow near it tints it).

uniform vec2 size = vec2(240.0, 48.0);
uniform vec3 tint : source_color = vec3(0.03, 0.05, 0.055);
uniform float dens = 1.0;
uniform float scroll = 0.0;
uniform float phase = 0.0;
uniform float two_steps = 0.0;    // 1 = the near patches: 2 flat steps (not 3) and a 2 px dithered edge (the lead 20:35: the near teal cloud was a hard-topped slab)
uniform float fade_bottom = 0.0;  // 1 = a patch that floats between the trunks: it thins out at its foot too (no flat cut)

float bayer(ivec2 p) {
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return float(m[(p.y & 3) * 4 + (p.x & 3)]);
}

void fragment() {
	vec2 lp = floor(UV * size);
	float x = lp.x + scroll;
	float edge = 0.38 + 0.3 * (0.5 + 0.5 * sin(x * 6.2831853 / 53.0 + phase) * sin(x * 6.2831853 / 131.0 + phase * 1.7));  // the top edge's height (0 = top)
	float v = UV.y;
	float body = smoothstep(edge, edge + 0.45, v);                      // dense towards the ground
	float taper = smoothstep(0.0, 0.28, UV.x) * smoothstep(1.0, 0.72, UV.x);
	float d = body * taper * dens;
	if (fade_bottom > 0.5) { d *= smoothstep(1.0, 0.72, UV.y); }
	float dith = bayer(ivec2(lp)) / 16.0 - 0.47;
	float level = 0.0;
	if (two_steps > 0.5) {
		d += dith * 0.16;  // a softer top edge: the dither reaches ~2 px
		level = d < 0.14 ? 0.0 : (d < 0.42 ? 0.55 : 1.0);
	} else {
		d += dith * 0.07;
		level = d < 0.12 ? 0.0 : (d < 0.3 ? 0.4 : (d < 0.55 ? 0.7 : 1.0));
	}
	if (level > 0.0) {
		COLOR = vec4(tint * level, 1.0);
	} else {
		COLOR = vec4(0.0);
	}
}
