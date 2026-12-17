-------------------------------------------------------------------------------
--  Aclida.CLI.Command_Lookup - Byte-Level Command Name Lookup (Specification)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Private child of Aclida.CLI shared by Aclida.CLI.Command, Aclida.CLI.Completion.Engine
--  and Aclida.CLI.Commands.Root_Command, so that every sub-command lookup walks the tree
--  in the same order and compares names in the same way.
--
--  The name being looked up stays a String_Type (argv or completion word): it is never
--  converted here.  Declared names and aliases are stored as UTF-8 and converted to
--  String_Type (the safe direction) only for the comparison.

with String_Types;
with Aclida.UTF_8;
with Aclida.CLI.Command;

private package Aclida.CLI.Command_Lookup
  with SPARK_Mode => On
is

   --  True when the declared UTF-8 name equals Name, ignoring case (the String_Type
   --  case folding of the Command module, unchanged).
   function Same_Name (Declared : Aclida.UTF_8.UTF_8_String; Name : String_Types.String_Type) return Boolean;

   --  Sub-command of Parent_Id whose primary name or one of whose aliases matches Name
   --  (case-insensitively), the first in declaration order; No_Command when none does.
   function Find_Subcommand_Text
     (Registry  : Aclida.CLI.Command.Command_Registry;
      Parent_Id : Aclida.CLI.Command.Command_Id;
      Name      : String_Types.String_Type) return Aclida.CLI.Command.Command_Id_Extended;

end Aclida.CLI.Command_Lookup;
