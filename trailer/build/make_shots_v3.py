"""Run 64 TR: writes the v3.1 shot table (trailer/build/shots_v3.json) from one compact list: (id, from, to, kind, take, in, note).
python trailer/build/make_shots_v3.py [safety|final]   (safety: Run 62 takes where no new take exists yet; final: the no-HUD takes)"""
import json
import sys
from pathlib import Path

MODE = sys.argv[1] if len(sys.argv) > 1 else "final"
R62 = {"home": "home_20261201_195120.mkv", "town": "town_20261201_195208.mkv", "spar": "t59_10_20261201_190943.mkv",
       "forest": "forest_wake_20261201_200607.mkv", "deep": "deep_start_magic_20261201_195017.mkv", "snow": "snow_s1_bow_20261201_193324.mkv",
       "waste": "wasteland_w1_20261201_194913.mkv", "card": "cairnspire_card_r62_20261201_195900.mkv",
       "parry": "cairnspire_r59_hall_magic_20261201_205530.mkv"}
NEW = json.loads((Path(__file__).with_name("takes_v3.json")).read_text(encoding="utf-8-sig"))  # name -> take file (today's no-HUD takes)
_DONE = {}
_dp = Path(__file__).resolve().parents[2] / "captures" / "r64" / "done.txt"
if _dp.exists():
    for _l in _dp.read_text(encoding="utf-8-sig", errors="replace").splitlines():
        _p = _l.split("|")
        if len(_p) > 1 and _p[1].lower().endswith(".mkv"):
            _DONE[_p[0]] = _p[1].replace("\\", "/").split("/")[-1].split("\\")[-1]
for _k, _v in list(NEW.items()):
    if isinstance(_v, list):
        NEW[_k] = _DONE.get(_v[0], _v[1])
        print("take %-8s <- %s%s" % (_k, NEW[_k], "" if _v[0] in _DONE else "  (fallback: %s not done)" % _v[0]))
NEW.pop("_about", None)


def tk(name: str) -> str:
    return NEW[name]


