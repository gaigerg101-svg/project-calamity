class_name DesireGallery
extends CanvasLayer
## Run 19 lane A (brief section 3: "The attack gallery (Esc > CHEATS > ATTACK GALLERY, phase 1/2/3) plays every attack of a phase in order,
## in god mode, with its name on screen. For GG, the critics and the captures"). The room adds this node when `phase` > 0: god mode on, his
## health and Desire's held (it never ends the phase), the form's picker fed the phase's attacks in order, again and again, and the name of
## the one running drawn at the top of the screen in the pixel font.

static var phase: int = 0  ## 0 = no gallery; 1 Hall, 2 Cloister, 3 Fall (set by FinaleRoom.cheat before the load)

var room: FinaleRoom = null
var label: Label = Label.new()
var _fed: bool = false
var shown: Array[StringName] = []  ## tests: every move id it has named, in order


static func ids_for(p: int) -> Array[StringName]:
	var out: Array[StringName] = []
	match p:
		1:
			out.assign(DesireTall.ATTACKS)
			out.append(&"last_snatch")
		2:
			out.assign(DesireCrawl.ATTACKS)
		3:
			out.assign(DesireSky.ATTACKS)
	return out


static func name_of(id: StringName) -> String:
	for d: Dictionary in [DesireTall.NAMES, DesireCrawl.NAMES, DesireSky.NAMES]:
		if d.has(id):
			return String(d[id])
	return String(id).to_upper().replace("_", " ")


func _ready() -> void:
	layer = 40
	name = "AttackGallery"
	label.add_theme_font_override(&"font", DamageNumber.pixel_font())
	label.add_theme_font_size_override(&"font_size", 16)
	label.add_theme_color_override(&"font_color", Color("f8f2e0"))
	label.add_theme_color_override(&"font_outline_color", Color("12081a"))
	label.add_theme_constant_override(&"outline_size", 2)
	label.position = Vector2(0, 40)
	label.size = Vector2(640, 20)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	F2Tunables.set_value(CheatsPage.GOD, true)


func _exit_tree() -> void:
	F2Tunables.set_value(CheatsPage.GOD, false)


func _physics_process(_delta: float) -> void:
	if room == null or not is_instance_valid(room) or room.desire == null:
		return
	var d: DesireFinale = room.desire
	room.hero.hp = room.hero.max_hp
	if d.health.max_hp > 0:
		d.health.hp = maxi(2, roundi(float(d.health.max_hp) * 0.4))  # a mid-fight share: full patterns, never the end
	if not _fed:
		var q: Array[StringName] = DesireGallery.ids_for(phase)
		match phase:
			1:
				if d.tall != null:
					d.tall.gallery = q
					_fed = true
			2:
				if d.crawl != null:
					d.crawl.gallery = q
					_fed = true
			3:
				if d.sky != null:
					d.sky.gallery = q
					if d.fall_open_left > 0:
						d.fall_open_left = 0
					_fed = true
	var mid: StringName = d.move_id
	var all: Array[StringName] = DesireGallery.ids_for(phase)
	if mid != &"" and mid in all:
		if shown.is_empty() or shown[-1] != mid:
			shown.append(mid)
		label.text = "ATTACK GALLERY  %d/%d  %s" % [all.find(mid) + 1, all.size(), DesireGallery.name_of(mid)]
	elif label.text == "":
		label.text = "ATTACK GALLERY  PHASE %d" % phase
