#!/usr/bin/env python3
"""Coverage gate over the gnatcov XML report `gmake all-coverage` writes.

Reads the report through the verification-report engine's own parser, so a
violation masked by an exempted region is not counted, exactly as the report
renders it. The mode follows ``--files``:

* **Scoped** (``--files`` given) — the gate of the ``coverage`` workflow task:
  fail on any non-exempted violation in the listed sources (the feature's
  files); a listed name the report does not measure is an error, never a pass.
* **Unrestricted** (no ``--files``) — the gate of ``gmake report``, two checks:
  1. *Completeness.* Every ``.adb`` and ``.ads`` under each ``--library-root``
     must be measured. The roots are the covered crates' own ``src`` trees; the
     generated ``config/*_config.ads`` sits outside them and is exempt (it is
     machine-generated, not authored source), and ``--exclude`` is the explicit
     escape hatch for a genuinely uninstrumented pure spec. Today every unit of
     the six instrumented projects is annotated, so every root source is
     expected.
  2. *Ratchet* (against ``tools/coverage_baseline.json``). The overall
     fully-covered line percentage must not drop below the baseline, and no
     file's non-exempted violation count may grow. This enforces the documented
     95% coverage goal as a "target, ratchet-enforced": a feature need not close
     the existing debt, but it may not deepen it.

``--update-baseline`` rewrites the baseline from the report; it refuses to make
the baseline worse (lower percentage, higher per-file count) unless
``--allow-regressions`` explicitly resets it (``make coverage-baseline-update
RESET=1``).

Run it through the report engine's environment (``--project`` keeps the working
directory)::

    uv run --project engine/report python tools/check_coverage.py
    uv run --project engine/report python tools/check_coverage.py \\
        --files aclida-cli-help.adb aclida-cli-help.ads

Exit status: 0 when the check passes, 1 on a scoped violation or a ratchet
regression, 2 when the report is missing or incomplete, or a listed file is not
measured.
"""

from __future__ import annotations

import argparse
import json
import sys
from collections import Counter
from pathlib import Path

from vreport.gnatcov import collect_coverage
from vreport.model import FULLY_COVERED, NOT_COVERED, PARTIALLY_COVERED, TOTAL_LINES

BASELINE_SCHEMA = 1
DEFAULT_BASELINE = Path("tools/coverage_baseline.json")
# One hundredth of a percent: the percentage is rounded to two decimals, so
# anything smaller is float noise, not a real drop.
RATCHET_EPSILON = 0.005


def expected_inventory(roots: list[str], excludes: list[str]) -> dict[str, Path]:
    """The sources an unrestricted run must have measured: every root's Ada units."""
    expected: dict[str, Path] = {}
    for root in roots:
        root_path = Path(root)
        if not root_path.is_dir():
            raise SystemExit(f"check_coverage: library root does not exist: {root}")
        for path in sorted(root_path.rglob("*")):
            if path.suffix in (".adb", ".ads"):
                expected[path.name] = path
    for exclude in excludes:
        excluded = {
            name for name, path in expected.items() if name == exclude or str(path) == exclude
        }
        if not excluded:
            raise SystemExit(f"check_coverage: --exclude {exclude!r} matches no expected source")
        for name in excluded:
            del expected[name]
    return expected


def non_exempted_per_file(evidence) -> Counter[str]:
    """Non-exempted violations by source base name."""
    return Counter(Path(v.location.file).name for v in evidence.non_exempted_violations)


def coverage_stats(evidence, per_file: Counter[str]) -> dict:
    """The ratchet's facts: overall line percentage and per-file violation counts."""
    counts = evidence.counts
    total = counts.get(TOTAL_LINES, 0)
    fully = counts.get(FULLY_COVERED, 0)
    if not total:
        raise SystemExit(
            "check_coverage: the report has 0 lines of relevance — an empty report is not a pass"
        )
    return {
        "schema": BASELINE_SCHEMA,
        "level": evidence.level,
        "overall_percent": round(100.0 * fully / total, 2),
        "total_lines_of_relevance": total,
        "fully_covered": fully,
        "partially_covered": counts.get(PARTIALLY_COVERED, 0),
        "not_covered": counts.get(NOT_COVERED, 0),
        "violations": {name: count for name, count in sorted(per_file.items()) if count},
    }


def load_baseline(path: Path) -> dict:
    if not path.is_file():
        raise SystemExit(
            f"check_coverage: no coverage baseline at {path} — run gmake coverage-baseline-update"
        )
    return json.loads(path.read_text())


def ratchet_regressions(stats: dict, baseline: dict) -> list[str]:
    """Reasons the report is worse than the baseline (empty when it holds)."""
    problems: list[str] = []
    base_pct = baseline.get("overall_percent", 0.0)
    new_pct = stats["overall_percent"]
    if new_pct < base_pct - RATCHET_EPSILON:
        problems.append(
            f"overall coverage dropped: {new_pct:.2f}% < baseline {base_pct:.2f}% "
            f"(fully covered {stats['fully_covered']}/{stats['total_lines_of_relevance']})"
        )
    baseline_violations = baseline.get("violations", {})
    for name, count in sorted(stats["violations"].items()):
        base_count = baseline_violations.get(name, 0)
        if count > base_count:
            problems.append(
                f"{name}: non-exempted violations grew {base_count} -> {count}"
            )
    return problems


