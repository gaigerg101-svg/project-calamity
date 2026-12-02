shader_type canvas_item;
render_mode unshaded;
// Run 13 lane D: the finale's sky mood, laid on lane A's FallSky (flat palette bands, cloud slabs, streaks, rain) without touching its drawing.
// Each drawn colour is told apart by its brightness (FallSky draws seven fixed palette colours) and repainted with this mood's colour for that part:
// the bands become a gradient from `top` to `horizon` down the screen (kept in steps: the band's own step shows), clouds, rain, streaks and the
// highlight line take their own colour. `flash` (lightning) lifts the whole sky for a few ticks. Whole pixels; nothing is blurred or scaled.

uniform vec3 top : source_color = vec3(0.18, 0.13, 0.45);
uniform vec3 horizon : source_color = vec3(1.0, 0.48, 0.4);
uniform vec3 cloud : source_color = vec3(0.6, 0.11, 0.24);
uniform vec3 rain : source_color = vec3(0.46, 0.42, 0.6);
uniform vec3 streak : source_color = vec3(1.0, 0.78, 0.56);
uniform vec3 line : source_color = vec3(0.97, 0.95, 0.88);
uniform float flash = 0.0;
uniform float band_steps = 6.0;

void fragment() {
	vec3 s = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(1.0 / 2.2));
	float l = dot(s, vec3(0.299, 0.587, 0.114));
	float y = floor(SCREEN_UV.y * band_steps) / band_steps;  // the gradient in flat steps
	vec3 sky = mix(top, horizon, pow(y, 1.4));
	vec3 c = sky;
	if (l > 0.66) {
		c = line;
	} else if (l > 0.5) {
		c = streak;
	} else if (l > 0.435) {
		c = rain;
	} else if (l > 0.38) {
		c = mix(cloud, sky, 0.35 * (1.0 - y));
	} else {
		c = sky * (0.9 + (l - 0.22) * 0.8);  // the three bands keep a hint of their own step
	}
	c = mix(c, vec3(0.85, 0.88, 1.0), clamp(flash, 0.0, 1.0) * 0.6);
	COLOR = vec4(pow(c, vec3(2.2)), COLOR.a);
}
