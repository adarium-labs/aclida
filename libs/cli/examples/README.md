# Aclida CLI Examples

This directory contains example applications demonstrating the Aclida CLI framework.

## Examples Overview

### 1. hello_world
**Basic CLI application with Root_Command pattern**

- Demonstrates: `Root_Command`, `Run()`, basic handler
- Features: Automatic `--help` and `--version` flags

```bash
cd hello_world && alr build && ./bin/hello_world
```

### 2. flags_demo
**Boolean flags with negation support**

- Demonstrates: `Add_Flag`, negatable flags (`--[no-]verbose`)
- Features: Custom flags registered on Root_Command

```bash
cd flags_demo && alr build && ./bin/flags_demo --verbose --debug
```

### 3. options_demo
**Typed options with values**

- Demonstrates: `Add_Option`, `Get_Option_Or`, typed values
- Features: Port numbers, configurable enum representations, option validation,
  delimited values (`--include a,b`, variadic `--tag 'a;b' c`), a display-only
  default hint (`--workers`, `[default: number of CPUs]`)
- Construction note: constrained typed packages use `Create_Argument` /
  `Create_Option` for string and typed value-bearing arguments/options

```bash
cd options_demo && alr build && ./bin/options_demo --port=8080 --format=pretty-json --profile=safe_mode
```

### 4. subcommands_app
**Handler-based command dispatch**

- Demonstrates: `Add_Subcommand`, handler procedures, `Execution_Context`
- Features: Config management (get/set/list) with automatic dispatch

```bash
cd subcommands_app && alr build && ./bin/subcommands_app get database.host
```

### 5. validation_app
**Typed validation with custom validators**

- Demonstrates: `Constrained.Integers`, `Constrained.Enumerations`, `Validation_Result`
- Features: Age range (0..150), port range (1..65535), role enum validation with custom CLI/help values

```bash
cd validation_app && alr build && ./bin/validation_app --age=25 --port=8080 --role=admin-user
```

### 15. constrained_strings_demo
**First-class constrained string arguments and options**

- Demonstrates: `Aclida.CLI.Types.Constrained.Strings` full API
- Requirements covered: FUNC-CS-001 through FUNC-CS-010
- Features:
  - Package instantiation (empty generic, matching the constrained family)
  - `Create_Argument` / `Create_Option` with captured `Argument_Access` handles
  - Built-in string constraints: `Length_In_Range`, `Allow_Only_Characters`,
    `Require_Non_Empty`, `Allow_Values`, `Require_Prefix`, `Require_Suffix`,
    `Require_Substring`
  - Custom instance-level validator via `Add_Validator` (simulated email check)
  - Type-level validator via `Set_Type_Validator` (no leading/trailing spaces)
  - `Has_Value` / `Get_Value` in handlers —
    no `Execution_Context` name/index lookup
  - `Constraint_Builder` API: `Equals`, `Starts_With`, `Length_In_Range`
  - Relationship helpers: `When_Value_Requires`, `When_Starts_With_Forbids`,
    `When_Length_In_Range_Requires` (rules built but not registered)

```bash
cd constrained_strings_demo && alr build
./bin/constrained_strings_demo --help
./bin/constrained_strings_demo register ada --email=ada@example.com --format=json
./bin/constrained_strings_demo register x --email=ada@example.com   # length error
./bin/constrained_strings_demo tag svc-backend --output=/tmp/run.log
./bin/constrained_strings_demo tag no_prefix                        # prefix error
```

### 6. help_demo
**Help pipeline customization API (HELP-PIPELINE-REDESIGN)**

- Demonstrates: Section ordering, hiding/showing sections, custom section renderers,
  option-category display priority, `Generate_Help (App, Width => N) → String_Type`
- Features: 7 scenarios covering the full Phase 3 customization surface
- Requirements: FUNC-HELP-001, FUNC-HELP-004

```bash
cd help_demo && alr build && ./bin/help_demo
```

### 7. git_like_app
**Complex hierarchical command structure**

- Demonstrates: Multi-level commands, positional arguments, global flags
- Features: Git-like CLI (status, commit, branch, remote, stash)

```bash
cd git_like_app && alr build && ./bin/git_like_app status
./bin/git_like_app commit --message="Initial commit"
./bin/git_like_app remote add origin https://github.com/user/repo.git
```

