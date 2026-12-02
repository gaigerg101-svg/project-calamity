shader_type canvas_item;
// Run 36 lane L item 3 (docs/goal36/LIGHT_RULES.md L3): pixel-snapped FOLIAGE SWAY for a front strip. Each texel row is shifted sideways by a whole number of
// texels, more the further it hangs below the strip's anchor row (`anchor_row` .. `anchor_row + reach`), and the shift only changes `steps` times a second:
// the leaves move in 1-2 px steps like a frame animation, never a smooth smear, and the picture's alpha stays 0 / 255 (the samples are Nearest texels).
// It samples the picture's own texels, so no colour is made here. amp = 0 is the picture exactly.

uniform float amp = 1.6;
uniform float steps = 5.0;
uniform float speed = 1.1;
uniform float anchor_row = 345.0;
uniform float reach = 70.0;

void fragment() {
	vec2 sz = vec2(textureSize(TEXTURE, 0));
	vec2 px = UV * sz;
	float w = clamp((px.y - anchor_row) / reach, 0.0, 1.0);
	float t = floor(TIME * steps) / steps;
	float shift = floor(amp * w * sin(t * speed * 6.2831853 + px.x * 0.011 + px.y * 0.021) + 0.5);
	COLOR = texture(TEXTURE, UV + vec2(shift / sz.x, 0.0));
}
