# Run 31 lane A: the town and the evening, rebuilt from Run 30's pictures in one order (each step reads the file the last one wrote):
# restore Run 30's play/emit/mid/sky from git (2f8615d10~1) -> a_town_copies (the copied house, the skies) -> a_evening_door (the open
# door) -> a_street_ends (the lamp, the far windows). Usage: python tools/r31/a_town_all.py
import os
import subprocess

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FILES = ['play.png', 'play_emit.png', 'mid.png', 'mid_emit.png', 'sky.png']
for sp in ('town', 'evening'):
    for f in FILES:
        rel = 'art/arenas/%s/%s' % (sp, f)
        b = subprocess.run(['git', '-C', W, 'show', '2f8615d10~1:' + rel], capture_output=True, check=True).stdout
        open(os.path.join(W, rel), 'wb').write(b)
for step in ('a_town_copies.py', 'a_evening_door.py', 'a_street_ends.py'):
    r = subprocess.run(['python', os.path.join(W, 'tools', 'r31', step)], capture_output=True, text=True)
    print(step, r.stdout.strip(), r.stderr.strip()[-300:])
