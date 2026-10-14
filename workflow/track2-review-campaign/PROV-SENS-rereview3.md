VERDICT: DO NOT SHIP (blocking findings: 2)

{
  "schema_version": 1,
  "reviewer": "pi/gpt-5.6-terra independent PROV-SENS re-review 3",
  "target": "git diff 04d20bc..0cc504d",
  "verdict": "do-not-ship",
  "findings": [
    {
      "id": "P1-RELATIONSHIP-SPAN-LEAK",
      "priority": "P1",
      "confidence": "high",
      "category": "code-defect",
      "file": "libs/cli/src/aclida-cli-commands-root_command.adb:4017-4026,4035-4045,4106-4125",
      "statement": "A typed relationship involving a sensitive CLI argument can still render argv, and therefore disclose that argument's raw value.",
      "evidence": "A84 suppresses spans only in Point_At_Argument for a sensitive argument (:3537-3556), but Constraint_Diagnostic calls Point_At_Word directly for Role_Present / Role_Forbidden arguments (:4017-4026, :4035-4045, :4106-4125). Point_At_Word unconditionally adds a span whenever the argument has a CLI location (:3749-3759). For example, a relationship violation involving `--token s3cr3t` as a present/forbidden condition and another option emits a span on an option word; the renderer's command-line snippet includes the complete argv and hence `s3cr3t`. The A84 table's claim that typed relationship messages are safe because Point_At_Argument suppresses sensitive conditions is incomplete: presence/forbidden roles do not use that routine. This violates llr_20_shell.14's requirement to suppress the raw value in every error message and diagnostic when the target argument is sensitive. No regression test covers this path.",
      "suggested_fix": "Make constraint diagnostic span construction sensitive-aware for every involved sensitive CLI argument, and ensure a diagnostic with any sensitive argv value cannot cause the renderer to echo that value. Add sensitive CLI relationship tests for value and presence/forbidden involvement, asserting the complete stderr omits the secret."
    },
    {
      "id": "P1-SPAN-LLR-CONFLICT",
      "priority": "P1",
      "confidence": "high",
      "category": "requirements-conflict",
      "file": "libs/cli/src/aclida-cli-commands-root_command.adb:3532-3556",
      "statement": "The blanket sensitive-argument span suppression intentionally loses span information required by the current diagnostics LLR, without an approved requirement exception or amendment.",
      "evidence": "Point_At_Argument now skips all spans whenever Args.Is_Sensitive is true (:3537-3556), including typed value-condition diagnostics. llr_15_diagnostics.7 requires that the framework “shall give an error of a relationship or typed rule one span per involved argument that has a token” and specifically that “a condition on a value (typed comparison or range): a span on the value token of that argument”. Thus the security-driven change avoids argv disclosure but conflicts with the existing mandatory span contract; it does lose required diagnostic information. The source requirement needs an explicit sensitive-value exception/reconciliation before this behavior can be accepted.",
      "suggested_fix": "Amend or split llr_15_diagnostics.7 with an approved sensitive-value exception, and add a test documenting the selected redacted diagnostic shape."
    },
    {
      "id": "P2-NON-SENSITIVE-BYTE-IDENTITY-TEST-GAP",
      "priority": "P2",
      "confidence": "high",
      "category": "test-gap",
      "file": "libs/cli/tests/src/aclida_value_providers_tests.adb:1095-1128",
      "statement": "Test_Non_Sensitive_CLI_Messages_Verbatim does not establish the claimed byte-identical non-sensitive behavior.",
      "evidence": "The validator case asserts only that stderr contains `port 12345 is not allowed` (:1114-1117), and the conversion case only that stderr contains `is not an integer` (:1123-1126). Neither compares the complete stderr nor asserts the command-line snippet, labels, or suggestions. The target diff contains no e2e golden changes, which is good evidence for existing covered scenarios, but this named regression guard does not itself cover byte identity as claimed.",
      "suggested_fix": "Compare complete captured stderr with exact expected diagnostics for both non-sensitive cases, including the argv snippet and labels."
    }
  ],
  "checks": {
    "raw_value_path_audit": {
      "result": "fail",
      "evidence": "Validator masking is now source-independent at root_command.adb:6829-6861. Sensitive CLI option and positional conversion are generic and span-less at :4399-4440 and :4503-4531; provider conversion is generic at :4959-4992; default conversion is generic at :5281-5317; option arity is span-less at :6746-6755; positional arity routes through Point_At_Argument at :6702-6705. However, the relationship span leak in P1-RELATIONSHIP-SPAN-LEAK remains."
    },
    "spans_and_llr_15_diagnostics": {
      "result": "fail",
      "evidence": "Suppressing a span prevents the renderer from echoing argv, but conflicts with llr_15_diagnostics.7's quoted mandatory one-span-per-involved-token and value-condition-span clauses."
    },
    "naming": {
      "result": "pass",
      "evidence": "Sensitive_Source_Label uses Display_Name for CLI/default, Env_Name for environment, and Provider_Name for a configuration provider (root_command.adb:3443-3462). The updated provider conversion passes VP.Name (:5101), while validator masking uses Run_Provider_Name (:6838-6839). `stub- 1` is correct: Stub_Provider.Name concatenates `stub-` with Natural'Image, whose image for 1 has a leading blank (aclida_value_providers_tests.adb:107-110); the tests use that exact provider display name."
    },
    "non_sensitive_and_goldens": {
      "result": "partial",
      "evidence": "The non-sensitive branches retain the previous rich diagnostic/spans/suggestion code, and the A84 report records unchanged e2e goldens (156 passing under xterm and dumb). The named test is only substring-based, as recorded in P2-NON-SENSITIVE-BYTE-IDENTITY-TEST-GAP."
    },
    "aorte_and_i18n": {
      "result": "pass-with-report-evidence",
      "evidence": "The target diff introduces no exception handler and reuses existing msgids; the POT diff contains line-reference changes only, with no new msgid. The A84 report records the unchanged 300 unique error-only flow findings."
    },
    "test": {
      "command": "gmake test",
      "result": "pass",
      "evidence": "Exit 0; all suites passed (CLI 2175, docgen 311, style 182, reflow 87, common 90, terminal 28). Linker deployment-target warnings were emitted but did not affect the result."
    }
  }
}
