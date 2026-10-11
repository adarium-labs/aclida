#!/usr/bin/env python3
"""W3 census — the three-slice proposal.

Reads the census artifacts and splits libs/cli/tests/src into three reviewer
slices by feature area, greedily balanced on line count and reported with
their flag density.

Run: python3 build_slices.py
"""
import json
import os
import re
from collections import defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))

AREA_RULES = [
    ("parsing", r"aclida_cli_parsing|aclida_delimiter_dispatch|aclida_arity|"
                r"aclida_option_arity|aclida_option_delimiter|aclida_optional_value|"
                r"aclida_occurrence|aclida_shortcuts|aclida_unknown_parameter|"
                r"aclida_conflict_resolution|aclida_utf8_argv|aclida_posix_compliance|"
                r"aclida_suggestions|aclida_arguments_tests"),
    ("validation", r"aclida_validation|aclida_constraint|aclida_concrete_conditions|"
                   r"aclida_typed_constraints|aclida_typed_relationships|"
                   r"aclida_declaration_checks|aclida_scoped_constraints|"
                   r"aclida_level_classification|aclida_parse_diagnostics|"
                   r"aclida_diagnostics|aclida_application_diagnostics|aclida_error_tests|"
                   r"aclida_cli_prerequisites|aclida_radix_literal|aclida_type_info|"
                   r"aclida_types_constrained"),
    ("help", r"aclida_help|aclida_inherited_help|aclida_enum_description_help|"
             r"aclida_occurrence_help_ir|aclida_constrained_enum"),
    ("hooks-execution", r"aclida_cli_hooks|aclida_execution|aclida_captured_run|"
                        r"aclida_run_reset|aclida_handler_captured_arg_access|"
                        r"aclida_validation_callback_arg_ref"),
    ("types-data", r"aclida_value_providers|aclida_doc_facts|aclida_command_serialization|"
                   r"aclida_command_tests|aclida_command_options|aclida_command\b|"
                   r"aclida_root_command|aclida_unified_defaults|aclida_scoped_env|"
                   r"aclida_env|aclida_environment|aclida_typed_env_vars|aclida_exit_code|"
                   r"aclida_i18n|aclida_unicode|aclida_completion|aclida_integration|"
                   r"test_category_descriptions"),
]


def area_of(filename):
    for area, pat in AREA_RULES:
        if re.search(pat, filename):
            return area
    return "misc"


def load(name, key, path):
    try:
        d = json.load(open(os.path.join(HERE, path)))
    except FileNotFoundError:
        return {}
    out = defaultdict(int)
    for item in d.get(key, []):
        out[item["file"]] += 1
    return out


def main():
    inv = json.load(open(os.path.join(HERE, "inventory.json")))
    vac = load("vacuous", "vacuous", "assertions.json")
    noass = load("no_assert", "no_assert", "assertions.json")
    taggap = load("tag_gap", "tag_gap", "tags.json")
    inherited = load("inherited", "inherited", "tags.json")
    weak = load("weakening", "weakening", "census_misc.json")
    dead = load("dead_helpers", "dead_helpers", "census_misc.json")
    style = json.load(open(os.path.join(HERE, "style_warnings.json")))
    always_true = defaultdict(int)
    for f, ln in style["interesting"].get("always_true", []):
        always_true[f] += 1
    assigned = defaultdict(int)
    for f, ln in style["interesting"].get("assigned_unread", []):
        assigned[f] += 1

    files = []
    for f in inv:
        name = f["file"]
        files.append({
            "file": name, "area": area_of(name), "lines": f["lines"],
            "routines": len(f["test_routines"]) + len(f["helper_test_routines"]),
            "vacuous": vac.get(name, 0), "no_assert": noass.get(name, 0),
            "tag_gap": taggap.get(name, 0), "inherited": inherited.get(name, 0),
            "weakening": weak.get(name, 0), "dead": dead.get(name, 0),
            "always_true": always_true.get(name, 0), "assigned_unread": assigned.get(name, 0),
        })

    by_area = defaultdict(list)
    for f in files:
        by_area[f["area"]].append(f)
    area_lines = {a: sum(x["lines"] for x in fs) for a, fs in by_area.items()}

    # greedy balanced partition by area line total
    slices = {0: [], 1: [], 2: []}
    totals = {0: 0, 1: 0, 2: 0}
    for area, _n in sorted(area_lines.items(), key=lambda x: -x[1]):
        t = min(totals, key=totals.get)
        slices[t].append(area)
        totals[t] += area_lines[area]

    print("=== areas and line totals ===")
    for a, n in sorted(area_lines.items(), key=lambda x: -x[1]):
        print(f"  {n:6d}  {a}")

    labels = ["Terra (correctness vs LLRs)", "Sol (edge cases / negatives)",
              "Opus (integrity lead)"]
    result = []
    print("\n=== three slices ===")
    for i in range(3):
        fs = [f for a in slices[i] for f in by_area[a]]
        tot = sum(f["lines"] for f in fs)
        flags = sum(f["vacuous"] + f["no_assert"] + f["tag_gap"]
                    + f["always_true"] + f["weakening"] + f["dead"] for f in fs)
        result.append({"slice": labels[i], "areas": slices[i], "files": fs,
                       "lines": tot, "flags": flags})
        print(f"\n--- Slice {i + 1}: {labels[i]} ---")
        print(f"    areas: {', '.join(slices[i])}")
        print(f"    files: {len(fs)}  lines: {tot}  flag hits: {flags}")
        print(f"    hotspots (vacuous+always_true+no_assert+tag_gap+dead+weakening):")
        for f in sorted(fs, key=lambda x: -(x["vacuous"] + x["always_true"] + x["no_assert"]
                                            + x["tag_gap"] + x["dead"] + x["weakening"]))[:12]:
            print(f"      {f['file']}: lines={f['lines']} rout={f['routines']} "
                  f"vac={f['vacuous']} at={f['always_true']} noass={f['no_assert']} "
                  f"gap={f['tag_gap']} inh={f['inherited']} weak={f['weakening']} "
                  f"dead={f['dead']} unread={f['assigned_unread']}")

    json.dump(result, open(os.path.join(HERE, "slices.json"), "w"), indent=1)
    print(f"\ntotal lines: {sum(f['lines'] for f in files)}")
    print(f"total flags: {sum(f['vacuous'] + f['no_assert'] + f['tag_gap'] + f['always_true'] + f['weakening'] + f['dead'] for f in files)}")
    print("-> slices.json")


if __name__ == "__main__":
    main()
