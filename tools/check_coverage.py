#!/usr/bin/env python3
"""Coverage gate: fail on non-exempted gnatcov violations.

Reads the XML report `gmake all-coverage` writes (``reports/coverage/xml``)
through the verification-report engine's own parser, so a violation masked by
an exempted region is not counted, exactly as the report renders it.

The mode follows ``--files``:

* **Scoped** (``--files`` given) — the gate of the ``coverage`` workflow task:
fail on any non-exempted violation in the listed sources (the feature's files);
a listed name the report does not measure is an error, never a pass.
* **Unrestricted** (no ``--files``) — the gate of ``gmake report``: fail when the
evidence is *incomplete*, i.e. the report measured zero files, or measured no
source under a ``--library-root`` (the coverage crates' own ``src`` trees,
passed by the ``Makefile``). The repository-wide violation count is not one
feature's to close, so it is rendered in the verification report for human
review, not failed here.

Run it through the report engine's environment (``--project`` keeps the
working directory)::

    uv run --project engine/report python tools/check_coverage.py
    uv run --project engine/report python tools/check_coverage.py \\
        --files aclida-cli-help.adb aclida-cli-help.ads

Exit status: 0 when the check passes, 1 on a scoped non-exempted violation, 2
when the report is missing, empty, missing a covered library, or a listed file
is not measured.
"""

from __future__ import annotations

import argparse
import sys
from collections import Counter
from pathlib import Path

from vreport.gnatcov import collect_coverage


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

    if not args.files:
        missing = []
        for root in args.library_root:
            root_path = Path(root)
            if not any(root_path in p.parents for p in measured_paths):
                missing.append(root)
        if missing:
            print(
                "check_coverage: the report measured no source under: " + ", ".join(missing),
                file=sys.stderr,
            )
            return 2

    per_file = Counter(
        Path(v.location.file).name
        for v in evidence.non_exempted_violations
        if Path(v.location.file).name in scope
    )
    total = sum(per_file.values())

    if not args.files:
        # Unrestricted: the report is complete. The violation count is evidence
        # the report renders for human review, not this gate's verdict.
        print(
            f"coverage gate: evidence complete — {len(measured)} source files measured, "
            f"all {len(args.library_root)} library roots present ({evidence.level})"
        )
        if total:
            print(
                f"coverage gate: {total} non-exempted violations in {len(per_file)} files "
                "are rendered by the report for human review (repository-wide count)"
            )
        return 0

    for name, count in sorted(per_file.items()):
        print(f"{name}: {count} non-exempted violations")
    if total:
        print(
            f"coverage gate: {total} non-exempted violations in {len(per_file)} of "
            f"{len(scope)} files in scope ({evidence.level}); the itemized list is in "
            "reports/coverage/xml/<file>.xml"
        )
        return 1
    print(
        f"coverage gate: no non-exempted violation in {len(scope)} files ({evidence.level})"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
