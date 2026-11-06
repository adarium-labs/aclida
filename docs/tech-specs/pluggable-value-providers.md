# Technical Specification: Pluggable Value Providers

**Requirements:** FUNC-SHELL-003, FUNC-SHELL-003-A..F (also extends FUNC-SHELL-002-C/-D/-E/-G/-H)
**Date:** 2026-06-08
**Status:** Implemented (roadmap CONFIG-PLUGGABLE-PROVIDERS done)

## 1. Overview

The framework exposes an abstract `Value_Provider` interface so that downstream
applications can source argument/option values from **any** backend (TOML, JSON,
`.env`, SQL, a secret manager, a remote config service) using whatever library
they choose. The framework owns only two things: (a) precedence resolution and
(b) value binding. It bundles **no** format parser and gains **zero** new
external dependencies. This is the project's ADR-0006 principle ("anystrings:
interface, not implementation") applied to value sourcing.

Registered providers populate the **Configuration_Provider** slot (position 3)
of the value-source precedence chain already reserved by FUNC-SHELL-002-C:

```
CLI  >  Environment  >  Configuration_Provider  >  Default
```

Wiring this slot exposes two latent gaps that must be fixed first (Section 6):
parsed CLI values never record their source (Gap B), and declared defaults never
enter the resolved-value chain (Gap A).

This document is a design; it produces **no Ada code**. Phase 3 (`/spec-to-ads`)
writes the `.ads`.

## 2. Affected Packages

| Package | Layer | Action | Description |
|---------|-------|--------|-------------|
| `Aclida.CLI.Value_Providers` | 4 - CLI Features | **Create** | Abstract `Value_Provider`, `Lookup`/`Name` primitives, `Lookup_Result`, `Command_Path`, `Value_Vector`, `Make_*` constructors. |
| `Aclida.CLI.Value_Source` | 4 - CLI Features | **Modify** | Rename enum literal `Configuration_File` → `Configuration_Provider`; update doc comment. (Phase-3 code edit.) |
| `Aclida.CLI.Commands.Root_Command` (`.ads`) | 4 - Entry Point | **Modify** | Add `Register_Value_Provider`; add body-private provider vector. |
| `Aclida.CLI.Commands.Root_Command` (`.adb`) | 4 - Entry Point | **Modify** | Gap B fix in `Sync_AST_To_Handles`; new `Apply_Defaults`; new `Bind_Config_Providers`; `Run` pipeline reorder. |
| `Aclida.CLI.Arguments` and the six `Aclida.CLI.Types.Constrained.*` | 3 - Types | **Modify** | Add read-only multi-value default accessors (`Default_Count` + `Get_Default_Value` or equivalent) so `Apply_Defaults` can copy defaults without touching private fields. |

No new Alire crate; `Value_Providers` lives in the existing `aclida_cli` crate.

## 3. Type Design

### 3.1 `Command_Path`

A private, `String_Type`-backed ordered sequence of command-id name segments,
representing the **declared** scope of an argument (FUNC-SHELL-003-A, user
decision 2). Root-level arguments → empty path. An option inherited by
subcommands is keyed by the command that **declared** it, never the runtime
invocation path. Operations: `Empty_Path`, `Length`, `Segment (P, I)` (with
`Pre => I <= Length (P)`). Internally a `String_Type_Vectors.Vector` (the same
anystrings-backed vector `Aclida.CLI.Arguments` already exports at
`aclida-cli-arguments.ads:113`).

### 3.2 `Value_Vector`

A private, `String_Type`-backed ordered multi-value container for `Found`
results (FUNC-SHELL-003-A, -H). Operations `Append`, `Length`,
`Element (V, I)` (with `Pre => I <= Length (V)`). Multi-value results flow
unchanged into the existing delimiter-decode + arity pipeline (Section 5).
Backed by `String_Type_Vectors.Vector`.

### 3.3 `Lookup_Result` — the four-state outcome

`Lookup_Status` = `(Found, Absent, Skipped, Failed)`.

**Recommended representation — discriminated record WITHOUT a discriminant
default, plus `Make_*` constructors:**

