# KI-051 study brief — ownership and lifetime of a root command

Identifier: **KI-051** (KI-049 and KI-050 are the `shortcut add` defects already on main; this directory was
`workflow/ki-049-root-ownership/` until the synthesis renamed it).

Status: study requested by the human on 2026-11-28. No development before the human accepts the study.

## Defect (measured, 2026-11-28)

- `New_Root_Command` (`libs/cli/src/aclida-cli-commands-root_command.adb`, about line 1479) allocates
  `new Root_Command` and returns `Root_Command_Access` (`access all Root_Command'Class`, `.ads` about
  line 128). Nothing frees it: no `Free`, no `Unchecked_Deallocation`, no finalization in `libs/cli/src` or
  `libs/cli/tests/src`. Built-in flags are allocated separately (`.adb` about 1464-1467, `aclida-cli-arguments.adb`
  about 614).
- A root retains about 2.7 MiB under the anystrings `standard` backend and about 8.8 MiB under `vss`
  (500 roots: 1374 MiB vs 4380 MiB RSS). The test suite builds about 1400 roots per run (about 300 direct
  `New_Root_Command` calls, about 455 `New_App` helper calls, about 50 files): under `vss` it exceeds 16 GiB
  and is OOM-killed; under a 6 GiB cap it reaches 2317 tests then 627 `Storage_Error` (heap exhausted).
  Raw per-suite data: `measurements/`.
- Second, independent defect (size): each root preallocates a command registry sized by `Max_Commands`
  (256 by default, `libs/cli/alire.toml`), each `Command` holds about 100 option slots
  (`aclida-cli-command.ads` about 685-710, 822-826), plus about 70 argument slots in the root
  (`root_command.ads` about 2254-2285). See also `libs/cli/tests/src/aclida_cli_tests.adb` about 242-252 and
  `docs/known-issues.md` § KI-037 (large by-value frames under `vss`).

## Human decisions (do not reopen)

- 2026-11-28: direction **D**: a root is a limited owner of its whole tree (commands, arguments, flags,
  hooks…), with a deterministic `Destroy`; the handles a handler captures (`Argument_Access`/`Flag_Access`,
  ADR-0015) become opaque values that cannot dangle (no public access value into the tree). Options A
  (public `Free` on the access), B (controlled object) and C (free only in the test harness) were rejected.
- 2026-11-28: the framework is not released (no tag): any public API change, breaking included, is allowed
  when justified. Compatibility is not a criterion. No `!`/BREAKING markers in commits.
- Release 1.0.0 ships when `libs/cli` is formally proved (0 unproved checks, minimal `SPARK_Mode => Off`);
  the framework must be free of run-time errors by design (no bounded buffer fed by caller data, contracts the
  caller proves). SPARK way: no defensive code, no clamp, never `pragma Assume`; Pre / subtypes / not null.
- ADR-0015 intent stays: handlers use captured handles only, never a lookup by name or index at run time.
  The *representation* of the handle may change (study it).

## Prior opinions (inputs, not conclusions)

- Codex Terra (2026-11-28): recommends D; A leaves dangling captured pointers and double free; B forces
  `SPARK_Mode => Off` (precedent `help-builder.adb` about 25-31, 286-295); C hides the leak. Suggests
  `Initialize (Root : out Root_Command; …)` / operations on `in out Root` / `Destroy (Root : in out …)`,
  handles as opaque indexed capabilities with a membership precondition; treat the size separately
  (provable bound is not full preallocation).
- Codex Astra (2026-11-28, brief written before the "API may break" decision): recommended A; noted that
  `Nested_App` in `aclida_captured_run_tests.adb` (about 441, 501, 3390) must be cleared before release, and
  that built-in flags are allocated separately.
- Framework practice: clap owns `Command` by value with Rust RAII (`clap_builder/src/builder/command.rs`
  about 74, 133); click, cobra, cliffy, commander.js, oclif, picocli rely on GC; optparse-applicative builds
  parser values. None transposes an ownership discipline usable by SPARK.

## Questions the study must answer

1. Target public API: root type (limited? private? discriminants?), construction, configuration calls,
   `Run`, `Destroy`; how sub-commands, arguments, flags, hooks, middleware, validators, translators are
   attached and owned; what a handler receives and how it reads values through a captured handle.
2. Handle model: representation (index, index + generation, owner identity…), the precondition that ties a
   handle to its root, what happens with a handle after `Destroy` or from another root (must be impossible
   or a provable precondition failure, never a dangling access).
3. SPARK model: ownership of the access types inside the tree (SPARK pointer ownership rules), recursive
   `Destroy` provable without leak messages, which units can be `SPARK_Mode => On`, interaction with
   `String_Type` backends (anystrings `uxstring`/`wide_wide_string` private wrapper types).
4. Size: whether the preallocated registries/slots should become heap-backed bounded structures, lazy
   growth, or smaller defaults, while keeping bounds provable; interaction with KI-037 (stack frames).
5. Migration: `libs/cli/src`, tests (about 750 sites), `libs/cli/examples/*`, e2e scripts, docs, ADRs
   (amend ADR-0015 or new ADR), requirements (CONOPS/HLR/LLR changes traced by `meta.decision`, EARS),
   CHANGELOG. Propose ordered sub-lots, each with its gate, small enough for a Haiku developer.
6. Interactions: lib-split study (`workflow/lib-split-study/`, plan lot 2b), Track 3 proof lots, T3-13
   (plan `docs/plans/2026-11-22-road-to-1.0.0.md`); where KI-049 should sit in the plan order.
7. Spike: a minimal prototype proving the core of the model with GNATprove (owner + recursive `Destroy` +
   opaque handle with membership precondition, ideally parameterised by `String_Type`). Report the exact
   commands and results.
8. Risks, open questions for the human (each with options, framework practice and a recommendation).
