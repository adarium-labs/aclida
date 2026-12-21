-------------------------------------------------------------------------------
--  Aclida.CLI.Metadata_Table_Test_Seam - Test seam of the metadata table (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Metadata_Table;
with Aclida.UTF_8;

package body Aclida.CLI.Metadata_Table_Test_Seam is

   function Value_After_Set (Key : String; Value : String; Probe_Key : String) return String is
      Key_Text   : constant Aclida.UTF_8.UTF_8_String := Key;
      Value_Text : constant Aclida.UTF_8.UTF_8_String := Value;
      Probe_Text : constant Aclida.UTF_8.UTF_8_String := Probe_Key;
      Table      : Aclida.CLI.Metadata_Table.Table := Aclida.CLI.Metadata_Table.Empty;
   begin
      Aclida.CLI.Metadata_Table.Set (Table, Key_Text, Value_Text);
      return Aclida.CLI.Metadata_Table.Value_Of (Table, Probe_Text);
   end Value_After_Set;

end Aclida.CLI.Metadata_Table_Test_Seam;
