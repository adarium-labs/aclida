#!/usr/bin/env python3
"""Check the StrictDoc -> EARS YAML migration and render its map.

Every legacy requirement UID (``docs/requirements/**/*.sdoc``, read through
``tools/sdoc_inventory.py``) must end up either in the ``meta.legacy`` list of
one or more migrated statements (``requirements/hlr/*.yaml``,
``requirements/llr/*.yaml``) or in ``requirements/legacy_dispositions.yaml``
(absorbed into the CONOPS, covered by another requirement, retired). Anything
else is lost. A statement carrying several legacy UIDs is a merge, a legacy
UID carried by several statements is a split; both must say why
(``meta.decision``). A statement with no legacy UID must declare
``meta.origin: synthesized`` and a decision. Every statement carries a
``meta.status`` (implemented / approved / draft / retired; a retired statement
needs a ``meta.decision``) and a ``meta.priority``
(must / should / could / wont).

Run it through the requirements engine's environment, which provides PyYAML
(``--project`` keeps the working directory; ``--directory`` would not)::

    uv run --project engine/requirements python tools/migration_check.py
    uv run --project engine/requirements python tools/migration_check.py \\
        --files 02-functional/cli/exit-codes.sdoc        # one batch's legacy files
    uv run --project engine/requirements python tools/migration_check.py \\
        --map docs/requirements-migration-map.md          # also render the map

Exit status: 0 when no violation, 1 otherwise. ``--files`` restricts the LOST
check to the legacy files whose path contains one of the given substrings;
every other check always runs over the whole YAML corpus.
"""

from __future__ import annotations

import argparse
import sys
from collections import Counter, defaultdict
from dataclasses import dataclass, field
from pathlib import Path

import yaml

sys.path.insert(0, str(Path(__file__).resolve().parent))
from sdoc_inventory import inventory  # noqa: E402

STATUSES = ("implemented", "approved", "draft", "retired")
PRIORITIES = ("must", "should", "could", "wont")
DISPOSITIONS = ("absorbed", "covered_by", "retired")


@dataclass
class Statement:
    """One migrated statement and the migration facts it carries."""

    sid: str
    level: str  # hlr / llr
    file: str
    legacy: list[str]
    status: str | None
    priority: str | None
    decision: str | None
    origin: str | None
    status_note: str | None


@dataclass
class Result:
    """Everything the checks and the map need."""

    legacy: dict[str, dict[str, object]]
    statements: list[Statement]
    dispositions: list[dict[str, object]]
    targets: dict[str, list[str]] = field(default_factory=lambda: defaultdict(list))
    violations: list[str] = field(default_factory=list)


def _as_list(value: object) -> list[str]:
    if value is None:
        return []
    if isinstance(value, str):
        return [value]
    if isinstance(value, list):
        return [str(v) for v in value]
    return [str(value)]


def load_statements(req_dir: Path) -> list[Statement]:
    """Read every statement of the HLR and LLR containers."""
    out: list[Statement] = []
    containers = [
        ("hlr", req_dir / "hlr"),
        ("llr", req_dir / "llr"),
        # Audited approved/draft statements: validated like the rest, outside the
        # trace chain (nothing implements them yet).
        ("hlr", req_dir / "backlog" / "hlr"),
        ("llr", req_dir / "backlog" / "llr"),
    ]
    for level, directory in containers:
        for path in sorted(directory.glob("*.yaml")):
            data = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
            description = data.get("description")
            if not isinstance(description, dict):
                continue
            for key, statement in description.items():
                meta = statement.get("meta") if isinstance(statement, dict) else None
                meta = meta if isinstance(meta, dict) else {}
                out.append(
                    Statement(
                        sid=f"{path.stem}.{key}",
                        level=level,
                        file=str(path.relative_to(req_dir.parent)),
                        legacy=_as_list(meta.get("legacy")),
                        status=meta.get("status"),
                        priority=meta.get("priority"),
                        decision=meta.get("decision"),
                        origin=meta.get("origin"),
                        status_note=meta.get("status_note"),
                    )
                )
    return out


def load_dispositions(path: Path) -> list[dict[str, object]]:
    """Read the legacy UIDs that migrate to no statement, with their reasons."""
    if not path.exists():
        return []
    data = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
    entries = data.get("dispositions") if isinstance(data, dict) else None
    return [e for e in (entries or []) if isinstance(e, dict)]


