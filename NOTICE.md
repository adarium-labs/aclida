# Notices

## Licence split

- **Code and documentation** of Aclida — the Ada sources, the scripts, the guide, the architecture, the ADRs, the
  requirements, the plans and every other document written for this repository — are licensed under
  Apache-2.0 WITH LLVM-exception (`LICENSE`), as LLVM licenses its code and documentation (human decision
  2026-11-29).
- **Vendored portions** listed below stay under Apache-2.0 OR CC-BY-4.0 (`LICENSE-APACHE-2.0`,
  `LICENSE-CC-BY-4.0`). `LICENSE-CC-BY-4.0` applies to these portions only.
- **`tools/ste_lint/`** stays under the MIT License (below).

## Vendored portions (GNAT Foundry: Intersection)

Portions of this repository — `engine/requirements/`, `engine/report/`,
`engine/ada_tracer/`, `engine/workflow/`, `LICENSE-APACHE-2.0`,
`LICENSE-CC-BY-4.0`, and adapted excerpts of the trace-chain, sign-off and
feature-workflow machinery (`requirements/trace_chain.yaml`,
`requirements/trace_waivers.yaml`, `requirements/signoffs.yaml`, the task
specs under `engine/workflow/tasks/`, the thin agent wrappers under
`.claude/agents/` and `.codex/agents/`) — are reused from *GNAT Foundry:
Intersection* (https://github.com/AdaCore/gnat-foundry-intersection),
dual-licensed under the Apache License 2.0 and the Creative Commons
Attribution 4.0 International license. Vendoring snapshot taken 2026-10-05
(upstream main @ 7fa76456bb1f67e1fa665f0a4a27cacc92c9ea52). The engines are
vendored unmodified except for the local changes listed in
`engine/ACLIDA-CHANGES.md`. This repository inherits Apache-2.0 OR CC-BY-4.0
for the vendored portions; everything else remains under the repository's own
license (see `LICENSE`).

## Vendored portions (SPARKlib UTF-8 units)

The files `libs/common/src/aclida-utf_8-vendored_sparklib*.ad[sb]` are a renamed, minimal copy of the units
`SPARK.Strings`, `SPARK.Strings.Unicode`, `SPARK.Strings.Unicode.Models` and `SPARK.Strings.Unicode.UTF_8` of
AdaCore SPARKlib (https://github.com/AdaCore/SPARKlib, commit 82358bd0dff6d56a935e502405ff67ab188dd7f2,
2026-11-27), Copyright (C) 2026, AdaCore, licensed under Apache-2.0 WITH LLVM-exception, the licence of this
repository. The copyright and licence headers are kept. The local changes are recorded in
`libs/common/src/aclida-utf_8-vendored_sparklib.patch` and described in
`libs/common/src/aclida-utf_8-vendored_sparklib.README.md` (ADR-0045 § 8).

## `tools/ste_lint/`

The ASD-STE100 writing-rule checker (`ste_lint.py`, with `lint_pot.py` and
`slop.tsv`) is third-party work distributed under the MIT License, copyright
(c) 2026 AminBlg. The full licence text is in `tools/ste_lint/LICENSE`.
