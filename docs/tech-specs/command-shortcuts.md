# Technical Specification: Command Shortcuts (argv Token Expansion)

**Requirements:** FUNC-SHELL-011, FUNC-SHELL-011-A..-G
**Date:** 2026-07-03
**Status:** Implemented (roadmap CMD-SHORTCUTS done)

## 1. Overview

Command shortcuts are single-token argv rewrites applied **before** lexing,
parsing, or command routing. When the first positional token of an invocation
matches a registered shortcut, the framework substitutes that one token with
its ordered expansion sequence, appends the remaining trailing tokens
unchanged, and hands the resulting argv to the existing parser as if the user
had typed the expanded form directly. Given the shortcut `radd → remote add`
registered on `my_app`, the invocation

```
my_app radd origin https://example.com
```

is presented to the lexer as

```
my_app remote add origin https://example.com
```

Shortcuts are **not** command aliases. FUNC-CMD-002 / FUNC-CMD-008 aliases
give one command an alternative *name*; `co` and `checkout` resolve to the
same command object. A shortcut expands one input token into *many* tokens
and operates at the argv level, before command lookup. The two mechanisms are
independent and may coexist on the same application (FUNC-SHELL-011
statement, and the COMMENT block resolving Q1..Q6).

The provider pattern reuses the shape validated by FUNC-SHELL-003 /
ADR-0017 (Pluggable Value Providers): an abstract `Shortcut_Provider` type
with `Name` / `Lookup` / `List` primitives, a first-found-wins registration
order, and a `Failed`-state discipline that aggregates errors through the
`Aclida.Results` / `Aclida.Errors` currency rather than raising. The
`Shortcut_Provider` and `Value_Provider` interfaces are **orthogonal**: no
shared abstract root; users compose both on a single type via Ada
multi-interface inheritance. That "pattern, not base class" stance is the
subject of a companion ADR (see §10).

Expansion is **opt-in** per `Root_Command` (`Enable_Shortcuts`) and **zero
cost** when disabled: no argv scan, no provider consultation, no shortcut
allocation. Expansion is **single-pass**: an expansion token that itself
matches a registered shortcut is *not* re-expanded — this eliminates cycle
detection and bounds work to O(1). Collisions with real subcommand names are
rejected at **registration time**; the real command always wins (silent
shadowing is not permitted).

This document is a design; it produces **no Ada code**. Phase 3
(`/spec-to-ads`) writes the `.ads`.

## 2. Affected Packages

| Package | Layer | Action | Description |
| `Aclida.CLI.Shortcuts` | 4 – CLI Features | **Create** | Abstract `Shortcut_Provider`, `Lookup_Result` (tristate), `Token_Vector`, `Entries`, `Make_*` constructors, `Static_Shortcut_Provider`, `File_Shortcut_Provider`. |
| `Aclida.CLI.Commands.Root_Command` (`.ads`) | 4 – Entry Point | **Modify** | Add `Enable_Shortcuts`, `Register_Shortcut_Provider`, `Register_Builtin_Shortcut_Command`; add body-private provider vector and `Shortcuts_Enabled` flag. |
| `Aclida.CLI.Commands.Root_Command` (`.adb`) | 4 – Entry Point | **Modify** | Argv rewrite phase at the head of `Run`; provider-registration collision walk; helper subprograms; wire-up of the optional `shortcut` builtin. |

**Package placement rationale.** The FUNC-SHELL-011 requirement text
mandates `Aclida.CLI.Shortcuts` (statement line 827) rather than
`Aclida.CLI.Shortcut_Providers`. The `Shortcuts` name is chosen because the
package hosts more than a provider interface: it also owns the concrete
`Static_/File_Shortcut_Provider` bodies, the `Token_Vector`/`Entries` value
types, and the shape of the built-in `shortcut` subcommand. Compare with
`Aclida.CLI.Value_Providers`, whose package holds only the interface plus
supporting value types; there, no concrete provider ever ships in-tree
(ADR-0017). For shortcuts we do ship two concrete providers, so a broader
domain package name is honest. Same crate (`aclida_cli`), no new Alire
dependency (§7).

## 3. Type Design

### 3.1 `Token_Vector`

A private, `String_Type`-backed ordered container of argv tokens produced by
a `Found` lookup and consumed by the expansion phase. Analogous in shape to
`Aclida.CLI.Value_Providers.Value_Vector`, but **a distinct, new type**:
the two vectors are semantically different (one holds argument *values*
scoped to a single argument; the other holds *raw argv tokens* forming a
subcommand invocation), and future divergence — for example, per-token
provenance metadata for the diagnostic trace (FUNC-SHELL-011-G) — is
foreseeable. Reusing `Value_Vector` would couple the two features and would
force any evolution of one to consider the other.

Operations: `Empty_Tokens`, `Length`, `Element (V, I)` with
`Pre => I <= Length (V)`, and `Append (V, T)`. Backed internally by the
existing `Aclida.CLI.Arguments.String_Type_Vectors.Vector` instance (same
substrate used by `Value_Vector` and `Command_Path`).

### 3.2 `Lookup_Result` — tristate outcome

