shader_type canvas_item;
render_mode unshaded;
// Run 10 lane E: the one shared final grade (PostGrade, CanvasLayer 38). Reads the screen at native size with NEAREST sampling (one screen
// pixel = one texel: no blur, no scale, no filtering). Every pixel's colour goes through the same fixed curve, so one colour in always
// gives one colour out (nothing is mixed from neighbours):
//   SHADOW INK  dark colours (perceptual luma under ~0.4) lean towards the hue of the palette's ink #1a1526 at their own lightness:
//               the navy stone, the night sky and the shade of every sprite share one violet-black family. Lights are untouched.
//   VIGNETTE    the corners drop in 2 flat bands; the band edges are a 4x4 ordered dither, never a gradient.
// HDR values over 1.0 (emissive effects, the glow source) pass through unchanged.
//   TRUE GLOW   Run 13 lane D (docs/design/GLOW.md): every pixel over glow_thr is a light. This pass gathers them round each pixel at native
//               640x360 (one texel = one game pixel, whole-pixel offsets, so the integer upscale keeps it crisp) and adds the result back. The
//               built-in glow works on coarse mips, where a 1 px line disappears; this one is weighted per pixel, so thin shapes glow too.
//               glow_mode: 0 none, 1 smooth, 2 flat bands, 3 ordered dither, 4 stepped rings with dithered borders (Run 16, the default). A light outside his body box is held back on him (hero_keep).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec3 ink = vec3(0.102, 0.082, 0.149);  // #1a1526 in sRGB
uniform float shadow_amt : hint_range(0.0, 1.0) = 0.2;
uniform float vig_inner : hint_range(0.0, 2.0) = 1.02;  // band 1 starts at this elliptical distance (1.0 = the middle of an edge, ~1.35 a corner)
uniform float vig_outer : hint_range(0.0, 2.0) = 1.2;
uniform float vig_1 : hint_range(0.0, 0.5) = 0.05;
uniform float vig_2 : hint_range(0.0, 0.5) = 0.1;

// Run 13 lane D (K10): the room's mood: saturation, contrast round mid grey and a tint, on the graded colour (never on the glow added after).
uniform float mood_sat = 1.0;
uniform float mood_contrast = 1.0;
uniform vec3 mood_tint = vec3(1.0);
uniform int glow_mode = 0;
uniform float glow_thr = 1.15;
uniform float glow_cap = 3.0;      // one pixel counts for at most this much
uniform float glow_gain = 1.0;
uniform float glow_max = 0.55;      // the added light tends to this, however much is gathered (linear)
uniform float glow_levels = 6.0;   // steps of the band and dither looks
uniform vec4 hero_box = vec4(-1000.0, -1000.0, -999.0, -999.0);  // his body on screen: x0, y0, x1, y1
uniform float hero_keep = 0.2;
// Lead (b2): a boss's glow (Desire's wings, her shield) may glow, but never brighter than his rim: inside its box her lit pixels are scaled down to
// boss_cap and the glow they throw counts for boss_keep.
uniform vec4 boss_box = vec4(-1000.0, -1000.0, -999.0, -999.0);
uniform float boss_cap = 0.6;
uniform float boss_keep = 0.15;  // critic b3: her shield's glow
uniform float own_keep = 0.3;      // light that starts on his own body (trim, the aura's roots): "his trim may glow a little", never a lamp
uniform vec3 own_hue = vec3(-1.0);  // the trim's colour / its brightest channel: on him only that colour counts (a lit yellow coat is not a light)
uniform float own_thr = 1.3;       // on his body only marked trim counts: a lit coat must never pass for a light (critic b1: he bloomed under his key)
const int GLOW_R = 11;
// Point glows: a light with no pixels of its own, so a locked drawing keeps its art and only the glow round it takes this colour (Ichor: deep amber).
uniform vec4 glow_pts[8];   // screen x, y, energy, unused
uniform int glow_pts_n = 0;
uniform vec3 glow_pts_col = vec3(1.0, 0.33, 0.02);

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

float luma(vec3 s) {
	return dot(s, vec3(0.299, 0.587, 0.114));
}

float max3(vec3 c) {
	return max(c.r, max(c.g, c.b));
}

bool in_box(vec2 p) {
	return p.x >= hero_box.x && p.y >= hero_box.y && p.x <= hero_box.z && p.y <= hero_box.w;
}

// The light gathered at pixel `px`: acc_out from sources outside his body box, acc_in from sources on him (his own trim).
void gather(ivec2 px, vec2 inv, out vec3 acc_out, out vec3 acc_in) {
	acc_out = vec3(0.0);
	acc_in = vec3(0.0);
	for (int dy = -GLOW_R; dy <= GLOW_R; dy++) {
		for (int dx = -GLOW_R; dx <= GLOW_R; dx++) {
			ivec2 q = px + ivec2(dx, dy);
			vec2 uv = (vec2(q) + 0.5) * inv;
			if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
				continue;
			}
			vec3 c = textureLod(screen_tex, uv, 0.0).rgb;
			float m = max3(c);
			if (m <= glow_thr) {
				continue;
			}
			float r2 = float(dx * dx + dy * dy);
			float fade = 1.0 - r2 / float((GLOW_R + 1) * (GLOW_R + 1));  // round, and zero at its edge: a square kernel left a flat cut on a bolt's halo (pass 3 catch)
			if (fade <= 0.0) {
				continue;
			}
			// Run 16 C s4 (own grade of the dark room: "each glow is still a DISC round a thin vein"; GG: glows that hug their source): the stepped
			// look gathers from close by only. The wide term reached 11 px, so every lit pixel of a thin shape threw a disc and a vein sat in the
			// middle of a round blob; at this reach the halo is a band about 5 px wide that follows the shape of whatever is lit.
			float wide = glow_mode == 4 ? 0.05 * exp2(-r2 * 0.085) : 0.03 * exp2(-r2 * 0.024);
			float w = (0.16 * exp2(-r2 * 0.14) + wide) * fade * fade;
			vec3 e = pow(c / m, vec3(1.15)) * min(m - glow_thr, glow_cap) * w;  // the small power keeps the glow's hue a little more saturated than its source
			vec2 qc = vec2(q) + 0.5;
			if (qc.x >= boss_box.x && qc.y >= boss_box.y && qc.x <= boss_box.z && qc.y <= boss_box.w) {
				e *= boss_keep;
			}
			if (in_box(vec2(q) + 0.5)) {
				if (m > own_thr && distance(c / m, own_hue) < 0.12) {
					acc_in += e;
				}
			} else {
				acc_out += e;
			}
		}
	}
}

