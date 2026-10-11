# R2 report — broad `--@covers` re-tagging of the `libs/cli` test suite

Worker: codeur-pi. Worktree `~/.paseo/worktrees/17iq30tk/track2-r2`, branch
`track2/r2-retag`, from `track2/w2-integration` @ `448ca2f`. One attempt.

Packet: `workflow/track2-review-campaign/R2-packet.md`.

Commit: `2fc77db80112a64193d9cf6edc9e230e51cb231c` — `test(cli): routine-level --@covers tags across the cli suite`
(comments only; no test logic, assertion or registration change).

## Method (read this before the numbers)

The census was recomputed on this branch with the W3 scripts
(`workflow/track2-review-campaign/W3-census/{extract_inventory,load_requirements,census_tags}.py`).
The stale W3 `inventory.json` (built at `f0f3743`) no longer matched the W3-edited
sources; rebuilt at `448ca2f` it reports **2053** registered test routines (vs the
runner's 2067 table-driven cases) and **0** routines without a tag.

What the change does, routine by routine:

1. **Suite-banner resolution (823 in-scope routines).** Every routine that carried a
   `--@covers …` followed by `(covers inherited from the suite banner above; review)`
   got its own **routine-level** tag and the note line was deleted. The tag keeps the
   requirement set of the banner group it belonged to (the group is the publisher's
   declared feature set for that registration block). This satisfies rule 4 — no
   routine depends on a banner tag any more, and the evidence is now attached to the
   routine. **It is not a per-routine narrowing**; see "Routines that still look wrong".
2. **`aclida_root_command_tests.adb` (the 63 blanket tags, packet obligation).** All 63
   `llr_12_help.9 llr_12_help.10` tags were replaced with the statement the routine
   actually exercises (`llr_1_cmd.11`, `llr_1_cmd.16`, `llr_12_help.1/.8/.9/.10/.11`,
   `llr_7_exit_codes.16`) or an explicit `none:` reason. The two handler tests keep their
   W3-RF `none:` reason.
3. **`aclida_concrete_conditions_effects_tests.adb` (59 routines).** The banner
   `llr_5_validation_callback_arg_ref.1` (callback access types) does not describe the
   file; the routines test logical condition composition (`llr_9_val.14`), reusable
   effects (`llr_9_val.15`) and rule-based validation (`llr_9_val.16`), mapped by routine
   name.
4. **`--@covers none:` routines** were left as-is (they already carry a justified reason;
   see the grouped reasons below).
5. **Excluded files were not touched** (config-v2 parallel rewrite): no diff under the
   nine files in the packet's SCOPE list.

No test logic, assertion, registration or `@relation` comment changed. `git diff`
over `libs/cli/tests/src` contains comment lines only.

## Before / after census (same scripts, `448ca2f` → working tree)

| Census item | Before | After |
|---|---:|---:|
| registered test routines | 2053 | 2053 |
| routines with no `--@covers` tag | 0 | 0 |
| routines tagged `--@covers none:` | 259 | 275 |
| routines carrying an inherited/suite-banner tag | **875** | **52** (all in excluded files) |
| routines carrying a routine-level tag | 1178 | 2001 |
| `--@covers` lines in `libs/cli/tests/src` | 2069 | 2069 |
| tag ids not found in `requirements/` | 0 | 0 |
| tag ids on non-test-verified LLRs | 0 | 0 |
| test-verified LLRs (index) | 411 | 411 |
| reached **only** by inherited tags | **54** | **6** (all in excluded files) |
| reached only by routine-level tags | 138 | 246 |
| reached by both | 74 | 14 |
| reached by no cli tag | 145 | 145 |

The 6 still-inherited LLRs are `llr_13_help_topics.3/.5/.6/.7/.8/.9`; their only
evidence sits in `aclida_help_topic_tests.adb`, which config-v2 rewrites (excluded).

## `none:` reasons (after), grouped

| count | payload (reason) |
|---:|---|
| 251 | `TAG-GAP, no requirement cited by the legacy test` |
| 3 | `RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033)` |
| 2 | `BACKLOG, verifies FUNC-HOOK-005 migrated to llr_3_hooks_backlog.1` |
| 1 | `TAG-GAP (---invalid classification not specified by any requirement; pins current lexer behavior)` |
| 2 | handler dispatch is governed by the review-verified `llr_1_cmd.9` (existing W3-RF reason) |
| 2 | built-in flag deferred registration is governed by the review-verified `llr_1_cmd.12` / `llr_1_cmd.15` |
| 2 | deferred built-in registration is governed by the review-verified `llr_1_cmd.12` / `llr_1_cmd.15` |
| 2 | built-in flag conflict resolution is governed by the review-verified `llr_1_cmd.15` |
| 2 | the built-in version flag is governed by the review-verified `llr_1_cmd.10` |
| 6 | root author metadata has no test-verified requirement (`llr_21_command_ir_json_dump.14` covers only JSON emission) |
| 5 | arbitrary root metadata has no requirement |

(The census counts a routine as a gap routine, so the payload-occurrence counts above
sum to 273 while the census reports 275 gap routines; two routines carry more than one
`none:` tag.)

## LLRs that GAINED routine-level evidence (48)

These were reached **only** by inherited tags before and now have routine-level tags:

`llr_11_constrained_enumerations.5/.6/.7/.8`, `llr_12_help.10`, `llr_12_help.16`,
`llr_15_diagnostics.1/.4/.6/.9/.12`, `llr_17_env.10/.11/.12/.13/.16/.17/.25`,
`llr_18_env_prefix_binding.1/.2/.3/.4/.5/.6/.7/.8`, `llr_20_shell.22/.23`,
`llr_21_command_ir_json_dump.5/.6/.7/.9/.10/.11/.18/.19/.21`,
`llr_7_exit_codes.2/.4/.6/.8/.11/.12`, `llr_8_parse.14`, `llr_8_parse.19`,
`llr_9_val.7`, `llr_9_val.12`, `llr_9_val.16`.

## LLRs that LOST all test evidence

**0.** `gmake trace-check` is `0 error(s), 0 warning(s)` before and after, and the
"reached by no cli tag" count is unchanged at 145, so no statement lost its last
citation. The 48 gained LLRs all kept (and now own) routine-level evidence.

## Routines / files that still look wrong (rule 1 — listed, not fixed)

These in-scope routines now carry a routine-level tag whose requirement set is the
old banner's, which is broader or narrower than what the routine asserts. They need a
per-routine narrowing pass in a follow-up:

- `aclida_cli_parsing_lexer_tests.adb` (59): banner `llr_8_parse.45–.49` (optional-value
  declaration, implicit values, default independence, empty element, empty arity);
  the routines tokenize general command lines, clusters, `--`, `++`, special chars.
- `aclida_cli_parsing_parser_tests.adb` (43): banner `llr_8_parse.48/.49` (empty
  element / empty arity); the routines parse general command lines into the AST.
- `aclida_command_options_tests.adb` (45): banner `llr_8_parse.14/.15` (visibility,
  global flags); the routines build options, aliases, matching and values.
- `aclida_command_tests.adb` (42): banner `llr_8_parse.7/.8` (subcommand-vs-positional
  priority, `--` delimiter); the routines test the command registry/hierarchy/modes.
- `aclida_integration_tests.adb` (45): banner `llr_12_help.3` (help section structure);
  the routines are end-to-end parse→resolve→execute, error, hook and validation
  integration.
- `aclida_arity_tests.adb` (38): banner carries arity + delimiter + occurrence ids
  together; routines test one aspect each.
- `aclida_application_diagnostics_tests.adb` (4): each routine cites the whole
  diagnostics + hook banner set.
- `aclida_constraint_introspection_tests.adb` (15) and `aclida_typed_env_vars_tests.adb`
  (43): per-group banners, finer than the blanket files but still multi-statement.
- 251 `TAG-GAP` legacy routines (completion 65, posix-compliance 51, error 26,
  suggestions 21, constrained-numeric 76, unicode/utf8 12, hooks 2, integration 1):
  they cite no test-verified statement; many plausibly exercise
  `llr_20_shell.*` / `llr_8_parse.*` and should be retagged, but the statement they
  verify was not identified in this pass.

Carried test-quality findings from the W3 census (not touched here, rule 1):
`aclida_typed_relationships_tests.adb` — all 16 routines assert only
`Assert (True, …)` (W3-P1); the 3 no-assertion routines
(`aclida_command_serialization_tests.adb:1227/1375`,
`aclida_integration_tests.adb:1444`).

## Excluded files — remaining gaps (follow-up)

Untouched by SCOPE; still carrying inherited banner tags and/or gaps:

| file | remaining |
|---|---|
| `aclida_help_topic_tests.adb` | 31 inherited tags; 6 LLRs (`llr_13_help_topics.3/.5/.6/.7/.8/.9`) still reached only through the banner |
| `aclida_parse_diagnostics_tests.adb` | 14 inherited tags (`llr_8_parse.17/.18/.33/.34/.35/.39/.40/.41`) |
| `aclida_completion_runtime_tests.adb` | 4 inherited tags (`llr_20_shell.28/.29`) |
| `aclida_help_tests.adb` | 3 inherited tags (`llr_12_help.4`) |
| `aclida_error_tests.adb` | 26 `--@covers none: TAG-GAP` routines |
| `aclida_suggestions_tests.adb` | 21 `--@covers none: TAG-GAP` routines |
| `aclida_unified_defaults_tests.adb`, `aclida_help_facade_tests.adb`, `aclida_cli_tests.adb` | no tag gap |

## Raw gate counts

1. `cd libs/cli/tests && alr build` — `Success: Build finished successfully`.
2. `gmake test` — exit 0; per suite (Total / Failed Assertions / Unexpected Errors):
   - cli 2067 / 0 / 0
   - docgen 311 / 0 / 0
   - style 182 / 0 / 0
   - reflow 87 / 0 / 0
   - common 90 / 0 / 0
   - aclida_terminal 28 / 0 / 0
3. `gmake trace-check` — `52 file(s): 0 error(s), 0 warning(s)`.

`gmake signoff` / `requirements/signoffs.yaml` were not run or written.
