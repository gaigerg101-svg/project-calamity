"""Run 55 lane A: fetch a multi-candidate job of jobs.txt (seed column 0) into proofs/r55/a/batches/<batch>/cand_NN.png + grid (16 / 25 / 64 candidates).
python tools/r55a/fetch_multi.py <batch> <n> <kept art png>"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import fetch_batch  # noqa: E402

ROOT = HERE.parents[1]
batch, n, kept = sys.argv[1], int(sys.argv[2]), sys.argv[3]
job = [ln.split()[2] for ln in (HERE / "jobs.txt").read_text(encoding="utf-8").splitlines() if ln.split()[0] == batch][0]
c = fetch_batch.fetch(job, n, ROOT / "proofs/r55/a/batches" / batch)
fetch_batch.grid(c, [Path(kept)], ROOT / "proofs/r55/a/batches" / f"{batch}_1x.png", ROOT / "proofs/r55/a/batches" / f"{batch}_4x.png")
