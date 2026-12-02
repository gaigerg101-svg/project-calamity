shader_type canvas_item;
// Run afterimage (Day 02 step C): a SOLID dark-violet silhouette (alpha is 0 or 1, never blended) that reads lighter because only
// part of its pixels are kept, by a 2x2 ordered dither locked to the drawing's own texels (it never swims while the image sits still):
//   level 0  the checker: every second texel (half the silhouette)
//   level 1  one texel in four (an older, thinner image)
// `parity` picks which half / which texel, so two images stacked on each other fill different pixels.

uniform vec4 ink : source_color = vec4(0.18, 0.13, 0.45, 1.0);
uniform int level = 0;
uniform int parity = 0;

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	ivec2 p = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
	bool keep;
	if (level == 0) {
		keep = (((p.x + p.y) & 1) == parity);
	} else {
		keep = ((p.x & 1) == parity && (p.y & 1) == parity);
	}
	if (t.a < 0.5 || !keep) {
		discard;
	}
	COLOR = vec4(ink.rgb, 1.0);
}
