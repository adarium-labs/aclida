#!/usr/bin/env python3
"""Merge several ``ada_tracer`` inventories into one document of the same shape.

The trace chain reads one code inventory and one test inventory, but Aclida is
a mono-repository of Alire crates, each loaded by the tracer from its own
context (``gmake code-inventory`` / ``gmake test-inventory`` run it once per
crate). This merges the per-crate documents: packages are concatenated and
sorted by name, library subprograms and checks are concatenated in input order,
``project`` lists the merged projects. Every input must carry the same
``schema_version`` and ``tool``; a mismatch is an error, never silently dropped.

``--owned-by DIR`` keeps only the entries whose source file lies under ``DIR``
(``libs/common`` for the common crate: its src/ and its generated config/). A crate's tracer run also reads
the sources of the libraries it compiles against (the style crate compiles
``libs/common/src``), so each run lists some files another run owns; keeping
the owner's entries only gives every source file one inventory entry, which the
trace engine requires (E-CHECK-DUPID).

Usage::

    tools/merge_inventories.py -o obj/analysis/code_inventory.json obj/analysis/code_*.json
    tools/merge_inventories.py --owned-by libs/common -o owned.json raw_code_common.json
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path


def _under(source: object, owner: str) -> bool:
    """Whether a source file path (as the tracer writes it) lies under `owner`."""
    return isinstance(source, str) and source.startswith(owner.rstrip("/") + "/")


def _package_file(package: dict[str, object]) -> object:
    """The file a package is declared in, or its body when only the body was seen."""
    return package.get("spec_file") or package.get("body_file")


def merge(paths: list[Path], owned_by: str | None = None) -> dict[str, object]:
    """Return the merged document; raise ValueError on inconsistent inputs."""
    if not paths:
        raise ValueError("no inventory to merge")
    docs = [json.loads(p.read_text(encoding="utf-8")) for p in paths]
    versions = {d.get("schema_version") for d in docs}
    tools = {d.get("tool") for d in docs}
    if len(versions) != 1 or len(tools) != 1:
        raise ValueError(f"inconsistent inventories: schema_version {versions}, tool {tools}")
    packages = [p for d in docs for p in d.get("packages", [])]
    subprograms = [s for d in docs for s in d.get("library_subprograms", [])]
    checks = [c for d in docs for c in d.get("checks", [])]
    if owned_by is not None:
        packages = [p for p in packages if _under(_package_file(p), owned_by)]
        subprograms = [s for s in subprograms if _under(s.get("location", {}).get("file"), owned_by)]
        checks = [c for c in checks if _under(c.get("location", {}).get("file"), owned_by)]
    packages.sort(key=lambda p: str(p.get("name", "")))
    return {
        "schema_version": versions.pop(),
        "tool": tools.pop(),
        "project": ";".join(str(d.get("project", "<none>")) for d in docs),
        "packages": packages,
        "library_subprograms": subprograms,
        "checks": checks,
    }


def main(argv: list[str] | None = None) -> int:
    """CLI entry point."""
    parser = argparse.ArgumentParser(description=(__doc__ or "").split("\n\n")[0])
    parser.add_argument("inputs", nargs="+", type=Path, help="per-crate inventories")
    parser.add_argument("-o", "--output", type=Path, required=True, help="merged document")
    parser.add_argument(
        "--owned-by",
        metavar="DIR",
        help="keep only the entries whose source file lies under DIR",
    )
    args = parser.parse_args(argv)
    try:
        merged = merge(args.inputs, args.owned_by)
    except (ValueError, OSError, json.JSONDecodeError) as exc:
        print(f"merge_inventories: {exc}", file=sys.stderr)
        return 1
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(merged, indent=1, ensure_ascii=True) + "\n", encoding="utf-8")
    packages = merged["packages"]
    checks = merged["checks"]
    assert isinstance(packages, list) and isinstance(checks, list)
    print(
        f"{args.output}: {len(packages)} packages, {len(checks)} checks "
        f"from {len(args.inputs)} inventories"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
