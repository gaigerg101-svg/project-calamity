shader_type canvas_item;
// Dash after-image: a SOLID silhouette in one flat palette colour (no alpha blending: alpha is
// 0 or 1). It fades by ordered dither: a Bayer 4x4 threshold drops more pixels as `fade` rises.
// The pattern is locked to the drawing's own texels, so it never swims while the image sits still.

uniform vec4 ink : source_color = vec4(1.0);
uniform float fade = 0.0; // 0 = whole silhouette, 1 = gone
uniform bool rim = false; // Run 10 B5: only the 1 px ring of pixels just OUTSIDE the drawing (an outer outline; the body itself stays clear)
uniform bool own_colour = false; // Run 10 B3: the warp dissolve keeps the drawing's own colours (still alpha 0 or 1)

const float BAYER[16] = float[16](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	if (rim) {
		if (t.a >= 0.5) {
			discard;
		}
		vec2 px = TEXTURE_PIXEL_SIZE;
		float n = texture(TEXTURE, UV + vec2(px.x, 0.0)).a + texture(TEXTURE, UV - vec2(px.x, 0.0)).a
			+ texture(TEXTURE, UV + vec2(0.0, px.y)).a + texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		if (n < 0.5) {
			discard;
		}
		COLOR = vec4(ink.rgb, 1.0);
	} else {
	ivec2 p = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
	int idx = (p.y & 3) * 4 + (p.x & 3);
	float threshold = (BAYER[idx] + 0.5) / 16.0;
	if (t.a < 0.5 || threshold < fade) {
		discard;
	}
	COLOR = own_colour ? vec4(t.rgb, 1.0) : vec4(ink.rgb, 1.0);
	}
}
