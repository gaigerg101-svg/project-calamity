// Run 30 lane A (GG live 20:50: "the window cone reads like a lamp beam"): light that LANDS, it doesn't stream. A warm patch on the wall
// round a lit window and a small warm rectangle on the cobbles in front of it (game/fx/window_shafts.gd draws one quad per patch).
// Two alpha steps (the core and a 3 px rim with a ragged edge from noise), whole world pixels, one palette colour, no dither, no beam.
// (Replaces the God Rays+ wedge for windows; the wedge shader stays for canopy shafts: game/fx/shaders/window_shaft.gdshader.)
shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec4 warm : source_color = vec4(0.863, 0.604, 0.392, 1.0);  // yard_10 #dc9a64
uniform vec2 alphas = vec2(0.07, 0.13);  // rim, core
uniform vec4 rect = vec4(0.0, 0.0, 16.0, 16.0);  // world px: x, y, w, h of the core
uniform float rim = 3.0;

varying vec2 world_px;

float h1(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	world_px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(world_px);
	vec2 d = max(rect.xy - p, p - (rect.xy + rect.zw - 1.0));
	float out_by = max(d.x, d.y);  // <= 0 inside the core
	float jag = floor(h1(vec2(floor(p.x / 2.0), floor(p.y / 2.0))) * 2.0);  // a 0/1 px ragged rim
	float a = out_by <= 0.0 ? alphas.y : (out_by <= rim - jag ? alphas.x : 0.0);
	if (a <= 0.0) {
		discard;
	}
	COLOR = vec4(warm.rgb, a);
}
