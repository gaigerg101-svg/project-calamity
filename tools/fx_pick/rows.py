"""Run 08 A1: the effects pick page rows. One row = one game event, three pixelfx candidates (A, B, C).

Each cell: effect id, owner ramp (art/palette.json ramps.*), where it sits (anchor) and which hero drawing it is
shown with. Hero drawings were picked by eye from contact sheets of assets/approved/hero_pl/*.png, not by clip name.
"nothing" is a real candidate (soft land, GG: soft landings throw no dust).

anchor (relative to the hero's feet; actor effects always use their own origin = the actor's feet):
  feet, front (contact point, chest height, in front), hand, body, head, ground_front, behind, center (cell centre)
"""
from __future__ import annotations

# event -> (owner ramp, anchor for non-actor effects, hero clip, hero drawing, [A, B, C])
ROWS: list[tuple[str, str, str, str, str, int, list[str]]] = [
    # id, event, ramp, anchor, clip, drawing, candidates
    ("01", "light hit", "steel", "front", "sword_hit1", 4, ["impacts/ricochet", "ice/snowflake-burst", "pickups/power-star"]),
    ("02", "heavy hit", "ferrum", "front", "sword_hit3", 4, ["lightning/zap-hit", "melee/whip-crack", "impacts/blunt-hit"]),
    ("03", "crit", "ferrum", "front", "sword_hit3", 5, ["arcane/mana-burst", "explosions/firework-burst", "impacts/crit-hit"]),
    ("04", "parry", "tell_parry", "hand", "parry_ferrum", 2, ["impacts/shield-block", "explosions/implosion", "impacts/parry"]),
    ("05", "perfect parry", "mercy", "hand", "parry_ferrum", 3, ["ice/frost-nova", "holy/smite", "arcane/time-stop"]),
    ("06", "soft land", "bone", "feet", "jump_land", 1, ["nothing", "calamity/world_drop_splash", "calamity/fizzle-puff"]),
    ("07", "hard land", "bone", "feet", "land_hard", 1, ["water/splash", "water/ripples", "impacts/heavy-landing"]),
    ("08", "dash", "steel", "behind", "dash", 2, ["calamity/dash-thin", "status/haste", "ice/frost-breath"]),
    ("09", "glide", "steel", "body", "jump_fall", 0, ["calamity/dash-wind@-90", "calamity/world_feather", "calamity/world_leaf"]),
    ("10", "Ichor drop", "ichor", "ground_front", "idle", 0, ["spawn/coin-drop", "pickups/crystal-shard", "pickups/gem-spin"]),
    ("11", "Ichor pickup", "ichor", "body", "idle", 1, ["ui/coin-collect", "pickups/xp-orb", "pickups/coin-spin"]),
    ("12", "level-up / unlock", "ichor", "body", "magic_starfall", 2, ["ui/level-up", "ui/achievement", "pickups/loot-beam"]),
    ("13", "tier-up on the blade", "ichor", "hand", "sword_hit1", 7, ["lightning/charge-up", "arcane/spell-charge", "holy/blessing"]),
    ("14", "Seraph Wings flap", "mercy", "body", "jump_fall", 1, ["holy/feather-burst", "calamity/world_wings_flap", "nature/leaf-storm"]),
    ("15", "Ember Greaves trail", "umbra", "heels", "run", 3, ["fire/campfire", "fire/torch", "fire/fireball"]),
    ("16", "Veil blink", "arcanum", "body", "dash", 2, ["arcane/portal", "spawn/dissolve-burn", "spawn/disintegrate"]),
    ("17", "Storm Choker thunderclap", "soul_ink", "body", "magic_cast_r", 3, ["lightning/lightning-strike", "lightning/chain-lightning", "lightning/ball-lightning"]),
    ("18", "Grave Lantern slam", "hunger", "feet", "land_hard", 1, ["moves/earth-stomp", "shadow/shadow-tendrils", "moves/ground-pound"]),
    ("19", "burn", "umbra", "body", "hurt", 1, ["status/burning", "status/rage", "fire/brazier"]),
    ("20", "bleed", "ferrum", "body", "hurt", 1, ["status/bleeding", "water/drip", "water/fountain"]),
    ("21", "slow", "soul_ink", "body", "hurt", 1, ["status/slowed", "status/frozen", "status/petrified"]),
    ("22", "stun", "ichor", "head", "hurt", 1, ["lightning/electrified", "ice/freeze", "shadow/hex-sigil"]),
    ("23", "Spin Slash", "ferrum", "body", "sword_spin", 3, ["ice/blizzard-vortex", "water/whirlpool", "fire/fire-tornado"]),
    ("24", "Charged Cleave", "ferrum", "ground_front", "sword_cleave_hit", 3, ["melee/hammer-smash", "melee/spear-sweep", "water/wave-crash"]),
    ("25", "Reaper", "ferrum", "ahead", "sword_reap", 3, ["shadow/soul-drain", "shadow/necro-skulls", "spawn/summon-rise"]),
    ("26", "Rune Pillar", "arcanum", "ground_front", "magic_pillar", 3, ["holy/holy-pillar", "ice/ice-crystal", "ice/icicle-fall"]),
    ("27", "Starfall", "arcanum", "ground_front", "magic_starfall", 2, ["weather/shooting-stars", "projectiles/magic-missile", "arcane/star-fall"]),
    ("28", "Void Orb", "arcanum", "ahead", "magic_void", 4, ["shadow/black-hole", "shadow/eclipse", "arcane/arcane-orb"]),
    ("29", "arrow trail", "sagitta", "front", "magic_cast_r", 4, ["projectiles/arrow", "projectiles/flare", "arcane/arcane-missiles"]),
    ("30", "arrow hit", "sagitta", "front", "magic_cast_r", 5, ["ice/ice-shatter", "impacts/hit-spark", "water/rain-splash"]),
    ("31", "charged-shot release", "sagitta", "hand", "magic_cast_r", 3, ["moves/arrow-shot", "moves/ice-lance-throw", "water/water-jet"]),
    ("32", "room change", "ui", "center", "run", 3, ["transitions/iris", "transitions/diamond-wipe", "transitions/blinds"]),
    ("33", "death", "soul_ink", "center", "death", 4, ["transitions/shatter-wipe", "transitions/pixel-dissolve", "shadow/curse"]),
    ("34", "respawn", "mercy", "feet", "idle", 0, ["spawn/respawn-beam", "spawn/spawn-portal", "holy/heal-aoe"]),
    ("35", "boss intro", "desire_glow", "center", "idle", 2, ["transitions/slash-wipe", "weather/aurora", "ui/quest-complete"]),
    ("36", "damage number", "ui", "head", "sword_hit1", 4, ["ui/damage-number", "ui/crit-number", "ui/combo-counter"]),
    ("37", "HUD hit", "tell_dodge", "center", "hurt", 1, ["ui/health-bar-hit", "ui/heart-lost", "transitions/burn-away"]),
    # Run 12 D (GG shot 8: "the occasional thin vertical beam looks bad"): it is path_smite (holy/smite), the tier 8 Ichor extra of
    # every path finisher (magic's third bolt, the bow's third arrow). Its replacement: a burst ON the target, not a column to the sky.
    ("49", "Ichor finisher extra (tier 8)", "ichor", "front", "magic_cast_r", 5, ["holy/sunburst", "arcane/rune-circle", "explosions/implosion"]),
    # Run 13 (lead): the finale's attacks and the beats. Gold ramp only on parry tells, red only on dodge tells.
    ("60", "Three Gifts palm (gold tell)", "tell_parry", "front", "parry_ferrum", 2, ["moves/holy-smite", "calamity/palm-rune", "calamity/world_palm_light"]),
    ("61", "Last Gift (gold tell, big)", "tell_parry", "front", "parry_ferrum", 3, ["holy/sunburst", "calamity/world_sunburst", "holy/resurrection"]),
    ("62", "Dive-bomb impact (red)", "tell_dodge", "ground_front", "idle", 0, ["impacts/ground-slam", "moves/ground-pound", "nature/quake"]),
    ("63", "Wing sweep (red)", "desire_wine", "front", "hurt", 1, ["melee/heavy-cleave", "melee/scythe-reap", "melee/spear-sweep"]),
    ("64", "Shard ring (gold tell)", "tell_parry", "ahead", "jump_fall", 0, ["calamity/sp-spin-ring", "holy/halo", "ice/ice-shatter"]),
    ("65", "Debris throw", "bone", "ahead", "jump_fall", 1, ["nature/boulder", "explosions/dirt-explosion", "fire/meteor"]),
    ("66", "Sky lance (red)", "tell_dodge", "ground_front", "jump_fall", 0, ["calamity/world_holy_column", "lightning/lightning-strike", "calamity/sp-pillar-column"]),
    ("67", "Clash (grab parried)", "tell_parry", "front", "parry_ferrum", 3, ["impacts/parry", "calamity/parry-flash", "lightning/thunderclap"]),
    ("68", "Her form cracks", "desire_ivory", "center", "idle", 0, ["shadow/eclipse", "spawn/shatter-death", "transitions/shatter-wipe"]),
    ("69", "Fall: flare", "steel", "body", "jump_fall", 1, ["calamity/dash-wind@-90", "holy/feather-burst", "calamity/dust-puff"]),
    ("70", "Fall: dive streak", "steel", "behind", "jump_fall", 0, ["calamity/dash-thin@90", "calamity/dash-wind@90", "status/haste"]),
    ("71", "Final blow", "steel", "front", "sword_hit3", 5, ["impacts/crit-hit", "calamity/crit-hit", "spawn/disintegrate"]),
    ("72", "Beat: aura burst", "soul_ink", "body", "magic_starfall", 2, ["calamity/awaken-halo", "arcane/mana-burst", "holy/blessing"]),
    ("73", "Beat: poise break", "bone", "front", "sword_hit3", 4, ["explosions/implosion", "impacts/hit-flash", "arcane/time-stop"]),
    ("74", "Beat: perfect parry rings", "tell_parry", "hand", "parry_ferrum", 3, ["calamity/sp-spin-ring", "holy/divine-shield", "ice/frost-nova"]),
]

