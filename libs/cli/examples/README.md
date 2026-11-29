# Aclida CLI Examples

This directory contains example applications demonstrating the Aclida CLI framework.

## Examples Overview

All 27 example applications. Each has its own `.gpr` and `alire.toml`; build it
with `cd <directory> && alr build`. Every example is listed in the aggregate
project `aclida_cli_examples.gpr`.

| # | Directory | Executable | Demonstrates |
|---|-----------|------------|--------------|
| 1 | `hello_world` | `hello_world` | Canonical captured-handle pattern; minimal `Root_Command` |
| 2 | `flags_demo` | `flags_demo` | Boolean flags, negation (`--[no-]verbose`), flag counts |
| 3 | `options_demo` | `options_demo` | Typed options, delimited/variadic values, display-only default hint |
| 4 | `subcommands_app` | `subcommands_app` | Hierarchical command tree and handler dispatch |
| 5 | `validation_app` | `validation_app` | Typed validation with configurable enum representations |
| 6 | `help_demo` | `help_demo` | Help pipeline customization (order, hide/show, renderers, priority) |
| 7 | `git_like_app` | `git_like_app` | Multi-level commands, positional arguments, global flags |
| 8 | `package_manager_app` | `package_manager_app` | Production-like package manager CLI |
| 9 | `completion_demo` | `completion_demo` | `Value_Hint`, `Completion_Provider`, shell completion |
| 10 | `defaults_demo` | `defaults_demo` | Framework defaults, per-root tunables, i18n text seam |
| 11 | `value-provider-dotenv` | `value_provider_dotenv` | Pluggable `Value_Provider` with a tiny `.env` backend |
| 12 | `env_vars` | `env_vars` | Standalone typed environment variables across constrained families |
| 13 | `env_mapping` | `env_mapping` | Environment-variable mapping and precedence |
| 14 | `positional_args_demo` | `positional_args_demo` | Typed and string positional arguments |
| 15 | `constrained_strings_demo` | `constrained_strings_demo` | `Constrained.Strings` API and validators |
| 16 | `relationships_demo` | `relationships_demo` | Inter-argument relationships and conflicts |
| 17 | `advanced_parsing` | `advanced_parsing` | Unknown parameters, conflict resolution, edge cases |
| 18 | `ls_like` | `ls_like` | POSIX-style short options, optional-value `--color[=WHEN]` |
| 19 | `help_styles_demo` | `help_styles_demo_main` | Per-root help palette and error palette |
| 20 | `hook_points` | `hook_points_example` | Named hook points API |
| 21 | `telemetry_hook` | `telemetry_hook_example` | Hooks reading command data for telemetry |
| 22 | `prerequisites` | `prerequisites_example` | Login-gated command execution via prerequisites |
| 23 | `showcase_app` | `showcase_app` | Exhaustive tour of the framework surface |
| 24 | `command-shortcuts` | `command_shortcuts` | Single-token argv expansion via pluggable providers |
| 25 | `doc_producer_demo` | `doc_producer_demo` | Producer app whose registry dump feeds `aclida-doc` |
| 26 | `custom_shell` | `custom_shell` | Application-registered completion shell backend (`Register_Shell_Backend`, ADR-0038) |
| 27 | `readme_quickstart` | `hello_cli` | The README Quick Start program, compiled as shown (`tools/check_readme_example.sh`) |

## API Patterns Demonstrated

### Root_Command Pattern
```ada
App : constant Root.Root_Command_Access := Root.New_Root_Command
  (Name        => To_String_Type ("myapp"),
   Description => To_String_Type ("My application"),
   Handler     => My_Handler'Access);

Root.Set_Version (App, To_String_Type ("1.0.0"));
Root.Add_Author (App, To_String_Type ("Author"));
Root.Add_Flag (App, Args.New_Flag (...));
Root.Add_Subcommand (App, My_Cmd, My_Handler'Access);
Exit_Status := Root.Run (App);
```

### Handler Pattern
Handlers read values through library-level captured handles (ADR-0015),
never by name or index through `Execution_Context`:
```ada
--  Library level (registered with Root.Add_Flag / Root.Add_Option)
Verbose_Flag : constant Args.Flag_Access := Args.New_Flag (...);
Key_Arg      : constant Args.Argument_Access := Strings.Create_Argument (...);

procedure Handle_Command (Context : in out Ctx.Execution_Context) is
   Verbose : constant Boolean := Args.Get_Flag (Verbose_Flag);
   Key     : constant String_Type := Strings.Get_Value (Key_Arg);
begin
   --  Handler implementation
end Handle_Command;
```

## Building Examples

Each example can be built independently:

```bash
cd <example_name>
alr build
./bin/<executable_name>
```

## License

Apache-2.0 WITH LLVM-exception
