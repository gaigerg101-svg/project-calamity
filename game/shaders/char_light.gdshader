shader_type canvas_item;
// Night 02 B1a: the one character lighting shader. A light room (LightRoom) gives it the room's key colour and rim colour
// and puts it on every node in group `lit_actor` through ONE shared material (char_light_material.tres).
//
// What it does, all in whole pixels (zero-mixel: no scaling, no rotation, no filtering, alpha is never touched):
//   * RIM   a pixel whose neighbour towards the key light is empty gets the rim colour. 1 px wide at rim_px = 1; wider
//           rims step down in `rim_bands` flat bands (full, half, ...), never a gradient.
//   * KEY   a flat tint towards the key colour (key_strength), the same on every pixel of the sprite.
//   * SHADE the pixel on the side away from the light gets one darker step (shade_strength): a 1 px core shadow.
// The edge is read from the sprite's own alpha (nearest sampling, 8 directions), so it follows every drawing of every
// animation with no extra art. It works under Godot 2D lights: this only changes COLOR; PointLight2D and CanvasModulate
// then light the result as usual.
//
// key_dir is the screen direction TOWARDS the light (x right, y down). It is read in SCREEN space: a sprite drawn with
// flip_h still gets its rim on the side that faces the light (the shader derives the flip from the UV derivatives).
// Sprites are drawn from sheets with a transparent margin of 2 px around each drawing, so a rim of up to 2 px never
// reads a neighbouring cell. Keep rim_px * rim_bands <= 2 for the hero sheets.

uniform vec3 key_color : source_color = vec3(1.0, 0.72, 0.42);
uniform vec3 rim_color : source_color = vec3(1.0, 0.784, 0.565);  // umbra_4 #ffc890
uniform vec2 key_dir = vec2(-0.8, -0.6);
uniform float key_strength : hint_range(0.0, 1.0) = 0.18;
uniform float rim_strength : hint_range(0.0, 1.0) = 1.0;
uniform float shade_strength : hint_range(0.0, 0.6) = 0.15;
uniform int rim_px : hint_range(1, 2) = 1;
uniform int rim_bands : hint_range(1, 2) = 1;
uniform bool light_on = true;
// Run 10 lane E: LIFT raises every colour of the sprite by a flat factor (1 + lift), capped so no channel passes `lift_cap`
// (the room's HDR glow starts at 1.0: a lifted hero never blooms). The hero's coat is dark navy; lift makes him the clearest
// thing on screen without new drawings. 0 = off (every room before Run 10).
uniform float lift : hint_range(0.0, 1.5) = 0.0;
uniform float lift_cap : hint_range(0.5, 1.0) = 0.94;
// Run 10 lane E: FILL gives the sprite back the room's darkness (the CanvasModulate multiplies it afterwards): the hero's own material
// gets mix(ambient, 1, k) / ambient, so he is drawn at (1 - k) of the room's darkness while everything else stays dark. 1 = off.
uniform vec3 fill_comp = vec3(1.0);
// Run 11 E-2 (critic b2: dark on the dark tree line in the rain room): a 1 px cool rim all round his silhouette, on top of the key
// rim. outline_color comes already divided by the room's ambient (LightRig), so on screen it is the palette colour itself.
uniform float outline_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 outline_color = vec3(0.71, 0.71, 0.82);
// Run 13 lane D (item 4): NORMALS generated from the drawing itself, no redraw. A pixel's normal leans away from the body's mass round it
// (the gradient of its alpha over a 5x5 window), so the edges turn towards the side they face and the middle faces the viewer: big forms only
// (docs/design/GLOW.md: on small sprites, fine normals are noise). The 2D lights then shade him in STEPS (light()), never a smooth ramp.
// Run 63 A (A1, WORLD > R63 LIGHT, GG 1 Dec: "lighting should affect character ... at night ... look the same as it was in the snow"):
// AMBIENT: his colour times the place's light hue (ambient_tint), scaled back to each pixel's own luminance (a hue shift, never a dimmer),
// ambient_k of the way, after LIFT and before the key and the rim. SHADE2: the pixels 2 px in from his edge on the side AWAY
// from the key one more flat step down (a 2 px core shadow band beside SHADE's 1 px). Both 0 = off: every room before Run 63, the row OFF.
uniform vec3 ambient_tint = vec3(1.0);
uniform float ambient_k : hint_range(0.0, 1.0) = 0.0;
uniform float shade2_strength : hint_range(0.0, 0.6) = 0.0;
uniform bool normals_on = true;
uniform float normal_k : hint_range(0.0, 3.0) = 1.1;
uniform float normal_y = -1.0;   // Godot's 2D normal convention: screen y down, normal y up
uniform vec3 step_levels = vec3(0.3, 0.65, 1.0);  // a light's share on the side away, the side across, the side facing it

// snaps a screen direction to one of the 8 pixel steps (-1, 0, 1 on each axis)
vec2 step8(vec2 d) {
	vec2 n = normalize(d + vec2(0.0001));
	return vec2(abs(n.x) > 0.38 ? sign(n.x) : 0.0, abs(n.y) > 0.38 ? sign(n.y) : 0.0);
}

