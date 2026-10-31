#!/usr/bin/env python3
"""Partition libs/cli's SPARK_Mode violations and instantiation errors by
ASSOCIATION.

This is a text co-occurrence classifier, NOT a causal analysis. It records which
rule each diagnostic matches — does the unit's text name a carrier type, name a
type the run reports as illegal, sit behind a `with` hop, or is it a parsing
seam — and nothing more. Two diagnostics with the same tier may have different
causes, and making one carrier legal will not necessarily remove every
diagnostic whose unit merely mentions it. Causality has to be measured by
fixing a type and diffing the proof run (see the plan's T3-3a).

The baseline records two large families whose origin is not stated in the
message text:

  * `violation of aspect SPARK_Mode at <line>` — the spec/body declares
    `SPARK_Mode` at <line> but an entity in it is not SPARK, so gnat2why reports
    a violation at each such entity;
  * `instantiation error at <unit>:<line>` — a container or generic instance
    fails because its element type or its generic body is not SPARK.

"Not SPARK" is not stated by the message, so each diagnostic is assigned the
most specific tier its data matches:

Tiers, most specific evidence first, so a narrow rule is never swallowed by a
broad one:

  constrained_generic  the instantiation target is a generic over a
                       constrained type (named in the message itself)
  x3_seam              the unit is a parsing seam whose body keeps exception
                       handlers until X3 lands
  assoc_carrier        the unit's own text names an access-to-subprogram type
  assoc_rejected_type  the unit's own text names a type the run itself reports
                       as illegal for a carrier field
  assoc_with_hop       the unit `with`s, one hop, a unit in one of the above
                       tiers -- the weakest link, reported separately as
                       `unresolved` because a `with` edge is not evidence
  unresolved           nothing above applies

A diagnostic in a `*_assoc_*` tier is ASSOCIATED with a carrier; that is a
weaker statement than "caused by". Exit codes: 0 every diagnostic matched some
tier; 1 some diagnostic matched none.

Usage: partition_cli_errors.py CAPTURE REPO_ROOT
Exit codes: 0 partition printed; 1 some diagnostic matched no tier;
2 invalid invocation.
"""

from __future__ import annotations

import re
import sys
from collections import Counter
from pathlib import Path

CARRIER_RE = re.compile(r"\btype\s+(\w+)\s+is\s+access\s+(procedure|function)\b")
#  Units X3 owns: they hold exception handlers by design until the channel is
#  a value (workflow/ci-green-code-findings/x3-exception-error-channel.md).
X3_UNITS = {"aclida-cli-parsing-lexer", "aclida-cli-parsing-parser"}

SPARK_MODE_RE = re.compile(
    r"^(?P<file>[^:]+\.ad[bs]):\d+:\d+: error: violation of aspect SPARK_Mode"
)
INSTANTIATION_RE = re.compile(
    r"^(?P<file>[^:]+\.ad[bs]):\d+:\d+: error: instantiation error at (?P<target>[^:\s]+)"
)


def unit_of(name):
    """`aclida-cli-command.ads` / `-command.adb` -> `aclida-cli-command`."""
    return re.sub(r"\.ad[bs]$", "", name)


def carriers(src):
    found = set()
    for ads in src.glob("*.ad[bs]"):
        try:
            text = ads.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        found.update(m.group(1) for m in CARRIER_RE.finditer(text))
    return found


def rejected_names(capture_text):
    """Types gnatprove itself rejects for a carrier field.

    The diagnostic names them: `"Command" is not allowed in SPARK (due to record
    component type whose primitive equality is not in SPARK)`. Reading the set
    from the tool's own output is evidence, where inferring it from Ada source
    (nested records, comments, access aliases declared elsewhere) is guesswork
    that silently misses types -- `Command` was missed three ways before this.
    """
    pattern = re.compile(
        r'"([A-Za-z_][A-Za-z0-9_]*)" is not allowed in SPARK '
        r"\(due to record component type whose primitive equality is not in SPARK\)"
    )
    return {m.group(1) for m in pattern.finditer(capture_text)}


def mentions(text, names):
    return any(re.search(rf"\b{re.escape(n)}\b", text) for n in names)


