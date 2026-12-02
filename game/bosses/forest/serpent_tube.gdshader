shader_type canvas_item;
// Run 45 lane B (GG, 22 Nov, "the Rot Serpent: gaps in the body, too much contrast"): the serpent's body as ONE continuous tube along the head's path, drawn per pixel (zero-mixel: every pixel is one
// palette colour, alpha 0 or 255, hard-edged scales; the only soft thing is the ordered 2x2 dither between two neighbouring tones). It cannot gap or overlap at a bend: each pixel asks "how far
// from the path, and how far along it?". The ramp is the head's own palette (grey-violet, low contrast), moss patches cool, the wounds hot seams across the body.
// The node is a Polygon2D at the world origin covering the body's box; `pts` is the path (equal arc steps, the neck first), `wound_s` / `wound_mode` the wounds.

uniform vec2 pts[48];
uniform int n_pts = 2;
uniform float step_len = 8.0;
uniform vec2 rad_k[7];  // (arc position, radius): the body's profile, neck to the tail's tip
uniform float floor_y = 860.0;
uniform float wound_s[12];
uniform int wound_mode[12];  // 0 none, 1 unlit, 2 lit, 3 dead
uniform int n_wounds = 0;
uniform float swell : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float dead_from_s = 99999.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float diss : hint_range(0.0, 1.0) = 0.0;
uniform float diss_feet = 0.0;
uniform float diss_h = 132.0;
uniform float r_add = 0.0;  // extra radius at the neck (the beaten heads have a wider cut), fading out over 50 px
uniform float cool : hint_range(0.0, 1.0) = 0.0;  // 1 = the beaten / dead look: the ramp one step down and no moss
// R58B begin: Run 58 lane B (BOSSES > R58 BOSS STANDARD): every one 0 by default, so the row OFF renders today's tube
uniform float r58_wave_amp = 0.0;  // px: a radius wave (a gulp) at arc position r58_wave_s, 18 px wide
uniform float r58_wave_s = 0.0;
uniform float r58_flash_s = 0.0;  // a blow on a bead: only +-r58_flash_r px of arc round it flash
uniform float r58_flash_r = 0.0;
// R63B: B1's telegraph: a hump's beads draw a dithered crimson-magenta silhouette edge from the head's rise (1), solid once it hurts (2). n 0 with the row OFF.
uniform float r63_arm_s[16];
uniform int r63_arm[16];
uniform int r63_n_arm = 0;
uniform vec3 r63_edge = vec3(0.7529412, 0.1647059, 0.3529412);  // #c02a5a (sRGB bytes; lin() on the way out)
// R58B end

varying vec2 wp;

const vec3 RAMP[7] = vec3[7](
	vec3(0.0509804, 0.0352941, 0.0705882),   // #0d0912 ink
	vec3(0.1137255, 0.1058824, 0.1607843),   // #1d1b29
	vec3(0.1607843, 0.1490196, 0.2117647),   // #292636
	vec3(0.2196078, 0.2000000, 0.2705882),   // #383345
	vec3(0.2941176, 0.2627451, 0.3411765),   // #4b4357
	vec3(0.3725490, 0.3294118, 0.3960784),   // #5f5465
	vec3(0.4588235, 0.3921569, 0.4352941));  // #75646f
const vec3 MOSS[5] = vec3[5](
	vec3(0.1294118, 0.2627451, 0.3019608),   // #21434d
	vec3(0.1725490, 0.3294118, 0.3568627),   // #2c545b
	vec3(0.2313725, 0.4000000, 0.4156863),   // #3b666a
	vec3(0.3137255, 0.4784314, 0.4627451),   // #507a76
	vec3(0.4156863, 0.5568627, 0.5137255));  // #6a8e83
