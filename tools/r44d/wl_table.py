# Run 44 D: the per-room difficulty table (docs/goal44/WL_TABLE.md). Runs tools/r41b/wl_probe.tscn headless (real damage, human style, --noise=<seed>, --secs=600) once per seed
# and writes the raw output to <out>/seed_<n>.txt; `table` reads every seed file in <out> and prints the per-room medians (failed attempts, walk-back, time) as markdown.
#   python tools/r44d/wl_table.py run --scene=res://rooms/wasteland/place41.tscn --seeds=1,2,3 --out=proofs/r44/d/base41 [--f2.<row>=on|off ...] [--rooms=res://...]
#   python tools/r44d/wl_table.py table --out=proofs/r44/d/base41 [--md=docs/goal44/WL_TABLE.md --title=...]
# Every Godot run goes through tools/godot_slot.py (env CALAMITY_RUN_DIR / CALAMITY_GODOT_SLOT set by the caller).
import os, re, sys, subprocess, statistics, time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
ROW = re.compile(r'WL ROOM (\S+) x=(\d+)-(\d+)(?: beat=(\S*))? attempts=(\d+) fails=(\d+) deaths=(\d+) falls=(\d+) steps=(\d+) assists=(\d+) walkback=([\d.]+)s time=([\d.]+)s')
NOT = re.compile(r'WL ROOM (\S+) x=(\d+)-(\d+) not entered')


def arg(name, default=''):
    for a in sys.argv:
        if a.startswith('--' + name + '='):
            return a.split('=', 1)[1]
    return default


def run():
    out = os.path.join(ROOT, arg('out'))
    os.makedirs(out, exist_ok=True)
    scene = arg('scene', 'res://rooms/wasteland/place41.tscn')
    extra = [a for a in sys.argv if a.startswith('--f2.') or a.startswith('--rooms=') or a.startswith('--x=') or a.startswith('--y=') or a == '--noenemies' or a.startswith('--route=')]
    for s in arg('seeds', '1').split(','):
        t0 = time.time()
        cmd = [sys.executable, os.path.join(ROOT, 'tools', 'godot_slot.py'), '--timeout', arg('timeout', '280'), '--', '--headless', '--fixed-fps', '60', '--path', ROOT,
               '--audio-driver', 'Dummy', 'res://tools/r41b/wl_probe.tscn', '--', '--scene=' + scene, '--god=0', '--style=human', '--secs=600', '--noise=' + s] + extra
        if not any(a.startswith('--x=') for a in extra):
            cmd += ['--x=96', '--y=320']
        r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding='utf-8', errors='replace')
        txt = r.stdout + r.stderr
        keep = [l for l in txt.splitlines() if l.startswith('WL ') or l.startswith('  noise') or 'DEATH' in l or 'ASSIST' in l or 'SCRIPT ERROR' in l or l.startswith('  fail') or l.startswith('  pit') or l.startswith('  ride fail') or l.startswith('  watchdog')]
        with open(os.path.join(out, 'seed_%s.txt' % s), 'w', encoding='utf-8') as f:
            f.write('\n'.join(keep) + '\n')
        probe = [l for l in keep if l.startswith('WL PROBE') or l.startswith('WL BOT')]
        print('seed %s: %.0f s wall, %d SCRIPT ERROR; %s' % (s, time.time() - t0, sum('SCRIPT ERROR' in l for l in keep), ' | '.join(probe)[:400]))


def table():
    out = os.path.join(ROOT, arg('out'))
    runs = []
    for fn in sorted(os.listdir(out)):
        if fn.startswith('seed_') and fn.endswith('.txt'):
            rows = {}
            order = []
            total = None
            for l in open(os.path.join(out, fn), encoding='utf-8'):
                m = ROW.search(l)
                if m:
                    rows[m.group(1)] = m
                    order.append((m.group(1), int(m.group(2)), int(m.group(3)), m.group(4) or ''))
                    continue
                n = NOT.search(l)
                if n:
                    order.append((n.group(1), int(n.group(2)), int(n.group(3)), ''))
                if l.startswith('WL BOT'):
                    total = l
            runs.append((fn, rows, order, total))
    if not runs:
        print('no seed files in', out)
        return
    order = max((r[2] for r in runs), key=lambda o: (len(o), sum(1 for e in o if e[3])))
    beats = {}
    for r in runs:
        for e in r[2]:
            if e[3]:
                beats[e[0]] = e[3]
    order = [(e[0], e[1], e[2], beats.get(e[0], e[3])) for e in order]
    lines = ['| room | x | beat | failed attempts (median, per seed) | deaths | falls+steps | assists | walk-back s (median) | time s (median) |', '|---|---|---|---|---|---|---|---|---|']
    tot_t = []
    for (rid, x0, x1, beat) in order:
        f, d, fs, a, wb, tm = [], [], [], [], [], []
        for (_, rows, _, _) in runs:
            m = rows.get(rid)
            if m is None:
                continue
            f.append(int(m.group(6)))
            d.append(int(m.group(7)))
            fs.append(int(m.group(8)) + int(m.group(9)))
            a.append(int(m.group(10)))
            wb.append(float(m.group(11)))
            tm.append(float(m.group(12)))
        if not f:
            lines.append('| %s | %d-%d | %s | not entered | | | | | |' % (rid, x0, x1, beat))
            continue
        lines.append('| %s | %d-%d | %s | %g (%s) | %s | %s | %s | %.1f | %.1f |' % (rid, x0, x1, beat, statistics.median(f), ','.join(map(str, f)), ','.join(map(str, d)), ','.join(map(str, fs)),
                                                                          ','.join(map(str, a)), statistics.median(wb), statistics.median(tm)))
    for (fn, rows, _, total) in runs:
        tm = sum(float(m.group(12)) for m in rows.values())
        tot_t.append(tm)
        lines.append('')
        lines.append('- %s: rooms total %.0f s; %s' % (fn, tm, (total or '').strip()[:300]))
    lines.append('')
    lines.append('**Median area time over %d seeds: %.0f s (%.1f min).**' % (len(runs), statistics.median(tot_t), statistics.median(tot_t) / 60.0))
    txt = '\n'.join(lines)
    print(txt)
    md = arg('md')
    if md:
        with open(os.path.join(ROOT, md), 'a', encoding='utf-8') as f:
            f.write('\n## %s\n\n%s\n' % (arg('title', out), txt))


if __name__ == '__main__':
    {'run': run, 'table': table}[sys.argv[1]]()