def main(argv):
    if len(argv) != 3:
        print(__doc__, file=sys.stderr)
        return 2
    capture, repo = Path(argv[1]), Path(argv[2])
    src = repo / "libs" / "cli" / "src"
    if not src.is_dir():
        print(f"partition: no sources at {src}", file=sys.stderr)
        return 2
    carrier_names = carriers(src)
    texts = {
        p.stem.replace("-", "-"): p.read_text(encoding="utf-8", errors="replace")
        for p in src.glob("*.ad[bs]")
    }
    #  Direct `with Aclida.CLI.X` edges, by unit name, for the one-hop case.
    with_re = re.compile(r"^with\s+(Aclida\.CLI\.[\w.]+)", re.M)

    def unit_name(ada_name):
        """Aclida.CLI.Command.Options -> aclida-cli-command-options"""
        parts = ada_name.split(".")
        if len(parts) < 3 or parts[0] != "Aclida" or parts[1] != "CLI":
            return None
        rest = parts[2:]
        return "-".join(["aclida-cli"] + [p.lower() for p in rest]).replace("_", "_")

    rejected = rejected_names(capture.read_text(encoding="utf-8", errors="replace"))

    def rejected_mentioned(text):
        return mentions(text, rejected)

    direct_carriers = {u for u, t in texts.items() if mentions(t, carrier_names)}
    inherits = {}
    for unit, text in texts.items():
        if unit in direct_carriers:
            continue
        for dep in with_re.findall(text):
            dep_unit = unit_name(dep)
            if dep_unit in direct_carriers:
                inherits[unit] = dep_unit
                break

    b = Counter()
    c = Counter()
    for line in capture.read_text(encoding="utf-8", errors="replace").splitlines():
        m = SPARK_MODE_RE.match(line)
        if m:
            b[unit_of(m.group("file"))] += 1
            continue
        m = INSTANTIATION_RE.match(line)
        if m:
            c[(unit_of(m.group("file")), m.group("target"))] += 1

    #  Generic over a constrained type: the message names the target, so this is
    #  evidence from the diagnostic itself, not from the unit's text.
    constrained_re = re.compile(r"aclida-cli-types-constrained")

    def tier(unit, target=""):
        text = texts.get(unit, "")
        #  Most specific evidence first, so a narrow rule is never swallowed.
        if target and constrained_re.search(target):
            return "constrained_generic"
        if unit in X3_UNITS:
            return "x3_seam"
        if mentions(text, carrier_names) or mentions(target, carrier_names):
            return "assoc_carrier"
        if rejected_mentioned(text):
            return "assoc_rejected_type"
        if unit in inherits:
            #  A `with` edge is not evidence of anything: report it apart.
            return "unresolved"
        return "unresolved"

    b_by = Counter(tier(u) for u in b.elements())
    c_by = Counter(tier(u, t) for (u, t) in c.elements())

    print(f"carrier types ({len(carrier_names)}): {' '.join(sorted(carrier_names))}")
    print(f"rejected records (field is a carrier): {' '.join(sorted(rejected))}")
    print(f"A_via (one `with` hop): {dict(sorted(inherits.items()))}")
    print()
    print("NOTE: tiers are ASSOCIATION, not causation. `unresolved` covers a")
    print("one-`with`-hop link, which is not evidence of anything.")
    print(f"B (SPARK_Mode violations) = {sum(b_by.values())}")
    for k in sorted(b_by):
        print(f"  B_{k}={b_by[k]}")
    print(f"C (instantiation errors)  = {sum(c_by.values())}")
    for k in sorted(c_by):
        print(f"  C_{k}={c_by[k]}")
    print()
    print(
        "B matched no tier:",
        sorted({u for u in b if tier(u) == "?"}) or "none",
    )
    print(
        "C matched no tier:",
        sorted({(u, t) for (u, t) in c if tier(u, t) == "?"}) or "none",
    )
    total = sum(b.values()) + sum(c.values())
    print(f"total matched = {total}")
    #  Exit non-zero only when a diagnostic matched NO tier at all. The
    #  `unresolved` tier (a `with` hop, or nothing) is a result, not an error:
    #  it says the evidence stopped short.
    unknown = b_by.get("?", 0) + c_by.get("?", 0)
    if unknown:
        print(
            f"partition: {unknown} diagnostic(s) matched no tier",
            file=sys.stderr,
        )
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
