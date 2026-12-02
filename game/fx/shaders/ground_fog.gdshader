// Run 30 lane A: ground fog that drifts and parts around the hero, on the 640x360 grid (GG drop 17 Nov, pick 1).
// Built from two GG-drop shaders, both licences kept:
//  - "Animated 2D Fog (Optional Pixelation)" by Tennisson, MIT, https://godotshaders.com/shader/procedural-2d-fog-with-pixelation/
//    (itself after Gonkee's fog, https://github.com/Gonkee/Gonkees-Shaders/blob/master/fog.shader): the value noise + fbm + domain warp.
//    SOURCE header kept: "AUTHOR: Tennisson / LICENSE: MIT (from the post's licence tag)"; credit in CREDITS.md.
//  - "Screen fog with camera offset" by sanlor, CC0, https://godotshaders.com/shader/screen-fog-with-camera-offset/: the idea of anchoring
//    the noise to the world, not the screen (here: the noise reads WORLD pixels, so the fog never slides with the camera).
// Our changes (the GG-drop rules): world pixels only (floor), time stepped (no sub-pixel drift), the density cut into 3 alpha steps (no
// gradient, no dither), one colour from art/palette.json, masked to the ground band, parted by the hero and a short wake (a uniform ring
// of his last positions; see game/fx/ground_fog.gd).
shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec4 fog_color : source_color = vec4(0.506, 0.451, 0.651, 1.0);  // dream_06 #8173a6
uniform vec3 alphas = vec3(0.20, 0.34, 0.48);  // the 3 steps (thin, mid, core)
uniform vec3 thresholds = vec3(0.46, 0.56, 0.66);  // density cut-offs, ascending
uniform float floor_y = 320.0;  // world px: the walk line
uniform float band_h = 40.0;  // px above the floor the fog reaches (its top is ragged)
uniform float below = 8.0;  // px under the floor line it still covers
uniform float scale = 46.0;  // px per noise cell (big blobs: >= 8 px edges)
uniform float step_hz = 6.0;  // the drift moves in whole-pixel steps this many times a second
uniform vec2 drift_px_s = vec2(7.0, 0.0);  // px a second, layer 1 (layer 2 runs back at half)
uniform float part_r = 26.0;  // px: the hole round the hero's feet
uniform float part_cut = 0.55;  // density removed at the centre
uniform bool soft_edges = false;  // Run 31 A (F's ask, the B1 critic: hard fog stripes): an ordered 2x2 dither across each step's edge
uniform float dither_amp = 0.05;  // how far (in density) the dither reaches either side of a threshold
uniform vec4 trail[12];  // xy = world px, z = strength 0..1 (1 = now), w unused

varying vec2 world_px;

float rand(vec2 coord) {
	return fract(sin(dot(coord, vec2(56.0, 78.0)) * 1000.0) * 1000.0);
}

float noise(vec2 coord) {
	vec2 i = floor(coord);
	vec2 f = fract(coord);
	float a = rand(i);
	float b = rand(i + vec2(1.0, 0.0));
	float c = rand(i + vec2(0.0, 1.0));
	float d = rand(i + vec2(1.0, 1.0));
	vec2 cubic = f * f * (3.0 - 2.0 * f);
	return mix(a, b, cubic.x) + (c - a) * cubic.y * (1.0 - cubic.x) + (d - b) * cubic.x * cubic.y;
}

float fbm(vec2 coord) {
	float value = 0.0;
	float s = 0.5;
	for (int i = 0; i < 3; i++) {
		value += noise(coord) * s;
		coord *= 2.0;
		s *= 0.5;
	}
	return value;
}

void vertex() {
	world_px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(world_px);
	float t = floor(TIME * step_hz) / step_hz;
	vec2 o1 = floor(drift_px_s * t);
	vec2 o2 = floor(-drift_px_s * 0.5 * t + vec2(0.0, 3.0 * sin(t * 0.3)));
	vec2 q = (p - o1) / vec2(scale * 3.2, scale * 0.35);  // GG 20:50: long horizontal wisps, not puffs (x stretched, y squeezed)
	vec2 warp = vec2(fbm((p - o2) / vec2(scale * 5.0, scale * 0.8)), 0.0);
	float dens = fbm(q + warp * 0.9);
	// the band: full on the ground, thinning upward with a ragged top (the noise itself is the edge)
	float h = (floor_y - p.y) / band_h;  // 0 at the floor, 1 at the band's top
	dens -= clamp(h, 0.0, 1.4) * 0.55;  // thins fast upward: a low band hugging the walk line
	dens -= step(1.0 + 0.25 * noise(vec2(p.x / 21.0, 3.0)), h);  // nothing above the band's (flat-ish, ragged) top
	dens -= step(below - 6.0 + 8.0 * noise(vec2(p.x / 13.0, 7.0)), p.y - floor_y);  // a ragged lower edge, never a ruler line
	// the hero parts it: each ring point removes density in a radius pushed out by the noise (a torn hole, never a circle)
	float cut = 0.0;
	for (int i = 0; i < 12; i++) {
		vec4 tp = trail[i];
		if (tp.z <= 0.0) {
			continue;
		}
		vec2 d = (p - tp.xy) * vec2(1.0, 0.62);  // a tall hole: his whole body (centre 20 px over his feet)
		float r = part_r * (0.55 + 0.45 * tp.z) * (0.75 + 0.5 * noise(p / 9.0 + vec2(float(i) * 3.1, 0.0)));
		cut = max(cut, (1.0 - clamp(length(d) / r, 0.0, 1.0)) * tp.z);
	}
	dens -= cut * part_cut * 1.6;
	if (soft_edges) {
		// a 2x2 Bayer offset on world pixels: near a threshold the step alternates pixel by pixel (whole pixels, never a gradient)
		float bayer = mod(p.x, 2.0) * 0.5 + mod(p.y, 2.0) * 0.25 + (mod(p.x + p.y, 2.0) > 0.5 ? 0.0 : 0.125);
		dens += (bayer - 0.4375) * dither_amp * 2.0;
	}
	float level = step(thresholds.x, dens) + step(thresholds.y, dens) + step(thresholds.z, dens);
	float a = level < 0.5 ? 0.0 : (level < 1.5 ? alphas.x : (level < 2.5 ? alphas.y : alphas.z));
	COLOR = vec4(fog_color.rgb, a);
}
