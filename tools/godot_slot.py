#!/usr/bin/env python3
"""The one Godot lane: ONE Godot process at a time, machine-wide, and every run has a hard kill timeout.

Why (GG, 7 Nov: Day 01 lost about 3 hours to stuck Godot runs that nobody could kill):
  * ONE named Windows mutex is the only slot. A holder that crashes or is killed frees the slot
    automatically (the mutex becomes "abandoned" and the next waiter gets it).
  * Every run has a hard timeout (default 900 s, set with --timeout). When it expires the Godot child AND its
    whole process tree are killed (taskkill /T /F, then the job object, then TerminateProcess) and the
    run fails with exit code 124 and a clear message.
  * Godot runs inside a Windows job object marked KILL_ON_JOB_CLOSE. If this wrapper is itself killed
    (its caller timed out, the terminal closed), Windows kills Godot too. No orphans, ever.
  * check.ps1, capture.py, tape_probe.py, fx_import.py, dps_bot.py and godot_api.py all go through here.

CLI:  python tools/godot_slot.py [--exe PATH] [--timeout S] [--wait S] -- <Godot args...>
        --timeout S  hard limit for the Godot run itself (default 900). Exit 124 when it expires.
        --wait S     how long to wait for the slot when someone else holds it (default 5400).
      e.g. python tools/godot_slot.py -- --headless --path . --script res://tools/x.gd
           python tools/godot_slot.py --timeout 1500 -- --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd ...
      Streams the output (stdout + stderr together) and exits with Godot's exit code.
      python tools/godot_slot.py --status    who holds the slot, and every Godot process that is running
      python tools/godot_slot.py --kill      kill every C:\\Godot\\Godot.exe process tree (stuck run) and free the slot
Lib:  from godot_slot import run_godot, godot_slot
        r = run_godot([...args...], timeout_s=300)       # r.returncode, r.stdout (stdout + stderr), r.timed_out
        with godot_slot(hold_s=600): subprocess.run(...) # low level; a watchdog kills this process's children
                                                          # after hold_s and the block then raises GodotTimeout

Env: CALAMITY_GODOT_SLOT overrides the mutex name (the unit tests use it so they never touch the real slot).
"""
from __future__ import annotations

import contextlib
import ctypes
import json
import os
import subprocess
import sys
import tempfile
import threading
import time
from ctypes import wintypes
from pathlib import Path
from typing import Iterator

GODOT = r"C:\Godot\Godot.exe"
SLOT_NAME = os.environ.get("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotSlot0")
DEFAULT_RUN_TIMEOUT_S = 900.0   # a Godot run longer than this is stuck; callers that need more pass timeout_s
DEFAULT_WAIT_S = 5400.0         # how long to queue for the slot
TIMEOUT_EXIT_CODE = 124         # same as GNU timeout
_SUFFIX = "" if "CALAMITY_GODOT_SLOT" not in os.environ else "_" + "".join(c for c in SLOT_NAME if c.isalnum())
HOLDER_FILE = Path(tempfile.gettempdir()) / f"calamity_godot_slot_holder{_SUFFIX}.json"

WAIT_OBJECT_0 = 0x0
WAIT_ABANDONED_0 = 0x80
WAIT_TIMEOUT = 0x102
PROCESS_TERMINATE = 0x0001
PROCESS_SET_QUOTA = 0x0100
TH32CS_SNAPPROCESS = 0x2
JOB_OBJECT_EXTENDED_LIMIT_INFORMATION_CLASS = 9
JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE = 0x2000
INVALID_HANDLE_VALUE = ctypes.c_void_p(-1).value

