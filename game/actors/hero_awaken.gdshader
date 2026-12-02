shader_type canvas_item;
// Awakened look without a re-bake: the material-id sheet (same layout as the hero
// strip, value = id x 20) says which pixels are hair. Hair turns white; its lit
// tone becomes a gold streak drawn above 1.0 so the HDR 2D glow picks it up.
// Ids: 5 = hair fill, 12 = hair rim (the lit outline ring around the hair), 8 = streak, 6 = the eye pixel.
// This shader makes the awakened look in normal (LDR) colours: white hair, gold streak, gold eye. The part that GLOWS (above
// 1.0, with the shine) is the overlay drawn by game/actors/hero_glow.gdshader on top of the same pixels: a canvas_item shader
// cannot write above its own item colour, so the HDR lives on a second sprite (see HeroVisual and the glow probe in the lane log).
// Every hair pixel is recoloured by tone (night 01 review round 2): the v2 hair is near-black
// (#2e2742 .. #0b0912), so the darkest tones map to white_dark instead of being left alone.

uniform sampler2D matid_tex : filter_nearest;
uniform bool awakened = false;
uniform vec3 white_light : source_color = vec3(0.973, 0.949, 0.878); // #f8f2e0
uniform vec3 white_mid : source_color = vec3(0.710, 0.706, 0.816);   // #b5b4d0
uniform vec3 white_dark : source_color = vec3(0.463, 0.424, 0.596);  // #766c98
uniform vec3 streak_hdr = vec3(1.5, 0.9, 0.18);                      // gold above 1.0: stays gold, glows

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (awakened && c.a > 0.5) {
		float id = texture(matid_tex, UV).r * 255.0 / 20.0;
		if (abs(id - 6.0) < 0.5) {
			c.rgb = vec3(0.80, 0.45, 0.06);  // faint gold eye
		} else if (abs(id - 8.0) < 0.5) {
			c.rgb = streak_hdr;              // the gold streak (the overlay lifts it above 1.0)
		} else if (abs(id - 12.0) < 0.5) {
			c.rgb = white_light;             // the lit rim of the hair
		} else if (abs(id - 5.0) < 0.5) {
			// hdr_2d is on, so sprite colours arrive linear: measure brightness in sRGB terms
			float lum = dot(pow(c.rgb, vec3(1.0 / 2.2)), vec3(0.299, 0.587, 0.114));
			if (lum > 0.20) {
				c.rgb = white_light;
			} else if (lum > 0.115) {
				c.rgb = white_mid;
			} else {
				c.rgb = white_dark;
			}
		}
	}
	COLOR = c;
}