void fragment() {
	vec4 src = textureLod(screen_tex, SCREEN_UV, 0.0);
	vec3 lin = src.rgb;
	vec3 s = pow(clamp(lin, 0.0, 1.0), vec3(1.0 / 2.2));
	float y = luma(s);
	float w = (1.0 - smoothstep(0.10, 0.42, y)) * shadow_amt;
	float iy = max(luma(ink), 0.001);
	vec3 inked = clamp(ink * (y / iy), 0.0, 1.0);
	s = mix(s, inked, w);
	s = mix(vec3(luma(s)), s, mood_sat);
	s = clamp((s - 0.5) * mood_contrast + 0.5, 0.0, 1.0) * mood_tint;
	// vignette: elliptical distance (1.0 at the middle of each edge... corners ~1.41), 2 dithered bands
	vec2 p = (SCREEN_UV - 0.5) * 2.0;
	float d = length(p * vec2(1.0, 0.9));
	ivec2 px = ivec2(FRAGCOORD.xy);
	float b = (BAYER[(px.y & 3) * 4 + (px.x & 3)] + 0.5) / 16.0;
	float dd = d + (b - 0.5) * 0.05;
	float v = dd > vig_outer ? vig_2 : (dd > vig_inner ? vig_1 : 0.0);
	s *= 1.0 - v;
	vec3 out_lin = pow(s, vec3(2.2));
	// HDR (emissive) channels pass through, only darkened by the vignette
	out_lin = mix(out_lin, lin * (1.0 - v), step(1.0, lin));
	vec2 pb = vec2(px) + 0.5;
	if (glow_mode > 0 && max3(lin) > 1.0 && pb.x >= boss_box.x && pb.y >= boss_box.y && pb.x <= boss_box.z && pb.y <= boss_box.w) {
		out_lin = lin / max3(lin) * boss_cap;  // her light keeps its hue at the brightness of his rim, never above
	}
	if (glow_mode > 0 && max3(lin) <= glow_thr) {
		vec3 a_out;
		vec3 a_in;
		gather(px, SCREEN_PIXEL_SIZE, a_out, a_in);
		vec2 pc = vec2(px) + 0.5;
		float dist = length(max(max(hero_box.xy - pc, pc - hero_box.zw), vec2(0.0)));
		for (int i = 0; i < glow_pts_n; i++) {
			vec2 d = pc - glow_pts[i].xy;
			float r2 = dot(d, d);
			// Run 16 C s4 (own still of the dark room: the veins' discs were THIS term, a round falloff 25 px wide round one point per vein, not
			// the gather above): in the stepped look a point glow is a small ember at its point (about 7 px), and the vein's own lit pixels,
			// gathered above, make the band that follows its shape.
			float pt = glow_mode == 4 ? 0.6 * exp2(-r2 * 0.22) + 0.25 * exp2(-r2 * 0.09) : 0.6 * exp2(-r2 * 0.05) + 0.25 * exp2(-r2 * 0.02);
			a_out += glow_pts_col * glow_pts[i].z * pt;
		}
		vec3 acc = a_out * mix(hero_keep, 1.0, smoothstep(0.0, 6.0, dist)) + a_in * own_keep;
		float amount = max3(acc) * glow_gain;
		if (amount > 0.0005) {
			vec3 hue = acc / max3(acc);
			float j = glow_max * (1.0 - exp(-amount / glow_max));
			if (glow_mode == 4) {
				// Run 16 C (GG: "glows today are smooth round blobs"): STEPPED RINGS. The glow is cut to 3 flat levels (even to the eye), and only
				// in the last 30% before the next level up does the ordered dither decide between the two: flat rings in the light's own colour
				// with a dithered border a pixel or two wide, and a dithered fringe where the glow ends. No ramp anywhere.
				float js = pow(j, 1.0 / 2.2) * 4.0;
				float fl = floor(js);
				float fr = js - fl;
				if (fr > 0.7 && (fr - 0.7) / 0.3 > b) {
					fl += 1.0;
				}
				j = pow(fl / 4.0, 2.2);
			} else if (glow_mode >= 2) {
				float js = pow(j, 1.0 / 2.2) * glow_levels;  // steps are even to the eye, so work in display space
				js = glow_mode == 2 ? floor(js + 0.5) : floor(js + b);
				j = pow(js / glow_levels, 2.2);
			}
			out_lin += hue * j;
		}
	}
	COLOR = vec4(out_lin, 1.0);
}
