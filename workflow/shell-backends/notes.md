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
