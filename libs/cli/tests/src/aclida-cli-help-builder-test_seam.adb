-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Builder.Test_Seam - Internal overflow-routing test seam
--  (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Body of the builder routing seam.  It owns a heap Group_List (private
--  since ADR-0036) and forwards Route_Entry to the builder's private
--  Append_Group_Entry.

with Ada.Unchecked_Deallocation;

package body Aclida.CLI.Help.Builder.Test_Seam
  with SPARK_Mode => Off
is

   type Groups_Access is access Group_List;
   procedure Free_Groups is new Ada.Unchecked_Deallocation (Group_List, Groups_Access);

   Fixture : Groups_Access := null;

   procedure Reset_Routing_Fixture is
   begin
      if Fixture = null then
         Fixture := new Group_List (Max_Groups_Per_Section);
      else
         Group_Vectors.Clear (Fixture.all);
      end if;
   end Reset_Routing_Fixture;

   procedure Route_Entry
     (Title       : String_Type;
      Description : String_Type;
      Priority    : Integer;
      Def_Entry   : Aclida.CLI.Help.Definition_Entry;
      Limit       : Positive)
   is
   begin
      Aclida.CLI.Help.Builder.Append_Group_Entry (Fixture.all, Title, Description, Priority, Def_Entry, Limit);
   end Route_Entry;

   function Routed_Group_Count return Natural is
   begin
      if Fixture = null then
         return 0;
      end if;
      return Natural (Group_Vectors.Length (Fixture.all));
   end Routed_Group_Count;

   function Routed_Group_At (Group : Positive) return Routed_Group is
      Grp : constant not null access constant Section_Group :=
        Group_Vectors.Constant_Reference (Fixture.all, Group);
   begin
      return
        (Title          => Grp.Title,
         Entry_Count    => Natural (Definition_Vectors.Length (Grp.Entries)),
         Overflow_Count => Grp.Overflow_Count,
         Is_Overflow    => Grp.Is_Overflow);
   end Routed_Group_At;

   function Routed_Entry_At (Group : Positive; Position : Positive) return Aclida.CLI.Help.Definition_Entry is
      Grp : constant not null access constant Section_Group :=
        Group_Vectors.Constant_Reference (Fixture.all, Group);
   begin
      return Definition_Vectors.Element (Grp.Entries, Position);
   end Routed_Entry_At;

   function Live_Builder_Allocation_Count return Natural is
   begin
      return Aclida.CLI.Help.Builder.Live_Builder_Allocations;
   end Live_Builder_Allocation_Count;

end Aclida.CLI.Help.Builder.Test_Seam;
