# Feature: shell-backends — application-registered completion shell backends (Track 2 A39)

## Why

The R2 re-tagging campaign found that llr_20_shell.32 has no honest test: the extensible
backend architecture it states does not exist. Today `Aclida.CLI.Completion.Shells` has a closed
enumeration `Shell_Kind is (Bash, Zsh, Fish, Powershell)` (`aclida-cli-completion-shells.ads:70`),
`Parse_Shell_Name` maps the four names, and the `completion` subcommand, the generator and the
detection (`aclida-cli-completion-shells-detect.ads`) are built around that enumeration. The
statement's `meta.status: implemented` is therefore wrong. Human decision A39 (2026-10-11): ADD
THE API — a full feature episode (architecture → ADR → human design gate → llr → plan → ads →
test-generation → example → implementation → prove → validate → review → merge).

## Requirement (llr_20_shell.32, verification: test, parent hlr_7_cli_shell.3, priority could)

"The framework shall provide an extensible shell backend architecture allowing developers to add
support for additional shells beyond the four built-in ones, where a shell backend interface
defines the contract for script generation, each backend generates and formats its
shell-specific completion script and output, new shells can be registered at application setup
time, and the `completion` subcommand dynamically lists all registered shells; this enables
community-contributed support for shells such as Elvish, Nushell or custom shell environments."

Related statements to keep consistent: llr_20_shell.34 (completion subcommand: one positional
shell argument, `--install`, XDG paths, detection — amended in R2-T), the llr_20_shell.2x
completion-engine statements, llr_21_command_ir_json_dump (the IR exposes shells?), ADR-0036 /
ADR-0037 (per-root configuration, no process-global mutable state), ADR-0015 (captured handles).

## Constraints

- AoRTE: no run-time error by construction, no exception as control flow, no bounded buffer fed
  by caller data; contracts callers can prove. SPARK where it already is.
- Registration "at application setup time": per root command (ADR-0037 — no global registry),
  before `Run`; the four built-ins stay available by default and behave byte-identically
  (goldens, e2e, `.pot`).
- Five `String_Type` backends (standard, wide_string, wide_wide_string, vss, uxstring).
- Public API changes go through the human design gate (ADR) and the ads interface checkpoint.

## Workflow

tech_spec_path: docs/tech-specs/shell-backends.md
adr: docs/adr/0038-application-registered-shell-backends.md (Proposed)
Sub-agents: codeur-pi (Pi + DeepSeek V4.1 Flash, A42); reviewer Terra.

## LLR (worker-passed)

Human design gate A59 (2026-10-12) approved: the six tech-spec decisions, ADR-0038 and the
nine ★ recommendations. ADR-0038 status flipped to accepted.

`requirements/llr/llr_20_shell.yaml`:

* `llr_20_shell.32` split from the umbrella into the `Shell_Backend` **interface contract**
  (package `Aclida.CLI.Completion.Shells.Backend`, abstract limited tagged type + the
  dispatching primitives; `String_Type` throughout), `meta.status` back to `approved` (Q6).
* New statements, all `parent_req: hlr_7_cli_shell.3`, `verification: test`, `approved`,
  `legacy: [FUNC-SHELL-009]`:
  * `.39` built-ins pre-registered in order Bash, Zsh, Fish, PowerShell (Q1)
  * `.40` no operation removes or replaces a registered backend (Q1; review-verified, A63)
  * `.41` built-ins byte-identical — scripts, formatted output, install paths, listing and
    detection order/results (Q7)
  * `.42` per-root registry + `Register_Shell_Backend`, non-owning handles, registration order,
    `Aclida.Results.Result_Type`
  * `.43` fail-fast name/alias collision in one case-insensitive namespace (Q2)
  * `.44` registration only before the first `Run` (Q9)
  * `.45` `completion` without a positional lists every registered backend (Q1/Q7)
  * `.46` registry-aware selector, aliases case-insensitive, unknown rejected at parse time (Q8)
  * `.47` IR `acceptedValues`/descriptions derived from the registry (Q5)
  * `.48` `--install` via `Resolve_Install_Path`, else the unsupported message (Q3)
  * `.49` detection: built-ins first (Zsh, Bash, Fish, PowerShell) then registration order (Q4)
* `llr_20_shell.34` amended: detection consults the registered backends' descriptors; `--install`
  resolves through the selected backend (still FUNC-SHELL-016, still `implemented`).

Captured by the plan:

* the unit list, the frozen public profiles, the byte-identity strategy, the LLR-to-test map,
  the AoRTE/SPARK contracts and the risks are now in `workflow/shell-backends/implementation.md`
  (plan task, `0647be7`).
* Note: `Remove_Shell_Backend` was dropped from the earlier sketch — llr_20_shell.40 forbids any
  removal or replacement API (A63).

`gmake trace-check` currently reports the twelve new test-verified statements **uncovered**
(`.32`, `.39`-`.49`) and their `implemented_by` targets **dangling** until the `ads`/`test-
generation`/`implementation` tasks land — expected at the LLR stage.

