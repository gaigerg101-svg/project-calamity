shader_type canvas_item;
// Run 03 A1: the awakened look of the rig hero (the retired bake hero's hero_awaken.gdshader read a material-id sheet the rig does not have).
// The sprite this shader sits on is an overlay of assets/approved/hero_rig/upper_awaken*.png, the awakening MASK (data, never drawn as it is):
//   hair  R = whitening rank x 2 (0..100 x 2), G = tone x 60 (0 lit, 1 mid, 2 dark), B = 64 on the hair's outer rim
//   eye   B = 255      vein  R = 0, B = 130 (faint lines on the hands)
// mask_tex is the same page of the mask as the frame on screen (hero_rig_visual.gd keeps it in step), sampled raw (no colour conversion).
// mode 0 = the WHITE overlay: hair with rank <= limit turns white (three whites by tone). mode 1 = the GOLD overlay: eyes, hand lines,
// the hair's rim and the flash; its sprite carries an HDR self_modulate (a canvas_item shader cannot write above its item's colour), so
// only these emissive pixels go above 1.0 and the glow picks them up.
uniform sampler2D mask_tex : filter_nearest;
uniform int mode = 0;
uniform float limit = 0.0;
uniform float eyes = 0.0;
uniform float veins = 0.0;
uniform float rim = 0.0;
uniform float flash = 0.0;
// palette colours: white, steel (b5b4d0), steel_dark (766c98), ichor_3, ichor_4, ichor_2
uniform vec3 white_light : source_color = vec3(0.973, 0.949, 0.878);
uniform vec3 white_mid : source_color = vec3(0.710, 0.706, 0.816);
uniform vec3 white_dark : source_color = vec3(0.463, 0.424, 0.596);
uniform vec3 gold : source_color = vec3(1.0, 0.788, 0.204);
uniform vec3 gold_hi : source_color = vec3(1.0, 0.941, 0.541);
uniform vec3 gold_lo : source_color = vec3(0.878, 0.541, 0.078);

void fragment() {
	vec4 m = texture(mask_tex, UV);
	vec4 c = vec4(0.0);
	if (m.a > 0.5) {
		float rank = m.r * 255.0 * 0.5;
		float tone = m.g * 255.0 / 60.0;
		float b = m.b * 255.0;
		bool is_hair = rank > 0.5;
		bool is_eye = b > 200.0;
		bool is_vein = !is_hair && !is_eye && b > 100.0;
		bool is_rim = is_hair && b > 40.0 && b < 100.0;
		bool white = is_hair && rank <= limit;
		if (mode == 0) {
			if (white) {
				c = vec4(tone < 0.5 ? white_light : (tone < 1.5 ? white_mid : white_dark), 1.0);
			}
		} else {
			if (is_eye && eyes > 0.5) {
				c = vec4(gold_hi, 1.0);
			} else if (is_vein && veins > 0.5) {
				c = vec4(gold_lo, 1.0);
			} else if (is_hair && flash > 0.5) {
				c = vec4(tone < 0.5 ? gold_hi : (tone < 1.5 ? gold : gold_lo), 1.0);
			} else if (is_rim && white && rim > 0.5) {
				c = vec4(gold_hi, 1.0);
			}
		}
	}
	COLOR = c;
}
