"""python tools/r47m/pairs.py <phase> <clip>  -> per-pair neighbour diff (the meter's _diff) of the assembled clip, spikes marked."""
import sys
sys.path.insert(0, 'tools/r46'); sys.path.insert(0, 'tools/r47m')
phase, clip = sys.argv[1], sys.argv[2]
sys.argv = ['x', '--phase=' + phase]
import fluid_meter as fm
import clipcheck as cc
cells, holds, keys, inh = cc.assemble(clip)
ds = [fm._diff(cells[i], cells[i + 1]) for i in range(len(cells) - 1)]
import statistics
med = statistics.median(ds)
print(clip, 'median', round(med, 1))
for i, d in enumerate(ds):
    k = keys[i]
    nm = f"ref{k[1]}" if k[0] == 'ref' else f"{k[1]}:{k[2]}"
    print(f"  {i:2d}->{i+1:2d} {nm:18s} hold {holds[i]} diff {d:5.1f}{'  <-- SPIKE' if d > 40 and d > 2 * med else ''}{'  <-- LOW' if d < 4 else ''}")
