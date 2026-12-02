shader_type canvas_item;
// Run 23 A (item 3, TierCarry): the tier-up look carried on his next swings. Every lit pixel of the effect is mapped by its luminance into
// the weapon's 4-colour carry ramp (to_0 dark .. to_3 bright); the ink outline (luminance under ink_l) stays. The output is only the ramp's
// own palette colours, so no gold highlight of the source sheet survives; alpha stays 0 or 255 (nothing blended).
uniform vec3 to_0 : source_color;
uniform vec3 to_1 : source_color;
uniform vec3 to_2 : source_color;
uniform vec3 to_3 : source_color;
uniform float ink_l = 0.13;
uniform float t1 = 0.30;
uniform float t2 = 0.50;
uniform float t3 = 0.75;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a > 0.5) {
		float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		if (l >= ink_l) {
			c.rgb = l < t1 ? to_0 : (l < t2 ? to_1 : (l < t3 ? to_2 : to_3));
		}
		c.a = 1.0;
	} else {
		c.a = 0.0;
	}
	COLOR = c;
}
