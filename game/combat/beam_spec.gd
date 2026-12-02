class_name BeamSpec
extends Resource
## Run 10 contract 1 (docs/design/R10_CONTRACTS.md): what a Beam looks like and does. The magic beam and the bow laser each build one
## (HeroCombat._magic_beam_spec / _laser_spec); Beam.fire lays it. Fields past the contract (seg ids, share, the sweep move) keep the
## magic beam's Run 03 / Run 07 rules exactly.

@export var look_id: StringName = &""  ## fx id of the 40 px segment sheet (16 aims)
@export var piece20_id: StringName = &""  ## the 20 px tail piece ("" = only whole pieces)
@export var piece10_id: StringName = &""  ## the 10 px tail piece
@export var head_id: StringName = &""  ## muzzle flare at the origin ("" = none)
@export var head_offset_px: float = 0.0  ## the muzzle flare sits this far along the beam (the bow laser: in front of the bow, off his hand)
@export var tail_id: StringName = &""  ## end flare where a wall stops it ("" = none)
@export var tail_at_edge: bool = false  ## also lay the end flare where the beam simply ends (the old fixed-length magic beam)
@export var width_px: int = 12  ## hitbox thickness (the sweep's half = width / 2)
@export var max_len_px: float = 0.0  ## 0 = to the screen edge (+ edge_pad); > 0 = this fixed length
@export var len_share: float = 1.0  ## share of the screen-edge length (a short magic charge)
@export var edge_pad: float = 12.0  ## px past the screen edge, so the beam always touches the picture's edge
@export var view_rect: Rect2 = Rect2()  ## the screen in world space (empty = 640 x 360 round the owner)
@export var snap_rows: bool = false  ## turn the aim to the nearest drawn row of look_id, so the pieces line up exactly (the bow laser)
@export var exact_tail: bool = true  ## 40 px pieces then a 20 and a 10 px piece (end within 5 px)
@export var through_walls: bool = false  ## magic: true (Run 07); bow laser: false (the first wall stops it)
@export var pierce: bool = true
@export var life_f: int = 3  ## ticks the Beam node stays (the pieces play their own sheet)
@export var hit_every_f: int = 0  ## 0 = one hit per enemy per beam
@export var damage: int = 0  ## 0 = the move's own damage
@export var hitstop_tier: int = 0  ## 0 = the move's own tier
@export var shake_px: int = 0
@export var shake_f: int = 0
@export var light_color: Color = Color(0, 0, 0, 0)
@export var light_energy: float = 0.0  ## 0 = no light (lane E reads it)
@export var light_radius_px: int = 0
## The damage: the move whose numbers the sweep carries (null = a look only), its multiplier and the hit callback.
@export var attack: AttackData = null
var damage_mult: float = 1.0
var hit_cb: Callable = Callable()
var sfx_layer: StringName = &""  ## an extra sound event on the first tick (SoundCues.play_id), e.g. &"bow_laser"
## Run 11 A4 (GG: "a real long laser, not one that ends early"; the mage's beam "too short"): a held beam that SWEEPS. Every relay_every_f
## ticks it asks aim_cb () -> [origin: Vector2, dir: Vector2] where the hand and the pointer are now, measures again and lays its pieces
## again there (the old pieces go); damage sweeps every hit_every_f ticks along the beam as it is then. Empty aim_cb = a still beam.
var aim_cb: Callable = Callable()
var relay_every_f: int = 3
var sweep_damage: int = 0  ## damage of each sweep after the first (0 = the same as the first)
## Run 12 C1 (contract 2): the drawn line's colours (an art/palette.json ramp: the owner's) and its band half-widths (core, hot, mid, rim).
var line_ramp: String = ""
var carry_ramp: Array[Color] = []  ## Run 23 A (TierCarry): the beam of a carried move draws in the weapon's carry ramp instead of line_ramp
var line_halves: PackedFloat32Array = PackedFloat32Array()
## Run 12 C3 (committed big moves): a sweeping beam turns toward the pointer at most this many degrees per tick (0 = it snaps, the Run 11 way).
var turn_deg_f: float = 0.0
## Run 12 C3 (Juice, contract 4): how big this release is, 0..1 (scales the shake; >= 0.8 also shows an impact frame). 0 = the Run 11 shake.
var power: float = 0.0
