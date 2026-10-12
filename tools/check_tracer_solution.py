#!/usr/bin/env python3
"""Fail when the tracer's resolved Alire solution drifts from its manifest pins.

The tracer has no committed lockfile: a lock records one host's binary origins
(the macOS aarch64 GNAT archive, say) and is therefore not portable. Instead
`engine/ada_tracer/alire.toml` pins every fetchable dependency of the solution
— direct and transitive — with an exact `=version`, so any platform re-solves
the same versions and still resolves `gnat_native` to its own host archive.

This check closes the gap that a manifest alone leaves: an unbounded or missing
constraint silently re-solves to a newer release. It copies the manifest into a
throwaway directory (so any local `alire/alire.lock` cannot mask a fresh solve),
runs ``alr with --solve``, and compares the solution with the pins:

* every fetchable (non-`system`) solution crate must be pinned exactly at the
  solved version;
* every pin must appear in the solution;
* a `system`-origin crate is host-detected (its version is a property of the
  platform, not a fetchable release) and must be listed by name in
  `tools/tracer_system_deps.txt`; if the manifest constrains it, only `*` is
  allowed. **Any system crate absent from that list is drift** — the policy is
  allowlisted and fails closed, not "system means exempt".

Exit status: 0 when pinned and solved agree, 1 on drift, 2 when the manifest,
the allowlist or the solver output cannot be read.

Run it directly or through ``gmake check-tracer-solution`` (the tracer build and
the trace-check gate run it first).
"""

from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

_MANIFEST = "engine/ada_tracer/alire.toml"
_SYSTEM_DEPS = "tools/tracer_system_deps.txt"
_DEPENDS_RE = re.compile(r"^([A-Za-z0-9_]+)\s*=\s*\"([^\"]*)\"")
_SOLUTION_RE = re.compile(r"^\s+([A-Za-z0-9_]+)=(\S+)")
_ORIGIN_RE = re.compile(r"\(origin:\s*([a-z_]+)\)")


def parse_pins(manifest: Path) -> dict[str, str]:
    """Read the `name = "constraint"` entries of every `[[depends-on]]` table."""
    pins: dict[str, str] = {}
    in_depends = False
    for line in manifest.read_text().splitlines():
        stripped = line.strip()
        if stripped.startswith("[") and stripped.endswith("]"):
            in_depends = stripped == "[[depends-on]]"
            continue
        if not in_depends or not stripped or stripped.startswith("#"):
            continue
        match = _DEPENDS_RE.match(stripped)
        if match:
            pins[match.group(1)] = match.group(2)
    return pins


def parse_allowed_system(path: Path) -> set[str]:
    """The system-origin crates the solution may contain, by name."""
    if not path.is_file():
        raise SystemExit(f"check_tracer_solution: no system-dependency allowlist at {path}")
    allowed: set[str] = set()
    for line in path.read_text().splitlines():
        name = line.strip()
        if name and not name.startswith("#"):
            allowed.add(name)
    return allowed


def solve_versions(
    tracer_dir: Path, alr: str, capture: Path | None = None
) -> dict[str, tuple[str, str]]:
    """Return `name -> (version, origin)` from a lock-free `alr with --solve`."""
    if capture is not None:
        text = capture.read_text()
    else:
        manifest = tracer_dir / "alire.toml"
        if not manifest.is_file():
            raise SystemExit(f"check_tracer_solution: no manifest at {manifest}")
        with tempfile.TemporaryDirectory() as tmp:
            shutil.copy(manifest, Path(tmp) / "alire.toml")
            proc = subprocess.run(
                [alr, "-n", "with", "--solve"],
                cwd=tmp,
                capture_output=True,
                text=True,
            )
        text = proc.stdout + proc.stderr
        if proc.returncode != 0:
            sys.stderr.write(text)
            raise SystemExit(
                f"check_tracer_solution: `{alr} with --solve` failed (exit {proc.returncode})"
            )
        if "Dependencies (missing):" in text or "cannot be met" in text:
            sys.stderr.write(text)
            raise SystemExit(
                "check_tracer_solution: the manifest does not solve — a pin names a "
                "release the index cannot provide (see the missing dependency above)"
            )

    solution: dict[str, tuple[str, str]] = {}
    in_solution = False
    for line in text.splitlines():
        if line.startswith("Dependencies (solution):"):
            in_solution = True
            continue
        if in_solution and line.startswith("Dependencies ("):
            break
        if not in_solution:
            continue
        match = _SOLUTION_RE.match(line)
        if not match:
            continue
        origin_match = _ORIGIN_RE.search(line)
        solution[match.group(1)] = (
            match.group(2),
            origin_match.group(1) if origin_match else "unknown",
        )
    if not solution:
        sys.stderr.write(text)
        raise SystemExit("check_tracer_solution: could not parse any solved dependency")
    return solution


def compare(
    pins: dict[str, str], solution: dict[str, tuple[str, str]], allowed_system: set[str]
) -> list[str]:
    """Return one human-readable problem per drift, empty when consistent."""
    problems: list[str] = []
    for name, (version, origin) in sorted(solution.items()):
        pin = pins.get(name)
        if origin == "system":
            if name not in allowed_system:
                problems.append(
                    f"{name}: solved from the system but not in the allowlist "
                    f'({_SYSTEM_DEPS}) — add it there (and pin it "*") if the host provides it'
                )
            elif pin not in (None, "*"):
                problems.append(
                    f"{name}: allowed system dependency pinned {pin!r}; use \"*\" "
                    "(its version is host-detected)"
                )
        elif pin is None:
            problems.append(
                f"{name}: solved {version} is not pinned in {_MANIFEST} "
                f'(add {name} = "={version}")'
            )
        elif pin != f"={version}":
            problems.append(
                f"{name}: solved {version}, but {_MANIFEST} pins {pin!r} "
                f'(want "={version}")'
            )
    for name, pin in sorted(pins.items()):
        if name not in solution:
            problems.append(f"{name}: pinned {pin!r}, but absent from the solution")
    return problems


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument(
        "--tracer-dir",
        type=Path,
        default=Path(__file__).resolve().parent.parent / "engine" / "ada_tracer",
        help="directory holding the tracer's alire.toml (default: the repo's)",
    )
    parser.add_argument("--alr", default="alr", help="alr executable (default: alr)")
    parser.add_argument(
        "--system-deps",
        type=Path,
        default=Path(__file__).resolve().parent / "tracer_system_deps.txt",
        help="allowlist of permitted system-origin crates, by name",
    )
    parser.add_argument(
        "--solve-capture",
        type=Path,
        help="read a captured `alr with --solve` output instead of running alr (testing)",
    )
    args = parser.parse_args()

    pins = parse_pins(args.tracer_dir / "alire.toml")
    if not pins:
        raise SystemExit("check_tracer_solution: no [[depends-on]] pins found")
    allowed_system = parse_allowed_system(args.system_deps)
    solution = solve_versions(args.tracer_dir, args.alr, args.solve_capture)
    problems = compare(pins, solution, allowed_system)
    if problems:
        print(
            "check_tracer_solution: tracer solution has drifted from the manifest pins:",
            file=sys.stderr,
        )
        for problem in problems:
            print(f"  - {problem}", file=sys.stderr)
        return 1
    fetchable = sum(1 for _, origin in solution.values() if origin != "system")
    system = len(solution) - fetchable
    print(
        f"check_tracer_solution: {fetchable} fetchable crates pinned exactly and "
        f"{system} allowlisted system crate(s) host-detected — solution matches the manifest"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
