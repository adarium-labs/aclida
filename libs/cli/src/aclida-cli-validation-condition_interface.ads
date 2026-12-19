-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Condition_Interface - Abstract Constraint Conditions
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Validation.Condition_Interface
--
--  Purpose: Defines the abstract interface for constraint condition evaluation
--
--  Responsibilities:
--    * Provide polymorphic evaluation interface for conditions
--    * Enable string representation for error messages
--    * Support logical composition (And/Or/Not)
--
--  Design Notes:
--    This interface enables the type-safe constraint system by allowing
--    different condition implementations (typed comparisons, presence checks,
--    logical operators) to be stored and evaluated polymorphically.
--
--    Conditions are evaluated in the context of parsed command-line arguments,
--    using callback functions operating on captured Argument_Access handles
--    rather than by-name argument lookups (per ADR-0015).
--
--  Requirements Coverage:
--    - FUNC-VCAR-001: Argument-reference callback contract @relation(FUNC-VCAR-001)
--    - FUNC-VCAR-002: Flag-specific presence callback (satisfied via dispatching Is_Set) @relation(FUNC-VCAR-002)
--    - FUNC-VCAR-007: Removal of by-name callback access types @relation(FUNC-VCAR-007)
--
--  External Effects: None (evaluation delegates to provided callbacks)
--  Thread Safety: Thread-safe (interface only, implementations vary)
--  SPARK Status: N/A

with Ada.Containers.Vectors;

with Aclida.CLI.Arguments;
with Aclida.CLI.Validation.Descriptions;
with Aclida.UTF_8;

