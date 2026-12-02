import sys; sys.path.insert(0,'C:/Users/gaige/calamity-demo-3-r55a/tools/r55a')
import trooper55 as t, still55
import clipkit as ck
t.ensure_src(); ck.use_source_colours(t.SRC)
P=t.parts_ii()
a=t.bake_clip(t.TELL_II,P,'ii_tell'); b=t.bake_clip(t.STRIKE_II,P,'ii_strike'); c=t.bake_clip(t.RECOVER_II,P,'ii_rec')
clips={'lunge_tell_r55':a[0],'lunge_attack_r55':b[0],'lunge_recover_r55':c[0]}
ck.contact_sheet(clips, t.PROOF/'trooper_r55_ii_3x.png', None, scale=3, holds={'lunge_tell_r55':t.TELL_H,'lunge_attack_r55':t.STRIKE_H,'lunge_recover_r55':t.RECOVER_H})
print(still55.still(a[0]+b[0]+c[0], a[1]+b[1]+c[1], a[2]+b[2]+c[2], [p['name'] for p in P]))
from PIL import Image
im=Image.open(t.PROOF/'trooper_r55_ii_3x.png'); im.crop((0,0,1700,666)).save('C:/Users/gaige/calamity-demo-3-r55a/proofs/r55/a/work/tmp_view.png')
