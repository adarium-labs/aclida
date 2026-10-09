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

   function Sections (Document : Aclida.CLI.Help.Help_Document) return Section_Vector_Access is
   begin
      return Document.IR.all.Sections'Access;
   end Sections;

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

end Aclida.CLI.Help.Test_Seam;
