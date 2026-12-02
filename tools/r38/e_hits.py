#!/usr/bin/env python3
"""Run 41 lane E (reserve 1, GG A11/F5: "hit effects need more polish and variety"): 3 pixelfx candidates per hit kind, played at the contact point of an enemy on the real Snow background, 3x and 1x,
in ONE page the lead picks from by eye: proofs/fx_pick/r41_hits.html. Never picked by name.

  python tools/r38/e_hits.py render     # node game-export for every candidate -> proofs/r41/e/hits/<kind>/<cell>/
  python tools/r38/e_hits.py page       # proofs/fx_pick/r41_hits.html (self-contained)
"""
from __future__ import annotations

import base64
import json
import os
import subprocess
import sys

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PIXELFX = os.path.join(ROOT, "tools", "pixelfx")
PAL = os.path.join(ROOT, "tools", "r38", "e_shot_palette.json")
OUT = os.path.join(ROOT, "proofs", "r41", "e", "hits")
PAGE = os.path.join(ROOT, "proofs", "fx_pick", "r41_hits.html")
BG = "C:/Users/gaige/calamity-demo-3/docs/goal38/shots/game/snow_s5_60.png"
ENEMY = os.path.join(ROOT, "assets", "enemies", "snow", "pilgrim", "pilgrim.png")

CRIMSON = ["#12081a", "#5a1e2e", "#8a2236", "#e0314a", "#ff5a5a", "#ff9a90", "#ffd8c0", "#fff4ea"]
STEEL = ["#12081a", "#1e2844", "#3a5a88", "#7aa0c8", "#b8d8ee", "#d8ecf8", "#eef8fc", "#ffffff"]
AMBER = ["#12081a", "#3b221f", "#6b4230", "#8a4410", "#bf5700", "#ff9a40", "#ffd8a0", "#fff4ea"]

# kind -> (what it is, {cell: (pixelfx id, opts, snap)})
KINDS: dict[str, tuple[str, dict[str, tuple[str, dict, str]]]] = {
    "light": ("The everyday sword blow on a body (every hit a player lands)", {
        "A": ("calamity/hit-spark", {"palette": CRIMSON}, "crimson"),
        "B": ("calamity/hit-impact", {"palette": CRIMSON}, "crimson"),
        "C": ("impacts/blunt-hit", {"palette": AMBER}, "bomb_hot"),
    }),
    "finisher": ("The heavy blow: the combo's last hit, a charged strike, a x2 weak spot", {
        "A": ("calamity/big-hit", {"palette": CRIMSON}, "crimson"),
        "B": ("impacts/crit-hit", {"palette": CRIMSON}, "crimson"),
        "C": ("impacts/impact-frame", {"palette": CRIMSON}, "crimson"),
    }),
    "tink": ("A blow that lands on armour or stone (the Pilgrim's slab, the Mule's front, a frozen member): no damage", {
        "A": ("impacts/bullet-impact", {"palette": STEEL}, "ice_pure"),
        "B": ("impacts/ricochet", {"palette": STEEL}, "ice_pure"),
        "C": ("calamity/hit-impact", {"palette": STEEL}, "ice_pure"),
    }),
    "arrow": ("A projectile lands (the bow's arrow, a bolt)", {
        "A": ("impacts/bullet-impact", {"palette": CRIMSON}, "crimson"),
        "B": ("calamity/pierce-through", {"palette": CRIMSON}, "crimson"),
        "C": ("calamity/hit-spark", {"palette": AMBER}, "bomb_hot"),
    }),
}


def render() -> None:
    for kind, (_t, cands) in KINDS.items():
        for cell, (fx, opts, snap) in cands.items():
            out = os.path.join(OUT, kind, cell)
            os.makedirs(out, exist_ok=True)
            cmd = ["node", "tools/game-export.mjs", fx, "--name", cell, "--out", out, "--opts", json.dumps(opts), "--snap", snap, "--palette", PAL, "--pad", "1", "--angles", "0"]
            r = subprocess.run(cmd, cwd=PIXELFX, capture_output=True, text=True)
            print(kind, cell, fx, (r.stdout.strip() or r.stderr.strip())[:160])


