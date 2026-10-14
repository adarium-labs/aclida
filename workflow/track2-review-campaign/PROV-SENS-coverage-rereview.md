VERDICT: DO NOT SHIP (blocking findings: 3)

{
  "schema": "review-result/v1",
  "reviewer": "independent PROV-SENS coverage re-review",
  "target": "git diff 9426029..8a80b13",
  "verdict": "do_not_ship",
  "findings": [
    {
      "id": "P1-BARE-OPTION-REDACTION-ASSERTION-TOO-WEAK",
      "priority": "P1",
      "file": "libs/cli/tests/src/aclida_constraint_diagnostics_tests.adb:1475-1480",
      "statement": "The bare optional-value regression test does not prove the llr_15_diagnostics.14 rendering it claims to cover.",
      "evidence": "It proves only that s3cr3t is absent and --token is present. A regression that removes the sensitive token instead of replacing it with the required *** marker, or misaligns/drops the diagnostic caret after replacement, still passes. The requirement explicitly requires the fixed marker and preserved, aligned spans and labels.",
      "required_fix": "Assert the rendered *** token and the relevant diagnostic span/caret layout, as well as keeping the bare --token spelling."
    },
    {
      "id": "P1-CUSTOM-OPTION-REJECTION-DOES-NOT-ASSERT-EXCERPT-OR-SPANS",
      "priority": "P1",
      "file": "libs/cli/tests/src/aclida_constraint_diagnostics_tests.adb:1497-1516",
      "statement": "The custom Option Rejection_Message test checks messages but not the required verbatim/redacted command-line excerpt or its spans.",
      "evidence": "The non-sensitive half only searches for rejected value; it never establishes that argv value bad remains visible. The sensitive half only establishes that bad is absent; it never requires *** nor the primary/secondary underlines produced by Bind_One_Value. Thus plausible regressions that elide the value, omit spans, or misalign carets pass while the test is tagged llr_15_diagnostics.14.",
      "required_fix": "Assert exact or sufficiently structured stderr for both halves: bad and both expected spans when non-sensitive; *** with the same correctly aligned spans when sensitive."
    },
    {
      "id": "P1-INVALID-DEFAULT-COVERAGE-TAG-IS-DISHONEST-AND-MISSES-SENSITIVE-NOTE",
      "priority": "P1",
      "file": "libs/cli/tests/src/aclida_constraint_diagnostics_tests.adb:1519-1554",
      "statement": "The invalid-default test is incorrectly tagged llr_15_diagnostics.14 and does not prove preservation of the default-source note in its sensitive half.",
      "evidence": "This run has no command-line value token, so it cannot exercise .14's required excerpt replacement and span alignment. Its sensitive-message suppression is instead within llr_20_shell.14's target-sensitive every-error wording. Although the non-sensitive half checks the default note, the sensitive half does not; a regression that masks by removing the required source note passes. llr_15_diagnostics.5 requires a default-sourced diagnostic to be span-less and to name its source in a note.",
      "required_fix": "Use an honest coverage tag (including llr_20_shell.14 for the sensitive suppression), and assert in both halves that the diagnostic is span-less and retains the default-source note."
    }
  ],
  "checks": {
    "exemptions": {
      "result": "pass",
      "evidence": "The four reachable Xcov exemption regions are fully deleted; the sole remaining Xcov exemption is the defensive Current_Root null guard at libs/cli/src/aclida-cli-commands-root_command.adb:3528-3541."
    },
    "library_diff": {
      "result": "pass",
      "evidence": "The library-source diff is only deletion of 49 annotation/comment lines; no executable statement or behaviour changes."
    },
    "public_api_construction": {
      "result": "pass",
      "evidence": "The tests use a public Args.Option-derived rejecting type (lines 141-154), a public Args.Option-derived malformed-default type (lines 159-189), Create_Optional_Value_Option (lines 1465-1473), and a Value_Provider-derived provider whose Name returns Empty_String (libs/cli/tests/src/aclida_value_providers_tests.adb:90-116, 804-823)."
    },
    "empty_provider_name_fallback": {
      "result": "pass",
      "evidence": "Falling back to --port is consistent with llr_20_shell.14: when the target is sensitive its raw value must be suppressed while the argument long name is permitted. Value_Provider.Name has no non-empty postcondition (libs/cli/src/aclida-cli-value_providers.ads:297-304), so using the option display name avoids an empty label and satisfies the A48 generic-rejection wording."
    },
    "tags": {
      "result": "fail",
      "evidence": "The invalid-default test's llr_15_diagnostics.14 tag is not honest; see P1-INVALID-DEFAULT-COVERAGE-TAG-IS-DISHONEST-AND-MISSES-SENSITIVE-NOTE."
    },
    "validation": {
      "result": "pass",
      "evidence": "gmake test exited 0 in this worktree. The diff records, but this re-review did not independently rerun, gmake report at 82.37% (21882/26564) with a green 82.06% ratchet."
    }
  }
}
