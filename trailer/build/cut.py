"""Run 62 R (THE TRAILER): the cut. ONE table (SHOTS): shot -> take file -> in frame -> timeline cut points (named music times, measured
from GG's track by trailer/build/onsets.py on a decoded copy: the mp3 is only read). Every shot is cut from a native 640x360 lossless take
(tools/record.ps1 -Native), lands on its music time at the nearest 1/60 s frame, and the whole timeline is scaled x3 NEAREST once at the
end (every game pixel a 3x3 block) and muxed with the music.

  python trailer/build/cut.py            build trailer/calamity_trailer.mp4 (segments in captures/cut/, the table printed)
  python trailer/build/cut.py --table    print the cut table only (planned time, music time, frame, error)
"""
from __future__ import annotations

import hashlib
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CAP = ROOT / "captures"
SEG = CAP / "cut"
MP3 = ROOT / "trailer" / "music" / "trailer_cutA2_hook_edit.mp3"
MP3_SHA = "75a2b7085ce57c0b8a2fa9a3767a6ba564dd2d693d39f40c7ad1b1a028cf7f85"
WAV = CAP / "music_decoded.wav"
OUT = ROOT / "trailer" / "calamity_trailer.mp4"
FPS = 60
END_S = 59.650  # the music's length (ffprobe): the trailer's length

# The music's cut points: name -> (the plan's time, the measured music time). Measured by onsets.py (strong onsets, the percussive
# hits a section, silencedetect at -45 dB): every cut lands on the frame nearest its music time.
T: dict[str, tuple[float, float]] = {
    "open": (0.00, 0.000),
    "open_b": (2.00, 1.945),       # the braam's second hit (onset x1.5)
    "stop": (4.00, 3.795),         # the hard stop: the music's silence starts (silencedetect)
    "lull": (4.00, 4.255),         # the lullaby's first note (the silence ends; onset x2.1 at 4.260)
    "lull_b": (6.00, 6.055),       # onset x2.7
    "lull_c": (8.50, 8.575),       # onset x3.0
    "lull_d": (11.00, 11.040),     # onset x1.5
    "lull_e": (12.80, 12.815),     # onset x2.4
    "whisper": (14.00, 14.005),    # the choir / riser (beat 14.005, the level drops to -27 dB)
    "drop": (16.00, 16.450),       # THE DROP: the level jumps -27 -> -14 dB (beat 16.450)
    "d1": (17.50, 18.250),         # the drop's hits, one every 2 bars (percussive onsets, 1.44 s apart)
    "d2": (19.00, 19.685),
    "d3": (20.50, 21.125),
    "d4": (22.00, 22.565),
    "d5": (23.50, 24.005),
    "d6": (25.00, 25.445),
    "d7": (26.00, 26.155),         # the forest boss's big attack (~0:26 in the plan; percussive x1.8)
    "d8": (27.50, 27.595),
    "fast": (28.00, 28.070),       # faster: horns, double-kick (the beat grid tightens at 28.07)
    "f1": (29.50, 29.475),
    "f2": (31.00, 30.875),
    "f3": (32.00, 32.285),         # Rimefang's pounce (~0:32)
    "f4": (33.50, 33.680),
    "f5": (35.00, 35.090),
    "f6": (36.00, 35.800),         # the Iron Procession (~0:36; percussive x1.8)
    "f7": (37.00, 37.205),
    "bell": (38.00, 38.120),       # THE STOPDOWN: one bell (onset x4.8)
    "b_card": (38.50, 38.985),     # the bell's second strike (onset x4.3): the CAIRNSPIRE card after ~0.9 s of the map
    "bell_b": (39.00, 39.560),     # the bell's last strong ring (onset x4.6): the title card
    "climax": (40.00, 40.670),     # the climax comes back (level -16 dB; percussive x1.5)
    "c1": (41.50, 41.815),
    "c2": (43.00, 43.530),
    "c3": (44.50, 44.675),
    "c4": (45.50, 45.535),
    "c5": (46.50, 46.675),
    "c6": (48.00, 47.960),
    "c7": (49.00, 48.955),
    "c8": (50.00, 49.750),
    "c9": (51.00, 51.105),         # the last blow, his fall (~0:51)
    "fz2": (51.50, 51.545),        # the last blow lands: the picture freezes on it (beat 51.545) until the silence
    "silence": (52.00, 52.147),    # the planned silence (silencedetect): hard cut to black
    "hit": (53.00, 53.273),        # the final hit: the title on it (the silence ends at 53.273; onset 53.280)
    "card": (55.50, 55.775),       # the end card's words (onset x3.6)
    "end": (59.70, END_S),
}

