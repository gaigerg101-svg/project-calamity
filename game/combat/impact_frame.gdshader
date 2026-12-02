shader_type canvas_item;
render_mode unshaded;
// Run 12 contract 4 (lane C): the impact frame. Reads the screen at native size with NEAREST sampling (one screen pixel = one texel) and
// maps every pixel to one of TWO opaque palette colours by its brightness: bright things warm white #f8f2e0 on ink #1a1526. One style, no inversion
// (critic b2). No blending, no alpha: zero-mixel.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec3 ink = vec3(0.102, 0.082, 0.149);
uniform vec3 light = vec3(0.973, 0.949, 0.878);
uniform float threshold = 0.32;
// Run 13 lane D (GG: "beam flash: keep it, smaller"): the two tones only inside a circle round `center` (screen px); outside, the screen is untouched.
// The circle's edge is a 4x4 ordered dither 3 px wide. radius >= 2000 = the whole screen (every other source).
uniform vec2 center = vec2(320.0, 180.0);
uniform float radius = 4000.0;
// Run 14 lane B: the frame never blacks the scene out. Dark pixels stay as they are; only the bright shapes go to the light tone.
uniform bool keep_dark = true;
const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec3 raw = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	bool outside = false;
	if (radius < 2000.0) {
		ivec2 px = ivec2(FRAGCOORD.xy);
		float b = (BAYER[(px.y & 3) * 4 + (px.x & 3)] + 0.5) / 16.0;
		outside = length(FRAGCOORD.xy - center) > radius + (b - 0.5) * 3.0;
	}
	vec3 s = clamp(raw, 0.0, 1.0);
	float y = dot(pow(s, vec3(1.0 / 2.2)), vec3(0.299, 0.587, 0.114));
	bool bright = y > threshold;
	COLOR = (outside || (keep_dark && !bright)) ? vec4(raw, 1.0) : vec4(pow(bright ? light : ink, vec3(2.2)), 1.0);  // the 2D buffer is linear here (see post_grade): sRGB ink came out as mid grey (pass 1 catch)
}
