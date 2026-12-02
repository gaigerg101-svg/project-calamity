// Run 30 lane A: cloud shadows drifting over the ground (GG drop 17 Nov, pick 3b), on the 640x360 grid.
// Built from: "Animated Grassy Wind or Cloud Shadow Pixel Patches Overlay" by thatisuday, CC0,
// https://godotshaders.com/shader/animated-grassy-wind-or-cloud-shadow-pixel-patches-overlay/ (SOURCE header kept: "AUTHOR: thatisuday /
// LICENSE: CC0 (from the post's licence tag)"): the hashed value noise, the patches stretched along x in bands, the binary mask.
// Our changes: WORLD pixels instead of SCREEN_UV (the patches stay on the ground when the camera moves), the drift in whole pixels stepped
// in time, no rotation (flat ground in a side view), two mask levels (the patch and its thinner rim) instead of one, one dark palette colour.
shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec4 shade : source_color = vec4(0.102, 0.082, 0.149, 1.0);  // night #1a1526
uniform vec2 alphas = vec2(0.12, 0.22);
uniform float threshold = 0.58;
uniform float rim = 0.05;
uniform float patch_w = 140.0;  // px
uniform float band_h = 6.0;  // px
uniform float speed_px_s = 6.0;
uniform float step_hz = 4.0;

varying vec2 world_px;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(a, b, u.x) + (c - a) * u.y * (1.0 - u.x) + (d - b) * u.x * u.y;
}

void vertex() {
	world_px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float t = floor(TIME * step_hz) / step_hz;
	vec2 p = floor(world_px) - vec2(floor(t * speed_px_s), 0.0);
	float band = floor(p.y / band_h);
	float n = noise(vec2(p.x / patch_w, band * 0.12)) * 0.85 + hash(vec2(band, 19.0)) * 0.15;
	float a = n > threshold + rim ? alphas.y : (n > threshold ? alphas.x : 0.0);
	COLOR = vec4(shade.rgb, a);
}