# The shot table. kind: clip (take, in frame) | freeze (take, frame held) | black | image (a 640x360 PNG). from / to = names in T.
# take = a file name in captures/ (a native 640x360 take), in = its frame index (0 = the take's first frame).
SHOTS: list[dict] = []
SHOTS_FILE = Path(__file__).with_name("shots.json")


def frame(t: float) -> int:
    return int(round(t * FPS))


def table() -> list[dict]:
    rows = []
    for s in SHOTS:
        a, b = frame(T[s["from"]][1]), frame(T[s["to"]][1])
        rows.append({**s, "f0": a, "n": b - a})
    return rows


def print_table() -> None:
    print("CUT POINTS (plan time, music time, frame, frame time, error ms)")
    worst = 0.0
    for k, (plan, mus) in T.items():
        f = frame(mus)
        err = abs(f / FPS - mus) * 1000.0
        worst = max(worst, err)
        print("  %-8s plan %5.2f  music %7.3f  frame %4d  at %7.3f  err %4.1f ms" % (k, plan, mus, f, f / FPS, err))
    print("  worst cut error %.1f ms (one frame = 16.7 ms)" % worst)
    print("SHOTS (timeline from-to, frames, kind, take, in)")
    for r in table():
        print("  %-14s %6.3f-%6.3f  %4d f  %-6s %s @%s  %s" % (r["id"], r["f0"] / FPS, (r["f0"] + r["n"]) / FPS, r["n"], r["kind"],
              r.get("take", "-"), r.get("in", "-"), r.get("note", "")))


def run(cmd: list[str]) -> None:
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        print(" ".join(cmd))
        print(r.stderr[-3000:])
        raise SystemExit("ffmpeg failed")


def count_frames(p: Path) -> int:
    r = subprocess.run(["ffprobe", "-v", "error", "-count_frames", "-select_streams", "v:0", "-show_entries", "stream=nb_read_frames",
                        "-of", "csv=p=0", str(p)], capture_output=True, text=True)
    return int(r.stdout.strip() or "0")


def take_events(take: str) -> tuple[int, list[tuple[int, str]]]:
    """(RECORD_START, [(frame index in the take, event)]) from the take's log (tools/r62r/take_log.gd lines); (0, []) without one."""
    lg = CAP / (Path(take).stem + ".log")
    if not lg.exists():
        return 0, []
    raw = lg.read_bytes()
    txt = raw.decode("utf-16") if raw[:2] in (bytes([255, 254]), bytes([254, 255])) else raw.decode("utf-8", "replace")
    start, ev = 0, []
    for line in txt.splitlines():
        if line.startswith("RECORD_START "):
            start = int(line.split()[1])
        elif line.startswith("R62R "):
            parts = line.split(" ", 2)
            ev.append((int(parts[1]), parts[2] if len(parts) > 2 else ""))
    return start, [(f - start, e) for f, e in ev]


BLINK_F = 60  # after a hurt he blinks (his i-frames): a shot starts at least this many frames after one


def clean_check(rows: list[dict]) -> int:
    """Every clip / freeze of a logged take: no hurt or death of the hero inside its frames. Returns the count of bad shots."""
    bad = 0
    for r in rows:
        if r["kind"] not in ("clip", "freeze"):
            continue
        _s, ev = take_events(r["take"])
        a = int(r["in"])
        b = a + (r["n"] if r["kind"] == "clip" else 1)
        hurt = [(f, e) for f, e in ev if a - BLINK_F <= f < b and (e.startswith("hero_hurt") or e.startswith("hero_died"))]
        if hurt:
            bad += 1
            print("  HURT in %s: %s" % (r["id"], hurt[:3]))
    print("CLEAN CHECK: %d shots with the hero hurt (0 = every shot clean)" % bad)
    return bad