def check(root: Path, files: list[str]) -> Result:
    """Run every check; return the facts and the violations found."""
    legacy = {str(r["uid"]): r for r in inventory([root / "docs" / "requirements"])}
    statements = load_statements(root / "requirements")
    dispositions = load_dispositions(root / "requirements" / "legacy_dispositions.yaml")
    res = Result(legacy, statements, dispositions)
    bad = res.violations
    by_sid = {s.sid: s for s in statements}

    for st in statements:
        for uid in st.legacy:
            res.targets[uid].append(st.sid)
            if uid not in legacy:
                bad.append(f"UNKNOWN-LEGACY {st.sid}: meta.legacy names {uid!r}, not a legacy UID")
        if len(st.legacy) > 1 and not st.decision:
            bad.append(f"SILENT-MERGE {st.sid}: carries {len(st.legacy)} legacy UIDs, no decision")
        if not st.legacy:
            if st.origin != "synthesized":
                bad.append(f"UNTRACKED {st.sid}: no meta.legacy and not origin: synthesized")
            elif not st.decision:
                bad.append(f"UNTRACKED {st.sid}: synthesized without a decision")
        if st.status is None:
            bad.append(f"MISSING-STATUS {st.sid}")
        elif st.status not in STATUSES:
            bad.append(f"BAD-STATUS {st.sid}: {st.status!r} not in {STATUSES}")
        elif st.status == "retired" and not st.decision:
            bad.append(f"RETIRED-NO-DECISION {st.sid}: retired without meta.decision")
        if st.priority is None:
            bad.append(f"MISSING-PRIORITY {st.sid}")
        elif st.priority not in PRIORITIES:
            bad.append(f"BAD-PRIORITY {st.sid}: {st.priority!r} not in {PRIORITIES}")

    for uid, sids in res.targets.items():
        if len(sids) > 1:
            undecided = [s for s in sids if not by_sid[s].decision]
            if undecided:
                bad.append(f"SILENT-SPLIT {uid}: -> {', '.join(sids)}; no decision on {undecided}")

    disposed: dict[str, dict[str, object]] = {}
    for entry in dispositions:
        uid = str(entry.get("uid"))
        kind = entry.get("disposition")
        if uid not in legacy:
            bad.append(f"DISPOSITION-UNKNOWN {uid}: not a legacy UID")
        if kind not in DISPOSITIONS:
            bad.append(f"DISPOSITION-BAD {uid}: {kind!r} not in {DISPOSITIONS}")
        if not entry.get("target") or not entry.get("reason"):
            bad.append(f"DISPOSITION-INCOMPLETE {uid}: needs target and reason")
        if uid in res.targets:
            bad.append(f"DISPOSITION-CONFLICT {uid}: disposed and migrated ({res.targets[uid]})")
        disposed[uid] = entry

    for uid, rec in legacy.items():
        if files and not any(f in str(rec["file"]) for f in files):
            continue
        if uid not in res.targets and uid not in disposed:
            bad.append(f"LOST {uid} ({rec['file']}:{rec['line']})")
    return res


def summary(res: Result, files: list[str]) -> str:
    """Counts for the gate report."""
    by_sid = {s.sid: s for s in res.statements}
    in_scope = [
        u for u, r in res.legacy.items() if not files or any(f in str(r["file"]) for f in files)
    ]
    disposed = {str(e.get("uid")) for e in res.dispositions}
    one = split = merged_into = lost = 0
    for uid in in_scope:
        sids = res.targets.get(uid, [])
        if not sids:
            lost += uid not in disposed
        elif len(sids) > 1:
            split += 1
        elif len(by_sid[sids[0]].legacy) > 1:
            merged_into += 1
        else:
            one += 1
    status = Counter(str(s.status) for s in res.statements)
    levels = Counter(s.level for s in res.statements)
    transitions: Counter[str] = Counter()
    for st in res.statements:
        for uid in st.legacy:
            rec = res.legacy.get(uid)
            if rec is not None:
                transitions[f"{rec['status']} -> {st.status}"] += 1
    undetermined = [
        s.sid
        for s in res.statements
        if s.status_note and "undetermined" in str(s.status_note).lower()
    ]
    lines = [
        f"legacy in scope: {len(in_scope)}  1:1 {one}  split {split}  merged {merged_into}  "
        f"disposed {sum(1 for u in in_scope if u in disposed)}  lost {lost}",
        f"statements: {sum(levels.values())} (hlr {levels.get('hlr', 0)}, llr {levels.get('llr', 0)})",
        "status: " + ", ".join(f"{k}={v}" for k, v in sorted(status.items())),
        "status transitions (legacy -> new): "
        + ", ".join(f"{k}: {v}" for k, v in sorted(transitions.items())),
        f"status undetermined (meta.status_note): {len(undetermined)}"
        + (" " + " ".join(undetermined) if undetermined else ""),
        f"violations: {len(res.violations)}",
    ]
    return "\n".join(lines)


