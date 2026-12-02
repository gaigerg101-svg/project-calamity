// Run 30 lane A: a lit window's light falling on the wall below it and the cobbles (GG drop 17 Nov, pick 2), on the 640x360 grid.
// Built from: "Pixelated God Rays+" by Leo Volcano, CC0, https://godotshaders.com/shader/pixelated-god-rays-2/ (SOURCE header kept:
// "AUTHOR: Leo Volcano / LICENSE: CC0 (from the post's licence tag)"), itself after godotshaders.com/shader/god-rays and
// godotshaders.com/shader/god-rays-2d-godot-v4-4-1/: the rays as noise along the beam's cross axis, a slow sway, the edge fade.
// Our changes (the GG-drop rules): dither removed; no screen texture (a plain blend over what is behind, so it can never re-tint the
// hero or a crimson tell); world pixels only; the sway stepped in time; the alpha cut into 3 steps; one warm colour from art/palette.json;
// the beam is a wedge in world space from the window's sill down to the floor (Polygon2D, see game/fx/window_shafts.gd).
shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec4 ray_color : source_color = vec4(0.863, 0.604, 0.392, 1.0);  // yard_10 #dc9a64
uniform vec3 alphas = vec3(0.10, 0.17, 0.24);
uniform vec3 thresholds = vec3(0.30, 0.50, 0.70);
uniform vec2 src = vec2(0.0, 0.0);  // world px: the sill's centre
uniform vec2 dir = vec2(0.25, 1.0);  // the beam's direction (normalised in the shader)
uniform float half_w = 6.0;  // px at the sill
uniform float spread = 0.35;  // px of half-width gained per px of length
uniform float length_px = 90.0;
uniform float ray_density = 0.22;  // rays per px across
uniform float step_hz = 4.0;
uniform float seed = 5.0;

varying vec2 world_px;

float rand(float n) {
	return fract(sin(n * 12.9898 + seed) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	float u = f * f * (3.0 - 2.0 * f);
	return mix(rand(i), rand(i + 1.0), u);
}

void vertex() {
	world_px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(world_px) + vec2(0.5);
	vec2 d = normalize(dir);
	vec2 n = vec2(-d.y, d.x);
	float along = dot(p - src, d);
	float across = dot(p - src, n);
	float w = half_w + along * spread;
	float inside = step(0.0, along) * step(along, length_px) * step(abs(across), w);
	float t = floor(TIME * step_hz) / step_hz;
	float u = across / max(w, 1.0);  // -1..1 across the beam: the rays fan out from the sill
	float rays = noise1(u * (w * ray_density) / max(1.0, w / half_w) * 3.0 + sin(t * 0.4) * 0.6) * 0.75
		+ noise1(u * 9.0 - t * 0.3) * 0.25;
	float fade = (1.0 - along / length_px) * (1.0 - abs(u) * 0.6);
	float v = rays * fade * inside;
	float level = step(thresholds.x, v) + step(thresholds.y, v) + step(thresholds.z, v);
	float a = level < 0.5 ? 0.0 : (level < 1.5 ? alphas.x : (level < 2.5 ? alphas.y : alphas.z));
	COLOR = vec4(ray_color.rgb, a);
}
