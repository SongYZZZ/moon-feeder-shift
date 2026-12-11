"""Compare the planner with independent Z3 optimization on pinned public board data."""
import argparse
import base64
import hashlib
import json
import platform
import statistics
import time
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.request import Request, urlopen
import xml.etree.ElementTree as ET

from z3 import If, Int, Optimize, Or, Sum, get_version_string, sat, unsat

from oracle import replay
from smoke import EXAMPLES, invoke

REVISION = "5bd404cfc70f34103a3ca0fbb6b50c2b465f407c"
REPOSITORY = "openpnp/openpnp"
BOARDS = {
    "EAT001": ("samples/EAT001/EAT001.board.xml",
               "5e2dfd3005f3ea22da3e003f55871a8a454cd10ef0aa2ee66f5bbffef286edbb"),
    "pnp-test": ("samples/pnp-test/pnp-test.board.xml",
                 "3a681e67aff14a4abaa7fde952b90b4a7920a468d152420820c3594f93071164"),
}


def board_bytes(path, digest, directory):
    if directory:
        raw = (directory / Path(path).name).read_bytes()
    else:
        raw_url = f"https://raw.githubusercontent.com/{REPOSITORY}/{REVISION}/{path}"
        try:
            with urlopen(raw_url, timeout=30) as response:
                raw = response.read()
        except OSError:
            api_url = f"https://api.github.com/repos/{REPOSITORY}/contents/{path}?ref={REVISION}"
            request = Request(api_url, headers={"Accept": "application/vnd.github+json"})
            with urlopen(request, timeout=30) as response:
                raw = base64.b64decode(json.load(response)["content"])
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError(f"source hash mismatch for {path}")
    return raw


def fixture(directory):
    """Extract required parts, with explicitly modeled rack geometry and weights."""
    jobs = []
    selected = (
        ("EAT001", "Top"), ("EAT001", "Bottom"),
        ("pnp-test", "Top"), ("pnp-test", "Bottom"),
    )
    boards = {
        name: ET.fromstring(board_bytes(path, checksum, directory))
        for name, (path, checksum) in BOARDS.items()
    }
    for board, side in selected:
        placements = [
            p.attrib["part-id"] for p in boards[board].findall("./placements/placement")
            if p.get("side") == side and p.get("type") == "Place"
        ]
        if not placements:
            raise RuntimeError(f"no required placements in {board} {side}")
        jobs.append((f"{board}-{side}", sorted(set(placements)), len(placements)))
    parts = sorted({part for _, need, _ in jobs for part in need})
    # Give the connector slots 1 and 2. The shared 10 kΩ resistor can also
    # start at slot 1 or use a slot outside the connector's footprint.
    connector, = (part for part in parts if part.startswith("CONN-"))
    ids = {p: f"F{i+1:02}" for i, p in enumerate(parts)}
    anchor = 3
    feeders = []
    initial = []
    for part in parts:
        width = 2 if part == connector else 1
        position = 1 if part == connector else anchor
        if part != connector:
            anchor += 1
        starts = [1, position] if part == "0805-10K" else [position]
        locked = part == "R0805-1K"
        feeders.append(dict(
            id=ids[part], width=width, starts=starts, load=3 * width,
            unload=2 * width, locked=locked,
        ))
        initial.append(position if locked else 0)
    shift = {
        "schema": 1, "slots": anchor, "blocked": [anchor],
        "feeders": feeders, "initial": initial,
        "jobs": [{"id": job, "need": [ids[p] for p in need]} for job, need, _ in jobs],
    }
    source = {"part_to_feeder": ids, "placement_counts": {j: n for j, _, n in jobs}}
    return shift, source


