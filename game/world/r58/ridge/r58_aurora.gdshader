// Run 58 lane Y (row WORLD > R58 RIDGE; docs/goal58/RIDGE_PLAN.md v2 ruling 2): Run 37 A's aurora sky with a SOFT lower edge for the Snow Ridge.
// The same uniforms, folds, rays, colours and drift as game/shaders/snow_aurora.gdshader (SnowAurora.lit_at() reads none of this file: the
// Rime Wisp is lit exactly where it was). What changed: (1) each curtain fades IN over its lowest 18 px (it used to start at full strength:
// "a hard-edged green blob", the audit 0628); (2) the four levels are ordered-dithered across the whole step (4x4 Bayer), not only in its last
// 12 %, so a fade reads stippled-soft, never banded; (3) the violet fringe below the edge is half as dense; (4) the sky glows 20 % less (it
// never out-shines the hero or a danger). Whole pixels, additive, no alpha (translucency only by dither).
shader_type canvas_item;
render_mode blend_add, unshaded;
// Run 37 lane A item 3 (docs/goal37/SNOW_LOOK_RULES.md S5; Wikipedia "Aurora": a curtain's lower edge is abrupt, its upper edge fades, green in the middle, violet at the lower fringe):
// the aurora SKY: three curtains, each a HARD lower edge that folds slowly (sines of x and time), a soft upper fade, vertical ray columns, four flat colour bands (a violet fringe,
// green, teal, a blue fade). The intensity is quantised to 4 flat levels and dithered (4x4 Bayer) ONLY in the 0.12 around a level change, so every band is flat and only its edges are
// stippled. Whole pixels (floor of the rect's own pixels), additive, no alpha. `level` scales it (faint behind the Trail's clear windows, full on the ridge); `t` is a step counter
// (the script advances it 12 times a second), `x_off` the camera's slow drift in px.
uniform vec2 size = vec2(640.0, 360.0);
uniform float t = 0.0;
uniform float x_off = 0.0;
uniform float level : hint_range(0.0, 1.0) = 1.0;
uniform float base_y = 150.0;
uniform float drapes = 0.0;  // Run 40 B: 1 = the ridge's drapes (gaps, short and tall curtains, broad rays over an even hard edge); 0 = Run 37's sheet exactly (every other piece)
uniform vec3 c_low : source_color = vec3(0.24, 0.13, 0.31);
uniform vec3 c_a : source_color = vec3(0.08, 0.26, 0.20);
uniform vec3 c_b : source_color = vec3(0.08, 0.24, 0.31);
uniform vec3 c_hi : source_color = vec3(0.08, 0.13, 0.28);

float bayer(ivec2 p) {
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[(p.y & 3) * 4 + (p.x & 3)]) + 0.5) / 16.0;
}

void fragment() {
	vec2 p = floor(UV * size);
	float x = p.x + x_off;
	float inten = 0.0;
	vec3 col = vec3(0.0);
	float fringe = 0.0;
	for (int k = 0; k < 3; k++) {
		float fk = float(k);
		// the curtain's hard lower edge: two slow folds
		float ye = base_y - 28.0 * fk + mix(20.0, 26.0, drapes) * sin(x * 0.0085 + t * 0.03 + fk * 2.1) + mix(9.0, 11.0, drapes) * sin(x * 0.021 - t * 0.02 + fk * 1.3) + drapes * 4.0 * sin(x * 0.057 + t * 0.04 + fk);  // Run 40 B (drapes): deeper folds and small kinks
		// the curtain's extent varies SLOWLY along x (long drapes, short ones); the fast rays only streak the brightness inside it (vertical stripes, never spikes)
		float r_slow = 0.5 + 0.5 * sin(x * 0.0125 - t * 0.012 + fk * 0.9) * (0.7 + 0.3 * sin(x * 0.0041 + fk));
		float r_fast = 0.5 + 0.28 * sin(x * 0.31 + sin(x * 0.043 + t * 0.025) * 3.0 + fk * 1.7) + 0.22 * sin(x * 0.77 + sin(x * 0.091 - t * 0.02) * 2.0 + fk * 0.6);
		if (drapes > 0.5 && r_slow < 0.24) {
			continue;  // Run 40 B (drapes): gaps between the curtains (SNOW_AUDIT R7: it read as one even band)
		}
		float h = (drapes > 0.5 ? (26.0 + 120.0 * pow(r_slow, 1.4)) : (34.0 + 70.0 * r_slow)) * (k == 2 ? 0.7 : 1.0);  // (drapes): short and tall curtains side by side
		float d = ye - p.y;  // 0 at the hard lower edge, growing upward
		if (d < 0.0 && d > -5.0 && r_fast > 0.35) {
			// the rose-violet fringe glows BELOW the hard edge, stippled (never a line along it)
			float dens = (1.0 + d / 5.0) * (r_fast - 0.35) * 0.65 * (k == 2 ? 0.5 : 1.0);
			if (bayer(ivec2(p)) < dens) {
				fringe = max(fringe, 1.0);
			}
		}
		if (d < 0.0 || d > h) {
			continue;
		}
		float u = d / h;
		float soft = clamp(d / 18.0, 0.0, 1.0);  // R58: the lower edge fades in over 18 px
		soft = soft * soft * (3.0 - 2.0 * soft);
		// Run 40 B: broad rays (a fold every ~50 px) streak the drape ABOVE its hard lower edge; the bottom quarter glows even (the edge reads hard); was 0.8 + 0.2 * r_fast: a flat sheet
		float ray = 0.5 + 0.5 * sin(x * 0.12 + sin(x * 0.031 + t * 0.02 + fk) * 2.5 + fk * 1.9);
		float v = soft * (1.0 - u) * (1.0 - 0.3 * u) * (drapes > 0.5 ? mix(1.0, 0.3 + 0.7 * ray, clamp(u * 4.0, 0.0, 1.0)) : (0.8 + 0.2 * r_fast)) * (k == 2 ? 0.55 : 1.0);
		if (v > inten) {
			inten = v;
			col = u < 0.55 ? c_a : (u < 0.82 ? c_b : c_hi);
		}
	}
	float pulse = 0.85 + 0.15 * step(0.0, sin(t * 0.07));
	float s = inten * pulse * level * 4.0;
	float lv = floor(s);
	float fr = s - lv;
	if (bayer(ivec2(p)) < fr) {
		lv += 1.0;  // R58: the whole step dithered (a soft stippled fade, never a band edge)
	}
	lv = clamp(lv, 0.0, 4.0);
	vec3 outc = vec3(0.0);
	if (lv >= 1.0) {
		outc = col * (lv / 4.0) * 1.2;
	}
	if (fringe > 0.0 && lv < 1.0) {
		outc = c_low * level;
	}
	if (outc.r + outc.g + outc.b <= 0.0) {
		discard;
	}
	COLOR = vec4(outc, 1.0);
}
