# Command Shortcuts Example

Demonstrates the developer-facing API for **command shortcut expansion** (FUNC-SHELL-011): opt in with `Enable_Shortcuts`, register one or more `Shortcut_Provider` instances, and let Aclida rewrite `argv[1]` before parsing so `myapp radd origin ...` reaches the parser as `myapp remote add origin ...`. The main also wires the built-in `shortcut add | remove | list` subcommand tree via `Register_Builtin_Shortcut_Command`, so end-users can inspect and mutate the registered mappings without a bespoke CLI surface.

The demo does not call `Run`: it calls `Bind_Shortcuts` (the same step `Run` performs before lexing) on the runtime argv and prints the original and rewritten token lists, so every invocation (including `--help` and `shortcut list`) just prints that trace and exits 0.

## Files

- `src/command_shortcuts.adb` — main procedure. Enables shortcuts, seeds two entries on the Static provider (`radd` → `remote add`, `st` → `status`), registers the provider on the Root_Command, wires the built-in `shortcut` tree, and prints the `Bind_Shortcuts` rewrite of the runtime argv.
- `src/shortcut_app.ads` — library-level home for the `Static_Shortcut_Provider` instance and its `Shortcut_Provider_Access` reference. Placement here (rather than inside `main`) satisfies the **ADR-0015 captured-handle accessibility rule**: the framework stores providers as class-wide access values, so the underlying object MUST outlive the root command.

## Provider convention

The single-package `Aclida.CLI.Shortcuts` hosts both the abstract `Shortcut_Provider` interface and the framework-shipped `Static_Shortcut_Provider` / `File_Shortcut_Provider` concretes per **ADR-0020 §1** (Provider Pattern Conventions). Downstream authors who need both `Value_Provider` and `Shortcut_Provider` on the same tagged type compose them via Ada multi-interface inheritance — no shared root, no diamond.

## Build & run

```bash
alr build
./bin/command_shortcuts                   # No expansion applied.
./bin/command_shortcuts radd origin url   # Rewritten argv: remote add origin url
./bin/command_shortcuts st                # Rewritten argv: status
```

## Requirements coverage

- FUNC-SHELL-011 — umbrella
- FUNC-SHELL-011-A — `Enable_Shortcuts` opt-in
- FUNC-SHELL-011-B — `Shortcut_Provider` abstract + `Register_Shortcut_Provider`
- FUNC-SHELL-011-C — First-Found-Wins precedence + collision walk
- FUNC-SHELL-011-D — `Static_Shortcut_Provider` concrete
- FUNC-SHELL-011-F — `Register_Builtin_Shortcut_Command` subcommand tree
- FUNC-SHELL-011-G — Argv expansion semantics + diagnostics
