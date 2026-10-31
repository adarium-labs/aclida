#!/usr/bin/env python3
"""prove_stats.py - report the most expensive SPARK checks of a proof run.

Reads the per-unit `<unit>.spark` JSON files gnatprove writes next to its proof
report, and prints the checks that cost the most prover time and the checks that
needed the most prover steps. One line per check, so the output can be diffed
between two prover configurations.

Why the .spark files and not gnatprove.out: the text report lists totals and a
"most difficult proved checks" section, but it does not break time down per
check, and it does not cover the checks that were *not* proved -- the ones a
prover-order change is most likely to affect. The JSON has every attempt, its
result, its time and its steps.

Cost of one check = the sum of the times of its prover attempts at every level
of its check tree (a check split into transformations runs its provers once per
branch, and every branch costs wall time). An attempt stopped by the timeout
therefore contributes its timeout, which is what the run paid for it.

Both columns are the same kind of number, so they can be read together:
`seconds` is the SUM of every attempt's time, `steps` is the SUM of every
attempt's step count -- total work spent on the check, not the largest single
attempt. A check whose attempts stopped at 1 step each (a timeout) shows a
large number of seconds and a small number of steps, which is exactly what
happened: a prover that gives up early burns wall-clock time, not steps.

Usage:
  prove_stats.py [--top N] [--format text|csv] OBJDIR [OBJDIR...]
  prove_stats.py --summary [--expect-no-timeouts] OBJDIR [OBJDIR...]

  OBJDIR   a crate's proof directory (the one holding *.spark)

`--summary` prints the run accounting as `key=value` lines instead of a
ranking: entry counts of the `proof` and `flow` arrays by severity bucket,
attempt counts per prover, the most common attempt durations (the 10 s row is
always present, so an armed `--timeout` cannot hide), and the summed time and
steps of the unproved `proof` entries. Every table in
workflow/track3-proof-cache/prover-order.md is generated from it, so a number
there can always be re-derived from a kept .spark tree.

Exit codes: 0 report produced (including "the analysed units carry no check");
            1 no .spark found, so the crate was never analysed;
            2 invalid invocation.
"""

from __future__ import annotations

import argparse
import csv
import json
import sys
from pathlib import Path

#  Prover names gnatprove reports. `*_CE` variants are the counterexample
#  search that follows a failed attempt: it costs time too, and it fails for
#  the same reasons, so it is included.
PROVER_KEYS = ("cvc5", "z3", "altergo", "alt-ergo", "trivial", "cvc4")


def walk_attempts(node, out=None, depth=0):
    """Every prover attempt in a check tree, at any branch depth.

    The same tree is walked by the ranking (`attempts`) and by `--summary`, so
    a time or step total means the same thing in both.
    """
    out = [] if out is None else out
    if isinstance(node, dict):
        for prover, attempt in (node.get("proof_attempts") or {}).items():
            if isinstance(attempt, dict):
                out.append((depth, attempt_record(prover, attempt)))
        for branches in (node.get("transformations") or {}).values():
            for branch in branches or ():
                walk_attempts(branch, out, depth + 1)
    elif isinstance(node, list):
        for item in node:
            walk_attempts(item, out, depth)
    return out


def attempts(node, out):
    """Collect every prover attempt under a check tree, recursively."""
    if isinstance(node, dict):
        for prover, attempt in (node.get("proof_attempts") or {}).items():
            if isinstance(attempt, dict):
                out.append(attempt_record(prover, attempt))
        for branches in (node.get("transformations") or {}).values():
            for branch in branches or ():
                attempts(branch, out)
    elif isinstance(node, list):
        for item in node:
            attempts(item, out)
    return out


def attempt_record(prover, attempt):
    """One attempt: prover name, seconds, steps, first word of the result."""
    try:
        seconds = float(attempt.get("time") or 0)
    except (TypeError, ValueError):
        seconds = 0.0
    try:
        steps = int(attempt.get("steps") or 0)
    except (TypeError, ValueError):
        steps = 0
    result = str(attempt.get("result") or "").split("\n", 1)[0].strip()
    return {"prover": prover, "seconds": seconds, "steps": steps, "result": result}


def is_counterexample(prover: str) -> bool:
    return prover.endswith("_CE")


