-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Builder.Test_Seam - Internal overflow-routing test seam
--  (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Help.Builder.Test_Seam
  with SPARK_Mode => Off
is

   procedure Append_Group_Entry
     (Groups      : in out Aclida.CLI.Help.Group_List;
      Title       : String_Type;
      Description : String_Type;
      Priority    : Integer;
      Def_Entry   : Aclida.CLI.Help.Definition_Entry;
      Limit       : Positive)
   is
   begin
      Aclida.CLI.Help.Builder.Append_Group_Entry (Groups, Title, Description, Priority, Def_Entry, Limit);
   end Append_Group_Entry;

end Aclida.CLI.Help.Builder.Test_Seam;
