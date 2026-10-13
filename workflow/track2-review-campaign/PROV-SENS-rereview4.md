VERDICT: DO NOT SHIP (blocking findings: 2)

{
  "schema_version": 1,
  "reviewer": "pi/gpt-5.6-terra independent PROV-SENS re-review 4",
  "target": "git diff 0cc504d..232731d plus PROV-SENS-report.md Follow-up (A86)",
  "verdict": "do-not-ship",
  "findings": [
    {
      "id": "P1-PRE-BIND-PARSE-EXCERPT-LEAK",
      "priority": "P1",
      "confidence": "high",
      "category": "code-defect",
      "file": "libs/cli/src/aclida-cli-commands-root_command.adb:3427-3439,5974-6042",
      "statement": "A parse diagnostic emitted before argument binding can still print a declared-sensitive CLI value verbatim in its excerpt.",
      "evidence": "Completed calls Mark_Redacted_Values, but that routine learns tokens solely from Run_Locations. Run_Locations is populated only during the later binding phase. A parser failure returns at 5974-6042 before that phase. For example, with a declared-sensitive --token option, `app --token s3cr3t --does-not-exist` follows Error_Unknown_Option to Emit_Unknown_Option and then Emit_Diagnostic; the unknown-option excerpt contains the complete Current_Run.Argv but Run_Locations is empty, so it renders `app --token s3cr3t --does-not-exist`. The same structural problem applies to any pre-bind parser diagnostic whose argv contains an already supplied sensitive value, including an attached `--token=s3cr3t` or `-ts3cr3t` before the faulty token. This contradicts llr_15_diagnostics.14's `any command-line excerpt` / `every value token` contract and the Follow-up claim that Completed covers every diagnostic path.",
      "suggested_fix": "Determine and mark sensitive value argv locations before emitting parse diagnostics (from the parsed AST/classified tokens and visible declarations), or give Completed a parse-stage location source. Add complete-stderr regression tests for an unknown option after separate and attached sensitive values, including a provider-effective-sensitive case where applicable."
    },
    {
      "id": "P1-UNICODE-DISPLAY-WIDTH-ALIGNMENT",
      "priority": "P1",
      "confidence": "high",
      "category": "code-defect",
      "file": "libs/cli/src/aclida-cli-diagnostics-rendering.adb:143-145,572-623",
      "statement": "Snippet geometry measures Wide_Wide_String code points rather than terminal display columns, so carets after a wide non-sensitive token are misaligned on wide backends.",
      "evidence": "Build_Line advances by WW_Length, which is To_Wide_Wide_String(S)'Length, and Char_Columns advances by one per non-quoted character. Neither uses terminal/Unicode display-width measurement. Thus, for an excerpt containing a CJK-width non-sensitive token before `***` or a later span, the printed token consumes two terminal columns while Starts/marker rows reserve one; the later caret is one column early per wide character. The A86 Quoted parameter correctly preserves the old non-sensitive quoting decision (`Needs_Quotes(Txt)`) and prevents an extra quote column for redacted `***`, so it does not shift ordinary quoted tokens and the ASCII byte-exact tests pass. It does not solve display width. llr_15_diagnostics.14 nevertheless requires carets and underlines to align with the redacted excerpt, without excluding wide backends.",
      "suggested_fix": "Use the project Unicode display-width primitive consistently for line construction, token starts, and span columns (including quoted/control-character representations), then add wide_wide_string assertions with a double-width non-sensitive token before, on, and after a redacted token."
    }
  ],
  "checks": {
    "coverage": {
      "result": "fail",
      "evidence": "Post-bind validation/relationship paths mark every recorded sensitive location, including repeated occurrences, positional values, variadic values, and delimited fields. Attached forms intentionally redact their entire argv token, which is acceptable under explicit A86 but hides the option spelling and makes a span over that token necessarily describe `***`, not the original option. Token-index marking correctly does not redact an unrelated token merely because it contains the same text. The pre-bind parse path in P1-PRE-BIND-PARSE-EXCERPT-LEAK is not covered."
    },
    "completion_before_render": {
      "result": "partial",
      "evidence": "All normal Root_Command emission funnels use Completed before Render (root_command.adb:199-235), but completion cannot redact what has not yet reached Run_Locations. Therefore the claimed every-path property is false for parser exits."
    },
    "alignment_and_non_sensitive_compatibility": {
      "result": "fail",
      "evidence": "The redacted ASCII marker is geometrically self-consistent, and the Quoted argument retains the previous Needs_Quotes behavior for non-redacted tokens. However, display width is not handled, as in P1-UNICODE-DISPLAY-WIDTH-ALIGNMENT. The strengthened ASCII non-sensitive validator/conversion tests are byte-exact, but they do not exercise wide display columns."
    },
    "spans_and_masking": {
      "result": "pass",
      "evidence": "The A84 suppression is reverted: Point_At_Argument emits the word/value spans again (root_command.adb:3558-3584); sensitive conversion paths restore their spans and suggestions (root_command.adb:4422-4463,4525-4558); and sensitive option arity restores its word span (root_command.adb:6768-6775). Messages remain A84-generic. This satisfies the llr_15_diagnostics.7 reconciliation for post-bind relationship and typed-rule diagnostics."
    },
    "requirements": {
      "result": "partial",
      "evidence": "llr_15_diagnostics.14 (requirements/llr/llr_15_diagnostics.yaml:369-390) has one normative `shall` and is testable. The new three tests cover a mutual exclusion, a typed value condition, and attached forms, but do not cover the stated all-excerpt guarantee across parser/unknown-option, arity, conversion, validator, repeated, variadic, delimited, positional, or wide-alignment cases. The .7 decision cleanly documents that A86 splits redaction into .14 while retaining .7's mandatory span contract."
    },
    "aorte": {
      "result": "pass-with-known-baseline-failure",
      "evidence": "The diff adds no exception handler or exception-based control flow. Redacted is deduplicated and contains at most one entry per argv token even when Run_Locations has multiple values for that token; its cardinality is therefore bounded by argv. `tools/prove.sh cli -- -k --mode=flow` still exits 1 on the repository's known KI-039 SPARK baseline; the A86 follow-up records the unchanged baseline as 300 unique error-only findings. No new flow diagnostic is attributable to the changed Diagnostics/Rendering/Root_Command code, whose relevant packages are SPARK_Mode => Off."
    },
    "tests": {
      "result": "pass",
      "evidence": "`gmake test` exited 0. `libs/cli/tests/scripts/run-all-backends.sh standard wide_wide_string` exited 0: 2178/2178 tests passed on each requested backend. The run emitted non-fatal linker deployment-target warnings; the backend script also printed an initial transient `file alire not found` message before its standard suite, but its final summary was successful."
    }
  }
}
