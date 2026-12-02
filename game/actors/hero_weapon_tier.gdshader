shader_type canvas_item;
// Run 03 A4: the weapon tiers on the rig hero. The sprite this shader sits on is an overlay of assets/approved/hero_rig/upper_wpn*.png (tier 1..3
// pixels) or upper_wpn4*.png (the big weapon of tier 4 and up): the same cells and pages as the upper sheet, one pixel per weapon pixel. R says
// which colour CLASS the pixel is (class = R * 255 / 16: hi, a, b, d, gold, gold_d, grip, grip_d, gem, wood, ink, dark); the tier gives each
// class a palette colour (c0..c11). mode 0 = the whole weapon; mode 1 = only the lit edge (class 0), on a sprite with an HDR self_modulate:
// the glowing edge of the big tiers. The mask is data, never drawn as it is.
uniform sampler2D mask_tex : filter_nearest;
uniform int mode = 0;
uniform vec3 c0 : source_color;
uniform vec3 c1 : source_color;
uniform vec3 c2 : source_color;
uniform vec3 c3 : source_color;
uniform vec3 c4 : source_color;
uniform vec3 c5 : source_color;
uniform vec3 c6 : source_color;
uniform vec3 c7 : source_color;
uniform vec3 c8 : source_color;
uniform vec3 c9 : source_color;
uniform vec3 c10 : source_color;
uniform vec3 c11 : source_color;

void fragment() {
	vec4 m = texture(mask_tex, UV);
	vec4 c = vec4(0.0);
	if (m.a > 0.5) {
		int k = int(floor(m.r * 255.0 / 16.0 + 0.01));
		vec3 col = c11;
		if (k == 0) { col = c0; }
		else if (k == 1) { col = c1; }
		else if (k == 2) { col = c2; }
		else if (k == 3) { col = c3; }
		else if (k == 4) { col = c4; }
		else if (k == 5) { col = c5; }
		else if (k == 6) { col = c6; }
		else if (k == 7) { col = c7; }
		else if (k == 8) { col = c8; }
		else if (k == 9) { col = c9; }
		else if (k == 10) { col = c10; }
		if (mode == 0 || k == 0) {
			c = vec4(col, 1.0);
		}
	}
	COLOR = c;
}
