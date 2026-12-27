-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Test_Seam - Internal counters and layout fixture (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Body of the test-project seam.  It owns the heap layout fixture the
--  layout tests build by hand (the Definition_List type is private since
--  ADR-0036) and exposes the live counters.

with Aclida.CLI.Help.List_Layout;
with Termicap.Capabilities;
with Termicap.Color;

package body Aclida.CLI.Help.Test_Seam
  with SPARK_Mode => Off
is

   type List_Access is access Definition_List;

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

   --  Plain capabilities (colour disabled) for the layout fixture.
   function Plain_Caps return Termicap.Capabilities.Terminal_Capabilities is
      Live : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      return
        Termicap.Capabilities.Assemble
          (TTY_Stdin  => Live.TTY_Stdin,
           TTY_Stdout => Live.TTY_Stdout,
           TTY_Stderr => Live.TTY_Stderr,
           Color      => Termicap.Color.None,
           Size       => Live.Size,
           Unicode    => Live.Unicode,
           Identity   => Live.Identity,
           DA1        => Live.DA1,
           Hyperlinks => Live.Hyperlinks);
   end Plain_Caps;

   function Measure_Layout_Fixture
     (Width       : Positive;
      Cap_Percent : Aclida.CLI.Help.Help_Cap_Percent := Aclida.Defaults.Default_Left_Column_Cap_Percent) return Natural
   is
   begin
      return Aclida.CLI.Help.List_Layout.Measure_Definition_Width (Fixture.all, Width, Cap_Percent);
   end Measure_Layout_Fixture;

   function Render_Layout_Fixture
     (Left_Width  : Natural;
      Total_Width : Positive;
      Layout      : Aclida.CLI.Help.Help_Layout := Aclida.CLI.Help.Default_Help_Layout) return Aclida.UTF_8.UTF_8_String
   is
   begin
      return
        ((Aclida.CLI.Help.List_Layout.Render_Definition_List
            (Fixture.all,
             Left_Width,
             Total_Width,
             (Layout => Layout, Styles => Aclida.CLI.Help.Default_Help_Styles, Caps => Plain_Caps),
             Layout.Indent)));
   end Render_Layout_Fixture;

   function Make_Annotation (Kind : Annotation_Kind; Value : Aclida.UTF_8.UTF_8_String) return Annotation is
   begin
      return Aclida.CLI.Help.Make_Annotation (Kind, Value);
   end Make_Annotation;

   function Make_Env_Annotation
     (Env_Name : Aclida.UTF_8.UTF_8_String; Is_Sensitive, Allow_Empty : Boolean; Hide_Name : Boolean := False)
      return Annotation is
   begin
      return Aclida.CLI.Help.Make_Env_Annotation (Env_Name, Is_Sensitive, Allow_Empty, Hide_Name);
   end Make_Env_Annotation;

   function Make_Definition_Entry
     (Left_Column : Aclida.UTF_8.UTF_8_String; Right_Column : Aclida.UTF_8.UTF_8_String) return Definition_Entry is
   begin
      return Aclida.CLI.Help.Make_Definition_Entry (Left_Column, Right_Column);
   end Make_Definition_Entry;

end Aclida.CLI.Help.Test_Seam;