```ada
type Lookup_Result (Status : Lookup_Status) is private;
```

Rationale and the Ada subtlety the Sisyphus sketch got wrong:

- The Sisyphus sketch gave the discriminant a **default** (`Status := Absent`),
  which forces every variant component to be **definite**, and then asserted the
  error payload is "`Aclida.Results.Result_Type`". **That type does not exist.**
  The framework's real error currency (verified) is:
  - `Aclida.Errors.String_Error` — the error payload,
  - `Aclida.CLI.Validation.Validation_Result` (`= Single_Results.Result`, an
    instance of the **generic** `Functional.Result`) — the single-result wrapper,
  - `Aclida.CLI.Validation.Aggregate_Result` — the accumulator
    (`aclida-cli-validation.ads:84`, with `Add_Error`/`Add_Result`).
- `Functional.Result` instances are discriminated and **not guaranteed
  definite** for use as a defaulted-discriminant variant component. Rather than
  fight that, the `Failed` variant should carry the simplest definite payload
  that the aggregation path consumes directly: an `Aclida.Errors.String_Error`
  (which `Validation.Add_Error` accepts at `aclida-cli-validation.ads:90`).
- Making `Lookup_Result` **mutably discriminated** (defaulted discriminant) is
  therefore both unnecessary and a definiteness hazard. A **constrained**
  discriminated private type (no default) sidesteps the definiteness rule
  entirely: each object is created at a fixed `Status` by a `Make_*`
  constructor and is never reassigned to a different variant. This is also
  friendlier to SPARK (no mutable-discriminant discriminant-check obligations).

Constructors (the only ergonomic surface provider authors touch):

```ada
function Make_Found
  (Values : Value_Vector; Sensitive : Boolean := False) return Lookup_Result;   --  Status => Found
function Make_Absent  return Lookup_Result;                                       --  Status => Absent
function Make_Skipped return Lookup_Result;                                       --  Status => Skipped
function Make_Failed
  (Error : Aclida.Errors.String_Error) return Lookup_Result;                      --  Status => Failed
```

Accessors: `Status (R)`, `Is_Sensitive (R)`, `Values (R)` (Pre `Status = Found`),
`Error (R)` (Pre `Status = Failed`). The `Sensitive` boolean is carried on the
`Found` variant (FUNC-SHELL-003-E); on `Failed` the framework redacts based on
the *argument's* `Is_Sensitive` flag (already present at
`aclida-cli-arguments.ads:387`).

### 3.4 `Value_Provider`

```ada
type Value_Provider is abstract tagged limited private;
type Value_Provider_Access is access all Value_Provider'Class;
```

`limited` because providers commonly wrap non-copyable resources (file handles,
DB connections, secret-manager clients) and the framework holds only non-owning
references (FUNC-SHELL-003-B). Two abstract dispatching primitives:

```ada
function Name (Self : Value_Provider) return String_Type is abstract;
function Lookup
  (Self      : Value_Provider;
   Long_Name : String_Type;
   Path      : Command_Path) return Lookup_Result is abstract;
```

`Name` identifies the provider in diagnostics (FUNC-SHELL-003-A/-D/-F).
`Lookup` resolves exactly one argument per call, keyed by long name + declared
command path. Failures are reported via `Make_Failed`. An exception a provider
raises during a run is caught at the dispatch boundary and reported as the
`callback-error` internal error with exit code 3 (`llr_20_shell.54`, ADR-0042
layer 7); it does not propagate out of `Run`.

## 4. Interface Design

### Registration (on `Root_Command`, FUNC-SHELL-003-B)

```ada
procedure Register_Value_Provider
  (Root     : in out Root_Command;
   Provider : Aclida.CLI.Value_Providers.Value_Provider_Access)
with Pre => Provider /= null;
```

- Pre: `Provider /= null` (mirrors `Register_Hook`'s `Pre => Hook /= null`,
  `aclida-cli-commands-root_command.ads:228`).
- Post: provider appended to a body-private vector preserving **registration
  order** (first registered, first consulted; deterministic).
