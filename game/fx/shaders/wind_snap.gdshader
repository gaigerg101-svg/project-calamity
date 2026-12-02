// Run 30 lane A: cloth and moss moving in the wind by WHOLE pixels (GG drop 17 Nov, pick 3).
// Built from: "Wind with pixel snapping" by Stixxy, CC0, https://godotshaders.com/shader/wind-with-pixel-snapping/ (SOURCE header kept:
// "AUTHOR: Stixxy / LICENSE: CC0 (from the post's licence tag)"): each row of the texture shifted sideways by a rounded number of
// texels, the sway phase taken from the world position so two pieces never move together.
// Our changes: the anchor at the TOP (a hanging thing: still at its line, freest at its hem) instead of the bottom; time stepped (whole-pixel
// steps a few times a second, never a slide); the shift capped at `max_px`; the original's brightening (COLOR += offset) removed (it lit
// the cloth as it moved: a glow with no source); textureLod at texel centres (no filtering).
shader_type canvas_item;

uniform float max_px = 2.0;  // the hem's largest shift, texels
uniform float speed = 1.6;
uniform float step_hz = 6.0;
uniform float gust = 0.6;  // 0..1: how much a slower wave adds

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 tex_size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 texel = floor(UV * tex_size);
	float t = floor(TIME * step_hz) / step_hz;
	float hang = texel.y / max(1.0, tex_size.y - 1.0);  // 0 at the line, 1 at the hem
	float phase = world_pos.x * 0.05 + texel.y * 0.22;
	float w = sin(t * speed + phase) * (1.0 - gust * 0.5) + sin(t * speed * 0.37 + phase * 0.5) * gust * 0.5;
	float shift = round(w * max_px * hang);
	vec2 src = vec2(texel.x - shift, texel.y);
	if (src.x < 0.0 || src.x >= tex_size.x) {
		COLOR = vec4(0.0);
	} else {
		COLOR = textureLod(TEXTURE, (src + 0.5) * TEXTURE_PIXEL_SIZE, 0.0);
	}
}