def load_unit(path: Path):
    """The checks of one .spark file, as dicts. Unreadable files are skipped."""
    try:
        data = json.loads(path.read_text(encoding="utf-8", errors="replace"))
    except (OSError, ValueError):
        return []
    entities = {
        str(key).strip(): (value.get("name") if isinstance(value, dict) else None)
        for key, value in (data.get("entities") or {}).items()
    }
    checks = []
    for proof in data.get("proof") or ():
        if not isinstance(proof, dict):
            continue
        tries = attempts(proof.get("check_tree"), [])
        #  A "Trivial" attempt is gnatprove's own simplification, not a prover
        #  run: it has no time and must not compete with the real ones.
        spent = sum(t["seconds"] for t in tries)
        #  Total, not maximum: the time column is a total too, so the two are
        #  comparable, and `max attempt steps` would hide a check split into
        #  many moderately expensive branches.
        steps = sum(t["steps"] for t in tries)
        slowest = max(tries, key=lambda t: t["seconds"], default=None)
        checks.append(
            {
                "file": proof.get("check_file") or proof.get("file") or "?",
                "line": proof.get("check_line") or proof.get("line") or 0,
                "column": proof.get("check_col") or proof.get("col") or 0,
                "rule": proof.get("rule") or "?",
                "severity": proof.get("severity") or "?",
                "how_proved": proof.get("how_proved") or "?",
                "entity": entities.get(str(proof.get("entity"))) or "",
                "seconds": spent,
                "steps": steps,
                "slowest": (slowest or {}).get("prover", ""),
                "attempts": len(tries),
            }
        )
    return checks


def collect(objdirs):
    """Every check under the given proof directories.

    Returns (checks, units). `units` is how many .spark files were found: a
    crate whose bodies are all SPARK_Mode Off has .spark files but no check in
    them, which is an answer ("nothing to report"), while a directory with no
    .spark at all means the crate was never analysed.
    """
    checks = []
    units = 0
    for objdir in objdirs:
        path = Path(objdir)
        if not path.is_dir():
            print(f"prove_stats: not a directory: {objdir}", file=sys.stderr)
            return None
        for spark in sorted(path.glob("*.spark")):
            units += 1
            checks.extend(load_unit(spark))
    return checks, units


def short_entity(name):
    """The tail of a qualified Ada name: enough to tell two owners apart."""
    if not name:
        return ""
    tail = name.rsplit(".", 1)[-1]
    return f" [{tail}]"


def describe(check):
    where = f'{check["file"]}:{check["line"]}:{check["column"]}'
    return (
        f'{where:<46} {check["rule"]:<23} {check["severity"]:<7} '
        f'{check["how_proved"]:<6} {check["seconds"]:8.2f}s {check["steps"]:>8} '
        f'{check["slowest"]}{short_entity(check["entity"])}'
    )


def report(checks, units, top, fmt):
    if units == 0:
        print("prove_stats: no .spark file found — the crate was not analysed",
              file=sys.stderr)
        return 1
    if not checks:
        print(f"0 check(s): nothing to rank (the {units} unit(s) analysed carry no check)")
        return 0

    by_time = sorted(checks, key=lambda c: (-c["seconds"], -c["steps"]))[:top]
    by_steps = sorted(checks, key=lambda c: (-c["steps"], -c["seconds"]))[:top]

    total_time = sum(c["seconds"] for c in checks)
    #  In .spark a check carries `severity: info` when it was discharged and the
    #  severity it would have if it failed (`medium`, `low`, ...) when it was
    #  not; `how_proved` says by what. Both are needed: a `trivial` check was
    #  proved by gnatprove without a prover, a `prover` check may still have
    #  failed at every attempt.
    proved = sum(1 for c in checks if c["severity"] == "info")
    unproved = len(checks) - proved

    if fmt == "csv":
        writer = csv.writer(sys.stdout)
        writer.writerow(["rank", "by", "file", "line", "column", "rule", "severity",
                         "how_proved", "seconds", "steps", "slowest", "entity"])
        for rank, check in enumerate(by_time, 1):
            writer.writerow([rank, "time", check["file"], check["line"], check["column"],
                             check["rule"], check["severity"], check["how_proved"],
                             f'{check["seconds"]:.3f}', check["steps"],
                             check["slowest"], check["entity"]])
        for rank, check in enumerate(by_steps, 1):
            writer.writerow([rank, "steps", check["file"], check["line"], check["column"],
                             check["rule"], check["severity"], check["how_proved"],
                             f'{check["seconds"]:.3f}', check["steps"],
                             check["slowest"], check["entity"]])
        return 0

    print(f'{len(checks)} check(s): {proved} proved, {unproved} unproved, '
          f'{total_time:.1f}s of prover time')
    print()
    header = (f'{"check":<46} {"rule":<23} {"severity":<7} {"proved":<6} '
              f'{"time":>9} {"steps":>8} slowest')
    print(f"Most expensive checks (top {len(by_time)})")
    print(header)
    for check in by_time:
        print(describe(check))
    print()
    print(f"Most prover steps (top {len(by_steps)})")
    print(header)
    for check in by_steps:
        print(describe(check))
    return 0