- Storage: mirror the **`Env_Entity_Vectors`** pattern exactly
  (`aclida-cli-commands-root_command.ads:1090-1095`): a wrapper record holding a
  nullable `Value_Provider_Access`, stored in a
  `SPARK.Containers.Formal.Unbounded_Vectors` instance. (The wrapper holds an
  opaque handle, ADR-0042 layer 6, so the formal vector's generic matching uses its predefined
  equality — the same reason `Env_Entity_Handle` is a wrapper.)
- Body-internal accessors `Get_Provider_Count` / `Get_Provider (Index)` feed
  `Bind_Config_Providers`; the vector is never exposed publicly.

### `Lookup` / `Name` — see Section 3.4.

## 5. Run-Pipeline Integration

### 5.1 Phase order (target, in `Run`, `root_command.adb:1984`)

```mermaid
flowchart TD
    Parse["Parse argv"]
    Sync["Sync_AST_To_Handles (Gap B fix: Set_Value_Source (.., CLI) for parsed values)"]
    Env["Bind_Env_Entities (unchanged; sets Environment) [adb:2260]"]
    Cfg["Bind_Config_Providers (NEW; sets Configuration_Provider)"]
    Def["Apply_Defaults (NEW, Gap A; sets Default)"]
    Val["Validate: arity + custom validators + relationships [adb:2309]"]
    Disp["Dispatch handler"]
    Parse --> Sync --> Env --> Cfg --> Def --> Val --> Disp
```

`Bind_Config_Providers` and `Apply_Defaults` each act **only** on arguments whose
`Get_Value_Source = Unset` at the moment they run. This makes the pipeline
order-stable and idempotent: a later phase can never demote a
higher-precedence source.

### 5.2 `Bind_Config_Providers` algorithm (per argument)

For each registered custom argument `A` whose `Command_Id` matches the resolved
command scope **and** `Get_Value_Source (A) = Unset`:

1. `Long := Get_Long_Name (A)` (`aclida-cli-arguments.ads:638`); for positionals
   with no long name, use `Get_Name (A)` — the same key env binding uses.
2. `Path := declared command path for A` (Section 5.4).
3. For each registered provider `P`, in registration order:
   - `R := P.Lookup (Long, Path)`.
   - `Found`  → for each value in `R.Values`, call
     `Args.Add_Value_From_String (A.all, V)`; on per-value coercion failure
     append to `Validation_Errors` (Section 7) and stop binding this argument;
     on success call `Set_Value_Source (A.all, Configuration_Provider)` and
     **break** (first-Found-wins; no cross-provider merging).
   - `Skipped` / `Absent` → continue to next provider.
   - `Failed` → append `R.Error` to `Validation_Errors` via
     `Val.Add_Error` and **continue** to the next provider (no short-circuit,
     FUNC-SHELL-003-D).

This mirrors `Bind_Env_Entities` (`adb:1896`) which already iterates entities,
calls `Add_Value_From_String`, then `Set_Value_Source (.., Environment)`.

### 5.3 `Apply_Defaults` algorithm (Gap A, FUNC-SHELL-002-C pos. 4)

For each registered custom argument `A` whose `Get_Value_Source = Unset` **and**
has a declared default: copy each default value into the typed values via the
public default accessor (Section 6.3) + `Add_Value_From_String`, then
`Set_Value_Source (A.all, Default)`. Multi-value defaults copy all elements.

### 5.4 Declared command path computation

The `Custom_Arg` record stores a `Command_Id` (`root_command.ads:190,305`). The
declared path for `A` is the chain of command **name** segments from root to
`A.Command_Id`, resolved against `Root_Cmd.Registry`. Root-declared args →
`Empty_Path`. This is computed once per argument inside `Bind_Config_Providers`
using existing registry/path helpers (`Cmd.Path_*`). Note: this is the
**declared** scope, decoupled from `Resolution.Path` (the runtime invocation
path) per user decision 2.

## 6. Gap A & Gap B Fixes (prerequisites)

### 6.1 Gap B — `Sync_AST_To_Handles` never sets CLI source

