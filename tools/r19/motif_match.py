#!/usr/bin/env python3
"""Run 19 lane C: where the main motif (the Lullaby's) appears in Desire's theme (GG's MUSIC_PLAN.md: "a chroma match says about 0:14,
1:05, 2:18 and 2:46-2:50; verify"). Beat-synchronous CQT chroma of both songs (each on its own beat grid, data/music/*_map.json), every
2-bar window of Desire's theme against every 2-bar window of the Lullaby (cosine of the z-scored chroma sequences, same key: no
transposition). The Lullaby window that the most Desire windows match strongly is taken as the motif; Desire's windows over a
threshold are its appearances. Writes data/music/motif.json and proofs/r19/music/motif_match.png.
"""
from __future__ import annotations

import json
import sys

import librosa
import numpy as np

W = 8  # beats per window (2 bars)


def beat_chroma(path: str, beats: list) -> np.ndarray:
    y, sr = librosa.load(path, sr=22050, mono=True)
    C = librosa.feature.chroma_cqt(y=y, sr=sr, hop_length=512)
    fr = librosa.time_to_frames(np.asarray(beats), sr=sr, hop_length=512)
    fr = np.clip(fr, 0, C.shape[1] - 1)
    S = librosa.util.sync(C, fr.tolist() + [C.shape[1] - 1], aggregate=np.median)[:, : len(beats)]
    return S


def windows(S: np.ndarray) -> np.ndarray:
    n = S.shape[1] - W + 1
    out = np.stack([S[:, i:i + W].T.ravel() for i in range(n)])
    out = out - out.mean(axis=1, keepdims=True)
    out /= np.linalg.norm(out, axis=1, keepdims=True) + 1e-9
    return out


def main() -> int:
    lm = json.load(open("data/music/finale_map.json", encoding="utf-8"))
    dm = json.load(open("data/music/desire_map.json", encoding="utf-8"))
    Ls = beat_chroma("audio/mus/mus_finale_lullaby.mp3", lm["beats"])
    Ds = beat_chroma("audio/mus/mus_finale_desire.mp3", dm["beats"])
    Lw, Dw = windows(Ls), windows(Ds)
    M = Dw @ Lw.T  # desire window x lullaby window
    best_l = M.argmax(axis=1)
    best = M.max(axis=1)
    thr = float(np.percentile(best, 90))
    # the motif in the Lullaby: the window most often the best match of a strong Desire window (+-2 beats grouped)
    strong = best >= thr
    votes = np.bincount(best_l[strong] // 4, minlength=Lw.shape[0] // 4 + 1)
    lb = int(votes.argmax()) * 4
    lt = [round(lm["beats"][lb], 2), round(lm["beats"][min(len(lm["beats"]) - 1, lb + W)], 2)]
    # the Desire windows that match the motif window (+-1 bar)
    lo, hi = max(0, lb - 4), min(Lw.shape[0], lb + 5)
    mot = M[:, lo:hi].max(axis=1)
    mthr = float(np.percentile(mot, 92))
    hits = []
    i = 0
    while i < len(mot):
        if mot[i] >= mthr:
            j = i
            while j + 1 < len(mot) and mot[j + 1] >= mthr:
                j += 1
            k = i + int(np.argmax(mot[i:j + 1]))
            hits.append({"start_s": round(dm["beats"][i], 2), "end_s": round(dm["beats"][min(len(dm["beats"]) - 1, j + W)], 2),
                         "peak_s": round(dm["beats"][k], 2), "score": round(float(mot[k]), 3)})
            i = j + 1
        else:
            i += 1
    claims = [14, 65, 138, 166]
    check = {str(c): any(h["start_s"] - 4 <= c <= h["end_s"] + 4 for h in hits) for c in claims}
    # each claim: its best Lullaby match (within +-1 bar of the claim) and that score's percentile among all of Desire's windows
    per_claim = {}
    dbeats = np.asarray(dm["beats"][: len(best)])
    for c in claims:
        near = np.where(np.abs(dbeats - c) <= 1.7)[0]
        if len(near) == 0:
            continue
        k = near[int(np.argmax(best[near]))]
        per_claim[str(c)] = {"best_score": round(float(best[k]), 3), "percentile": round(float((best < best[k]).mean() * 100), 1),
                             "lullaby_at_s": round(lm["beats"][int(best_l[k])], 2), "desire_at_s": round(float(dbeats[k]), 2)}
    out = {"_about": "Run 19 lane C, tools/r19/motif_match.py: the main motif in the Lullaby and where Desire's theme quotes it (2-bar chroma windows).",
           "lullaby_motif_s": lt, "desire_hits": hits, "threshold": round(mthr, 3), "chat_claims_found": check, "chat_claims_best_match": per_claim}
    json.dump(out, open("data/music/motif.json", "w", encoding="utf-8"), indent=1)
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    fig, ax = plt.subplots(figsize=(18, 3.2))
    t = np.asarray(dm["beats"][: len(mot)])
    ax.plot(t, mot, lw=0.8, color="#333")
    ax.axhline(mthr, color="#d0566e", lw=0.8, ls="--")
    for h in hits:
        ax.axvspan(h["start_s"], h["end_s"], color="#e6b84d", alpha=0.3)
    for c in claims:
        ax.axvline(c, color="#3a5", lw=1)
    ax.set_title("Desire's theme vs the Lullaby's motif (%.1f-%.1f s): chroma match per 2-bar window; gold = motif hits, green = the chat's claims" % tuple(lt))
    ax.set_xlabel("seconds in The Golden Invitation")
    fig.tight_layout()
    fig.savefig("proofs/r19/music/motif_match.png", dpi=80)
    print(json.dumps(out, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