def summary_lines(objdirs):
    """The accounting of a proof run, one `key=value` per line.

    Every filter is named, because the same run yields very different totals
    depending on what is counted: the `proof` array is one entry per check a
    prover attempted, the `flow` array one entry per flow check (and it is
    where `Always_Terminates` lives); `info` means the check was discharged,
    anything else is the severity it would have if it failed. Attempts are
    counted per prover, per check-tree branch, so a prover that tried twice on
    a split check counts twice.
    """
    proof = {"info": 0}
    flow = {"info": 0}
    per_prover = {}
    timeouts = {}           # (prover, seconds) -> count, for result Timeout
    unproved = {"entries": 0, "seconds": 0.0, "steps": 0, "attempts": 0}
    units = 0
    durations = {}

    for objdir in objdirs:
        path = Path(objdir)
        if not path.is_dir():
            print(f"prove_stats: not a directory: {objdir}", file=sys.stderr)
            return None
        for spark in sorted(path.glob("*.spark")):
            units += 1
            try:
                data = json.loads(spark.read_text(encoding="utf-8", errors="replace"))
            except (OSError, ValueError):
                continue
            for check in data.get("proof") or ():
                if not isinstance(check, dict):
                    continue
                severity = check.get("severity") or "?"
                proof[severity] = proof.get(severity, 0) + 1
                tries = walk_attempts(check.get("check_tree"))
                for _, attempt in tries:
                    per_prover[attempt["prover"]] = per_prover.get(attempt["prover"], 0) + 1
                    key = round(attempt["seconds"], 3)
                    durations[key] = durations.get(key, 0) + 1
                    if attempt["result"].startswith("Timeout"):
                        tk = (attempt["prover"], round(attempt["seconds"], 3))
                        timeouts[tk] = timeouts.get(tk, 0) + 1
                if severity != "info":
                    unproved["entries"] += 1
                    unproved["attempts"] += len(tries)
                    unproved["seconds"] += sum(a["seconds"] for _, a in tries)
                    unproved["steps"] += sum(a["steps"] for _, a in tries)
            for check in data.get("flow") or ():
                if not isinstance(check, dict):
                    continue
                severity = check.get("severity") or "?"
                flow[severity] = flow.get(severity, 0) + 1

    lines = [
        f"units={units}",
        f"proof_entries={sum(proof.values())}",
        f"proof_info={proof.get('info', 0)}",
        f"proof_not_info={sum(v for k, v in proof.items() if k != 'info')}",
        f"flow_entries={sum(flow.values())}",
        f"flow_info={flow.get('info', 0)}",
        f"flow_not_info={sum(v for k, v in flow.items() if k != 'info')}",
        "undischarged_entries=%d" % (
            sum(v for k, v in proof.items() if k != "info")
            + sum(v for k, v in flow.items() if k != "info")
        ),
    ]
    for severity in sorted(k for k in set(proof) | set(flow) if k != "info"):
        lines.append(
            f"severity_{severity}=proof:{proof.get(severity, 0)}"
            f",flow:{flow.get(severity, 0)}"
        )
    for prover in sorted(per_prover):
        lines.append(f"attempts_{prover}={per_prover[prover]}")
    #  Every timed-out attempt, by prover and duration. This is the evidence of
    #  which budget was in force: `--timeout=0` leaves no attempt with a
    #  `Timeout` result, whatever duration a level-derived default would have
    #  produced, and a plain `--steps` does NOT remove the timeout -- gnatprove
    #  then stops attempts on whichever limit comes first.
    for key in sorted(timeouts, key=lambda k: (k[1], k[0])):
        lines.append(f"timeout_attempts_{key[0]}_{key[1]}s={timeouts[key]}")
    lines.append(f"timeout_attempts_total={sum(timeouts.values())}")
    #  The most common attempt durations, so a spike is visible even when it is
    #  not a timeout (a prover that gives up immediately, for instance).
    for seconds in sorted((k for k, v in durations.items() if v >= 3),
                          key=lambda k: -durations[k])[:3]:
        lines.append(f"attempts_at_{seconds}s={durations[seconds]}")
    lines.append(f"unproved_proof_entries={unproved['entries']}")
    lines.append(f"unproved_proof_attempts={unproved['attempts']}")
    lines.append(f"unproved_proof_seconds={unproved['seconds']:.2f}")
    lines.append(f"unproved_proof_steps={unproved['steps']}")
    return lines