`Sync_AST_To_Handles` (`adb:1634`) binds positional tokens (`adb:1679`) and
option values (`adb:1862`) via `Add_Value_From_String` but never calls
`Set_Value_Source (.., CLI)`. Consequently `Get_Value_Source` returns `Unset`
even for `--foo=bar`, and every downstream phase keys off `Unset`. **Fix:** after
a successful `Add_Value_From_String` for a registered argument/option, call
`Args.Set_Value_Source (Reg_Arg.all, CLI)` (positionals) and the equivalent for
matched options (`Matched_Arg.all`, `adb:1862`). This is a prerequisite for both
new phases.

### 6.2 Gap A — defaults never enter the chain

Each constrained type stores `Default_Values` privately (e.g.
`aclida-cli-types-constrained-strings.ads:872`) but only exposes
`Get_Default_Value_As_String` (single-value, for help display,
`aclida-cli-arguments.ads:489` default `Empty_String`). Nothing copies defaults
into `Typed_Values`, so `Get_Value` returns the type zero/empty when only a
default was declared. **Fix:** the new `Apply_Defaults` phase (Section 5.3).

### 6.3 Public accessors to add (no private-field reach-through)

`Apply_Defaults` must read defaults through public API only. Add, dispatching
from `Abstract_Argument` and overridden in each constrained type:

- `function Default_Count (Argument_Instance : access Abstract_Argument) return Natural` (default `0`).
- `function Get_Default_Value (Argument_Instance : access Abstract_Argument; Index : Positive) return String_Type`
  (default `Empty_String`), `Pre => Index <= Default_Count (...)`, returning the
  Index-th declared default rendered as `String_Type` (so it re-enters the
  standard `Add_Value_From_String` coercion path).

Files to override in: `aclida-cli-types-constrained-strings.ads`,
`-integers.ads`, `-floats.ads`, `-enumerations.ads`, `-modular.ads`,
`-fixed_point.ads` (all confirmed to hold a private `Default_Values` vector).
`Get_Default_Value_As_String` stays for help rendering; the new pair serves
multi-value binding. (A single accessor reused for both is acceptable if the
implementer prefers, but the count+index pair is the minimal honest contract.)

## 7. Error Handling

No exceptions in library code (project rule, FUNC-SHELL-003-A/-D). All provider
and coercion errors are aggregated into the existing
`Aclida.CLI.Validation.Aggregate_Result` (`Validation_Errors` in `Run`) via
`Val.Add_Error`, exactly like CLI/env errors today (`adb:1682`, `adb:1928`).

- `Failed` payload (`Aclida.Errors.String_Error`) is appended verbatim
  (subject to redaction, Section 8), prefixed with the provider `Name` and the
  argument long name, e.g. `error for field 'port' provided by the TOML provider`
  (FUNC-SHELL-003-F).
- Type-coercion failures of a `Found` value reuse the FUNC-SHELL-002-D pipeline:
  `Add_Value_From_String` raises `Constraint_Error` internally; the binding loop
  catches it locally (as `Bind_Env_Entities` does) and converts to an aggregate
  error naming the provider + argument. The error message identifies the source
  by provider `Name`, not by a literal value.
- All failures are collected (no first-failure abort), so the user sees a
  complete diagnostic before `Run` returns `Exit_Usage_Error`.

## 8. Sensitive Redaction

Redaction is a **framework** duty (FUNC-SHELL-003-E); providers only flag.
A value is sensitive if `R.Is_Sensitive` is true **or** `Args.Is_Sensitive (A)`
is true (`aclida-cli-arguments.ads:387`). When sensitive:

- The framework MUST NOT emit the raw `String_Type` value (or any default/
  resolved value) in any error, diagnostic, log, or help text.
- Error messages reference only the argument long name + provider `Name` + a
  fixed placeholder (e.g. `[redacted]`). The redaction is applied at the point
  the aggregate error string is **constructed** in `Bind_Config_Providers`, so a
  sensitive `Found` value is never concatenated into a message.
- For a sensitive `Failed` result, the framework must scrub any portion of the
  `String_Error` payload that could embed the raw value. Recommended: when the
  argument/result is sensitive, **replace** the provider-supplied message with a
  framework-controlled fixed form (`<long-name>: value from <Name> failed
  validation [redacted]`) rather than trusting the provider's payload text.
