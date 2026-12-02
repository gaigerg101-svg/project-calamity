shader_type canvas_item;
render_mode unshaded;
// Run 12 (critic b2): his solid shape in the impact frame: every opaque pixel of the drawing becomes warm white #f8f2e0. The 2D buffer is linear, hence the pow.
// Run 14 lane B: with `outline`, the shape's own edge pixels are ink, so he reads on a bright frame too (white on white hid him at sunset).

uniform vec3 light = vec3(0.973, 0.949, 0.878);
uniform vec3 ink = vec3(0.102, 0.082, 0.149);
uniform bool outline = true;

void fragment() {
	float a = step(0.5, texture(TEXTURE, UV).a);
	vec3 c = light;
	if (outline && a > 0.5) {
		vec2 p = TEXTURE_PIXEL_SIZE;
		float n = step(0.5, texture(TEXTURE, UV + vec2(p.x, 0.0)).a) * step(0.5, texture(TEXTURE, UV - vec2(p.x, 0.0)).a)
			* step(0.5, texture(TEXTURE, UV + vec2(0.0, p.y)).a) * step(0.5, texture(TEXTURE, UV - vec2(0.0, p.y)).a);
		if (n < 0.5) {
			c = ink;
		}
	}
	COLOR = vec4(pow(c, vec3(2.2)), a);
}