CARD_BIG = 48
S = [
    # act 1: two credit cards, the fall flash, then beat-length straight cuts
    ("card_studio", "open", "c2", "card", [{"text": "A GAME BY STUDIO HAVOC", "size": 32, "y": 162}], None, "black card"),
    ("card_names", "c2", "f1", "card", [{"text": "GAIGE & ALEX", "size": 32, "y": 162}], None, "black card"),
    ("fall_a", "f1", "f2", "clip", "fall", "fall_a", "THE FINAL FALL, flash-forward (Desire < 1 s, unnamed: its bar hidden)"),
    ("home_a", "f2", "home", "clip", "home", 30, "home"),
    ("home_b", "home", "t1", "clip", "home", 200, "home"),
    ("town_a", "t1", "t2", "clip", "town", 120, "town"),
    ("town_b", "t2", "y1", "clip", "town", 300, "town"),
    ("yard_a", "y1", "y2", "clip", "spar", "yard_a", "the yard"),
    ("spar_a", "y2", "y3", "clip", "spar", "spar_a", "the spar"),
    ("spar_b", "y3", "y4", "clip", "spar", "spar_b", "the spar"),
    ("spar_c", "y4", "y5", "clip", "spar", "spar_c", "the spar"),
    ("spar_d", "y5", "w1", "clip", "spar", "spar_d", "the spar's end"),
    ("wake_a", "w1", "w2", "clip", "spar", "wake_a", "the waking: violet light"),
    ("wake_b", "w2", "p1", "clip", "spar", "wake_b", "the three selves"),
    ("pick", "p1", "p2", "clip", "spar", "pick", "TAKE ALL 3"),
    ("sword", "p2", "p3", "clip", "forest", "sword", "the sword lands a hit"),
    ("staff", "p3", "p4", "clip", "staffc", "staff", "the staff lands a hit"),
    ("bow", "p4", "p5", "clip", "snow", "bow", "the bow lands a hit"),
    ("road_a", "p5", "p6", "clip", "forest", "road_a", "the forest"),
    ("road_b", "p6", "drums", "clip", "forest", "road_b", "the forest"),
    # act 2: the map spine
    ("mapF", "drums", "fo1", "clip", "mapF", 64, "THE MAP opens: the Forest"),
    ("forest_title", "fo1", "fo2", "clip", "forest", "forest_title", "THE ICHOR FOREST (the game's title)"),
    ("forest_fight", "fo2", "fo3", "clip", "forest", "forest_fight", "sword"),
    ("dj_unlock", "fo3", "fo4", "clip", "climb", "dj_unlock", "DOUBLE JUMP unlock"),
    ("grapple", "fo4", "mapS", "clip", "grapple", "grapple", "GRAPPLE given at the Rot Serpent's death"),
    ("mapS", "mapS", "sn1", "clip", "mapS", 64, "MAP: the Snow"),
    ("snow_title", "sn1", "sn2", "clip", "snow", "snow_title", "THE SNOW"),
    ("aurora", "sn2", "sn3", "clip", "aurora", "aurora", "the aurora ridge, wide"),
    ("snow_f1", "sn3", "sn4", "clip", "snow", "snow_f1", "bow"),
    ("snow_f2", "sn4", "mapW", "clip", "snow", "snow_f2", "bow"),
    ("mapW", "mapW", "wa1", "clip", "mapW", 64, "MAP: the Wasteland"),
    ("waste_title", "wa1", "wa2", "clip", "waste", "waste_title", "THE WASTELAND"),
    ("waste_f1", "wa2", "wa3", "clip", "waste", "waste_f1", "staff"),
    ("waste_f2", "wa3", "wa4", "clip", "waste", "waste_f2", "staff"),
    ("waste_f3", "wa4", "wa5", "clip", "waste", "waste_f3", "staff"),
    ("waste_f4", "wa5", "mapC", "clip", "waste", "waste_f4", "staff"),
    ("mapC", "mapC", "ca1", "clip", "mapC", 64, "MAP: Cairnspire"),
    ("cairn_card", "ca1", "ca2", "clip", "card", 23, "the CAIRNSPIRE card (the game's own)"),
    ("cairn_open", "ca2", "b1", "clip", "card", 355, "the hall opens"),
    # act 3: one boss a bar
    ("serpent", "b1", "b2", "clip", "serpent", "serpent", "the Rot Serpent"),
    ("rimefang", "b2", "b3", "clip", "rime", "rimefang", "Rimefang"),
    ("iron", "b3", "b4", "clip", "iron", "iron", "the Iron Procession"),
    ("hm_a", "b4", "b5", "clip", "hm", "hm_a", "the Headmaster"),
    ("hm_b", "b5", "b6", "clip", "hm", "hm_b", "the Headmaster"),
    ("parry", "b6", "b7", "clip", "parry", "parry", "a perfect parry of the gold question"),
    ("desire", "b7", "b8", "clip", "fall", "desire", "Desire's last form, < 1 s, unnamed"),
    ("kneel", "b8", "b9", "clip", "kneel", "kneel", "his kneel"),
    ("fall_b", "b9", "b10", "clip", "fall", "fall_b", "THE FINAL FALL"),
    ("fall_c", "b10", "breath", "clip", "fallc", "fall_c", "the fall"),
    ("breath", "breath", "hit", "black", None, None, "the breath"),
    ("title", "hit", "e2", "card", [{"text": "PROJECT CALAMITY", "size": CARD_BIG, "y": 146}], None, "on THE HIT"),
    ("title_ch", "e2", "e3", "card", [{"text": "PROJECT CALAMITY", "size": CARD_BIG, "y": 146},
                                       {"text": "CHAPTER ONE", "size": 16, "y": 206}], None, ""),
    ("title_play", "e3", "end", "card", [{"text": "PROJECT CALAMITY", "size": CARD_BIG, "y": 146},
                                         {"text": "CHAPTER ONE", "size": 16, "y": 206},
                                         {"text": "PLAY FREE ON ITCH.IO", "size": 16, "y": 300}], None, ""),
]
PICK = json.loads((Path(__file__).with_name("picks_v3.json")).read_text(encoding="utf-8-sig"))[MODE]  # in-frames per mode: id -> [take key, in]

