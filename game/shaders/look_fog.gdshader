shader_type canvas_item;
render_mode blend_add, unshaded;
// Run 36 lane L item 3 (docs/goal36/LIGHT_RULES.md L3, L7): a drifting FOG BAND for the air between the depth planes. One additive rectangle `size` px, whole
// pixels only: a density profile (a band whose middle waves along x, thinning to nothing at its top and bottom, modulated slowly along x) turned into
// 3 flat additive steps (a faint tint, a bit more, the most; one pixel of Bayer dither on each step's edge), so there is no smooth gradient and no dot grid (zero-mixel;
// GroundFog's accepted look); the dither is fixed to the rect's own pixels
// (the rect follows the camera in whole pixels), the CLOUD moves under it: `scroll` is whole pixels (GDScript: floor of the camera x x parallax + drift).
// Additive, so in a dark place it reads as mist catching the light, and it can never darken anything or hide a tell (it only adds a faint tint).

uniform vec2 size = vec2(704.0, 48.0);
uniform vec3 tint : source_color = vec3(0.10, 0.17, 0.18);
uniform float dens = 0.5;      // peak density 0..1 (the share of lit dither cells at the band's middle)
uniform float scroll = 0.0;
uniform float phase = 0.0;

float bayer(ivec2 p) {
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return float(m[(p.y & 3) * 4 + (p.x & 3)]);
}

void fragment() {
	vec2 lp = floor(UV * size);
	float x = lp.x + scroll;
	float c = 0.5 + 0.2 * sin(x * 6.2831853 / 620.0 + phase) + 0.09 * sin(x * 6.2831853 / 173.0 + phase * 1.7);
	float prof = pow(clamp(1.0 - abs(UV.y - c) * 3.2, 0.0, 1.0), 1.5);
	// wisps, not a slab: the density breaks into patches along x (smoothstep over two slow sines)
	float n = smoothstep(-0.15, 0.6, 0.5 + 0.5 * sin(x * 6.2831853 / 410.0 + phase * 0.6) * sin(x * 6.2831853 / 263.0 + 1.3 + phase));
	float d = prof * n * dens;
	// THREE FLAT STEPS (GroundFog's rule, GG: "alpha stepped to 3 levels"): no dot grid. Each step's edge is dithered over one pixel so it is not a hard contour.
	d += (bayer(ivec2(lp)) / 16.0 - 0.47) * 0.07;
	float level = d < 0.1 ? 0.0 : (d < 0.28 ? 0.4 : (d < 0.5 ? 0.7 : 1.0));
	if (level > 0.0) {
		COLOR = vec4(tint * level, 1.0);
	} else {
		COLOR = vec4(0.0);
	}
}
