"""Run 55 lane A: fetch every job of a batch listed in tools/r55a/jobs.txt ("<batch> <seed> <job id>" lines; single-image jobs) into
proofs/r55/a/batches/<batch>/cand_<seed>.png and lay them on ONE grid at 1x (+ 4x) beside the kind's kept drawing.
python tools/r55a/fetch_jobs.py <batch> <kept art png>      (a job not done yet is skipped and named)"""
import sys
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import fetch_batch  # noqa: E402

ROOT = HERE.parents[1]


def main():
    batch, kept = sys.argv[1], Path(sys.argv[2])
    folder = ROOT / "proofs/r55/a/batches" / batch
    folder.mkdir(parents=True, exist_ok=True)
    cands = []
    for ln in (HERE / "jobs.txt").read_text(encoding="utf-8").splitlines():
        b, seed, job = ln.split()
        if b != batch:
            continue
        p = folder / f"cand_{int(seed):02d}.png"
        if not p.exists():
            try:
                with urllib.request.urlopen(f"https://api.pixellab.ai/mcp/images/{job}/download", timeout=60) as r:
                    p.write_bytes(r.read())
            except Exception as e:  # noqa: BLE001
                print("not ready:", seed, job, e)
                continue
        cands.append(p)
    fetch_batch.grid(cands, [kept], ROOT / "proofs/r55/a/batches" / f"{batch}_1x.png", ROOT / "proofs/r55/a/batches" / f"{batch}_4x.png", cols=4)
    print(batch, len(cands), "fetched")


if __name__ == "__main__":
    main()
