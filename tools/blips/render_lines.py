"""Run 31 lane S: hear the blips without the game. Renders lines.json lines in order with the game's rules (StoryLines types one letter
every 2 ticks at 60 Hz; Blip plays every 3rd letter, never on spaces/punctuation, >= 60 ms apart, on a bus at -12 dB; the narrator, cards,
notices and thoughts silent), the hold between lines as StoryLines holds them (1.2 s + 0.25 s a word).
python tools/blips/render_lines.py <out.wav> <line_id> [<line_id> ...]"""
import json, struct, sys, wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SR = 22050
SKIP = " \t\n.,!?;:'\"-()…—"
VOICE = {"seren", "corvin", "desire", "soldier", "v_wood", "v_goat", "v_lamp", "v_kid", "villager"}


def load(p):
    w = wave.open(str(p))
    n = w.getnframes()
    return list(struct.unpack("<%dh" % n, w.readframes(n)))


def main():
    out, ids = sys.argv[1], sys.argv[2:]
    lines = json.load(open(ROOT / "data/story/lines.json", encoding="utf-8"))["lines"]
    bus = 10 ** (-12 / 20)
    track, t, last = [], 0.0, -1.0
    def put(at, samples):
        i0 = int(at * SR)
        need = i0 + len(samples)
        if len(track) < need:
            track.extend([0.0] * (need - len(track)))
        for k, s in enumerate(samples):
            track[i0 + k] += s / 32767.0 * bus
    for lid in ids:
        r = lines[lid]
        v = r.get("voice", r.get("who", ""))
        text = r["text"]
        snd = load(ROOT / f"audio/sfx/blip/blip_{v}.wav") if v in VOICE else None
        n = 0
        for i, ch in enumerate(text):
            at = t + (i + 1) * 2 / 60.0
            if ch in SKIP:
                continue
            n += 1
            if snd and (n - 1) % 3 == 0 and at - last >= 0.06:
                put(at, snd)
                last = at
        t += len(text) * 2 / 60.0 + 1.2 + 0.25 * len(text.split())
        print(f"{lid:18s} {v:9s} {t:6.1f} s")
    track.extend([0.0] * SR)
    with wave.open(out, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x)) * 32767)) for x in track))


if __name__ == "__main__":
    main()
