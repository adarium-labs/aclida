-------------------------------------------------------------------------------
--  Aclida.CLI.Value_Providers - Pluggable Value Provider Interface
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Value_Providers
--
--  Purpose:
--    Defines the abstract, pluggable Value_Provider interface through which
--    argument and option values can be sourced from any external backend
--    (TOML, JSON, .env, SQL, a secret manager, a remote configuration
--    service).  The framework owns only precedence resolution and value
--    binding; it ships no configuration-file format parser and gains no new
--    external dependency.  Concrete providers are supplied entirely by the
--    downstream application.
--
--  Responsibilities:
--    * Declare the abstract tagged limited Value_Provider type and its two
--      dispatching primitives, Name and Lookup.
--    * Model the four-state Lookup outcome (Found / Absent / Skipped / Failed)
--      via the constrained discriminated private type Lookup_Result, together
--      with Make_* constructors and status/accessor inspectors.
--    * Provide Command_Path, the declared command scope passed to Lookup, and
--      Value_Vector, the ordered multi-value container carried by Found
--      results.
--
--  Design Notes:
--    Registered providers populate the Configuration_Provider slot (position 3)
--    of the value-source precedence chain reserved by FUNC-SHELL-002-C:
--
--      CLI  >  Environment  >  Configuration_Provider  >  Default
--
--    Lookup_Result is a CONSTRAINED discriminated private type (the
--    discriminant Status has NO default).  Each object is created at a fixed
--    Status by a Make_* constructor and is never reassigned to a different
--    variant.  This sidesteps the mutable-discriminant definiteness rule and
--    is friendlier to SPARK (no discriminant-check obligations).
--
--    The Failed payload is an Aclida.Errors.String_Error: the framework's
--    error currency that Aclida.CLI.Validation.Add_Error consumes directly.
--
--    Providers commonly wrap non-copyable resources (file handles, DB
--    connections, secret-manager clients); Value_Provider is therefore
--    'limited' and the framework holds only non-owning references.
--
--    Report expected failures through Make_Failed.  An exception a provider
--    propagates during a run is caught at the dispatch boundary and reported
--    as the callback-error internal error with exit code 3 (ADR-0042 layer 7,
--    llr_20_shell.54).  This is a documented contract, not a proof obligation,
--    because provider bodies are external user code.
--
--  Requirements Coverage:
--    - FUNC-SHELL-003: Pluggable value providers (umbrella) @relation(FUNC-SHELL-003)
--    - FUNC-SHELL-003-A: Abstract interface, Lookup/Name, four-state result,
--      Command_Path key, multi-value results @relation(FUNC-SHELL-003-A)
--    - FUNC-SHELL-003-C: Configuration_Provider precedence slot @relation(FUNC-SHELL-003-C)
--    - FUNC-SHELL-003-D: Failed payload aggregated, not raised @relation(FUNC-SHELL-003-D)
--    - FUNC-SHELL-003-E: Sensitive flag on Found values and Failed messages
--      @relation(FUNC-SHELL-003-E)
--    - FUNC-SHELL-003-F: Raw UTF-8 values reuse the coercion pipeline @relation(FUNC-SHELL-003-F)
--
--  Architecture:
--    - ADR-0045: UTF-8 text type (supersedes ADR-0006, anystrings)
--    - ADR-0017: Pluggable Value Providers Instead of Bundled Config Parsers
--
--  External Effects: None (modelling package; provider side effects are
--    confined to user-supplied concrete implementations)
--  Thread Safety: Not thread-safe (value containers carry mutable state)
--  SPARK Status: Compatible (SPARK_Mode => On where provable; abstract
--    dispatch on Lookup is user code outside the proof boundary)

with Aclida.Errors;
with Aclida.UTF_8;
with SPARK.Containers.Formal.Unbounded_Vectors;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Value_Providers
  with SPARK_Mode => On
