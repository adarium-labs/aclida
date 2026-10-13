VERDICT: DO NOT SHIP (blocking findings: 2)

{
  "schema_version": 1,
  "reviewer": "pi/gpt-5.6-terra independent PROV-SENS re-review 5",
  "target": "git diff 232731d..e892247 plus PROV-SENS-report.md Follow-up (A89)",
  "verdict": "do-not-ship",
  "findings": [
    {
      "id": "P1-PREBIND-SCAN-DOES-NOT-MATCH-PARSER",
      "priority": "P1",
      "confidence": "high",
      "category": "sensitive-data-leak",
      "file": "libs/cli/src/aclida-cli-commands-root_command.adb:3435-3453,3498-3508,3522-3535",
      "statement": "The pre-bind scanner does not model the parser's option resolution or value capture, so it can leave declared-sensitive option values visible in pre-bind excerpts.",
      "evidence": "The scanner resolves a spelling by the first matching declaration in all Custom_Args (Long_Index/Short_Index), with no command-path, level, or inheritable filtering. Per-command registration permits the same spelling on different commands (root_command.adb:1313-1345), whereas the real parser builds definitions only for the resolved path and tags them by level (root_command.adb:3133-3166). Therefore a root non-sensitive --token registered before a subcommand-sensitive --token makes `app sub --token s3cr3t --bad` select the root declaration and expose s3cr3t in the unknown-option diagnostic; reversing sensitivities wrongly redacts the non-sensitive subcommand value. Separately, the scanner always consumes exactly one separate word (3506-3507, 3532-3533). The parser consumes every consecutive bare word of a variadic option up to Max_Values (parsing-parser.adb:704-743), so `--token secret-1 secret-2 --bad` redacts only secret-1 and leaks secret-2. This directly contradicts llr_15_diagnostics.14's every-value-token rule. Exact long-name matching means user option abbreviations are not supported by this parser and are not an additional case.",
      "suggested_fix": "Reuse the already classified parser definitions/AST locations for a parse-stage redaction set, or make the scanner consume exactly the same resolved declarations, optional-value rule, word-capture/arity rule, delimiter rule, `--` rule, and command-level visibility as the parser. Add complete-stderr tests for separate, equals, attached and clustered short forms; repeated and delimited values; variadic values; `--`; and sensitive/non-sensitive same-spelling declarations on root and subcommand. Assert the cases fail before the correction."
    },
    {
      "id": "P1-DISPLAY-WIDTH-STAGE2-INDEXES-CODEPOINTS-AS-CELLS",
      "priority": "P1",
      "confidence": "high",
      "category": "aorte-and-rendering-defect",
      "file": "libs/cli/src/aclida-cli-diagnostics-rendering.adb:128-136,721-759",
      "statement": "Stage-2 clipping treats display-column positions as Wide_Wide_String indexes; combining input can raise Constraint_Error and wide input clips/maps spans at wrong code points.",
      "evidence": "A89 correctly changes Needed_Width to Cell_Width(Line_0), but stage 2 allocates `Full : WWS (1 .. Total)` where Total is that display width, then assigns `Line_0` using its code-point length (728). A line containing combining marks has Line_0'Length > Cell_Width(Line_0); if it needs stage 2 (for example, enough ordinary text after an `e` + combining mark), `Full (1 .. Line_0'Length)` exceeds Full and raises Constraint_Error. For CJK/emoji, Total is larger than the code-point length, so Start/Stop/Inner_Lo/Inner_Hi (display columns) slice a code-point array and identify the wrong characters/spans. This is also inconsistent with Reflow's cluster-based Umwi measurement (aclida-reflow.adb:40-63); calling Umwi.Count one code point at a time in Cell_Width (128-136) cannot preserve grapheme/emoji-selector/modifier width semantics. The new CJK and combining tests only exercise the fitting path and do not reach this code.",
      "suggested_fix": "Keep a display-column-to-code-point (preferably Umwi-cluster) boundary map for stage 2; slice only at a cluster boundary, and translate spans through that map. Allocate rendered text by code-point length, never display width. Measure labels and all geometry with the same complete-string/cluster Umwi configuration used by Style/Reflow. Add narrow-width tests covering CJK, emoji/ZWJ or modifier sequences, combining marks, and quoted controls (including `\\xHH`), with stage-2 clipping and exact marker positions."
    },
    {
      "id": "P2-DECLARED-SENSITIVE-POSITIONAL-STILL-LEAKS-PREBIND",
      "priority": "P2",
      "confidence": "high",
      "category": "requirement-gap-and-sensitive-data-leak",
      "file": "requirements/llr/llr_15_diagnostics.yaml:369-390; libs/cli/src/aclida-cli-commands-root_command.adb:3423-3429,3483-3545",
      "statement": "The newly stated pre-bind limitation leaves a declared-sensitive positional value exposed by a parser diagnostic.",
      "evidence": "llr_15_diagnostics.14 still normatively says that a sensitive argument replaces every value token in any command-line excerpt, then narrows pre-bind knowledge to declared-sensitive options. The implementation exits the argv scan at `--` and has no positional-slot handling. Thus a parse error after a declared-sensitive positional can render that raw positional in its argv excerpt. This is a remaining direct secret-disclosure path, not merely a provider-sensitivity timing limitation, so P2 is the minimum appropriate severity. The full general solution requires parser-equivalent command/arity resolution, but a cheap partial rule exists for a resolved command with fixed preceding positional arities: determine the positional slots after option capture (and after `--`) and redact a declared-sensitive fixed slot. That would close common fixed-arity cases while retaining an explicit limitation only for ambiguous/variadic layouts.",
      "suggested_fix": "Do not accept the broad positional exception as satisfying the existing `any command-line excerpt` statement. At minimum implement and test fixed-arity declared-sensitive positional slots, and either complete parser-stage positional location derivation or obtain an explicit human-approved requirement exception with its risk documented."
    },
    {
      "id": "P2-A89-TEST-MATRIX-DOES-NOT-PROVE-THE-CLAIM",
      "priority": "P2",
      "confidence": "high",
      "category": "test-gap",
      "file": "libs/cli/tests/src/aclida_constraint_diagnostics_tests.adb:882-1050",
      "statement": "The five A89 tests do not cover the stated pre-bind or display-width matrix, and consequently cannot demonstrate that every requested case failed before the fix.",
      "evidence": "The two pre-bind tests cover only a root long required option in separated form. No new test covers `--opt=value`, `-o v`, `-ov`, clusters, repeats, delimited values, `--`, optional-value options, variadic 1..N capture, subcommand scope, or the declared-sensitive positional limitation. The two alignment tests are fitting excerpts and cover CJK and one combining sequence only; there is no emoji, control-image, standard-UTF-8-specific, or stage-2 clipping test. The Follow-up's before/after table establishes failure only for its two parser and two fitting-width cases, not these omitted cases. Existing ASCII goldens and the passing backend runs provide useful regression evidence, but they do not prove the advertised all-form pre-bind guarantee or byte identity for every non-sensitive ASCII rendering path.",
      "suggested_fix": "Add a table-driven parse-diagnostic suite that executes every supported spelling/capture/scope/end-marker case and asserts both secret absence and correct non-sensitive visibility, plus width tests that force both clipping stages. Record a demonstrated pre-fix failure for each new regression test."
    }
  ],
  "checks": {
    "prebind_redaction": {
      "result": "fail",
      "evidence": "`--` is correctly a scan stop (root_command.adb:3488-3489), matching the parser's post-delimiter positional behavior, but the scanner is not parser-equivalent for command scope or variadic capture (P1-PREBIND-SCAN-DOES-NOT-MATCH-PARSER). The parser uses exact long-name equality, so option abbreviation is unsupported rather than untested. Optional-value options are also not modeled: a bare optional occurrence must not consume the next argv token (parsing-parser.adb:650-668), while the scanner always consumes it; this wrongly redacts a positional/unknown option after a sensitive optional option, violating the stated non-sensitive-unchanged behavior. Delimited input is one argv word and is handled only in that limited sense."
    },
    "display_width": {
      "result": "fail",
      "evidence": "The fitting-path Starts/Char_Columns changes improve simple CJK and combining alignment and preserve the existing ASCII representation. Control-image width remains four in quoted geometry. However, P1-DISPLAY-WIDTH-STAGE2-INDEXES-CODEPOINTS-AS-CELLS makes clipped Unicode output unsafe/incorrect, and per-code-point Umwi.Count is not the consistent complete-string cluster measurement used by Reflow. Standard backend UTF-8 decoding is exercised by the A89 test helpers and passed, but neither that nor the other backend runs covers the defective clipping path."
    },
    "aorte": {
      "result": "fail",
      "evidence": "No new exception handler is used as control flow, and the argv loop advances monotonically over the finite vector. Nevertheless, P1-DISPLAY-WIDTH-STAGE2-INDEXES-CODEPOINTS-AS-CELLS introduces a reachable bounds check failure for combining text in stage 2. `tools/prove.sh cli -- -k --mode=flow` exited 1 at the known KI-039 baseline and produced 1,303 error lines / 300 unique normalized error-only findings, so the requested flow-set count remains 300; that baseline does not establish this SPARK_Mode Off renderer's AoRTE safety."
    },
    "tests": {
      "result": "partial",
      "evidence": "`libs/cli/tests/scripts/run-all-backends.sh standard wide_wide_string uxstring` passed: 2,183/2,183 tests on each requested backend. `gmake test` could not run in this worktree: its first `libs/cli/tests` Alire invocation failed with `ERROR: old file alire.toml does not exist` (exit 2), before a test suite executed. The tests that did run do not cover the findings above."
    }
  }
}
