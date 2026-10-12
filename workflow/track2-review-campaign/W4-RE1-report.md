# W4-RE1 report — C7 + C10 + C11 + C12 (examples, behaviour)

Branch `track2/w4-re1`, base integration `e777999` (W4-RC). Commit
`9cc7a66` — `fix(examples): read flag values, report via context, exercise
framework masking`.

Toolchain: Alire only (`alr build`, `alr build --release`, `alr exec`), five
anystrings backends. No merge, rebase or push. No `requirements/` write, no
`gmake signoff`.

## C7 — negated flag values are read, not their presence

**Change.** Every handler in the nine examples named by opus:F1 now reads the
flag **value**:

| Example | source |
|---|---|
| hello_world | `hello_world_handler.adb` `Excited_Flag.Is_Set` → `Args.Get_Flag (Excited_Flag)` |
| advanced_parsing | `advanced_parsing_handlers.adb` `Verbose_Flag` / `Force_Flag` (+ header comment, `advanced_parsing.adb` comment) |
| subcommands_app | `subcommands_app_handlers.adb` `All_Flag` |
| showcase_app | `showcase_app_handlers.adb` `A.Verbose_Flag`, `A.Quiet_Flag`, `Yes_No` helper |
| hook_points | `hook_points_handlers.adb` `Dry_Run_Flag` |
| telemetry_hook | `telemetry_hooks.adb` `Dry_Run_Flag`, `Verbose_Flag` (argument presence check left as `Args.Is_Set`, it is an argument) |
| relationships_demo | `relationships_demo_handler.adb` all 14 flags (+ `relationships_demo.adb` comment) |
| git_like_app | `git_like_app_handlers.adb` five flag readers |
| package_manager_app | `package_manager_handlers.adb` nine flag readers |
| README | `libs/cli/examples/README.md` Handler Pattern: `Args.Get_Flag (Verbose_Flag)` |

`Args.Is_Set` is not used for a flag value anywhere else in the examples; the
remaining hits are the `flags_demo` explanatory comment, the framework-internal
`Args.Is_Set` note in `relationships_demo_vcar.adb`, and the telemetry
`Environment_Arg` presence check.

**Golden lines added (one `--no-` scenario per affected golden).** Because the
framework rejects `--x --no-x` as two occurrences of the same option, each
scenario uses the negated spelling alone:

- `hello_world/tests/hello_world.md`: `hello_world Alice --no-excited` → `Hello, Alice.`
- `advanced_parsing/tests/advanced_parsing.md`: `--no-verbose push --no-force` → no `[force]`, no `[verbose]`
- `subcommands_app/tests/subcommands_app.md`: `list --no-all` → `User configuration values:` + `(Use --all to show default values)`, not `All configuration values:`
- `showcase_app/tests/showcase_app.md`: `--no-verbose install ada` → no `install: verbose mode enabled`, no `[hook on_pre_handler]`
- `hook_points/tests/hook_points.md`: `staging --no-dry-run` → `Proceeding with real deployment...`, no `Dry run`
- `telemetry_hook/tests/telemetry_hook.md`: `deploy prod --no-dry-run` → `dry_run=FALSE`
- `relationships_demo/tests/relationships_demo.md`: `--from-file --debug --no-json` → `Format: default (text)`, not `Format: JSON`
- `git_like_app/tests/git_like_app.md`: `status --no-verbose` → no `[verbose]`
- `package_manager_app/tests/package_manager_app.md`: `install gnatcoll --no-dev` → no `as a dev dependency`

**Revert proof.** Reverting the 14 source files (`git checkout -- */src/*`) and
rebuilding makes 10 of these scenarios fail (plus the C10/C12 ones); the
`--no-` assertions that fail on the reverted binary:

