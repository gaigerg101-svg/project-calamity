"""Run 60 F (U6): the purse a player carries beside the ladder of what he can buy in BEGIN's story.

The purse points were read from the HUD in Run 59's final whole-route walk stills (main: proofs/r59/walk_final_a2fc951b/stills, the bot at
DAMAGE x10, which also picks up drops a person might miss): the still's number is the purse at that moment. The ladder is the ten working
nodes (data/skills_r38.json) at the story price (data/tree_pages.json r60_node_cost; the old price beside it), cheapest first among the
open ones (a node opens when its "requires" are owned; kit:grapple at the Snow's S2 shrine, kit:float later).
  python tools/r60f/purse_curve.py
"""
from __future__ import annotations
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PURSE = [("forest s5 (the shrine's area)", 12, "0336_forest_s5"), ("after the Sapheart", 30, "0412_join_s0"), ("the Falls (S3)", 67, "0592_snow_falls_s3"),
         ("before Rimefang (S6)", 100, "0724_snow_mountain_s6"), ("after Rimefang", 112, "0796_snow_join_j"), ("after the Iron Procession", 142, "0944_wasteland_r57_done")]


def main() -> None:
    nodes = json.loads((ROOT / "data/skills_r38.json").read_text(encoding="utf-8"))["nodes"]
    price = json.loads((ROOT / "data/tree_pages.json").read_text(encoding="utf-8"))["r60_node_cost"]
    owned: set[str] = set()
    spent = 0
    kit = {"grapple": "before Rimefang (S6)", "float": "after the Iron Procession"}
    reached: set[str] = set()
    print("%-28s %6s  %s" % ("stop", "purse", "bought there (story price / old price)"))
    for stop, purse, still in PURSE:
        reached.add(stop)
        have_kit = {k for k, at in kit.items() if any(s == at for s in reached) or at in reached}
        bought = []
        while True:
            open_ = [n for n in nodes if n["id"] not in owned and all((r[4:] in have_kit) if r.startswith("kit:") else (r in owned) for r in n.get("requires", []))]
            open_.sort(key=lambda n: price[n["id"]])
            if not open_ or spent + price[open_[0]["id"]] > purse:
                break
            n = open_[0]
            owned.add(n["id"])
            spent += price[n["id"]]
            bought.append("%s %d/%d" % (n["id"], price[n["id"]], n["cost"]))
        print("%-28s %6d  %s   (spent %d, still %s)" % (stop, purse, ", ".join(bought) or "-", spent, still))
    print("ladder total %d (old %d); owned at the end %d of %d" % (sum(price.values()), sum(n["cost"] for n in nodes), len(owned), len(nodes)))


if __name__ == "__main__":
    main()