is

   ---------------------------------------------------------------------------
   --  Command_Path - Declared Command Scope
   ---------------------------------------------------------------------------

   --  An ordered sequence of command-name segments identifying the command
   --  under which an argument or option was DECLARED (its declaring scope),
   --  NOT the runtime-resolved invocation path.  A root-level argument has the
   --  empty path; an option inherited by subcommands is keyed by the command
   --  that declared it, regardless of which subcommand the user invoked.
   --  @relation(FUNC-SHELL-003-A)
   type Command_Path is private;

   --  The empty path, denoting root-level (top-level) declaration scope.
   --  @relation(FUNC-SHELL-003-A)
   function Empty_Path return Command_Path;

   --  Returns the number of name segments in the path (0 for the root scope).
   --  @relation(FUNC-SHELL-003-A)
   function Length (Path : Command_Path) return Natural;

   --  Returns the Index-th name segment of the path (segments are 1-based and
   --  ordered from the outermost command to the innermost).
   --
   --  **Preconditions:**
   --    - Index <= Length (Path)
   --  @relation(FUNC-SHELL-003-A)
   function Segment (Path : Command_Path; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with Pre => Index <= Length (Path);

   --  Returns a new path with Segment appended after the existing segments.
   --  Used by the framework to build the declared scope incrementally.
   --
   --  **Preconditions:**
   --    - Length (Path) < Natural'Last (the path is not full)
   --
   --  **Postconditions:**
   --    - Length (result) = Length (Path) + 1
   --  @relation(FUNC-SHELL-003-A)
   function Append_Segment (Path : Command_Path; Segment : Aclida.UTF_8.UTF_8_String) return Command_Path
   with Pre => Length (Path) < Natural'Last, Post => Length (Append_Segment'Result) = Length (Path) + 1;

   ---------------------------------------------------------------------------
   --  Value_Vector - Ordered Multi-Value Container
   ---------------------------------------------------------------------------

   --  An ordered container of UTF-8 values carried by a Found result.
   --  Multi-valued results flow unchanged into the existing delimiter-decode
   --  and arity pipeline (FUNC-SHELL-003-F).
   --  @relation(FUNC-SHELL-003-A)
   type Value_Vector is private;

   --  Returns an empty Value_Vector.
   --  @relation(FUNC-SHELL-003-A)
   function Empty_Values return Value_Vector;

   --  Returns the number of values held in the vector.
   --  @relation(FUNC-SHELL-003-A)
   function Length (Values : Value_Vector) return Natural;

   --  Returns the Index-th value (1-based, source order preserved).
   --
   --  **Preconditions:**
   --    - Index <= Length (Values)
   --  @relation(FUNC-SHELL-003-A)
   function Element (Values : Value_Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with Pre => Index <= Length (Values);

   --  Appends Value to the end of the vector, preserving order.
   --
   --  **Preconditions:**
   --    - Length (Values) < Natural'Last (the vector is not full)
   --
   --  **Postconditions:**
   --    - Length (Values) = Length (Values)'Old + 1
   --  @relation(FUNC-SHELL-003-A)
   procedure Append (Values : in out Value_Vector; Value : Aclida.UTF_8.UTF_8_String)
   with Pre => Length (Values) < Natural'Last, Post => Length (Values) = Length (Values)'Old + 1;

   ---------------------------------------------------------------------------
   --  Lookup_Result - Four-State Lookup Outcome
   ---------------------------------------------------------------------------

   --  The outcome state of a single Lookup call:
   --    Found   - the provider resolved one or more values for the argument.
   --    Absent  - the provider was consulted, has no value, raises no error.
   --    Skipped - the provider deliberately declined (self-filtering) without
   --              being an error and without claiming absence.
   --    Failed  - the provider attempted resolution and encountered an error.
   --  @relation(FUNC-SHELL-003-A)
   type Lookup_Status is (Found, Absent, Skipped, Failed);

   --  The result of a single Lookup, discriminated by its outcome Status.
   --
   --  The discriminant defaults to Absent, so an object declared without an
   --  initial value is unconstrained (mutable). Dispatch procedures (Callbacks)
   --  assign it through an out parameter whatever its Status; prefer the Make_*
   --  constructors for values built in code.
   --  @relation(FUNC-SHELL-003-A)
   type Lookup_Result (Status : Lookup_Status := Absent) is private;

   --  Constructs a Found result carrying the resolved value(s).
   --
   --  @param Values    The resolved raw value(s), in source order.
   --  @param Sensitive True if the value must be treated as a secret and
   --                   redacted from all framework-emitted output.
   --  @return A Lookup_Result with Status => Found.
   --  @relation(FUNC-SHELL-003-A) @relation(FUNC-SHELL-003-E)
   function Make_Found (Values : Value_Vector; Sensitive : Boolean := False) return Lookup_Result
   with Post => Make_Found'Result.Status = Found;

   --  Convenience overload constructing a Found result for the common
   --  single-value case, without the caller having to build a Value_Vector.
   --
   --  @param Value     The single resolved raw value.
   --  @param Sensitive True if the value must be treated as a secret and
   --                   redacted from all framework-emitted output.
   --  @return A Lookup_Result with Status => Found carrying exactly one value.
   --  @relation(FUNC-SHELL-003-A) @relation(FUNC-SHELL-003-E)
   function Make_Found (Value : Aclida.UTF_8.UTF_8_String; Sensitive : Boolean := False) return Lookup_Result
   with Post => Make_Found'Result.Status = Found;

   --  Constructs an Absent result: no value here, resolution continues with
   --  the next provider.
   --
   --  @return A Lookup_Result with Status => Absent.
   --  @relation(FUNC-SHELL-003-A)
   function Make_Absent return Lookup_Result
   with Post => Make_Absent'Result.Status = Absent;

   --  Constructs a Skipped result: the provider declined to participate for
   --  this argument or command path.
   --
   --  @return A Lookup_Result with Status => Skipped.
   --  @relation(FUNC-SHELL-003-A)
   function Make_Skipped return Lookup_Result
   with Post => Make_Skipped'Result.Status = Skipped;

   --  Constructs a Failed result carrying the provider's error.
   --
   --  @param Error     The failure description (an Aclida.Errors.String_Error).
   --  @param Sensitive True when the failure description embeds or references
   --                   the raw value and must therefore be redacted from every
   --                   framework-emitted message, following the same generic
   --                   rendering as a sensitive Found value (A80).
   --  @return A Lookup_Result with Status => Failed.
   --  @relation(FUNC-SHELL-003-A) @relation(FUNC-SHELL-003-D) @relation(FUNC-SHELL-003-E)
   function Make_Failed (Error : Aclida.Errors.String_Error; Sensitive : Boolean := False) return Lookup_Result
   with Post => Make_Failed'Result.Status = Failed;

   --  Returns the outcome status of the result.
   --  @relation(FUNC-SHELL-003-A)
   function Status (Result : Lookup_Result) return Lookup_Status;

   --  True if the result is a Found outcome.
   --  @relation(FUNC-SHELL-003-A)
   function Is_Found (Result : Lookup_Result) return Boolean
   is (Result.Status = Found);

   --  True if the result is an Absent outcome.
   --  @relation(FUNC-SHELL-003-A)
   function Is_Absent (Result : Lookup_Result) return Boolean
   is (Result.Status = Absent);

   --  True if the result is a Skipped outcome.
   --  @relation(FUNC-SHELL-003-A)
   function Is_Skipped (Result : Lookup_Result) return Boolean
   is (Result.Status = Skipped);

   --  True if the result is a Failed outcome.
   --  @relation(FUNC-SHELL-003-A)
   function Is_Failed (Result : Lookup_Result) return Boolean
   is (Result.Status = Failed);

   --  Returns the resolved value(s) of a Found result.
   --
   --  **Preconditions:**
   --    - Is_Found (Result)
   --  @relation(FUNC-SHELL-003-A)
   function Values (Result : Lookup_Result) return Value_Vector
   with Pre => Is_Found (Result);

   --  Returns the Sensitive flag of the result.  Defined for every status: a
   --  Found result is sensitive when the provider flagged its value(s); a
   --  Failed result is sensitive when the provider flagged its error message
   --  (A80); Absent and Skipped are never sensitive.  Callers consult it for
   --  Found/Failed, where the flag is meaningful.
   --  @relation(FUNC-SHELL-003-E)
   function Is_Sensitive (Result : Lookup_Result) return Boolean;

   --  Returns the error payload of a Failed result.
   --
   --  **Preconditions:**
   --    - Is_Failed (Result)
   --  @relation(FUNC-SHELL-003-D)
   function Error (Result : Lookup_Result) return Aclida.Errors.String_Error
   with Pre => Is_Failed (Result);

   ---------------------------------------------------------------------------
   --  Value_Provider - Abstract Provider Interface
   ---------------------------------------------------------------------------

   --  Abstract base type for all value providers.  Concrete providers extend
   --  this type and override Name and Lookup.  The type is 'limited' because
   --  providers commonly wrap non-copyable resources; the framework holds only
   --  non-owning references and never copies, frees, or assumes ownership of a
   --  registered provider.
   --  @relation(FUNC-SHELL-003-A) @relation(FUNC-SHELL-003-B)
   type Value_Provider is abstract tagged limited private;

   --  Nullable class-wide reference, used for storage where a default ("no
   --  provider yet") value is required -- e.g. elements of the SPARK formal
   --  vector that holds registered providers, which are default-initialized.
   --  @relation(FUNC-SHELL-003-B)
   type Nullable_Value_Provider_Access is access all Value_Provider'Class;

   --  Default, recommended non-owning reference to a registered provider.
   --  Registration APIs take this not-null subtype, so the non-null guarantee
   --  is enforced by the type system rather than a precondition.  Mirrors the
   --  Nullable_Argument_Access / Argument_Access idiom in Aclida.CLI.Arguments.
   --  @relation(FUNC-SHELL-003-B)
   subtype Value_Provider_Access is not null Nullable_Value_Provider_Access;

   --  Returns a stable, human-readable name identifying this provider for
   --  diagnostics (for example "TOML provider").  The framework uses this name
   --  when reporting provider-sourced errors so the user can tell which
   --  provider a problem originated from.
   --
   --  @return The provider's diagnostic name.
   --  @relation(FUNC-SHELL-003-A) @relation(FUNC-SHELL-003-D) @relation(FUNC-SHELL-003-F)
   function Name (Self : Value_Provider) return Aclida.UTF_8.UTF_8_String is abstract;

   --  Resolves exactly one argument or option per call, keyed by its long name
   --  together with the command path under which it was declared.
   --
   --  Report an internal failure by returning Make_Failed.  An exception raised
   --  here during a run is reported as callback-error (llr_20_shell.54).
   --
   --  For positional arguments with no long name, the framework passes the
   --  argument's name as Long_Name (the same key used by environment binding).
   --
   --  @param Self      The provider instance (dispatching).
   --  @param Long_Name The target argument's long name (or name fallback).
   --  @param Path      The declared command scope of the target argument.
   --  @return A four-state Lookup_Result.
   --  @relation(FUNC-SHELL-003-A)
   function Lookup
     (Self : Value_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : Command_Path) return Lookup_Result
   is abstract;

private

   --  Equality of the stored texts: an equivalence by construction, for the formal vector
   --  (as Aclida.CLI.Stored_String_Vectors does).
   function Same_Text (Left, Right : Aclida.UTF_8_Storage.Stored_String) return Boolean
   is (Aclida.UTF_8_Storage.Value (Left) = Aclida.UTF_8_Storage.Value (Right));

   package Segment_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Positive,
        Element_Type => Aclida.UTF_8_Storage.Stored_String,
        "="          => Same_Text);

   type Command_Path is record
      Segments : Segment_Vectors.Vector;
   end record;

   type Value_Vector is record
      Items : Segment_Vectors.Vector;
   end record;

   type Lookup_Result (Status : Lookup_Status := Absent) is record
      --  Sensitivity is attached to the value(s) carried by a Found result and
      --  to the failure description carried by a Failed result (A80): a
      --  provider may embed the raw value in its error message, so the
      --  framework must be able to redact it.  Absent/Skipped are never
      --  sensitive (always False).
      Sensitive : Boolean := False;

      case Status is
         when Found =>
            Found_Values : Value_Vector;

         when Failed =>
            Failure : Aclida.Errors.String_Error;

         when Absent | Skipped =>
            null;
      end case;
   end record;

   type Value_Provider is abstract tagged limited null record;

   --  Completed here, as expression functions, so that the provers see
   --  through them (the vectors are the formal unbounded ones).
   function Empty_Path return Command_Path
   is (Segments => Segment_Vectors.Empty_Vector);

   function Length (Path : Command_Path) return Natural
   is (Natural (Segment_Vectors.Length (Path.Segments)));

   function Empty_Values return Value_Vector
   is (Items => Segment_Vectors.Empty_Vector);

   function Length (Values : Value_Vector) return Natural
   is (Natural (Segment_Vectors.Length (Values.Items)));

end Aclida.CLI.Value_Providers;