- This reuses and extends FUNC-SHELL-002-E/-G (env-var sensitive handling).

## 9. Framework Survey

| Framework | Supports separating sourcing from parsing? | Approach |
|-----------|-------------------------------------------|----------|
| clap (Rust) | Yes (via ecosystem) | Core ships **no** config parser; `ValueSource` enum is just `{DefaultValue, EnvVariable, CommandLine}` (`value_source.rs`). External `config-rs`/`figment` layer config and merge into matches. Precedence is the layering library's concern, not clap's. |
| click (Python) | Partial | `auto_envvar_prefix` for env; config sourcing is conventionally done by the app reading a file and passing values as `default_map`. No bundled format parser in core. |
| cobra (Go) | Yes | Cobra delegates **all** config to **Viper**; Viper layers flags > env > config-file > defaults and does the format parsing (TOML/YAML/JSON). Cobra core never parses formats. The clean split (parser vs. config layering) is the canonical prior art. |
| optparse-applicative (Haskell) | No | Parser-combinator focused on CLI tokens; no env/config layering in core. Apps compose config separately. |
| picocli (Java) | Yes | `IDefaultValueProvider` is a single-method hook: `String defaultValue(ArgSpec argSpec)`. It is an **abstract** lowest-precedence value source; picocli ships `PropertiesDefaultProvider` as a convenience but the interface is the contract. No mandatory bundled format. |

**What each got right / wrong, and what Aclida adopts:**

- **Cobra/Viper** got the *separation of concerns* right but couples the
  *precedence policy* into Viper (a heavy dependency). Aclida adopts the
  separation but keeps precedence **in the framework** (the documented
  FUNC-SHELL-002-C chain), so no Viper-class dependency is needed.
- **picocli `IDefaultValueProvider`** got the *abstract hook* right but is
  **single-valued** (`String`), **lowest-precedence only** (it *is* the default
  layer), keyed only by `ArgSpec`, and gives the provider no
  command-path/secret/multi-value awareness. Aclida improves on it with:
  multi-value `Found` results, an explicit `Skipped` self-filter, a `Failed`
  state aggregated rather than thrown, a `Sensitive` flag, and a declared
  `Command_Path` key — while placing providers at precedence position **3**
  (above defaults, below env/CLI), which is strictly more useful than picocli's
  defaults-only slot.
- **clap's `ValueSource`** validates Aclida's `Value_Source` enum design; the
  rename `Configuration_File → Configuration_Provider` keeps the same spirit
  (origin tracking) while reflecting the rescope.

Net: Aclida's `Value_Provider` is the picocli hook generalized (multi-state,
multi-value, path-scoped, secret-aware) with cobra/viper's
parsing-vs-precedence split, but with precedence owned by the framework so the
dependency surface stays empty.

## 10. SPARK Strategy

- `Aclida.CLI.Value_Source` stays `Pure` (pure enum) after the rename.
- `Aclida.CLI.Value_Providers` **cannot** be `Pure` or `Preelaborate`: it must
  `with Aclida.Errors`/`Aclida.CLI.Validation` currency and the anystrings
  `String_Type` backend. `Aclida.Results` is declared only `with SPARK_Mode`
  (no `Pure`/`Preelaborate`, `aclida-results.ads:33`); `Functional.Result` is
  `Preelaborate` but `Aclida.Results` is not, so the new package follows
  `Root_Command`'s lead: `SPARK_Mode => On` where provable, **no** categorization
  pragma.
- **Provable:** `Command_Path` and `Value_Vector` operations (bounded index
  preconditions, `Segment`/`Element` with `Pre => I <= Length`), the `Make_*`
  constructors (total functions), and the `Status`/accessor preconditions on
  `Lookup_Result`.