```
- **NOK** : And the output does not contain `[force]` (advanced_parsing.md:94)
- **NOK** : And the output does not contain `[verbose]` (advanced_parsing.md:95)
- **NOK** : And the output does not contain `[verbose]` (git_like_app.md:44)
- **NOK** : Then the output is `Hello, Alice.` (hello_world.md:30)
- **NOK** : And the output does not contain `Dry run` (hook_points.md:87)
- **NOK** : And the output does not contain `as a dev dependency` (package_manager_app.md:56)
- **NOK** : And the output contains `  Format: default (text)` (relationships_demo.md:49)
- **NOK** : And the output does not contain `  Format: JSON` (relationships_demo.md:50)
- **NOK** : And the output does not contain `install: verbose mode enabled` (showcase_app.md:154)
- **NOK** : And the output contains `(Use --all to show default values)` (subcommands_app.md:61)
- **NOK** : And the output contains `cmd=deploy ... dry_run=FALSE ...` (telemetry_hook.md:35)
```

All restored and green afterwards (see gate).

## C10 — application errors through `Ctx.Report_Error` (ADR-0030)

**Change.**

- `git_like_app_handlers.adb` `Handle_Commit`: the missing-message and
  empty-message branches call
  `Ctx.Report_Error (Context, Commit_Message_Option, …)` instead of
  `IO.Put_Line` + `Ctx.Set_Exit_Code (Context, 1)`.
- `package_manager_handlers.adb` `Handle_Info`: the unknown-package branch calls
  `Ctx.Report_Error (Context, Info_Package_Arg, "package '<name>' not found")`.

The diagnostic is rendered on standard error with the captured handle's span
and the root usage code (2).

**Golden lines updated.**

- `git_like_app/tests/git_like_app.md`, scenario renamed
  *commit without a message is refused through Report_Error*: keeps
  `error: no commit message provided`, adds `exit: 2`, and adds
  `does not contain usage: mygit commit -m <message>`.
- `package_manager_app/tests/package_manager_app.md`, scenario renamed
  *information on an unknown package is reported through Report_Error*: new
  multi-line assertion
  ```
  error: package 'nope' not found
    |
    | pkg info nope
    |          ^^^^
  ```
  plus `exit: 2`.

**Revert proof.** Reverting the source files fails these goldens:

```
- **NOK** : And the output contains `exit: 2` (git_like_app.md:69)
- **NOK** : And the output does not contain `usage: mygit commit -m <message>` (git_like_app.md:70)
- **NOK** : Then the output contains <span block> (package_manager_app.md:227)
- **NOK** : And the output contains `exit: 2` (package_manager_app.md:234)
```

## C11 — framework masking, not example redaction

**Change.**

- `value-provider-dotenv/src/dotenv_app.adb`: `Report` drops the hard-coded
  `Redact` parameter and decides from `Args.Is_Sensitive (Opt)`, the framework
  metadata set by `Create_Option (Sensitive => True)`.
- `env_vars/src/env_vars_handler.adb`: a `Validate_Token` custom validator
  (rejects `< 4` chars, message quotes the value) is registered on the sensitive
  `API_TOKEN_Var`, so an invalid environment value reaches the framework's
  sensitive rejection path.
- `env_mapping/src/env_mapping_handler.adb`: same `Validate_Token` (`< 8` chars)
  on the sensitive `Token_Option`.
- `value-provider-dotenv/README.md`: SECURITY paragraph no longer cites the
  removed `Redact => True`.

**Golden lines added.**

- `value_provider_dotenv.md`: new scenario *the sensitive option is redacted by
  the framework's flag* — `--db-pass hunter2` → `db-pass = <redacted> (source: CLI)`
  and `does not contain hunter2`.
- `env_vars.md`: new scenario *a rejected sensitive value is not echoed
  (FUNC-SHELL-002-G)* — `API_TOKEN=abc` → `error: value of API_TOKEN rejected
  by validation`, `does not contain abc`, `exit: 2`.
- `env_mapping.md`: new scenario *a rejected sensitive env value is not echoed
  (FUNC-SHELL-002-G)* — `APP_TOKEN=weak` →
  `error: value of APP_TOKEN rejected by validation`, `does not contain weak`,
  `exit: 2`.

**Revert proof.**

