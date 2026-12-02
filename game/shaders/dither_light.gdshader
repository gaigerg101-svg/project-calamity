shader_type canvas_item;
render_mode blend_add, unshaded;
// Run 18 lane C: pixel-art light, ADDED: an ordered 4x4 Bayer dither whose density (0..16 of 16) sets how much of a shape is lit.
// shape 0 = a shaft: a band `width` px wide that leans `lean` px left per px down, density from dens_top (its top) to dens_bottom
//           (its bottom), half density in its `soft` px sides;
// shape 1 = a pool: an oval on the floor, `width` wide and `size.y` deep, density dens_top, half at its rim;
// shape 2 = fog: bands `size.y` tall whose height waves along x and scroll by `scroll` px, density dens_top at the bottom, 0 at the top.
// The dither is fixed to the rect's own pixels (whole px): it never crawls. `level` (0..1) scales the density (clouds), `flash` adds.
uniform int shape = 0;
uniform vec2 size = vec2(64.0, 64.0);
uniform float width = 34.0;
uniform float lean = 0.42;
uniform float soft = 3.0;
uniform float dens_top = 8.0;
uniform float dens_bottom = 2.0;
uniform float level = 1.0;
uniform float flash = 0.0;
uniform float scroll = 0.0;
uniform float phase = 0.0;
uniform vec4 tint : source_color = vec4(0.11, 0.09, 0.22, 1.0);
// Run 19 lane C (GG's 02_hall: the shaft behind Desire read as "a dark dotted backing patch", a box): a shaft can be SOLID banded light
// instead of a sparse dither: every pixel lit, the tint stepped from solid_top (its top) to solid_bottom (its bottom) in solid_steps hard
// bands, only its 2 px sides dithered at half. No dot pattern inside it. solid_steps 0 = the Run 18 dither.
uniform int solid_steps = 0;
uniform float solid_top = 0.5;
uniform float solid_bottom = 0.18;

float bayer(ivec2 p) {
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return float(m[(p.y & 3) * 4 + (p.x & 3)]);
}

void fragment() {
	vec2 lp = floor(UV * size);
	ivec2 ip = ivec2(lp);
	float d = 0.0;
	float solid_lv = -1.0;
	if (shape == 0) {
		float span = ceil(lean * size.y);
		float xl = span - floor(lean * lp.y);
		float dx = lp.x - xl;
		if (dx >= 0.0 && dx < width) {
			float k = lp.y / max(1.0, size.y);
			d = round(mix(dens_top, dens_bottom, k) * level + 6.0 * flash);
			if (dx < soft || width - 1.0 - dx < soft) { d = floor(d * 0.5); }
			if (solid_steps > 0) {
				float n = float(solid_steps);
				float band = min(floor(k * n), n - 1.0) / max(1.0, n - 1.0);
				float lv = mix(solid_top, solid_bottom, band) * level + 0.5 * flash;
				bool edge = dx < 2.0 || width - 3.0 < dx;
				if (edge && ((ip.x + ip.y) & 1) == 1) { lv = 0.0; }
				solid_lv = lv;
			}
		}
	} else if (shape == 1) {
		vec2 c = vec2(size.x * 0.5, 0.0);
		float half_w = width * 0.5 - lp.y * 3.0;
		float ax = abs(lp.x - c.x);
		if (ax < half_w) {
			d = round(dens_top * level + 5.0 * flash);
			if (ax > half_w - 5.0) { d = floor(d * 0.5); }
		}
	} else if (shape == 3) {
		// Run 19 C: the dawn rising: solid light from the bottom of the rect up, in solid_steps hard bands, solid_top at the bottom
		// (the horizon) to solid_bottom at the top edge; the top band's last 2 rows dithered at half
		float n = float(max(solid_steps, 1));
		float up = size.y - 1.0 - lp.y;
		float band = min(floor(up / max(1.0, size.y / n)), n - 1.0) / max(1.0, n - 1.0);
		float lv = mix(solid_top, solid_bottom, band) * level;
		if (lp.y < 2.0 && ((ip.x + ip.y) & 1) == 1) { lv = 0.0; }
		solid_lv = lv;
	} else {
		float x = lp.x + scroll;
		float wave = sin(x * 6.2831853 * 3.0 / 1024.0 + phase) + sin(x * 6.2831853 * 7.0 / 1024.0);
		float hgt = floor(3.0 + 3.0 * wave);
		float dy = size.y - 1.0 - lp.y;
		if (dy < hgt) { d = 4.0 - floor(dy * 0.5); }
	}
	if (solid_lv >= 0.0) {
		COLOR = solid_lv > 0.0 ? vec4(tint.rgb * solid_lv, 1.0) : vec4(0.0, 0.0, 0.0, 0.0);
	} else if (bayer(ip) < d) {
		COLOR = vec4(tint.rgb, 1.0);
	} else {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	}
}
