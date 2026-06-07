# Discriminated Terminal Width Configuration with Auto-Detection

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-06-07

## Context and Problem Statement

The CLI framework needs to wrap help text and diagnostics to a sensible column count. Until now the framework froze a single `Positive` width at elaboration time, derived from a Termicap call combined with a hidden `max(detected, 80)` floor. A second, divergent code path called Termicap fresh on every help render and ignored the floor.

This left two problems. First, the elaboration-time freeze meant the framework could not react to a terminal resize (SIGWINCH) or to the difference between an interactive run and a piped run within the same process. Second, applications had no way to express either "force this exact width regardless of detection" (useful for snapshot tests, manpage-style stable output, scripted pipelines) or "if detection fails, use a width other than 80".

How should the framework expose terminal-width configuration so that users can choose between auto-detection and a forced width, can customise the fallback used when detection is unavailable, and so that internal call sites use one consistent resolution policy?

## Decision Drivers

* **Type safety**: configuration knobs that are mutually exclusive should be impossible to combine.
* **Honesty about detection**: Termicap silently returns its own `DEFAULT_COLUMNS` when ioctl fails; consumers need a way to distinguish "real 80-column terminal" from "detection unavailable".
* **Single resolution policy**: today help builders, formatters, and root_command each consume terminal width with subtly different defaults. There must be one resolver, used everywhere.
* **Backward-compatible-ish**: most existing call sites should keep working with no source change; user-facing reconfiguration should be a single assignment.
* **Idiomatic Ada**: prefer the Ada feature designed for "either-or" data over magic-number sentinels.
* **SPARK compatibility**: discriminated records are usable in SPARK; the resolver itself is hybrid because it consults Termicap.

## Considered Options

* **Option A — sentinel `0 = auto`**: `Config.Terminal_Width : Natural`, with `0` meaning "auto-detect", plus a separate `Terminal_Width_Fallback : Positive`. Matches clap-rs.
* **Option B — boolean toggle**: `Config.Terminal_Width_Auto : Boolean` and a single `Terminal_Width : Positive` used either as the forced value or the fallback. Matches picocli.
* **Option C — discriminated record (Chosen)**: `Terminal_Width_Config` with variants `Auto (Fallback)` and `Forced (Value)`.

## Decision Outcome

Chosen option: **discriminated record**, because it expresses at the type level what options A and B encode by convention. The `Auto` and `Forced` modes carry disjoint data — `Fallback` exists only in `Auto`, `Value` exists only in `Forced` — so it is impossible to configure a fallback while also forcing a width. The Ada compiler enforces exhaustiveness on `case Mode is …` in the resolver and in any future consumer, so adding a third mode later (for example `Capped_Auto` or `Env_Var_Override`) would force every call site to acknowledge the new branch instead of silently defaulting.

The package gains:

```ada
type Terminal_Width_Mode is (Auto, Forced);

type Terminal_Width_Config (Mode : Terminal_Width_Mode := Auto) is record
   case Mode is
      when Auto   => Fallback : Positive;
      when Forced => Value    : Positive;
   end case;
end record;

Default_Terminal_Width : constant Terminal_Width_Config :=
  (Mode => Auto, Fallback => Termicap.Dimensions.DEFAULT_COLUMNS);

function Resolved_Terminal_Width return Positive;
```

`Resolved_Terminal_Width` is the single authority. In `Forced` mode it returns `Config.Terminal_Width.Value`. In `Auto` mode it consults `Termicap.Capabilities.Get`; if `Caps.TTY_Stdout` is true it returns `Caps.Size.Columns`, otherwise it returns `Config.Terminal_Width.Fallback`. Every help builder, formatter, and command-renderer signature now uses `Resolved_Terminal_Width` as its default expression, so resolution happens at call time and the policy is uniform.

The hidden `max(detected, 80)` floor at elaboration is removed; the user-configurable `Auto.Fallback` field covers the "detection unavailable" case explicitly. The duplicate `Detect_Terminal_Width` helper in `aclida-cli-commands-root_command.adb` is removed.

