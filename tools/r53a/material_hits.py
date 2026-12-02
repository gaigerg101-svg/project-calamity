#!/usr/bin/env python3
"""Run 53 lane A (the lead 01:22, after the pixelfx cut): the EYE PICK for a material hit spark, 3 pixelfx candidates per material (ice, stone,
wood), each at the contact point of the Snow enemy made of it (Frozen Pilgrim, Cairn Warden, Rime Stump) on the real Snow background, 3x and 1x,
recoloured to our ramps. NOTHING ships until GG picks one into data/fx_picks.json (r53a_mat_<material>). From tools/r38/e_hits.py.

  python tools/r53a/material_hits.py render     # node game-export for every candidate -> proofs/r53/a/mat_hits/<material>/<cell>/
  python tools/r53a/material_hits.py page       # proofs/fx_pick/r53_a_material_hits.html (self-contained)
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
OUT = os.path.join(ROOT, "proofs", "r53", "a", "mat_hits")
PAGE = os.path.join(ROOT, "proofs", "fx_pick", "r53_a_material_hits.html")
BG = "C:/Users/gaige/calamity-demo-3/docs/goal38/shots/game/snow_s5_60.png"

# the ramps (palette.json master colours only; the brightest stays under white for every material but ice's tip)
ICE = ["#1a1526", "#2e2742", "#4666e0", "#766c98", "#b5b4d0", "#f8f2e0"]
STONE = ["#0b0912", "#1a1526", "#2e2742", "#4a4166", "#766c98", "#b5b4d0"]
WOOD = ["#0b0912", "#3b221f", "#6b4230", "#9c6a42", "#b8a58a"]
SNAP = {"ice": "night,dusk,ink_blue,lavender,steel,white", "stone": "ink,night,dusk,cloth_mid,lavender,steel", "wood": "ink,leather_dark,leather_mid,leather_tan,bone_tan"}

# material -> (what it is, the enemy sheet, {cell: (pixelfx id, opts)})
KINDS: dict[str, tuple[str, str, dict[str, tuple[str, dict]]]] = {
    "ice": ("A blow on an ice body (Frozen Pilgrim, Rime Wisp): chips of ice", "pilgrim", {
        "A": ("impacts/bullet-impact", {"palette": ICE}),
        "B": ("impacts/ricochet", {"palette": ICE}),
        "C": ("calamity/hit-impact", {"palette": ICE}),
    }),
    "stone": ("A blow on stone (Cairn Warden, Glacier Tortoise's shell): grit and a chip", "warden", {
        "A": ("impacts/bullet-impact", {"palette": STONE}),
        "B": ("impacts/blunt-hit", {"palette": STONE}),
        "C": ("impacts/ricochet", {"palette": STONE}),
    }),
    "wood": ("A blow on wood (Rime Stump, Votive Ram): splinters", "stump", {
        "A": ("impacts/bullet-impact", {"palette": WOOD}),
        "B": ("impacts/blunt-hit", {"palette": WOOD}),
        "C": ("calamity/hit-spark", {"palette": WOOD}),
    }),
}


def render() -> None:
    for kind, (_t, _en, cands) in KINDS.items():
        for cell, (fx, opts) in cands.items():
            out = os.path.join(OUT, kind, cell)
            os.makedirs(out, exist_ok=True)
            cmd = ["node", "tools/game-export.mjs", fx, "--name", cell, "--out", out, "--opts", json.dumps(opts), "--snap", SNAP[kind], "--pad", "1", "--angles", "0"]
            r = subprocess.run(cmd, cwd=PIXELFX, capture_output=True, text=True)
            print(kind, cell, fx, (r.stdout.strip() or r.stderr.strip())[:160])


def b64(path: str) -> str:
    return "data:image/png;base64," + base64.b64encode(open(path, "rb").read()).decode()


def page() -> None:
    bg = Image.open(BG).convert("RGBA").crop((330, 232, 330 + 192, 232 + 112))
    tmp = os.path.join(OUT, "_bg.png")
    os.makedirs(OUT, exist_ok=True)
    bg.save(tmp)
    data = []
    for kind, (title, enemy, cands) in KINDS.items():
        sheet = Image.open(os.path.join(ROOT, "assets", "enemies", "snow", enemy, enemy + ".png")).convert("RGBA")
        meta = json.load(open(os.path.join(ROOT, "assets", "enemies", "snow", enemy, enemy + ".json")))
        cw = int((meta.get("cell") or meta.get("frame_size") or [64, 64])[0]) if isinstance(meta, dict) else 64
        ch = int((meta.get("cell") or meta.get("frame_size") or [64, 64])[1]) if isinstance(meta, dict) else 64
        en = sheet.crop((0, 0, cw, ch))
        box = en.getbbox() or (0, 0, cw, ch)
        en = en.crop(box)
        enp = os.path.join(OUT, f"_enemy_{kind}.png")
        en.save(enp)
        row = []
        for cell, (fx, opts) in cands.items():
            d = os.path.join(OUT, kind, cell)
            jp = os.path.join(d, cell + ".json")
            if not os.path.exists(jp):
                continue
            px = json.load(open(jp))["meta"]["pixelfx"]
            row.append({"id": cell, "fx": fx, "img": b64(os.path.join(d, cell + ".png")), "fw": px["frameSize"][0], "fh": px["frameSize"][1], "n": px["frames"], "fps": px["fps"], "pivot": px["pivot"]})
        data.append({"kind": kind, "title": title, "cands": row, "en": b64(enp), "ew": en.width, "eh": en.height})
    html = """<!doctype html><meta charset=utf-8><title>r53 A pick: material hit sparks</title>
