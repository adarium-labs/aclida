# W2 triage — validation, hooks, help @ 3810de6 (`track2/w1-integration`)

Reviewers (all `ok`, fresh contexts, worktree left clean):

| Reviewer | Verdict | P0 | P1 | P2 | P3 | Raw report |
|---|---|---|---|---|---|---|
| pi/gpt-5.6-terra (correctness) | DO NOT SHIP (5) | 0 | 5 | 0 | 0 | `W2-review-terra.json` |
| codex/gpt-6.1-sol (edge cases) | DO NOT SHIP (6) | 0 | 6 | 3 | 0 | `W2-review-sol.json` |
| claude/claude-opus-5-5 (API) | DO NOT SHIP (6) | 0 | 6 | 13 | 6 | `W2-review-opus.json` (extracted verbatim from the agent transcript) |

Merge script (`review-orchestrator.mjs merge` + `triage`, P0→critical,
P1→high, P2→medium, P3→low; inputs `orchestrator-input/W2-*.json`): 39 raw
findings, 39 unique by its strict title rule, buckets blocking 17 /
needs_attention 16 / monitor 7. Clusters below group findings about the SAME
defect by hand, keeping each reviewer's id, priority and confidence; a
cluster takes its highest priority.

## Blocking — P1 → remediation now (no human gate), except C3

| Cluster | Defect | Findings (reviewer:id priority/confidence) | Batch |
|---|---|---|---|
| C1 | `Hook_Context` is recreated per hook invocation (`hooks.adb` ~119-123), so hooks at one point cannot pass data (llr_3_hooks.5) | terra:F1 P1/high; sol:F1 P1/high | W2-RA |
| C2 | Typed comparison / range conditions ignore presence (`typed_constraints.adb` ~32 `pragma Unreferenced (Is_Present, Get_Value)`, `Has_Typed_Value` true for defaults) → a declared default activates conditional rules (llr_9_val.4) | terra:F2 P1/high; sol:F5 P1/high | W2-RB |
| C3 | Constraint validation: `llr_9_val.17` says "short-circuiting on the first error"; the code collects every failing rule, as ADR-0030 (lines 90-91, "Validation collects every error") decides | terra:F3 P1/high; opus:F17 P2/medium | **human gate (Q7)** — spec conflict |
| C4 | Legacy `Pre_Run_Hook` / `Post_Run_Hook` are a separate registry run after the named `On_Pre_Handler` / `On_Post_Handler` hooks, not mapped into them by priority (llr_3_hooks.3, .11); a Short_Circuit at On_Pre_Handler silently skips every legacy pre hook | terra:F4 P1/high; opus:F13b P2/high | W2-RA |
| C5 | `Width * 40 / 100` overflows for a large legal `Width : Positive` (`help-layout.adb` ~387, `help-renderer.adb` ~694) | terra:F5 P1/high; sol:F7 P2/high | W2-RC |
| C6 | Parameterized validators share a 4-slot package table; from the 5th `Make_Max_Length_Validator` / `Make_Min_Length_Validator` / `Make_Pattern_Validator` call, slot 1 is overwritten and the first validator silently changes (`validation.adb` ~420-433, ~469, ~507) | sol:F2 P1/high; opus:F5 P1/high | W2-RB |
| C7 | `Create_Aggregate (Max_Errors)` is not tied to the fixed `1 .. Max_Collected_Errors` storage → index failure past 32; below capacity entries are dropped silently | sol:F3 P1/high; opus:F11 P2/high | W2-RB |
| C8 | Legacy hooks and middleware scan every integer priority up to the largest registered one (`execution.adb` ~216, ~241-255): `Natural'Last` overflows, a priority of 10**9 loops ~10**9 × N times | sol:F4 P1/high; opus:F6 P1/high | W2-RA |
| C9 | `On_Initialize` fires once, before resolution, with the root id (`root_command.adb` ~5324-5327) → hooks registered on a subcommand never run (llr_3_hooks.9) | sol:F6 P1/high; opus:F3 P1/high | W2-RA |
| C10 | `As_Warning` rules still fail the run with the usage code: nothing on the Run path reads `Typed_Rule.Severity`, every `Constraint_Diagnostic` branch builds `Diag.Error` (llr_9_val.16) | opus:F1 P1/high | W2-RB |
| C11 | Hook outcome inferred from message text: `Short_Circuit := Aborted and then Error_Msg = Empty_String` (`execution.adb` ~445, ~489), `Error_Msg` copied from the context (`hooks.adb` ~129-131) → a `Hook_Error` without `Set_Error` is treated as Short_Circuit at the handler points (handler still runs, llr_3_hooks.14) and exits 78/4 with nothing on stderr elsewhere | opus:F2 P1/high; opus:F7 P2/high | W2-RA |
| C12 | `--help` fails at run time when a group exceeds `Max_Entries_Per_Section` (32) or the categories exceed `Max_Groups_Per_Section` (8): unchecked `Append` (`help-builder.adb` ~105-115) fed by up to `Max_Options` (100) options (AoRTE) | opus:F4 P1/high | W2-RC |

