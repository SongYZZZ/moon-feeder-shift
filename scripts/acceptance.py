"""Run the public interfaces and record the exit code of every command."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import time
import zipfile

ROOT = Path(__file__).resolve().parents[1]
TARGETS = ("native", "js", "wasm-gc", "wasm")
LICENSE_SHA256 = "a5db0c6fd000a5f2a48f2ec1f94fec8fb21c79618695fff046eb1449412955b3"
EXAMPLE_EXPECTATIONS = (
    ("examples/api_plan", "schema=1 jobs=2 optimal_cost=6 replay=ok"),
    ("examples/openpnp_import", "boards=3 feeders=5 best_cost=22 replay=ok"),
    ("examples/sequence_precedence", "status=optimal fixed=61 best=31 saved=30 replay=ok"),
    ("examples/ktns_dense_rack", "status=feasible ktns_cost=56 quick_cost=61 retention_saved=23"),
    ("examples/shopfloor_repair", "status=optimal evicted=1 orig=5 repaired=18 replay=ok"),
    ("examples/family_clustering", "status=optimal families=2 zero_change_steps=4 cost=23 replay=ok"),
    ("examples/dual_bank_and_reels", "status=optimal split_cost=19 static_left=2 splices=2 grand=31"),
)


def verify_package():
    license_text = (ROOT / "LICENSE").read_bytes().replace(b"\r\n", b"\n")
    if hashlib.sha256(license_text).hexdigest() != LICENSE_SHA256:
        raise RuntimeError("MIT license differs from the audited root LICENSE")
    version = next(
        line.split('"')[1]
        for line in (ROOT / "moon.mod").read_text(encoding="utf-8").splitlines()
        if line.startswith("version = ")
    )
    path = ROOT / "_build" / "publish" / f"SongYZZZ-moon-feeder-shift-{version}.zip"
    with zipfile.ZipFile(path) as package:
        names = package.namelist()
        required = {
            "LICENSE", "THIRD_PARTY_NOTICES.md", "README.md", "moon.mod",
            "import_bom.mbt", "sequence.mbt", "repair_analysis.mbt", "bank_reel.mbt",
            "cmd/shift/main.mbt",
            "examples/api_plan/main.mbt",
            "examples/openpnp_import/main.mbt",
            "examples/sequence_precedence/main.mbt",
            "examples/ktns_dense_rack/main.mbt",
            "examples/shopfloor_repair/main.mbt",
            "examples/family_clustering/main.mbt",
            "examples/dual_bank_and_reels/main.mbt",
            "examples/lookahead.json",
            "examples/fixtures/sensor-hub.board.xml",
            "examples/fixtures/power-stage-pnp.csv",
        }
        if not required.issubset(names) or len(set(names)) != len(names) or package.testzip():
            raise RuntimeError("invalid, incomplete or duplicate file entries in the package")
        for name in names:
            parts = Path(name).parts
            if any(p in {".git", "_build", ".mooncakes", "__pycache__"} for p in parts):
                raise RuntimeError(f"unexpected cache or repository metadata in package: {name}")
            if parts[-1].lower() in {".env", "credentials.json"}:
                raise RuntimeError(f"unexpected credential file in package: {name}")
        if package.read("LICENSE") != (ROOT / "LICENSE").read_bytes():
            raise RuntimeError("package license differs from repository license")
        print(f"Package checked: {path.name} ({len(names)} entries)")


def run_matrix(args, records):
    def run(*command):
        started = time.perf_counter()
        print("RUN", json.dumps(command, ensure_ascii=False), flush=True)
        try:
            result = subprocess.run(
                command, cwd=ROOT, capture_output=True, encoding="utf-8",
                errors="replace", timeout=240, check=False,
            )
        except subprocess.TimeoutExpired:
            records.append({"command": command, "status": "FAIL", "exit": None, "timeout_s": 240})
            raise
        records.append({
            "command": command, "status": "PASS" if result.returncode == 0 else "FAIL",
            "exit": result.returncode, "seconds": round(time.perf_counter() - started, 3),
        })
        messages = result.stdout + result.stderr
        print(messages.strip(), flush=True)
        result.check_returncode()
        return messages

    version = run(args.moon, "version", "--all")
    records[-1]["output"] = version
    if args.compiler and f"moonc v{args.compiler}" not in version:
        records[-1]["status"] = "FAIL"
        raise RuntimeError(f"expected compiler prefix {args.compiler}, got:\n{version}")
    run(args.moon, "fmt", "--check")
    if args.include_default:
        for command in ("check", "build", "test"):
            run(args.moon, command)
    for backend in TARGETS:
        flags = ("--target", backend, "--deny-warn")
        run(args.moon, "check", *flags)
        for profile in ("--debug", "--release"):
            run(args.moon, "build", *flags, profile)
        test_output = run(args.moon, "test", *flags)
        records[-1]["tests"] = next(
            line for line in test_output.splitlines() if "Total tests:" in line
        )
        for example_pkg, expected in EXAMPLE_EXPECTATIONS:
            output = run(args.moon, "run", *flags, example_pkg)
            if expected not in output:
                records[-1]["status"] = "FAIL"
                raise RuntimeError(f"{example_pkg} on {backend} did not print '{expected}'")
            records[-1]["output"] = expected
    run(args.moon, "info")
    executable = ROOT / "_build/native/release/build/cmd/shift/shift.exe"
    if not executable.exists():
        executable = ROOT / "_build/native/release/build/cmd/shift/shift"
    scratch = ("--scratch", args.scratch) if args.scratch else ()
    run(args.python, "scripts/smoke.py", "--exe", str(executable), *scratch)
    oracle = run(args.python, "scripts/oracle.py", "--exe", str(executable), *scratch)
    records[-1]["output"] = oracle.strip()
    run(args.moon, "package", "--list")
    try:
        verify_package()
    except (OSError, ValueError, RuntimeError, zipfile.BadZipFile):
        records.append({"check": "archive integrity and license", "status": "FAIL"})
        raise
    records.append({"check": "archive integrity and license", "status": "PASS"})


def main():
    import sys
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--moon", default="moon")
    parser.add_argument("--python", default=sys.executable)
    parser.add_argument("--compiler", default="1.0.0-rc3+59b6157b9")
    parser.add_argument("--scratch")
    parser.add_argument("--report", type=Path, default=ROOT / "_build" / "acceptance.json")
    parser.add_argument("--include-default", action="store_true")
    args = parser.parse_args()
    records = []
    try:
        run_matrix(args, records)
    finally:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(records, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