void fragment() {
	vec4 base = COLOR;  // texture x modulate x self_modulate
	if (light_on && texture(TEXTURE, UV).a > 0.5) {
		// screen direction -> texture direction (a flipped sprite has its UV running backwards on screen)
		float fx = dFdx(UV.x) < 0.0 ? -1.0 : 1.0;
		float fy = dFdy(UV.y) < 0.0 ? -1.0 : 1.0;
		vec2 s = step8(key_dir);
		bool has_dir = abs(s.x) + abs(s.y) > 0.5;
		vec2 toward = vec2(s.x * fx, s.y * fy) * TEXTURE_PIXEL_SIZE;
		vec3 rgb = base.rgb;
		if (lift > 0.0) {
			float m = max(rgb.r, max(rgb.g, rgb.b));
			rgb *= min(1.0 + lift, m > 0.0001 ? max(lift_cap / m, 1.0) : 1.0 + lift);
		}
		if (ambient_k > 0.0) {
			// the hue changes, his brightness does not: the tinted colour is scaled back to the pixel's own luminance (capped under the
			// HDR glow like LIFT), so his contrast against the place stays what it was and only FILL / SHADE darken him; before the key
			// and the rim, so the rim keeps its own colour
			vec3 lw = vec3(0.2126, 0.7152, 0.0722);
			vec3 tinted = rgb * ambient_tint;
			tinted *= dot(rgb, lw) / max(dot(tinted, lw), 0.0001);
			// his own colours (the leather, the skin, the trim) keep more of themselves than the grey coat does: a saturated pixel takes
			// the place's hue at up to 60 % less of ambient_k
			float mx = max(rgb.r, max(rgb.g, rgb.b));
			float sat = mx > 0.0001 ? (mx - min(rgb.r, min(rgb.g, rgb.b))) / mx : 0.0;
			rgb = mix(rgb, min(tinted, vec3(lift_cap)), ambient_k * (1.0 - 0.6 * sat));
		}
		rgb = mix(rgb, rgb * key_color, key_strength);
		// rim: how many steps towards the light until the silhouette ends (1 = the edge pixel itself)
		float depth = 0.0;
		for (int k = 1; k <= 2; k++) {
			if (k <= rim_px * rim_bands && depth == 0.0 && texture(TEXTURE, UV + toward * float(k)).a < 0.5) {
				depth = float(k);
			}
		}
		if (depth > 0.0 && has_dir) {
			float band = ceil(depth / float(rim_px));  // 1 .. rim_bands
			float amount = rim_strength * (1.0 - (band - 1.0) / float(rim_bands));
			rgb = mix(rgb, rim_color, amount);
		}
		// core shadow: the side away from the light
		if (shade_strength > 0.0 && has_dir && texture(TEXTURE, UV - toward).a < 0.5) {
			rgb *= 1.0 - shade_strength;
		}
		if (shade2_strength > 0.0 && has_dir && texture(TEXTURE, UV - toward).a > 0.5 && texture(TEXTURE, UV - toward * 2.0).a < 0.5) {
			rgb *= 1.0 - shade2_strength;
		}
		rgb *= fill_comp;
		if (outline_strength > 0.0) {
			vec2 px = TEXTURE_PIXEL_SIZE;
			bool edge = texture(TEXTURE, UV + vec2(px.x, 0.0)).a < 0.5 || texture(TEXTURE, UV - vec2(px.x, 0.0)).a < 0.5
				|| texture(TEXTURE, UV + vec2(0.0, px.y)).a < 0.5 || texture(TEXTURE, UV - vec2(0.0, px.y)).a < 0.5;
			if (edge) {
				rgb = mix(rgb, outline_color, outline_strength);
			}
		}
		COLOR = vec4(rgb, base.a);
	}
	if (normals_on && light_on && texture(TEXTURE, UV).a > 0.5) {
		float fx = dFdx(UV.x) < 0.0 ? -1.0 : 1.0;
		float fy = dFdy(UV.y) < 0.0 ? -1.0 : 1.0;
		vec2 g = vec2(0.0);
		for (int dy = -2; dy <= 2; dy++) {
			for (int dx = -2; dx <= 2; dx++) {
				float a = texture(TEXTURE, UV + vec2(float(dx), float(dy)) * TEXTURE_PIXEL_SIZE).a;
				g += vec2(float(dx), float(dy)) * a / max(1.0, float(dx * dx + dy * dy));
			}
		}
		vec2 o = -g * vec2(fx, fy) * normal_k * 0.25;  // outward, in screen directions
		NORMAL = normalize(vec3(o.x, o.y * normal_y, 1.0));
	}
}

void light() {
	if (!normals_on) {
		LIGHT = vec4(LIGHT_COLOR.rgb * COLOR.rgb * LIGHT_ENERGY, LIGHT_COLOR.a);
	} else {
		vec3 lv = LIGHT_IS_DIRECTIONAL ? -LIGHT_DIRECTION : normalize(LIGHT_POSITION - LIGHT_VERTEX);
		float nl = dot(NORMAL, lv);
		float q = nl < 0.25 ? step_levels.x : (nl < 0.7 ? step_levels.y : step_levels.z);
		LIGHT = vec4(LIGHT_COLOR.rgb * COLOR.rgb * LIGHT_ENERGY * q, LIGHT_COLOR.a);
	}
}
