-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Registry - Per-Root Shell Backend Registry
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Completion.Shells.Registry
--
--  Purpose:
--    Holds the ordered, per-root registry of shell backends and provides the
--    registry-aware selector argument for the `completion <shell>` positional.
--    An application appends its own Shell_Backend instances with Register;
--    the registry preserves registration order, refuses name/alias
--    collisions, and never owns a registered backend (ADR-0037, ADR-0038).
--
--  Responsibilities:
--    * Declare Shell_Backend_Registry, storing non-owning Shell_Backend_Access
--      values in registration order in the established
--      SPARK.Containers.Formal.Unbounded_Vectors-of-wrapper-handle pattern.
--    * Provide Register, reporting failure through Aclida.Results instead of
--      raising (collision and the post-seal window); Find, the only name
--      lookup, returning null for an unknown name; and Length / Element for
--      listing.
--    * Provide Create_Selector, which builds the registry-aware argument
--      entity used for the `completion <shell>` positional: it accepts every
--      registered canonical name and alias case-insensitively and derives the
--      help listing, the allowed-values listing and the IR acceptedValues
--      from the registry.
--
--  Design Notes:
--    The registry holds at most Max_Registered_Backends backends: Register
--    reports a failure instead of growing past it, so the bound is part of the
--    contract and never an overflow.  Together with the non-null invariant of
--    the store this makes Register, Find, Length and Element free of run-time
--    errors for any developer-provided backend within the Backend bounds.
--
--    There is deliberately NO removal or replacement operation (llr_20_shell.40,
--    ADR-0038 Q1): a collision fails fast and leaves the registry unchanged.
--
--    Registration copies an access value only; the caller owns each backend
--    and is responsible for its lifetime (ADR-0015).  A registered instance
--    must outlive the root command and have a compatible accessibility level.
--
--    The selector's invalid-value rejection is non-raising (A68): it
--    overrides Aclida.CLI.Arguments.Rejection_Message with the registry-derived
--    message; the parser guards with that query and emits the existing
--    invalid-value diagnostic, so the bytes and the did-you-mean hint are
--    identical to the enumeration channel.
--
--    Container discipline mirrors Value_Provider_Vectors in
--    Aclida.CLI.Commands.Root_Command; the registry is the only size source
--    and is unbounded (no caller-fed bounded buffer, plan P8).
--
--    SPARK: the declarations are SPARK_Mode => On and the store is a formal
--    vector over a non-owning (access-constant) handle, which satisfies the
--    SPARK ownership check that a mutable access component would fail.  The
--    selector (type, overrides, factory) is an owning tagged extension going
--    through the Non-SPARK argument framework, so it is declared
--    SPARK_Mode => Off; Register, Find, Length and Element are proved.
--
--  Requirements Coverage:
--    - FUNC-SHELL-009: per-root registry, registration result and the
--      registry-aware selector @relation(FUNC-SHELL-009)
--
--  Architecture:
--    - ADR-0038: Application-Registered Completion Shell Backends behind an
--      Abstract Interface and a Per-Root Registry
--    - ADR-0037: per-root configuration, no process-global registry
--    - ADR-0020: Provider Pattern Conventions
--    - ADR-0015: non-owning captured handles
--
--  External Effects: None (registration is an in-memory append; the selector
--    and its message formatting are side-effect free apart from allocation)
--  Thread Safety: Not thread-safe (mutable registry; one root per application)
--  SPARK Status: Compatible (SPARK_Mode => On declarations; the registry core
--    Register/Find/Length/Element is proved; the selector is SPARK_Mode => Off)

with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Completion.Shells.Backend;
with Aclida.UTF_8;
with Aclida.Errors;
with Aclida.Results;
with SPARK.Containers.Formal.Unbounded_Vectors;

package Aclida.CLI.Completion.Shells.Registry
  with SPARK_Mode => On