package Aclida.CLI.Validation.Condition_Interface is

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;

   --  The structural description of a condition (see Descriptions).
   subtype Description is Aclida.CLI.Validation.Descriptions.Description;

   ---------------------------------------------------------------------------
   --  Evaluation Context Functions
   ---------------------------------------------------------------------------

   --  Checks whether a registered argument was provided by the user.
   --
   --  Uses the captured handle established at rule-construction time.
   --  A single Argument_Access covers both options and flags: dispatching
   --  Is_Set on the underlying Abstract_Argument yields the correct presence
   --  answer for each concrete type (FUNC-VCAR-002).
   --
   --  @param Argument_Ref Captured handle obtained at registration time.
   --                       Must not be null.
   --  @return True if the argument was provided by the user
   --  @relation(FUNC-VCAR-001)
   type Argument_Present_Function is access function (Argument_Ref : Argument_Access) return Boolean;

   --  Retrieves the parsed value of a registered argument as UTF-8 text.
   --
   --  Returns the empty text when the argument was not provided.
   --
   --  @param Argument_Ref Captured handle obtained at registration time.
   --                       Must not be null.
   --  @return The argument value as UTF_8_String, or the empty text if absent
   --  @relation(FUNC-VCAR-001)
   type Argument_Value_Function is access function (Argument_Ref : Argument_Access) return Aclida.UTF_8.UTF_8_String;

   --  Reports whether the value of a registered argument present on the
   --  command line failed conversion to its declared type during this run.
   --  A value-dependent leaf that reads such an argument cannot be decided
   --  soundly: its evaluation outcome is Unknown (Track 2 A14).
   --
   --  @param Argument_Ref Captured handle obtained at registration time.
   --                       Must not be null.
   --  @return True when the argument was on the command line but its value
   --          could not be converted
   type Argument_Conversion_Failed_Function is access function (Argument_Ref : Argument_Access) return Boolean;

   ---------------------------------------------------------------------------
   --  Abstract Condition Interface
   ---------------------------------------------------------------------------

   --  Abstract interface for evaluating constraint conditions.
   --
   --  All condition types (typed comparisons, presence checks, logical
   --  operators) must implement this interface to participate in the
   --  constraint evaluation system.
   --
   --  **Usage Example:**
   --
   --     Condition : Condition_Interface_Ref := Make_Less_Than_Condition(...);
   --     Result    : Boolean := Evaluate(Condition.all, Is_Present'Access, Get_Value'Access);
   --
   --  This is an abstract tagged type (not an Ada interface) so that the
   --  obsolescent intermediate primitives below can carry neutral defaults:
   --  an Ada interface function primitive must be abstract, which would force
   --  every application type to implement primitives the framework never calls.
   type Condition_Interface is abstract tagged null record;

   --  Pointer to condition interface for polymorphic storage
   type Condition_Interface_Ref is access all Condition_Interface'Class;

   --  Evaluates the condition against the current argument state.
   --
   --  This is the core evaluation function that determines whether the
   --  condition is satisfied given the current parsed arguments.
   --
   --  @param Self The condition instance
   --  @param Is_Present Callback to check argument presence
   --  @param Get_Value Callback to retrieve argument values
   --  @return True if the condition is satisfied, False otherwise
   function Evaluate
     (Self       : Condition_Interface;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function := null) return Boolean
   is abstract;

   --  The three-valued result of a condition evaluation (Track 2 A14).
   --
   --    Condition_False   the condition is definitely not satisfied;
   --    Condition_True    the condition is definitely satisfied;
   --    Condition_Unknown the condition depends on a value that could not
   --                      be converted, so neither answer is sound.
   --
   --  Only value-dependent leaves (typed comparisons and ranges) ever return
   --  Unknown, and only when the argument they read failed conversion;
   --  presence-only leaves never read a value.  The combinators propagate it
   --  with short-circuit (Kleene) semantics:
   --
   --    not Unknown            = Unknown
   --    True  and then Unknown = Unknown      Unknown and then True  = Unknown
   --    False and then Unknown = False        Unknown and then False = False
   --    True  or else  Unknown = True         Unknown or else  True  = True
   --    False or else  Unknown = Unknown      Unknown or else  False = Unknown
   --    Unknown and then Unknown = Unknown    Unknown or else  Unknown = Unknown
   --
   --  A branch that is not evaluated (``and then`` after False, ``or else``
   --  after True) contributes nothing, so a short-circuited branch naming an
   --  unusable value does not make the outcome Unknown.
   type Condition_Outcome is (Condition_False, Condition_True, Condition_Unknown);

   --  Evaluates the condition to its three-valued outcome.
   --
   --  The default implementation maps the boolean Evaluate result to
   --  Condition_True / Condition_False, so an application-defined condition
   --  that overrides only Evaluate keeps working; a condition that reads a
   --  value must override this primitive to report Unknown (tracked via
   --  Conversion_Failed) when that value is unusable.
   --
   --  @param Self The condition instance
   --  @param Is_Present Callback to check argument presence
   --  @param Get_Value Callback to retrieve argument values
   --  @param Conversion_Failed Callback to check whether a value failed
   --         conversion; null means "never failed"
   --  @return The three-valued outcome
   function Evaluate_Outcome
     (Self              : Condition_Interface;
      Is_Present        : not null Argument_Present_Function;
      Get_Value         : Argument_Value_Function := null;
      Conversion_Failed : Argument_Conversion_Failed_Function := null) return Condition_Outcome;

   --  Generates a human-readable description of the condition.
   --
   --  Used for error message generation and debugging. Should describe
   --  what the condition checks in plain English.
   --
   --  **Example outputs:**
   --    - "option --age is less than 18"
   --    - "option --login-method equals 'basic'"
   --    - "(option --verbose is present) and (option --quiet is present)"
   --
   --  @param Self The condition instance
   --  @return Human-readable condition description
   function To_String (Self : Condition_Interface) return Aclida.UTF_8.UTF_8_String is abstract;

   --  Returns the primary option name this condition checks.
   --
   --  OBSOLESCENT: its only remaining consumer is
   --  `Concrete_Conditions.Rule_Text`, which uses it to elide the redundant
   --  presence half of a value condition ("present P and value V" becomes just
   --  "value V"; root_command's constraint diagnostics, ADR-0030, ADR-0033).
   --  Diagnostics otherwise go through Describe / Collect_Involved, and no
   --  framework code calls it directly.  The default returns `To_String (Self)`
   --  so an application-defined condition that does not override it still
   --  contributes its description, not the empty string, to that elision
   --  check.  Existing concrete overrides keep dispatching.
   --
   --  @param Self The condition instance
   --  @return The primary option name, or the condition's To_String
   function Get_Primary_Option_Name (Self : Condition_Interface) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Involved Arguments (ADR-0030, FUNC-DIAG-007)
   ---------------------------------------------------------------------------

   --  Why an argument takes part in a failed rule.
   type Involvement_Role is
     (Role_Present,    --  present, it makes the condition true
      Role_Value,      --  its value makes the condition true
      Role_Missing,    --  the effect requires it and it is absent
      Role_Missing_Any, --  the effect requires one of a set, and none is present
      Role_Forbidden,  --  the effect forbids it and it is present
      Role_Absent);    --  the condition is true (or false) because it is absent

   type Involvement is record
      Arg  : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Role : Involvement_Role := Role_Present;
   end record;

   --  The arguments that a failed rule involves, in order of first
   --  appearance.  The storage is private and has no capacity: every
   --  involvement is kept (D-m).
   type Involvement_List is private;

   --  Number of involvements in List.
   function Length (List : Involvement_List) return Natural;

   --  The Index-th involvement of List (1 is the first appended).
   function Element (List : Involvement_List; Index : Positive) return Involvement
   with Pre => Index in 1 .. Length (List);

   --  Append Arg with Role, unless List already holds that argument with
   --  that role.
   procedure Add (List : in out Involvement_List; Arg : Argument_Access; Role : Involvement_Role);

   --  Add to Into the arguments that make this condition true (a present
   --  argument, an argument whose value matches).  The default adds
   --  nothing, so application-defined conditions compile unchanged; the
   --  diagnostic then has no span for them.
   --  @relation(FUNC-DIAG-007)
   procedure Collect_Involved
     (Self       : Condition_Interface;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function;
      Into       : in out Involvement_List)
   is null;

   --  Explains Self in one pass: evaluates it once (as Evaluate_Outcome) and
   --  appends to Into the witnesses of the outcome it obtains.  The default
   --  dispatches Evaluate_Outcome, then calls Collect_Involved only when the
   --  outcome is Condition_True; it names nothing for a false or unknown
   --  outcome.  Library conditions override it to name the witnesses of
   --  their false outcome as well.  Returns that outcome.
   --  @relation(FUNC-DIAG-007)
   function Explain
     (Self              : Condition_Interface;
      Is_Present        : not null Argument_Present_Function;
      Get_Value         : Argument_Value_Function := null;
      Conversion_Failed : Argument_Conversion_Failed_Function := null;
      Into              : in out Involvement_List) return Condition_Outcome;

   ---------------------------------------------------------------------------
   --  Structural Description (ADR-0033 §9)
   ---------------------------------------------------------------------------

   --  Argument handles of an effect node (the closed description's sequence type).
   package Handle_Vectors renames Aclida.CLI.Validation.Descriptions.Handle_Vectors;

   --  Describe Self into Into, composing with the constructors of
   --  Descriptions (Present, Equal, Conjoin, Negate, ...).  An override
   --  describes the condition it is; it never evaluates it.  The default
   --  leaves Into as it is, which reads as Unknown.  Into is built afresh by
   --  Describe_Of, so an override may simply assign it.
   --  @relation(FUNC-VAL-014)
   procedure Describe (Self : Condition_Interface; Into : in out Aclida.CLI.Validation.Descriptions.Description)
   is null;

   --  The description of Condition (Unknown when it does not describe itself).
   --  @relation(FUNC-VAL-014)
   function Describe_Of (Condition : Condition_Interface'Class) return Aclida.CLI.Validation.Descriptions.Description;

   --  Describe_Of for a reference; a null reference is Unknown.
   function Describe_Ref (Condition : Condition_Interface_Ref) return Aclida.CLI.Validation.Descriptions.Description;

private

   --  Unbounded storage, hidden (D-m).  Ada.Containers.Vectors rather than the
   --  SPARK formal container: this unit is not in SPARK (SPARK Status: N/A),
   --  and the formal instance is checked by GNATprove whatever the unit's
   --  mode, which reports errors on the access-typed Arg of Involvement
   --  (lesson in .opencode/ada-lessons-learned.md).
   package Involvement_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Involvement);

   type Involvement_List is record
      Items : Involvement_Vectors.Vector;  --  empty by default, no capacity
   end record;

end Aclida.CLI.Validation.Condition_Interface;
