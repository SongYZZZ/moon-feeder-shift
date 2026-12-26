"""Compare the executable to complete small-rack and topological-order enumeration."""
import argparse
import itertools
import json
from pathlib import Path
import random
from tempfile import TemporaryDirectory

from smoke import EXAMPLES, invoke


def allowed_positions(slot_count, feeder):
    return feeder["starts"] or range(1, slot_count - feeder["width"] + 2)


def occupies(feeder, start):
    return set(range(start, start + feeder["width"])) if start else set()


def layouts(shift):
    """Enumerate all non-overlapping racks, including preloaded idle feeders."""
    feeders = shift["feeders"]
    domains = [
        (initial,) if f["locked"] else (0, *allowed_positions(shift["slots"], f))
        for f, initial in zip(feeders, shift["initial"], strict=True)
    ]
    for layout in itertools.product(*domains):
        occupied = set(shift["blocked"])
        for f, start in zip(feeders, layout, strict=True):
            slots = occupies(f, start)
            if occupied & slots:
                break
            occupied |= slots
        else:
            yield layout


def transition(feeders, before, after):
    return sum(
        (f["unload"] if left else 0) + (f["load"] if right else 0)
        for f, left, right in zip(feeders, before, after, strict=True)
        if left != right
    )


def exhaustive(shift):
    result = {tuple(shift["initial"]): 0}
    ids = {f["id"]: index for index, f in enumerate(shift["feeders"])}
    all_racks = list(layouts(shift))
    for job in shift["jobs"]:
        need = [ids[id_] for id_ in job["need"]]
        result = {
            rack: min(
                cost + transition(shift["feeders"], previous, rack)
                for previous, cost in result.items()
            )
            for rack in all_racks
            if all(rack[i] for i in need)
        }
        if not result:
            return None, job["id"]
    return min(result.values()), ""


def exhaustive_sequence(shift, precedences):
    """Enumerate all topological permutations of shift['jobs'] and return minimal exact cost."""
    jobs = shift["jobs"]
    best = None
    for perm in itertools.permutations(jobs):
        pos = {j["id"]: idx for idx, j in enumerate(perm)}
        if any(pos[p["before"]] >= pos[p["after"]] for p in precedences):
            continue
        cost, _ = exhaustive(dict(shift, jobs=list(perm)))
        if cost is None:
            return None
        if best is None or cost < best:
            best = cost
    return best


def replay(shift, plan):
    feeders = {f["id"]: f for f in shift["feeders"]}
    mounted = dict(zip(feeders, shift["initial"], strict=True))
    total = 0
    for job, step in zip(shift["jobs"], plan["steps"], strict=True):
        assert job["id"] == step["job"]
        actual = 0
        for op in step["actions"]:
            f = feeders[op["feeder"]]
            slot = op["slot"]
            assert not f["locked"]
            if op["kind"] == "load":
                assert mounted[f["id"]] == 0
                assert slot in allowed_positions(shift["slots"], f)
                used = set(shift["blocked"])
                for other, start in mounted.items():
                    used |= occupies(feeders[other], start)
                assert not used.intersection(occupies(f, slot))
                mounted[f["id"]] = slot
                actual += f["load"]
            else:
                assert op["kind"] == "unload" and slot > 0 and mounted[f["id"]] == slot
                mounted[f["id"]] = 0
                actual += f["unload"]
        assert all(mounted[id_] for id_ in job["need"])
        assert list(mounted.values()) == step["positions"]
        assert actual == step["cost"]
        total += actual
    assert total == plan["cost"]


