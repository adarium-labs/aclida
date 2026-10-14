-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Typed_Relationships - Typed Constraint Helpers
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Typed helper functions for common constraint patterns.
--
--  @description
--  This package provides ergonomic helpers for common constraint patterns:
--    - Mutually_Exclusive: At most one of the arguments can be present
--    - At_Least_One: At least one argument must be present
--    - Exactly_One: Exactly one argument must be present
--    - Co_Occurring: All or none must be present
--    - Requires: If source present, targets must be present
--    - Conflicts: Arguments cannot be used together
--
--  All helpers accept Argument_Access_Array (actual flag/option references)
--  and return Typed_Rule for use with Root.Add_Constraint.
--
--  Requirements Coverage:
--    - FUNC-VAL-003: Relationship validation (mutually exclusive, dependent,
--                    conflict, co-occurring, at-least-one requirements) @relation(FUNC-VAL-003)
--
--  Usage Example:
--  --------------
--     Root.Add_Constraint (App,
--       Mutually_Exclusive ([Verbose_Flag, Quiet_Flag]));
--
--     Root.Add_Constraint (App,
--       Requires (Compress_Flag, [Output_File_Flag]));

with Aclida.CLI.Arguments;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Validation.Concrete_Effects;

package Aclida.CLI.Validation.Typed_Relationships is

   package Args renames Aclida.CLI.Arguments;
   package Effects renames Aclida.CLI.Validation.Concrete_Effects;

   subtype Typed_Rule is Aclida.CLI.Validation.Typed_Rules.Typed_Rule;
   subtype Argument_Access is Args.Argument_Access;
   subtype Argument_Access_Array is Effects.Argument_Access_Array;

   ---------------------------------------------------------------------------
   --  Group Patterns
   ---------------------------------------------------------------------------

   --  Mutually_Exclusive: At most one of the arguments can be present.
   --
   --  **Example:**
   --     Root.Add_Constraint (App,
   --       Mutually_Exclusive ([Verbose_Flag, Quiet_Flag]));
   --
   --  @param Args Array of argument references (at most one allowed)
   --  @return A typed rule enforcing mutual exclusion
   function Mutually_Exclusive (Args : Argument_Access_Array) return Typed_Rule;

   --  At_Least_One: At least one of the arguments must be present.
   --
   --  **Example:**
   --     Root.Add_Constraint (App,
   --       At_Least_One ([From_File_Flag, From_Stdin_Flag]));
   --
   --  @param Args Array of argument references (at least one required)
   --  @return A typed rule enforcing at-least-one presence
   function At_Least_One (Args : Argument_Access_Array) return Typed_Rule;

   --  Exactly_One: Exactly one of the arguments must be present.
   --
   --  Fails like At_Least_One when none is present, and like
   --  Mutually_Exclusive (the present arguments cannot be used together)
   --  when more than one is.
   --
   --  **Example:**
   --     Root.Add_Constraint (App,
   --       Exactly_One ([Mode_A_Flag, Mode_B_Flag, Mode_C_Flag]));
   --
   --  @param Args Array of argument references (exactly one required)
   --  @return A typed rule enforcing exactly-one presence
   function Exactly_One (Args : Argument_Access_Array) return Typed_Rule;

   --  Co_Occurring: All or none of the arguments must be present.
   --
   --  **Example:**
   --     Root.Add_Constraint (App,
   --       Co_Occurring ([Encrypt_Flag, Sign_Flag]));
   --
   --  @param Args Array of argument references (all or none)
   --  @return A typed rule enforcing co-occurrence
   function Co_Occurring (Args : Argument_Access_Array) return Typed_Rule;

   ---------------------------------------------------------------------------
   --  Binary Dependencies
   ---------------------------------------------------------------------------

   --  Requires (single target): If source is present, target must be present.
   --
   --  **Example:**
   --     Root.Add_Constraint (App,
   --       Requires (Compress_Flag, Output_File_Flag));
   --
   --  @param Source The argument that triggers the requirement
   --  @param Target The argument that must be present
   --  @return A typed rule enforcing the dependency
   function Requires (Source : Argument_Access; Target : Argument_Access) return Typed_Rule;

   --  Requires (multiple targets): If source is present, all targets must be present.
   --
   --  **Example:**
   --     Root.Add_Constraint (App,
   --       Requires (SSL_Flag, [Cert_Flag, Key_Flag]));
   --
   --  @param Source The argument that triggers the requirement
   --  @param Targets Array of arguments that must be present
   --  @return A typed rule enforcing the dependencies
   function Requires (Source : Argument_Access; Targets : Argument_Access_Array) return Typed_Rule;

   --  Implies: Logical implication between two arguments.
   --
   --  Typed alias of the single-target Requires rule, named to mirror the
   --  "implies" constraint kind of the OpenCLI pivot proposal: when the
   --  source argument is present, the target argument must be present.
   --
   --  **Example:**
   --     Root.Add_Constraint (App, Implies (Debug_Flag, Verbose_Flag));
   --
   --  @param Source Argument whose presence triggers the requirement
   --  @param Target Argument that must be present when Source is present
   --  @return A typed rule enforcing the implication
   function Implies (Source : Argument_Access; Target : Argument_Access) return Typed_Rule;

   --  Conflicts: Two arguments cannot be used together (bidirectional).
   --
   --  **Example:**
   --     Root.Add_Constraint (App,
   --       Conflicts (Json_Flag, Xml_Flag));
   --
   --  @param Arg1 First conflicting argument
   --  @param Arg2 Second conflicting argument
   --  @return A typed rule enforcing the conflict
   function Conflicts (Arg1 : Argument_Access; Arg2 : Argument_Access) return Typed_Rule;

end Aclida.CLI.Validation.Typed_Relationships;
