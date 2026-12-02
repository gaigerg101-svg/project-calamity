class_name Mood
extends RefCounted
## Run 13 lane D (K10, GG: "mood looks: sunsets; a gloomy, grey, overcast wasteland for the long stretch under the dead god (like Gachiakuta), where the
## characters and places feel dull; vibrant, fiery scenes"). One preset = the room's ambient, his rim and key side, the final grade (saturation, contrast,
## tint), the sky's two ends and the weather. Placeholder tiles only: light, sky bands and weather make the mood, never a drawn background.
##   Mood.apply(room, rig, grade, id)   sets them all

const PRESETS: Dictionary = {
	&"sunset": {
		"ambient": Color(0.92, 0.72, 0.66), "rim": Color("ffc890"), "key_dir": Vector2(-1.0, -0.25),
		"sat": 1.05, "contrast": 1.04, "tint": Color(1.04, 0.97, 0.92), "key": 0.12,
		"sky_top": Color("2e2273"), "sky_low": Color("ff7a66"), "sun": true, "weather": &"dust", "outline": Color("1a1526"),
		"ridge": 0.7, "fog": Color("ffc890"), "fog_k": 0.42,  # Run 14 C: a far ridge and a peach haze low down: he is the dark shape on it
	},
	&"wasteland": {
		"ambient": Color(0.6, 0.62, 0.6), "rim": Color("f8f2e0"), "key_dir": Vector2(-0.2, -1.0),
		"sat": 0.42, "contrast": 0.86, "tint": Color(0.96, 0.98, 0.95), "key": 0.35,
		"sky_top": Color("4a4e5c"), "sky_low": Color("766c98"), "sun": false, "weather": &"dust", "god": true, "outline": Color("1a1526"),
		"fog": Color("f8f2e0"), "fog_k": 0.8,  # Run 14 C (grey on grey): pale fog lies over the dead god's base, so he is a dark figure on pale grey, with a dark edge
		"glare": [470, 58, 190, 64, Color("b5b4d0"), 0.2], "ribs_px": 3,  # Run 16 C s4: where the light comes from (a paler patch in the overcast, 2 flat steps), and ribs with some body
	},
	&"fiery": {
		"ambient": Color(0.9, 0.55, 0.42), "rim": Color("ffc890"), "key_dir": Vector2(-0.9, 0.4),
		"sat": 1.28, "contrast": 1.1, "tint": Color(1.06, 0.95, 0.88), "key": 0.12,
		"sky_top": Color("4e1030"), "sky_low": Color("e8823a"), "sun": false, "weather": &"embers", "outline": Color("1a1526"),
		"fog": Color("ffc890"), "fog_k": 0.34,  # Run 14 C (dark on red): the fire's glow is brightest in the band he plays in
		"glare": [320, 318, 330, 70, Color("ffc890"), 0.3],  # Run 16 C s4: the fire's light rising from under the horizon in 2 flat steps (the lead took the new far ridge out again: no new scenery, GG's rule)
	},
}
const IDS: Array[StringName] = [&"sunset", &"wasteland", &"fiery"]


## Run 15 C (tiny edit in lane B's file): the mood in force and the rig it lit, so the aura can tell a pale room (it adds a darker contour on the
## wasteland's pale ground). Once that rig is freed (the room left), no mood is in force.
static var current: StringName = &""
static var _current_rig: WeakRef = null


static func in_force() -> StringName:
	if _current_rig == null or _current_rig.get_ref() == null:
		return &""
	return current


static func apply(rig: LightRig, grade: PostGrade, id: StringName) -> void:
	current = id
	_current_rig = weakref(rig) if rig != null else null
	var p: Dictionary = PRESETS.get(id, PRESETS[&"sunset"]) as Dictionary
	if rig != null:
		rig.ambient = p["ambient"] as Color
		rig.hero_rim = p["rim"] as Color
		rig.key_dir = p["key_dir"] as Vector2
		rig.hero_outline = 0.55 if id == &"wasteland" else 0.7  # he reads in every mood: dark against a bright sky, a faint pale line in the grey (pass 3: 0.7 read as a sticker)
		rig.hero_outline_color = p["outline"] as Color
		rig.hero_key_energy = float(p.get("key", 0.3))  # a light only he receives, from the mood's key side: his rim and shape in every mood
		rig.hero_key_color = p["rim"] as Color
		if rig.hero_mat != null:
			rig.hero_mat.set_shader_parameter(&"rim_px", 2)  # a 2 px rim in 2 steps (full, half): it reads on a busy field
			rig.hero_mat.set_shader_parameter(&"rim_bands", 1)
		if rig.hero_mat != null:
			rig.hero_mat.set_shader_parameter(&"key_dir", rig.key_dir)
	if grade != null:
		grade.set_mood(float(p["sat"]), float(p["contrast"]), p["tint"] as Color)
