"""godot_slot: ONE slot, a hard kill timeout that takes the whole process tree, a crashed holder frees the slot.

These tests never start Godot: `exe` is the Python interpreter, and CALAMITY_GODOT_SLOT points the lock at a private
mutex so a real Godot run on this machine is never blocked or killed by the tests.
"""
from __future__ import annotations

import os
import subprocess
import sys
import tempfile
import time
import unittest
import uuid
from pathlib import Path

TOOLS = Path(__file__).resolve().parent.parent
os.environ["CALAMITY_GODOT_SLOT"] = "Local\CalamityGodotSlotTest" + uuid.uuid4().hex[:8]
sys.path.insert(0, str(TOOLS))
import godot_slot as gs  # noqa: E402

PY = sys.executable
ENV = dict(os.environ)  # carries CALAMITY_GODOT_SLOT into child processes


def wait_for(path: Path, seconds: float = 15.0) -> bool:
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if path.exists() and path.read_text().strip():
            return True
        time.sleep(0.1)
    return False


def dead_soon(pid: int, seconds: float = 8.0) -> bool:
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if not gs.pid_alive(pid):
            return True
        time.sleep(0.1)
    return not gs.pid_alive(pid)


# a child that starts a grandchild, writes both pids to a file, then sleeps
TREE = (
    "import subprocess, sys, time\n"
    "g = subprocess.Popen([sys.executable, '-c', 'import time; time.sleep(120)'])\n"
    "open(sys.argv[1], 'w').write(str(g.pid))\n"
    "time.sleep(120)\n"
)


class GodotSlotTest(unittest.TestCase):
    def test_normal_run_returns_output_and_exit_code(self) -> None:
        r = gs.run_godot(["-c", "import sys; print('hello'); print('err', file=sys.stderr); sys.exit(3)"], exe=PY, timeout_s=30)
        self.assertEqual(r.returncode, 3)
        self.assertFalse(r.timed_out)
        self.assertIn("hello", r.stdout)
        self.assertIn("err", r.stdout)  # stderr is merged in

    def test_timeout_kills_the_child_and_its_grandchild(self) -> None:
        with tempfile.TemporaryDirectory() as d:
            pidfile = Path(d) / "grandchild.pid"
            t0 = time.monotonic()
            r = gs.run_godot(["-c", TREE, str(pidfile)], exe=PY, timeout_s=4)
            took = time.monotonic() - t0
            self.assertTrue(r.timed_out)
            self.assertEqual(r.returncode, gs.TIMEOUT_EXIT_CODE)
            self.assertIn("TIMEOUT", r.stdout)
            self.assertLess(took, 25)
            self.assertTrue(wait_for(pidfile), "the grandchild never started")
            self.assertTrue(dead_soon(int(pidfile.read_text())), "the grandchild survived the timeout")

    def test_cli_timeout_exit_code_and_message(self) -> None:
        r = subprocess.run([PY, str(TOOLS / "godot_slot.py"), "--exe", PY, "--timeout", "2", "--", "-c", "import time; time.sleep(60)"],
                           capture_output=True, text=True, env=ENV, timeout=60)
        self.assertEqual(r.returncode, gs.TIMEOUT_EXIT_CODE)
        self.assertIn("TIMEOUT", r.stdout + r.stderr)

    def test_only_one_slot(self) -> None:
        with gs.godot_slot(hold_s=None):
            probe = ("import sys; sys.path.insert(0, %r); import godot_slot as g\n"
                     "try:\n    g.run_godot(['-c', 'pass'], exe=sys.executable, timeout_s=5, wait_s=2)\n    print('GOT-SLOT')\n"
                     "except TimeoutError:\n    print('BLOCKED')\n") % str(TOOLS)
            r = subprocess.run([PY, "-c", probe], capture_output=True, text=True, env=ENV, timeout=60)
        self.assertIn("BLOCKED", r.stdout, r.stdout + r.stderr)
        # and once released the same call goes through
        r2 = gs.run_godot(["-c", "pass"], exe=PY, timeout_s=10, wait_s=5)
        self.assertEqual(r2.returncode, 0)

    def test_crashed_holder_frees_the_slot(self) -> None:
        holder = ("import sys, time; sys.path.insert(0, %r); import godot_slot as g\n"
                  "with g.godot_slot(hold_s=None):\n    print('held', flush=True)\n    time.sleep(120)\n") % str(TOOLS)
        p = subprocess.Popen([PY, "-c", holder], stdout=subprocess.PIPE, text=True, env=ENV)
        try:
            assert p.stdout is not None
            self.assertEqual(p.stdout.readline().strip(), "held")
            subprocess.run(["taskkill", "/F", "/PID", str(p.pid)], capture_output=True)  # no cleanup runs: a crash
            p.wait(timeout=10)
            t0 = time.monotonic()
            r = gs.run_godot(["-c", "pass"], exe=PY, timeout_s=10, wait_s=10)
            self.assertEqual(r.returncode, 0)
            self.assertLess(time.monotonic() - t0, 8)
        finally:
            if p.poll() is None:
                p.kill()
            if p.stdout is not None:
                p.stdout.close()

    def test_killing_the_wrapper_kills_godot(self) -> None:
        with tempfile.TemporaryDirectory() as d:
            pidfile = Path(d) / "child.pid"
            script = f"import os, time; open({str(pidfile)!r}, 'w').write(str(os.getpid())); time.sleep(120)"
            wrapper = subprocess.Popen([PY, str(TOOLS / "godot_slot.py"), "--exe", PY, "--timeout", "100", "--", "-c", script],
                                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=ENV)
            try:
                self.assertTrue(wait_for(pidfile), "the wrapped process never started")
                child = int(pidfile.read_text())
                self.assertTrue(gs.pid_alive(child))
                subprocess.run(["taskkill", "/F", "/PID", str(wrapper.pid)], capture_output=True)  # NOT /T: the child is not touched
                wrapper.wait(timeout=10)
                self.assertTrue(dead_soon(child), "the child outlived its killed wrapper (job object missing)")
            finally:
                if wrapper.poll() is None:
                    wrapper.kill()
                if wrapper.stdout is not None:
                    wrapper.stdout.close()

    def test_low_level_slot_watchdog_kills_children_and_raises(self) -> None:
        pid_holder: list[int] = []
        t0 = time.monotonic()
        with self.assertRaises(gs.GodotTimeout):
            with gs.godot_slot(hold_s=2):
                p = subprocess.Popen([PY, "-c", "import time; time.sleep(120)"])
                pid_holder.append(p.pid)
                p.wait(timeout=30)
        self.assertLess(time.monotonic() - t0, 20)
        self.assertTrue(dead_soon(pid_holder[0]))


if __name__ == "__main__":
    unittest.main()
