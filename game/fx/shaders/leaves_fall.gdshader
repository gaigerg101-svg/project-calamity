// Run 30 lane A: falling leaves on the 640x360 grid (GG drop 17 Nov, pick 4, for F's Forest motes).
// After: "Wind Driven Falling Particles (leaves, petals, feathers...)" by ProfesorShader, CC0,
// https://godotshaders.com/shader/wind-driven-falling-particles-leaves-petals-feathers/ (SOURCE header kept: "AUTHOR: ProfesorShader /
// LICENSE: CC0 (from the post's licence tag)"): its model (a seeded leaf falls under gravity, pushed by a wind that changes with time,
// tumbling as it goes). The original is a 3D GPU particle shader that ROTATES each leaf: banned here (zero-mixel: never rotate in Godot).
// Ours is a canvas_item pass over one rectangle: each leaf a 3-8 px whole-pixel shape that swaps between flat (5x2), slanted (3x3) and edge-on
// (1x3) poses to tumble, positions in whole world pixels, time stepped, 2 palette colours (lit / shade), no alpha ramps, no dots.
shader_type canvas_item;
render_mode unshaded;

uniform vec4 lit : source_color = vec4(0.541, 0.635, 0.561, 1.0);  // hollow #8aa28f
uniform vec4 shade : source_color = vec4(0.231, 0.4, 0.416, 1.0);  // hollow #3b666a
uniform vec2 area = vec2(640.0, 220.0);  // px: the rectangle the leaves fall through (the node's polygon)
uniform int count = 18;
uniform float fall_px_s = 14.0;
uniform float wind_px_s = 9.0;
uniform float sway_px = 6.0;
uniform float step_hz = 10.0;
uniform float seed = 3.0;

varying vec2 local_px;

float h1(float n) {
	return fract(sin(n * 91.345 + seed * 7.13) * 47453.5453);
}

void vertex() {
	local_px = VERTEX;
}

void fragment() {
	vec2 p = floor(local_px);
	float t = floor(TIME * step_hz) / step_hz;
	vec4 col = vec4(0.0);
	for (int i = 0; i < 32; i++) {
		if (i >= count) {
			break;
		}
		float fi = float(i);
		float speed = fall_px_s * (0.7 + 0.6 * h1(fi));
		float life = area.y / speed;
		float tt = t + h1(fi + 11.0) * life;
		float k = mod(tt, life);
		float gust = sin(tt * 0.4 + h1(fi + 3.0) * 6.0) * 0.5 + 0.5;
		vec2 c = vec2(h1(fi + 5.0) * area.x + k * wind_px_s * gust + sin(tt * 1.7 + fi) * sway_px, k * speed);
		c.x = mod(c.x, area.x);
		c = floor(c);
		vec2 d = p - c;
		int pose = int(mod(floor(tt * 3.0 + fi), 3.0));
		bool on_leaf = false;
		bool is_lit = false;
		if (pose == 0) {  // flat: a 5 x 2 leaf (its upper edge lit)
			on_leaf = (d.y == 0.0 && d.x >= 1.0 && d.x <= 4.0) || (d.y == 1.0 && d.x >= 0.0 && d.x <= 3.0);
			is_lit = d.y == 0.0;
		} else if (pose == 1) {  // slanted: a 3 x 3 diagonal, 2 thick
			on_leaf = (d.x >= 0.0 && d.x <= 2.0 && d.y >= 0.0 && d.y <= 2.0 && abs(d.x - d.y) <= 1.0);
			is_lit = d.x > d.y;
		} else {  // edge-on: 1 x 3
			on_leaf = d.x == 0.0 && d.y >= 0.0 && d.y <= 2.0;
			is_lit = d.y == 0.0;
		}
		if (on_leaf) {
			col = is_lit ? lit : shade;
			break;
		}
	}
	if (col.a < 0.5) {
		discard;
	}
	COLOR = vec4(col.rgb, 1.0);
}
