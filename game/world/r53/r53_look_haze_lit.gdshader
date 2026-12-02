shader_type canvas_item;
// Run 53 lane V (F2 WORLD > R53 LOOK): r53_look_haze.gdshader for a band the room's lights also reach (the near band: a lit role of SnowLights).
// fragment() = the haze (see r53_look_haze.gdshader); light() = game/shaders/glow_surface.gdshader exactly (the light adds its colour x the
// picture's own texel x gain), so a pool on the near band reads as it did before the haze.

uniform vec3 haze = vec3(0.45, 0.47, 0.62);  // sRGB, as in the data: the mix is done in sRGB (perceptual), so a dark band is lifted as a painter would
uniform vec3 haze_top = vec3(-1.0);  // sRGB: the haze's colour at the band's TOP (the band's top hazes toward this, its foot toward `haze`); -1 = `haze`
uniform float k_top : hint_range(0.0, 1.0) = 0.05;
uniform float k_base : hint_range(0.0, 1.0) = 0.15;
uniform float base_from : hint_range(0.0, 1.0) = 0.55;
uniform float k_below = 0.0;  // > 0: the view's lower part recedes toward below_col (a shaft seen from inside: the wall under him darker), 3 dither densities
uniform float below_from = 0.6;
uniform vec3 below_col = vec3(0.07, 0.09, 0.18);  // sRGB
uniform float steps = 6.0;
uniform float gain : hint_range(0.0, 4.0) = 1.0;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec4 c = COLOR;
	vec2 px = floor(UV * vec2(textureSize(TEXTURE, 0)));
	float t = clamp((UV.y - base_from) / max(0.001, 1.0 - base_from), 0.0, 1.0);
	float k = mix(k_top, k_base, t) * steps;
	float lo = floor(k);
	int ix = int(mod(px.x, 4.0));
	int iy = int(mod(px.y, 4.0));
	float th = (BAYER[iy * 4 + ix] + 0.5) / 16.0;
	float q = (lo + ((k - lo) > th ? 1.0 : 0.0)) / steps;
	vec3 srgb = pow(max(c.rgb, vec3(0.0)), vec3(1.0 / 2.2));  // HDR 2D (project.godot) draws the canvas in linear light
	vec3 hz = haze_top.r < 0.0 ? haze : mix(haze_top, haze, t);  // a value ramp down the band: light at its top, dark at its foot
	vec3 o = mix(srgb, hz, clamp(q, 0.0, 1.0));
	if (k_below > 0.0 && SCREEN_UV.y > below_from) {
		float u = (SCREEN_UV.y - below_from) / max(1.0 - below_from, 0.001);
		float th2 = (BAYER[iy * 4 + ix] + 0.5) / 16.0;
		float kb = u > 0.66 ? ((th2 < 0.5) ? k_below : k_below * 0.5) : (u > 0.33 ? ((th2 < 0.5) ? k_below * 0.5 : 0.0) : ((th2 < 0.25) ? k_below * 0.5 : 0.0));
		o = mix(o, below_col, kb);
	}
	c.rgb = pow(o, vec3(2.2));
	COLOR = c;
}

void light() {
	vec4 t = texture(TEXTURE, UV);
	vec3 add = LIGHT_COLOR.rgb * LIGHT_ENERGY * t.rgb * gain;
	LIGHT = vec4(add, LIGHT_COLOR.a);
}