_k32 = ctypes.WinDLL("kernel32", use_last_error=True)
_k32.CreateMutexW.argtypes = [ctypes.c_void_p, wintypes.BOOL, wintypes.LPCWSTR]
_k32.CreateMutexW.restype = wintypes.HANDLE
_k32.WaitForSingleObject.argtypes = [wintypes.HANDLE, wintypes.DWORD]
_k32.WaitForSingleObject.restype = wintypes.DWORD
_k32.ReleaseMutex.argtypes = [wintypes.HANDLE]
_k32.CloseHandle.argtypes = [wintypes.HANDLE]
_k32.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
_k32.OpenProcess.restype = wintypes.HANDLE
_k32.TerminateProcess.argtypes = [wintypes.HANDLE, wintypes.UINT]
_k32.CreateJobObjectW.argtypes = [ctypes.c_void_p, wintypes.LPCWSTR]
_k32.CreateJobObjectW.restype = wintypes.HANDLE
_k32.SetInformationJobObject.argtypes = [wintypes.HANDLE, ctypes.c_int, ctypes.c_void_p, wintypes.DWORD]
_k32.AssignProcessToJobObject.argtypes = [wintypes.HANDLE, wintypes.HANDLE]
_k32.TerminateJobObject.argtypes = [wintypes.HANDLE, wintypes.UINT]
_k32.CreateToolhelp32Snapshot.argtypes = [wintypes.DWORD, wintypes.DWORD]
_k32.CreateToolhelp32Snapshot.restype = wintypes.HANDLE
_k32.GetExitCodeProcess.argtypes = [wintypes.HANDLE, ctypes.POINTER(wintypes.DWORD)]


_INFO_TO_STDOUT = False  # the CLI sets this so PowerShell's 2>&1 does not wrap our notes as error records


def _info(msg: str) -> None:
    print(msg, file=sys.stdout if _INFO_TO_STDOUT else sys.stderr, flush=True)


class GodotTimeout(RuntimeError):
    """A Godot run exceeded its hard timeout and was killed with its whole process tree."""


class _IoCounters(ctypes.Structure):
    _fields_ = [(n, ctypes.c_ulonglong) for n in (
        "ReadOperationCount", "WriteOperationCount", "OtherOperationCount",
        "ReadTransferCount", "WriteTransferCount", "OtherTransferCount")]


class _JobBasicLimits(ctypes.Structure):
    _fields_ = [("PerProcessUserTimeLimit", ctypes.c_int64), ("PerJobUserTimeLimit", ctypes.c_int64),
                ("LimitFlags", wintypes.DWORD), ("MinimumWorkingSetSize", ctypes.c_size_t),
                ("MaximumWorkingSetSize", ctypes.c_size_t), ("ActiveProcessLimit", wintypes.DWORD),
                ("Affinity", ctypes.c_size_t), ("PriorityClass", wintypes.DWORD),
                ("SchedulingClass", wintypes.DWORD)]


class _JobExtendedLimits(ctypes.Structure):
    _fields_ = [("BasicLimitInformation", _JobBasicLimits), ("IoInfo", _IoCounters),
                ("ProcessMemoryLimit", ctypes.c_size_t), ("JobMemoryLimit", ctypes.c_size_t),
                ("PeakProcessMemoryUsed", ctypes.c_size_t), ("PeakJobMemoryUsed", ctypes.c_size_t)]


class _ProcessEntry(ctypes.Structure):
    _fields_ = [("dwSize", wintypes.DWORD), ("cntUsage", wintypes.DWORD), ("th32ProcessID", wintypes.DWORD),
                ("th32DefaultHeapID", ctypes.c_size_t), ("th32ModuleID", wintypes.DWORD),
                ("cntThreads", wintypes.DWORD), ("th32ParentProcessID", wintypes.DWORD),
                ("pcPriClassBase", wintypes.LONG), ("dwFlags", wintypes.DWORD), ("szExeFile", ctypes.c_wchar * 260)]


_k32.Process32FirstW.argtypes = [wintypes.HANDLE, ctypes.POINTER(_ProcessEntry)]
_k32.Process32FirstW.restype = wintypes.BOOL
_k32.Process32NextW.argtypes = [wintypes.HANDLE, ctypes.POINTER(_ProcessEntry)]
_k32.Process32NextW.restype = wintypes.BOOL


# ---------------------------------------------------------------------------------- process helpers

def _process_table() -> list[tuple[int, int, str]]:
    """(pid, parent pid, exe name) for every running process (toolhelp snapshot, no extra packages)."""
    snap = _k32.CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0)
    if not snap or snap == INVALID_HANDLE_VALUE:
        return []
    rows: list[tuple[int, int, str]] = []
    try:
        entry = _ProcessEntry()
        entry.dwSize = ctypes.sizeof(_ProcessEntry)
        ok = _k32.Process32FirstW(wintypes.HANDLE(snap), ctypes.byref(entry))
        while ok:
            rows.append((int(entry.th32ProcessID), int(entry.th32ParentProcessID), entry.szExeFile))
            ok = _k32.Process32NextW(wintypes.HANDLE(snap), ctypes.byref(entry))
    finally:
        _k32.CloseHandle(wintypes.HANDLE(snap))
    return rows


