# Ready-to-place atmosphere (Run 30 lane A, for F's Forest and any later space)

Instance a scene as a child of the space's root (world coordinates, origin 0,0) and set its exports there; never edit these files for one
place (A owns `game/fx/**`; the placing lane owns its own scene file).
- `forest_fog.tscn` (GroundFog): x_from/x_to, floor_y (one node per ledge if the floor steps), band_h, fog_color (palette `hollow` #507a76),
  alphas (3 steps). Draws at z 4 with a hole round the hero + a 1 s wake. F2 WORLD > R30 GROUND FOG.
- `canopy_shafts.tscn` (WindowShafts): `windows` = (x, y of the gap in the canopy, width) per shaft; lean 0.28 (x per y); ray_color palette
  `hollow` #aab394; z -8, under the fighters. Every shaft needs a painted gap above it (no light without a source). F2 WORLD > R30 WINDOW LIGHT.
- `cloud_shadows.tscn` (CloudShadows): a ground band of drifting stepped shade, z -9.
- `wind_sway.tres`: the material for a hanging Sprite2D (moss, vines, cloth): anchored at its top, whole-pixel sway.
Falling leaves (GG's `leaves_wind_falling_particles`) are not adapted yet: F's call (its motes).
- `falling_leaves.tscn` (FallingLeaves): place at the top-left of the rectangle the leaves fall through; size, count (<= 32), lit/shade
  (palette `hollow` #8aa28f / #3b666a). GG's leaves shader adapted to 2D: whole-pixel leaves that tumble by swapping 3 poses (no rotation).