`Lookup_Status = (Found, Absent, Failed)`.

The **fourth** state (`Skipped`) present on `Value_Provider` is deliberately
omitted: shortcuts are globally scoped in v1 (root-only, FUNC-SHELL-011-G),
so no per-command self-filtering path motivates `Skipped`. A future
`Scoped_Absent` may be added if per-subcommand scoping is introduced; the
tristate design accommodates that extension without breaking Found/Absent
semantics (see §10).

Representation follows the same **constrained discriminated private type**
pattern that ADR-0017 settled for `Value_Provider.Lookup_Result`
(`aclida-cli-value_providers.ads:174`): no discriminant default, `Make_*`
constructors, definite variants, SPARK-friendly (no mutable-discriminant
VCs).

```ada
type Lookup_Result (Status : Lookup_Status) is private;
```

Constructors and inspectors:

```ada
function Make_Found  (Tokens : Token_Vector) return Lookup_Result;      -- Status => Found
function Make_Absent return Lookup_Result;                              -- Status => Absent
function Make_Failed (Error : Aclida.Errors.String_Error)
                     return Lookup_Result;                              -- Status => Failed

function Status       (R : Lookup_Result) return Lookup_Status;
function Is_Found     (R : Lookup_Result) return Boolean;
function Is_Absent    (R : Lookup_Result) return Boolean;
function Is_Failed    (R : Lookup_Result) return Boolean;
function Tokens       (R : Lookup_Result) return Token_Vector
  with Pre => Is_Found  (R);
function Error        (R : Lookup_Result) return Aclida.Errors.String_Error
  with Pre => Is_Failed (R);
```

