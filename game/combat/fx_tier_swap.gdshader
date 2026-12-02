shader_type canvas_item;
// Run 03 A4: the tier palette of an attack effect. The pixelfx sheets are drawn in the school's 4 ramp colours (from_0..3); a weapon tier
// swaps those for its own palette colours (data/weapon_tiers.json "fx"). Exact colour match, nothing blended: alpha stays 0 or 255.
uniform vec3 from_0 : source_color;
uniform vec3 from_1 : source_color;
uniform vec3 from_2 : source_color;
uniform vec3 from_3 : source_color;
uniform vec3 to_0 : source_color;
uniform vec3 to_1 : source_color;
uniform vec3 to_2 : source_color;
uniform vec3 to_3 : source_color;

bool same(vec3 a, vec3 b) {
	vec3 d = abs(a - b);
	return d.r < 0.012 && d.g < 0.012 && d.b < 0.012;
}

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
	}
	COLOR = c;
}
