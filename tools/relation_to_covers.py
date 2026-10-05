#!/usr/bin/env python3
"""Rewrite the legacy ``@relation(UID)`` test tags into ``--@covers <llr id>`` lines.

The trace chain's TEST layer reads one ``--@covers`` tag per test routine body
(``engine/requirements/docs/README.md``). The legacy suites cite StrictDoc
UIDs with ``@relation(...)`` in the comment above the routine, inside its body,
or in a suite banner. This tool maps every cited UID to the migrated LLR
statement ids (``meta.legacy`` in ``requirements/llr`` and
``requirements/backlog/llr``) and inserts, as the first line of each test
body, ``--@covers <ids>``:

* a routine with its own ``@relation`` tags cites every traced LLR id its
  UIDs became (a split UID cites all its parts: the mechanical rewrite cannot
  tell which part a test exercises, the review campaign can);
* a routine with no tag of its own inherits the nearest suite banner above it
  (an ``@relation`` line not attached to a routine), and says so on the next
  comment line;
* a routine whose UIDs all migrated to the backlog, or that has no tag and no
  banner, gets ``--@covers none: <reason>`` (``BACKLOG`` / ``TAG-GAP``), which
  the TEST layer treats as a boundary test; the summary counts them;
* a citation naming a UID that no statement migrates is left untouched and
  reported (``UNMAPPED``): the gate will show it as untraced.

Idempotent: a body that already carries a ``--@covers`` tag is skipped. Run it
through the requirements engine's environment (PyYAML)::

    uv run --project engine/requirements python tools/relation_to_covers.py            # dry run, summary
    uv run --project engine/requirements python tools/relation_to_covers.py --apply     # edit the sources
    uv run --project engine/requirements python tools/relation_to_covers.py --apply --report obj/analysis/covers_rewrite.md
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from collections import Counter, defaultdict
from dataclasses import dataclass, field
from pathlib import Path

import yaml

RELATION_RE = re.compile(r"@relation\(([^)]*)\)")
ROUTINE_RE = re.compile(r"^\s*procedure\s+(Test_\w+)\b", re.IGNORECASE)
COVERS_RE = re.compile(r"^\s*--\s*@covers\b")
BEGIN_RE = re.compile(r"^\s*begin\b", re.IGNORECASE)
HEADER_END_RE = re.compile(r"\bis\s*$", re.IGNORECASE)
TAG_WINDOW = 3  # lines above a routine that count as its own tag


@dataclass
class Body:
    """One test routine body, as the tracer located it."""

    name: str
    line: int  # 1-based line of `procedure Test_... is`
    uids: list[str] = field(default_factory=list)  # from the routine's own tags


@dataclass
class Plan:
    """What the rewrite would do to one file."""

    path: Path
    inserts: dict[int, list[str]] = field(default_factory=dict)  # after line -> comment lines
    stats: Counter[str] = field(default_factory=Counter)
    unmapped: list[tuple[int, str]] = field(default_factory=list)


def uids_in(text: str) -> list[str]:
    """Every UID cited by ``@relation(...)`` occurrences in `text`."""
    out: list[str] = []
    for group in RELATION_RE.findall(text):
        out.extend(tok for tok in re.split(r"[,\s]+", group.strip()) if tok)
    return out


def load_mapping(req_dir: Path) -> tuple[dict[str, list[str]], dict[str, list[str]]]:
    """Legacy UID -> traced LLR ids, and legacy UID -> backlog LLR ids."""
    traced: dict[str, list[str]] = defaultdict(list)
    backlog: dict[str, list[str]] = defaultdict(list)
    for target, directory in ((traced, req_dir / "llr"), (backlog, req_dir / "backlog" / "llr")):
        for path in sorted(directory.glob("*.yaml")):
            data = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
            for key, statement in (data.get("description") or {}).items():
                meta = (statement or {}).get("meta") or {}
                legacy = meta.get("legacy") or []
                legacy = [legacy] if isinstance(legacy, str) else legacy
                for uid in legacy:
                    target[str(uid)].append(f"{path.stem}.{key}")
    return traced, backlog


def bodies_from_inventory(inventory: Path, pattern: re.Pattern[str]) -> dict[str, list[Body]]:
    """Test routine bodies per source file, with the UIDs of their own tags."""
    data = json.loads(inventory.read_text(encoding="utf-8"))
    per_file: dict[str, list[Body]] = defaultdict(list)
    for package in data.get("packages", []):
        for sub in package.get("subprograms", []):
            if not sub.get("is_body") or sub.get("is_renaming"):
                continue
            if not re.match(r"^Test_\w+$", sub["name"]):
                continue
            params = sub.get("parameters", [])
            if len(params) != 1 or params[0]["mode"] != "in out":
                continue
            if pattern.fullmatch(params[0]["type"]) is None:
                continue
            uids = uids_in(sub.get("doc", {}).get("text", ""))
            for block in sub.get("body_comments", []):
                uids.extend(uids_in(block.get("text", "")))
            per_file[sub["location"]["file"]].append(
                Body(sub["name"], sub["location"]["line"], uids)
            )
    return per_file


def header_end(lines: list[str], start: int) -> int:
    """1-based line that closes the routine header opened at `start` (ends with `is`)."""
    for i in range(start - 1, min(start + 20, len(lines))):
        if HEADER_END_RE.search(lines[i].split("--", 1)[0]):
            return i + 1
    return start


def already_tagged(lines: list[str], end: int) -> bool:
    """Whether a ``--@covers`` sits in the declarative part right after the header."""
    for line in lines[end : min(end + 40, len(lines))]:
        if COVERS_RE.match(line):
            return True
        if BEGIN_RE.match(line):
            return False
    return False


def plan_file(
    root: Path,
    rel: str,
    bodies: list[Body],
    traced: dict[str, list[str]],
    backlog: dict[str, list[str]],
    untagged: str,
) -> Plan:
    """Decide the insertion for every body of one file."""
    path = root / rel
    lines = path.read_text(encoding="utf-8").splitlines()
    plan = Plan(path)
    routine_lines = {i + 1 for i, line in enumerate(lines) if ROUTINE_RE.match(line)}
    routine_tag_lines = {
        i + 1
        for i, line in enumerate(lines)
        if RELATION_RE.search(line) and any(0 < r - (i + 1) <= TAG_WINDOW for r in routine_lines)
    }
    banners = [
        (i + 1, uids_in(line))
        for i, line in enumerate(lines)
        if RELATION_RE.search(line) and (i + 1) not in routine_tag_lines
    ]
    body_starts = sorted(b.line for b in bodies)
    for body in bodies:
        end = header_end(lines, body.line)
        if already_tagged(lines, end):
            plan.stats["already"] += 1
            continue
        match = re.match(r"^(\s*)", lines[body.line - 1])
        indent = (match.group(1) if match else "") + "   "
        uids, note = list(body.uids), None
        if not uids:
            prev = max([s for s in body_starts if s < body.line], default=0)
            candidates = [(ln, u) for ln, u in banners if prev < ln < body.line and u]
            if not candidates:
                candidates = [(ln, u) for ln, u in banners if ln < body.line and u]
            if candidates:
                uids = candidates[-1][1]
                note = "covers inherited from the suite banner above; review"
        ids = sorted({i for u in uids for i in traced.get(u, [])})
        backlog_ids = sorted({i for u in uids for i in backlog.get(u, [])})
        unmapped = [u for u in uids if u not in traced and u not in backlog]
        for u in unmapped:
            plan.unmapped.append((body.line, u))
        if ids:
            plan.inserts[end] = [f"{indent}--@covers {' '.join(ids)}"] + (
                [f"{indent}--  ({note})"] if note else []
            )
            plan.stats["converted-inherited" if note else "converted"] += 1
        elif backlog_ids:
            plan.inserts[end] = [
                f"{indent}--@covers none: BACKLOG, verifies {' '.join(uids)} migrated to "
                f"{' '.join(backlog_ids)}"
            ]
            plan.stats["backlog-only"] += 1
        elif unmapped:
            plan.stats["unmapped-only"] += 1
        elif untagged == "none":
            plan.inserts[end] = [
                f"{indent}--@covers none: TAG-GAP, no requirement cited by the legacy test"
            ]
            plan.stats["tag-gap"] += 1
        else:
            plan.stats["left-untagged"] += 1
    return plan


def apply(plan: Plan) -> None:
    """Insert the planned lines, bottom-up so line numbers stay valid."""
    lines = plan.path.read_text(encoding="utf-8").splitlines()
    for after in sorted(plan.inserts, reverse=True):
        lines[after:after] = plan.inserts[after]
    plan.path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main(argv: list[str] | None = None) -> int:
    """CLI entry point."""
    parser = argparse.ArgumentParser(description=(__doc__ or "").split("\n\n")[0])
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parent.parent)
    parser.add_argument("--inventory", type=Path, default=None, help="test inventory JSON")
    parser.add_argument(
        "--pattern",
        default=r"^(AUnit\.Test_Cases\.Test_Case'Class|\w+_Test)$",
        help="formal type regex of a test routine (the chain's test_type_pattern)",
    )
    parser.add_argument("--untagged", choices=("none", "skip"), default="none")
    parser.add_argument("--apply", action="store_true", help="edit the sources (default: dry run)")
    parser.add_argument("--report", type=Path, help="write a Markdown summary here")
    args = parser.parse_args(argv)
    root = args.root
    inventory = args.inventory or root / "obj" / "analysis" / "test_inventory.json"
    traced, backlog = load_mapping(root / "requirements")
    per_file = bodies_from_inventory(inventory, re.compile(args.pattern))
    plans = [
        plan_file(root, rel, bodies, traced, backlog, args.untagged)
        for rel, bodies in sorted(per_file.items())
    ]
    totals: Counter[str] = Counter()
    for plan in plans:
        totals.update(plan.stats)
    unmapped = Counter(u for p in plans for _ln, u in p.unmapped)
    lines = [
        f"files: {len(plans)}  bodies: {sum(sum(p.stats.values()) for p in plans)}",
        "  " + ", ".join(f"{k}={v}" for k, v in sorted(totals.items())),
        f"unmapped UIDs ({len(unmapped)}): "
        + " ".join(f"{u}x{n}" for u, n in sorted(unmapped.items())),
    ]
    print("\n".join(lines))
    if args.apply:
        for plan in plans:
            if plan.inserts:
                apply(plan)
        print(f"applied to {sum(1 for p in plans if p.inserts)} files")
    if args.report:
        keys = sorted(totals)
        out = [
            "# @relation -> --@covers rewrite",
            "",
            "```",
            *lines,
            "```",
            "",
            "| File | " + " | ".join(keys) + " |",
            "|---|" + "---|" * len(keys),
        ]
        for plan in plans:
            out.append(
                f"| `{plan.path.relative_to(root)}` | "
                + " | ".join(str(plan.stats.get(k, 0)) for k in keys)
                + " |"
            )
        if unmapped:
            out += ["", "## Unmapped citations", ""] + [
                f"- {u} x{n}" for u, n in sorted(unmapped.items())
            ]
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text("\n".join(out) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
