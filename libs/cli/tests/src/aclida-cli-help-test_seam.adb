-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Test_Seam - Internal full-IR view for the test suite
--  (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Help.Test_Seam
  with SPARK_Mode => Off
is

   function Section_Count (Document : Aclida.CLI.Help.Help_Document) return Natural is
   begin
      return Natural (Aclida.CLI.Help.Section_Vectors.Length (Document.IR.all.Sections));
   end Section_Count;

   function Section_Reference
     (Document : Aclida.CLI.Help.Help_Document; Index : Positive) return Help_Section_Access
   is
   begin
      return Aclida.CLI.Help.Section_Vectors.Constant_Reference (Document.IR.all.Sections, Index);
   end Section_Reference;

   function Width (Document : Aclida.CLI.Help.Help_Document) return Positive is
   begin
      return Document.IR.Width;
   end Width;

   function App_Name (Document : Aclida.CLI.Help.Help_Document) return String_Type is
   begin
      return Document.IR.App_Name;
   end App_Name;

   function Live_Document_Count return Natural is
   begin
      return Aclida.CLI.Help.Live_Help_Documents;
   end Live_Document_Count;

   function Live_Merged_List_Count return Natural is
   begin
      return Aclida.CLI.Help.Live_Merged_Lists;
   end Live_Merged_List_Count;

end Aclida.CLI.Help.Test_Seam;