Orchestrator verification (raw code read at 3810de6, not summaries): C1
`Hook_Ctx` declared inside the per-hook loop; C2 `pragma Unreferenced
(Is_Present, Get_Value)` + `Has_Typed_Value` only; C3 requirement text vs
ADR-0030 lines 90-91 quoted; C6 fallback `Max_Length_Storage (1) := Max;
return Max_Length_Validators (1);`; C8 `while Current_Priority <=
Max_Priority` + `Current_Priority := Current_Priority + 1`; C10 the only
`Severity` reads in root_command are diagnostic severities (172, 185, 6374);
C11 `Short_Circuit := Aborted and then Error_Msg = Empty_String` and
`Error_Msg := Ctx.Get_Error_Message (Context)`; C12 unguarded
`Definition_Vectors.Append (Group.Entries, ...)`. C4, C5, C7, C9 rest on the
quoted evidence. Each batch REPRODUCES each defect with a failing test first;
a finding whose test passes on the baseline is reported as refuted.

### Batches

| Batch | Clusters | Files | Branch | Order |
|---|---|---|---|---|
| W2-RA | C1, C4, C8, C9, C11 | hooks, execution, root_command (hook dispatch) | `track2/w2-ra-hooks` | now |
| W2-RB | C2, C6, C7, C10 | validation, typed_constraints, root_command (validation step) | `track2/w2-rb-validation` | now |
| W2-RC | C5, C12 | help-layout, help-renderer, help-builder | `track2/w2-rc-help` | now |
| W2-RD | `Run_Core` `when others` handler (human TAKE, A1 (3), carried from W1) | root_command (`Run_Core`) | `track2/w2-rd-run-core` | now |

All four branch off `track2/w2-review` (= `track2/w1-integration` + W2 run
state). They touch disjoint regions of `root_command.adb`; the wave merge
resolves the overlap. Cap: one attempt per finding; a failed re-review
escalates.

## Human triage gate — Q7 (C3) and P2/P3

Q7 — C3: requirement `llr_9_val.17` ("short-circuit on the first error")
versus ADR-0030 + code ("validation collects every error", sorted and
rendered together). Orchestrator recommendation: amend `llr_9_val.17` to the
ADR (the newer, implemented and tested decision; collecting every error is
the better user experience) through the llr task spec, no code change; the
alternative is a code change that contradicts ADR-0030.

P2 (should fix, not blocking):

