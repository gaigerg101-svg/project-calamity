# Run 28 O: Seren's ponytail cut to MAXLEN px from its tie on every drawing (orphan bits cleared). Usage: python tools/r28/o_seren_fix.py 10 <out.png>
from PIL import Image
import json, math, sys
W='C:/Users/gaige/calamity-demo-3-r28o'
m=json.load(open(W+'/assets/npc/seren/seren.json'))
im=Image.open(W+'/assets/npc/seren/seren.png').convert('RGBA')
cw,ch=m['cell']
SKIN={(239,184,147),(192,122,98)}
HAIR={(35,32,43),(11,9,18),(26,21,38)}
MAXLEN=float(sys.argv[1]) if len(sys.argv)>1 else 10.0
out=im.copy()
report=[]
for name,c in m['clips'].items():
  for i in range(c['frames']):
    x0,y0=i*cw,c['row']*ch
    fr=im.crop((x0,y0,x0+cw,y0+ch)); px=fr.load()
    skin=[(x,y) for y in range(ch) for x in range(cw) if px[x,y][3] and px[x,y][:3] in SKIN]
    if not skin: report.append((name,i,'noskin')); continue
    # the face = the skin cluster that touches the most hair (a raised hand touches none or little)
    sk=set(skin); best=None; bestn=-1; done=set()
    for s0 in skin:
      if s0 in done: continue
      st=[s0]; done.add(s0); comp=[]
      while st:
        a,b=st.pop(); comp.append((a,b))
        for da in (-1,0,1):
          for db in (-1,0,1):
            q=(a+da,b+db)
            if q in sk and q not in done: done.add(q); st.append(q)
      n=0
      for a,b in comp:
        for da in (-2,-1,0,1,2):
          for db in (-2,-1,0,1,2):
            q=(a+da,b+db)
            if 0<=q[0]<cw and 0<=q[1]<ch and px[q[0],q[1]][3] and px[q[0],q[1]][:3] in HAIR: n+=1
      if n>bestn: bestn=n; best=comp
    face=best
    ytop=min(y for x,y in face)
    fl=min(x for x,y in face); fr_=max(x for x,y in face); fb=max(y for x,y in face)
    # facing: tail on the side away from the face's far edge; Seren drawn facing right -> back = left
    hair=[(x,y) for y in range(ch) for x in range(cw) if px[x,y][3] and px[x,y][:3] in HAIR and y<fb+3]
    head_top=min(y for x,y in hair) if hair else ytop-6
    back_x=fl-6
    root=(back_x, head_top+2)
    removed=0
    op=out.load()
    for (x,y) in hair:
      if x < back_x and math.hypot(x-root[0], y-root[1])>MAXLEN:
        op[x0+x,y0+y]=(0,0,0,0); removed+=1
    # orphans: opaque bits no longer joined to the body (the tail's cut end) go too
    seen=set(); comps=[]
    for yy in range(ch):
      for xx in range(cw):
        if (xx,yy) in seen or op[x0+xx,y0+yy][3]==0: continue
        st=[(xx,yy)]; seen.add((xx,yy)); comp=[]
        while st:
          a,b=st.pop(); comp.append((a,b))
          for da in (-1,0,1):
            for db in (-1,0,1):
              q=(a+da,b+db)
              if 0<=q[0]<cw and 0<=q[1]<ch and q not in seen and op[x0+q[0],y0+q[1]][3]:
                seen.add(q); st.append(q)
        comps.append(comp)
    comps.sort(key=len, reverse=True)
    for comp in comps[1:]:
      if len(comp)<40 and all(px[a,b][:3] in HAIR for a,b in comp):
        for a,b in comp: op[x0+a,y0+b]=(0,0,0,0); removed+=1
    report.append((name,i,removed))
out.save(sys.argv[2] if len(sys.argv)>2 else W+'/proofs/r28/o/seren_tail_try.png')
print(report)
