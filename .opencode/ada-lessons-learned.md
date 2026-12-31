# Ada / SPARK Lessons Learned

This file is a **living knowledge base** of Ada-specific mistakes and corrections encountered during development. It is automatically maintained by Claude Code.

**How it works:**
- When Claude makes an Ada coding error and gets corrected (by the compiler, SPARK prover, or the user), it adds the lesson here.
- All Ada-writing skills (`/spec-to-ads`, `/spec-to-test`, `/ada-implement`, `/example-update`) read this file before writing code.
- Lessons are grouped by category. Each entry has: the mistake, the correction, and why.

---

## Parameter Modes

- **Wrong:** `Param_Name : in OUT Type` (uppercase OUT)
  **Right:** `Param_Name : in out Type` (lowercase `in out`)
  **Why:** Ada parameter mode keywords are always lowercase. `in out` is two reserved words, not an identifier.

## String Types

> **Current rule (ADR-0045, lot U7):** one representation, UTF-8. Public text is `Aclida.UTF_8.UTF_8_String`; stored
> text is the private `Stored_String`. There is no `String_Type`, no `STRING_TYPE` scenario and no anystrings,
> uxstrings or vss_text in the library closure. Use `Aclida.UTF_8` for the code-point and octet operations.
>
> **The entries below are historical** (backend-matrix era, before ADR-0045). Read them as the traps of that
> design; do not apply their `String_Type` or `Unbounded_String` advice to new code. Two entries stay true in the
> UTF-8 world: `Character'Val` yields a Latin-1 code point, not a UTF-8 octet sequence. Golden files of UTF-8 bytes
> are read and written with `Stream_IO` (`libs/cli/tests/src/aclida_conversion_golden_tests.adb`).

