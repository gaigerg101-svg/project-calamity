shader_type canvas_item;
// Night 02 B1b: the wet floor of the rain room. A full-screen rect on a canvas layer ABOVE the world and BELOW the near rain: it only
// paints a strip of `depth` rows under the floor line, and there it shows what stands right above the floor, mirrored, broken up by
// ripples, only inside the puddles. It is the maths of Demo 2's `wet_floor` (a spatial shader: stretched value noise for the puddle
// mask, a mirrored scene with ripples tilting the mirror, a brightness cap so a bright thing leaves no bright mirror image, a fade with
// distance from the surface, cool silver-blue reflection colour, and vertical lantern streaks cut into dashes) ported to whole pixels:
//   * the mirror is a texelFetch of the screen texture (nearest, no filtering, no scaling): row y reads row 2 * floor - 1 - y,
//     moved sideways by a whole number of pixels (the ripples)
//   * the fade is an ordered 4 x 4 dither (a pixel is the reflection or it is nothing: alpha is 0 or 1, never in between)
//   * puddles are 1D value noise along the floor in WORLD x (cam_x), so they stay put when the camera moves
// Zero-mixel safe: no scale, no rotation, no resampling; the colours it makes are the screen's colours dimmed and tinted by the room.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform float floor_y = 336.0;        // screen row of the floor's top edge (the room moves it with the camera)
uniform float cam_x = 0.0;            // world x of the screen's left edge
uniform float depth = 16.0;           // rows under the floor that show the mirror
uniform vec2 puddles[6];              // world x ranges (from, to) of the puddles; (0, 0) = unused
uniform float damp = 0.22;            // how much of the dry floor still mirrors (0..1): wet stone, not a puddle
uniform float strength = 0.7;         // strength of the mirrored scene (0 = off)
uniform float cap = 0.6;              // brightest the mirrored scene gets (a bright effect must not leave a bright flame under the fighter)
uniform float ripple = 2.0;           // widest ripple shift in pixels at the bottom of the strip
uniform float seed = 3.0;
uniform vec3 reflect_color : source_color = vec3(0.55, 0.68, 0.92);   // cool silver-blue
uniform vec4 lamps[4];                // x = screen x of a light that stands above the floor, y = strength (0 = off), z = 0
uniform vec3 lamp_color : source_color = vec3(1.0, 0.78, 0.42);
// Run 13 lane D (K9: "better, more complex reflections"): the stone shows through the mirror (blend: 0 = the old flat mirror colour), and LIGHTS
// reflect as lights: any pixel above 1.0 over the floor (a bolt, a beam, Ichor, a sun) reflects uncapped and smeared downward into a long streak, the
// way light lies on wet stone, so the true glow catches the reflection too. Still whole pixels: texelFetch only, the fade an ordered dither.
uniform float blend = 0.0;
uniform float hdr_k = 0.0;
// Run 14 lane C (critic: reflections 3; "should show him, shots and lights with a believable break-up"): the strip under the floor is only ~22 rows,
// so a 1:1 mirror showed his shins. squash = scene rows per mirror row: at 2 the strip holds all 44 px of him, foreshortened the way a reflection
// lies on a floor seen from the side. pixel-ok: still texelFetch of whole screen pixels (every other row is dropped, nothing is resampled or blended).
// gaps = dark lines of still water that drift down the mirror and cut it into bands.
uniform float squash = 1.0;
uniform float gaps = 0.0;
uniform float fade_k = 0.85;  // how much the mirror thins towards the bottom of the strip (the full reflection keeps more: 0.5)
uniform float lit_cap = 4.0;  // the most a reflected light adds (the chamber: her gold shield must not become a pool)
// Run 16 C: the floor mirrors only between these world x (the finale is one world now: the Hall's floor and the Lip mirror, the sky beside them does not)
uniform vec2 x_range = vec2(-1000000.0, 1000000.0);
uniform float sheen = 0.07;
// Run 19 lane C (GG's 02_hall: "noisy floor reflections"): a POLISHED floor shows its whole mirror fading toward the stone in four hard
// tone bands (no scattered dots, no striped rows), and keeps no still-water gaps or ripple; polish 0 = the wet floor as before.
uniform float polish = 0.0;  // Run 16 C: the standing-water glints (0 = none)

float hash(float n) {
	return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453);
}

float vnoise1(float p) {
	float i = floor(p);
	float f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f);
}

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

