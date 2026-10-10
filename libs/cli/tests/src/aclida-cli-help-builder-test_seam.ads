-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Builder.Test_Seam - Internal overflow-routing test seam
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Help.Builder.Test_Seam
--
--  Purpose:
--    Internal seam (Track 2 A19 option A / W2RH-R3) re-exporting the private
--    group-routing routine Aclida.CLI.Help.Builder.Append_Group_Entry so the
--    AUnit suite can exercise the overflow policy at group limits 1 and 2.
--    This is not advertised user API: production callers go through
--    Build_Help_Document and never see the seam.
--
--  Responsibilities:
--    * Forward Append_Group_Entry to the test suite with its explicit Limit
--    * Keep the production spec's public surface free of the seam
--
--  Design Notes:
--    The parent routine's Limit defaults to Max_Groups_Per_Section; the seam
--    always passes it explicitly.  The Group_List capacity stays the
--    compile-time configuration constant, so limits 1 and 2 are exercised
--    without a second build configuration.
--
--    Since Track 2 / A23 (W2-RL3) this child unit is compiled by the TEST
--    project (`libs/cli/tests/src`), not shipped in the library; a child unit
--    compiled in another project still sees its parent's private part, so the
--    private Builder routine remains reachable for the tests only.
--
--  External Effects: None
--  Thread Safety: Not applicable
--  SPARK Status: Not applicable (test seam, SPARK_Mode => Off)

package Aclida.CLI.Help.Builder.Test_Seam
  with SPARK_Mode => Off
is

   --  Route one definition entry through the overflow policy with an
   --  explicit group limit.  Limit = 1 retitles the single group; limits
   --  above 1 reserve the last slot for the overflow group.
   --
   --  @param Groups      The group list to route into (capacity unchanged)
   --  @param Title       The already-resolved category title
   --  @param Description The category description
   --  @param Priority    The category display priority
   --  @param Def_Entry   The definition entry to append
   --  @param Limit       Group limit, 1 .. Max_Groups_Per_Section
   procedure Append_Group_Entry
     (Groups      : in out Aclida.CLI.Help.Group_List;
      Title       : String_Type;
      Description : String_Type;
      Priority    : Integer;
      Def_Entry   : Aclida.CLI.Help.Definition_Entry;
      Limit       : Positive)
   with Pre => Limit <= Aclida.CLI.Help.Max_Groups_Per_Section;

end Aclida.CLI.Help.Builder.Test_Seam;