- Reverting the source fails the two validator scenarios:
  ```
  - **NOK** : Then the output contains `error: value of APP_TOKEN rejected by validation` (env_mapping.md:109)
  - **NOK** : And the output does not contain `weak` (env_mapping.md:110)
  - **NOK** : And the output contains `exit: 2` (env_mapping.md:111)
  - **NOK** : Then the output contains `error: value of API_TOKEN rejected by validation` (env_vars.md:75)
  - **NOK** : And the output contains `exit: 2` (env_vars.md:77)
  ```
- The dotenv golden is not sensitive to reverting the *handler* (the old handler
  hard-coded `Redact => True`), so its regression was proved by un-setting the
  framework's sensitive flag. With `Sensitive => False` on `Db_Pass_Opt` (the
  provider still marks `DB_PASS` `Sensitive => True`) the run prints the value
  and the golden fails:
  ```
  db-pass = hunter2 (source: CLI)
  - **NOK** : And the output does not contain `hunter2` (value_provider_dotenv.md:47)
  ```
  Flag restored; golden green.

**Limitation (framework gap, outside this batch's file ownership).** The
provider's `Sensitive` flag on a `Found` result is never propagated to the
argument by `Bind_Config_Providers`
(`aclida-cli-commands-root_command.adb` ~4969–5010): no `Set_Sensitive` call.
The dotenv example therefore exercises the CLI-declared sensitivity
(`Create_Option (Sensitive => True)`), not the provider's. Propagating the
Found flag in the library is the remaining work for the provider Sensitive
contract.

## C12 — Hook_Context read and Hook_Error in hook_points

**Change.** `hook_points_handlers.adb`:

- `On_Pre_Handler_Auth_Check` publishes `authenticated` (`"true"`/`"false"` —
  only `production`, `staging`, `dev` are authorized) in the shared
  `Hook_Context`, capacity-guarded.
- `On_Pre_Handler_Dry_Run_Check` (registered immediately after, same point)
  reads it with a new `Read_Hook_Context` helper, prints
  `[On_Pre_Handler] Hook_Context authenticated=<v> read by the dry-run hook`,
  and on a non-`true` value sets a context error and returns `Hks.Hook_Error`.
- The other two `Hook_Context` appends (`config_loaded`, `validation_logged`)
  are capacity-guarded too.

**Golden lines added / updated** (`hook_points/tests/hook_points.md`):

- the ordered block of *a deployment runs the hooks…* now includes
  `[On_Pre_Handler] Hook_Context authenticated=true read by the dry-run hook`;
- new scenario *the dry-run hook reads the Hook_Context entry the auth hook
  wrote*;
- new scenario *a failed authentication makes the dry-run hook return
  Hook_Error* — `hook_points_example intranet` → `Authentication failed for
  environment: intranet.`, `Hook_Context authenticated=false read by the
  dry-run hook`, `error: authentication rejected for environment 'intranet'`,
  `exit: 4`, and no `[Handler:deploy]`.

**Revert proof.** With the source reverted:

```
- **NOK** : And the output contains `[On_Pre_Handler] Hook_Context authenticated=true read by the dry-run hook` (hook_points.md:75)
- **NOK** : And the output contains `[On_Pre_Handler] Proceeding with real deployment...` (hook_points.md:85)
- **NOK** : And the output contains `[Handler:deploy] Executing deployment...` (hook_points.md:86)
- **NOK** : And the output does not contain `Dry run` (hook_points.md:87)
- **NOK** : Then the output contains `[On_Pre_Handler] Authentication failed for environment: intranet.` (hook_points.md:95)
```

## GATE

1. **Builds.** `alr build` (dev) and `alr build --release` of all 12 touched
   example crates: success. The only message in any log is the pre-existing
   sibling-project warning
   `shared.gpr:3:09: warning: there are no sources of language "Ada" in this project`
   (from `/Users/heziode/workspaces/Ada/termicap/gpr/shared.gpr`, outside the
   repo); zero compiler messages from the touched crates.
2. **`gmake test`**: 2163 + 311 + 182 + 87 + 90 + 28 = **2861 tests, 0 failures,
   0 unexpected errors**. `libs/cli/tests/scripts/run-all-backends.sh`: `ok`
   standard, wide_string, wide_wide_string, vss, uxstring.
3. **`tools/run_e2e.sh --all-backends`**:
   - `TERM=dumb`: exit 0, **136 suites, 0 FAIL** (per backend 27/28/27/27/27).
   - `TERM=xterm-256color`: exit 0, **136 suites, 0 FAIL** (per backend
     27/28/27/27/27).
   (Two earlier attempts hit a transient `ld/ar` race on the shared
   `functional`/`termicap` object directories caused by the concurrently
   building W4-RE2 worker — `p__functional_0.o: File exists`; an immediate
   rebuild succeeded. The clean runs above are with W4-RE2 idle.)
4. **`gmake format`** is idempotent (`git diff` unchanged across a second run);
   **`gmake validate-reqs`**: 0 violations, 52 files 0 errors;
   **`gmake trace-check`**: the expected single baseline error
   (`llr_20_shell.32`), 52 files 1 error.
5. **Negative runs**: the revert proof above (11 goldens across C7/C10/C11/C12
   fail on the reverted sources; the dotenv golden fails when the framework
   sensitive flag is unset).

## Coordination

Edits stay inside `libs/cli/examples/**` owned by W4-RE1. The only contact with
W4-RE2's files is `package_manager_handlers.adb` (the flag declarations at
lines 82–84 and the `Handle_Info` tail) and `telemetry_hooks.adb` (C7 flag
reads) — distinct lines from their unreachable-branch / header cleanups; a
clean merge is expected, but those two files are the conflict candidates to
watch. `README.md` only the Handler Pattern; `AGENTS.md` untouched.

