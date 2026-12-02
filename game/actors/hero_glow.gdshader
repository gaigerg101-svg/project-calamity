shader_type canvas_item;
// The awakened glow (night 01 block F): the white hair, the 1-2 px gold streak and the faint gold eye go ABOVE 1.0 so the
// 2D glow catches them, and a 1 px shine steps down the streak about every 2 s. Drawn by HeroVisual's overlay sprite on top
// of the hero, with the same cell, offset and flip_h, one drawing at a time.
//
// HDR NOTE (measured with a probe scene under Movie Maker, night 01): a canvas_item shader cannot write a colour above its
// item's own colour (texture x modulate x self_modulate): the value is clamped and nothing glows. Only the item colour itself
// can be HDR. So this overlay's TEXTURE is the material-id sheet (grey = id x 20 / 255) and HeroVisual sets
// self_modulate = Color(hdr_cap, ...): every pixel may reach (id x 20 / 255) x hdr_cap per channel, which is above every
// level used here (hair id 5 -> 4.7 at cap 12, streak id 8 -> 7.5, eye id 6 -> 5.6, hair rim id 12 -> 11.3). The matching
// numbers are checked by tests/hero_visual_test.gd. Whole-pixel steps only; alpha is 0 or 1; nothing is scaled or rotated.

uniform sampler2D orig_tex : filter_nearest;   // the hero strip: tells the lit, mid and dark hair tones apart
uniform float hdr_cap = 12.0;                  // = the overlay's self_modulate (set by HeroVisual)
uniform vec3 hair_light = vec3(1.45, 1.3, 0.95);   // lit hair: warm white, a little above 1.0 in red and green only (so it clips to #ffffxx, not a white block)
uniform vec3 hair_mid = vec3(0.78, 0.78, 0.9);   // shaded white (about #e4e4f0 on screen), no glow
uniform vec3 hair_dark = vec3(0.36, 0.34, 0.5);   // the dark tone (about #a09cc0 on screen): lit, mid and dark still read as three steps
uniform vec3 streak_hdr = vec3(200.0, 0.68, 0.032);  // Ichor gold: red above 1.0 only, so it displays near #ffd531 (green and blue stay under 1.0) and the glow still gets energy
uniform vec3 eye_gold = vec3(1.7, 0.62, 0.02);     // faint gold: red a little above 1.0
uniform vec3 shine_hdr = vec3(3.4, 1.0, 0.25);    // the shine: paler gold (about #ffff87 on screen)
uniform float shine_period = 2.0;                 // seconds between shines
uniform float shine_travel = 0.5;                 // share of the period the shine spends stepping down the streak
uniform vec2 cell = vec2(64.0, 64.0);

void fragment() {
	float id = texture(TEXTURE, UV).r * 255.0 / 20.0;
	vec4 o = texture(orig_tex, UV);
	vec3 rgb = vec3(0.0);
	float a = 0.0;
	if (o.a > 0.5) {
		if (abs(id - 8.0) < 0.5) {
			rgb = streak_hdr;
			a = 1.0;
			vec2 px = floor(UV * vec2(textureSize(TEXTURE, 0)));
			float row = mod(px.y, cell.y);
			float phase = fract(floor(TIME * 30.0) / 30.0 / shine_period);  // 30 fps at most: no step faster than 2 physics frames
			if (phase < shine_travel && abs(row - (8.0 + floor(phase / shine_travel * 26.0))) < 0.5) {
				rgb = shine_hdr;
			}
		} else if (abs(id - 6.0) < 0.5) {
			rgb = eye_gold;
			a = 1.0;
		} else if (abs(id - 12.0) < 0.5) {
			rgb = hair_light;
			a = 1.0;
		} else if (abs(id - 5.0) < 0.5) {
			// hdr_2d is on, so sprite colours arrive linear: measure brightness in sRGB terms
			float lum = dot(pow(o.rgb, vec3(1.0 / 2.2)), vec3(0.299, 0.587, 0.114));
			a = 1.0;
			if (lum > 0.20) {
				rgb = hair_light;
			} else if (lum > 0.115) {
				rgb = hair_mid;
			} else {
				rgb = hair_dark;
			}
		}
	}
	// the output is written as a share of the item colour (see the note): COLOR.rgb = texture x modulate x self_modulate
	vec3 item = max(COLOR.rgb, vec3(0.0001));
	COLOR = vec4(item * (rgb / item), a * COLOR.a);
}
