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

The framework will support these strategies (configurable per-application):

```ada
type Conflict_Strategy is (
   Local_Priority,   -- Default: local overrides parent
   Global_Priority,  -- Parent overrides local
   Strict_Error,     -- Raise error on conflict
   Merge_Values      -- Combine into list (for applicable types)
);
```

## API for Accessing Values

```ada
-- Get effective value (per configured strategy)
function Get_Option (Name : String_Type) return String_Type;

-- Get value from specific level
function Get_Local_Option (Name : String_Type) return String_Type;
function Get_Parent_Option (Name : String_Type) return String_Type;
function Get_Root_Option (Name : String_Type) return String_Type;

-- Get full inheritance chain
function Get_Option_Chain (Name : String_Type) return String_Type_Array;
```

## Links

* Related to: FUNC-PARSE-005, FUNC-PARSE-008
* Similar behavior in: Cobra, Commander.js, Click