def descendants(pid: int) -> list[int]:
    """Every process below `pid` (children, grandchildren, ...)."""
    rows = _process_table()
    kids: dict[int, list[int]] = {}
    for p, parent, _ in rows:
        kids.setdefault(parent, []).append(p)
    out: list[int] = []
    todo = list(kids.get(pid, []))
    while todo:
        p = todo.pop()
        if p in out or p == pid:
            continue
        out.append(p)
        todo.extend(kids.get(p, []))
    return out


def _terminate_pid(pid: int) -> None:
    h = _k32.OpenProcess(PROCESS_TERMINATE, False, pid)
    if h:
        _k32.TerminateProcess(h, 1)
        _k32.CloseHandle(h)


def pid_alive(pid: int) -> bool:
    h = _k32.OpenProcess(0x1000, False, pid)  # PROCESS_QUERY_LIMITED_INFORMATION
    if not h:
        return False
    try:
        code = wintypes.DWORD()
        _k32.GetExitCodeProcess(h, ctypes.byref(code))
        return code.value == 259  # STILL_ACTIVE
    finally:
        _k32.CloseHandle(h)


def kill_tree(pid: int) -> None:
    """Kill `pid` and everything below it: taskkill /T /F first, then TerminateProcess on what is left."""
    below = descendants(pid)
    try:
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(pid)], capture_output=True, timeout=30)
    except (OSError, subprocess.SubprocessError):
        pass
    for p in [pid] + below:
        _terminate_pid(p)


class _Job:
    """A Windows job object that kills everything in it when its handle closes (or on terminate())."""

    def __init__(self) -> None:
        self.handle = _k32.CreateJobObjectW(None, None)
        if self.handle:
            info = _JobExtendedLimits()
            info.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
            if not _k32.SetInformationJobObject(self.handle, JOB_OBJECT_EXTENDED_LIMIT_INFORMATION_CLASS,
                                                ctypes.byref(info), ctypes.sizeof(info)):
                _k32.CloseHandle(self.handle)
                self.handle = None

    def add(self, pid: int) -> bool:
        if not self.handle:
            return False
        h = _k32.OpenProcess(PROCESS_SET_QUOTA | PROCESS_TERMINATE, False, pid)
        if not h:
            return False
        try:
            return bool(_k32.AssignProcessToJobObject(self.handle, h))
        finally:
            _k32.CloseHandle(h)

    def terminate(self) -> None:
        if self.handle:
            _k32.TerminateJobObject(self.handle, 1)

    def close(self) -> None:
        if self.handle:
            _k32.CloseHandle(self.handle)  # KILL_ON_JOB_CLOSE: kills anything still inside
            self.handle = None


# ---------------------------------------------------------------------------------- the slot

def _holder_text() -> str:
    try:
        h = json.loads(HOLDER_FILE.read_text(encoding="utf-8"))
        if not pid_alive(int(h["pid"])):
            return "the holder is gone (the slot frees itself)"
        left = max(0, int(h["kill_at"] - time.time()))
        return f"held by pid {h['pid']} ({h['what']}), started {time.strftime('%H:%M:%S', time.localtime(h['since']))}, hard kill in {left}s"
    except Exception:  # noqa: BLE001 - best effort only
        return "holder unknown"


def _write_holder(what: str, kill_after_s: float | None) -> None:
    try:
        HOLDER_FILE.write_text(json.dumps({"pid": os.getpid(), "what": what, "since": time.time(),
                                           "kill_at": time.time() + (kill_after_s or 0)}), encoding="utf-8")
    except OSError:
        pass