- **Wrong:** Naming a suite-local helper with a name anystrings already owns (e.g. `function Contains (Source : String_Type; Pattern : String)` in a test body) — under uxstring a String literal is implicitly String_Type, so `Contains (Doc, "...")` resolves ambiguously (helper vs anystrings' `Contains`).
  **Right:** Give local helpers a distinct name (`Doc_Contains`, `Text_Position`) or qualify every literal argument (`Contains (Doc, String'("..."))`).
  **Why:** Implicit literal conversion doubles the candidate interpretations (aclida_command_serialization_tests, 38 call sites).

- **Wrong:** Using `Ada.Strings.Unbounded.Unbounded_String` or plain `String` for data storage.
  **Right:** Always use `String_Type` from the `anystrings` library (`with String_Types; use String_Types;`).
  **Why:** Project convention for consistent string handling. Plain `String` is only acceptable for local conversion (e.g., `To_Latin_1` results) within subprogram bodies.

- **Wrong:** `Short_Name : Character_Type := Character'Val (0);` (or any `Character'Val (N)` assigned to a `Character_Type` field, default, parameter, or return value).
  **Right:** `Short_Name : Character_Type := Character_Type'Val (0);`
  **Why:** `Character'Val` always yields a `Standard.Character` (Latin-1). When the anystrings backend is `wide_string` or `wide_wide_string`, `Character_Type` is `Wide_Character` / `Wide_Wide_Character`, and the assignment fails to compile. Use the field's own type's `'Val` to stay portable.

- **Wrong:** Comparing `Character_Type` to `ASCII.NUL`, `ASCII.HT`, `ASCII.LF`, `ASCII.CR`, or any `Ada.Characters.Latin_1.X` constant directly (e.g. `if C = ASCII.NUL then`).
  **Right:** Convert the Latin-1 constant via `Character_Type'Val (Character'Pos (ASCII.NUL))`, or declare a `Character_Type` counterpart once (e.g. `LF_CT : constant Character_Type := Character_Type'Val (Character'Pos (LF));`) and use that.
  **Why:** `ASCII.X` constants are `Standard.Character`; cross-type comparison is rejected when `Character_Type` is not `Character`. Character literals like `' '`, `'a'`, `'-'` are fine because Ada resolves them against the expected character type.

- **Wrong:** `String'(1 => O.Short_Name)` (or `"-" & O.Short_Name`) when `O.Short_Name` is `Character_Type` and the surrounding expression is a Latin-1 `String` / `Ada.Strings.Unbounded.Unbounded_String`.
  **Right:** Convert explicitly: `String'(1 => Character'Val (Character_Type'Pos (O.Short_Name)))`. To build a `String_Type` from a single character, use `String_Types.From_Character (O.Short_Name)` instead.
  **Why:** Short option names are constrained to ASCII, so the `Character_Type -> Character` round-trip via `'Pos`/`'Val` is safe. Aggregates like `(1 => X)` infer the array element type from `X`, so a `Character_Type` element produces a `Wide_Wide_String`, not a `Standard.String`.

- **Wrong:** Case-insensitive comparison written character-by-character with `Ada.Characters.Handling.To_Lower (Element (S, I))`.
  **Right:** Delegate to the backend: `return To_Lower (Left) = To_Lower (Right);` (the `To_Lower` from `String_Types` operates on `String_Type` and handles the active `Character_Type` correctly).
  **Why:** `Ada.Characters.Handling.To_Lower` only knows about `Character`; calling it on `Wide_Character` / `Wide_Wide_Character` does not compile. Lowering whole strings is also simpler and SPARK-friendly.

- **Wrong:** Function returning `Character` but its body returns a `Character_Type` value (e.g. `function Get_Short_Name (...) return Character` while reading a `Character_Type` field).
  **Right:** Match the field's type: `function Get_Short_Name (...) return Character_Type`. Callers that need a Latin-1 `Character` should convert at the call site via `Character'Val (Character_Type'Pos (X))`.
  **Why:** The previous signature only worked when `Character_Type = Character`; switching the anystrings backend silently broke the contract. Returning the field's actual type keeps the API portable.

- **Wrong:** `Sug.String_Array'(1 .. 0 => Null_Unbounded_String)` or `To_Unbounded_String (...)` when the array element type is `String_Type` (i.e. the anystrings facade type).
  **Right:** `Sug.String_Array'(1 .. 0 => Empty_String)` and `To_String_Type (...)`.
  **Why:** `Null_Unbounded_String` and `Ada.Strings.Unbounded.To_Unbounded_String` only match `Ada.Strings.Unbounded.Unbounded_String`. In the `wide_*` backends `String_Type` is a different unbounded type and the assignment fails.

- **Wrong:** `Result := To_String_Type ("--") & Args.Get_Name (X)` when the `standard` backend resolves `String_Type` to `Unbounded_String`, making `"&"` ambiguous between `String_Types."&"` and `Ada.Strings.Unbounded."&"`.
  **Right:** Disambiguate with the prefixed operator call: `Result := String_Types."&" (String'("--"), Args.Get_Name (X));`.
  **Why:** When the backend's underlying type happens to coincide with `Ada.Strings.Unbounded.Unbounded_String`, both `&` operators are visible; the compiler refuses to pick one. Naming the operator forces the anystrings overload. Qualify the literal as `String'("...")` so it does not bind to the `String_Type` overload of `&` under uxstring (which accepts `String` literals via aspect).

- **Wrong:** Calling a procedure with two overloads `(R, S : String)` and `(R, S : String_Type)` using a bare string literal: `App (Result, "  ");`.
  **Right:** Qualify the literal so the compiler picks the Latin-1 overload: `App (Result, String'("  "));`.
  **Why:** Under the `uxstring` backend `String_Type` (i.e. `UXString`) accepts `String` literals through a built-in aspect, so both overloads match a literal argument and the call becomes ambiguous. Other backends (`standard`, `wide_*`) do not exhibit this ambiguity, which is why the bug only appears on uxstring.

- **Wrong:** Building `String_Type` accumulators with bare string literals on the right of `&`: `Missing := Missing & ", ";` or `Missing := Missing & "--" & Args.Get_Long_Name (...);`.
  **Right:** Qualify each literal: `Missing := Missing & String'(", ");` and `Missing := Missing & String'("--") & Args.Get_Long_Name (...);`.
  **Why:** Same root cause as above — under uxstring, `String_Type & "..."` matches both `String_Type & String` and `String_Type & String_Type`. Forcing the literal to `String` selects the Latin-1 overload, which is the only one defined on every backend.

- **Wrong:** Overloaded `Make_Error (Message : String)` and `Make_Error (Message : String_Type)` called with a bare literal: `Aclida.Errors.Make_Error ("missing # prefix")`.
  **Right:** `Aclida.Errors.Make_Error (String'("missing # prefix"))`.
  **Why:** Under uxstring the literal could equally bind to `String_Type`; on the other backends only one of the two overloads matches. Qualifying once is portable across all four backends and does not require touching the API.

- **Wrong:** Test asserts like `Assert (Index (Result.Error_Message, "got 3") > 0, ...)` where `Index` has overloads `(String_Type, String_Type)` and `(String_Type, String)`.
  **Right:** Qualify the literal: `Assert (Index (Result.Error_Message, String'("got 3")) > 0, ...)`.
  **Why:** Same uxstring literal-aspect issue as in library code. Tests are not exempt; build them under `STRING_TYPE = uxstring` whenever you add or change `Index`/`Contains`/`Starts_With` assertions.

- **Wrong:** Building a `Sug.String_Array` (array of `String_Type`) with the `Ada.Strings.Unbounded`-style shortcut: `Sug.String_Array := [1 => +"serve", 2 => +"config"];`.
  **Right:** Use `To_String_Type`: `Sug.String_Array := [1 => To_String_Type ("serve"), 2 => To_String_Type ("config")];`.
  **Why:** The unary `+` shorthand resolves to `Ada.Strings.Unbounded.To_Unbounded_String` and produces `Unbounded_String`, which is not assignment-compatible with the `String_Type` of `wide_*`/`uxstring` backends. `To_String_Type` (or `From_Character` for single characters) is the only portable way to lift a Latin-1 literal into `String_Type`.

- **Wrong:** Assuming "if it builds under `standard`, it's portable".
  **Right:** Build under at least one wide backend (catches `Character_Type` confusion) **and** under `uxstring` (catches `String` ⇄ `String_Type` literal ambiguity) before declaring code backend-agnostic. The matrix to clear is `{standard, wide_string, wide_wide_string, uxstring}`.
  **Why:** Each backend exposes a different failure mode: `standard` hides everything because `String_Type = Unbounded_String` and `Character_Type = Character`; `wide_*` flush out type-confusion bugs; `uxstring` is the only one that flags overload ambiguities involving string literals (its `String_Literal` aspect makes literals dual-typed). Library *and* tests must be exercised under at least two backends.

- **Wrong:** Getting the bytes of a `String_Type` with `To_Latin_1` to feed a UTF-8 consumer (Umwi width counting, byte-level ANSI stripping re-decoded with `From_UTF_8`).
  **Right:** `Raw : constant String := To_UTF_8 (Input_Text);`
  **Why:** anystrings stores text as UTF-8 and `To_Latin_1` is a lossy transliteration: every code point above U+00FF becomes `'?'`. `Visible_Width ("中文")` returned 2 instead of 4. `To_UTF_8` is the byte-exact emitter on every backend.

- **Wrong:** Building a non-ASCII `String_Type` in a test from raw UTF-8 bytes with `To_String_Type (Bytes)`.
  **Right:** `Decoded : constant UTF_8_Decode_Result := From_UTF_8 (Bytes);` then `Assert (Is_Ok (Decoded), ...)` and use `Get_Value (Decoded)`.
  **Why:** `To_String_Type (String)` copies bytes as-is on `standard` but reads them as Latin-1 on the wide backends, so the same test input means "中文" on one backend and six Latin-1 characters on another. Only `From_UTF_8` yields the same code points everywhere.

- **Wrong:** A non-ASCII literal in library or example code: `Description => To_String_Type ("Tag identifier — lowercase")`, or a test building é with `From_Character (Character_Type'Val (16#E9#))`.
  **Right:** `Get_Value_Or (From_UTF_8 (String'("Tag identifier — lowercase")), To_String_Type ("Tag identifier - lowercase"))`; in tests `Get_Value (From_UTF_8 (Character'Val (16#C3#) & Character'Val (16#A9#)))`.
  **Why:** Same root cause as above, outside tests (KI-013: the showcase IR dump showed the em dash as three escapes, u00e2 u0080 u0094). On `standard` the storage is UTF-8, so `From_Character (Character_Type'Val (16#E9#))` stores a lone invalid byte, not é.

- **Wrong:** Walking a `String_Type` with `for I in 1 .. Length (S) loop ... Character_Type'Pos (Element (S, I))` to get code points (JSON escaping, width, classification).
  **Right:** `for Code_Point of To_Wide_Wide_String (S) loop ... Wide_Wide_Character'Pos (Code_Point)`.
  **Why:** On `standard`, `Element` returns the UTF-8 BYTES: the IR emitter escaped each byte of an em dash (u00e2 u0080 u0094) instead of the code point (u2014). `To_Wide_Wide_String` decodes code points on every backend.

---

## Reserved Words & Syntax

- **Wrong:** Naming a local `Separate : constant Boolean := ...` (or `Delta`, `Digits`, `Range`, `Some`, `Interface`, `Synchronized`, `Parallel`) after a plain English adjective.
  **Right:** Pick a compound name: `Separate_Form`, `Value_Range`, `Has_Some`.
  **Why:** `separate`, `delta`, `digits`, `range`, `some`, `interface`, `synchronized` and `parallel` (Ada 2022) are reserved words; GNAT rejects them with "reserved word ... cannot be used as identifier".

- **Wrong:** Inserting a new subprogram (or a comment block followed by one) right above `procedure Register_Tests` when the file writes the indicator on its own line (`overriding` / newline / `procedure Register_Tests ...`): the new body lands between `overriding` and its subprogram.
  **Right:** Insert above the `overriding` line, or move the indicator so it stays directly attached to the subprogram it qualifies.
  **Why:** An overriding indicator applies to the next subprogram declaration; GNAT then rejects the inserted one with "subprogram ... is not overriding" (and the real override loses its indicator).

<!-- Add entries here as mistakes are encountered -->

## Types & Generics

<!-- Add entries here as mistakes are encountered -->

- **Wrong:** `if Field = Root_RC.Field_Arity then` in a body that only renames the package declaring the enumeration (`package Root_RC renames ...Root_Command;`) — GNAT: "operator for type "Option_Field" ... is not directly visible".
  **Right:** Add a local `use type Root_RC.Option_Field;` in the subprogram (or call `Root_RC."=" (...)`).
  **Why:** A package renaming makes the *names* reachable by prefix but not the primitive operators; `=` on a type from another package needs `use type` (case statements work without it, which hides the problem until the first comparison).

- **Wrong:** `with Pre => Dump.Root /= null and then Natural (Chain.Length) >= 1` in a package SPEC that only `with`s the package declaring `Command_Ptr` (GNAT: "operator for type "Command_Ptr" ... is not directly visible").
  **Right:** `use type Aclida_Docgen.Model.Command_Ptr;` in the spec (or compare through a function declared in the owning package); keep `Natural (...)` around `Count_Type` values.
  **Why:** Predefined operators of a type are only visible through a use clause or a use-type clause, also inside the aspect expressions of a spec.

- **Wrong:** `Marshal : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector;` then appending every argv token.
  **Right:** Size the bounded vector to its input: `Empty_Vector (Capacity_Range (Arguments'Length))` (the framework's own `Run` does `Natural'Max (1, Arg_Count)`).
  **Why:** `Aclida.Containers.String_Vectors` is a *bounded* vector whose `Empty_Vector` defaults to capacity 10. Short test argvs pass; any real invocation with more than 10 tokens dies with an unhandled `Capacity_Error` (seen in `aclida-doc` with `--see-also`/`--no-section` repeats).

- **Wrong (historical, String_Type era):** In a generic with `type T is private`, two overloads that differ only by a last parameter `Default_Hint : String_Type := Empty_String` versus `Default : T` (and putting the hint elsewhere in one generic to dodge the clash).
  **Right:** Give the extra parameter its own type: a private `Hint_Text` with `String_Literal => To_Hint_Text` (full view: a record holding an unbounded `String_Type`). Callers still write `Default_Hint => "<title>"`; the parameter can be last everywhere.
  **Why:** With `T => String_Type` the two profiles become homographs in the instance (same parameter and result types, only the formal names differ): only named association tells them apart, and the API ends up inconsistent across generics. A distinct type removes the homograph. Do NOT name its accessor `To_String_Type (H : Hint_Text)`: an overload on a literal-capable type makes every `To_String_Type ("...")` ambiguous ("ambiguous expression"); use `Hint_String`. Make `No_Hint` a function, not a constant, so it stays overloadable next to the enumeration literal `Completion.No_Hint`.

- **Wrong:** Widening a record field from `Natural` to `Integer` (an exit code that may be negative) and leaving its callers on a helper `Decimal_Image (N : Natural)`.
  **Right:** Give the signed value its own image (`Ada.Strings.Fixed.Trim (Integer'Image (N), Ada.Strings.Left)`, or a digit loop on the negative value so `Integer'First` needs no negation) and grep every use of the field.
  **Why:** `Natural` is a subtype of `Integer`, so the call still compiles with zero messages; the range check only fails at run time (`Constraint_Error` on the first negative code) — an AoRTE breach the compiler does not report.

- **Wrong:** Hiding inherited constructors of an untagged derived type with `overriding function Optional return Option_Arity is abstract;`.
  **Right:** Declare those primitives of the parent AFTER the `type Option_Arity is new Arity ...` declaration; only the primitives declared before the derivation are inherited.
  **Why:** Both reject `Arity_In => Arity.Optional`, but the abstract override makes GNAT say "expected type Option_Arity / found type Option_Arity" (reads as a contradiction); with the declaration order it says "found type Arity". (For tagged types this is illegal: a primitive cannot be declared after the type is frozen.)

- **Wrong:** Adding a component (with a default) to a public feed record such as `Serialization.Environment_Entry` and expecting every caller to keep compiling.
  **Right:** Grep the tests for full named aggregates of the record and give them `others => <>` (or the new components); prefer `(..., others => <>)` in new test aggregates of feed records.
  **Why:** A record aggregate must cover every component even when it has a default ("no value supplied for component"); the library builds, only the test crate breaks.

- **Wrong:** `package Handle_Vectors is new Ada.Containers.Vectors (Positive, Aclida.CLI.Arguments.Nullable_Argument_Access);` in another package (GNAT: "no visible subprogram matches the specification for "="").
  **Right:** Pass the operator: `..., "=" => Aclida.CLI.Arguments."=");` (or `use type` before the instantiation).
  **Why:** The `"="` formal defaults to a directly visible `"="`; the predefined equality of an access type declared elsewhere is not directly visible without a use clause.

- **Wrong:** `Typed_Rule_Vectors.Append (V, (Rule => R, Owner => Id, Inheritable => True));` — a bare record aggregate passed to `Ada.Containers.(Indefinite_)Vectors.Append` (GNAT: "ambiguous expression (cannot resolve "Append")", "add type qualification to aggregate actual").
  **Right:** Qualify the aggregate: `Append (V, Constraint_Registration'(Rule => R, ...))`.
  **Why:** Since Ada 2022 `Append` has a `New_Item : Vector` overload, and a named aggregate can also be a container aggregate of the vector type; the old one-component-positional wrapper (`(Ptr => X)`) on the SPARK formal vectors never hit it.

- **Wrong:** Imaging a fixed-point delta with `Float_IO.Put (..., Aft => T'Aft, Exp => 0)`.
  **Right:** Put with `Aft => Natural'Max (T'Aft, Long_Long_Float'Digits)` into a buffer sized from the value (integer digits + Aft + sign/point), then strip the trailing zeros.
  **Why:** `T'Aft` is the decimals needed to *distinguish* multiples of the delta, not to print the delta itself: a delta of 0.25 has `'Aft` = 1 and printed "0.3", 1/128 printed "0.008" — a wrong fact in the Command IR dump (ADR-0033 §5 wants no precision loss).

- **Wrong:** Imaging `T'Delta` in a fixed-point generic body as a value of the type: `T'Base'Wide_Wide_Image (T'Delta)`.
  **Right:** Format the declared delta without converting it to T: `Float_IO (Long_Long_Float).Put (Buffer, Long_Long_Float (T'Delta), Aft => T'Aft, Exp => 0)` then trim.
  **Why:** In every instance whose delta is not a multiple of T'Small (no `Small` clause) GNAT warns "static fixed-point value is not a multiple of Small" [-gnatwb] — an error for applications built with `-gnatwe` — and the value is rounded to a multiple of small. The library alone compiles clean, only instances (tests, applications) show it.

- **Wrong (historical, anystrings era):** Defaulting a record component of a subtype with a predicate to a FUNCTION call that returns a
  controlled value (`Text : Failure_Text := Empty_String;` where `Empty_String` is a function, as anystrings'
  uxstring backend had it).
  **Right:** Keep `Empty_String` a constant on every anystrings backend (and default such components from a
  constant, never from a function returning a controlled type).
  **Why:** GNAT 15 builds the default in place without calling `Adjust` on the predicated component, so two
  objects share one buffer and the second `Finalize` frees it again: double free and heap corruption under
  `uxstring` (aclida `MAX_FAILURE_TEXT_LENGTH` work, FIXED-9; anystring 95a76cf).

## SPARK / Contracts

- **Wrong:** An expression function declared BELOW a subprogram whose `Pre`/`Post` calls it, e.g. `function Create_Engine return Execution_Engine with Post => Handler_Count (Create_Engine'Result) = 0;` followed by `function Handler_Count (Engine : Execution_Engine) return Natural is (...);`, when `Create_Engine` is called during package-body elaboration.
  **Right:** Declare every expression function before the first subprogram (and the first early-elaborated declaration) that references it from a `Pre`/`Post`; reordering inside a spec is invisible to clients.
  **Why:** The plain build accepts it, but `gnatcov instrument` lowers each expression function into an `F_With_State` helper emitted just above `F`; the early call (`Chain_State := (Engine => Create_Engine, ...)` in the body) then falls outside the callee's SPARK RM 7.7(3) early call region and the instrumented build fails, so `gmake report` breaks while every other gate stays green (Track 2 W2-COV).

- **Wrong:** A bare precondition clause `Pre => Length (Delimiters) = 0 or else Maximum_Allowed (Arity_In) > 1` on a public factory: the user gets "failed precondition from aclida-cli-...ads:408".
  **Right:** `Pre => (C or else raise Ada.Assertions.Assertion_Error with "Create_Option: <rule> (<fix>)")`, one parenthesised clause per rule.
  **Why:** GNATprove accepts the raise expression and treats it as a failed precondition (the caller must still prove `C`), and the run-time message names the rule and the fix. Keep `Assertion_Error` so tests expecting it still pass.

- **Wrong:** Repeating a `with Pre => ...` aspect on the subprogram **body** when the .ads spec already carries it (the emitter's builder procedures did this in COMMAND-IR-JSON-DUMP).
  **Right:** Aspects live on the **initial declaration only** — put `with Pre/Post` on the spec, and let the body be a plain `procedure P (...) is begin` with no repeated aspect. GNAT: "aspect specification must appear on initial declaration".
  **Why:** The body inherits the spec's contract; a second copy is illegal Ada and a maintenance drift channel.

- **Wrong:** A function in a SPARK_Mode On spec whose (Off) body reaches a protected object or a memo cache —
  `Aclida.Terminal.Open` (Termicap.Capabilities.Get), `Render_To_String_Type` (Aclida.Style.Detection_Cache
  through Prefix_For) — with no aspect, or a "pure" function that resolves a live value internally.
  **Right:** Pass the live value as a parameter (Render_To_String_Type (B, Caps, Background)) and resolve it
  once in a `with Side_Effects` function (Resolve_Background_Mode) called as `X := F (...);`; mark readers of
  external state `with Volatile_Function` and call them only in an object initialization or an assignment
  (not in a `case` selector, a postcondition or a default parameter).
  **Why:** GNATprove generates the globals of SPARK_Mode Off bodies; protected objects count as volatile, so
  E0006 (volatile input) / E0005 (output global) fire on the SPARK spec. A side-effect function in a default
  parameter (`Capabilities := Termicap.Capabilities.Get`) keeps the subprogram out of SPARK.

- **Wrong:** Reading the first gnatprove run's error list as the complete set of SPARK violations.
  **Right:** Re-run after each fix and check `libs/<crate>/obj/gnatprove/*.stderr` dates / gnatprove.out unit list;
  use `--no-subprojects` per crate to see one crate's own errors.
  **Why:** gnatprove stops dispatching units once one fails, and gnatprove.out keeps stale results of units not
  re-analysed: the "3 errors" in aclida-terminal/termicap hid ~600 legality errors in libs/cli.

- **Wrong (historical, anystrings era):** A constant in a SPARK spec initialised by a function whose body is `SPARK_Mode => Off` in the same
  package (anystrings `Empty_String : constant String_Type := To_String_Type ("");` with the conversion in an
  Off body).
  **Right:** Put the function in a separate package that carries `pragma Elaborate_Body`, and initialise the
  constant from it (anystrings `UXString_Wrapper`).
  **Why:** The constant is elaborated before the body of its own package, so the call fails with
  `Program_Error: access before elaboration` at program start (wide_string and wide_wide_string suites,
  FIXED-9). An `Elaborate_Body` package is elaborated in full before any unit that withs it.

- **Wrong (historical, String_Type era):** Passing a `String_Type` formal of the caller (e.g. `Message : String_Type`) straight on as the
  actual of a subprogram declared `with Extensions_Visible => True`.
  **Right:** Copy it to a local first (`Local : constant String_Type := Message;`) and pass the local.
  **Why:** Under the `uxstring` backend `String_Type` is a private wrapper type, and SPARK rejects a formal
  of a non-tagged type as the actual for an `Extensions_Visible` parameter (SPARK RM 6.1.7). The standard
  backend compiles it, so only the uxstring proof or build reveals it.

- **Wrong (historical, String_Type era):** A quantified loop invariant that walks a `String_Type` with `Element` inside a loop, e.g. `pragma Loop_Invariant (for all J in 1 .. I => Element (S, J) /= C);` in a scan that has no contract the proof needs.
  **Right:** Delete it. Keep such an invariant only when a `Pre`/`Post` the proof needs depends on it, and test the scanning helper with a 4096-plus-character input.
  **Why:** `-gnata` (the test build) evaluates loop invariants at run time. On vss each `Element` converts the whole Virtual_String, so the invariant makes the scan cubic: a 4096-character option name (llr_8_parse.55) left the vss test binary at 100 % CPU for minutes. The standard backend, where `Element` is O(1), hides it.

<!-- Add entries here as mistakes are encountered -->

- **Wrong:** Stating that a slot of a class-wide arena "holds an `E'Class`" with a ghost `X'Tag` model, or with a ghost
  record component holding a functional sequence of class-wide elements (KI-051 spike 2, 2026-11-28).
  **Right:** Membership as definite data next to the object (a descriptor: family, bounds), framed like any array;
  store the value a typed generic must read in the family's representation, not in the extension.
  **Why:** `'Tag` is not SPARK; GNAT 15 has no ghost record components; a functional sequence with `Logical_Equal`
  must be instantiated with ghost code disabled (SPARKlib `Check_Or_Fail`), which removes the `-gnata` checks.
- **Wrong:** `Always_Terminates` on an abstract subprogram or on an access-to-subprogram type, and a ghost function
  that dispatches inside a contract (KI-051 spike 2, 2026-11-28).
  **Right:** Put `Always_Terminates => False` on a concrete (empty-bodied) root primitive that calls user code; expect
  "dispatching call … might be nonterminating [call could hide recursive calls]" for a dispatching call in a function
  or an `Always_Terminates` ghost procedure, and decide it (justification or `Off` boundary), never hide it.
  **Why:** GNAT rejects the aspect there ("incorrect placement"); GNATprove 15.1 cannot bound an open dispatch.
- **Wrong:** A non-scalar object declared in a block inside a loop, before the `Loop_Invariant`.
  **Right:** Put the `Loop_Invariant` first in the loop body, then the `declare` block.
  **Why:** GNATprove: "non-scalar object declared before loop-invariant is not yet supported".
- **Wrong:** Expecting GNATprove to assume a withed package's `Initial_Condition` in the main's body.
  **Right:** Give the main a `Pre` on that state; GNATprove proves it from the `Initial_Condition`s
  ("precondition of main program proved") and the body may rely on it.
  **Why:** An `Assert` on the state at the start of the main is not proved; the main's `Pre` is.
- **Wrong:** Porting a spike's postcondition `... and then Value_Count (A, Ref)'Old + 1 = ...` (or a
  `'Loop_Entry` of a function call after `and then`) into `libs/cli` as is (KI-051 K2, 2026-11-30).
  **Right:** Add `pragma Unevaluated_Use_Of_Old (Allow);` in the spec and the body of the unit, with a comment saying
  why the prefix is legal at entry (the precondition makes the read valid there).
  **Why:** GNAT rejects a potentially unevaluated `'Old` whose prefix is a function call (RM 6.1.1 (27)); the spike
  compiled because its `spike.adc` set the pragma for every unit, which `libs/cli` does not.
- **Wrong:** Comparing `Length (V) = 0` of a SPARK formal vector instance in a unit that does not name
  `Ada.Containers` (KI-051 K2, 2026-11-30).
  **Right:** `private with Ada.Containers;` and `use type Ada.Containers.Count_Type;` next to the instance.
  **Why:** `Length` returns `Count_Type`; its operators are not directly visible ("operator for type
  Ada.Containers.Count_Type is not directly visible").
- **Wrong:** An owning-table invariant `Table'First = 1 and then Count <= Table'Last` and a `Post` saying
  `(Capacity = 0) = Is_Reclaimed` (KI-051 K2, 2026-11-30).
  **Right:** State `Table'Last >= 1` in the invariant (every allocation has at least one slot).
  **Why:** A non-null access may designate an empty array (`1 .. 0`); GNATprove: "postcondition might fail, cannot
  prove (Capacity'Result = 0) = Is_Reclaimed (Values)".
- **Wrong:** Moving an issuer's state from the body to the private part (`Part_Of`) so that a test child can drive it
  to exhaustion (KI-051 K2, review r1, 2026-11-30).
  **Right:** Keep the state in a package body and make the limit a generic formal: the framework uses a library-level
  instance (`package Aclida.CLI.Identities is new Aclida.CLI.Generic_Identities (2**63 - 1);`, with
  `pragma SPARK_Mode (On);` before the context clause, else GNATprove skips the instance) and the test instantiates
  a small limit.
  **Why:** Every child unit sees the private part, a client-written child of `Aclida.CLI` included, so it could
  reset the state and get an identity issued twice: the guarantee is broken by the seam meant to test it.
- **Wrong:** A negative test that accepts any `Assertion_Error` (`Expect_Assertion_Error (Action, "", ...)`) for a
  precondition clause with no message (KI-051 K2, review r1, 2026-11-30).
  **Right:** Give each clause a caller can break its own message (`(C or else raise Assertion_Error with
  X_MESSAGE)`) and assert that exact message.
  **Why:** Any other failing clause (Is_Valid, Owns, a wrong family) raises the same exception, so the test passes
  for the wrong reason.

## I/O & Runtime

- **Wrong:** Writing multi-line text with one `Ada.Text_IO.Put` (or a bridge that calls it) whose string contains `ASCII.LF`, then letting the file / standard output close (`Put (File, Script); Close (File);`).
  **Right:** Send embedded line feeds through `New_Line` (split the text on LF), or write raw bytes with `Ada.Streams.Stream_IO` / `Text_Streams`.
  **Why:** Text_IO tracks the column and does not see LFs inside a `Put` string; at `Close` (or program end for stdout) it terminates the "unfinished" line once more, so the output gets one extra LF (KI-010: `--help` ended with a blank line, `__dump-registry` too, installed completion scripts differed from the printed ones).

- **Wrong:** `type Ratio is delta 1.0 / 128.0 range 0.0 .. 1.0;` and expecting `1.0` to be a valid value.
  **Right:** Add a size clause (`with Size => 16`) or widen the declared range.
  **Why:** RM 3.5.9(13) lets GNAT drop a bound that is a power-of-two multiple of small when keeping it would need one more bit ("declared high bound ... adjusted down by delta" warning); `T'Last` becomes `1.0 - small`.

- **Wrong:** Storing `Param'Access` of an `in out` parameter whose type is an untagged limited record (e.g. `Aclida.Terminal.Terminal`).
  **Right:** Declare the parameter `aliased in out` (callers then pass an `aliased` object) and use `'Unchecked_Access` only for a pointer that never outlives the call.
  **Why:** Only tagged-type formals are implicitly aliased (RM 3.10(9)); an explicitly aliased formal requires an aliased actual (RM 6.4.1(6.2)).

- **Wrong:** Any expression that yields a whole `Command_Registry` by value on a hot path or in a test: `Root.Registry := Cmd.Create_Registry;` (removed, ADR-0043 D20a), a function `return Command_Registry`, or a contract such as `Pre => not Is_Topic_Mode (Get_Command (Get_Registry (Root), Id))`.
  **Right:** Declare the registry (default initialisation is empty) or read it in place (an accessor such as `Is_Topic_Command (Root, Id)` that reads `Root.Registry` directly). In a test, hold it in a `Scoped_Registry` (heap, freed in `Finalize`) and rename it: `Holder : Scoped_Registry; Reg : Cmd.Command_Registry renames Holder.Ref.all;`.
  **Why:** The registry is a bounded vector of 256 commands × 100 `Option_Def`; under the vss backend it is about 9 MB, and each by-value temporary adds a frame that big. The macOS main stack is 8 MB: adding one `String_Type` to `Option_Def` (ADR-0031) took `New_Root_Command` and `Set_Handler` from 6.7 MB to 8.9 MB and every vss example died with `STORAGE_ERROR : stack overflow` (KI-037). Unit tests do not catch it; check with `alr build -- -cargs -fstack-usage` and sort the `.su` files.

- **Wrong:** Counting occurrences with `Offset := Ada.Strings.Fixed.Index (Text (From .. Text'Last), Pattern); From := From + Offset + Pattern'Length - 1;`, or writing `Text (From .. Text'Last)` with `From` defaulted to 1.
  **Right:** `From := Offset + Pattern'Length;` (Index returns a position in the indices of its argument, i.e. absolute in `Text`), and `Text (Positive'Max (From, Text'First) .. Text'Last)`.
  **Why:** Index on a slice does not rebase positions; adding `From` skipped matches, so a test helper counted 2 where there were 3 and a wrong expectation stayed green for months. A slice passed to a helper keeps its original bounds: `Text (1 .. ...)` raises Constraint_Error when `Text'First > 1`.

- **Wrong:** Testing whether a typed option with a declared `Default` (e.g. `Constrained.Integers` `--section`) was given on the command line with `Aclida.CLI.Arguments.Is_Set (Handle)`.
  **Right:** `Aclida.CLI.Arguments.Get_Value_Source (Handle) not in Aclida.CLI.Value_Source.Default | Aclida.CLI.Value_Source.Unset`.
  **Why:** The typed option's `Is_Set` is `Length (Typed_Values) > 0`, and the binding phase stores the default there: it is True without the flag (aclida-doc's `Section_Given` was always True; a unit test caught it). Only the value source tells a given value from its default.

## Alire / Build System

<!-- Add entries here as mistakes are encountered -->

- **Wrong:** Requiring every client crate to add `-gnat2022` to its own GPR because the library sources use Ada 2022 syntax.
  **Right:** Export the switch from the library manifest with `[environment]` + `ADAFLAGS.append = "-gnat2022"`. Alire merges the environment entries of every crate in the solution into the build, and the generated `*_config.gpr` reads `ADAFLAGS` through `External_As_List`, so the client and all its dependencies compile in Ada 2022 mode without touching the client's switches.
  **Why:** `[build-switches]` only changes the library's own generated config, not the root client's, and `Builder.Global_Configuration_Pragmas` in an imported project is ignored. A per-unit `pragma Ada_2022` (the GNAT RM's usual advice) is NOT enough here: it was measured with the pragma on all 144 aclida units, and the client still failed on THIRD-PARTY closure specs that use bracket aggregates without the pragma (`spark-containers-formal-hash_tables.ads`, `termicap-*.ads`), because a `with`ed spec is analysed in the client's mode. The environment route is the one Alire applies to the whole solution (W5-Q5, `gmake check-client`). Cost: every crate of the client's solution compiles in Ada 2022 with no override; this is documented in `docs/guide/how-to/use-aclida-in-a-crate.md`.

- **Wrong:** Replacing the environment export with one `pragma Ada_2022;` per library unit, on the theory that the pragma reaches a client's compilation of the same unit.
  **Right:** Keep the manifest export. The pragma does rescue aclida's own units — measured: `pragma Ada_2022;` placed before the context clause of all 144 specs/bodies under `libs/{cli,style,common,aclida_terminal,reflow,layout}/src`, with the `[environment]` block removed, still fails `tools/check_client_no_ada2022.sh`.
  **Why:** gprbuild compiles an imported library's sources with the ROOT project's switches, so the units that need the mode are not the ones the library declares. The pragma route dies on third-party specs in aclida_cli's closure that rely on the command-line mode and carry no pragma: `spark-containers-formal-hash_tables.ads:29:51: error: illegal character, replaced by "("` and `termicap-clipboard.ads:264:06: error: illegal character, replaced by "("` (14 errors over 6 specs; the same class reproduces with a 20-line gprbuild fixture where an importing project's default switches do not apply to the with'ed project). The environment export covers every unit in the solution, which is exactly the requirement.

- **Wrong:** Reading `alr build 2>&1 | grep -E "error|warning"` as the build result (KI-051 K2, 2026-11-30).
  **Right:** Take the command's own exit code (`alr build > log; echo $?`) and read the log for `(style)` lines too.
  **Why:** A `-gnatyM` line-length message is a `(style)` line, not an "error" one, but `-gnatwe` still fails the
  compilation: the filter printed nothing and the unit had no object file.

- **Wrong (historical, backend matrix):** Running `gmake prove-unit` on `standard` after a `STRING_TYPE=wide_wide_string` proof in the same
  worktree (KI-051 K2, 2026-11-30).
  **Right (historical):** remove the other backend's tree first, or prove one backend per worktree. Since ADR-0045
  there is one `libs/<crate>/obj/gnatprove` per crate, and this case cannot arise.
  **Why:** `tools/prove.sh` verifies the scope in the first `obj/*/gnatprove` directory `find` returns
  (`obj/wide_wide_string/utf_8/gnatprove`), not the current backend's, and fails with "was not re-analysed by this
  run" although the proof ran.

## Accessibility & Context Clauses

- **Wrong:** Declaring the handler procedure inside the main procedure and passing `Handler => Greet'Access` to a root command. GNAT: `error: subprogram must not be deeper than access type`.
  **Right:** Declare the handle and the handler in a library-level package (`Hello_CLI_Handles`) and pass `Hello_CLI_Handles.Greet'Access` from the main procedure.
  **Why:** `'Access` of a subprogram is legal only when the subprogram is not deeper than the access type. A nested subprogram is deeper than the library-level `Handler_Procedure`.

- **Wrong:** Repeating the spec's `with` and `use` clauses in the package body.
  **Right:** Keep only the `with` clauses the body alone needs (`Ada.Text_IO`); the spec's clauses are visible in the body.
  **Why:** GNAT reports `redundant with clause in body [-gnatwr]` and `use clause has no effect [-gnatwu]`; `-gnatwe` turns them into errors.

## Style & Conventions

<!-- Add entries here as mistakes are encountered -->

- **Wrong:** Running `gnatformat` without `--charset utf-8` (or with a charset other than the one in `package Format` of the `.gpr`, and `FORMAT_OPTS` of `tools/format_code.sh`) on a source that holds a non-ASCII character, such as the `…` (U+2026) of a comment.
  **Right:** Always pass `--no-project -w 120 --charset utf-8`, as `tools/format_code.sh` does, or run that script. After a format run, check the diff of the touched files for non-ASCII changes: `git diff -U0 | grep -P '[^\x00-\x7F]'`, and look for the byte pairs `Ã`, `â` followed by a control character (`16#â¦#` instead of `16#…#`).
  **Why:** Without the charset, gnatformat reads the file as Latin-1: each byte of the three-byte UTF-8 sequence becomes a character of its own and is re-encoded as UTF-8, so the text silently turns into mojibake (`E2 80 A6` becomes `C3 A2 C2 80 C2 A6`). The compiler accepts it inside a comment and no test notices; it was found by review, two commits later.

### Private String_Type makes `use type` a no-effect warning (2026-11-27) — historical, String_Type removed by ADR-0045

- **Wrong:** keeping `use type String_Types.String_Type;` in a test package after anystrings made `String_Type` a private
  wrapper under `wide_wide_string` / `uxstring` (pin 914f551); with `-gnatwe`, `-gnatwu` turns "use clause for private
  type ... has no effect" into a compile error. The reflow tests (pinned to `wide_wide_string`) broke and only the full
  `gmake all-coverage` (all crates) showed it — lot gates scoped to `libs/cli` did not.
- **Right:** drop the clause (the operators come with `use String_Types` / the private type's primitives); after any
  sibling-library pin bump, build EVERY crate's tests on its pinned backend (`gmake all-coverage` unscoped), not only cli.
- **Why:** a `use type` on a private type whose operators are already directly visible has no effect.

### A unit without SPARK_Mode still gets its SPARK formal-container instances checked (2026-11-28)

- **Wrong:** declaring a private unbounded store with `SPARK.Containers.Formal.Unbounded_Vectors` in a spec whose header says `SPARK Status: N/A` (no `SPARK_Mode`), and gating the change on the compile and the normal proof only. The CI flow baseline (`tools/prove.sh cli -- -k --mode=flow` + `tools/ci/check_prove_flow.sh`) then reported 45 new errors on that spec: `instantiation error at spark-containers-formal-unbounded_vectors.ads`, `"Element" is not allowed in SPARK (due to equality on access types)`, `delayed type aspect on "Vector"`, `parameter of Model function must allow for of iteration in SPARK`.
  **Right:** in a non-SPARK unit, use `Ada.Containers.Vectors` for hidden storage. Adding `pragma SPARK_Mode (Off)` to the private part looked like the fix but is wrong: GNAT then requires an explicit `SPARK_Mode` on the visible part, and making that `On` exposes a real SPARK legality error (a function with an `in out` parameter). Every change to a `libs/cli` spec must pass `tools/prove.sh cli -- -k --mode=flow` and `tools/ci/check_prove_flow.sh` against `tools/proof_baseline/cli.txt` before merge; never update the baseline to absorb a new error.
  **Why:** GNATprove reports on a SPARK generic instance wherever it is instantiated, so the unit's own SPARK status does not exempt it. The access-typed component of the element (`Arg : Nullable_Argument_Access`) makes the formal container's default equality illegal. Inference from the baseline, not checked against GNATprove internals: the same unit's `in out` function parameters raised no flow error until `SPARK_Mode (On)` was forced. `Ada.Containers.Vectors` in a non-SPARK unit adds no Off boundary and needs no `docs/proof/boundaries.md` entry.

### A counter loop bounded by a bounded vector's capacity overflows once the vector is unbounded (2026-11-28)

- **Wrong:** iterating a vector with `Idx : Natural := First_Index; Last := Last_Index; while Idx <= Last loop ... Idx := Idx + 1`. While the vector was bounded, `Last_Index` was proved `<= Capacity`, so `Idx + 1` could not overflow. After the change to `Unbounded_Vectors`, GNATprove reports `overflow check might fail, cannot prove upper bound for Idx + 1`.
- **Right:** `for Idx in 1 .. Last loop ... end loop;` (`exit` plus a `Found : Boolean` when the loop must record a hit). A `for` loop has no increment to overflow.
- **Why:** the capacity bound was carrying the proof of the index arithmetic; removing the bound removes that proof. Iterate with `for`, not a `while` over a hand-maintained index.

### An unbounded instance on a type from another package needs `use type` for its predefined equality (2026-11-28)

- **Wrong:** `package X is new SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Par.Option_Def);` with no `"="` actual, in a unit that only names `Par`. The compiler reports `instantiation error ... no visible subprogram matches the specification for "="`, although `Option_Def` is a plain record of scalars and `String_Type`.
- **Right:** write `use type Par.Option_Def;` immediately before the instance, or pass the equality explicitly. The `String_Type` case works without it only because `String_Types` is used directly.
- **Why:** the default `"="` of a generic formal is resolved at the instantiation point, and the predefined operators of a type are visible only where the type is directly visible or `use type`d.

### A quantifier over `Exit_Code` in a contract runs for billions of iterations in a run with assertions on (2026-11-28)

- **Wrong:** `Post => (for all Code in Exit_Code => Has_Code (New, Code) = Has_Code (Old, Code) or else Code = X)`. `Exit_Code` is `Ada.Command_Line.Exit_Status`, a range as wide as `Integer`, so with assertions enabled the test suite sat at 100 % CPU for minutes at the first call, and GNATprove, which does not iterate, proved it without complaint.
- **Right:** quantify over the entries (`for all I in 1 .. Last_Index (V) => ... Element (V, I).Code ...`), so the loop is as long as the table; or over a small index range such as a bundle position. State the per-code fact as a property of the entries that carry the code.
- **Why:** a quantified expression is executable code. The prover and the test run read the same contract, so a quantifier needs a range that is small as well as provable. Run the standard suite once after adding a contract with a quantifier, before the proof gates.

### A proof tool that searches `obj/` for the result directory reads another backend's stale tree (2026-11-30) — backend trees historical (ADR-0045); the path rule still holds

- **Wrong:** `find libs/<crate>/obj -type d -name <prover dir> | head -1` (what `tools/prove.sh` `verify_scope`/`crate_proved` and three Makefile targets did). With `obj/wide_wide_string/<prover dir>` next to `obj/standard/<prover dir>`, the first hit depends on directory order: a successful `standard` proof was reported "not re-analysed" (false red), and a stale clean tree of another backend would have been a false green.
- **Right:** derive the directory from the crate the prover was invoked on (`prove_proof_dir` in `tools/prove_lib.sh`: `libs/<crate>/obj/gnatprove`) and fail loudly when it is absent or its report is older than the run start. Never fall back. Self-test: `gmake test-prove-tools`.
- **Why:** build directories persist across runs (per backend before ADR-0045), so a search over `obj/` finds whichever tree exists, not the one proven. A path a tool reads must be computed from the same inputs as the path the tool wrote.

### A generic formal object documented "at least 1" accepts 0 and negative actuals (2026-11-30)

- **Wrong:** `generic Last_Identity : Long_Long_Integer; package ... MAX_IDENTITY : constant Root_Identity := Root_Identity (Last_Identity);` with the bound only in a comment (KI-051 K2 review r3, K2-P1-004): `0` builds an issuer that can never issue, `-1` raises `Constraint_Error` while the instance elaborates. A formal object takes a subtype mark only, so `Long_Long_Integer range 1 .. ...` is not legal there.
- **Right:** in the generic spec, `pragma Compile_Time_Error (Last_Identity < 1, "<message>");` plus a constrained constant `MAX_IDENTITY : constant Root_Identity range 1 .. Root_Identity'Last := ...`. GNAT 15 rejects an instance whose condition is True AND one whose condition is not known at compile time ("condition is not known at compile time", not silenced by `-gnatws`/`-gnatw_C`), so the actual must be known at compile time (in practice static) and at least 1. A formal of a subtype declared outside the generic is the other route; it needs a parent spec change.
- **Why:** GNATprove ignores `Compile_Time_Error` when it analyses an instance and takes its condition as False (measured: a range check on a non-static `0` actual was "proved" with the pragma, "might fail" without it); the compiler is what makes that sound. The constrained constant gives GNATprove's own front end an error for a static `0`/`-1` actual, so both the build and the proof reject it.

### A visible SPARK_Mode Off primitive of a type with an invariant part breaks GNAT 16.1.0 under -gnata (2026-12-02)

- **Wrong:** `procedure Report (Ctx : in out Execution_Context; D : Diagnostic) with SPARK_Mode => Off;` declared in the visible part of a SPARK On package, where `Execution_Context` has a component of a type with a Type_Invariant (`Command.Long_Description : Stored_String`). The body compiles on HEAD only until the invariant component is added: GNAT 16.1.0 reports `incorrect application of SPARK_Mode at line 18` (the On package body) and `value Off was set for SPARK_Mode on "Report"`.
- **Right:** a nested non-primitive package `Diagnostic_Reports with SPARK_Mode => Off` holds the two procedures; the visible part re-exports them by renaming (`procedure Report (...) renames Diagnostic_Reports.Report;`). Bodies unchanged.
- **Why:** the expansion under `-gnata` splits a body with a Post or invariant context into an outer body and `___wrapped_statements`; the Off pragma moves to the inner body and the conformance check rejects the outer. The source is legal, so the defect is in the compiler. Reproducer: `workflow/utf8-string-type/gnat16-spark-mode-repro/`. A reduced case compiles with `gcc -c -gnat2022 -gnata` on the four files.