def b64(path: str) -> str:
    return "data:image/png;base64," + base64.b64encode(open(path, "rb").read()).decode()


def page() -> None:
    bg = Image.open(BG).convert("RGBA").crop((330, 232, 330 + 192, 232 + 112))
    tmp = os.path.join(OUT, "_bg.png")
    os.makedirs(OUT, exist_ok=True)
    bg.save(tmp)
    en = Image.open(ENEMY).convert("RGBA").crop((0, 0, 64, 64))
    enp = os.path.join(OUT, "_enemy.png")
    en.save(enp)
    data = []
    for kind, (title, cands) in KINDS.items():
        row = []
        for cell, (fx, opts, _snap) in cands.items():
            d = os.path.join(OUT, kind, cell)
            jp = os.path.join(d, cell + ".json")
            if not os.path.exists(jp):
                continue
            px = json.load(open(jp))["meta"]["pixelfx"]
            row.append({"id": cell, "fx": fx, "img": b64(os.path.join(d, cell + ".png")), "fw": px["frameSize"][0], "fh": px["frameSize"][1], "n": px["frames"], "fps": px["fps"], "pivot": px["pivot"]})
        data.append({"kind": kind, "title": title, "cands": row})
    html = """<!doctype html><meta charset=utf-8><title>r41 E pick: hit effects</title>
<style>body{background:#10142a;color:#cfe;font:14px monospace;margin:16px}canvas{image-rendering:pixelated;border:1px solid #345;background:#000;margin:4px}
.k{margin:18px 0 6px;color:#ffd06a;font-size:16px}.c{display:inline-block;margin-right:14px;vertical-align:top}.pick{color:#7f7}</style>
<h2>Run 41 lane E: the hit effects, 3 candidates per hit kind (each at the contact point of a Pilgrim on the real Snow background; 3x and 1x; the pick goes to data/fx_picks.json r41e_hit_&lt;kind&gt;)</h2>
<div id=out></div>
<script>
const D=%(data)s, BG="%(bg)s", EN="%(en)s";
const out=document.getElementById('out');
function img(src){return new Promise(r=>{const i=new Image();i.onload=()=>r(i);i.src=src;});}
(async()=>{
 const bg=await img(BG), en=await img(EN);
 for(const k of D){
  const h=document.createElement('div');h.className='k';h.textContent=k.kind+': '+k.title;out.appendChild(h);
  for(const c of k.cands){
   const sp=await img(c.img);
   const w=document.createElement('div');w.className='c';
   const lab=document.createElement('div');lab.innerHTML='<b>'+c.id+'</b> '+c.fx+' ('+c.n+' frames, '+c.fps+' fps)';w.appendChild(lab);
   const mk=(S)=>{const cv=document.createElement('canvas');cv.width=192*S;cv.height=112*S;w.appendChild(cv);return cv;};
   const c3=mk(3), c1=mk(1);
   // the enemy stands right of centre facing left; the contact point is its left flank, chest height
   const EX=112, EY=100, CX=EX-14, CY=EY-32;
   function draw(cv,S,f){
    const g=cv.getContext('2d');g.imageSmoothingEnabled=false;
    g.drawImage(bg,0,0,192,112,0,0,192*S,112*S);
    g.drawImage(en,0,0,64,64,(EX-32)*S,(EY-62)*S,64*S,64*S);
    if(f>=0&&f<c.n){g.drawImage(sp,f*c.fw,0,c.fw,c.fh,(CX-c.pivot[0])*S,(CY-c.pivot[1])*S,c.fw*S,c.fh*S);}
   }
   let t=0;
   setInterval(()=>{t++;const total=c.n+Math.round(c.fps*0.5);const f=(t%%total);const fr=Math.floor(f*c.fps/ (c.fps));draw(c3,3,f<c.n?f:-1);draw(c1,1,f<c.n?f:-1);},Math.round(1000/c.fps));
   out.appendChild(w);
  }
 }
})();
</script>
""" % {"data": json.dumps(data), "bg": b64(tmp), "en": b64(enp)}
    open(PAGE, "w", encoding="utf8").write(html)
    print("wrote", PAGE, os.path.getsize(PAGE))


if __name__ == "__main__":
    {"render": render, "page": page}[sys.argv[1]]()