const vec3 HOT = vec3(0.9098039, 0.5098039, 0.2274510);   // #e8823a
const vec3 HOT_LO = vec3(0.5411765, 0.2666667, 0.0627451); // #8a4410
const vec3 HOT_RIM = vec3(0.4784314, 0.1803922, 0.2274510); // #7a2e3a
const vec3 DEAD_SEAM = vec3(0.2313725, 0.1333333, 0.1215686); // #3b221f
const float BAY[4] = float[4](0.125, 0.625, 0.875, 0.375);

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// The project renders 2D in HDR (linear): the palette is written as sRGB bytes, so it goes through this on the way out.
vec3 lin(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, vec3(lessThan(c, vec3(0.04045))));
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float radius_at(float s) {
	float r = rad_k[0].y;
	for (int i = 0; i < 6; i++) {
		if (s >= rad_k[i].x) {
			float span = max(rad_k[i + 1].x - rad_k[i].x, 0.001);
			r = mix(rad_k[i].y, rad_k[i + 1].y, clamp((s - rad_k[i].x) / span, 0.0, 1.0));
		}
	}
	return r;
}

void fragment() {
	vec2 p = floor(wp) + vec2(0.5);
	float best = 1.0e9;
	float best_s = 0.0;
	vec2 best_q = vec2(0.0);
	vec2 best_t = vec2(1.0, 0.0);
	for (int i = 0; i < 47; i++) {
		if (i >= n_pts - 1) {
			break;
		}
		vec2 a = pts[i];
		vec2 ab = pts[i + 1] - a;
		float l2 = max(dot(ab, ab), 0.0001);
		float u = clamp(dot(p - a, ab) / l2, 0.0, 1.0);
		vec2 q = a + ab * u;
		float d = distance(p, q);
		if (d < best) {
			best = d;
			best_s = (float(i) + u) * step_len;
			best_q = q;
			best_t = ab * inversesqrt(l2);
		}
	}
	float r = radius_at(best_s) + r_add * (1.0 - smoothstep(0.0, 50.0, best_s));
	r += r58_wave_amp * exp(-((best_s - r58_wave_s) / 18.0) * ((best_s - r58_wave_s) / 18.0));  // R58B: the gulp (0 with the row OFF)
	float ahead = best_s < 0.01 ? max(0.0, -dot(p - pts[0], best_t)) : 0.0;  // past the first point toward the head: the head covers it; only a 7 px rounded lip is kept
	float r_cap = r * sqrt(max(0.0, 1.0 - (ahead / 7.0) * (ahead / 7.0)));
	if (best > r_cap || p.y > floor_y) {
		COLOR = vec4(0.0);
	} else {
		vec2 d2 = p - best_q;
		vec2 nd = d2 / max(r, 0.5);
		float nz = sqrt(max(0.0, 1.0 - dot(nd, nd)));
		vec3 n = vec3(nd, nz);
		vec3 L = normalize(vec3(-0.38, -0.78, 0.5));
		float lam = clamp(dot(n, L) * 0.95 + 0.12, 0.0, 1.0);
		float along = best_s;
		float across = dot(d2, vec2(-best_t.y, best_t.x));
		// scales: a lattice of diamonds (the path's own axes turned 33 degrees), 6 px a side
		float ua = (along * 0.84 + (across + 60.0) * 0.55) / 6.0;
		float va = (along * 0.84 - (across + 60.0) * 0.55) / 6.0;
		float fx = fract(ua) * 6.0;
		float fy = fract(va) * 6.0;
		float hsh = hash2(vec2(floor(ua), floor(va)));
		float tone = 1.0 + lam * 4.0;
		tone += (hsh - 0.5) * 0.9;  // each scale a little lighter or darker
		tone -= step(0.84, hash2(floor(p / 3.0) + vec2(3.0, 9.0))) * 0.9;  // a few darker specks (rot)
		if (fx < 1.0 || fy < 1.0) {
			tone -= 1.3;  // the seams between the scales
		} else if ((fx < 2.0 || fy < 2.0) && lam > 0.45) {
			tone += 0.6;  // the lit lip of a scale
		}
		// the dither between two tones
		ivec2 ip = ivec2(floor(p));
		float b = BAY[(ip.x & 1) + 2 * (ip.y & 1)];
		float lo = tone - 0.5 + b;
		int idx = clamp(int(floor(lo)), 0, 6);
		vec3 col = RAMP[idx];
		bool dead_zone = along > dead_from_s;
		float moss = hash2(floor(p / 7.0) + vec2(11.0, 5.0)) * 0.7 + hash2(floor(p / 3.0) + vec2(2.0, 17.0)) * 0.5;
		if (!dead_zone && cool < 0.5 && moss > 0.82 && nd.y < -0.2) {
			col = MOSS[clamp(int(floor(lo - 1.0)), 0, 3)];  // moss on the shoulders: patches of 7 px blocks eaten into by 3 px ones
		}
		if (dead_zone || cool > 0.5) {
			col = RAMP[clamp(idx - 1, 0, 6)];
		}
		// the wounds: a jagged seam across the body
		for (int k = 0; k < 12; k++) {
			if (k >= n_wounds) {
				break;
			}
			float da = along - wound_s[k];
			if (abs(da) < 9.0 && wound_mode[k] > 0) {
				float c = da + 0.32 * across + 1.8 * sin(across * 0.75 + float(k));
				float wide = 0.7 + swell * 0.9;
				if (wound_mode[k] == 3) {
					if (abs(c) < 1.2) {
						col = DEAD_SEAM;
					}
				} else if (wound_mode[k] == 4) {  // R58B: a dull ember (phase 1 with the row ON): the hot core gone, the low glow kept
					if (abs(c) < wide) {
						col = HOT_LO;
					} else if (abs(c) < wide + 1.1) {
						col = HOT_RIM;
					}
				} else if (wound_mode[k] == 1) {
					if (abs(c) < 1.1) {
						col = RAMP[0];
					} else if (abs(c) < 1.9) {
						col = RAMP[1];
					}
				} else {
					if (abs(c) < wide) {
						col = HOT;
					} else if (abs(c) < wide + 1.1) {
						col = HOT_LO;
					} else if (abs(c) < wide + 2.4 + pulse * 1.2) {
						col = mix(col, HOT_RIM, 0.75);
					}
				}
			}
		}
		// the silhouette: a one-pixel ink edge, a one-pixel rim light where the light grazes it
		if (best > r - 1.0) {
			col = RAMP[0];
		} else if (best > r - 2.0 && lam > 0.55 && cool < 0.5 && !dead_zone) {
			col = RAMP[6];
		}
		// R63B: the armed edge: the nearest bead along the arc decides (the beads sit ~28 px apart)
		if (r63_n_arm > 0 && best > r - 2.0) {  // armed (2): the outer px solid + the inner px dithered; arming (1): the outer px dithered only
			float nb = 1.0e9;
			int na = 0;
			for (int k = 0; k < 16; k++) {
				if (k >= r63_n_arm) {
					break;
				}
				float dk = abs(along - r63_arm_s[k]);
				if (dk < nb) {
					nb = dk;
					na = r63_arm[k];
				}
			}
			bool outer = best > r - 1.0;
			if ((na == 2 && (outer || b > 0.5)) || (na == 1 && outer && b > 0.5)) {
				col = r63_edge;
			}
		}
		float f58 = (r58_flash_r > 0.0 && abs(along - r58_flash_s) < r58_flash_r) ? 0.85 : 0.0;  // R58B: the struck bead only
		col = lin(mix(col, vec3(0.93, 0.77, 0.6), max(flash * 0.55, f58))) * tint.rgb;
		vec4 c = vec4(col, 1.0);
		if (diss > 0.0) {
			float n2 = hash2(floor(p / 2.0));
			float h = clamp((diss_feet - p.y) / max(diss_h, 1.0), 0.0, 1.0);
			float th = mix(n2, h, 0.5);
			float pp = diss * (1.0 + 0.14 * 2.0) - 0.14;
			if (th < pp - 0.14) {
				c.a = 0.0;
			} else if (th < pp - 0.042) {
				c = vec4(lin(vec3(0.54, 0.27, 0.06)), 1.0);
			} else if (th < pp) {
				c = vec4(lin(vec3(1.0, 0.71, 0.19)), 1.0);
			}
		}
		COLOR = c;
	}
}