def _acquire(wait_s: float) -> int:
    h = _k32.CreateMutexW(None, False, SLOT_NAME)
    if not h:
        raise OSError(ctypes.get_last_error(), f"CreateMutexW failed for {SLOT_NAME}")
    t0 = time.monotonic()
    last_msg = -1000.0
    while True:
        r = _k32.WaitForSingleObject(h, 2000)
        if r in (WAIT_OBJECT_0, WAIT_ABANDONED_0):  # abandoned = a crashed holder; we own it now
            waited = time.monotonic() - t0
            if waited >= 1.0:  # Run 08 B1: check.ps1 reads this line to report run time without the queueing
                _info(f"godot_slot: got the slot after {waited:.1f}s")
            return int(h)
        if r != WAIT_TIMEOUT:
            _k32.CloseHandle(h)
            raise OSError(ctypes.get_last_error(), "WaitForSingleObject failed")
        waited = time.monotonic() - t0
        if waited - last_msg >= 30:
            _info(f"godot_slot: waiting for the Godot slot ({waited:.0f}s): {_holder_text()}")
            last_msg = waited
        if waited > wait_s:
            _k32.CloseHandle(h)
            raise TimeoutError(f"godot_slot: no Godot slot after {wait_s:.0f}s ({_holder_text()})")


def _release(h: int) -> None:
    _k32.ReleaseMutex(wintypes.HANDLE(h))
    _k32.CloseHandle(wintypes.HANDLE(h))
    try:
        HOLDER_FILE.unlink()
    except OSError:
        pass


@contextlib.contextmanager
def godot_slot(timeout_s: float = DEFAULT_WAIT_S, hold_s: float | None = DEFAULT_RUN_TIMEOUT_S,
               what: str = "godot") -> Iterator[int]:
    """Hold THE Godot slot for the block (low level; prefer run_godot).

    `timeout_s` is how long to queue for the slot. `hold_s` is the hard limit for the block: after it a watchdog
    kills every child process tree of this Python process (the Godot the block started) and, once the block
    ends, GodotTimeout is raised. Pass hold_s=None to disable (only for work that is not a Godot run).
    """
    h = _acquire(timeout_s)
    fired = threading.Event()
    timer: threading.Timer | None = None
    try:
        _write_holder(what, hold_s)
        if hold_s is not None:
            def _watchdog() -> None:
                kids = descendants(os.getpid())
                if not kids:
                    return
                fired.set()
                _info(f"godot_slot: TIMEOUT: the Godot slot was held longer than {hold_s:.0f}s; killing its processes {kids}")
                for k in kids:
                    kill_tree(k)
            timer = threading.Timer(hold_s, _watchdog)
            timer.daemon = True
            timer.start()
        yield 0
        if fired.is_set():
            raise GodotTimeout(f"Godot ran longer than {hold_s:.0f}s and was killed")
    finally:
        if timer is not None:
            timer.cancel()
        _release(h)


USER_DIRS_ROOT = Path(os.environ.get("CALAMITY_USER_DIRS", r"C:\Users\gaige\calamity-userdirs"))


def isolated_env(cwd: str | os.PathLike | None = None) -> dict[str, str]:
    """The child's environment with APPDATA moved, so user:// is never GG's save folder (Run 14, permanent rule).

    Godot on Windows builds user:// from %APPDATA%. Every run through the slot (tests, bots, gates, captures,
    probes, imports) therefore saves under calamity-userdirs/<checkout folder name>/ instead. GG's own game is
    started by init.ps1 with Start-Process, not through the slot, so it keeps his real folder.
    CALAMITY_USER_TAG overrides the folder name.
    """
    env = dict(os.environ)
    tag = env.get("CALAMITY_USER_TAG") or Path(cwd or os.getcwd()).resolve().name
    tag = "".join(c if c.isalnum() or c in "-_." else "_" for c in tag) or "default"
    home = USER_DIRS_ROOT / tag
    try:
        home.mkdir(parents=True, exist_ok=True)
    except OSError as e:  # never fall back to GG's folder
        raise RuntimeError(f"godot_slot: cannot make the isolated user folder {home}: {e}") from e
    env["APPDATA"] = str(home)
    return env


class GodotResult(subprocess.CompletedProcess):
    """subprocess.CompletedProcess plus `timed_out`. stdout holds Godot's stdout AND stderr together."""
    timed_out: bool = False


