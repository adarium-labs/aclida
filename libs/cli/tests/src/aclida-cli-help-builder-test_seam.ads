-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Builder.Test_Seam - Internal overflow-routing test seam
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Help.Builder.Test_Seam
--
--  Purpose:
--    Internal seam (Track 2 A19 option A / W2RH-R3) exposing the private
--    group-routing routine Aclida.CLI.Help.Builder.Append_Group_Entry so the
--    AUnit suite can exercise the overflow policy at group limits 1 and 2.
--    This is not advertised user API: production callers go through
--    Build_Help_Document and never see the seam.
--
--  Responsibilities:
--    * Route a definition entry through Append_Group_Entry into a seam-owned
--      heap Group_List with an explicit Limit
--    * Summarise the routed groups as small Routed_Group values the tests can
--      read (the Group_List type is private since ADR-0036)
--    * Expose the builder live-allocation counter (A5, llr_12_help.29)
--
--  Design Notes:
--    Append_Group_Entry can no longer be re-exported directly: its Group_List
--    formal is private in the grandparent Aclida.CLI.Help.  The routing
--    fixture keeps the same semantics (limits 1 and above) and hides the
--    list-sized objects in the seam BODY, which a child unit may name.
--
--    The parent routine's Limit defaults to Max_Groups_Per_Section; the seam
--    always passes it explicitly.  The Group_List capacity stays the
--    compile-time configuration constant, so limits 1 and 2 are exercised
--    without a second build configuration.
--
--    Since Track 2 / A23 (W2-RL3) this child unit is compiled by the TEST
--    project (`libs/cli/tests/src`), not shipped in the library.
--
--  External Effects: None
--  Thread Safety: Not applicable
--  SPARK Status: Not applicable (test seam, SPARK_Mode => Off)

with Aclida.CLI.Commands.Root_Command;
with Ada.Containers.Indefinite_Holders;
with Termicap.Capabilities;

package Aclida.CLI.Help.Builder.Test_Seam
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Routing fixture
   ---------------------------------------------------------------------------

   --  Empty the seam-owned routing group list (allocating it on first use).
   procedure Reset_Routing_Fixture;

   --  Route one definition entry through the overflow policy with an explicit
   --  group limit.  Limit = 1 retitles the single group; limits above 1
   --  reserve the last slot for the overflow group.
   --
   --  @param Title       The already-resolved category title
   --  @param Description The category description
   --  @param Priority    The category display priority
   --  @param Def_Entry   The definition entry to append
   --  @param Limit       Group limit, 1 .. Max_Groups_Per_Section
   procedure Route_Entry
     (Title       : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String;
      Priority    : Integer;
      Def_Entry   : Aclida.CLI.Help.Definition_Entry;
      Limit       : Positive)
   with Pre => Limit <= Aclida.CLI.Help.Max_Groups_Per_Section;

   --  Number of groups currently in the routing fixture.
   function Routed_Group_Count return Natural;

   --  A small summary of a routed group, never the group itself (its
   --  Definition_List is private).
   package Title_Holders is new Ada.Containers.Indefinite_Holders (Aclida.UTF_8.UTF_8_String);

   type Routed_Group is record
      Title          : Title_Holders.Holder;
      Entry_Count    : Natural;
      Overflow_Count : Natural;
      Is_Overflow    : Boolean;
   end record;

   --  The summary of the routed group at Group.
   --
   --  @param Group A position, 1 .. Routed_Group_Count
   --  @return The group summary
   function Routed_Group_At (Group : Positive) return Routed_Group
   with Pre => Group <= Routed_Group_Count;

   --  The routed definition entry at Position in the group at Group.
   --
   --  @param Group    A position, 1 .. Routed_Group_Count
   --  @param Position A position, 1 .. Routed_Group_At (Group).Entry_Count
   --  @return The stored definition entry
   function Routed_Entry_At (Group : Positive; Position : Positive) return Aclida.CLI.Help.Definition_Entry
   with Pre => Group <= Routed_Group_Count and then Position <= Routed_Group_At (Group).Entry_Count;

   ---------------------------------------------------------------------------
   --  Builder live allocations (A5)
   ---------------------------------------------------------------------------

   --  Builder heap objects currently allocated and not released (registry and
   --  command copies; the IR itself is counted by Help.Live_Help_Documents).
   --  A build, normal or raising, must leave it back at its baseline
   --  (llr_12_help.29).
   function Live_Builder_Allocation_Count return Natural;

   ---------------------------------------------------------------------------
   --  Build + render with explicit terminal capabilities (plan P3)
   ---------------------------------------------------------------------------

   --  Build + render like Root_Command.Generate_Help, with explicit terminal
   --  capabilities (no translator activation).  Test project only; calls the
   --  private Build_Help_Document_With_Capabilities.
   --
   --  @param Root_Cmd The root command (built for Root_Id, empty path)
   --  @param Width    Target rendering width
   --  @param Caps     The capabilities to build and style with
   --  @return The rendered help text
   function Generate_Help_With_Capabilities
     (Root_Cmd : not null Aclida.CLI.Commands.Root_Command.Root_Command_Access;
      Width    : Positive;
      Caps     : Termicap.Capabilities.Terminal_Capabilities) return Aclida.UTF_8.UTF_8_String;

   --  Build a help document for the root command with explicit terminal
   --  capabilities.
   --
   --  @param Root_Cmd The root command
   --  @param Width    Target rendering width
   --  @param Caps     The capabilities to snapshot and style with
   --  @param Document The object to fill
   procedure Build_With_Capabilities
     (Root_Cmd : not null Aclida.CLI.Commands.Root_Command.Root_Command_Access;
      Width    : Positive;
      Caps     : Termicap.Capabilities.Terminal_Capabilities;
      Document : in out Aclida.CLI.Help.Help_Document);

end Aclida.CLI.Help.Builder.Test_Seam;
