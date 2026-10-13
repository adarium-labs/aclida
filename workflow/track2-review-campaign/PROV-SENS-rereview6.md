VERDICT: DO NOT SHIP (blocking findings: 2)

{
  "schema_version": 1,
  "reviewer": "pi/gpt-5.6-terra independent PROV-SENS re-review 6",
  "target": "git diff e892247..acb52e6 plus PROV-SENS-report.md Follow-up (A91)",
  "verdict": "do-not-ship",
  "findings": [
    {
      "id": "P1-POSITIONAL-ATTRIBUTION-IGNORES-COMMAND-SCOPE",
      "priority": "P1",
      "confidence": "high",
      "category": "sensitive-data-leak",
      "file": "libs/cli/src/aclida-cli-commands-root_command.adb:3449-3462,3517-3543",
      "statement": "Declared-sensitive positionals are not attributed to their resolved command: every Node_Argument, including command words, is mapped against one unscoped root-wide ordinal list.",
      "evidence": "Sensitive_Positional walks every Custom_Args entry without filtering Command_Id or the classified path (3449-3462), and Mark_Redacted_Values increments Positional_Slot for every AST Node_Argument (3537-3542). The final classified tree retains command words as positional nodes: Classify_Levels finds a subcommand from AST.Get_Argument(Tree, Words + 1) and then reparses with the longer path (3181-3249). Counterexample: declare child command `deploy` with its first positional `secret` marked Sensitive, no root positional, then run `app deploy s3cr3t --zzz`. The final tree contains Node_Argument `deploy`, then Node_Argument `s3cr3t`, before the unknown-option abort. Slot 1 is tested against the root-wide positional enumeration (which finds the child declaration) and redacts `deploy`; slot 2 has no declaration and leaves `s3cr3t` in the excerpt. A variadic or optional positional also makes this ordinal scheme unable to determine where subsequent declared slots begin. This is a direct pre-bind sensitive-value disclosure.",
      "suggested_fix": "Record positional ownership/location in the parser or bind the AST positional nodes against the resolved command path and declared arities before rendering. Exclude command words and honor optional/variadic positional arity. Add a failing-before/fixed-after regression for a sensitive child positional after a subcommand word, plus optional and variadic positional layouts."
    },
    {
      "id": "P1-FALLBACK-ALLOWLIST-LEAKS-KNOWN-SPELLING-VALUES",
      "priority": "P1",
      "confidence": "high",
      "category": "sensitive-data-leak",
      "file": "libs/cli/src/aclida-cli-commands-root_command.adb:3464-3496,3553-3560",
      "statement": "The conservative fallback both uses a root-global rather than active-command allowlist and deliberately leaves an unparsed sensitive token visible when its text equals any known option spelling.",
      "evidence": "Is_Known_Spelling iterates all Current_Root.Custom_Args (3477-3491), without consulting Classified_Path, level, Command_Id, or Inheritable, and only looks up bare command names directly under the root (3494). The fallback skips redaction for every token for which that function returns True (3555-3559). Thus an abort before a sensitive tail can expose a raw token equal to a known spelling: with declared sensitive `--token` and ordinary `--visible`, `app --zzz --token --visible` leaves both `--token` and the raw `--visible` visible after the unknown-option abort. More generally, an option declared only on an off-path subcommand is treated as known and likewise leaks. This contradicts the Follow-up claim that an unanalysed sensitive token cannot leak, and it is not the promised scope-aware allowlist.",
      "suggested_fix": "Derive the allowlist from the resolved classified path and its visibility rules, not all registrations. Do not exempt a token merely because it resembles an option when preserving that token can disclose an unclassified sensitive value; alternatively make the fallback redact every post-abort token and explicitly accept only the intended syntax spelling exposure. Add regression tests for a sensitive tail equal to a known active spelling and to an off-path subcommand spelling."
    },
    {
      "id": "P2-A91-MATRIX-OMITS-REQUIRED-CLUSTER-AND-SCOPE-CASES",
      "priority": "P2",
      "confidence": "high",
      "category": "test-gap",
      "file": "libs/cli/tests/src/aclida_constraint_diagnostics_tests.adb:1066-1183",
      "statement": "The new tests do not cover the requested clustered-short separate-value or subcommand-scope cases, and they do not exercise the positional/fallback failures above.",
      "evidence": "The only short test is attached `-ts3cr3t` (1110-1116), not clustered `-xov` or `-xo v`. Every A91 fixture is root-scoped: none registers a subcommand or uses Root.Add_Option/Add_Argument with a command identifier (1068-1183). The positional test is a single root positional (1124-1135), so it cannot detect command-word offset, optional/variadic positional attribution, or subcommand sensitivity. The fallback test proves only that `--token` is retained (1149-1154); it has no known-spelling-as-secret or off-path declaration case. The variadic test declares delimiters but provides no delimited value (1073-1088), and there is no optional-value test. Consequently the reported before/after matrix does not substantiate the A91 all-classification/scope claims.",
      "suggested_fix": "Add table-driven pre-bind tests for `=value`, separate values, `-xov`, `-xo v`, variadic continuation, delimited words, optional-value bare/attached forms, and same-spelling/scoped subcommand declarations. Assert secret absence and the expected non-sensitive tokens, and document which cases demonstrably failed before A91."
    }
  ],
  "checks": {
    "attribution": {
      "result": "fail",
      "evidence": "For options, Tag is the globally unique Custom_Args index: Build_Option_Definitions assigns D.Tag := I (root_command.adb:3141-3174), and Parse_With_Options copies Opt_Def.Tag for attached, separate, variadic-continuation, and bare optional-value nodes (parsing-parser.adb:649-658,669-676,690-699,727-737). Thus two command scopes do not collide for options. Positional attribution is nevertheless invalid for scopes and arity shapes (P1-POSITIONAL-ATTRIBUTION-IGNORES-COMMAND-SCOPE)."
    },
    "fallback": {
      "result": "fail",
      "evidence": "The abort location is stored from the lexer/parser diagnostic (root_command.adb:6041-6043), and the strictly-after range is appropriate for ordinary unknown-option and missing-value parser errors. Lexer rejection has an empty tree and still uses its diagnostic location. However, the allowlist is not active-command scoped and known-spelling sensitive tails leak (P1-FALLBACK-ALLOWLIST-LEAKS-KNOWN-SPELLING-VALUES). The fallback also intentionally over-redacts ordinary unclassified tail data whenever any argument is sensitive, so non-sensitive output is not byte-identical for that error shape."
    },
    "width_clip": {
      "result": "pass-with-test-gap",
      "evidence": "The new prefix map indexes 0 .. Line_0'Length and slices only when Hi >= Lo (diagnostics-rendering.adb:724-769), eliminating the previous display-width-sized string assignment. Avail is clamped to MIN_LINE_WIDTH, so a public Width smaller than one wide character cannot create a zero-column window (608). The displayed span columns are translated in display columns (771-796). The A91 test reaches stage 2 at width 24 and passed under wide_wide_string, but it asserts only non-empty output rather than clipped caret geometry."
    },
    "aorte_and_flow": {
      "result": "pass-for-reviewed-change",
      "evidence": "No new raising path was found in the revised stage-2 code for empty slices, zero-width characters, or the minimum public width. The Follow-up records the existing flow baseline as 300 unique error-only findings with no growth; this review did not rerun GNATprove."
    },
    "tests": {
      "result": "partial",
      "evidence": "gmake test passed (CLI 2188; all invoked library suites green). libs/cli/tests/scripts/run-all-backends.sh standard wide_wide_string passed, 2188/2188 on both backends. These successful runs do not cover the P1 cases or prove byte identity for non-sensitive post-abort tails."
    }
  }
}
