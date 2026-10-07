# Local Priority for Conflict Resolution

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-12-03

## Context and Problem Statement

When the same option is defined at multiple levels (global, command, sub-command), how should conflicts be resolved? For example, if `--verbose` is defined globally and also in a sub-command, which value should take precedence?

## Decision Drivers

* User expectations from other CLI frameworks
* Intuitive behavior for developers
* Configurability for edge cases
* Consistency with POSIX conventions

## Considered Options

* Global priority (parent options override local)
* Local priority (local options override parent)
* Strict mode (error on any conflict)
* Merge strategy (combine values somehow)

## Decision Outcome

Chosen option: "Local priority as default with configurable behavior", because:
- Most intuitive: specific (local) overrides general (global)
- Consistent with Cobra (Go) and Commander.js behavior
- Users can still access parent values via explicit API
- Configurable for cases where different behavior is needed

### Positive Consequences

* Matches user expectations from other frameworks
* Sub-commands can specialize global behavior
* Parent values still accessible when needed
* Flexibility through configuration

### Negative Consequences

* Can hide global options unexpectedly
* Need clear documentation about behavior
* API must expose access to different levels

## Configuration Options

The strategy enumeration is declared in `Aclida.CLI.Command.Options`
(`libs/cli/src/aclida-cli-command-options.ads`):

```ada
type Conflict_Strategy is
  (Local_Priority,   --  Default: local (subcommand) overrides parent/root
   Global_Priority,  --  Parent/root overrides local
   Strict_Error,     --  Raise error on any conflict
   Merge_Values);    --  Combine values into list
```

It is configured per application on the root command
(`libs/cli/src/aclida-cli-commands-root_command.ads`); the default is
`Local_Priority`:

```ada
procedure Set_Conflict_Strategy
  (Root : Root_Command_Access; Strategy : Aclida.CLI.Command.Options.Conflict_Strategy);
function Get_Conflict_Strategy (Root : Root_Command_Access) return Aclida.CLI.Command.Options.Conflict_Strategy;
```

## API for Accessing Values

The level-aware accessors live in `Aclida.CLI.Context`
(`libs/cli/src/aclida-cli-context.ads`, `Opt` renames
`Aclida.CLI.Command.Options`):

```ada
type Option_Result is record
   Found : Boolean;
   Value : String_Type;
end record;

--  Effective value under the given strategy
function Get_Option
  (Ctx : Execution_Context; Name : String_Type; Strategy : Opt.Conflict_Strategy) return Option_Result;

--  Value from one level only
function Get_Local_Option (Ctx : Execution_Context; Name : String_Type) return Option_Result;
function Get_Parent_Option (Ctx : Execution_Context; Name : String_Type) return Option_Result;
function Get_Root_Option (Ctx : Execution_Context; Name : String_Type) return Option_Result;

--  Every value from root to leaf
function Get_Option_Chain (Ctx : Execution_Context; Name : String_Type) return Opt.Value_Vector;
```

These accessors identify an option by name. They are the one by-name exception
to ADR-0015, kept because the captured-handle pattern does not yet expose
per-level option history; a future LEVEL-AWARE-CAPTURED-OPTIONS feature will
migrate them (package header of `libs/cli/src/aclida-cli-context.ads`).

## Links

* Related to: FUNC-PARSE-005, FUNC-PARSE-008
* Similar behavior in: Cobra, Commander.js, Click
* Related: ADR-0015 (these level-aware by-name accessors are its one sanctioned exception until LEVEL-AWARE-CAPTURED-OPTIONS)
* Related: ADR-0029 (occurrences of one option are a different concern from conflicts between same-named options at different levels)
