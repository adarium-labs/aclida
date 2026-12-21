-------------------------------------------------------------------------------
--  Aclida.CLI.Metadata_Table_Test_Seam - Test seam of the metadata table (U5b)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test-project-only access to the private Aclida.CLI.Metadata_Table. This
--  child of Aclida.CLI exists only in the test tree: the library does not ship
--  it. The table type is private, so the seam performs one Set on a fresh table
--  and returns the value read back for Probe_Key.

package Aclida.CLI.Metadata_Table_Test_Seam is

   --  Aclida.CLI.Metadata_Table.Set (Key, Value) on an empty table, then
   --  Value_Of (Probe_Key), on 1-based Strings.
   function Value_After_Set (Key : String; Value : String; Probe_Key : String) return String;

end Aclida.CLI.Metadata_Table_Test_Seam;