def update_baseline(stats: dict, path: Path, allow_regressions: bool) -> int:
    """Write the baseline, refusing regressions unless explicitly reset."""
    if path.is_file() and not allow_regressions:
        old = json.loads(path.read_text())
        problems = ratchet_regressions(stats, old)
        if problems:
            print(
                f"coverage baseline update refused: {path} would get worse",
                file=sys.stderr,
            )
            for problem in problems:
                print(f"  - {problem}", file=sys.stderr)
            print(
                "re-run with RESET=1 (or --allow-regressions) to reset the baseline "
                "explicitly, accepting the regression as the new floor",
                file=sys.stderr,
            )
            return 1
    path.write_text(json.dumps(stats, indent=2, sort_keys=False) + "\n")
    print(
        f"coverage baseline written: {path} — overall {stats['overall_percent']:.2f}% "
        f"fully covered, {len(stats['violations'])} files with non-exempted violations"
    )
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--xml-dir", type=Path, default=Path("reports/coverage/xml"))
    parser.add_argument(
        "--files",
        nargs="*",
        default=[],
        help="source base names in scope (default: all)",
    )
    parser.add_argument(
        "--library-root",
        action="append",
        default=[],
        metavar="DIR",
        help="library source root an unrestricted run must have measured (repeatable)",
    )
    parser.add_argument(
        "--exclude",
        action="append",
        default=[],
        metavar="NAME",
        help="expected source (base name or path) to exempt from the inventory (repeatable)",
    )
    parser.add_argument(
        "--baseline",
        type=Path,
        default=DEFAULT_BASELINE,
        help="ratchet baseline for the unrestricted run (default: tools/coverage_baseline.json)",
    )
    parser.add_argument(
        "--update-baseline",
        action="store_true",
        help="rewrite --baseline from this report (improvements only unless --allow-regressions)",
    )
    parser.add_argument(
        "--allow-regressions",
        action="store_true",
        help="with --update-baseline, reset even when the new baseline is worse",
    )
    args = parser.parse_args()

    if not (args.xml_dir / "index.xml").is_file():
        print(
            f"check_coverage: no coverage report under {args.xml_dir} — run gmake all-coverage",
            file=sys.stderr,
        )
        return 2
    evidence = collect_coverage(args.xml_dir, Path.cwd())

    measured = {Path(f.path).name for f in evidence.files}
    measured_paths = [Path(f.path) for f in evidence.files]
    if not measured:
        print(
            f"check_coverage: the report under {args.xml_dir} measured 0 source files "
            "— an empty report is not a pass",
            file=sys.stderr,
        )
        return 2

    scope = set(args.files) if args.files else measured
    unknown = sorted(scope - measured)
    if unknown:
        print(
            f"check_coverage: not measured by the coverage run: {', '.join(unknown)}",
            file=sys.stderr,
        )
        return 2

    per_file = non_exempted_per_file(evidence)
    stats = coverage_stats(evidence, per_file)

    if args.update_baseline:
        expected = expected_inventory(args.library_root, args.exclude)
        missing = sorted(set(expected) - measured)
        if missing:
            print(
                "check_coverage: refusing to baseline an incomplete report; not measured under "
                "the library roots: " + ", ".join(missing),
                file=sys.stderr,
            )
            return 2
        return update_baseline(stats, args.baseline, args.allow_regressions)

    if args.files:
        # Scoped feature gate: fail on any non-exempted violation in the listed files.
        scoped = Counter({name: count for name, count in per_file.items() if name in scope})
        total = sum(scoped.values())
        for name, count in sorted(scoped.items()):
            print(f"{name}: {count} non-exempted violations")
        if total:
            print(
                f"coverage gate: {total} non-exempted violations in {len(scoped)} of "
                f"{len(scope)} files in scope ({evidence.level}); the itemized list is in "
                "reports/coverage/xml/<file>.xml"
            )
            return 1
        print(
            f"coverage gate: no non-exempted violation in {len(scope)} files ({evidence.level})"
        )
        return 0

    # Unrestricted report gate: completeness, then the ratchet.
    expected = expected_inventory(args.library_root, args.exclude)
    missing = sorted(set(expected) - measured)
    if missing:
        print(
            "check_coverage: the report is missing expected measured sources under the "
            "library roots: " + ", ".join(missing),
            file=sys.stderr,
        )
        return 2
    extra = sorted(measured - set(expected))
    if extra:
        print(
            "check_coverage: note — measured but not part of the expected inventory "
            f"(generated/other): {', '.join(extra)}"
        )

    baseline = load_baseline(args.baseline)
    problems = ratchet_regressions(stats, baseline)
    if problems:
        print(f"coverage gate: ratchet regression against {args.baseline}:", file=sys.stderr)
        for problem in problems:
            print(f"  - {problem}", file=sys.stderr)
        return 1
    print(
        f"coverage gate: {len(expected)} expected sources all measured; overall "
        f"{stats['overall_percent']:.2f}% fully covered "
        f"({stats['fully_covered']}/{stats['total_lines_of_relevance']}) at or above the "
        f"baseline {baseline['overall_percent']:.2f}%; "
        f"{len(stats['violations'])} files hold non-exempted violations, none grown"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
