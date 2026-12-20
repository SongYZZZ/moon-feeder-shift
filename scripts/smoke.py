"""Exercise the shipped executable and the operator-facing sample workflows."""
import argparse
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
EXAMPLES = ROOT / "examples"


def invoke(exe, code, *args):
    result = subprocess.run(
        [exe, *map(str, args)], capture_output=True, encoding="utf-8",
        timeout=15, cwd=ROOT,
    )
    assert result.returncode == code, (args, result.returncode, result.stdout, result.stderr)
    return result


def run(exe, work):
    lookahead = EXAMPLES / "lookahead.json"
    short_run = EXAMPLES / "short-run.json"
    conflict = EXAMPLES / "conflict.json"
    plan_path = work / "plan.json"

    assert invoke(exe, 0, "--version").stdout.strip() == "0.1.3"
    assert invoke(exe, 0, "-V").stdout.strip() == "0.1.3"
    assert "diagnose" in invoke(exe, 0, "-h").stdout
    optimum = json.loads(invoke(exe, 0, "solve", lookahead).stdout)
    greedy = json.loads(invoke(exe, 0, "greedy", lookahead).stdout)
    assert (optimum["cost"], greedy["cost"]) == (6, 11)
    assert "diagnose" in invoke(exe, 0, "--help").stdout
    assert json.loads(invoke(exe, 0, "quick", lookahead).stdout)["cost"] >= optimum["cost"]
    assert json.loads(invoke(exe, 0, "diagnose", lookahead, "logic").stdout)["status"] == "feasible"

    bom_input = work / "input-with-bom.json"
    bom_input.write_bytes(b"\xef\xbb\xbf" + lookahead.read_bytes())
    assert json.loads(invoke(exe, 0, "solve", bom_input).stdout) == optimum

    plan_path.write_text(invoke(exe, 0, "solve", short_run).stdout, encoding="utf-8")
    report = json.loads(invoke(exe, 0, "verify", short_run, plan_path).stdout)
    assert report == {"cost": 27}, report
    sheet = invoke(exe, 0, "sheet", short_run, plan_path).stdout
    assert "unload diode at slot 5" in sheet and "4. logic-repeat (cost 0)" in sheet
    assert "No change" in sheet and "calibration[10..10]" in sheet

    edited = json.loads(plan_path.read_text(encoding="utf-8"))
    actions = edited["steps"][2]["actions"]
    assert actions[1]["feeder"] == "diode"
    del actions[1]
    plan_path.write_text(json.dumps(edited), encoding="utf-8")
    report = json.loads(invoke(exe, 1, "verify", short_run, plan_path).stdout)
    assert report.get("cost") is None
    assert report["finding"] == {
        "code": "occupied_slot", "step": 3, "action": 2,
        "detail": "connector cannot cover slot 5",
    }, report
    assert invoke(exe, 1, "sheet", short_run, plan_path).stdout.lstrip().startswith("{")

    report = json.loads(invoke(exe, 1, "diagnose", conflict, "panel-io").stdout)
    assert report["minimal"] and report["conflict"] == ["USB-A", "USB-C"], report
    assert json.loads(invoke(exe, 1, "solve", conflict).stdout)["status"] == "infeasible"
    baseline = json.loads(invoke(exe, 1, "greedy", conflict).stdout)
    assert baseline["status"] == "infeasible" and baseline["job"] == "panel-io"
    malformed = work / "wrong-schema.json"
    malformed.write_text('{"schema":2,"slots":3,"blocked":[],"feeders":[],"initial":[],"jobs":[]}', encoding="utf-8")
    error = json.loads(invoke(exe, 2, "solve", malformed).stderr)
    assert error == {"code": "input_error", "detail": "expected schema 1"}, error
    error = json.loads(invoke(exe, 2, "solve", lookahead, "0").stderr)
    assert "1..2000000" in error["detail"], error
    assert json.loads(invoke(exe, 3, "solve", lookahead, 1).stdout)["status"] == "limit"
    assert json.loads(invoke(exe, 3, "diagnose", conflict, "panel-io", 1).stdout)["status"] == "limit"
    assert json.loads(invoke(exe, 2, "solve", lookahead, "1.0").stderr)["code"] == "input_error"

    plan_path.write_bytes(b"\xff")
    assert json.loads(invoke(exe, 2, "solve", plan_path).stderr)["code"] == "input_error"
    plan_path.write_bytes(b" " * 1_048_577)
    assert json.loads(invoke(exe, 2, "solve", plan_path).stderr)["code"] == "input_error"
    assert json.loads(invoke(exe, 2, "solve", work).stderr)["code"] == "input_error"
    print("CLI smoke passed: planning, replay, edited sheet, conflict, limits and input errors")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", type=Path, required=True)
    parser.add_argument("--scratch", type=Path)
    args = parser.parse_args()
    with TemporaryDirectory(prefix="feedershift-smoke-", dir=args.scratch) as directory:
        run(args.exe.resolve(strict=True), Path(directory))


if __name__ == "__main__":
    main()