<style>body{background:#10142a;color:#cfe;font:14px monospace;margin:16px}canvas{image-rendering:pixelated;border:1px solid #345;background:#000;margin:4px}
.k{margin:18px 0 6px;color:#ffd06a;font-size:16px}.c{display:inline-block;margin-right:14px;vertical-align:top}.pick{color:#7f7}</style>
<h2>Run 53 lane A: a material hit spark, 3 candidates per material (each at the contact point of the Snow enemy made of it, on the real Snow background; 3x and 1x). Nothing ships until GG picks: the pick goes to data/fx_picks.json r53a_mat_&lt;material&gt;. None = keep the hits as they are.</h2>
<div id=out></div>
<script>
const D=%(data)s, BG="%(bg)s";
const out=document.getElementById('out');
function img(src){return new Promise(r=>{const i=new Image();i.onload=()=>r(i);i.src=src;});}
(async()=>{
 const bg=await img(BG);
 for(const k of D){
  const h=document.createElement('div');h.className='k';h.textContent=k.kind+': '+k.title;out.appendChild(h);
  const en=await img(k.en);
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
    g.drawImage(en,0,0,k.ew,k.eh,(EX-Math.floor(k.ew/2))*S,(EY-k.eh)*S,k.ew*S,k.eh*S);
    if(f>=0&&f<c.n){g.drawImage(sp,f*c.fw,0,c.fw,c.fh,(CX-c.pivot[0])*S,(CY-c.pivot[1])*S,c.fw*S,c.fh*S);}
   }
   let t=0;
   setInterval(()=>{t++;const total=c.n+Math.round(c.fps*0.5);const f=(t%%total);const fr=Math.floor(f*c.fps/ (c.fps));draw(c3,3,f<c.n?f:-1);draw(c1,1,f<c.n?f:-1);},Math.round(1000/c.fps));
   out.appendChild(w);
  }
 }
})();
</script>
""" % {"data": json.dumps(data), "bg": b64(tmp)}
    open(PAGE, "w", encoding="utf8").write(html)
    print("wrote", PAGE, os.path.getsize(PAGE))


if __name__ == "__main__":
    {"render": render, "page": page}[sys.argv[1]]()