## Follow-up (A78) — explicit-empty `Report_Error` golden (W4-RE1-F1)

Independent re-review `W4-RE1-rereview.md` found one P2: the
explicit-empty-message branch (`git_like_app_handlers.adb:63-66`) also uses
`Ctx.Report_Error`, but its golden only checked the message text, not the
ADR-0030 result (span, stderr, exit 2). Reverting that branch to
`IO.Put_Line` + `Set_Exit_Code (Context, 1)` could leave the scenario green.

**Change.** `libs/cli/examples/git_like_app/tests/git_like_app.md`, scenario
*an explicit empty message reaches the handler*:

- the `-m ''` run now asserts the rendered handle span
  ```
  error: Aborting commit due to empty commit message.
    |
    | mygit commit -m ''
    |              -- ^^
  ```
  and `exit: 2` (in the same style as the missing-message and
  package_manager_app info scenarios);
- the `--message=` and `--message ''` runs each add `exit: 2`.

**Other `Report_Error` scenarios re-checked.** `git_like_app` missing-message
(`tests/git_like_app.md:67-71`) already asserts `exit: 2` and the absence of
the old `usage:` line; it has no span because the option was not on the command
line (verified: the diagnostic is a bare message, so no span assertion is
possible). `package_manager_app` info unknown-package
(`tests/package_manager_app.md:226-234`) already asserts the span block and
`exit: 2`. No further gap.

**Revert proof.** Locally restoring the old branch
(`IO.Put_Line ("Aborting commit due to empty commit message.")` +
`Ctx.Set_Exit_Code (Context, 1)`) and rebuilding makes the new assertions
fail:

```
- **NOK** : Then the output contains (libs/cli/examples/git_like_app/tests/git_like_app.md:82)
- **NOK** : And the output contains `exit: 2` (libs/cli/examples/git_like_app/tests/git_like_app.md:89)
- **NOK** : And the output contains `exit: 2` (libs/cli/examples/git_like_app/tests/git_like_app.md:95)
- **NOK** : And the output contains `exit: 2` (libs/cli/examples/git_like_app/tests/git_like_app.md:99)
```

Source restored from HEAD and rebuilt; golden green.

**Gate (A78).** `alr build` of `git_like_app` OK. `tools/run_e2e.sh
git_like_app` on all five backends (standard, wide_string, wide_wide_string,
vss, uxstring) under both `TERM=dumb` and `TERM=xterm-256color`: **10/10 exit
0, 0 FAIL**. `gmake format` is idempotent (`git diff` unchanged across a
second run). The re-review `W4-RE1-rereview.md` is committed with this fix.