- **Limited by abstract dispatch:** `Lookup` is `abstract` and dispatching, so
  the prover cannot reason about provider bodies (they are user code). The
  framework proves only its *own* obligations: that it never calls `Values (R)`
  unless `Status (R) = Found`, never `Error (R)` unless `Failed`, and only binds
  `Unset` arguments. The exception policy at the boundary (ADR-0042 layer 7) is a
  **trusted contract** of the dispatch body (`docs/proof/boundaries.md`, B-CB-1), not a
  proof obligation, because the body is external.
- Constrained discriminant (no default) on `Lookup_Result` avoids
  mutable-discriminant discriminant-check VCs.
- Expected `pragma Annotate (GNATprove, ...)` only if the formal-vector
  `Append`/`Length` round-trip on `Value_Vector` needs a false-alarm
  suppression; otherwise none anticipated. Run a `gnatprove` sweep at validation
  and file a roadmap follow-up for any residual unproved check rather than
  blocking.

## 11. Dependencies

- **Zero new external/Alire dependencies.** This is the entire point of the
  rescope (FUNC-SHELL-003; NFR-DEP). No JSON/YAML/TOML parser is shipped.
- Internal `with` additions: `Value_Providers` withs `String_Types`,
  `Aclida.Errors`, and (for the `Failed` payload) the validation/error currency.
  `Root_Command` (`.adb`) gains a `with Aclida.CLI.Value_Providers`.
- API impact: `Register_Value_Provider` is purely additive. The enum-literal
  rename `Configuration_File → Configuration_Provider` is the only
  source-incompatible change; verified to be used **only** in its own `.ads`
  definition today, so the blast radius is one file (plus the new code that
  references the new name). Pre-release rules apply — no deprecation shim needed.

## 12. Risks and Open Questions

1. **`Failed` payload type.** *Risk:* the Sisyphus sketch named a non-existent
   `Aclida.Results.Result_Type`; the real currency is `Aclida.Errors.String_Error`
   / `Validation.Aggregate_Result`. *Recommendation (mine):* carry
   `Aclida.Errors.String_Error` in `Make_Failed`, because `Validation.Add_Error`
   consumes it directly and it is definite/simple. Re-confirm `String_Error`'s
   public constructors during Phase 3.

2. **Discriminant default vs. constructor-only.** *Risk:* a defaulted
   discriminant forces every variant definite and risks the
   `Functional.Result`/vector definiteness rule. *Recommendation:* use a
   **constrained** discriminated private type (no default) + `Make_*`
   constructors. Slightly less convenient for ad-hoc `case` destructuring, but
   safe and SPARK-friendly. Provide `Status`/`Is_*` inspectors to compensate.

3. **Default accessor shape (Gap A).** *Risk:* adding `Default_Count` +
   `Get_Default_Value` to six constrained packages is broad surface. *Alt:* reuse
   the existing single-value `Get_Default_Value_As_String` and only support
   single-value defaults in `Apply_Defaults` initially. *Recommendation:* add the
   count+index pair — multi-value defaults are required for parity with
   multi-value env/provider values (FUNC-SHELL-002-H / -003-H), and the existing
   single accessor cannot express them.

Additional, lower-severity items:

4. **Positional key.** Providers are keyed by long name; positionals without a
   long name fall back to `Get_Name`. Document this in the `Lookup` contract so
   provider authors know what key they receive. (Consistent with env binding.)

5. **ADR number.** The Sisyphus plan cites "ADR-0014", but `0014` is already
   *shell-completion-architecture*. The new ADR must be **ADR-0017** (next free).
   Flagging so Phase-0 docs don't collide.

6. **`Aggregate_Result` capacity.** `Aggregate_Result` is bounded
   (`Max_Errors : Positive`, `aclida-cli-validation.ads:84`). Many failing
   providers × many args could exceed capacity. Recommend verifying the
   configured `Max_Errors` in `Run` comfortably exceeds
   `provider_count × arg_count`, or that `Add_Error` degrades gracefully at the
   cap. Likely a non-issue at realistic scale; note for the implementer.

> **New ADR required:** ADR-0017 "Pluggable Value Providers Instead of Bundled
> Config Parsers" — records the interface-not-implementation decision, cites
> ADR-0006 precedent and the cobra/viper + picocli prior art, and answers the
> "batteries-included TOML" counter-argument.
