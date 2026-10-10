-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Test_Seam - Internal counters and layout fixture (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Body of the test-project seam.  It owns the heap layout fixture the
--  layout tests build by hand (the Definition_List type is private since
--  ADR-0036) and exposes the live counters.

with Ada.Unchecked_Deallocation;
with Aclida.CLI.Help.List_Layout;

package body Aclida.CLI.Help.Test_Seam
  with SPARK_Mode => Off
is

   type List_Access is access Definition_List;
   procedure Free_List is new Ada.Unchecked_Deallocation (Definition_List, List_Access);

   Fixture : List_Access := null;

   function Live_Document_Count return Natural is
   begin
      return Aclida.CLI.Help.Live_Help_Documents;
   end Live_Document_Count;

   function Live_Merged_List_Count return Natural is
   begin
      return Aclida.CLI.Help.Live_Merged_Lists;
   end Live_Merged_List_Count;

   procedure Reset_Layout_Fixture is
   begin
      if Fixture = null then
         Fixture := new Definition_List (Max_Entries_Per_Section);
      else
         Definition_Vectors.Clear (Fixture.all);
      end if;
   end Reset_Layout_Fixture;

   function Layout_Fixture_Count return Natural is
   begin
      if Fixture = null then
         return 0;
      end if;
      return Natural (Definition_Vectors.Length (Fixture.all));
   end Layout_Fixture_Count;

   procedure Append_Layout_Entry (Item : Aclida.CLI.Help.Definition_Entry) is
   begin
      Definition_Vectors.Append (Fixture.all, Item);
   end Append_Layout_Entry;

   function Measure_Layout_Fixture (Width : Positive) return Natural is
   begin
      return Aclida.CLI.Help.List_Layout.Measure_Definition_Width (Fixture.all, Width);
   end Measure_Layout_Fixture;

   function Render_Layout_Fixture (Left_Width : Natural; Total_Width : Positive; Indent : Natural := 2)
      return String_Type
   is
   begin
      return Aclida.CLI.Help.List_Layout.Render_Definition_List (Fixture.all, Left_Width, Total_Width, Indent);
   end Render_Layout_Fixture;

end Aclida.CLI.Help.Test_Seam;