void fragment() {
	ivec2 p = ivec2(floor(FRAGCOORD.xy));
	float row = float(p.y) - floor(floor_y);
	COLOR = vec4(0.0);
	if (row < 0.0 || row >= depth) {
		discard;
	}
	float wx = float(p.x) + cam_x;
	if (wx < x_range.x || wx >= x_range.y) {
		discard;
	}
	// puddles: long strips along the floor (Demo 2 stretched noise, here fixed ranges so the strip drawn on the floor and the mirror agree),
	// their ends broken by a little noise so the edge is not a ruler line; the rest of the floor mirrors a little (damp stone)
	float puddle = damp;
	for (int i = 0; i < 6; i++) {
		if (puddles[i].y > puddles[i].x) {
			float edge = (vnoise1(wx * 0.3 + float(i) * 5.0) - 0.5) * 6.0;
			float inside = step(puddles[i].x + edge, wx) * step(wx, puddles[i].y + edge);
			puddle = max(puddle, inside);
		}
	}
	// the mirror: row `row` under the floor reads row `row` above it; ripples shift it by whole pixels, more with distance from the floor
	float k = (row + 1.0) / depth;
	float tilt = (vnoise1(row * 0.55 + TIME * 1.3) - 0.5) * 2.0;
	float shift = floor(tilt * ripple * k + 0.5);
	ivec2 src = ivec2(p.x + int(shift), int(floor(floor_y)) - 1 - int(floor(row * squash)));
	vec3 raw = texelFetch(screen_tex, src, 0).rgb;
	vec3 mirror = min(raw, vec3(cap)) * reflect_color;
	vec3 lit = vec3(0.0);
	if (hdr_k > 0.0) {
		// the light's streak: the mirror of this row and of the rows further up (a light high above the floor reaches far down the wet stone)
		for (int s = 0; s < 3; s++) {
			ivec2 q = ivec2(src.x, src.y - int(row) * s / 2 - s);
			if (q.y >= 0) {
				vec3 h = texelFetch(screen_tex, q, 0).rgb;
				float m = max(h.r, max(h.g, h.b));
				lit = max(lit, h * step(1.0, m) * (1.0 - 0.3 * float(s)));
			}
		}
		lit = min(lit * hdr_k, vec3(lit_cap));
	}
	vec3 stone = texelFetch(screen_tex, p, 0).rgb;
	if (blend > 0.0) {
		mirror = mix(mirror, stone * 0.35 + mirror, blend * 0.5);
	}
	// lamps above the floor: a vertical streak under each, cut into short dashes that drift (Demo 2's lamp_streak)
	float streak = 0.0;
	for (int i = 0; i < 4; i++) {
		if (lamps[i].y > 0.0) {
			float dx = abs(float(p.x) + 0.5 - lamps[i].x);
			float dash = step(0.42, vnoise1(row * 0.4 - TIME * 2.0 + float(i) * 7.0));
			streak = max(streak, step(dx, 1.0) * dash * lamps[i].y * (1.0 - k * 0.55));
		}
	}
	// visibility fades with the distance from the floor line: an ordered dither, alpha stays 0 or 1
	// Run 16 C (GG: reflections "should read as wet, not noise"): every dither here is on WORLD pixels (wp: the world column and the row under
	// the floor), so the pattern lies on the floor and travels with it; on screen pixels it crawled across the mirror whenever the view moved.
	ivec2 wp = ivec2(int(floor(wx)), int(row));
	float vis = puddle * strength * (1.0 - k * fade_k);
	float thr = bayer4(wp);
	bool show = vis > thr;
	// Run 19 C: a polished floor shows its whole mirror, fading in four hard tone bands toward the stone (no dots, no striped rows)
	float pol_k = 1.0;
	if (polish > 0.5) {
		show = vis > 0.06;
		pol_k = clamp(ceil(vis * 4.0) / 4.0, 0.0, 1.0);
	}
	// Run 16 C (lane A's lunge strip: "a 1 px line along the floor whenever the camera shakes"): the dither is on SCREEN pixels, so whenever a
	// shake or a pan put the floor on a screen row with the pattern's last threshold in it, every 4th pixel of the mirror's top row dropped out
	// and the floor's bright edge showed through as a dotted line for that tick. The mirror's top row is whole wherever the floor mirrors at all.
	if (row < 1.0 && vis > 0.5) {
		show = true;
	}
	if (polish < 0.5 && gaps > 0.0 && row > 2.0 && vnoise1(row * 1.9 - floor(TIME * 5.0) * 0.16 + 11.0) > 1.0 - gaps) {
		show = false;  // a band of still water: the mirror breaks here (it steps 5 times a second: no shimmer)
	}
	if (show) {
		COLOR = vec4(polish > 0.5 ? mix(stone, mirror, pol_k) : mirror, 1.0);
		COLOR.rgb += lit;
	} else if (max(lit.r, max(lit.g, lit.b)) > 0.0 && puddle * (1.0 - k * 0.5) > bayer4(wp + ivec2(1, 2))) {
		COLOR = vec4(stone + lit * 0.7, 1.0);  // a light's streak reaches past the dithered mirror
	}
	// the sheen of standing water: short level glints that stay where they are on the floor (rows 1 and 4 under the floor line, a few pixels long,
	// in the mirror's own cool colour, a small step over the stone). Still things on a surface read as water; a moving pattern read as noise.
	// Run 16 C s3 (own stills): a glint sits only ON the mirror (a pixel the mirror shows). Drawn over bare stone it let the floor's bright top edge
	// through in dashes: a dashed white line along the whole floor, worst in the dark room.
	if (show && sheen > 0.0 && puddle > 0.3 && (row == 1.0 || row == 4.0) && vnoise1(floor(wx / 3.0) * 1.7 + row * 9.0) > 0.72) {
		// a step over the MIRROR's own value (these are linear values: a flat + 0.05 on a black floor was a grey dash of 60 / 255)
		COLOR.rgb = COLOR.rgb * (1.0 + sheen * 8.0) + reflect_color * sheen * 0.1;
	}
	if (streak > bayer4(wp + ivec2(2, 1))) {
		COLOR = vec4(lamp_color * 0.9, 1.0);
	}
}
