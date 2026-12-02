"""Run 46 lane A: the pick pages proofs/fx_pick/r46_a_<kind>.html (claw, slam, roll, lance): three candidates, each played on the body at
its real ticks (60 Hz; the effect at its own fps), at 1x and 3x, the hero beside, on the dusk ground. Everything is embedded (one file).

  python tools/r46a/fx_pick_page.py [claw slam roll lance]
"""
from __future__ import annotations

import base64
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FX = ROOT / "assets/fx/r46a"
OUT = ROOT / "proofs/fx_pick"
B64 = lambda p: base64.b64encode(Path(p).read_bytes()).decode()  # noqa: E731

KINDS = {
    "claw": {"body": "rake1", "at": "strike_on", "dx": 0, "dy": 0, "title": "Claw smear on the rake1 swing (danger ramp)",
             "notes": {"a": "three solid claw streaks over the head down to the paw", "b": "one crescent with three dark claw cuts", "c": "three streaks + flung chips + a floor flash"}},
    "slam": {"body": "slam", "at": "strike_on", "dx": 80, "dy": 0, "title": "Slam shockwave, both ways along the floor from the paws",
             "notes": {"a": "a row of ice blades erupting outward", "b": "a snow crest rolling out with a crimson lip", "c": "glowing floor cracks + a heave"}},
    "roll": {"body": None, "title": "Roll trail behind the curled ball (the R46 drawn tumble)",
             "notes": {"a": "spin smear: three arc bands hugging the back of the ball", "b": "a rooster tail of snow chunks + a floor scuff", "c": "a short spin smear + a low spray"}},
    "lance": {"body": None, "title": "Ice lance in flight (baked at 11 angles; shown at 0 and -30 deg)",
              "notes": {"a": "faceted crystal spear, crimson core, solid wake", "b": "icicle with a crimson rim + frost clumps", "c": "crimson needle + two speed lines"}},
}