# events whose cells are drawn on the target side, not the hero: nothing special here; the anchor says where.
LETTERS = "ABC"
# hit rows: a plain target stands 50 px in front of the hero; non-actor effects sit at its contact point
TARGET_ROWS = {"01", "02", "03", "30", "49"}
# rows where actor effects are placed by their box at the anchor too (their own origin puts them off screen)
FORCE_BOX = {"08", "15", "25", "28"}
# KEEP cell: what the game shows for this event today (data/fx_catalog*.json key), None = nothing yet
CURRENT = {"01": "hit_spark", "02": "hit_impact", "03": "crit_hit", "04": "parry_flash", "05": None,
           "06": "land_soft", "07": "land_hard", "08": "dash_burst", "09": "acc_glide_wind", "10": None, "11": None,
           "12": "relic_unlock_burst", "13": None, "14": "holy_feather_burst", "15": "acc_ember_boot",
           "16": "dash_blink_out", "17": "lightning_thunderclap", "18": "impacts_ground_slam",
           "19": "status_burning", "20": "status_bleeding", "21": None, "22": "status_shocked",
           "23": "alt_spin_slash", "24": "alt_heavy_cleave", "25": "alt_scythe_reap", "26": "alt_rune_pillar",
           "27": "alt_starfall", "28": "alt_void_orb", "29": "sagitta_arrow", "30": "hit_impact_sagitta",
           "31": "sagitta_full_draw", "32": None, "33": None, "34": None, "35": None, "36": None, "37": None, "49": "path_smite"}
