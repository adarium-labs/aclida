-------------------------------------------------------------------------------
--  String_Regex_Negative_Matches_Regex - Must NOT compile (A27)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Application-style negative probe: only the shipped aclida_cli library is
--  `with`ed, then the string Constraint_Builder is asked for a `Matches_Regex`
--  operation.  FUNC-CS-006 forbids a built-in regex operation, so the
--  compiler must reject the selector (llr_10_constrained_strings.6).

with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Validation.Condition_Interface;
with String_Types; use String_Types;

procedure String_Regex_Negative_Matches_Regex is
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;
   Opt  : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("format"));
   Cond : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
     String_Args.Constraints (Opt).Matches_Regex (To_String_Type ("^[a-z]+$"));
   pragma Unreferenced (Cond);
begin
   --@covers llr_10_constrained_strings.6
   null;
end String_Regex_Negative_Matches_Regex;
