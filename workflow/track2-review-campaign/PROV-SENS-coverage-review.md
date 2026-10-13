VERDICT: DO NOT SHIP (blocking findings: 4)

```json
{
  "schema": "review-result/v1",
  "reviewer": "pi independent coverage reviewer",
  "target": "git diff 25e8735..9426029 plus workflow/track2-review-campaign/PROV-SENS-coverage.md",
  "verdict": "do_not_ship",
  "findings": [
    {
      "id": "P1-OPTION-NODE-EXEMPTION-REACHABLE",
      "priority": "P1",
      "confidence": "high",
      "category": "coverage-exemption",
      "file": "libs/cli/src/aclida-cli-commands-root_command.adb:3571-3591",
      "statement": "The option-node attribution exemption is false: a public bare optional-value option reaches the decision with Has_Value = False.",
      "evidence": "Parsed_Option explicitly documents Has_Value = False for a bare optional-value occurrence and Make_Option_No_Value guarantees it (aclida-cli-parsing-ast.ads:118-121,165-187). An application can create and register (for example) String_Args.Create_Optional_Value_Option(Long_Name => +\"token\", Implicit_Value => +\"on\", Sensitive => True), then run --token. The parser emits a Node_Option whose Tag is registered but whose Value_Loc is No_Loc and Has_Value is False, reaching the first false outcome of the exempted decision. This is a normal public API path, not defensive corruption.",
      "suggested_fix": "Remove or narrow the exemption and add a real end-to-end bare optional-value test. It should assert the observable implicit-value behaviour and correct diagnostic redaction without inventing a value-token redaction."
    },
    {
      "id": "P1-SOURCE-LABEL-PROVIDER-NAME-EXEMPTION-REACHABLE",
      "priority": "P1",
      "confidence": "high",
      "category": "coverage-exemption",
      "file": "libs/cli/src/aclida-cli-commands-root_command.adb:3669-3687",
      "statement": "The Configuration_Provider half of the Sensitive_Source_Label length-guard exemption is reachable: Value_Provider.Name has no non-empty contract.",
      "evidence": "Value_Provider is a public abstract extension point and Name is an unconstrained abstract String_Type result (aclida-cli-value_providers.ads:275-303). An application can register a provider whose Name returns Empty_String and whose Lookup returns Found for a sensitive option; make that option's validator reject the supplied value. Bind_Config_Providers records the empty name and Configuration_Provider source, after which Sensitive_Source_Label evaluates Source = Configuration_Provider and Length(Provider_Name) = 0, taking the exempted false guard and falling back to the option display name. The Environment half is justified: binding only reads an effective environment name when Length(Effective) > 0 (root_command.adb:5522-5524), so an empty explicit env name cannot produce the Environment source.",
      "suggested_fix": "Keep only an environment-specific exemption if necessary. Remove the provider guard exemption and add an end-to-end empty-provider-name validation-failure test asserting the safe fallback label and no raw-value disclosure; alternatively add and enforce a non-empty Name postcondition at the public API boundary."
    },
    {
      "id": "P1-OPTION-REJECTION-MESSAGE-EXEMPTION-REACHABLE",
      "priority": "P1",
      "confidence": "high",
      "category": "coverage-exemption",
      "file": "libs/cli/src/aclida-cli-commands-root_command.adb:4772-4812",
      "statement": "The Rejection_Message option branch is publicly reachable; it is not limited to the completion shell selector.",
      "evidence": "Rejection_Message is a public dispatching primitive of Abstract_Argument and is explicitly queried before Add_Value_From_String (aclida-cli-arguments.ads:739-759). An application can derive a concrete type from Args.Option, override Rejection_Message to return a non-empty error for (say) \"bad\", allocate it, configure its inherited fields through public Set_Name/Set_Arity setters (arguments.ads:394-404), and register its Argument_Access with Root.Add_Option. Is_Option is a membership test for Option'Class (arguments.adb:731-734), so --mode bad reaches this exact branch. The branch must have a real test; the exemption is wrong under A68/A71.",
      "suggested_fix": "Remove this exemption and add an application-level custom Option subtype test that overrides Rejection_Message, registers via Add_Option, runs a rejected value, and asserts the invalid-value diagnostic, spans/suggestion, failure status, and sensitive masking where applicable."
    },
    {
      "id": "P1-DECLARED-DEFAULT-CONVERSION-EXEMPTION-REACHABLE",
      "priority": "P1",
      "confidence": "high",
      "category": "coverage-exemption",
      "file": "libs/cli/src/aclida-cli-commands-root_command.adb:5600-5643",
      "statement": "The declared-default conversion-failure handler is reachable through the public polymorphic argument API; typed generic Image/parser round trips do not constrain custom argument types.",
      "evidence": "Apply_Defaults dispatches Default_Count, Get_Default_Value, and Add_Value_From_String (root_command.adb:5595-5600). Default_Count and Get_Default_Value are public dispatching primitives (arguments.ads:927-950), while Add_Value_From_String is abstract and dispatching (arguments.ads:720-723). An application-defined Option subtype can override Default_Count to return 1, Get_Default_Value to return \"bad\", and Add_Value_From_String to raise Constraint_Error for that value, then register it through Add_Option. Running with no higher-priority source reaches the handler and emits invalid-default. Ordinary validators return Validation_Result later and therefore do not themselves enter this conversion handler, but a custom type plainly can.",
      "suggested_fix": "Remove the exemption and add a custom-argument end-to-end test for the invalid-default diagnostic, including the sensitive and non-sensitive observable messages as required."
    }
  ],
  "exemption_verdicts": [
    {
      "site": "Mark_Redacted_Values null guard",
      "verdict": "justified",
      "evidence": "The only caller is Completed, and Run assigns Current_Root before building diagnostics (root_command.adb:203-208,6088). No public application path invokes Mark_Redacted_Values outside that run context."
    },
    {
      "site": "option-node attribution bounds",
      "verdict": "reachable",
      "construction": "Register a public optional-value option and run its bare spelling; its parser node has Has_Value = False and No_Loc value location."
    },
    {
      "site": "Sensitive_Source_Label length guards",
      "verdict": "partly reachable",
      "construction": "An empty explicit environment name cannot bind and is therefore unreachable as an Environment source; however, a registered Value_Provider can return Empty_String from Name and Found for a value whose validation fails, reaching the Configuration_Provider true/source-name-empty case."
    },
    {
      "site": "option Rejection_Message branch",
      "verdict": "reachable",
      "construction": "Derive a public Args.Option subtype, override Rejection_Message, configure its name/arity with public setters, register with Root.Add_Option, and pass a rejected value."
    },
    {
      "site": "declared-default conversion-failure handler",
      "verdict": "reachable",
      "construction": "Derive a public option/argument subtype that supplies one malformed default through Default_Count/Get_Default_Value and raises Constraint_Error from Add_Value_From_String; register it and run with no higher-priority value."
    }
  ],
  "checks": {
    "new_tests": {
      "result": "pass",
      "evidence": "The added tests exercise observable rendering/redaction, positional conversion masking, scope redaction, and provider sensitivity. Their --@covers tags are honest: diagnostic behaviour uses llr_15_diagnostics.14; provider-reported sensitivity uses llr_20_shell.14; explicitly non-sensitive regression guards use covers none."
    },
    "behaviour_preservation": {
      "result": "pass",
      "evidence": "The sole library-source change is five Xcov annotation regions surrounding existing statements; pragmas do not change executable control flow or data. The moved annotation boundaries preserve all existing statements and branch bodies."
    },
    "validation": {
      "result": "pass",
      "evidence": "gmake test exited 0: all invoked AUnit suites passed."
    }
  }
}
```