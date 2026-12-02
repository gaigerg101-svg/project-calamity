shader_type canvas_item;
render_mode unshaded;
// Run 12 (critic b3): the element's SILHOUETTE on a body or an arc, on top of the exact palette swap (fx_tier_swap): whole pixels are kept or dropped,
// never blended, so alpha stays 0 or 255.  mode 0 none, 1 fire: a ragged flickering edge, 2 frost: a saw of hard teeth, 3 storm: broken into diagonal bands,
// 4 void: a pale rim round a dark body, 5 blood: pitted with holes that drip.
uniform vec3 from_0 : source_color;
uniform vec3 from_1 : source_color;
uniform vec3 from_2 : source_color;
uniform vec3 from_3 : source_color;
uniform vec3 to_0 : source_color;
uniform vec3 to_1 : source_color;
uniform vec3 to_2 : source_color;
uniform vec3 to_3 : source_color;
uniform vec3 rim : source_color;
uniform int mode = 0;

bool same(vec3 a, vec3 b) {
	vec3 d = abs(a - b);
	return d.r < 0.012 && d.g < 0.012 && d.b < 0.012;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Run 19 A (lane C's shader warm-up: 12 engine errors, "TEXTURE passed into a function"): the edge and outer-boundary samples are taken
// in fragment() itself; the same samples and the same tests as before, so the look is unchanged.

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a > 0.5) {
		if (same(c.rgb, from_0)) {
			c.rgb = to_0;
		} else if (same(c.rgb, from_1)) {
			c.rgb = to_1;
		} else if (same(c.rgb, from_2)) {
			c.rgb = to_2;
		} else if (same(c.rgb, from_3)) {
			c.rgb = to_3;
		}
		vec2 p = floor(UV / TEXTURE_PIXEL_SIZE);
		float t = floor(TIME * 10.0);
		vec2 px = TEXTURE_PIXEL_SIZE;
		bool is_edge = false;
		if (mode == 1 || mode == 2) {
			float k = mode == 1 ? 3.0 : 4.0;
			is_edge = texture(TEXTURE, UV + vec2(px.x * k, 0.0)).a < 0.5 || texture(TEXTURE, UV - vec2(px.x * k, 0.0)).a < 0.5
				|| texture(TEXTURE, UV + vec2(0.0, px.y * k)).a < 0.5 || texture(TEXTURE, UV - vec2(0.0, px.y * k)).a < 0.5;
		}
		bool is_outer = false;
		if (mode == 4) {
			// the true outer boundary: two neighbouring samples out in one direction are both empty (a 1 px dither is never empty at both)
			is_outer = (texture(TEXTURE, UV + vec2(px.x * 3.0, 0.0)).a < 0.5 && texture(TEXTURE, UV + vec2(px.x * 4.0, 0.0)).a < 0.5)
				|| (texture(TEXTURE, UV - vec2(px.x * 3.0, 0.0)).a < 0.5 && texture(TEXTURE, UV - vec2(px.x * 4.0, 0.0)).a < 0.5)
				|| (texture(TEXTURE, UV + vec2(0.0, px.y * 3.0)).a < 0.5 && texture(TEXTURE, UV + vec2(0.0, px.y * 4.0)).a < 0.5)
				|| (texture(TEXTURE, UV - vec2(0.0, px.y * 3.0)).a < 0.5 && texture(TEXTURE, UV - vec2(0.0, px.y * 4.0)).a < 0.5);
		}
		if (mode == 1 && is_edge && hash(vec2(p.x, floor(p.y / 3.0) + t)) > 0.5) {
			discard;
		} else if (mode == 2 && is_edge && mod(p.x + p.y, 9.0) < 4.0) {
			discard;
		} else if (mode == 3 && mod(floor((p.x - p.y + t) / 4.0), 3.0) < 1.0) {
			discard;
		} else if (mode == 4 && is_outer) {
			c.rgb = rim;
		} else if (mode == 5 && hash(floor(p / 3.0)) > 0.78) {
			discard;
		}
	}
	COLOR = c;
}