def build_segment(i: int, r: dict) -> Path:
    out = SEG / ("s%02d_%s.mkv" % (i, r["id"]))
    n = r["n"]
    enc = ["-c:v", "libx264rgb", "-preset", "veryfast", "-qp", "0", "-pix_fmt", "rgb24", "-r", str(FPS)]
    if r["kind"] == "clip":
        a = int(r["in"])
        vf = "trim=start_frame=%d:end_frame=%d,setpts=N/(%d*TB),format=rgb24" % (a, a + n, FPS)
        run(["ffmpeg", "-v", "error", "-y", "-i", str(CAP / r["take"]), "-vf", vf, "-frames:v", str(n)] + enc + [str(out)])
    elif r["kind"] == "freeze":
        a = int(r["in"])
        vf = "trim=start_frame=%d:end_frame=%d,setpts=N/(%d*TB),tpad=stop_mode=clone:stop=%d,format=rgb24" % (a, a + 1, FPS, n - 1)
        run(["ffmpeg", "-v", "error", "-y", "-i", str(CAP / r["take"]), "-vf", vf, "-frames:v", str(n)] + enc + [str(out)])
    elif r["kind"] == "black":
        run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "color=c=black:s=640x360:r=%d" % FPS, "-frames:v", str(n),
             "-vf", "format=rgb24"] + enc + [str(out)])
    elif r["kind"] == "image":
        run(["ffmpeg", "-v", "error", "-y", "-loop", "1", "-framerate", str(FPS), "-i", str(ROOT / r["image"]), "-frames:v", str(n),
             "-vf", "format=rgb24"] + enc + [str(out)])
    got = count_frames(out)
    if got != n:
        raise SystemExit("segment %s: %d frames, wanted %d" % (out.name, got, n))
    return out


def sha(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def main() -> None:
    global SHOTS
    SHOTS = json.loads(SHOTS_FILE.read_text(encoding="utf-8"))["shots"]
    print_table()
    if "--table" in sys.argv:
        return
    assert sha(MP3) == MP3_SHA, "the music file changed"
    # the shots must tile the timeline: 0 .. END_S, no gap, no overlap
    rows = table()
    pos = 0
    for r in rows:
        assert r["f0"] == pos, "gap or overlap before %s (%d vs %d)" % (r["id"], r["f0"], pos)
        assert r["n"] > 0, r["id"]
        pos += r["n"]
    assert pos == frame(END_S), "the timeline is %d frames, the music %d" % (pos, frame(END_S))
    if clean_check(rows) and "--allow_hurt" not in sys.argv:
        raise SystemExit("a shot shows the hero hurt: move its in frame")
    SEG.mkdir(parents=True, exist_ok=True)
    if not WAV.exists():
        run(["ffmpeg", "-v", "error", "-y", "-i", str(MP3), "-ac", "2", "-ar", "48000", "-c:a", "pcm_s16le", str(WAV)])
    segs = [build_segment(i, r) for i, r in enumerate(rows)]
    lst = SEG / "list.txt"
    lst.write_text("".join("file '%s'\n" % s.as_posix() for s in segs), encoding="utf-8")
    joined = SEG / "joined_native.mkv"
    run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", str(lst), "-c", "copy", str(joined)])
    total = frame(END_S)
    bitrate = sys.argv[sys.argv.index("--vb") + 1] if "--vb" in sys.argv else "11M"
    vf = "scale=iw*3:ih*3:flags=neighbor,format=yuv420p"
    run(["ffmpeg", "-v", "error", "-y", "-i", str(joined), "-i", str(WAV), "-map", "0:v:0", "-map", "1:a:0", "-vf", vf,
         "-frames:v", str(total), "-r", str(FPS), "-c:v", "libx264", "-preset", "slow", "-profile:v", "high", "-b:v", bitrate,
         "-maxrate", "16M", "-bufsize", "32M", "-x264-params", "keyint=120:min-keyint=1", "-c:a", "aac", "-b:a", "192k", "-ar", "48000",
         "-t", "%.3f" % END_S, "-movflags", "+faststart", str(OUT)])
    assert sha(MP3) == MP3_SHA, "the music file changed"
    print("WROTE %s (%.1f MB)" % (OUT, OUT.stat().st_size / 1e6))


if __name__ == "__main__":
    main()
