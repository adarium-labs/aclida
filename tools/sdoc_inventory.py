#!/usr/bin/env python3
"""Inventory the StrictDoc requirement corpus as structured records.

Reads every ``*.sdoc`` under the given directories and emits one record per
``[REQUIREMENT]`` block (document-level UIDs are not requirements and are
skipped). The records feed the requirements migration map and its
"zero lost, zero silently merged" check (``tools/migration_check.py``).

Usage::

    tools/sdoc_inventory.py docs/requirements                 # JSON records on stdout
    tools/sdoc_inventory.py docs/requirements --summary       # counts per file
    tools/sdoc_inventory.py docs/requirements --json out.json

Record fields: ``uid``, ``status`` (``Draft`` when absent, as the legacy
trace script assumed), ``priority``, ``title``, ``statement``, ``rationale``,
``comment``, ``parents`` (``RELATIONS`` of type ``Parent``), ``shall_count``
(case-insensitive ``shall`` in the statement), ``rfc_keywords`` (upper-case
MUST/SHOULD/MAY counts), ``file``, ``line`` and ``section`` (the enclosing
``[[SECTION]]`` titles, outermost first). Stdlib only.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from collections import Counter
from pathlib import Path

FIELD_RE = re.compile(r"^([A-Z_]+):(?:\s*(.*))?$")
SHALL_RE = re.compile(r"\bshall\b", re.IGNORECASE)
RFC_RE = re.compile(r"\b(MUST|SHOULD|MAY)\b")


def _multiline(lines: list[str], start: int) -> tuple[str, int]:
    """Collect a ``>>> ... <<<`` block starting after `start`; return (text, next)."""
    out: list[str] = []
    i = start
    while i < len(lines) and lines[i].rstrip() != "<<<":
        out.append(lines[i])
        i += 1
    return "\n".join(out).rstrip(), i + 1


def parse_file(path: Path, root: Path) -> list[dict[str, object]]:
    """Return the requirement records of one ``.sdoc`` file."""
    lines = path.read_text(encoding="utf-8").splitlines()
    records: list[dict[str, object]] = []
    sections: list[str] = []
    current: dict[str, object] | None = None
    pending_section_title = False
    i = 0
    while i < len(lines):
        line = lines[i]
        if line in ("[[SECTION]]", "[[/SECTION]]") or (line.startswith("[") and line.endswith("]")):
            # Any block boundary closes the requirement being read.
            if current is not None:
                records.append(current)
            current = None
        if line == "[[SECTION]]":
            pending_section_title = True
            i += 1
            continue
        if line == "[[/SECTION]]":
            if sections:
                sections.pop()
            i += 1
            continue
        if line.startswith("[") and line.endswith("]"):
            if line == "[REQUIREMENT]":
                current = {
                    "uid": None,
                    "status": "Draft",
                    "priority": None,
                    "title": None,
                    "statement": "",
                    "rationale": None,
                    "comment": None,
                    "parents": [],
                    "file": str(path.relative_to(root)),
                    "line": i + 1,
                    "section": list(sections),
                }
            i += 1
            continue
        m = FIELD_RE.match(line)
        if m:
            key, value = m.group(1), (m.group(2) or "").strip()
            if pending_section_title and key == "TITLE":
                sections.append(value)
                pending_section_title = False
                i += 1
                continue
            if current is None:
                i += 1
                continue
            if value == ">>>":
                text, i = _multiline(lines, i + 1)
                current[key.lower()] = text
                continue
            if key == "RELATIONS":
                i += 1
                rel_type = None
                while i < len(lines) and lines[i].startswith(("-", " ")):
                    rel = lines[i].strip()
                    if rel.startswith("- TYPE:"):
                        rel_type = rel.split(":", 1)[1].strip()
                    elif rel.startswith("VALUE:") and rel_type == "Parent":
                        parents = current["parents"]
                        assert isinstance(parents, list)
                        parents.append(rel.split(":", 1)[1].strip())
                    i += 1
                continue
            current[key.lower()] = value
        i += 1
    if current is not None:
        records.append(current)
    for rec in records:
        statement = str(rec.get("statement") or "")
        rec["shall_count"] = len(SHALL_RE.findall(statement))
        rec["rfc_keywords"] = dict(Counter(RFC_RE.findall(statement)))
    return [r for r in records if r.get("uid")]


def inventory(roots: list[Path]) -> list[dict[str, object]]:
    """Return the records of every ``.sdoc`` under `roots`, in path order."""
    out: list[dict[str, object]] = []
    for root in roots:
        base = root if root.is_dir() else root.parent
        files = sorted(root.rglob("*.sdoc")) if root.is_dir() else [root]
        for path in files:
            out.extend(parse_file(path, base))
    return out


def summary(records: list[dict[str, object]]) -> str:
    """Per-file counts plus corpus-wide status / priority / shall-count tallies."""
    per_file: Counter[str] = Counter(str(r["file"]) for r in records)
    status: Counter[str] = Counter(str(r["status"]) for r in records)
    priority: Counter[str] = Counter(str(r.get("priority")) for r in records)
    shall: Counter[str] = Counter(
        "0" if r["shall_count"] == 0 else "1" if r["shall_count"] == 1 else ">1" for r in records
    )
    with_parent = sum(1 for r in records if r["parents"])
    width = max((len(f) for f in per_file), default=10)
    out = [f"{f:<{width}}  {n}" for f, n in sorted(per_file.items())]
    out.append("")
    out.append(f"requirements: {len(records)}  with Parent relation: {with_parent}")
    out.append("status:   " + ", ".join(f"{k}={v}" for k, v in sorted(status.items())))
    out.append("priority: " + ", ".join(f"{k}={v}" for k, v in sorted(priority.items())))
    out.append("shall per statement: " + ", ".join(f"{k}: {v}" for k, v in sorted(shall.items())))
    dups = [u for u, n in Counter(str(r["uid"]) for r in records).items() if n > 1]
    if dups:
        out.append("DUPLICATE UIDs: " + ", ".join(sorted(dups)))
    return "\n".join(out)


def main(argv: list[str] | None = None) -> int:
    """CLI entry point."""
    parser = argparse.ArgumentParser(description=(__doc__ or "").split("\n\n")[0])
    parser.add_argument("paths", nargs="+", type=Path, help=".sdoc files or directories")
    parser.add_argument("--summary", action="store_true", help="print counts instead of records")
    parser.add_argument("--json", type=Path, help="write the records to this file")
    args = parser.parse_args(argv)
    records = inventory(args.paths)
    if args.json:
        args.json.write_text(json.dumps(records, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    if args.summary:
        print(summary(records))
    elif not args.json:
        json.dump(records, sys.stdout, indent=2, ensure_ascii=False)
        print()
    return 0


if __name__ == "__main__":
    sys.exit(main())
