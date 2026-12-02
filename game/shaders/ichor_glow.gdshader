shader_type canvas_item;
// The one Ichor material (night doc 4.6, 10): pixels of the Ichor material id go ABOVE 1.0 on the Ichor ramp so the
// 2D glow catches them, with a slow 3-step pulse and a 1 px shine band that steps across the shape every few seconds.
// Whole-pixel steps only, alpha is never touched. Used by the Kindled Edge's gold line now; the Golem's cracks, core and
// the wings later (set matid_tex to that sprite's material-id sheet, same layout as its texture).
// Zero-mixel: no scaling, no rotation, no filtering: matid_tex is nearest and every effect is quantised to the pixel grid.
//
// HDR NOTE (measured in the glow probe, night 01): a canvas_item shader cannot write a colour ABOVE the item's own colour
// (COLOR, i.e. modulate x self_modulate): the result is clamped and nothing glows. So the sprite carries the HDR ceiling in
// `self_modulate` (hdr_cap, set by HeroVisual: Color(cap, cap, cap)) and this shader only picks values at or below that
// ceiling and a pixel can reach (its own texture colour x the cap) per channel: the gold line (red 1.0, green 0.58) can go
// to 4.0 / 2.3, which is above every level used here. Normal pixels keep their texture colour. Set the same number in
// `hdr_cap` and in the sprite's self_modulate.

uniform sampler2D matid_tex : filter_nearest;
uniform bool glow_on = true;
uniform float hdr_cap = 8.0;                   // the ceiling carried by self_modulate (see the note above)
uniform float ichor_id = 12.0;                // material id (the sheet stores id x 20)
uniform vec2 cell = vec2(64.0, 64.0);          // the drawing cell inside the atlas (px)
uniform int force_step = -1;                   // -1 = the pulse runs on TIME; 0..3 holds one step (probes and tests)
uniform float pulse_period = 1.8;              // seconds for one 4-step cycle (low, mid, high, mid)
uniform float glow_low = 24.0;                  // multipliers on the painted tone (linear): above 1.0 on the bright tones
uniform float glow_mid = 32.0;
uniform float glow_high = 40.0;
uniform float shine_period = 3.4;              // seconds between shines
uniform float shine_travel = 0.35;             // share of the period the band spends sweeping
uniform float shine_span = 90.0;               // diagonal px swept (x + y of the cell pixel)
uniform vec3 shine_hdr = vec3(40.0, 3.2, 2.2);   // must stay <= hdr_cap

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float alpha = COLOR.a;  // texture alpha x modulate alpha (the initial COLOR is texture x modulate x self_modulate)
	vec3 rgb = c.rgb;
	if (glow_on && c.a > 0.5) {
		float id = texture(matid_tex, UV).r * 255.0 / 20.0;
		if (abs(id - ichor_id) < 0.5) {
			float t30 = floor(TIME * 30.0) / 30.0;  // 30 fps at most: a step never changes faster than every 2 physics frames
			float step_i = floor(mod(t30 / (pulse_period * 0.25), 4.0));
			if (force_step >= 0) {
				step_i = float(force_step);
			}
			float k = glow_mid;
			if (step_i < 0.5) {
				k = glow_low;
			} else if (step_i > 1.5 && step_i < 2.5) {
				k = glow_high;
			}
			// red carries the glow energy; green steps 0.85 / 1.15 / 1.45 so each pulse step shows on screen (about #ffc5xx, #ffe2xx,
			// #fffbxx: 25+ levels apart in green) and blue stays under 1.0, so the line reads gold, never white
			float gk = 0.85 + (k - glow_low) / (glow_high - glow_low) * 0.6;
			rgb = c.rgb * vec3(k, gk, 1.0);  // <= c x hdr_cap, the most the item colour allows
			// the shine: pixels whose (x + y) in the cell equals the band position
			vec2 px = floor(UV * vec2(textureSize(TEXTURE, 0)));
			vec2 cp = mod(px, cell);
			float phase = fract(t30 / shine_period);
			if (phase < shine_travel) {
				float band = floor(phase / shine_travel * shine_span) + 10.0;
				if (abs((cp.x + cp.y) - band) < 0.5) {
					rgb = min(shine_hdr, COLOR.rgb);  // as bright as the item colour allows (gold x cap)
				}
			}
		}
	}
	COLOR = vec4(rgb, alpha);
}
