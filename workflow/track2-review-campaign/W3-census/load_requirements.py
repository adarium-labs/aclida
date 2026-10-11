#!/usr/bin/env python3
"""W3 census — load the LLR statement index for tag validation.

Emits requirements_index.json: every LLR statement id (``<file stem>.<n>``),
its declared ``verification`` method and a short text snippet, read from
``requirements/llr/*.yaml`` and ``requirements/backlog/llr/*.yaml``.

Run with the requirements engine's interpreter (PyYAML):
  engine/requirements/.venv/bin/python load_requirements.py
"""
import json
import os
import glob

import yaml

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(HERE, "requirements_index.json")


def norm_methods(ver):
    """Normalise a `verification` field to a list of method names.

    It is either a string (``test``), a list of strings, or a list of
    ``{method: ..., justification: ...}`` mappings (review/proof with a
    rationale).
    """
    if ver is None:
        return []
    if isinstance(ver, str):
        return [ver]
    out = []
    for item in ver:
        if isinstance(item, str):
            out.append(item)
        elif isinstance(item, dict) and item.get("method"):
            out.append(item["method"])
    return out


def load_dir(path, prefix=""):
    out = {}
    for path in sorted(glob.glob(os.path.join(path, "*.yaml"))):
        stem = os.path.splitext(os.path.basename(path))[0]
        with open(path, encoding="utf-8") as fh:
            doc = yaml.safe_load(fh)
        desc = (doc or {}).get("description") or {}
        if not isinstance(desc, dict):
            continue
        for key, stmt in desc.items():
            if not isinstance(stmt, dict):
                continue
            rid = f"{stem}.{key}"
            out[rid] = {
                "verification": stmt.get("verification"),
                "methods": norm_methods(stmt.get("verification")),
                "priority": (stmt.get("meta") or {}).get("priority"),
                "status": (stmt.get("meta") or {}).get("status"),
                "text": (stmt.get("text") or "").strip().splitlines()[0][:160]
                if stmt.get("text") else "",
                "backlog": bool(prefix),
            }
    return out


def main():
    idx = {}
    idx.update(load_dir(os.path.join(ROOT, "requirements", "llr")))
    idx.update(load_dir(os.path.join(ROOT, "requirements", "backlog", "llr"), "backlog/"))
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(idx, fh, indent=1)
    from collections import Counter
    print(f"LLR statements: {len(idx)}")
    methods = Counter()
    for v in idx.values():
        for x in v["methods"] or [None]:
            methods[x] += 1
    print("verification methods:", dict(methods))
    print("backlog:", sum(1 for v in idx.values() if v["backlog"]))
    print("->", OUT)


if __name__ == "__main__":
    main()