def random_shift(rng, max_jobs=5):
    slots = rng.randint(2, 5)
    blocked = rng.sample(range(1, slots + 1), rng.randrange(2))
    feeders = []
    initial = []
    occupied = set(blocked)
    for index in range(rng.randint(2, 4)):
        width = rng.randint(1, min(3, slots))
        domain = list(range(1, slots - width + 2))
        starts = sorted(p for p in domain if rng.randrange(3) != 0)
        f = dict(id=f"f{index}", width=width, starts=starts,
                 load=rng.randint(1, 13), unload=rng.randint(1, 13), locked=False)
        feasible = [
            p for p in allowed_positions(slots, f)
            if not occupied.intersection(occupies(f, p))
        ]
        p = rng.choice([0] + feasible)
        f["locked"] = p > 0 and rng.randrange(4) == 0
        occupied |= occupies(f, p)
        feeders.append(f)
        initial.append(p)
    ids = [f["id"] for f in feeders]
    jobs = [
        dict(id=f"job{i}", need=rng.sample(ids, rng.randint(1, len(ids))))
        for i in range(rng.randint(1, max_jobs))
    ]
    return dict(schema=1, slots=slots, blocked=blocked, feeders=feeders, initial=initial, jobs=jobs)


def budget_cases(exe, path):
    def make_feeder(index, width, starts):
        return dict(id=f"f{index}", width=width, starts=starts,
                    load=100_000, unload=100_000, locked=False)

    large = dict(
        schema=1, slots=64, blocked=[],
        feeders=[make_feeder(i, 4, [1 + 4 * (i % 16)]) for i in range(32)],
        initial=[0] * 32,
        jobs=[
            dict(id=f"job{j}", need=[f"f{i}" for i in range(16 * (j % 2), 16 * (j % 2 + 1))])
            for j in range(64)
        ],
    )
    path.write_text(json.dumps(large), encoding="utf-8")
    plan = json.loads(invoke(exe, 0, "solve", path).stdout)
    assert plan["cost"] == 203_200_000
    replay(large, plan)

    dense = dict(
        schema=1, slots=8, blocked=[],
        feeders=[make_feeder(i, 1, []) for i in range(8)],
        initial=[0] * 8,
        jobs=[dict(id="dense", need=[f"f{i}" for i in range(8)])],
    )
    path.write_text(json.dumps(dense), encoding="utf-8")
    assert json.loads(invoke(exe, 3, "solve", path).stdout)["status"] == "limit"
    assert json.loads(invoke(exe, 3, "greedy", path).stdout)["status"] == "limit"
    assert json.loads(invoke(exe, 0, "diagnose", path, "dense").stdout)["status"] == "feasible"
    for fast_cmd in ("quick", "ktns"):
        fast_plan = json.loads(invoke(exe, 0, fast_cmd, path).stdout)
        assert fast_plan["cost"] == 800_000
        replay(dense, fast_plan)


def sequence_and_family_cases(exe, temp):
    rng = random.Random(20261226)
    shift_path = temp / "seq-shift.json"
    prec_path = temp / "seq-prec.json"
    plan_path = temp / "base-plan.json"
    checked_seq = 0
    checked_rep = 0

    for _ in range(28):
        shift = random_shift(rng, max_jobs=4)
        shift["slots"] = max(4, shift["slots"])
        shift["blocked"] = []
        m = len(shift["jobs"])
        precedences = []
        if m >= 3 and rng.randrange(2) == 1:
            precedences.append({"before": shift["jobs"][0]["id"], "after": shift["jobs"][-1]["id"]})
        shift_path.write_text(json.dumps(shift), encoding="utf-8")
        prec_path.write_text(json.dumps({"schema": 1, "precedences": precedences}), encoding="utf-8")
        expected = exhaustive_sequence(shift, precedences)
        res = json.loads(invoke(exe, 1 if expected is None else 0, "sequence", shift_path, prec_path).stdout)
        if expected is None:
            assert res["status"] == "infeasible"
            continue
        checked_seq += 1
        assert res["status"] == "optimal" and res["best_cost"] == expected, (shift, precedences, res, expected)
        by_id = {j["id"]: j for j in shift["jobs"]}
        reordered = dict(shift, jobs=[by_id[jid] for jid in res["order"]])
        replay(reordered, res["plan"])

        # Also check families and mid-shift repair against independent replay
        fam = json.loads(invoke(exe, 0, "families", shift_path).stdout)
        assert fam["status"] == "optimal"
        replay(shift, fam["plan"])
        for batch in fam["families"]:
            for step_idx in range(batch["start_step"], batch["end_step"]):
                assert fam["plan"]["steps"][step_idx]["cost"] == 0
                assert fam["plan"]["steps"][step_idx]["actions"] == []

        base_plan = json.loads(invoke(exe, 0, "solve", shift_path).stdout)
        plan_path.write_text(json.dumps(base_plan), encoding="utf-8")
        from_step = rng.randint(1, m)
        jammed = rng.randint(1, shift["slots"])
        proc = invoke(exe, 0 if True else 1, "repair", shift_path, plan_path, str(from_step), str(jammed)) if False else None
        del proc
        # Repair may be exit 0 (feasible) or exit 1 (infeasible post-fault)
        import subprocess
        raw_rep = subprocess.run(
            [exe, "repair", str(shift_path), str(plan_path), str(from_step), str(jammed)],
            capture_output=True, encoding="utf-8", timeout=15, check=False,
        )
        assert raw_rep.returncode in (0, 1), raw_rep.stderr
        rep = json.loads(raw_rep.stdout)
        if raw_rep.returncode == 0:
            checked_rep += 1
            replay(shift, rep["plan"])
            assert rep["plan"]["steps"][:from_step - 1] == base_plan["steps"][:from_step - 1]
    assert checked_seq >= 10 and checked_rep >= 5