def run_godot(args: list[str], exe: str = GODOT, timeout_s: float = DEFAULT_RUN_TIMEOUT_S,
              wait_s: float = DEFAULT_WAIT_S, echo: bool = False, cwd: str | os.PathLike | None = None) -> GodotResult:
    """Run Godot (or `exe`) inside THE slot with a hard timeout. Never raises on timeout: check .timed_out / .returncode.

    On timeout the child and its whole process tree are killed and returncode is 124. Output is merged into .stdout
    (Godot.exe is a GUI-subsystem app, so it needs explicit pipes or its output is lost); echo=True also prints it live.
    """
    with godot_slot(timeout_s=wait_s, hold_s=None, what=" ".join([Path(exe).name] + args)[:120]):
        _write_holder(" ".join([Path(exe).name] + args)[:120], timeout_s)
        job = _Job()
        p = subprocess.Popen([exe] + args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL,
                             text=True, encoding="utf-8", errors="replace", cwd=cwd, env=isolated_env(cwd))
        lines: list[str] = []

        def pump() -> None:
            assert p.stdout is not None
            for line in p.stdout:
                lines.append(line)
                if echo:
                    sys.stdout.write(line)
                    sys.stdout.flush()

        reader = threading.Thread(target=pump, daemon=True)
        reader.start()
        timed_out = False
        try:
            job.add(p.pid)  # if this wrapper dies, Windows kills Godot with it
            try:
                rc = p.wait(timeout=timeout_s)
            except subprocess.TimeoutExpired:
                timed_out = True
                rc = TIMEOUT_EXIT_CODE
                msg = (f"godot_slot: TIMEOUT: Godot (pid {p.pid}) ran longer than {timeout_s:.0f}s; "
                       f"killed it and its child processes. Raise the limit with --timeout S only if the run is meant to be long.")
                _info(msg)
                lines.append(msg + "\n")
                kill_tree(p.pid)
                job.terminate()
                with contextlib.suppress(Exception):
                    p.wait(timeout=20)
        finally:
            if p.poll() is None:
                kill_tree(p.pid)
                job.terminate()
            job.close()
            reader.join(10)
            if not reader.is_alive() and p.stdout is not None:
                p.stdout.close()
        res = GodotResult([exe] + args, rc, "".join(lines), "")
        res.timed_out = timed_out
        return res


# ---------------------------------------------------------------------------------- CLI

def _godot_pids() -> list[tuple[int, int, str]]:
    return [(p, parent, n) for p, parent, n in _process_table() if n.lower() in ("godot.exe",) or n.lower().startswith("godot_v")]


def cmd_status() -> int:
    print("slot:", _holder_text() if HOLDER_FILE.exists() else "free (no holder file)")
    rows = _godot_pids()
    if not rows:
        print("no Godot process is running")
    for p, parent, n in rows:
        print(f"  pid {p}  parent {parent}  {n}")
    return 0


def cmd_kill() -> int:
    """Kill every `Godot.exe` process tree (the project engine at C:\\Godot). GG's own editor copies are left alone."""
    killed = 0
    for p, _, n in _godot_pids():
        if n.lower() == "godot.exe":
            kill_tree(p)
            killed += 1
            print(f"killed pid {p} ({n}) and its children")
    print(f"{killed} Godot process(es) killed")
    return 0


def main(argv: list[str]) -> int:
    global _INFO_TO_STDOUT
    _INFO_TO_STDOUT = True
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    cut = argv.index("--") if "--" in argv else len(argv)
    head, args = argv[:cut], argv[cut + 1:]
    if head == ["--status"]:
        return cmd_status()
    if head == ["--kill"]:
        return cmd_kill()
    if "--" not in argv:
        print(__doc__)
        return 2
    exe, timeout_s, wait_s = GODOT, DEFAULT_RUN_TIMEOUT_S, DEFAULT_WAIT_S
    k = 0
    while k < len(head):
        opt = head[k]
        if opt in ("--exe", "--timeout", "--wait") and k + 1 < len(head):
            if opt == "--exe":
                exe = head[k + 1]
            elif opt == "--timeout":
                timeout_s = float(head[k + 1])
            else:
                wait_s = float(head[k + 1])
            k += 2
        else:
            print(f"godot_slot: unknown option {opt}", file=sys.stderr)
            return 2
    try:
        r = run_godot(args, exe=exe, timeout_s=timeout_s, wait_s=wait_s, echo=True)
    except TimeoutError as e:
        _info(str(e))
        return 3
    return r.returncode


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