### 8. package_manager_app
**Production-like package manager CLI**

- Demonstrates: Global options, subcommand-specific options, JSON output
- Features: Package manager (install, remove, search, list, info, update)

```bash
cd package_manager_app && alr build && ./bin/package_manager_app install aunit
./bin/package_manager_app search json --limit=5
./bin/package_manager_app list --installed
```

### 9. completion_demo
**Shell completion integration**

- Demonstrates: `Value_Hint`, `Completion_Provider`, shell completion setup
- Features: File path hints, custom provider callbacks, Bash/Zsh/Fish/PowerShell

```bash
cd completion_demo && alr build && ./bin/completion_demo --help
```

### 10. defaults_demo
**Framework defaults, per-root tunables and the text-override seam**

- Demonstrates: the config-v2 surface — the `Aclida.Defaults` constants and
  the one process-wide `Terminal_Width`, the per-root `Help_Layout` and
  `Suggestion_Policy` records, text overrides through the translation callback
  plus `Aclida.CLI.I18n.Compose_Identity`, and the Alire-generated
  `Aclida_Cli_Config` capacities
- Requirements: FUNC-CONF-001 .. FUNC-CONF-052
- Features:
  - Framework constants (`Default_Indent`, `Default_Column_Gap`,
    `Default_Left_Column_Cap_Percent`, suggestion thresholds)
  - `Aclida.Defaults.Terminal_Width := (Forced, 60)` before help generation
  - `Root.Set_Help_Layout` / `Root.Set_Suggestion_Policy` per root
  - A callback that renames `Options:` to `Flags:` and delegates the rest to
    `Compose_Identity`
  - Crate metadata (name, version, build profile) and
    `Max_Suggestion_Input_Length` from the Alire-generated `Aclida_Cli_Config`
  - Named `Exit_Code` constants instead of magic numbers

```bash
cd defaults_demo && alr build && ./bin/defaults_demo
```

### 12. custom_shell
**Application-registered completion shell backend**

- Demonstrates: the extensible `Aclida.CLI.Completion.Shells.Backend`
  interface, the per-root `Shell_Backend` registry, `Register_Shell_Backend`
  before `Run`, and the built-in `completion` subcommand selecting, listing
  and installing a custom shell
- Requirements: FUNC-SHELL-009 (llr_20_shell.32, .39, .42–.48); ADR-0038
- Features: a toy Nushell-like backend (`nu`, alias `nushell`) with its own
  script, output format, version/env detection descriptors and install path;
  registration result checked through `Aclida.Results`; `completion` lists
  the four built-ins first, then `nu`

```bash
cd custom_shell && alr build
./bin/custom_shell                        # banner; registration succeeded
./bin/custom_shell completion             # built-ins then nu
./bin/custom_shell completion nu          # the custom backend's script
./bin/custom_shell completion nushell     # the alias
./bin/custom_shell completion csh         # usage error (invalid value)
./bin/custom_shell completion nu --install
```

### 11. value-provider-dotenv
**Pluggable value providers (bring your own config backend)**

- Demonstrates: extending `Aclida.CLI.Value_Providers.Value_Provider`
  (`Name` + `Lookup`), the four-state `Lookup_Result`
  (`Make_Found`/`Make_Absent`/`Make_Skipped`/`Make_Failed`), `Sensitive`
  Found results, `Register_Value_Provider`, the `Configuration_Provider`
  precedence slot, and `Get_Value_Source`
- Requirements: FUNC-SHELL-003 (A–F); ADR-0017
- Features: a dependency-free, hand-rolled `.env` (`KEY=value`) backend;
  root-scope self-filtering via `Command_Path`; `DB_PASS` redaction

```bash
cd value-provider-dotenv && alr build
./bin/value_provider_dotenv                  # values from the inline .env
./bin/value_provider_dotenv --host db.local  # CLI overrides the provider
```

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
   Verbose : constant Boolean := Verbose_Flag.Is_Set;
   Key     : constant String_Type := Strings.Get_Value (Key_Arg);
begin
   --  Handler implementation
end Handle_Command;
```

### Subcommand Options (Old API)
```ada
Cmd.Add_Option (My_Cmd, Par.Def_Flag ('v', "verbose", "Description"));
Cmd.Add_Option (My_Cmd, Par.Def_Option ('p', "port", True, "Description"));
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
