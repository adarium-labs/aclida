-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Test_Seam - Internal counters and layout fixture for the tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Help.Test_Seam
--
--  Purpose:
--    Internal seam (same convention as Aclida.CLI.Help.Builder.Test_Seam):
--    it exposes the live-allocation counters and a seam-owned layout fixture
--    to the AUnit suite only.  Applications read a built document through the
--    public help query facade (llr_12_help.22-24), which replaced the old
--    by-reference section accessors (ADR-0036).
--
--  Responsibilities:
--    * Own a heap Definition_List the layout tests append entries to and hand
--      to Help.List_Layout's primitives (which take a private list type)
--    * Expose the live-document and live-merged-list counters so the release
--      tests can assert no object survives a raising section renderer
--
--  Design Notes:
--    This package is deliberately undocumented in the user guide, is not
--    re-exported publicly, and — since Track 2 / A23 (W2-RL3) — is compiled
--    by the TEST project (`libs/cli/tests/src`), not shipped in the library.
--    It is a child of Aclida.CLI.Help, so its BODY can see the package private
--    part (the private Definition_List); its visible part names only public
--    types (Definition_Entry, Aclida.UTF_8.UTF_8_String, Max_Entries_Per_Section).
--
--  External Effects: None
--  Thread Safety: Not applicable (test seam, single-threaded tests)
--  SPARK Status: Not applicable (test seam, SPARK_Mode => Off)
--
--  Requirements Coverage:
--    @relation(FUNC-HELP-001)

with Aclida.Defaults;

package Aclida.CLI.Help.Test_Seam
  with SPARK_Mode => Off
is

   --  Number of help IRs currently allocated but not freed.  The builder
   --  increments it, Help.Free decrements it.  A Root_Command.Generate_Help
   --  call, normal or raising, must leave it unchanged.
   function Live_Document_Count return Natural;

   --  Number of renderer merged definition lists currently allocated but not
   --  freed.  Help.Renderer increments it per entries section / group and
   --  decrements it when the temporary list is released.  A render, normal
   --  or raising, must leave it unchanged.
   function Live_Merged_List_Count return Natural;

   ---------------------------------------------------------------------------
   --  Layout fixture
   --
   --  A seam-owned heap Definition_List, so the layout tests can exercise
   --  Help.List_Layout.Measure_Definition_Width / Render_Definition_List over
   --  a list they build by hand without naming the now-private list type
   --  (ADR-0036, tech spec section 9.1).
   ---------------------------------------------------------------------------

   --  Empty the seam-owned list (allocating it on first use).
   procedure Reset_Layout_Fixture;

   --  Number of entries currently in the fixture.
   function Layout_Fixture_Count return Natural;

   --  Append an entry to the fixture.
   --
   --  @param Item The entry to append
   procedure Append_Layout_Entry (Item : Aclida.CLI.Help.Definition_Entry)
   with Pre => Layout_Fixture_Count < Aclida.CLI.Help.Max_Entries_Per_Section;

   --  Help.List_Layout.Measure_Definition_Width over the fixture.
   --
   --  @param Width       The target rendering width
   --  @param Cap_Percent The left-column cap, as a percent of Width
   --  @return The measured left-column width, at most Width
   function Measure_Layout_Fixture
     (Width       : Positive;
      Cap_Percent : Aclida.CLI.Help.Help_Cap_Percent := Aclida.Defaults.Default_Left_Column_Cap_Percent) return Natural
   with Post => Measure_Layout_Fixture'Result <= Width;

   --  Help.List_Layout.Render_Definition_List over the fixture.
   --
   --  @param Left_Width  Measured left-column width
   --  @param Total_Width Target total rendering width
   --  @param Layout      The layout to render with (renders with the default
   --                     palette and plain capabilities)
   --  @return The rendered text
   function Render_Layout_Fixture
     (Left_Width  : Natural;
      Total_Width : Positive;
      Layout      : Aclida.CLI.Help.Help_Layout := Aclida.CLI.Help.Default_Help_Layout)
      return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Constructors of the annotation and definition entry values
   --
   --  Private in Aclida.CLI.Help (decision C, 2026-12-27): the public surface
   --  keeps only their readers.  These forward to the private constructors
   --  for the AUnit suite.
   ---------------------------------------------------------------------------

   function Make_Annotation (Kind : Annotation_Kind; Value : Aclida.UTF_8.UTF_8_String) return Annotation;

   function Make_Env_Annotation
     (Env_Name : Aclida.UTF_8.UTF_8_String; Is_Sensitive, Allow_Empty : Boolean; Hide_Name : Boolean := False)
      return Annotation;

   function Make_Definition_Entry
     (Left_Column : Aclida.UTF_8.UTF_8_String; Right_Column : Aclida.UTF_8.UTF_8_String) return Definition_Entry;

end Aclida.CLI.Help.Test_Seam;
