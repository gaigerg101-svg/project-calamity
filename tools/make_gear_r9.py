"""Run 09 Step 0 (lead): writes data/gear.json, the one gear file read by the paper doll, the Grimoire and combat.

Builders add new items by editing data/gear.json directly (this script only made the first version; do not re-run it
after builders have added rows). Tier damage comes from data/weapon_tiers.json, tier cost from data/tree_pages.json.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
wt = json.loads((ROOT / "data/weapon_tiers.json").read_text())
tp = json.loads((ROOT / "data/tree_pages.json").read_text())
cost = {int(k): int(v) for k, v in tp["tier_cost"].items()}

RAMP = {"ferrum": "ferrum", "sagitta": "sagitta", "arcanum": "arcanum"}


def tiers(w: str) -> list:
    out = []
    for t in wt["weapons"][w]["tiers"]:
        n = int(t["tier"])
        out.append({
            "tier": n,
            "name": t["name"],
            "ramp": RAMP[w] if n < 7 else "ichor",
            "glow": n >= 4,
            "particle": "" if n < 6 else "LEAD_PICK_BY_EYE",
            "damage_mult": float(t["damage"]),
            "cost": 0 if n == 1 else cost.get(n, 5),
        })
    return out


items = [
    # weapons: fit either weapon slot (main = left click, alt = the second weapon you swap to)
    {"id": "ferrum", "slot": "weapon_main", "fits": ["weapon_main", "weapon_alt"], "name": "Ferrum",
     "effect": "A sword: three cuts, the arc is the hitbox", "icon": "", "ichor_cost": 0,
     "stats": {}, "look": {"layer": {"sprite": "sword", "socket": "hand", "z": "by_key", "anim": "sword_keys"}},
     "tiers": tiers("ferrum")},
    {"id": "arcanum", "slot": "weapon_alt", "fits": ["weapon_main", "weapon_alt"], "name": "Arcanum",
     "effect": "Magic: bolts on left click, one beam to the screen edge on right click", "icon": "", "ichor_cost": 0,
     "stats": {}, "look": {"layer": {"sprite": "hand_glow", "socket": "hand", "z": "front", "anim": "tier_glow"}},
     "tiers": tiers("arcanum")},
    {"id": "sagitta", "slot": "weapon_main", "fits": ["weapon_main", "weapon_alt"], "name": "Sagitta",
     "effect": "A bow: aim with the mouse, hold to keep shooting, hold longer for a charged shot", "icon": "",
     "ichor_cost": 0, "stats": {}, "look": {"layer": {"sprite": "bow", "socket": "hand", "z": "by_key", "anim": "bow_keys"}},
     "tiers": tiers("sagitta")},
    # armour: worn, a dye on coat + trousers. Academy = the drawings as they are (no dye)
    {"id": "academy_robes", "slot": "armor", "name": "Academy Coat", "effect": "What he wore to the academy",
     "icon": "", "ichor_cost": 0, "stats": {}, "look": {"dye": {}, "glow": {}}},
    # boots
    {"id": "ember_greaves", "slot": "boots", "name": "Ember Greaves",
     "effect": "+20% top run speed, +40% acceleration, embers at the heels", "icon": "", "ichor_cost": 4,
     "stats": {"run_speed_mult": 1.2, "accel_mult": 1.4},
     "look": {"dye": {"boots": "umbra"}, "glow": {"boots": "sole"}, "fx": {"trail": "fire/fireball", "anchor": "heels", "max_alive": 3}}},
    # accessories (any of acc1, acc2, acc3; acc3 is locked until bought)
    {"id": "seraph_wings", "slot": "acc", "name": "Seraph Wings",
     "effect": "Hold Jump in the air after your jumps to fly up, then glide", "icon": "", "ichor_cost": 6,
     "stats": {"flight_time": 0.6},
     "look": {"layer": {"sprite": "seraph_wings", "socket": "back", "z": "behind", "anim": "wings"}}},
    {"id": "veil_hollow", "slot": "acc", "name": "Veil of the Hollow", "effect": "Your dash becomes a blink",
     "icon": "", "ichor_cost": 4, "stats": {}, "look": {}},
    {"id": "storm_choker", "slot": "acc", "name": "Storm Choker",
     "effect": "A perfect parry lets out a thunderclap", "icon": "", "ichor_cost": 4, "stats": {}, "look": {}},
    {"id": "grave_lantern", "slot": "acc", "name": "Grave Lantern",
     "effect": "A hard landing shakes the ground", "icon": "", "ichor_cost": 3, "stats": {}, "look": {}},
]

doc = {
    "_about": (
        "Run 09 contract (lead, Step 0). ONE gear file: the paper doll (lane B), the Grimoire and Inventory (lane C) and combat "
        "(lanes A, B) read it, through Inventory, never directly from game code other than Inventory. Builders add rows; nobody "
        "renames a field. slot: weapon_main | weapon_alt | armor | boots | acc (acc1, acc2, acc3; acc3 locked until bought). "
        "look: {layer: {sprite, socket, z, anim}} for things that stick out (socket: hand | hand_back | back | head | foot_l | foot_r; "
        "z: behind | front | by_key = per drawing from the clip's key) and/or {dye: {region: ramp}, glow: {region: rim|sole}} for things "
        "that are worn (region: boots | coat | trousers | gloves; ramp: a key of art/palette.json ramps). fx: optional effect rows, "
        "only effects from data/fx_picks.json. stats: summed by Inventory.stat(name) (names below). Weapons: tiers[1..8] "
        "{ramp, glow (1 px rim from tier 4), particle (an effect picked by eye, tier 6+), damage_mult, cost}. Prices are first "
        "guesses (GG to confirm)."
    ),
    "stats_known": {
        "run_speed_mult": "x top run speed (product)",
        "accel_mult": "x ground acceleration (product)",
        "air_jumps": "+ air jumps (sum; at most 3 in total with wings)",
        "flight_time": "s of wing rise (max)",
        "max_hp": "+ max HP (sum)",
        "damage_taken_mult": "x damage taken (product)",
        "damage_mult": "x damage dealt (product)",
        "draw_speed_mult": "x bow draw speed (product; 1.25 = 25% faster)",
        "pierce": "+ enemies an arrow passes through (sum)",
    },
    "slots": ["weapon_main", "weapon_alt", "armor", "boots", "acc1", "acc2", "acc3"],
    "locked_slots": {"acc3": {"ichor_cost": 6}},
    "start": {"owned": ["ferrum", "arcanum", "sagitta", "academy_robes"],
              "equipped": {"weapon_main": "ferrum", "weapon_alt": "arcanum", "armor": "academy_robes"}},
    "items": items,
}
(ROOT / "data/gear.json").write_text(json.dumps(doc, indent=1) + "\n")
print("wrote data/gear.json:", len(items), "items")
