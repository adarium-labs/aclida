# W3 triage — test-quality audit of `libs/cli/tests/src` @ f0f3743 (A25: census + slices)

Phase 1 census: `W3-census.md` (`878045c`). Phase 2 reviewers (fresh contexts, worktree left
clean apart from their requested report file), one slice each:

| Reviewer | Slice | Verdict | P0 | P1 | P2 | P3 | Raw report |
|---|---|---|---|---|---|---|---|
| pi/gpt-5.6-terra (correctness vs LLRs) | 1 types-data | DO NOT SHIP (1) | 0 | 1 | 4 | 0 | `W3-review-terra.json` |
| codex/gpt-6.1-sol (edge cases) | 2 parsing / hooks / misc | DO NOT SHIP (2) | 0 | 2 | 4 | 0 | `W3-review-sol.json` |
| claude/claude-opus-5-5 (integrity lead) | 3 validation / help | DO NOT SHIP (2) | 0 | 2 | 2 | 1 | `W3-review-opus.json` |

16 findings; disjoint slices, so no cross-reviewer duplicate. The review-orchestrator script was
not run (its input converter lived in /tmp and is gone; 16 findings with no overlap are merged
by hand, attribution and confidence kept). Every finding is a TEST defect; the remediation rule
for W3 is: strengthen the test first; if the strengthened test FAILS, the code is defective —
stop and escalate (the code fix is a decision, not a test edit).

## Blocking — P1 (remediation, no human gate)

| Id | Defect | Finding | Batch |
|---|---|---|---|
| T3-C1 | W3-P1: the 16 routines of `aclida_typed_relationships_tests.adb` build a rule and `Assert (True)`; the relationship / value helpers they name are never evaluated: `Implies` (llr_9_val.3, must) has no violated-path test anywhere; integer `When_Less_Than_Requires`, `When_Greater_Than_Requires/Forbids`, `When_In_Range_Requires/Forbids` never evaluated; `Co_Occurring` partial presence, `Conflicts`, enum `When_Value_Forbids` only in e2e | opus:F1 P1/high | W3-RA |
| T3-C2 | 17 compile-only `Assert (True)` routines in `aclida_types_constrained_strings_tests.adb` are the only AUnit evidence for the string `Constraint_Builder` (llr_10_constrained_strings.8, must) and most string helpers (.9); `Not_Equals`, `Not_One_Of`, `Length_*`, `Ends_With`, `Contains`, `Without_Characters`, `Only_Characters` and most `When_*` string helpers evaluated nowhere; the "no regex operation" rule (.6, must) is an `Assert (True)` | opus:F2 P1/high | W3-RB |
| T3-C3 | `Strict_Error` conflict resolution (llr_8_parse.6) has no negative test (single-origin only) | sol:F1 P1/high | W3-RC |
| T3-C4 | Equal-priority global-before-command hook precedence (llr_3_hooks.11) untested: the tagged test only checks a descriptor; the mixed test passes by registration order | sol:F2 P1/high | W3-RD |
| T3-C5 | The only tests for llr_19_config.3/.5/.6/.7/.8/.9/.11 check default constants, never the required `Config` fields nor the help / completion / error consumers | terra:F1 P1/high | W3-RE |

## P2 / P3 — human gate

| Id | Defect | Finding | Proposed batch |
|---|---|---|---|
| T3-N1 | Context chain / merge tests assert only lower-bound lengths (llr_8_parse.6, root-to-leaf order) | sol:F3 P2/high | W3-RC |
| T3-N2 | `Last_Wins`: no case where a replaced value converts but fails a validator (llr_8_parse ~609-655) | sol:F4 P2/high | W3-RC |
| T3-N3 | UTF-8 `Run` tests discard the exit status, no handler spy | sol:F6 P2/high | W3-RC |
| T3-N4 | `Test_Parser_Error_Recovery`: no assertion, wrong tag (llr_12_help.3) | terra:F3 P2/high | W3-RC |
| T3-N5 | `Hook_Context` disposal after a point / between invocations untested (llr_3_hooks.5) | sol:F5 P2/high | W3-RD |
| T3-N6 | `Test_Description_Preserves_Non_Latin1` weakened (early return on standard, `Data_Error` swallowed on uxstring, stale XXX — `Get_Description` now returns `String_Type`) | opus:F3 P2/high | W3-RF |
| T3-N7 | Help width tests accept 2× the width; custom-order test asserts only non-empty output | opus:F4 P2/high | W3-RF |
| T3-N8 | Handler tests in `aclida_root_command_tests.adb` cite help epilogue / long-description LLRs (llr_12_help.9/.10) they never exercise | terra:F5 P2/high | W3-RF |
| T3-N9 | Three-provider registration test is `Assert (True)` while citing llr_20_shell.3 / .15 (precedence, provider pipeline) | terra:F2 P2/high | W3-RG |
| T3-N10 | Two env alias tests assert only "did not raise" while citing registration / resolution / pipeline / scope LLRs | terra:F4 P2/high | W3-RG |
| T3-N11 | 10 compile-time tautological asserts (`/= null` on a constant access, distinct enum literals, subtype-guaranteed); `With_Help_Hint` toggle is a no-op kept alive by `Test_Help_Hint_Toggle` | opus:F5 P3/high | W3-RF |

## Batches (one codeur-pi worker each, own worktree off `f0f3743`, tests only)

| Batch | Files (main) | Items |
|---|---|---|
| W3-RA | `aclida_typed_relationships_tests.adb` | T3-C1 |
| W3-RB | `aclida_types_constrained_strings_tests.adb` (+ a compile-must-fail probe for .6 if chosen) | T3-C2 |
| W3-RC | `aclida_conflict_resolution_tests.adb`, `aclida_execution_context_narrow_tests.adb`, `aclida_option_arity_tests.adb`, `aclida_utf8_argv_tests.adb`, `aclida_integration_tests.adb` | T3-C3 (+ N1-N4 if taken) |
| W3-RD | `aclida_cli_hooks_tests.adb` | T3-C4 (+ N5) |
| W3-RE | `aclida_unified_defaults_tests.adb` (+ new config tests) | T3-C5 |
| W3-RF | `aclida_help_tests.adb`, `aclida_help_pipeline_tests.adb`, `aclida_root_command_tests.adb`, `aclida_validation_callback_arg_ref_tests.adb`, `aclida_help_topic_tests.adb`, `aclida_error_tests.adb` | N6-N8, N11 (P2/P3 only) |
| W3-RG | `aclida_value_providers_tests.adb`, `aclida_env_tests.adb` | N9, N10 (P2 only) |
