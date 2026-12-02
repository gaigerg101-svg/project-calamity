shader_type canvas_item;
render_mode unshaded;
// Run 13 lane C: the low-health edge. Screen pixels near the border go grey in a 4x4 ordered dither (no blending, whole pixels). `amount` steps 0..1.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform float amount = 1.0;

const vec2 SCREEN = vec2(640.0, 360.0);

float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

void fragment() {
	vec2 px = floor(UV * SCREEN);
	vec2 d = min(px, SCREEN - 1.0 - px);
	float e = 1.0 - clamp(min(d.x / 72.0, d.y / 48.0), 0.0, 1.0);
	vec3 s = textureLod(screen_tex, (px + 0.5) / SCREEN, 0.0).rgb;
	float g = dot(s, vec3(0.299, 0.587, 0.114));
	bool grey = e * amount > bayer(px);
	COLOR = vec4(grey ? vec3(g) * 0.8 : s, 1.0);
}
