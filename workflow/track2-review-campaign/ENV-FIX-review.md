VERDICT: DO NOT SHIP (blocking findings: 2)

{
  "reviewer": "pi/gpt-5.6-terra",
  "target": "git diff 085416b..40dd761",
  "verdict": "do_not_ship",
  "findings": [
    {
      "id": "F1",
      "priority": "P0",
      "confidence": "high",
      "category": "correctness",
      "file": "libs/cli/src/aclida-cli-help-builder.adb:562",
      "statement": "Sensitive standalone environment help still emits annotations other than required/optional status, contrary to llr_17_env.24's exhaustive 'display only' list.",
      "evidence": "The new guard at lines 545-561 suppresses only Annot_Default_Value. The same Build_Annotations call then unconditionally appends raw declared delimiters (529-540), allowed values/details (562-590), and a deprecation message (617-629). A sensitive enumerated variable can therefore disclose a secret included in its allowed-value detail, and these annotations are forbidden even when they do not happen to contain the current secret. Test_Sensitive_Help_Masks_Default_And_Hides asserts only absence of its one default/current value and does not assert absence of these annotations.",
      "suggested_fix": "For a sensitive Environment_Variable, emit only the arity/status and optional sensitive marker, and add a test with allowed-value/detail, delimiters, and deprecation annotations proving none render."
    },
    {
      "id": "F2",
      "priority": "P0",
      "confidence": "high",
      "category": "correctness",
      "file": "libs/cli/src/aclida-cli-commands-root_command.adb:4740",
      "statement": "A standalone entity resolved from its declared default never has its custom validators run, so llr_17_env.26 remains incomplete.",
      "evidence": "Bind_Env_Entities calls Args.Validate only when Bound is set (4740-4748), and Bound is set only after an environment-present conversion (4682-4726). Run_Core invokes Bind_Env_Entities before Apply_Defaults (6212-6225); Apply_Defaults converts and stamps defaults for environment entities at 5153-5176, but performs no Args.Validate. The later general validation loop iterates only Root_Cmd.Custom_Args (6501 onward), not Get_Env_Entity_Count. Thus an unset standalone Environment_Variable with a default rejected by Add_Validator reaches the handler successfully. The new validator test covers only Environment source and so cannot expose this branch.",
      "suggested_fix": "Validate standalone entities after all their environment/default binding is complete, exactly once per resolved value, and add default-source tests for both ordinary and sensitive diagnostic behavior."
    }
  ]
}