### Positive Consequences

* Auto and Forced are mutually exclusive at the type level — no dead `Fallback` field when a width is forced.
* `Resolved_Terminal_Width` is consulted on every render, so SIGWINCH-resized terminals and piped-vs-interactive distinctions are respected without explicit re-detection by the caller.
* The TTY check (`TTY_Stdout`) replaces the `Caps.Size.Columns = DEFAULT_COLUMNS` heuristic, which would have conflated genuine 80-column terminals with detection failures.
* Adding a future variant (capped auto-detect, env-var override) is a localised type change; `case … is` in the resolver forces every consumer to update.
* Test surface contracts at the type level: tests assert on `Mode`, `Fallback`, `Value` rather than a single scalar.

### Negative Consequences

* Whole-variant assignment is mandatory: `Config.Terminal_Width.Value := 100` is illegal; users must write `Config.Terminal_Width := (Mode => Forced, Value => 100)`. This is an Ada-language constraint on mutable discriminants, not a design choice.
* Slight asymmetry inside `Defaults_Configuration` — every other layout field is a flat scalar; `Terminal_Width` is the only discriminated record. Reflects the genuinely richer semantics of this field.
* Breaking change for any external code that wrote `Aclida.Defaults.Config.Terminal_Width := N`. The compiler error is unambiguous (type mismatch), so the migration is mechanical.
* The resolver consults Termicap on every help render. Termicap's `Get` is cached per stream behind a protected object, so the overhead is a lookup, not full detection. Acceptable for help-rendering frequencies.

## Pros and Cons of the Options

### Option A — sentinel `0 = auto`

A single `Terminal_Width : Natural` field, where `0` means "consult Termicap", plus a separate `Terminal_Width_Fallback : Positive`.

* Good, because the spec is short and matches clap-rs's `term_width(0) = auto` convention.
* Good, because the public surface adds only one field beyond the original.
* Bad, because `0` becomes a magic number that consumers must remember to handle before passing the value to anything typed `Positive`.
* Bad, because nothing at the type level prevents configuring `Fallback = 100` while also setting `Width = 50` (the fallback becomes dead state).
* Bad, because `Natural` leaks into ~7 downstream call sites whose signatures take `Positive`.

### Option B — boolean toggle

`Terminal_Width_Auto : Boolean` plus a `Terminal_Width : Positive` that doubles as the forced value and the fallback.

* Good, because all numeric fields remain `Positive`.
* Good, because it matches picocli (`usageHelpAutoWidth` + `usageHelpWidth`).
* Bad, because the same `Terminal_Width` field plays two semantic roles depending on the boolean, which is confusing in documentation and in code.
* Bad, because the user cannot keep separate values for "the forced width I want when overriding" and "the fallback I want when detection fails" — switching modes overwrites the other intent.
* Bad, because the boolean carries no type-level guarantee that the field is read at all in the auto path.

### Option C — discriminated record

Two variants whose data is disjoint.

* Good, because the type system enforces "Fallback exists only in Auto" and "Value exists only in Forced".
* Good, because the resolver is a trivial `case … is` whose exhaustiveness the compiler checks.
* Good, because future variants (capped auto, env-var override) extend cleanly.
* Good, because all numeric fields remain `Positive`.
* Bad, because whole-variant assignment is required (`(Mode => Forced, Value => N)`).
* Bad, because `Defaults_Configuration` becomes structurally non-uniform (one variant field among scalars).

## Links

* Refines: FUNC-CONF-010 (help layout constants)
* Introduces: FUNC-CONF-013 (terminal width resolution)
* Depends on: ADR-0003 (SPARK Gold target — discriminated records are SPARK-compatible)
* Depends on: external Termicap library (`Termicap.Capabilities.Get`, `Termicap.Dimensions.DEFAULT_COLUMNS`, `Terminal_Capabilities.TTY_Stdout`)
* Related: ADR-0010 (functional Result types) — same philosophy of expressing variants at the type level