| Id | Finding | Reviewer | Conf. |
|---|---|---|---|
| T1 | Detailed allowed-value descriptions misaligned for wide / combining Unicode labels: `Length` instead of `Visible_Width` (`help-renderer.adb` ~450-470, `help-layout.adb` ~226, ~244; llr_12_help.15) | sol:F8 | high |
| T2 | Short-only value-taking option loses its `<META>` placeholder in terminal help (`help-builder.adb` ~250-252) | sol:F9 | high |
| T3 | `On_Parse_Error` / `On_Command_Not_Found` hooks get a fresh empty context — no diagnostic, argv or command (ADR-0030: diagnostics are data for a second consumer) | opus:F8 | high |
| T4 | Subcommand-scoped `On_Finalize` hooks run on the success path but not on error paths (fallback finalizer fires with the root id) | opus:F9 | medium |
| T5 | Public hook registration contracts do not imply the inner Pre (17th hook at a point / 129th overall can fail `Register_Hook_In_Vector`'s Pre) | opus:F10 | high |
| T6 | `Validator_Chain` API (`Create_Chain`, `Add_String_Validator`, `Validate_All`, …, `Make_*_Validator`) has no production user — a second validation path (C6 lives in it) | opus:F12 | high |
| T7 | Legacy help surface (`Help_Format`, `Help_Template`, `Help_Config`, registry `Generate_Help`, `Help.Formatters`) is a second renderer with no production user; its header claims stub bodies raising `Program_Error` while `help.adb` ~316-563 is live | opus:F13 | high |
| T8 | Abstract name-based primitives `Get_Primary_Option_Name` / `Get_Referenced_Arguments` have no consumer but every application condition / effect must implement them (superseded by `Describe` / `Collect_Involved`) | opus:F14 | high |
| T9 | Condition / effect combinators accept null children; evaluation dereferences them later (access-check failure in the user's validation, not at the faulty call) | opus:F15 | high |
| T10 | Custom validator failures travel as `Constraint_Error` carrying the message (CONOPS §7.1; GNAT's 200-byte exception message can truncate mid-UTF-8) — overlaps X3 (Track 3) | opus:F16 | medium |
| T11 | `*_Equals` prerequisites put the expected value only in the untranslated default text; `Environment_Variable_Equals` reuses the msgid of `Environment_Variable_Present` | opus:F18 | high |

P3 (notes):

| Id | Finding | Reviewer |
|---|---|---|
| N1 | Prerequisite / execution outcomes are flat records with error fields on success (vs the W1 discriminated `Parse_Diagnostic`); `Exec_*_Rejected` hard-codes `Exit_Code => 1` | opus:F19 |
| N2 | `Build_Help_Document` comment claims a Pre on `Command_Id` that is not declared; `Root_Cmd` may be null | opus:F20 |
| N3 | `Effect_Interface` redeclares the callback access types of `Condition_Interface` (forced conversion in `Typed_Rules.Evaluate`) | opus:F21 |
| N4 | IR contract says the uncategorised help group is last; `Sort_Groups` puts it first | opus:F22 |
| N5 | Middleware chain runs through a package-level `Chain_State` (copy of the engine), not re-entrant; a middleware calling `Next` twice runs the handler twice | opus:F23 |
| N6 | Container equality of prerequisites and hook entries ignores the payload (`Contains` / `Find` / `"="` report different entries equal) | opus:F24 |

Suggested grouping if taken: T6 + C6 follow-up (delete or encapsulate the
chain API), T7 (delete the legacy help surface or make it real), T3 + T4 +
T5 (hook API completeness), T8 + T9 + N3 (validation interface hygiene),
T10 → X3 / Track 3, T1 + T2 + N4 (help rendering), T11, N1 (error-shape story,
like W1-RD), N5, N6.

## Human gate decisions (A7, 2026-10-08 — full text in `questions.md`)

- Q7 (C3) → AMEND `llr_9_val.17` to ADR-0030. Done inline by the
  orchestrator on `track2/w2-q7-llr` (`7fc607f`): statement reworded
  (collect every failure, report together, any error-severity failure keeps
  the handler from running) + `meta.decision`; new Run-level test
  `Test_Collects_Every_Failure` (`--@covers llr_9_val.17`, two independent
  failing rules both reported, exit 2, no handler); CLI 1981/1981,
  validate-reqs and trace-check clean. Terra re-review running.
- P2/P3 → the suggested grouping is taken. Rulings: T6 ENCAPSULATE (chain API
  is advertised user API, `docs/features.md:89`); T7 MAKE REAL (correct the
  false header, document as the legacy renderer; deletion = post-release
  decision); T10 → X3 / Track 3; N2 note.

| Batch | Items | Base | State |
|---|---|---|---|
| W2-RE | T11 (prerequisite msgids keep the expected value) | `track2/w2-review` | **SHIPS** (`5768dde` on `track2/w2-re-prereq-i18n`; new i18n test red on base; CLI 1981/1981, 2 backends, lint_messages, validate-reqs, trace-check green; `.pot` regenerated incl. W1-RB drift) → closed |
| W2-RA + W2-RA2 | C1, C4, C8, C9, C11 + Q11-a/b/c + T3 + T5 (W2-RF absorbed; T4 → W2-RD2) | `track2/w2-review` | **SHIPS** (`9627924` on `track2/w2-ra-hooks`; 8 red on base; CLI 1994/1994, 2 backends, e2e 28/28, `.pot`, validate-reqs, trace-check green) → **hooks line closed**; re-review P2 **RRA3-F1** for the gate: the total-capacity test also passes on the baseline (the inner routine already had the term) — it does not evidence the strengthened public contract; suggestion: an LLR statement on the public preconditions + a spec/contract inventory check |
| W2-RB | C2, C6, C7, C10 | `track2/w2-review` | **SHIPS** (`b2da2b6` on `track2/w2-rb-validation`; 4 defects red on base; CLI 1986/1986, 2 backends, e2e, validate-reqs, trace-check green; 16 assertions migrated `V.all` → `Apply`, same values) — re-review P2 RRB-F1: `Make_*_Validator` now return `Parameterized_Validator` (breaking for old `String_Validator_Function` clients), no migration note in `docs/features.md` → folded into W2-RG → **closed** |
| W2-RG | T6 + T8 + T9 + N3 (validation interface) + RRB-F1 (migration note for the new validator API) | `track2/w2-rb-validation` head (`cb0501d`) | **SHIPS** (`d1a834b` + report `38f120f` on `track2/w2-rg-validation-api`; T9 / T8 red on base; CLI 1990/1990, 2 backends, 9 validation examples, e2e, validate-reqs, trace-check green) → **closed**; re-review P2 **RRG-F1** for the gate: the new obsolescence comment on `Get_Primary_Option_Name` (`condition_interface.ads` ~125) says it has no consumer, but `Concrete_Conditions.Rule_Text` still calls it for constraint diagnostics (`root_command.adb` ~3557, ~3702) — fix the comment, and decide whether a non-overriding application condition should get a better default than the empty name in that text |
| W2-RH | T1 + T2 + N4 + T7 + N2 (help rendering) + A16 overflow boundary tests | `track2/w2-rc-help` head (`74bda9f`, W2-RC3 accepted by A16 → W2-RC line closed) | in progress (packet `0f6c499`) |
| W2-RI | N1 + N5 + N6 (outcome shapes, re-entrant middleware, container equality) | after W2-RA and W2-RE close | queued |

**W4 item W4-T2 (build system, found by W2-RE):** `tools/i18n_extract` and
`ada_tracer` cannot be rebuilt from scratch on this host — their lockfiles pin
`gnat_native=15.1.2`, whose gcc passes `-mmacosx-version-min=18.0`, rejected
by Xcode 27 clang; a failed build leaves corrupt objects in the shared
libadalang / langkit_support / libgpr2 caches. Workarounds used (no lockfile
touched): `regen_pot.sh --no-build`, `MACOSX_DEPLOYMENT_TARGET=26.0` for the
tracer. W4 owns the fix (toolchain pin / deployment target in the tool
manifests).

**W3 pre-loaded finding W3-P1 (test integrity, found by the orchestrator
while amending `llr_9_val.17`):** the five routines of
`libs/cli/tests/src/aclida_typed_relationships_tests.adb` that cite
`llr_9_val.16 llr_9_val.17` (~lines 81-132) only `Assert (True, "... rule
created successfully")` — vacuous evidence for two `must` statements. W3
audits them (and searches the suite for the same pattern).
