shader_type canvas_item;
render_mode unshaded;
// Run 14 lane B: the shockwave ring on the biggest hits. The ring mask (two smoothsteps on the distance from the centre, the picture pushed outward along
// the radius) follows "Distortion" by mrsir8433 on godotshaders.com (CC0, docs/LICENSES.md): the ring part only. No chromatic split (GG), and
// the push is rounded to WHOLE pixels and read with NEAREST, so every output pixel is one untouched screen pixel (zero-mixel).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec2 center = vec2(320.0, 180.0);
uniform float radius = 40.0;
uniform float width = 14.0;
uniform float push = 5.0;
uniform float edge = 1.0;  // 1 while the ring is young (its first two thirds), then only the push
uniform vec3 pale = vec3(0.91, 0.925, 0.96);
uniform vec3 dark = vec3(0.102, 0.082, 0.149);

void fragment() {
	vec2 d = FRAGCOORD.xy - center;
	float l = length(d);
	float m = smoothstep(radius - width, radius, l) * (1.0 - smoothstep(radius, radius + width * 0.5, l));
	vec2 off = l > 0.5 ? round(d / l * push * m) : vec2(0.0);
	vec3 c = textureLod(screen_tex, SCREEN_UV - off * SCREEN_PIXEL_SIZE, 0.0).rgb;
	// Run 15 Step 0: the 1 px pale ring and its dark trailing line are gone (critic: "1 px white circles in T2, T3 and T5" read as debug draw).
	// `edge`, `pale` and `dark` stay as uniforms so lane B's new shockwave can use them; nothing draws a hairline any more.
	COLOR = vec4(c, 1.0);
}