**No shared type root with `Value_Providers.Lookup_Result`.** This is a
distinct type by design (see FUNC-SHELL-011-B statement, "shares no code or
inheritance"). The two types happen to share shape; that is a convention
(the ADR in §10), not a subtyping relationship.

### 3.3 `Shortcut_Provider` — abstract interface

```ada
type Shortcut_Provider is abstract tagged limited private;

type Nullable_Shortcut_Provider_Access is access all Shortcut_Provider'Class;
subtype Shortcut_Provider_Access is not null Nullable_Shortcut_Provider_Access;
```

The `Nullable` / `not null` split mirrors the ADR-0017 refactor already
verified on `Value_Provider` (`aclida-cli-value_providers.ads:284-303`):

- `Nullable_Shortcut_Provider_Access` is the storage type used by the
  body-private SPARK formal vector (whose elements default-initialise).
- `Shortcut_Provider_Access` (a `not null` subtype) is the *only* type
  accepted by registration and management APIs. The non-null guarantee
  becomes a type-system property rather than a per-call precondition,
  eliminating boilerplate and null-check obligations.

`limited` because concrete providers commonly wrap non-copyable resources
(file handles, DB connections) and the framework holds only non-owning
references.

Three dispatching primitives:

```ada
function Name   (Self : Shortcut_Provider) return String_Type is abstract;
function Lookup (Self : Shortcut_Provider; Token : String_Type)
                 return Lookup_Result                            is abstract;
function List   (Self : Shortcut_Provider) return Entries        is abstract;
```

- `Name` returns a stable diagnostic identifier (for example
  `"file:.myapp/shortcuts.toml"`); embedded verbatim in every
  shortcut-related error and in the parse-failure trace annotation
  (FUNC-SHELL-011-G, §8).
- `Lookup` takes **only** the candidate token — no `Command_Path` parameter
  (unlike `Value_Provider.Lookup`), because shortcuts are root-scoped in v1.
  A future command-scoped variant may add a `Path` parameter without
  breaking the current shape.
- `List` enumerates every `(Token, Expansion)` pair the provider currently
  holds. Used by the framework at registration time for the collision walk
  (§4.2) and by the built-in `shortcut list` command (§4.3). Providers
  **guarantee stable ordering across calls**; consumers relying on a
  human-readable rendering (`shortcut list`) sort alphabetically before
  display, but the framework's own consumption paths do not rely on any
  particular order.

The `Entries` type is a private ordered container of `(Token, Expansion)`
pairs, `String_Type` / `Token_Vector`-backed. Its constructors mirror
`Token_Vector`: `Empty_Entries`, `Length`, `Token (E, I)`,
`Expansion (E, I)`, `Append (E, T, X)`.

**Exception boundary.** Any internal failure is reported through `Make_Failed`.
An exception a shortcut provider raises during a run is caught at the dispatch
boundary and reported as the `callback-error` internal error with exit code 3,
naming the exception and its message (`llr_20_shell.55`, ADR-0042 layer 7). The
public `Bind_Shortcuts` and `Register_Shortcut_Provider` report it as an outcome
value instead, `Aclida.CLI.Callback_Outcome.Outcome` (`llr_20_shell.58`,
`llr_20_shell.59`; human decision 2026-11-06, errors as values). Documented contract (not a proof obligation,
since provider bodies are user code); mirrors the equivalent stance on
`Value_Provider`.

### 3.4 `Static_Shortcut_Provider` — in-memory concrete

```ada
type Static_Shortcut_Provider is new Shortcut_Provider with private;
```

In-memory map from `String_Type` token to `Token_Vector` expansion,
populated at application start-up. Public subprograms (FUNC-SHELL-011-D):

```ada
procedure Add
  (Self      : in out Static_Shortcut_Provider;
   Token     : String_Type;
   Expansion : Token_Vector;
   Result    : out Aclida.Results.Result_Type);

procedure Remove
  (Self   : in out Static_Shortcut_Provider;
   Token  : String_Type;
   Result : out Aclida.Results.Result_Type);

procedure Clear (Self : in out Static_Shortcut_Provider);
```

**`Add` takes a pre-built `Token_Vector`, not a whitespace-delimited
`String_Type`.** This is a deliberate deviation from the wording in
FUNC-SHELL-011-D's statement (which describes `Expansion : String_Type`).
Whitespace tokenisation of a `String_Type` is the same portability trap
called out in `.opencode/skills/ada-conventions/SKILL.md` under
*Backend-Agnostic Code*: `Character_Type = 'space'`, ASCII vs. Latin-1
boundary conversion, `To_Lower` overloading against the four backends. By
requiring the caller to pre-split, the provider itself carries no
whitespace-parsing code, its Ada body is trivially portable across all four
`STRING_TYPE` backends, and the (small amount of) tokenisation logic lives
in exactly two places: (a) the built-in `shortcut add` command handler
(which parses a positional-argument list rather than a delimited string —
FUNC-SHELL-011-F: `shortcut add <token> <expansion…>`), and (b) any
user-supplied loader for `File_Shortcut_Provider`. **Open question 1 in
§9** notes this deviation and recommends amending the requirement wording.

Semantics:
- If `Token` already has a mapping, the previous expansion is replaced.
- `Add` is the storage primitive and performs no collision check. Seeds
  installed before registration are checked by `Register_Shortcut_Provider`
  (§4.2). Later additions, including the built-in `shortcut add`
  (FUNC-SHELL-011-F), go through `Root_Command.Add_Shortcut` (§4.4), which
  checks the token against the root's sub-command names and aliases and against
  the tokens of the other registered providers, before any mutation, and only
  then calls `Add`.
- `Remove` returns a failure `Result` if `Token` is not registered.
- `Clear` unconditionally empties the map.

Storage: SPARK-friendly formal ordered container keyed by `String_Type` (an
`SPARK.Containers.Formal.Unbounded_Vectors` of `(Token, Expansion)` pairs
preserves insertion order and gives `List` an obvious stable iteration).

### 3.5 `File_Shortcut_Provider` — file-backed with developer-supplied serializer

```ada
type File_Shortcut_Provider is new Shortcut_Provider with private;

type Load_Callback is access function
  (Path : String_Type; Result : out Entries) return Aclida.Results.Result_Type;

type Save_Callback is access procedure
  (Path : String_Type; Values : Entries; Result : out Aclida.Results.Result_Type);
```

Constructor:

```ada
function Create
  (Path : String_Type;
   Load : Load_Callback;
   Save : Save_Callback) return File_Shortcut_Provider;
```

`Load` and `Save` MUST NOT be null (subtype-enforced via a `not null` variant
of the access types). `Create` calls `Load` once eagerly to populate an
in-memory `Entries`; subsequent `Lookup`/`List` calls operate against that
in-memory cache. `Add`/`Remove` mutate the cache, then invoke `Save` so the
backing file is always consistent with in-memory state (FUNC-SHELL-011-E,
sentence 2 of paragraph 4). If `Save` returns a failure `Result_Type`, the
in-memory mutation is rolled back and the failure surfaces to the caller of
`Add`/`Remove` (see §8, "Rollback on Save failure").

**The framework bundles no parser.** TOML / JSON / INI / plain `k=v` is
entirely the developer's concern (FUNC-SHELL-011-E, sentences 3–4 —
ADR-0017 precedent). This is the direct analogue of the "we own composition,
users own formats" split for `Value_Provider`.

### 3.6 `Entries`

Private, `(String_Type, Token_Vector)` pair vector; source order preserved.
Used by (a) the serializer callback contract of §3.5, (b) the return type of
`Shortcut_Provider.List`, and (c) the sorted-render input for `shortcut
list`. See §3.3 for the constructor/accessor set.

## 4. Interface Design

### 4.1 `Enable_Shortcuts`

```ada
procedure Enable_Shortcuts (Root : Root_Command_Access)
  with Pre => Root /= null;
```

Sets a body-private `Shortcuts_Enabled` boolean on the root. **Idempotent**:
repeat calls are no-ops. **Opt-in default = false**: without a call, the
expansion phase in `Run` (§5) short-circuits on the first `if not
Root.Shortcuts_Enabled then return; end if;`, so an application that never
uses shortcuts pays no cost — no argv scan, no provider consultation, no
`Token_Vector` allocation (FUNC-SHELL-011-A, sentence 3).

Also legal for parity with the two-shape `Register_Value_Provider`
(`aclida-cli-commands-root_command.ads:289,304`):

```ada
procedure Enable_Shortcuts (Root : in out Root_Command);
```

