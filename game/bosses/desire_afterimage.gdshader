shader_type canvas_item;
// Run 18 lane B: Desire's afterimage on fast moves (phase 3 readability). A copy of the drawing a few ticks behind it, in one flat tone
// (wine / dusk), thinned by a 4 x 4 ordered dither on the screen's own pixels: alpha is 0 or 255, never blended (zero-mixel rule 3).
uniform vec4 tint : source_color = vec4(0.35, 0.10, 0.20, 1.0);
uniform float keep = 0.5;  // the share of its pixels drawn (0..1), when not solid
uniform bool solid = true;  // Run 19 B (the lead, GG's Hall spot: "a large dithered dotted ghost reads like the dotted backing GG hated"): a solid dark copy, no checker
uniform float dark = 0.8;  // how far a solid copy leans to the tint

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) {
		discard;
	}
	if (solid) {
		COLOR = vec4(mix(c.rgb, tint.rgb, dark), 1.0);
	} else {
		ivec2 p = ivec2(floor(FRAGCOORD.xy));
		float b = (BAYER[(p.y % 4) * 4 + (p.x % 4)] + 0.5) / 16.0;
		if (b > keep) {
			discard;
		}
		COLOR = vec4(mix(c.rgb, tint.rgb, 0.75), 1.0);
	}
}
