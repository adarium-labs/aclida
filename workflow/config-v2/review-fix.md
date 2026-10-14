# config-v2 — review-fix report

Review-fix worker, branch `track2/config-v2`, code commit `e70a365`
(`fix(cli): prove suggestion collectors and totalize Compose_Identity`),
parent `f8c8545`. One attempt, both findings addressed.

Tooling note: Serena could not be activated in this session — the MCP
`activate_project` requires a `session_id` the harness did not provide, and the
direct `serena_*` tools answered “No active project”. Per the project fallback
rule, all code work used plain `read`/`edit`/`bash`; Alire was used for every
build and proof (`alr exec -- gnatprove`, never bare `gnatprove`). No
requirements file was touched.

## F1 — suggestion collector proof bypass (P0)

**What changed** (`libs/cli/src/aclida-cli-suggestions.adb`)

- `Collect_Command` / `Collect_Option` bodies are no longer
  `SPARK_Mode => Off`: they are now analysed and **prove** their
  `Post => Count <= Suggestion_Count'Last` and `Always_Terminates`
  (4 and 5 checks). The counting loop carries
  `pragma Loop_Invariant (Count <= I - Buffer'First)`, so the bound is
  established from the bounded buffer itself instead of being assumed.
- Policy filtering (`Distance <= Limit`), bounded-buffer insertion
  (`Insert_Sorted`, already proved) and counting all run in SPARK.
- `Strip_Prefix` / `Get_Prefix` moved into SPARK and prove (5 and 3 checks);
  they use only `Length` / `Element` / `Slice` / `To_String_Type`.
- Only the edit-distance computation stays `SPARK_Mode => Off`:
  `Edit_Distance` / `Edit_Distance_Case_Insensitive` wrap the third-party
  `Distance.Textual.Damerau_Levenshtein` generic. Their declarations remain in
  SPARK (package spec is `SPARK_Mode On`) and claim **nothing beyond the
  `Natural` result** — no postcondition — so the proved collectors assume no
  property of the returned distance. A body comment states exactly why they are
  Off.

No `pragma Assume`, no `Annotate (GNATprove, …)`, no suppressed check.

**Proof result** (gate 2): `Collect_Command` proved (4 checks),
`Collect_Option` proved (5), `Suggest_Command` proved (3),
`Suggest_Option` proved (3). Zero unproved checks in `Collect_*` / `Suggest_*`.
The only unproved checks reported on the unit are the four pre-existing ones
inside the third-party generic instantiation:

```
distance-textual-damerau_levenshtein.adb:78:72: medium: overflow check might fail, cannot prove upper bound for Curr_Row (J_Pos - 1) + 1, in instantiation at aclida-cli-suggestions.adb:23
distance-textual-damerau_levenshtein.adb:87:90: medium: overflow check might fail, cannot prove upper bound for Index_Type'Pos (Right'First) + J_Pos, in instantiation at aclida-cli-suggestions.adb:23
distance-textual-damerau_levenshtein.adb:88:77: medium: overflow check might fail, cannot prove upper bound for Index_Type'Pos (Left'First) + I_Pos, in instantiation at aclida-cli-suggestions.adb:23
distance-textual-damerau_levenshtein.adb:126:64: medium: loop invariant might fail in first iteration, cannot prove Prev_Row (K) <= Max_Length, in instantiation at aclida-cli-suggestions.adb:23
```

These are outside this crate’s proof scope and excluded per the task statement.

## F2 — Compose_Identity totality (P1)

**What changed** (`libs/cli/src/aclida-cli-i18n.adb`, `aclida-cli-i18n.ads`)

- Added the expression function
  `Can_Append (Left, Right) return Boolean is (Length (Left) <= Natural'Last - Length (Right))`.
- The loop is restructured to build each piece once (parameter substitution or
  the verbatim character) and append it through a single guarded site:
  ```
  if not Can_Append (Result, Piece) then
     return Template;
  end if;
  Result := Result & Piece;
  ```
  Each concatenation length precondition is therefore discharged from the
  guard; the three previous “precondition might fail” findings are gone.
