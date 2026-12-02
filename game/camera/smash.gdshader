shader_type canvas_item;
render_mode unshaded;
// Run 13 lane C: the smash zoom. Reads the finished 640x360 picture at native size and shows a quarter of it at exactly 2x with NEAREST sampling: every source pixel
// is a 2x2 block, so glow, light and rain stay on the same grid as the sprites. The zoom is a constant: 1x (this layer hidden) or 2x, instant. Camera2D.zoom stays (1, 1).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec2 origin = vec2(0.0);  // whole pixels: the top-left of the quarter shown

const vec2 SCREEN = vec2(640.0, 360.0);
const float SMASH = 2.0;

void fragment() {
	vec2 dest = floor(UV * SCREEN);
	vec2 src = origin + floor(dest / SMASH) + 0.5;
	COLOR = vec4(textureLod(screen_tex, src / SCREEN, 0.0).rgb, 1.0);
}
