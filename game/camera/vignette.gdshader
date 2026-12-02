shader_type canvas_item;
render_mode unshaded;
// Run 14 lane B: the vignette pulse. Ink pixels at the edge of the screen, placed by a 4x4 ordered dither (alpha is 0 or 1: zero-mixel rule 3); `amount` 0..1
// in whole steps is how far in it reaches. The middle of the screen (where he stands) is never touched.

uniform vec3 ink = vec3(0.043, 0.035, 0.071);
uniform float amount = 0.0;
uniform float reach = 0.55;
const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	ivec2 px = ivec2(FRAGCOORD.xy);
	float b = (BAYER[(px.y & 3) * 4 + (px.x & 3)] + 0.5) / 16.0;
	vec2 q = (FRAGCOORD.xy - vec2(320.0, 180.0)) / vec2(320.0, 180.0);
	float edge = max(abs(q.x), abs(q.y) * 0.9) * 0.6 + length(q) * 0.4;  // 0 in the middle, about 1 at the border
	float d = clamp((edge - (1.0 - reach * amount)) / max(reach * amount, 0.001), 0.0, 1.0);
	COLOR = vec4(pow(ink, vec3(2.2)), step(b, d * 0.7) * step(0.001, amount));
}