### 4.2 `Register_Shortcut_Provider`

```ada
procedure Register_Shortcut_Provider
  (Root     : Root_Command_Access;
   Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access;
   Result   : out Aclida.Results.Result_Type;
   Outcome  : out Aclida.CLI.Callback_Outcome.Outcome)
  with Pre => Root /= null;

procedure Register_Shortcut_Provider
  (Root     : in out Root_Command;
   Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access;
   Result   : out Aclida.Results.Result_Type;
   Outcome  : out Aclida.CLI.Callback_Outcome.Outcome);
```

Non-null on `Provider` is guaranteed by the `Shortcut_Provider_Access`
subtype (§3.3). The **collision walk** happens here:

1. Enumerate the provider's current shortcuts via `Provider.List`.
2. For each `(Token, _)` pair, check `Token` against every subcommand *name*
   registered on `Root` (via the existing `Root.Registry` name-lookup
   helpers). A `Token` equal to an existing subcommand name is a
   collision — the real command wins (FUNC-SHELL-011-G, "Name collision
   policy").
3. If any collision is found, `Result` is a failure whose message names the
   colliding token, the provider (`Provider.Name`), and the shadowed
   subcommand. **The provider is not registered** in that case (fail-fast
   registration; no partial state).
4. Otherwise, append `(Ptr => Provider)` to the body-private
   `Shortcut_Provider_Vectors.Vector` and set `Result` to success.

**Ordering.** Providers are consulted in registration order at expansion
time; first-registered, first-consulted. For a given token the first
provider returning `Found` wins (§5.2).

**Provider must be fully populated before Register.** Adding a new
shortcut *after* registration (e.g. via `shortcut add` at runtime) goes
through `Root_Command.Add_Shortcut` (§4.4), which runs the collision checks
before it calls the provider's `Add` (§3.4). `Add` itself checks no
collision. The framework does not re-walk the whole provider after
registration; the checks of `Add_Shortcut` cover the one token being added.

**Storage** mirrors `Value_Providers` exactly
(`aclida-cli-commands-root_command.ads:1155-1166`): a
`Shortcut_Provider_Handle` wrapper (an opaque `Shortcuts.Handle.Handle`, ADR-0042 layer 6) inside an
`SPARK.Containers.Formal.Unbounded_Vectors`. The wrapper keeps the
class-wide access out of the SPARK view, so the formal vector's generic matching uses the
handle's predefined equality (same rationale as `Env_Entity_Handle`).

### 4.3 `Register_Builtin_Shortcut_Command`

```ada
procedure Register_Builtin_Shortcut_Command
  (Root   : Root_Command_Access;
   Target : Aclida.CLI.Shortcuts.Shortcut_Provider_Access)
  with Pre => Root /= null;
```

Wires the built-in `shortcut` subcommand tree onto `Root` (FUNC-SHELL-011-F):

- `shortcut add <token> [--] <expansion…>` — variadic positional; an optional
  `--` after the token ends the options (KI-050), so the words of the expansion
  that look like options are kept; the handler builds a `Token_Vector` from the
  positional arguments after the token and calls
  `Root_Command.Add_Shortcut` (§4.4) with `Target`.
- `shortcut remove <token>` — calls `Target.Remove`.
- `shortcut list` — enumerates every registered provider on `Root` via
  `Provider.List`, concatenates all entries into a single stream, **sorts
  alphabetically by token**, and writes the result to stdout via the
  existing terminal output abstraction. Duplicate tokens across providers
  cannot occur at this point (registration would have rejected them —
  §9 open question 4), but the render includes each provider's `Name`
  alongside each entry for traceability.

`Target` selects the write destination for the mutating sub-operations
(`add`, `remove`). The listing sub-operation always reads from *all*
registered providers, giving the user a unified view.

**Framework does not auto-register.** Applications must call
`Register_Builtin_Shortcut_Command` explicitly. This mirrors the built-in
`completion` and `help` opt-in stance and avoids clashing with an
application that already defines its own `shortcut` subcommand.

### 4.4 `Add_Shortcut`

```ada
procedure Add_Shortcut
  (Self      : in out Root_Command;
   Provider  : Aclida.CLI.Shortcuts.Shortcut_Provider_Access;
   Token     : Aclida.UTF_8.UTF_8_String;
   Expansion : Aclida.CLI.Shortcuts.Token_Vector;
   Result    : out Aclida.CLI.Shortcuts.Result_Type);
```

Access-based overload: `Root : not null Root_Command_Access`, the other
parameters unchanged.

Root-aware addition (llr_20_shell.97). Before any mutation of `Provider`, and
before any save of a file-backed provider, the token is checked against:

- the names and aliases of the sub-commands of `Self`, hidden ones included;
- the tokens of every other provider registered on `Self`.

A refused token leaves `Provider` unchanged and does not call its `Add`. The
refusal has one of two shapes of §8.3: a name or alias collision gives
`"shortcut '<token>' shadows existing subcommand '<subcommand>' (provider
'<Provider.Name>')"`; a provider-token collision gives `"shortcut token
'<token>' already registered by provider '<Holder.Name>' (adding to provider
'<Provider.Name>')"`. When no check refuses the token, `Add_Shortcut` returns
the result of `Provider.Add`: replacing an entry of `Provider` itself is
allowed, and an empty token or an empty expansion is refused there. An
exception raised by `Provider.Add` is a failure result naming the raise
(llr_20_shell.55). The declaration carries no `Post`, because the effect on
`Provider` is not expressible with the model functions available; the
behaviour is checked by the tests of llr_20_shell.97.

## 5. Run-Pipeline Integration

### 5.1 Where expansion happens

Two candidate sites were considered:

| Site | Description | Pros | Cons |
| **(A) Raw-argv rewrite, before lexer** | Immediately at the top of `Run`, mutate the argv (or its wrapper) before it enters the lexer. | Downstream code sees a fully expanded argv and has zero shortcut awareness. Trailing-token passthrough is free (already in argv). Diagnostic annotation reduces to remembering the original-token → expansion mapping. Zero interaction risk with typed value coercion, arity rules, POSIX short-option bundling, or subcommand routing. | Requires the argv wrapper to expose an in-place rewrite API (or the phase constructs a new argv). Slight extra allocation on the enabled path. |
| **(B) Post-lex, pre-parse** | Rewrite the lexer's token stream after classification but before `Bind_*` phases. | No new argv API surface. | Every lexer token classification (positional vs. option-like vs. value) must be understood by the expansion phase, adding coupling. Ambiguous cases arise when the shortcut expands to something that changes classification (e.g. expansion beginning with `--` or `-`). Diagnostic annotation is harder because token indices shift. |

**Recommendation: site (A).** The FUNC-SHELL-011 statement explicitly reads
"before token classification, argument parsing, or command routing"
(FUNC-SHELL-011-A, sentence 3), which aligns exactly with (A). Site (A)
also keeps every downstream phase (lexer, parser, `Bind_Env_Entities`,
`Bind_Config_Providers`, `Apply_Defaults`, `Validate`, dispatch)
shortcut-oblivious — a strong modularity property.

### 5.2 Rewrite algorithm

Executes as the **first** step of `Run`, before any lexing:

```
if not Root.Shortcuts_Enabled then
  goto Continue_Existing_Pipeline;
end if;
if Argv'Length < 2 then
  goto Continue_Existing_Pipeline;   -- no candidate token
end if;

Candidate := Argv (Argv'First + 1);   -- first positional after argv[0]
for P in 1 .. Provider_Count loop
  Result := Providers (P).all.Lookup (Candidate);
  case Status (Result) is
    when Found  =>
      New_Argv := Argv (Argv'First .. Argv'First)      --  argv[0]
                  & Tokens (Result)                    --  expansion
                  & Argv (Argv'First + 2 .. Argv'Last);--  trailing passthrough
      Record_Expansion (Candidate, Providers (P).all.Name); -- for diagnostics
      exit;
    when Absent =>
      null;                                            --  next provider
    when Failed =>
      Aggregate_Error (Validation_Errors, Providers (P).all.Name, Result);
      null;                                            --  next provider (FUNC-SHELL-011-C)
  end case;
end loop;

Argv := New_Argv;   -- if any Found occurred; otherwise unchanged
```

**Single-pass** by construction: the loop over providers exits on the first
`Found`, and no re-entry occurs after `Argv := New_Argv`. An expansion
token that itself is a registered shortcut is *not* re-expanded
(FUNC-SHELL-011-G, "Single-pass expansion"). No cycle detection is
required.

**Trailing token passthrough** is a slice concatenation
(`Argv (Argv'First + 2 .. Argv'Last)`) — original order preserved verbatim
(FUNC-SHELL-011-G, "Trailing token passthrough").

**First positional only**: the expansion candidate is `Argv (Argv'First +
1)`, i.e. the token that would otherwise select the subcommand. No scan of
later tokens (FUNC-SHELL-011-G, "Expansion target and v1 scope").

### 5.3 Diagnostic bookkeeping

`Record_Expansion` stores the pair `(Original_Token, Provider_Name)` in a
body-private `Expansion_Trace` slot on the root. When downstream parsing
fails on an expanded argv, the aggregate-error builder consults this slot
and appends the phrase

```
expanded from shortcut '<original>' provided by '<Provider.Name>'
```

to every diagnostic referring to a token index within the expansion range.
The phrase is stable text (FUNC-SHELL-011-G, "Diagnostic traceability"); it
must appear verbatim so downstream tooling and users can grep for it.

## 6. SPARK Strategy

- `Aclida.CLI.Shortcuts` **cannot** be `Pure` / `Preelaborate`: it withs
  `Aclida.Errors` (for `String_Error` in `Make_Failed`), `Aclida.Results`
  (for the `Add`/`Remove`/serializer result currency), and the anystrings
  `String_Type` backend. It follows the same categorization stance as
  `Aclida.CLI.Value_Providers` and `Aclida.Results`: `SPARK_Mode => On`
  where provable, **no** categorization pragma. This is the "candidate
  level; no proof required at spec time" bar set by the task.

- **Provable** (target Silver at spec time, Gold candidate):
  - `Token_Vector` and `Entries` bounded-index preconditions
    (`Element`/`Token`/`Expansion` with `Pre => I <= Length`).
  - `Make_*` constructors are total functions.
  - `Status` / `Is_Found` / `Is_Absent` / `Is_Failed` are total.
  - `Tokens (R)` and `Error (R)` preconditions
    (`Pre => Is_Found (R)` / `Is_Failed (R)`) — same shape as
    `Value_Providers` accessors.
  - `Enable_Shortcuts` idempotence: express as post-condition
    `Root.Shortcuts_Enabled = True`.

- **Limited by abstract dispatch**: `Lookup`, `List`, `Name`, `Add`,
  `Remove`, and the `Load`/`Save` callbacks are user code outside the proof
  boundary. The framework proves only its own obligations: it never calls
  `Tokens (R)` unless `Status (R) = Found`, never `Error (R)` unless
  `Failed`, and only walks the shortcuts phase when `Shortcuts_Enabled`.

- Constrained discriminant (no default) on `Lookup_Result` avoids
  mutable-discriminant discriminant-check VCs (same reasoning as ADR-0017
  worked out for `Value_Provider`).

- **Anticipated `pragma Annotate (GNATprove, ...)`**: only if the formal
  vector `Append`/`Length` round-trip on `Token_Vector` needs a false-alarm
  suppression; otherwise none. A `gnatprove` sweep at validation is
  planned and any residual unproved check is filed as a roadmap follow-up
  rather than a spec-time blocker.

## 7. Dependencies

- **Zero new external / Alire dependencies.** The whole point of the
  provider-pattern reuse is to avoid new deps (NFR-DEP; ADR-0006 /
  ADR-0017 precedent).

- **Internal `with` additions**:
  - `Aclida.CLI.Shortcuts` withs `String_Types`, `Aclida.Errors`,
    `Aclida.Results`, and the existing `Aclida.CLI.Arguments` (for its
    `String_Type_Vectors` substrate).
  - `Aclida.CLI.Commands.Root_Command` (`.ads`) withs
    `Aclida.CLI.Shortcuts` (for the `Shortcut_Provider_Access` parameter
    type on the three new procedures).
  - `Aclida.CLI.Commands.Root_Command` (`.adb`) additionally withs the
    subcommand-name-lookup helpers already used for registry walks.

- **No dependency on `Aclida.CLI.Value_Providers`.** Shortcuts and value
  providers are orthogonal (FUNC-SHELL-011 COMMENT block, sentence 2 of
  paragraph 2). The two packages share a *convention*, not a type root
  (see §10).

## 8. Error Handling

No exceptions in library code (project rule, FUNC-SHELL-011-B).

### 8.1 Currency

- Registration and mutation APIs return / write out an
  `Aclida.Results.Result_Type` (the existing framework currency). Failure
  cases: token collides with an existing subcommand name; `Remove` of an
  unknown token; `Save` callback fails; `Load` callback fails during
  `Create`.
- Provider `Failed` results carry an `Aclida.Errors.String_Error` (the
  same shape as `Value_Provider`, so consumers reusing the error path get a
  uniform experience).
- All errors flowing through the run-time expansion phase (§5) are
  aggregated into the existing
  `Aclida.CLI.Validation.Aggregate_Result` used by the rest of the pipeline
  (`Validation_Errors` in `Run`); the expansion phase never short-circuits
  the parse — it either produces a rewritten argv or falls through with
  the original argv and one or more aggregated diagnostics.

### 8.2 Rollback on Save failure

`Static_Shortcut_Provider.Add`/`Remove` and `File_Shortcut_Provider`'s
mirror ops are transactional at the map level: the mutation is applied,
then `Save` (where applicable) runs against the new state. If `Save` fails,
the pre-mutation snapshot is restored so the in-memory state matches the
persisted file. Implemented as a copy-on-write on the entries vector during
the Save window; the on-stack allocation is bounded by the entry count and
is acceptable at typical shortcut counts (< 1e3).

### 8.3 Diagnostic message shape

- **Addition collision** (`Root_Command.Add_Shortcut`, llr_20_shell.97):
  - name or alias of a sub-command:
    `"shortcut '<token>' shadows existing subcommand '<subcommand>' (provider '<Provider.Name>')"`;
  - token held by another provider:
    `"shortcut token '<token>' already registered by provider '<Holder.Name>' (adding to provider '<Provider.Name>')"`.
- **Registration collision** (`Register_Shortcut_Provider`, llr_20_shell.23):
  - name or alias of a sub-command: the same shape as the addition collision above;
  - token held by an earlier provider:
    `"Register_Shortcut_Provider: shortcut token '<token>' already registered by provider '<Holder.Name>'"`.
- **Full provider** (`Root_Command.Add_Shortcut`, llr_20_shell.97): a token the
  provider does not hold, on a provider holding `Max_Shortcut_Entries` pairs:
  `"the shortcut provider is full"`. The built-in `shortcut add` reports it
  wrapped in its own `cannot add the shortcut` message.
- **Order of the refusals** (`Root_Command.Add_Shortcut`, llr_20_shell.97;
  llr_20_shell.87 for the built-in): the first that applies is reported.
  (1) Full provider, even when the token also collides; (2) name or alias of a
  sub-command (hidden ones and installed built-ins included); (3) token held
  by another provider. Every refusal leaves the provider unchanged, with no
  `Add` and no save. An exception raised by a provider call made on the way
  (`Name`, `List`, `Shortcut_Count`, `Add`) is a failure with the
  provider-raised message (llr_20_shell.55).
- **Runtime `Failed`**:
  `"shortcut lookup for '<token>' failed in provider '<Provider.Name>': <String_Error message>"`.
- **Parse failure on expanded argv** (added to every affected diagnostic):
  `"expanded from shortcut '<original>' provided by '<Provider.Name>'"`.

The provider `Name` MUST appear in every shortcut-related diagnostic
(FUNC-SHELL-011-B, sentence 3; FUNC-SHELL-011-G, "Diagnostic
traceability"), matching the equivalent requirement on `Value_Provider`.

### 8.4 Sensitive-value handling

Shortcuts contain no secrets by design (FUNC-SHELL-011-G,
"Sensitive-value consideration"). Consequently `Lookup_Result` has no
`Sensitive` flag, no redaction path exists for shortcut tokens, and the
diagnostic messages above may quote token and expansion text verbatim.

## 9. Risks and Open Questions

1. **`Add` signature deviates from the requirement statement.**
   FUNC-SHELL-011-D specifies `Expansion : String_Type`; this spec proposes
   `Expansion : Token_Vector` and pushes tokenisation to the caller (§3.4).
   *Risk:* implementing the requirement literally embeds whitespace
   tokenisation in the provider, which is a documented portability trap
   across the four `STRING_TYPE` backends (see
   `.opencode/skills/ada-conventions/SKILL.md`, "Backend-Agnostic Code").
   *Recommendation:* amend FUNC-SHELL-011-D wording to `Token_Vector`
   before writing the `.ads`; the built-in `shortcut add` command handler
   (which is the primary user-facing entry point) already receives its
   expansion as a positional-argument list (FUNC-SHELL-011-F: `shortcut
   add <token> <expansion…>`), so no user-visible ergonomics change.

2. **Argv rewrite surface.** Site (A) (§5.1) requires the argv wrapper to
   support either in-place rewrite or a swap. *Risk:* if the current
   internal argv abstraction is immutable, a new mutation API adds
   coupling. *Recommendation:* Phase 3 should audit
   `aclida-cli-commands-root_command.adb` around the entry to lexing and
   confirm whether a `Set_Argv (New_Argv)` primitive already exists on the
   internal wrapper; if not, add a body-private one alongside
   `Shortcuts_Enabled`.

3. **`List` ordering guarantee.** §3.3 asserts that providers "guarantee
   stable ordering across calls". *Risk:* the `File_Shortcut_Provider`
   caches whatever `Load` returned, so a user-supplied `Load` that
   iterates a hash map may return different orders on different runs.
   *Recommendation:* require the `Load` callback contract to preserve
   file order — document as a serializer-authors contract, not a
   provider-body invariant. `Static_Shortcut_Provider` naturally
   preserves insertion order via its ordered vector.

4. **Cross-provider collision.** The registration walk (§4.2) checks
   new-provider tokens against existing subcommand *names* but not against
   tokens declared by an *already-registered* provider. *Risk:* two
   providers declaring the same token are silently permitted;
   first-registered wins deterministically, so behaviour is well-defined,
   but the second provider's shortcut is silently unreachable.
   *Recommendation:* add a cross-provider collision check as well,
   reporting the earlier provider by `Name` in the failure message.
   Straightforward addition; called out here so Phase 3 doesn't skip it.

5. **`shortcut list` output format is unspecified.** FUNC-SHELL-011-F
   requires "write the result to stdout" but is silent on layout.
   *Recommendation:* two-column plain text sorted by token, with a
   trailing `(from <Provider.Name>)` column when more than one provider
   is registered. Matches the style of `--help` renderers already used
   in the framework.

6. **Interaction with `--` argv terminator.** POSIX-style `--`
   conventionally separates options from positional arguments. If a user
   invokes `my_app radd -- --not-a-shortcut`, the expansion phase runs
   against `radd` (the first positional after argv[0]) and produces
   `remote add`; `--` and `--not-a-shortcut` pass through unchanged.
   *Recommendation:* this is the intended behaviour; verify explicitly in
   Phase 5 tests.

7. **Interaction with subcommand `alias` (FUNC-CMD-002/-008).** A real
   subcommand alias (say `co` for `checkout`) is a name registered on the
   command tree. The collision walk (§4.2) already checks against
   subcommand names; verify the registry walk considers aliases too so a
   shortcut cannot shadow `co`. *Recommendation:* Phase 3 audit — include
   alias names in the collision set.

8. **Empty `Token_Vector` expansion.** Behaviour of `Found` with
   `Length (Tokens) = 0` is undefined by the requirement.
   *Recommendation:* reject at `Add` time (`Result` = failure);
   `Provider.Lookup` returning empty `Tokens` is a provider-implementation
   bug and should be treated as `Failed` at expansion time with a
   diagnostic naming the provider.

9. **ADR numbering.** The task text names the companion ADR
   "ADR-0018 Provider Pattern Conventions", but the `docs/adr/` directory
   already has `0018-string-type-for-user-value-getters.md` and
   `0019-terminal-output-abstraction.md`. This spec cross-references the
   next free number, **ADR-0020**. Flagged so Phase 0 docs don't collide.

## 10. Framework Survey

The overwhelming pattern in mainstream CLI frameworks is **alternate
names** — one input token resolves to one command, no argv rewriting. Only
`git` (via `[alias]` in git-config) and `alr` (via user-defined aliases in
`settings`) exhibit *argv-level* single-token → multi-token expansion of
the sort FUNC-SHELL-011 specifies. Aclida's `Shortcut_Provider` is closest
to git-alias semantics but with fail-fast collision handling and
single-pass-by-construction (no cycle detection needed).

| Framework | Kind | Multi-token? | Recursion policy | Collision policy | Scoping | Backing store |
| **git** (`[alias]` section, `git config alias.<k> <v>`) | argv expansion | **yes** (`unstage = reset HEAD --`); also `!`-prefix shell escape | recursion detected and rejected (`git alias` loop error) | git subcommand always wins; alias silently ignored if it shadows | global (single git-config namespace) | config file (`~/.gitconfig`, `.git/config`) |
| **alire** (`alr settings` alias entries) | argv expansion | yes | single-pass (per Alire docs); no chained expansion | not documented as fail-fast; last-registered wins in practice | global | config file (`config.toml` / `settings.toml`) |
| **cobra** (Go, `Aliases []string`) | alternate name | no (single-token) | N/A (name lookup, not expansion) | duplicate alias registration overrides silently | per-command (`cmd.Aliases`) | code (builder) |
| **clap** (Rust, `.alias(...)`/`.aliases(...)`) | alternate name | no | N/A | build-time; duplicates behave as last-wins | per-command | code (builder) |
| **picocli** (Java, `@Command(aliases = ...)`) | alternate name | no | N/A | annotation-time; duplicates silently override | per-command | code (annotation) |
| **click** (Python, `AliasedGroup` recipe in `examples/aliases/`) | alternate name (via custom `Group.get_command` override) | no (single-token in the recipe) | N/A | user-supplied `get_command` decides; recipe favours the alias table over live subcommands | per-group | INI file (`configparser` in the recipe) |
| **optparse-applicative** (Haskell) | not supported | — | — | — | — | — |

**Key comparative findings.**

- **Only git and alire do what Aclida FUNC-SHELL-011 does.** clap / cobra /
  picocli / click all conflate "alias" with "alternative subcommand name".
  Aclida deliberately keeps the two concepts *distinct* (aliases are a
  command-tree feature under FUNC-CMD-002/-008; shortcuts are an argv
  rewrite feature under FUNC-SHELL-011). This resolves a naming
  confusion those frameworks accepted; hence the strict use of
  "shortcut" throughout, avoiding "alias" entirely (FUNC-SHELL-011
  statement, and the locked constraint from Phase 1).
- **git's collision policy is silent-ignore.** Aclida's fail-fast-at-
  registration is a strictly better UX: the user sees an actionable error
  the moment they mis-configure a shortcut, not later at invocation as
  "unknown subcommand: git-log"-style behaviour (FUNC-SHELL-011-G,
  "Name collision policy").
- **git supports recursion with detection.** Aclida omits recursion
  entirely: single-pass is deterministic, requires no cycle detection,
  and any advanced user needing chained expansions can define a single
  shortcut covering the whole sequence. This is the FUNC-SHELL-011-G
  "Single-pass expansion" rule, and it makes the implementation
  materially simpler than git's.
- **git ships its own config-file parser** (`git config`). Aclida ships
  neither: `File_Shortcut_Provider` requires the developer to bring the
  serializer, exactly as `Value_Provider` does for config sourcing
  (ADR-0017 precedent). "We own composition, users own formats" scales
  to a second provider without new infrastructure.
- **cobra / clap / picocli aliases are code-defined** (builder or
  annotation). Aclida's `Static_Shortcut_Provider` covers the code-defined
  case; `File_Shortcut_Provider` covers the git-alike file-backed case.
  The provider abstraction spans both without extra API surface.
- **click's `AliasedGroup` proves the general provider pattern works in
  a purely user-code way**: click ships nothing named "alias" in its
  core, and the recipe demonstrates that a small provider (~50 LoC in
  Python) fills the need. Aclida's `Static_Shortcut_Provider` +
  `File_Shortcut_Provider` are the framework-side equivalent, saving
  every application from repeating that recipe.

**Net.** Aclida's design synthesises git's argv-expansion semantics with
picocli's clean interface-hook shape and cobra/viper's parsing-vs-owner
split, while adopting fail-fast collision handling and single-pass
expansion (which no surveyed framework does simultaneously). The
`Shortcut_Provider` is the picocli hook generalised to multi-token, with
git's expansion semantics but Aclida's stricter registration discipline.