def reconcile(objdirs, capture):
    """Match the capture's unproved diagnostics against the .spark entries.

    Both sides are keyed by (file, line): a diagnostic's position is the
    reported check string, which is what `check_file`/`check_line` hold. The
    two sets are equal only if every undischarged entry produces exactly one
    diagnostic; the difference is what makes the count columns of a table
    disagree, and it is printed per file so the reason is visible.
    """
    import re

    entries = {}
    for objdir in objdirs:
        for spark in sorted(Path(objdir).glob("*.spark")):
            try:
                data = json.loads(spark.read_text(encoding="utf-8", errors="replace"))
            except (OSError, ValueError):
                continue
            for check in data.get("proof") or ():
                if isinstance(check, dict) and check.get("severity") != "info":
                    key = (check.get("check_file"), check.get("check_line"))
                    entries[key] = entries.get(key, 0) + 1
            #  `flow` holds the checks proof never sees: `Always_Terminates`
            #  (SUBPROGRAM_TERMINATION) and the flow errors. It has no
            #  `check_file`/`check_line`, only `file`/`line`.
            for check in data.get("flow") or ():
                if isinstance(check, dict) and check.get("severity") not in ("info", "warning"):
                    key = (check.get("file"), check.get("line"))
                    entries[key] = entries.get(key, 0) + 1
    diagnostics = {}
    pattern = re.compile(
        r"^(?:.*/)?([^/:]+\.ad[bs]):(\d+):\d+: (?:high|medium|low): "
    )
    try:
        lines = Path(capture).read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError as error:
        print(f"prove_stats: cannot read {capture}: {error}", file=sys.stderr)
        return None
    for line in lines:
        match = pattern.match(line)
        if match:
            key = (match.group(1), int(match.group(2)))
            diagnostics[key] = diagnostics.get(key, 0) + 1

    out = [
        "reconcile_unproved_entries=%d" % sum(entries.values()),
        "reconcile_diagnostics=%d" % sum(diagnostics.values()),
        "reconcile_identical=%d" % (1 if entries == diagnostics else 0),
    ]
    for key in sorted(set(entries) | set(diagnostics)):
        if entries.get(key, 0) != diagnostics.get(key, 0):
            out.append(
                "reconcile_diff=%s:%s entries=%d diagnostics=%d"
                % (key[0], key[1], entries.get(key, 0), diagnostics.get(key, 0))
            )
    return out


def main(argv=None):
    parser = argparse.ArgumentParser(
        description="Most expensive SPARK checks of a gnatprove run.",
        epilog="Reads the *.spark JSON files gnatprove writes next to its report.",
    )
    parser.add_argument("objdirs", nargs="+", metavar="OBJDIR",
                        help="a crate's proof directory (holding *.spark)")
    parser.add_argument("--top", type=int, default=10,
                        help="how many checks to list (default: 10)")
    parser.add_argument("--format", choices=("text", "csv"), default="text",
                        help="output format (default: text)")
    parser.add_argument("--summary", action="store_true",
                        help="print the run accounting (key=value) instead of a ranking")
    parser.add_argument("--expect-no-timeouts", action="store_true",
                        help="with --summary: exit 1 if any attempt was stopped by a"
                             " timeout (a step-budget-only configuration must have none)")
    parser.add_argument("--reconcile", metavar="CAPTURE",
                        help="match a prove.sh capture's unproved diagnostics against"
                             " the .spark entries, per file and line")
    args = parser.parse_args(argv)
    if args.top < 1:
        parser.error("--top must be at least 1")

    if args.reconcile:
        lines = reconcile(args.objdirs, args.reconcile)
        if lines is None:
            return 2
        print("\n".join(lines))
        return 0

    if args.summary:
        lines = summary_lines(args.objdirs)
        if lines is None:
            return 2
        print("\n".join(lines))
        if args.expect_no_timeouts:
            #  The gate: a configuration that means to run on a step budget
            #  only must leave no attempt stopped by a wall clock, whatever
            #  duration a level-derived default would have used. A non-zero
            #  exit makes the claim in the documentation checkable.
            total = 0
            for line in lines:
                if line.startswith("timeout_attempts_total="):
                    total = int(line.split("=", 1)[1])
            if total:
                print(f"prove_stats: {total} attempt(s) stopped by a timeout — "
                      "the configuration still has a wall-clock budget",
                      file=sys.stderr)
                return 1
        return 0

    collected = collect(args.objdirs)
    if collected is None:
        return 2
    checks, units = collected
    return report(checks, units, args.top, args.format)


if __name__ == "__main__":
    sys.exit(main())
