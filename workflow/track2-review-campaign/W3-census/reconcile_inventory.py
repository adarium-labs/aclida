#!/usr/bin/env python3
"""W3 census — item 1: reconcile the routine inventory with the runner count.

The runner reports ``Total Tests Run: N``.  The suite registers test routines
either directly (``Add_Routine (T, (Test_X'Access, …))``) or through a
per-file ``Wrap_*`` wrapper that calls a parameterless ``Test_*`` helper.

Run: python3 reconcile_inventory.py
"""
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.abspath(os.path.join(HERE, "..", "..", "..", "libs", "cli", "tests", "src"))
LOG = (os.path.join(HERE, "test_run.log")
       if os.path.exists(os.path.join(HERE, "test_run.log"))
       else "/tmp/w3_test_run.log")


def read(p):
    with open(p, encoding="utf-8", errors="replace") as fh:
        return fh.read()


def main():
    inv = json.load(open(os.path.join(HERE, "inventory.json")))
    runner = None
    if os.path.exists(LOG):
        m = re.search(r"Total Tests Run:\s+(\d+)", read(LOG))
        runner = int(m.group(1)) if m else None

    genuine = sum(len(f["test_routines"]) for f in inv)
    helper_tests = sum(len(f["helper_test_routines"]) for f in inv)
    physical = genuine + helper_tests

    # Wrap_* wrappers: registered non-Test_ routines that call a helper Test_*
    wrappers = []
    for f in inv:
        text = read(os.path.join(SRC, f["file"]))
        for h in f["helpers"]:
            if not h["name"].startswith("Wrap_"):
                continue
            body = text[h["char_start"]:h["char_end"]]
            if re.search(r"\bTest_\w+\s*(?:\(|;)", body):
                wrappers.append((f["file"], h["name"]))

    print(f"runner Total Tests Run:        {runner}")
    print(f"physical Test_* bodies:        {physical}")
    print(f"  genuine test routines:       {genuine}  (AUnit fixture parameter)")
    print(f"  Test_* helpers/callbacks:    {helper_tests}")
    print(f"registered Wrap_* wrappers:    {len(wrappers)}")
    print(f"genuine + wrappers =           {genuine + len(wrappers)}")
    if runner is not None:
        print(f"delta vs runner:               {runner - (genuine + len(wrappers))}")
    print("\nhelpers invoked through a wrapper:")
    for f, n in wrappers:
        print(f"  {f} {n}")

    json.dump({"runner": runner, "physical": physical, "genuine": genuine,
               "helper_tests": helper_tests, "wrappers": wrappers},
              open(os.path.join(HERE, "reconciliation.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
