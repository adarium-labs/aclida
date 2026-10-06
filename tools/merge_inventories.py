#!/usr/bin/env python3
"""Merge several ``ada_tracer`` inventories into one document of the same shape.

The trace chain reads one code inventory and one test inventory, but Aclida is
a mono-repository of Alire crates, each loaded by the tracer from its own
context (``gmake code-inventory`` / ``gmake test-inventory`` run it once per
crate). This merges the per-crate documents: packages are concatenated and
sorted by name, library subprograms and checks are concatenated in input order,
``project`` lists the merged projects. Every input must carry the same
``schema_version`` and ``tool``; a mismatch is an error, never silently dropped.

Usage::

    tools/merge_inventories.py -o obj/analysis/code_inventory.json obj/analysis/code_*.json
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path


def merge(paths: list[Path]) -> dict[str, object]:
    """Return the merged document; raise ValueError on inconsistent inputs."""
    if not paths:
        raise ValueError("no inventory to merge")
    docs = [json.loads(p.read_text(encoding="utf-8")) for p in paths]
    versions = {d.get("schema_version") for d in docs}
    tools = {d.get("tool") for d in docs}
    if len(versions) != 1 or len(tools) != 1:
        raise ValueError(f"inconsistent inventories: schema_version {versions}, tool {tools}")
    packages = [p for d in docs for p in d.get("packages", [])]
    packages.sort(key=lambda p: str(p.get("name", "")))
    return {
        "schema_version": versions.pop(),
        "tool": tools.pop(),
        "project": ";".join(str(d.get("project", "<none>")) for d in docs),
        "packages": packages,
        "library_subprograms": [s for d in docs for s in d.get("library_subprograms", [])],
        "checks": [c for d in docs for c in d.get("checks", [])],
    }


def main(argv: list[str] | None = None) -> int:
    """CLI entry point."""
    parser = argparse.ArgumentParser(description=(__doc__ or "").split("\n\n")[0])
    parser.add_argument("inputs", nargs="+", type=Path, help="per-crate inventories")
    parser.add_argument("-o", "--output", type=Path, required=True, help="merged document")
    args = parser.parse_args(argv)
    try:
        merged = merge(args.inputs)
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