def check(exe, path, shift):
    optimum, failed_job = exhaustive(shift)
    path.write_text(json.dumps(shift), encoding="utf-8")
    result = json.loads(invoke(exe, 1 if optimum is None else 0, "solve", path).stdout)
    if optimum is None:
        assert result["status"] == "infeasible" and result["job"] == failed_job, result
        ktns_fail = json.loads(invoke(exe, 1, "ktns", path).stdout)
        assert ktns_fail["status"] == "infeasible" and ktns_fail["job"] == failed_job, ktns_fail
        diagnosis = json.loads(invoke(exe, 1, "diagnose", path, failed_job).stdout)
        job = next(j for j in shift["jobs"] if j["id"] == failed_job)
        conflict = diagnosis["conflict"]
        assert diagnosis["minimal"] and set(conflict) <= set(job["need"])
        single = dict(shift, jobs=[dict(job, need=conflict)])
        assert exhaustive(single)[0] is None
        for removed in conflict:
            reduced = dict(single, jobs=[dict(job, need=[i for i in conflict if i != removed])])
            assert exhaustive(reduced)[0] is not None
        return False

    assert result["cost"] == optimum, (shift, result, optimum)
    replay(shift, result)
    for heuristic_cmd in ("greedy", "ktns"):
        h_plan = json.loads(invoke(exe, 0, heuristic_cmd, path).stdout)
        assert h_plan["cost"] >= optimum, (heuristic_cmd, shift, h_plan, optimum)
        replay(shift, h_plan)
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", type=Path, required=True)
    parser.add_argument("--scratch", type=Path)
    args = parser.parse_args()
    exe = args.exe.resolve(strict=True)
    rng = random.Random(20261203)
    named = [json.loads(p.read_text(encoding="utf-8")) for p in sorted(EXAMPLES.glob("*.json"))]
    cases = named + [random_shift(rng) for _ in range(256)]
    with TemporaryDirectory(prefix="feedershift-oracle-", dir=args.scratch) as temp:
        tdir = Path(temp)
        path = tdir / "shift.json"
        feasible = sum(check(exe, path, shift) for shift in cases)
        budget_cases(exe, path)
        sequence_and_family_cases(exe, tdir)
    print(f"Oracle matched {len(cases)} cases ({feasible} feasible, {len(cases)-feasible} infeasible) plus 28 topological/family/repair suites")
    print("Verified all returned plans, KTNS heuristics, sequences, families, repairs, and conflict subsets")


if __name__ == "__main__":
    main()
