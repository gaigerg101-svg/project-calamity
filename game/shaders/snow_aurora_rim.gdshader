shader_type canvas_item;
render_mode blend_add, unshaded;
// Run 37 lane A (SNOW_LOOK_RULES S5): the aurora LIGHTS the snow's top planes: a picture of the lip pixels (snow_play.py: play_rim/<chunk>.png, 1-3 px along every top edge) is
// tinted green-violet by the aurora's own intensity at that world x (the same curtain folds as the sky's shader), in flat steps. A light on the picture, never a recolour of it:
// additive, only the lip, none where the sky above has no curtain. `x0` = the chunk's world x.
uniform float t = 0.0;
uniform float x0 = 0.0;
uniform float level : hint_range(0.0, 1.0) = 1.0;
uniform vec3 c_a : source_color = vec3(0.12, 0.42, 0.30);
uniform vec3 c_v : source_color = vec3(0.12, 0.36, 0.34);

float bayer(ivec2 p) {
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[(p.y & 3) * 4 + (p.x & 3)]) + 0.5) / 16.0;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.5) {
		discard;
	}
	float px = floor(UV.x / TEXTURE_PIXEL_SIZE.x);
	float x = x0 + px;
	float ray = 0.5 + 0.5 * sin(x * 0.0105 + t * 0.045);
	float f = 0.5 + 0.5 * sin(x * 0.019 - t * 0.02);
	float row_k = fract(UV.y / TEXTURE_PIXEL_SIZE.y) * 0.0 + 1.0;
	float s = (0.35 + 0.65 * ray) * (0.82 + 0.18 * step(0.0, sin(t * 0.07))) * level * 3.0;
	float lv = floor(s);
	if (s - lv > 0.85 && bayer(ivec2(FRAGCOORD.xy)) < (s - lv - 0.85) / 0.15) {
		lv += 1.0;
	}
	lv = clamp(lv, 0.0, 3.0);
	if (lv < 1.0) {
		discard;
	}
	vec3 c = mix(c_a, c_v, step(0.55, f));
	COLOR = vec4(c * (lv / 3.0) * tex.a, 1.0);
}