- The public API is unchanged (no new precondition, no requirement change).
  Ordinary inputs are byte-identical: the piece/`Skip` semantics are preserved
  exactly.

**Defined overflow behaviour**: a composition that would exceed
`Natural'Last` is not representable as a `String_Type`; the function returns
the selected template **unchanged** (the untranslated source) instead of a
truncated substitution, and never raises. This is documented in the
`Compose_Identity` spec comment and the body. It is consistent with the
`llr_16_i18n.7` Post as written: that Post only constrains the
`Param_Count = 0 and Kind /= Message_Plural` case, which returns before any
append, so its antecedent is false on the overflow path. The prose replacement
rule is only satisfiable for representable results, which is exactly the
guarded domain; the fallback is the total extension for the rest. No
requirement edit was needed.

**Proof result** (gate 2): `Compose_Identity` proved (11 checks),
`Can_Append` proved (1), `Scan_Token` proved (23). Zero unproved checks.

## Gate results (raw)

| # | Command | Result | Verdict |
|---|---------|--------|---------|
| 1a | `cd libs/cli && alr build` | `Success: Build finished successfully in 9.17 seconds`; zero compiler messages | PASS |
| 1b | `cd libs/cli && alr build --release` | `Success: Build finished successfully in 18.97 seconds`; zero compiler messages | PASS |
| 2 | `alr exec -- gnatprove -P aclida_cli.gpr --no-subprojects --level=2 -u aclida-cli-suggestions.adb aclida-cli-i18n.adb` | 0 unproved in `Collect_*`, `Suggest_*`, `Compose_Identity`; 4 unproved all inside the third-party distance generic (listed above) | PASS |
| 3 | `tools/prove.sh cli -- -k --mode=flow` | base `config-v2-base` (`42f0ddf`, based on `448ca2f`): 1305 diagnostic lines / 302 unique (kind-inclusive key) / **300 error-only**; after: identical; `diff` of unique `(file,message)` sets → IDENTICAL | PASS (no growth) |
| 4 | `gmake test` | cli 2113/2113, 0 failed, 0 unexpected (docgen 311, style 182, reflow 87, common 90, terminal 28 also /0) | PASS |
| 5 | `libs/cli/tests/scripts/run-all-backends.sh` | standard, wide_string, wide_wide_string, vss, uxstring — each 2113/2113, `Failed Assertions: 0`, `Unexpected Errors: 0`; help-surface + negative + string-regex probes ok on each | PASS |
| 6 | `gmake format && git diff --exit-code` | format no-op; clean tree after report commit | PASS |
| 7 | `tools/i18n_extract/scripts/regen_pot.sh --check --no-build` | `libs/cli/po/aclida_cli.pot is up to date` (228 framework entries, 30 application-catalogue sites) | PASS |
| 8 | `gmake trace-check` | `52 file(s): 0 error(s), 0 warning(s)` | PASS |

### Gate 3 detail

Both sides measured with the same parser
(`^<file>.ad[bs]:<line>:<col>: <kind>: <message>$`). The recorded
`workflow/config-v2/validate.md` baseline is “301 unique / 1304 diagnostic
lines / 300 error-only” by the validator’s parser; the absolute totals differ by
one because the validator’s keying dropped one non-error row (the `warning:` in
`aclida-cli-help-builder.adb:164` and/or the `medium:` implicit termination in
`aclida-cli-arity.adb:407`). Under one consistent parser, before = after:

- base: 1305 lines, 302 unique `(file, message)`, 300 error-only
- after: 1305 lines, 302 unique `(file, message)`, 300 error-only
- `diff` of the sorted unique sets: **identical** (full set and error-only set)
- no diagnostic in the two touched files (`aclida-cli-i18n.*`,
  `aclida-cli-suggestions.adb`)

The extra relative to 301/1304 is pre-existing in the baseline tree, not
introduced by this change.

### Gate 6 detail

`gmake format` rewrote nothing (`FORMAT_EXIT=0`) and `git diff` contained only
the uncommitted fix. After committing the fix and this report,
`gmake format && git diff --exit-code` exits 0 on a clean tree.