def minimum_cost(shift):
    """Optimize all rack states including optional preloading and early unloading."""
    optimizer = Optimize()
    optimizer.set(timeout=30_000)
    parts = shift["feeders"]
    previous = shift["initial"]
    costs = []
    for number, job in enumerate(shift["jobs"]):
        positions = [Int(f"position_{number}_{i}") for i in range(len(parts))]
        for i, (feeder, start, before) in enumerate(zip(parts, positions, previous, strict=True)):
            width = feeder["width"]
            allowed = feeder["starts"] or range(1, shift["slots"] - width + 2)
            domain = [
                p for p in allowed
                if not any(p <= blocked < p + width for blocked in shift["blocked"])
            ]
            if not feeder["locked"] and feeder["id"] not in job["need"]:
                domain.append(0)
            optimizer.add(Or(*(start == candidate for candidate in domain)))
            if feeder["locked"]:
                optimizer.add(start == shift["initial"][i])
            for j in range(i):
                other = positions[j]
                optimizer.add(Or(
                    start == 0, other == 0,
                    start + width <= other, other + parts[j]["width"] <= start,
                ))
            costs.append(If(
                start == before, 0,
                If(before == 0, 0, feeder["unload"]) + If(start == 0, 0, feeder["load"]),
            ))
        previous = positions
    cost = Sum(costs)
    objective = optimizer.minimize(cost)
    result = optimizer.check()
    if result == unsat:
        return None
    if result != sat or str(objective.lower()) != str(objective.upper()):
        raise RuntimeError(f"Z3 did not prove the optimum: {result}")
    return optimizer.model().eval(cost).as_long()


def compare(executable, path, shift, repeats):
    timings = []
    started = time.perf_counter()
    expected = minimum_cost(shift)
    z3_ms = round((time.perf_counter() - started) * 1000, 3)
    code = 1 if expected is None else 0
    first_plan = None
    for _ in range(repeats):
        started = time.perf_counter()
        result = invoke(executable, code, "solve", path)
        timings.append((time.perf_counter() - started) * 1000)
        plan = json.loads(result.stdout)
        if expected is None:
            if plan.get("status") != "infeasible":
                raise RuntimeError("Z3 certified infeasibility")
        else:
            if plan["cost"] != expected or (first_plan is not None and first_plan != plan):
                raise RuntimeError(f"unexpected or non-deterministic result for {path}")
            replay(shift, plan)
            first_plan = plan
    baseline = None
    if expected is not None:
        greedy = json.loads(invoke(executable, 0, "greedy", path).stdout)
        replay(shift, greedy)
        baseline = greedy["cost"]
    return {
        "slots": shift["slots"], "feeders": len(shift["feeders"]), "jobs": len(shift["jobs"]),
        "optimal_cost": expected, "greedy_cost": baseline, "cli_repeats": repeats,
        "cli_median_ms": round(statistics.median(timings), 3),
        "cli_max_ms": round(max(timings), 3), "z3_single_solve_ms": z3_ms,
        "actions_per_job": [len(s["actions"]) for s in first_plan["steps"]] if first_plan else [],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", required=True, type=Path)
    parser.add_argument("--boards", type=Path, help="use the exact upstream XML files already downloaded")
    parser.add_argument("--scratch", type=Path)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    executable = args.exe.resolve(strict=True)
    report = {"platform": platform.platform(), "python": platform.python_version(),
              "z3": get_version_string(), "openpnp_revision": REVISION, "cases": {}}
    for filename in ("lookahead.json", "short-run.json", "conflict.json"):
        path = EXAMPLES / filename
        shift = json.loads(path.read_text(encoding="utf-8"))
        report["cases"][filename] = compare(executable, path, shift, 5)
    shift, source = fixture(args.boards)
    with TemporaryDirectory(prefix="feedershift-board-", dir=args.scratch) as directory:
        path = Path(directory) / "openpnp-shift.json"
        path.write_text(json.dumps(shift), encoding="utf-8")
        report["cases"]["openpnp"] = compare(executable, path, shift, 9)
        plan = Path(directory) / "plan.json"
        plan.write_text(invoke(executable, 0, "solve", path).stdout, encoding="utf-8")
        checked = json.loads(invoke(executable, 0, "verify", path, plan).stdout)
        if checked != {"cost": report["cases"]["openpnp"]["optimal_cost"]}:
            raise RuntimeError("the CLI verifier disagrees with the independent model")
        report["openpnp_plan"] = json.loads(plan.read_text(encoding="utf-8"))
        report["openpnp_sheet"] = invoke(executable, 0, "sheet", path, plan).stdout
        report["openpnp_input"] = shift
        report["openpnp_sources"] = source
    if args.report:
        args.report.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report["cases"], indent=2))


if __name__ == "__main__":
    main()
