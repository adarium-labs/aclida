VERDICT: DO NOT SHIP (blocking findings: 1)

```json
{
  "version": "review-result/v1",
  "reviewer": "track2-w4-independent-rereviewer",
  "target": "git diff e777999..HEAD (W4-RE1)",
  "verdict": "do_not_ship",
  "findings": [
    {
      "id": "W4-RE1-F1",
      "priority": "P2",
      "confidence": "high",
      "category": "test",
      "file": "libs/cli/examples/git_like_app/tests/git_like_app.md:73-88",
      "statement": "The explicit-empty-message branch was also changed to Ctx.Report_Error, but its golden does not assert the newly required ADR-0030 result: exit 2 or the diagnostic span. It only checks the message and negative text. The current executable emits the captured-option span (`| mygit commit -m ''` / `|              -- ^^`) and exits 2, so reverting this branch to the old handler-local output/exit-1 behaviour can leave this scenario green.",
      "evidence": "git_like_app_handlers.adb:63-66 calls Ctx.Report_Error for Message_Str = \"\"; tests/git_like_app.md:79-88 runs the three empty spellings but makes no `exit: 2` or span assertion. By contrast, the missing-message case asserts `exit: 2` at :67-71 and package_manager asserts the span and exit at package_manager_app.md:226-234.",
      "suggested_fix": "For at least one explicit-empty spelling, retain `echo exit: $?` and assert `exit: 2` plus the rendered `-m ''` span (or an equivalently precise handle-span assertion)."
    }
  ],
  "verified": {
    "c7": "PASS: all live flag-value reads in the nine affected examples and the README Handler Pattern use Args.Get_Flag. The remaining Args.Is_Set in telemetry_hooks.adb:76 is the Environment_Arg presence check, not a flag value. Each affected golden has a --no- scenario that checks negated behaviour.",
    "c10": "PARTIAL: both application errors use captured handles (git_like_app_handlers.adb:59,64-65; package_manager_handlers.adb:267). Ctx.Report_Error points the handle (aclida-cli-context.adb:441-448), records the diagnostic, and applies the default usage exit code (aclida-cli-context.adb:427-439). A direct stream spot-check confirms both changed diagnostics are emitted on stderr; package_manager_app.md:226-234 also asserts its span and exit 2. Finding W4-RE1-F1 remains for the separately changed explicit-empty branch.",
    "c11": "PASS for the in-scope framework-masking tests: env_vars and env_mapping deliberately install validators whose failure messages include the secret, then their goldens demonstrate framework replacement with the generic sensitive rejection. This is an honest black-box test of masking, not example-side redaction. Dotenv_Report reads Args.Is_Sensitive at dotenv_app.adb:19-27; Db_Pass_Opt is declared Sensitive => True at dotenv_app.ads:46-52.",
    "c12": "PASS: the auth hook writes authenticated (hook_points_handlers.adb:128-146), the later priority-20 dry-run hook reads it and returns Hook_Error on false (:190-220); registration order is priority 10 then 20 in hook_points_example.adb:170-190. All three Hook_Context appends are guarded by Length < Max_Hook_Context_Entries (:52, :136, :172). The golden asserts the successful hand-off and the Hook_Error path including exit 4 (tests/hook_points.md:62-102).",
    "goldens_spot_check": "PASS except W4-RE1-F1: spot-checked advanced_parsing --no-force/--no-verbose (advanced_parsing.md:88-95), env_mapping sensitive validation (env_mapping.md:105-113), and hook-context/error flow (hook_points.md:62-102); each depends on the changed source behaviour rather than copied output.",
    "scope": "PASS: no libs/cli/src path changed. The sole examples README change is the Handler Pattern at README.md:198-207; all other changed paths are the C7/C10/C11/C12 example sources, their goldens, value-provider-dotenv README, and the worker report."
  },
  "out_of_scope_analysis": {
    "bind_config_providers_provider_sensitivity": "CONFIRMED LIBRARY GAP (pre-existing; no library file is in this diff). In aclida-cli-commands-root_command.adb:4970-5007, the Found branch obtains Vals with `VP.Values (Result)` and invokes Bind_Source_Elements, but never calls `VP.Is_Sensitive (Result)` or `Args.Set_Sensitive`. Bind_Source_Elements itself accepts no sensitivity parameter (4863-4871) and only adds values/sets source (4888, 4924). The provider API does expose the bit: aclida-cli-value_providers.adb:115-118 is `return Result.Sensitive;`, while Arguments supplies `Set_Sensitive` at aclida-cli-arguments.adb:801-804. Thus the dotenv provider's `VP.Make_Found (..., Sensitive => Key = \"DB_PASS\")` at dotenv_provider.adb:106-110 is not propagated by Bind_Config_Providers. The currently passing dotenv masking comes from the independent CLI declaration `Db_Pass_Opt ... Sensitive => True` at dotenv_app.ads:46-52, not the provider Found result."
  }
}
```
