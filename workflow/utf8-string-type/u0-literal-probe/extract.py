"""Print every proof check of the literal probe with its per-prover attempts.

Usage: python3 -I extract.py obj/gnatprove/literal_probe.spark

One line per check: file, line, column, rule, result, then for each prover attempt
in the check tree "prover=result/steps/time". Used for
workflow/utf8-string-type/u0-measurements.md.
"""

import json
import sys


def attempts(tree):
    """Yield (prover, result, steps, time) for every attempt in a check tree."""
    for node in tree or []:
        for prover, data in (node.get("proof_attempts") or {}).items():
            yield prover, data.get("result", "").replace("\n", " "), data.get("steps"), data.get("time")
        for children in (node.get("transformations") or {}).values():
            yield from attempts(children)


def main(path):
    with open(path, encoding="utf-8") as handle:
        data = json.load(handle)
    for check in sorted(data.get("proof", []), key=lambda c: (c.get("file", ""), c.get("line", 0), c.get("col", 0))):
        tried = " ".join(f"{p}={r}/{s}/{t}" for p, r, s, t in attempts(check.get("check_tree")))
        status = "proved" if check.get("severity") == "info" else "UNPROVED"
        print(f"{check.get('file')}:{check.get('line')}:{check.get('col')}\t{check.get('rule')}\t{status}\t{tried}")


if __name__ == "__main__":
    main(sys.argv[1])
