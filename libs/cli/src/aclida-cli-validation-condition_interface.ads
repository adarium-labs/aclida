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

with Ada.Containers.Indefinite_Vectors;
with Ada.Containers.Vectors;

with Aclida.CLI.Arguments;

package Aclida.CLI.Validation.Condition_Interface is

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;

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

   --  Retrieves the parsed value of a registered argument as a String_Type.
   --
   --  Returns Empty_String when the argument was not provided.
   --
   --  @param Argument_Ref Captured handle obtained at registration time.
   --                       Must not be null.
   --  @return The argument value as String_Type, or Empty_String if absent
   --  @relation(FUNC-VCAR-001)
   type Argument_Value_Function is access function (Argument_Ref : Argument_Access) return String_Type;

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
   function To_String (Self : Condition_Interface) return String_Type is abstract;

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
   function Get_Primary_Option_Name (Self : Condition_Interface) return String_Type;

   ---------------------------------------------------------------------------
   --  Involved Arguments (ADR-0030, FUNC-DIAG-007)
   ---------------------------------------------------------------------------

   --  Why an argument takes part in a failed rule.
   type Involvement_Role is
     (Role_Present,    --  present, it makes the condition true
      Role_Value,      --  its value makes the condition true
      Role_Missing,    --  the effect requires it and it is absent
      Role_Missing_Any, --  the effect requires one of a set, and none is present
      Role_Forbidden); --  the effect forbids it and it is present

   type Involvement is record
      Arg  : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Role : Involvement_Role := Role_Present;
   end record;

   MAX_INVOLVED : constant := 16;

   type Involvement_Array is array (1 .. MAX_INVOLVED) of Involvement;

   --  The arguments that a failed rule involves, in declaration order.
   type Involvement_List is record
      Items : Involvement_Array;
      Count : Natural := 0;
   end record;

   --  Append Arg with Role (ignored beyond MAX_INVOLVED or when already in
   --  the list with that role).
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

   ---------------------------------------------------------------------------
   --  Structural Description (ADR-0033 §9)
   ---------------------------------------------------------------------------

   --  The operator of one node of a described condition or effect tree.
   --  Conditions: Op_Present .. Op_Without_Chars; effects: Op_Must_Have ..
   --  Op_Exactly_One (Op_And / Op_Or serve both trees).  Op_Unknown stands
   --  for a condition or effect that does not describe itself (an
   --  application-defined type keeping the null Describe).
   type Rule_Op is
     (Op_Unknown,
      --  Conditions
      Op_Present,          --  Args (1) is present
      Op_Absent,           --  Args (1) is absent
      Op_And,              --  Children (1) and Children (2)
      Op_Or,               --  Children (1) or Children (2)
      Op_Not,              --  not Children (1)
      Op_Always,
      Op_Never,
      Op_Eq,               --  value of Args (1) = Values (1)
      Op_Ne,               --  value of Args (1) /= Values (1)
      Op_Lt,               --  value of Args (1) < Values (1)
      Op_Le,               --  value of Args (1) <= Values (1)
      Op_Gt,               --  value of Args (1) > Values (1)
      Op_Ge,               --  value of Args (1) >= Values (1)
      Op_In_Range,         --  Values (1) <= value of Args (1) <= Values (2)
      Op_One_Of,           --  value of Args (1) is one of Values
      Op_Not_One_Of,       --  value of Args (1) is none of Values
      Op_Length_Lt,        --  length of the value of Args (1) < Values (1)
      Op_Length_Le,
      Op_Length_Gt,
      Op_Length_Ge,
      Op_Length_In_Range,  --  Values (1) <= length <= Values (2)
      Op_Starts_With,      --  value of Args (1) starts with Values (1)
      Op_Ends_With,        --  value of Args (1) ends with Values (1)
      Op_Contains,         --  value of Args (1) contains Values (1)
      Op_Only_Chars,       --  every character of the value is in Values (1)
      Op_Without_Chars,    --  no character of the value is in Values (1)
      --  Effects
      Op_Must_Have,        --  every one of Args must be present
      Op_Must_Have_One,    --  at least one of Args must be present
      Op_Must_Not_Have,    --  none of Args may be present
      Op_Exactly_One,      --  exactly one of Args must be present
      Op_Fail);            --  unconditional failure (Message: its custom text)

   --  Argument handles referenced by a node, in declaration order.
   package Handle_Vectors is new
     Ada.Containers.Indefinite_Vectors
       (Index_Type   => Positive,
        Element_Type => Argument_Access,
        "="          => Aclida.CLI.Arguments."=");

   --  Value images referenced by a node (the generic's Image formal for
   --  typed values, decimal digits for lengths, the text for strings).
   package Image_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => String_Type);

   --  Indices of child nodes in the enclosing Rule_Node_Vectors.Vector.
   package Index_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Positive);

   --  One node of a described tree.  Children always precede their parent
   --  in the flat list (post-order), so the root of a tree is the last node
   --  appended for it.
   type Rule_Node is record
      Op       : Rule_Op := Op_Unknown;
      Args     : Handle_Vectors.Vector := Handle_Vectors.Empty_Vector;
      Values   : Image_Vectors.Vector := Image_Vectors.Empty_Vector;
      Children : Index_Vectors.Vector := Index_Vectors.Empty_Vector;
      Message  : String_Type := Empty_String;
   end record;

   package Rule_Node_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Rule_Node);

   subtype Rule_Node_List is Rule_Node_Vectors.Vector;

   --  Append to Into the nodes describing this condition, children first;
   --  the node of Self is the last one appended.  The default appends
   --  nothing (application-defined conditions compile unchanged);
   --  Describe_Into then records an Op_Unknown node.  No evaluation.
   --  @relation(FUNC-VAL-014)
   procedure Describe (Self : Condition_Interface; Into : in out Rule_Node_List) is null;

   --  Describe Condition into Into and return the index of its root node
   --  (an Op_Unknown node when Condition does not describe itself).
   procedure Describe_Into (Condition : Condition_Interface'Class; Into : in out Rule_Node_List; Root : out Positive);

   --  Describe_Into for a reference; a null reference yields an Op_Unknown
   --  node.
   procedure Describe_Ref (Condition : Condition_Interface_Ref; Into : in out Rule_Node_List; Root : out Positive);

   --  Append a leaf node (Op on Arg, with up to two value images) and return
   --  its index.  Shared by the concrete conditions and effects.
   procedure Append_Leaf
     (Into  : in out Rule_Node_List;
      Op    : Rule_Op;
      Arg   : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Value : String_Type := Empty_String;
      Upper : String_Type := Empty_String;
      Count : Natural := 0);

   --  Append a node with the given children (1 or 2 indices) and no
   --  argument.
   procedure Append_Composite (Into : in out Rule_Node_List; Op : Rule_Op; Left : Positive; Right : Natural := 0);

end Aclida.CLI.Validation.Condition_Interface;