shots = []
for sid, a, b, kind, take, inn, note in S:
    row = {"id": sid, "from": a, "to": b, "kind": kind, "note": note}
    if kind == "card":
        row["lines"] = take
    elif kind in ("clip", "freeze"):
        if sid in PICK:
            key, frame = PICK[sid]
        else:
            key, frame = take, inn
        row["take"] = NEW[key] if key in NEW else R62[key]
        row["in"] = int(frame)
    shots.append(row)

SND = "audio/sfx/"
sounds = [
    # the map moves: the map's own open sound + a whoosh
    *[{"at": k, "off": 0.0, "file": SND + "el63/map_open_1.wav", "db": -10} for k in ("drums", "mapS", "mapW", "mapC")],
    *[{"at": k, "off": 0.0, "file": SND + "dagger/fx_whoosh_dagger_heavy_01.wav", "db": -12} for k in ("drums", "mapS", "mapW", "mapC")],
    # the area titles
    *[{"at": k, "off": 0.05, "file": SND + "el63/area_title_sting_1.wav", "db": -14} for k in ("fo1", "sn1", "wa1")],
    # the unlocks
    {"at": "fo3", "off": 0.15, "file": SND + "el63/power_unlock_1.wav", "db": -10},
    {"at": "fo4", "off": 0.1, "file": SND + "el63/power_unlock_2.wav", "db": -10},
    # each boss: the name-card sting + its own voice, then an impact
    {"at": "b1", "off": 0.0, "file": SND + "el61/boss_name_card_1.wav", "db": -12},
    {"at": "b1", "off": 0.05, "file": SND + "el61/boss_serpent_intro_1.wav", "db": -10},
    {"at": "b1", "off": 0.9, "file": SND + "el63/serpent_erupt_1.wav", "db": -10},
    {"at": "b2", "off": 0.0, "file": SND + "el61/boss_name_card_2.wav", "db": -12},
    {"at": "b2", "off": 0.05, "file": SND + "el61/boss_rimefang_roar_1.wav", "db": -10},
    {"at": "b2", "off": 0.9, "file": SND + "el63/rimefang_ice_lances_1.wav", "db": -11},
    {"at": "b3", "off": 0.0, "file": SND + "el61/boss_name_card_1.wav", "db": -12},
    {"at": "b3", "off": 0.05, "file": SND + "el61/boss_iron_intro_1.wav", "db": -10},
    {"at": "b3", "off": 0.9, "file": SND + "el63/iron_ram_1.wav", "db": -10},
    {"at": "b4", "off": 0.0, "file": SND + "el61/boss_name_card_2.wav", "db": -12},
    {"at": "b4", "off": 0.05, "file": SND + "el61/boss_headmaster_intro_1.wav", "db": -10},
    {"at": "b5", "off": 0.4, "file": SND + "el63/headmaster_hit_1.wav", "db": -11},
    {"at": "b6", "off": 0.0, "file": SND + "r9/r9_parry_01.wav", "db": -8},
    {"at": "b8", "off": 0.0, "file": SND + "el63/headmaster_stagger_1.wav", "db": -10},
    {"at": "hit", "off": 0.0, "file": SND + "el61/boss_defeat_boom_1.wav", "db": -6},
]
out = Path(__file__).with_name("shots_v3.json" if MODE == "final" else "shots_v3_safety.json")
out.write_text(json.dumps({"_about": "Run 64 TR: the v3.1 shot table (%s), made by make_shots_v3.py; cut_v3.py reads it" % MODE,
                           "shots": shots, "sounds": sounds}, indent=1), encoding="utf-8")
print("wrote %s: %d shots, %d sounds" % (out, len(shots), len(sounds)))
