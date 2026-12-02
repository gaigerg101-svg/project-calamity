shader_type canvas_item;
// Run 25 lane L (L4, F2 LIGHT > R25 NORMAL MAPS, default OFF): lit_surface.gdshader (Run 10) with stone that has relief. Each light adds
//   light colour x energy x (surface colour x albedo_k + wash) x q
// where q is one of three flat steps (step_levels: facing away, across, facing the light) of N.L, so a candle lights the side of a pillar or
// a statue that faces it and leaves the far side dark. The normal is made from the picture itself, no drawn normal map: the pull of the
// opaque mass round a pixel (a prop's silhouette rounds off at its edges, as char_light.gdshader does for the fighters) plus, with lum_k,
// the brightness of the stone round it (a lit brick stands out from its mortar). Big shapes only: a 5 x 5 neighbourhood, three steps.
// No light near: the picture is exactly as before (the fragment's colour is untouched).

uniform float wash : hint_range(0.0, 2.0) = 0.06;
uniform float albedo_k : hint_range(0.0, 4.0) = 2.0;
uniform float normal_k : hint_range(0.0, 3.0) = 1.0;
uniform float lum_k : hint_range(0.0, 4.0) = 0.0;
uniform float cap : hint_range(0.0, 1.0) = 1.0;  // as lit_surface.gdshader
uniform vec3 step_levels = vec3(0.45, 1.0, 1.4);  // flat stone (across) keeps the no-normals level: only the relief changes

uniform bool tone_on = false;  // as lit_surface.gdshader
uniform vec3 tone_dark = vec3(1.0);
uniform vec3 tone_mid = vec3(1.0);
uniform float tone_t1 = 0.22;
uniform float tone_t2 = 0.45;

void fragment() {
	if (tone_on) {
		vec3 srgb = pow(max(COLOR.rgb, vec3(0.0)), vec3(1.0 / 2.2));
		float lum = dot(srgb, vec3(0.3, 0.59, 0.11));
		COLOR.rgb *= lum < tone_t1 ? tone_dark : (lum < tone_t2 ? tone_mid : vec3(1.0));
	}
	if (texture(TEXTURE, UV).a > 0.5) {
		vec2 g = vec2(0.0);
		for (int dy = -2; dy <= 2; dy++) {
			for (int dx = -2; dx <= 2; dx++) {
				vec4 s = texture(TEXTURE, UV + vec2(float(dx), float(dy)) * TEXTURE_PIXEL_SIZE);
				float h = s.a * (1.0 + lum_k * dot(s.rgb, vec3(0.3, 0.59, 0.11)));
				g += vec2(float(dx), float(dy)) * h / max(1.0, float(dx * dx + dy * dy));
			}
		}
		vec2 o = -g * normal_k * 0.25;  // outward from the mass (and from the bright), in screen directions
		NORMAL = normalize(vec3(o.x, -o.y, 1.0));  // Godot's 2D normal: y up
	}
}

void light() {
	vec3 lv = LIGHT_IS_DIRECTIONAL ? -LIGHT_DIRECTION : normalize(LIGHT_POSITION - LIGHT_VERTEX);
	float nl = dot(NORMAL, lv);
	float q = nl < 0.25 ? step_levels.x : (nl < 0.7 ? step_levels.y : step_levels.z);
	vec3 add = LIGHT_COLOR.rgb * LIGHT_ENERGY * (COLOR.rgb * albedo_k + vec3(wash)) * q;
	float room = max(cap - max(COLOR.r, max(COLOR.g, COLOR.b)), 0.0);
	float top = max(add.r, max(add.g, add.b));
	if (cap < 1.0 && top > room) { add *= room / max(top, 0.0001); }
	LIGHT = vec4(add, LIGHT_COLOR.a);
}