def page(kind: str) -> Path:
    k = KINDS[kind]
    cands = []
    for m in "abc":
        meta = json.loads((FX / f"{kind}_{m}.json").read_text())
        cands.append({"id": m, "png": B64(FX / f"{kind}_{m}.png"), "meta": meta, "note": k["notes"][m]})
    body = None
    if k.get("body"):
        cj = json.loads((ROOT / f"assets/bosses/rimefang_r46/{k['body']}.json").read_text())
        body = {"png": B64(ROOT / f"assets/bosses/rimefang_r46/{k['body']}.png"), "cell": cj["cell"], "holds": cj["holds"],
                "start": cj["events"][k["at"]], "ax": cj["anchor_x"] + k["dx"], "gy": cj["ground_y"] + k["dy"]}
    ball = B64(ROOT / "assets/bosses/rimefang_r46/roll.png") if kind == "roll" else None  # the R46 drawn tumble (hold range 8..33)
    hero = B64(ROOT / "assets/approved/hero_pl/idle.png")
    html = """<!doctype html><meta charset=utf-8><title>R46 A pick: %(kind)s</title>
<style>body{background:#161a2c;color:#dde;font:13px monospace;margin:14px}canvas{image-rendering:pixelated;background:#262e4a;margin:4px;border:1px solid #333}
.c{display:inline-block;vertical-align:top;margin:8px}h3{margin:4px 0}</style>
<h3>%(title)s</h3><div>Each candidate plays at the game's 60 Hz (the effect at its own fps), at 1x and 3x, the hero (48 px) beside it. Pick by eye; the strip is assets/fx/r46a/%(kind)s_&lt;id&gt;.png + .json (cell, pivot, fps).</div>
<div id=root></div><script>
const C=%(cands)s, BODY=%(body)s, BALL=%(ball)s, HERO='data:image/png;base64,%(hero)s', KIND='%(kind)s';
const load=s=>{const i=new Image();i.src=s;return i};
const hero=load(HERO), body=BODY?load('data:image/png;base64,'+BODY.png):null, ball=BALL?load('data:image/png;base64,'+BALL):null;
const W=KIND==='slam'?520:KIND==='lance'?420:340, H=KIND==='slam'?260:200;
const views=[];
for(const c of C){const d=document.createElement('div');d.className='c';d.innerHTML='<b>'+c.id.toUpperCase()+'</b> '+c.note+'<br>';
 const a=document.createElement('canvas');a.width=W;a.height=H;const b=document.createElement('canvas');b.width=W;b.height=H;b.style.width=(W*3)+'px';b.style.height=(H*3)+'px';
 d.appendChild(a);d.appendChild(document.createElement('br'));d.appendChild(b);document.getElementById('root').appendChild(d);
 views.push({c,img:load('data:image/png;base64,'+c.png),cv:[a,b]});}
let tick=0;
function draw(){for(const v of views)for(const cv of v.cv){const g=cv.getContext('2d');g.imageSmoothingEnabled=false;g.clearRect(0,0,W,H);
 g.fillStyle='#1c2240';g.fillRect(0,H-24,W,24);const floor=H-24;g.drawImage(hero,0,0,64,64,8,floor-62,64,64);
 const m=v.c.meta,fps=m.fps||30,cw=m.cell[0],ch=m.cell[1],pv=m.pivot;
 if(KIND==='claw'||KIND==='slam'){const seq=[];BODY.holds.forEach((h,i)=>{for(let k=0;k<h;k++)seq.push(i)});const t0=BODY.holds.slice(0,BODY.start).reduce((a,b)=>a+b,0);
  const L=seq.length+40,tt=tick%%L,fi=Math.min(seq.length-1,tt);const bx=W-BODY.cell[0]-20-(KIND==='slam'?100:0),by=floor-BODY.gy;
  if(tt<seq.length)g.drawImage(body,seq[fi]*BODY.cell[0],0,BODY.cell[0],BODY.cell[1],bx,by,BODY.cell[0],BODY.cell[1]);else g.drawImage(body,(seq[seq.length-1])*BODY.cell[0],0,BODY.cell[0],BODY.cell[1],bx,by,BODY.cell[0],BODY.cell[1]);
  const f=Math.floor((tt-t0)*fps/60);if(f>=0&&f<m.frames)g.drawImage(v.img,f*cw,0,cw,ch,bx+BODY.ax-pv[0],by+BODY.gy-pv[1],cw,ch);}
 else if(KIND==='roll'){const f=Math.floor(tick*fps/60)%%m.frames,cx=W-120,cy=floor-53;g.drawImage(v.img,f*cw,0,cw,ch,cx-pv[0],cy-pv[1],cw,ch);
  const bf=8+Math.floor(tick/2)%%26;g.drawImage(ball,bf*256,0,256,176,cx-131,cy-93,256,176);}
 else{const f=Math.floor(tick*fps/60)%%m.frames,x=W-40-((tick*4)%%(W-60));for(const [ai,yy] of [[5,60],[3,130]]){g.drawImage(v.img,ai*cw,f*ch,cw,ch,W-60-((tick*4)%%(W-80))-pv[0],yy-pv[1],cw,ch);}}
}}
let last=performance.now(),acc=0;function loop(n){acc+=n-last;last=n;while(acc>=1000/60){acc-=1000/60;tick++}draw();requestAnimationFrame(loop)}requestAnimationFrame(loop);
</script>""" % {"kind": kind, "title": k["title"], "cands": json.dumps(cands), "body": json.dumps(body), "ball": json.dumps(ball), "hero": hero}
    OUT.mkdir(parents=True, exist_ok=True)
    out = OUT / f"r46_a_{kind}.html"
    out.write_text(html, encoding="utf-8")
    return out


if __name__ == "__main__":
    for kd in sys.argv[1:] or list(KINDS):
        print(page(kd))
