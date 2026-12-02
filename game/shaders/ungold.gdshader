shader_type canvas_item;
render_mode unshaded;
// Run 13 lane D (gold audit, critic b3): gold means parry only. Some drawings that are not parry bake the gold ramp in (the hook head of the grapple):
// this swaps those exact palette colours for steel, pixel for pixel (an exact palette swap: no blend, no filter), and leaves every other colour alone.
// Unshaded: a warm room light never tints it back towards gold.

const vec3 GOLD_4 = vec3(1.0, 0.941, 0.541);   // fff08a
const vec3 GOLD_3 = vec3(1.0, 0.788, 0.204);   // ffc934
const vec3 GOLD_2 = vec3(0.878, 0.541, 0.078); // e08a14
const vec3 STEEL_HI = vec3(0.973, 0.949, 0.878); // f8f2e0
const vec3 STEEL = vec3(0.71, 0.706, 0.816);     // b5b4d0
const vec3 STEEL_MID = vec3(0.463, 0.424, 0.596); // 766c98

void fragment() {
	vec4 c = COLOR;
	vec3 s = pow(clamp(c.rgb, 0.0, 1.0), vec3(1.0 / 2.2));  // the 2D buffer is linear (HDR 2D): compare in sRGB
	vec3 o = s;
	if (distance(s, GOLD_4) < 0.03) {
		o = STEEL_HI;
	} else if (distance(s, GOLD_3) < 0.03) {
		o = STEEL;
	} else if (distance(s, GOLD_2) < 0.03) {
		o = STEEL_MID;
	}
	COLOR = vec4(pow(o, vec3(2.2)), c.a);
}
