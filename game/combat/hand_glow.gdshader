shader_type canvas_item;
// Run 09 A4 (magic tier 4+): a 1 px glow rim around the casting HAND of the drawing on screen. No new drawing: a transparent pixel whose
// 4-neighbour is a skin pixel of the body and which lies within `radius` px of the hand point takes `glow_c`; everything else is transparent.
// Alpha 0 or 1; the colour is a palette colour (data/weapon_looks.json arcanum glow).
uniform vec3 skin_a;
uniform vec3 skin_b;
uniform vec3 glow_c;
uniform vec2 hand_px = vec2(0.0);   // the hand point in atlas pixels
uniform float radius = 5.0;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);

bool skin(vec4 c) {
	vec3 a = abs(c.rgb - skin_a);
	vec3 b = abs(c.rgb - skin_b);
	return c.a > 0.5 && ((a.r < 0.012 && a.g < 0.012 && a.b < 0.012) || (b.r < 0.012 && b.g < 0.012 && b.b < 0.012));
}

float inside(vec2 uv) {
	return (uv.x < region.x || uv.y < region.y || uv.x > region.x + region.z || uv.y > region.y + region.w) ? 0.0 : 1.0;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 here = floor(UV / px);
	COLOR = vec4(0.0);
	if (c.a < 0.5 && distance(here, hand_px) <= radius) {
		vec2 r = UV + vec2(px.x, 0.0);
		vec2 l = UV - vec2(px.x, 0.0);
		vec2 d = UV + vec2(0.0, px.y);
		vec2 u = UV - vec2(0.0, px.y);
		bool near = (inside(r) > 0.5 && skin(texture(TEXTURE, r))) || (inside(l) > 0.5 && skin(texture(TEXTURE, l))) || (inside(d) > 0.5 && skin(texture(TEXTURE, d))) || (inside(u) > 0.5 && skin(texture(TEXTURE, u)));
		if (near) {
			COLOR = vec4(glow_c, 1.0);
		}
	}
}
