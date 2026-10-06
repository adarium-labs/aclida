#!/usr/bin/env python3
"""Coverage gate: fail on non-exempted gnatcov violations.

Reads the XML report `gmake all-coverage` writes (``reports/coverage/xml``)
through the verification-report engine's own parser, so a violation masked by
an exempted region is not counted, exactly as the report renders it.

Without ``--files`` every measured source is checked. With ``--files``, only
the sources whose base name is listed (``aclida-cli-help.adb``,
``aclida_docgen-writer.adb``): the scope the ``coverage`` task of the feature
workflow is gated on, since the repository-wide count is not one feature's to
close. A listed name the report does not measure is an error, never a pass.

Run it through the report engine's environment (``--project`` keeps the
working directory)::

    uv run --project engine/report python tools/check_coverage.py
    uv run --project engine/report python tools/check_coverage.py \\
        --files aclida-cli-help.adb aclida-cli-help.ads

Exit status: 0 when no non-exempted violation is in scope, 1 otherwise, 2 when
the report or a listed file is missing.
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
    args = parser.parse_args()

    if not (args.xml_dir / "index.xml").is_file():
        print(
            f"check_coverage: no coverage report under {args.xml_dir} — run gmake all-coverage",
            file=sys.stderr,
        )
        return 2
    evidence = collect_coverage(args.xml_dir, Path.cwd())

    measured = {Path(f.path).name for f in evidence.files}
    scope = set(args.files) if args.files else measured
    unknown = sorted(scope - measured)
    if unknown:
        print(
            f"check_coverage: not measured by the coverage run: {', '.join(unknown)}",
            file=sys.stderr,
        )
        return 2

    per_file = Counter(
        Path(v.location.file).name
        for v in evidence.non_exempted_violations
        if Path(v.location.file).name in scope
    )
    for name, count in sorted(per_file.items()):
        print(f"{name}: {count} non-exempted violations")
    total = sum(per_file.values())
    if total:
        print(
            f"coverage gate: {total} non-exempted violations in {len(per_file)} of {len(scope)} files in scope "
            f"({evidence.level}); the itemized list is in reports/coverage/xml/<file>.xml"
        )
        return 1
    print(
        f"coverage gate: no non-exempted violation in {len(scope)} files ({evidence.level})"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
