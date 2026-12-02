"""Tests for tools/sound/mix_events.py with SYNTHETIC tone bursts: where an event lands in the mix, pitch, gain, the 8-player pool,
the master gain, and (when ffmpeg is installed) a small mux of a 30-frame video."""
from __future__ import annotations

import contextlib
import io
import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "sound"))
import mix_events as mx  # noqa: E402

SR = 48000


def burst(freq: float, dur: float = 0.1, amp: float = 0.8) -> np.ndarray:
    """A tone that starts at full level on sample 0 (cosine), so the onset is exactly the first sample."""
    t = np.arange(int(dur * SR)) / SR
    return amp * np.cos(2 * np.pi * freq * t)


def make_root(td: Path) -> Path:
    root = td / "sfx"
    (root / "a").mkdir(parents=True)
    (root / "b").mkdir()
    sf.write(str(root / "a" / "tone1k.wav"), burst(1000.0), SR, subtype="PCM_16")
    sf.write(str(root / "b" / "tone2k.wav"), burst(2000.0), SR, subtype="PCM_16")
    return root


def ev(time_ms: float, stem: str = "tone1k", db: float = 0.0, pitch: float = 1.0) -> dict:
    return {"time_ms": time_ms, "stem": stem, "db": db, "pitch": pitch, "f": 0, "id": "t"}


def extent(mix: np.ndarray, thr: float = 0.2) -> tuple[int, int]:
    idx = np.where(np.abs(mix) > thr)[0]
    return int(idx[0]), int(idx[-1])


