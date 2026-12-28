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
--  The name being looked up is UTF-8 text (argv or completion word), compared with the declared
--  names and aliases under the simple lower case folding.

with Aclida.UTF_8;
with Aclida.CLI.Command;

private package Aclida.CLI.Command_Lookup
  with SPARK_Mode => On
is

   --  True when the declared UTF-8 name equals Name, ignoring case (the simple lower case folding).
   function Same_Name (Declared : Aclida.UTF_8.UTF_8_String; Name : Aclida.UTF_8.UTF_8_String) return Boolean;

   --  Sub-command of Parent_Id whose primary name or one of whose aliases matches Name
   --  (case-insensitively), the first in declaration order; No_Command when none does.
   function Find_Subcommand_Text
     (Registry  : Aclida.CLI.Command.Command_Registry;
      Parent_Id : Aclida.CLI.Command.Command_Id;
      Name      : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Command.Command_Id_Extended;

end Aclida.CLI.Command_Lookup;
