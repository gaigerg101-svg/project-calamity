shader_type canvas_item;
// Run 09 A4: a weapon tier on the drawn weapon (sword, bow, arrow, the casting hand). Never a new drawing and never a scale:
//  * recolour: an opaque pixel whose colour is from_c[i] takes to_c[i] (exact match, nothing blended);
//  * glow (tier 4+): a transparent pixel with an opaque 4-neighbour becomes glow_c: a 1 px rim OUTSIDE the silhouette, alpha 1.
// Alpha stays 0 or 255 and every colour is a palette colour (data/weapon_looks.json, checked by tools/pixellab/weapon_tier_looks.py).
uniform vec3 from_c[8];
uniform vec3 to_c[8];
uniform int n_cols = 0;
uniform bool glow_on = false;
uniform vec3 glow_c;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0); // the cell's UV rect: the rim never reads the next cell of the sheet

bool same(vec3 a, vec3 b) {
	vec3 d = abs(a - b);
	return d.r < 0.012 && d.g < 0.012 && d.b < 0.012;
}

float inside(vec2 uv) {
	return (uv.x < region.x || uv.y < region.y || uv.x > region.x + region.z || uv.y > region.y + region.w) ? 0.0 : 1.0;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a > 0.5) {
		for (int i = 0; i < 8; i++) {
			if (i >= n_cols) {
				break;
			}
			if (same(c.rgb, from_c[i])) {
				c.rgb = to_c[i];
				break;
			}
		}
		c.a = 1.0;
	} else if (glow_on) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec2 r = UV + vec2(px.x, 0.0);
		vec2 l = UV - vec2(px.x, 0.0);
		vec2 d = UV + vec2(0.0, px.y);
		vec2 u = UV - vec2(0.0, px.y);
		float n = step(0.5, texture(TEXTURE, r).a) * inside(r) + step(0.5, texture(TEXTURE, l).a) * inside(l) + step(0.5, texture(TEXTURE, d).a) * inside(d) + step(0.5, texture(TEXTURE, u).a) * inside(u);
		c = n > 0.0 ? vec4(glow_c, 1.0) : vec4(0.0);
	} else {
		c = vec4(0.0);
	}
	COLOR = c;
}
