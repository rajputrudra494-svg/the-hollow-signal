"""Run THE HOLLOW SIGNAL's automated end-to-end tests on this machine.

Launches headless Godot instances on 127.0.0.1 and checks:
  1. solo           — full flow with no sockets
  2. two players    — host + 1 client
  3. six players    — host + 5 clients, plus a 7th player (refused: full)
                      and a wrong-version client (refused: version)
All multiplayer runs include a disconnect/reconnect of one client.

Usage:  python tools/run_net_tests.py [--only solo|2|6] [--godot PATH]
Logs:   builds/test_logs/
"""
import argparse
import os
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
LOGS = ROOT / "builds" / "test_logs"
STAGGER: list[str] = []
DEFAULT_GODOT = Path(os.environ.get("LOCALAPPDATA", "")) / "Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_win64_console.exe"


def launch(godot: Path, name: str, args: list[str]) -> tuple[subprocess.Popen, Path]:
    log = LOGS / f"{name}.log"
    f = open(log, "w", encoding="utf-8")
    cmd = [str(godot), "--headless", "--path", str(GAME), "--"] + args
    p = subprocess.Popen(cmd, stdout=f, stderr=subprocess.STDOUT)
    return p, log


def wait_for_text(log: Path, text: str, timeout: float) -> bool:
    end = time.time() + timeout
    while time.time() < end:
        if log.exists() and text in log.read_text(encoding="utf-8", errors="replace"):
            return True
        time.sleep(0.5)
    return False


# Engine-internal messages verified as harmless. See docs/networking/
# NETWORKING_TEST_REPORT.md: ENet logs this when several peers disconnect in
# the same network poll; state is unaffected and it disappears when the same
# departures are 0.5 s apart (python tools/run_net_tests.py --quit-stagger 0.5).
KNOWN_ENGINE_NOISE = ["Unable to send packet on channel 0, max channels: 0"]


def summarise(name: str, proc: subprocess.Popen, log: Path) -> bool:
    text = log.read_text(encoding="utf-8", errors="replace")
    lines = text.splitlines()
    errors = [l for l in lines if ("SCRIPT ERROR" in l or l.startswith("ERROR")) and not any(k in l for k in KNOWN_ENGINE_NOISE)]
    noise = [l for l in lines if any(k in l for k in KNOWN_ENGINE_NOISE)]
    ok = proc.returncode == 0 and "RESULT PASS" in text
    extra = ""
    if errors:
        extra += f"  - engine errors: {len(errors)}"
    if noise:
        extra += f"  - known engine noise (simultaneous disconnects): {len(noise)}"
    print(f"  {'PASS' if ok and not errors else 'FAIL'}  {name}  (exit {proc.returncode}){extra}")
    if not ok or errors:
        for l in lines:
            if ("FAIL" in l or "ERROR" in l or "TIMEOUT" in l) and not any(k in l for k in KNOWN_ENGINE_NOISE):
                print("        " + l)
    return ok and not errors


def run_solo(godot: Path) -> bool:
    print("\n[solo]")
    p, log = launch(godot, "solo", ["--autotest=solo", "--timeout=90"])
    p.wait(timeout=120)
    return summarise("solo", p, log)


def run_multi(godot: Path, total: int, port: int, client_extra: list[str] | None = None, label: str = "") -> bool:
    print(f"\n[{total} players{label}]")
    procs = []
    host, hlog = launch(godot, f"p{total}_host", [f"--autotest=host", f"--expect={total}", f"--port={port}", "--hold=10", "--timeout=200"])
    procs.append(("host", host, hlog))
    time.sleep(3)
    for i in range(1, total):
        c, clog = launch(godot, f"p{total}_client{i}", ["--autotest=client", f"--index={i}", f"--port={port}", "--timeout=200"] + STAGGER + (client_extra or []))
        procs.append((f"client{i}", c, clog))
        time.sleep(0.7)
    if total == 6:
        if wait_for_text(hlog, "players admitted", 120):
            extra, elog = launch(godot, "p6_extra_full", ["--autotest=client", "--index=7", f"--port={port}", "--expect-refusal=full", "--timeout=60"])
            procs.append(("7th player (expect: full)", extra, elog))
            time.sleep(1.0)
            bad, blog = launch(godot, "p6_bad_version", ["--autotest=client", "--index=8", f"--port={port}", "--protocol=999", "--expect-refusal=version", "--timeout=60"])
            procs.append(("wrong version (expect: refused)", bad, blog))
        else:
            print("  host never reported admission; skipping refusal tests")
    ok = True
    for name, p, log in procs:
        try:
            p.wait(timeout=240)
        except subprocess.TimeoutExpired:
            p.kill()
            p.wait()
        ok = summarise(name, p, log) and ok
    return ok


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", choices=["solo", "2", "ipv6", "6"])
    ap.add_argument("--godot", type=Path, default=DEFAULT_GODOT)
    ap.add_argument("--quit-stagger", type=float, default=0.0, help="seconds between client departures at the end")
    a = ap.parse_args()
    if a.quit_stagger:
        STAGGER.append(f"--quit-stagger={a.quit_stagger}")
    if not a.godot.exists():
        print(f"Godot not found at {a.godot}. Pass --godot PATH.")
        return 2
    LOGS.mkdir(parents=True, exist_ok=True)
    results = {}
    if a.only in (None, "solo"):
        results["solo"] = run_solo(a.godot)
    if a.only in (None, "2"):
        results["2 players"] = run_multi(a.godot, 2, 24651)
    if a.only in (None, "ipv6"):
        results["2 players over IPv6 + room code"] = run_multi(a.godot, 2, 24653, ["--addr=::1", "--roomcode"], " / IPv6 ::1 via room code")
    if a.only in (None, "6"):
        results["6 players"] = run_multi(a.godot, 6, 24652)
    print("\nSUMMARY")
    for k, v in results.items():
        print(f"  {'PASS' if v else 'FAIL'}  {k}")
    return 0 if all(results.values()) else 1


if __name__ == "__main__":
    sys.exit(main())