class MixEventsTest(unittest.TestCase):
    def setUp(self) -> None:
        self._td = tempfile.TemporaryDirectory(prefix="mixtest_")
        self.td = Path(self._td.name)
        self.root = make_root(self.td)

    def tearDown(self) -> None:
        self._td.cleanup()

    def test_lookup_one_level_down_first_match(self) -> None:
        idx = mx.sfx_index(self.root)
        self.assertEqual(set(idx), {"tone1k", "tone2k"})

    def test_load_events_keeps_only_sfx(self) -> None:
        log = {"rows": [], "events": [
            {"f": 3, "kind": "sfx", "tick": 9, "stem": "tone1k", "db": -2.0, "pitch": 1.03, "id": "whoosh_x"},
            {"f": 4, "kind": "ceremony", "beat": "touch"},
            {"f": 5, "kind": "sfx", "stem": "tone2k.wav"},
        ]}
        got = mx.load_events(log)
        self.assertEqual(len(got), 2)
        self.assertEqual(got[0]["id"], "whoosh_x")
        self.assertAlmostEqual(got[0]["pitch"], 1.03)
        self.assertEqual(got[1]["stem"], "tone2k")  # extension tolerated
        self.assertEqual(got[1]["id"], "")
        self.assertEqual(got[1]["pitch"], 1.0)

    def test_place_events_offset_and_window(self) -> None:
        raw = [{"f": 0, "stem": "a", "db": 0.0, "pitch": 1.0, "id": ""}, {"f": 30, "stem": "b", "db": 0.0, "pitch": 1.0, "id": ""},
               {"f": 60, "stem": "c", "db": 0.0, "pitch": 1.0, "id": ""}]
        placed = mx.place_events(raw, offset=6)
        self.assertEqual([p["video_frame"] for p in placed], [6, 36, 66])
        self.assertAlmostEqual(placed[1]["time_ms"], 36 / 60 * 1000)
        self.assertEqual([p["n"] for p in placed], [1, 2, 3])
        win = mx.place_events(raw, offset=6, window=(10, 60))
        self.assertEqual([p["stem"] for p in win], ["b"])

    def test_onsets_land_on_their_frames(self) -> None:
        offset = 4
        placed = mx.place_events([{"f": 10, "stem": "tone1k", "db": 0.0, "pitch": 1.0, "id": ""},
                                  {"f": 40, "stem": "tone2k", "db": 0.0, "pitch": 1.0, "id": ""}], offset)
        mix, info = mx.render_mix(placed, self.root, 2.0)
        self.assertEqual(info["events"], 2)
        for p, lo, hi in ((placed[0], 0, 0.5), (placed[1], 0.5, 2.0)):
            seg = mix[int(lo * SR):int(hi * SR)]
            first = int(np.where(np.abs(seg) > 0.2)[0][0]) + int(lo * SR)
            want = (p["f"] + offset) / 60.0
            self.assertLess(abs(first / SR - want), 0.001, f"{p['stem']} onset {first / SR:.4f} s, wanted {want:.4f} s")

    def test_pitch_changes_length(self) -> None:
        base, _ = mx.render_mix([ev(100.0)], self.root, 0.5)
        up, info = mx.render_mix([ev(100.0, pitch=1.05)], self.root, 0.5)
        b0, b1 = extent(base)
        u0, u1 = extent(up)
        self.assertLess(abs(u0 - b0), 48)  # same onset within 1 ms
        ratio = (u1 - u0) / (b1 - b0)
        self.assertAlmostEqual(ratio, 1 / 1.05, delta=0.02)
        self.assertEqual(info["events"], 1)

    def test_gain_minus_6_db(self) -> None:
        a, _ = mx.render_mix([ev(50.0, db=0.0)], self.root, 0.4)
        b, _ = mx.render_mix([ev(50.0, db=-6.0)], self.root, 0.4)
        self.assertAlmostEqual(float(np.max(np.abs(b)) / np.max(np.abs(a))), 10 ** (-6 / 20), delta=0.01)
        self.assertAlmostEqual(float(np.max(np.abs(b))), 0.8 * 0.501, delta=0.02)

    def test_pool_of_8_cuts_the_oldest(self) -> None:
        # 8 sounds at once are fine; the 9th cuts the oldest, the 12th cuts three more
        mix8, info8 = mx.render_mix([ev(0.0, db=-30.0) for _ in range(8)], self.root, 0.3)
        self.assertEqual(info8["stolen"], 0)
        events = [ev(float(i), db=-30.0) for i in range(12)]  # 1 ms apart: all still sounding
        _, info = mx.render_mix(events, self.root, 0.3)
        self.assertEqual(info["stolen"], 4)
        self.assertEqual(sorted(info["cut_events"]), [0, 1, 2, 3])  # the oldest-started ones

    def test_cut_voice_fades_out_in_5_ms(self) -> None:
        # first voice is cut by the 9th: it must stop 5 ms after the cut, the others play on
        events = [ev(0.0, db=-30.0)] + [ev(50.0, db=-30.0) for _ in range(8)]
        solo, _ = mx.render_mix([ev(0.0, db=-30.0)], self.root, 0.3)
        mix, info = mx.render_mix(events, self.root, 0.3)
        self.assertEqual(info["stolen"], 1)
        self.assertEqual(info["cut_events"], [0])
        # the cut voice would have run to 100 ms; after cut+fade (55 ms) only the 8 new voices remain: compare with 8 new voices alone
        eight, _ = mx.render_mix([ev(50.0, db=-30.0) for _ in range(8)], self.root, 0.3)
        a = int(0.0555 * SR)
        self.assertTrue(np.allclose(mix[a:], eight[a:], atol=1e-6))
        self.assertGreater(float(np.max(np.abs(solo[a:int(0.1 * SR)]))), 0.0)

    def test_peak_scaling_never_clips(self) -> None:
        events = [ev(10.0) for _ in range(3)]  # 3 x 0.8 = 2.4 in the sum
        mix, info = mx.render_mix(events, self.root, 0.3)
        self.assertEqual(info["stolen"], 0)
        self.assertLessEqual(float(np.max(np.abs(mix))), 0.98 + 1e-9)
        self.assertAlmostEqual(float(np.max(np.abs(mix))), 0.98, delta=0.005)
        self.assertGreater(info["peak"], 2.0)
        self.assertLess(info["scale_db"], -6.0)
        quiet, qi = mx.render_mix([ev(10.0)], self.root, 0.3)
        self.assertEqual(qi["scale_db"], 0.0)  # a quiet mix is left alone
        self.assertAlmostEqual(float(np.max(np.abs(quiet))), 0.8, delta=0.01)

    def test_missing_file_is_reported_not_fatal(self) -> None:
        mix, info = mx.render_mix([ev(10.0, stem="nope"), ev(20.0)], self.root, 0.3)
        self.assertEqual(info["missing"], ["nope"])
        self.assertEqual(info["events"], 1)
        self.assertGreater(float(np.max(np.abs(mix))), 0.5)

    def test_table_page(self) -> None:
        rows = mx.place_events([{"f": 1, "stem": "tone<1k", "db": -3.0, "pitch": 1.02, "id": "hit_x"}], 0)
        rows[0]["cut"] = True
        page = self.td / "t.html"
        mx.write_table(page, rows, "Sound", "note")
        text = page.read_text(encoding="utf-8")
        self.assertIn("<!doctype html>", text)
        self.assertIn("tone&lt;1k", text)  # escaped
        self.assertIn('class="cut"', text)
        self.assertIn(":root{", text)

    @unittest.skipUnless(shutil.which("ffmpeg") and shutil.which("ffprobe"), "ffmpeg not installed")
    def test_mux_small_video_through_the_cli(self) -> None:
        silent = self.td / "silent.mp4"
        r = subprocess.run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-f", "lavfi", "-i", "color=c=black:s=64x36:r=60:d=0.5",
                            "-c:v", "libx264", "-pix_fmt", "yuv420p", str(silent)], capture_output=True, text=True)
        if r.returncode != 0:
            self.skipTest("ffmpeg has no libx264: " + r.stderr[-120:])
        n, fps = mx.probe_video(silent)
        self.assertEqual(n, 30)
        self.assertAlmostEqual(fps, 60.0)
        log = self.td / "log.json"
        # 24 log rows on a 30-frame video -> offset 6; an event at log frame 6 sounds at video frame 12 = 200 ms
        log.write_text(json.dumps({"rows": [{"f": i} for i in range(24)], "events": [
            {"f": 6, "kind": "sfx", "tick": 7, "stem": "tone1k", "db": 0.0, "pitch": 1.0, "id": "whoosh_x"},
            {"f": 7, "kind": "other"}]}), encoding="utf-8")
        out = self.td / "out" / "with_sound.mp4"
        html_path = self.td / "out" / "table.html"
        with contextlib.redirect_stdout(io.StringIO()):
            rc = mx.main(["--video", str(silent), "--log", str(log), "--out", str(out), "--sfx-root", str(self.root), "--table-html", str(html_path)])
        self.assertEqual(rc, 0)
        probe = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=codec_type", "-of", "csv=p=0", str(out)], capture_output=True, text=True)
        self.assertIn("audio", probe.stdout)
        self.assertIn("video", probe.stdout)
        events = json.loads((self.td / "out" / "with_sound_events.json").read_text(encoding="utf-8"))
        self.assertEqual(len(events), 1)
        self.assertEqual(events[0]["video_frame"], 12)
        self.assertAlmostEqual(events[0]["time_ms"], 200.0, places=2)
        mix, sr = sf.read(str(self.td / "out" / "with_sound_mix.wav"), dtype="float64")
        self.assertEqual(sr, SR)
        self.assertEqual(len(mix), 30 * SR // 60)
        first = int(np.where(np.abs(mix) > 0.2)[0][0])
        self.assertLess(abs(first / SR - 0.2), 0.001)
        self.assertTrue(html_path.exists())


if __name__ == "__main__":
    unittest.main()