is

   use Aclida.CLI.Completion.Shells.Backend;

   --  Length (Registry)'Old appears in Register's postcondition.
   pragma Unevaluated_Use_Of_Old (Allow);

   ---------------------------------------------------------------------------
   --  Registry Type
   ---------------------------------------------------------------------------

   --  Ordered, per-root collection of registered shell backends.  The
   --  registry holds only non-owning references and preserves registration
   --  order.
   --  @relation(FUNC-SHELL-009)
   type Shell_Backend_Registry is private with Default_Initial_Condition => Is_Valid (Shell_Backend_Registry);

   --  Ghost validity predicate: every stored handle is non-null.  Register
   --  appends only a Shell_Backend_Access, so a registry built through this
   --  API is always valid; the predicate is what lets Element return the
   --  not-null subtype without a run-time check.
   --  @relation(FUNC-SHELL-009)
   function Is_Valid (Registry : Shell_Backend_Registry) return Boolean
   with Ghost, Global => null;

   --  Documented upper bound on the number of backends one registry holds
   --  (the four built-ins included).  Developer-provided data only.
   --  @relation(FUNC-SHELL-009)
   Max_Registered_Backends : constant := 64;

   --  Non-owning handle to a registry, stored by the selector argument and
   --  passed to the detector.  The caller owns the registry (it lives inside
   --  the root command).
   --  @relation(FUNC-SHELL-009)
   type Shell_Backend_Registry_Access is access all Shell_Backend_Registry;

   ---------------------------------------------------------------------------
   --  Registration Result
   ---------------------------------------------------------------------------

   --  Result of Register: Success carries True, Failure carries the
   --  Aclida.Errors.String_Error naming the colliding value.
   --  @relation(FUNC-SHELL-009)
   package Registry_Results is new Aclida.Results (Success_Type => Boolean, Error_Type => Aclida.Errors.String_Error);

   --  The registration outcome type: Success (True) or Failure (error).
   --  @relation(FUNC-SHELL-009)
   subtype Result_Type is Registry_Results.Result;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   --  Append Backend to the registry and report the outcome.
   --
   --  Registration fails when the canonical name or an alias is empty, when
   --  the registry already holds Max_Registered_Backends backends, and fails
   --  fast when Backend's canonical name or one of its aliases collides,
   --  case-insensitively, with the canonical name or an alias of a backend
   --  already registered; on failure the registry is left
   --  unchanged and Result names the colliding value.  On success the backend
   --  is appended in registration order and Result is a success carrying True.
   --
   --  There is no removal or replacement operation (llr_20_shell.40).
   --
   --  **Preconditions:**
   --    - Is_Valid (Registry)
   --    - Length (Registry) <= Max_Registered_Backends
   --    - Result is not a constrained object (a discriminated Result_Type
   --      declared without an initial value satisfies this)
   --
   --  **Postconditions:**
   --    - Is_Valid (Registry)
   --    - Length (Registry) grows by one on success and is unchanged on failure
   --
   --  @param Registry The registry receiving the backend.
   --  @param Backend  The caller-owned backend to append.
   --  @param Result   Output: success, or failure naming the collision.
   --  @relation(FUNC-SHELL-009)
   procedure Register
     (Registry : in out Shell_Backend_Registry; Backend : Shell_Backend_Access; Result : out Result_Type)
   with
     Pre  => Is_Valid (Registry) and then Length (Registry) <= Max_Registered_Backends and then not Result'Constrained,
     Post =>
       Is_Valid (Registry)
       and then (if Result.Is_Ok
                 then Length (Registry) = Length (Registry)'Old + 1
                 else Length (Registry) = Length (Registry)'Old);

   ---------------------------------------------------------------------------
   --  Lookup and Listing
   ---------------------------------------------------------------------------

   --  Find the first backend whose canonical name or aliases match Name
   --  case-insensitively; Backend is null when no registered backend matches.
   --  Total: an unknown name is not an error.
   --
   --  **Preconditions:**
   --    - Is_Valid (Registry)
   --
   --  @param Registry The registry to search.
   --  @param Name     The candidate shell name.
   --  @param Backend  Output: the matching backend, or null.
   --  @relation(FUNC-SHELL-009)
   procedure Find
     (Registry : Shell_Backend_Registry; Name : Aclida.UTF_8.UTF_8_String; Backend : out Nullable_Shell_Backend_Access)
   with Pre => Is_Valid (Registry);

   --  Return the number of registered backends.
   --
   --  @param Registry The registry to measure.
   --  @return The registration count.
   --  @relation(FUNC-SHELL-009)
   function Length (Registry : Shell_Backend_Registry) return Natural
   with Global => null;

   --  Return the Index-th registered backend, in registration order (1-based).
   --
   --  **Preconditions:**
   --    - Is_Valid (Registry)
   --    - Index <= Length (Registry)
   --
   --  @param Registry The registry to index.
   --  @param Index    The 1-based registration position.
   --  @return The backend registered at Index.
   --  @relation(FUNC-SHELL-009)
   function Element (Registry : Shell_Backend_Registry; Index : Positive) return Shell_Backend_Access
   with Pre => Is_Valid (Registry) and then Index <= Length (Registry);

   ---------------------------------------------------------------------------
   --  Registry-Aware Selector
   ---------------------------------------------------------------------------

   --  Create the argument entity for the `completion <shell>` positional.
   --
   --  The returned argument accepts every registered backend's canonical name
   --  and aliases, case-insensitively, driven by Registry; it derives its
   --  allowed-values listing, its per-value descriptions and its IR
   --  acceptedValues from the registry, and rejects an unknown value at parse
   --  time with the existing invalid-value diagnostic whose supported listing
   --  is registry-derived.  The registry access is non-owning and must outlive
   --  the argument (ADR-0015).
   --
   --  Rejection is non-raising (A68): the selector overrides
   --  Aclida.CLI.Arguments.Rejection_Message, returning the registry-derived
   --  invalid-value message for an unknown name and Empty_String otherwise;
   --  the parser consults that query before Add_Value_From_String, which the
   --  selector implements as a total operation (it stores accepted values
   --  and never raises).
   --
   --  @param Registry    Non-owning handle to the registry to consult.
   --  @param Name        The argument's long name.
   --  @param Description The argument's description.
   --  @param Arity_In    The argument's arity.
   --  @return The registry-aware argument entity.
   --  @relation(FUNC-SHELL-009)
   function Create_Selector
     (Registry    : not null Shell_Backend_Registry_Access;
      Name        : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String;
      Arity_In    : Aclida.CLI.Arity.Arity) return Aclida.CLI.Arguments.Argument_Access
   with SPARK_Mode => Off;

private

   --  Wrapper record required: access-to-class-wide types lack a visible "="
   --  for generic matching (the Value_Provider_Handle rationale).  Nullable
   --  because SPARK formal vectors default-initialize elements; the
   --  registration API stores only non-null Shell_Backend_Access values here.
   --  The explicit SPARK-visible "=" below is what makes the formal vector
   --  legal over this element type.
   type Shell_Backend_Handle is record
      Ptr  : Nullable_Shell_Backend_Access;
      --  1-based registration slot of the handle in its registry.
      Slot : Positive;
   end record;

   --  Two handles are equal when they hold the same slot: an equivalence
   --  relation the provers see through (comparing the access values would
   --  not be SPARK).
   overriding
   function "=" (Left, Right : Shell_Backend_Handle) return Boolean
   is (Left.Slot = Right.Slot);

   package Shell_Backend_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Shell_Backend_Handle);

   type Shell_Backend_Registry is record
      Backends : Shell_Backend_Vectors.Vector;
   end record;

   function Is_Valid (Registry : Shell_Backend_Registry) return Boolean
   is (for all Index in
         Shell_Backend_Vectors.First_Index (Registry.Backends)
         .. Shell_Backend_Vectors.Last_Index (Registry.Backends) =>
         Shell_Backend_Vectors.Element (Registry.Backends, Index).Ptr /= null);

end Aclida.CLI.Completion.Shells.Registry;