def render_map(res: Result, preamble: Path | None) -> str:
    """The migration map as Markdown: one row per legacy UID, grouped by legacy file."""
    by_sid = {s.sid: s for s in res.statements}
    disposed = {str(e.get("uid")): e for e in res.dispositions}
    out: list[str] = []
    if preamble is not None and preamble.exists():
        out.append(preamble.read_text(encoding="utf-8").rstrip())
        out.append("")
    out.append("## Summary")
    out.append("")
    out.append("```")
    out.append(summary(res, []))
    out.append("```")
    by_file: dict[str, list[str]] = defaultdict(list)
    for uid, rec in res.legacy.items():
        by_file[str(rec["file"])].append(uid)
    for file in sorted(by_file):
        out.append("")
        out.append(f"## `{file}`")
        out.append("")
        out.append(
            "| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |"
        )
        out.append("|---|---|---|---|---|---|---|")
        for uid in by_file[file]:
            rec = res.legacy[uid]
            sids = res.targets.get(uid, [])
            if sids:
                kinds = {
                    "split" if len(sids) > 1 else ("merge" if len(by_sid[s].legacy) > 1 else "1:1")
                    for s in sids
                }
                disposition = "/".join(sorted(kinds))
                new_status = ", ".join(sorted({str(by_sid[s].status) for s in sids}))
                # Ordered, de-duplicated: the map must render identically on every run.
                decision = "; ".join(dict.fromkeys(d for s in sids if (d := by_sid[s].decision)))
                target = ", ".join(f"`{s}`" for s in sids)
            elif uid in disposed:
                entry = disposed[uid]
                disposition = str(entry.get("disposition"))
                target = str(entry.get("target"))
                new_status = "—"
                decision = str(entry.get("reason"))
            else:
                disposition, target, new_status, decision = "**LOST**", "—", "—", ""
            out.append(
                f"| {uid} | {rec['status']} | {rec.get('priority') or '—'} | {disposition} | "
                f"{target} | {new_status} | {decision.replace('|', '/')} |"
            )
    synthesized = [s for s in res.statements if not s.legacy]
    if synthesized:
        out.append("")
        out.append("## Synthesized statements (no legacy UID)")
        out.append("")
        out.append("| Statement | Status | Decision |")
        out.append("|---|---|---|")
        for s in synthesized:
            out.append(f"| `{s.sid}` | {s.status} | {(s.decision or '').replace('|', '/')} |")
    if res.violations:
        out.append("")
        out.append("## Open violations")
        out.append("")
        out.extend(f"- {v}" for v in res.violations)
    return "\n".join(out) + "\n"


def main(argv: list[str] | None = None) -> int:
    """CLI entry point."""
    parser = argparse.ArgumentParser(description=(__doc__ or "").split("\n\n")[0])
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parent.parent)
    parser.add_argument("--files", nargs="*", default=[], help="legacy file substrings in scope")
    parser.add_argument("--map", type=Path, help="write the Markdown migration map here")
    parser.add_argument(
        "--preamble",
        type=Path,
        default=None,
        help="Markdown included at the top of the map (default: <map>.preamble.md beside it)",
    )
    args = parser.parse_args(argv)
    res = check(args.root, args.files)
    print(summary(res, args.files))
    for violation in res.violations:
        print(violation)
    if args.map:
        preamble = args.preamble or args.map.with_name(args.map.stem + ".preamble.md")
        args.map.write_text(render_map(res, preamble), encoding="utf-8")
        print(f"map written: {args.map}")
    return 1 if res.violations else 0


if __name__ == "__main__":
    sys.exit(main())
