"""Exercise the shipped executable and all operator-facing v0.3.0 workflows."""
import argparse
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
EXAMPLES = ROOT / "examples"
FIXTURES = EXAMPLES / "fixtures"


def invoke(exe, code, *args):
    result = subprocess.run(
        [exe, *map(str, args)], capture_output=True, encoding="utf-8",
        timeout=20, cwd=ROOT,
    )
    assert result.returncode == code, (args, result.returncode, result.stdout, result.stderr)
    return result


def run(exe, work):
    lookahead = EXAMPLES / "lookahead.json"
    short_run = EXAMPLES / "short-run.json"
    conflict = EXAMPLES / "conflict.json"
    plan_path = work / "plan.json"

    assert invoke(exe, 0, "--version").stdout.strip() == "0.3.0"
    assert invoke(exe, 0, "-V").stdout.strip() == "0.3.0"
    help_out = invoke(exe, 0, "-h").stdout
    for cmd in (
        "solve", "quick", "ktns", "greedy", "sequence", "repair",
        "families", "split-banks", "reel-plan", "bench",
        "verify", "sheet", "audit", "rack-map",
        "diagnose", "import-openpnp", "import-csv",
    ):
        assert cmd in help_out, f"missing {cmd} in --help"

    optimum = json.loads(invoke(exe, 0, "solve", lookahead).stdout)
    greedy = json.loads(invoke(exe, 0, "greedy", lookahead).stdout)
    ktns_plan = json.loads(invoke(exe, 0, "ktns", lookahead).stdout)
    assert (optimum["cost"], ktns_plan["cost"], greedy["cost"]) == (6, 6, 11)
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

    # Exercise audit and rack-map on verified short-run plan
    audit = json.loads(invoke(exe, 0, "audit", short_run, plan_path).stdout)
    assert audit["total_cost"] == 27 and audit["retention_savings"] >= 0
    assert audit["available_slots"] == 9
    rack_map = invoke(exe, 0, "rack-map", short_run, plan_path).stdout
    assert "Rack Map (slots=10, jobs=4, total_cost=27)" in rack_map
    assert "#####" in rack_map

    # Exercise sequence optimization with precedences fixture
    prec_fixture = FIXTURES / "short-run-precedences.json"
    seq_res = json.loads(invoke(exe, 0, "sequence", short_run, prec_fixture).stdout)
    assert seq_res["status"] == "optimal"
    assert seq_res["best_cost"] <= seq_res["fixed_cost"]
    seq_no_prec = json.loads(invoke(exe, 0, "sequence", short_run, "-", "500000").stdout)
    assert seq_no_prec["status"] == "optimal" and seq_no_prec["best_cost"] <= seq_res["best_cost"]

    # Exercise mid-shift repair on short-run plan (slot 3 jams before step 3)
    rep_res = json.loads(invoke(exe, 0, "repair", short_run, plan_path, "3", "3").stdout)
    assert rep_res["status"] == "optimal"
    rep_plan_path = work / "repaired-plan.json"
    rep_plan_path.write_text(
        json.dumps({"schema": 1, **rep_res["plan"]}), encoding="utf-8"
    )
    assert json.loads(invoke(exe, 0, "verify", short_run, rep_plan_path).stdout) == {
        "cost": rep_res["repaired_cost"]
    }
    # Jamming locked calibration slot 10 returns exit 1 infeasible
    rep_locked = json.loads(invoke(exe, 1, "repair", short_run, plan_path, "2", "10").stdout)
    assert rep_locked["status"] == "infeasible" and rep_locked["evicted_feeders"] == ["calibration"]

    # Exercise product family clustering
    fam_res = json.loads(invoke(exe, 0, "families", short_run).stdout)
    assert fam_res["status"] == "optimal" and fam_res["family_count"] >= 1
    fam_plan_path = work / "family-plan.json"
    fam_plan_path.write_text(
        json.dumps({"schema": 1, **fam_res["plan"]}), encoding="utf-8"
    )
    assert json.loads(invoke(exe, 0, "verify", short_run, fam_plan_path).stdout) == {
        "cost": fam_res["total_cost"]
    }

    # Exercise dual-bank cart split, reel splice planning, and deterministic benchmark CLI
    split_res = json.loads(invoke(exe, 0, "split-banks", short_run, "5").stdout)
    assert split_res["status"] == "optimal" and split_res["left_slots"] == 5 and split_res["right_slots"] == 5
    split_plan_path = work / "split-plan.json"
    split_plan_path.write_text(
        json.dumps({"schema": 1, **split_res["plan"]}), encoding="utf-8"
    )
    assert json.loads(invoke(exe, 0, "verify", short_run, split_plan_path).stdout) == {
        "cost": split_res["split_cost"]
    }

    short_data = json.loads(short_run.read_text(encoding="utf-8"))
    reels_doc = {
        "schema": 1,
        "reels": [
            {"feeder": short_data["feeders"][0]["id"], "capacity": 100, "initial_remaining": 20, "splice_weight": 3},
        ],
        "demands": [
            {
                "job": j["id"],
                "boards": 15,
                "placements": [{"feeder": j["need"][0], "per_board": 2}],
            }
            for j in short_data["jobs"]
        ],
    }
    reels_path = work / "reels.json"
    reels_path.write_text(json.dumps(reels_doc), encoding="utf-8")
    reel_res = json.loads(invoke(exe, 0, "reel-plan", short_run, plan_path, reels_path).stdout)
    assert reel_res["changeover_cost"] == 27 and reel_res["grand_total_cost"] >= 27

    bench_res = json.loads(invoke(exe, 0, "bench", "3").stdout)
    assert bench_res["iterations"] == 3 and bench_res["total_verifications"] == 15 and "elapsed_ms" in bench_res

    # Exercise OpenPnP XML and KiCad/JLCPCB CSV ingestion -> solve -> verify pipeline
    openpnp_shift = work / "imported-openpnp.json"
    openpnp_shift.write_text(
        invoke(
            exe, 0, "import-openpnp", "SensorHub",
            FIXTURES / "sensor-hub.board.xml", "10", FIXTURES / "feeder-catalog.json",
        ).stdout,
        encoding="utf-8",
    )
    openpnp_plan = work / "openpnp-plan.json"
    openpnp_plan.write_text(invoke(exe, 0, "solve", openpnp_shift).stdout, encoding="utf-8")
    assert "cost" in json.loads(invoke(exe, 0, "verify", openpnp_shift, openpnp_plan).stdout)

    csv_shift = work / "imported-csv.json"
    csv_shift.write_text(
        invoke(
            exe, 0, "import-csv", "PowerStage",
            FIXTURES / "power-stage-pnp.csv", "10",
        ).stdout,
        encoding="utf-8",
    )
    csv_plan = work / "csv-plan.json"
    csv_plan.write_text(invoke(exe, 0, "ktns", csv_shift).stdout, encoding="utf-8")
    assert "cost" in json.loads(invoke(exe, 0, "verify", csv_shift, csv_plan).stdout)

    # Tampered plan must be rejected (exit 1) by verify, sheet, audit, and rack-map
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
    assert invoke(exe, 1, "audit", short_run, plan_path).stdout.lstrip().startswith("{")
    assert invoke(exe, 1, "rack-map", short_run, plan_path).stdout.lstrip().startswith("{")

    # Infeasibility, limits, and input error checks
    report = json.loads(invoke(exe, 1, "diagnose", conflict, "panel-io").stdout)
    assert report["minimal"] and report["conflict"] == ["USB-A", "USB-C"], report
    assert json.loads(invoke(exe, 1, "solve", conflict).stdout)["status"] == "infeasible"
    assert json.loads(invoke(exe, 1, "ktns", conflict).stdout)["status"] == "infeasible"
    assert json.loads(invoke(exe, 1, "sequence", conflict).stdout)["status"] == "infeasible"
    assert json.loads(invoke(exe, 1, "families", conflict).stdout)["status"] == "infeasible"
    baseline = json.loads(invoke(exe, 1, "greedy", conflict).stdout)
    assert baseline["status"] == "infeasible" and baseline["job"] == "panel-io"

    malformed = work / "wrong-schema.json"
    malformed.write_text('{"schema":2,"slots":3,"blocked":[],"feeders":[],"initial":[],"jobs":[]}', encoding="utf-8")
    error = json.loads(invoke(exe, 2, "solve", malformed).stderr)
    assert error == {"code": "input_error", "detail": "expected schema 1"}, error
    error = json.loads(invoke(exe, 2, "solve", lookahead, "0").stderr)
    assert "1..2000000" in error["detail"], error
    assert json.loads(invoke(exe, 3, "solve", lookahead, 1).stdout)["status"] == "limit"
    assert json.loads(invoke(exe, 3, "ktns", lookahead, 1).stdout)["status"] == "limit"
    assert json.loads(invoke(exe, 3, "sequence", lookahead, "-", 1).stdout)["status"] == "limit"
    assert json.loads(invoke(exe, 3, "families", lookahead, 1).stdout)["status"] == "limit"
    assert json.loads(invoke(exe, 3, "diagnose", conflict, "panel-io", 1).stdout)["status"] == "limit"
    assert json.loads(invoke(exe, 2, "solve", lookahead, "1.0").stderr)["code"] == "input_error"
    assert json.loads(invoke(exe, 2, "repair", short_run, plan_path, "0", "2").stderr)["code"] == "input_error"
    assert json.loads(invoke(exe, 2, "repair", short_run, plan_path, "1", "99").stderr)["code"] == "input_error"

    plan_path.write_bytes(b"\xff")
    assert json.loads(invoke(exe, 2, "solve", plan_path).stderr)["code"] == "input_error"
    plan_path.write_bytes(b" " * 1_048_577)
    assert json.loads(invoke(exe, 2, "solve", plan_path).stderr)["code"] == "input_error"
    assert json.loads(invoke(exe, 2, "solve", work).stderr)["code"] == "input_error"
    print("CLI smoke passed: 17 commands, BOM import, sequence, repair, families, split-banks, reel-plan, bench, audit, replay, limits and errors")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", type=Path, required=True)
    parser.add_argument("--scratch", type=Path)
    args = parser.parse_args()
    with TemporaryDirectory(prefix="feedershift-smoke-", dir=args.scratch) as directory:
        run(args.exe.resolve(strict=True), Path(directory))


if __name__ == "__main__":
    main()
