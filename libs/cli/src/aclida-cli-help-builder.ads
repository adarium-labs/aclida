-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Builder - Command IR → Help IR Transformation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Help.Builder
--
--  Purpose:
--    Transformation from the Command IR (Root_Command + Command_Registry)
--    into a self-contained help document that the renderer can process
--    without further access to Root_Command or Argument_Access.  The
--    document is exposed as an opaque owning handle (Aclida.CLI.Help.
--    Help_Document): the builder allocates the heap IR, the handle releases
--    it exactly once (Track 2 / A22).
--
--  Responsibilities:
--    * Assemble all Help_Section records in document order
--    * Apply category grouping (Section_Group) for Options and Subcommands
--    * Sort groups by (Display_Priority ascending, Title ascending);
--      place the uncategorised group first
--    * Populate Definition_Entry records with left/right columns and
--      Annotation records (no pre-formatted strings)
--    * Apply hidden-section policy from Root_Command.Hidden_Sections
--    * Apply section-order override from Root_Command.Section_Order
--    * Emit Header only for root command (when version or authors present)
--    * Emit Epilogue only for root command (when non-empty)
--    * Emit Inherited_Options only when Has_Show_Inherited_Options = True
--    * Emit Environment_Variables only when Get_Env_Section_In_Help = True
--    * Emit Topics only when >= 1 non-hidden Mode_Topic child exists
--      (registration order; omitted otherwise for byte-identical output)
--      @relation(REQ-TOPIC-005)
--
--  Design Notes:
--    This is the ONLY place that touches Argument_Access, Command_Registry,
--    or Root_Command private state.  Once Build_Help_Document returns, the
--    rest of the pipeline operates purely on Help_Document.
--
--    No exceptions are raised for control-flow.  Root_Cmd is a non-null
--    root command (the `not null` parameter).  Command_Id must be a
--    registered command: the body calls Cmd.Get_Command, whose declared
--    precondition (Natural (Id) <= Command_Count (Registry)) fails with
--    Assertion_Error otherwise.  The production caller
--    (Root_Command.Generate_Help) always passes a registered Id.  No `Pre`
--    aspect is declared: the registered-command requirement is enforced by
--    that call, so the contract documents the flow instead of duplicating
--    it.
--
--  External Effects: Allocates and owns the help IR on the heap; the
--    external effect is the allocation, released through the handle.
--  Thread Safety: Not applicable (single-owner handle)
--  SPARK Status: SPARK_Mode => On; Bronze/Silver target per tech-spec §5.
--
--  Requirements Coverage:
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-004)
--    @relation(FUNC-HELP-005)
--    @relation(FUNC-HELP-006)
--    @relation(FUNC-HELP-007)
--    @relation(FUNC-HELP-008)
--    @relation(FUNC-HELP-009)
--    @relation(FUNC-HELP-010)
--    @relation(FUNC-HELP-011)
--    @relation(FUNC-HELP-012)
--    @relation(FUNC-HELP-013)
--    @relation(FUNC-HELP-014)
--    @relation(FUNC-SHELL-002-E)
--
--  ADR References:
--    ADR-0003: SPARK Gold target for core
--    ADR-0006: Generic string abstraction (String_Type mandate)

with Aclida.CLI.Command;
with Aclida.UTF_8;
with Aclida.Defaults;
with Aclida.CLI.Commands.Root_Command;
private with Termicap.Capabilities;

package Aclida.CLI.Help.Builder
  with SPARK_Mode
is

   package Cmd renames Aclida.CLI.Command;

   ---------------------------------------------------------------------------
   --  Build_Help_Document  @relation(FUNC-HELP-001)
   --
   --  Assemble a fully self-contained help document for the given command
   --  into a caller-provided owning handle.
   --
   --  The builder allocates the heap IR (12-31 MB) and fills it; the IR is
   --  never returned by value onto the caller's stack (Track 2 / W2-RL A20,
   --  opaque handle per A22).  Sections, groups and entries are constructed
   --  in place in the heap IR; the build allocates no temporary that outlives
   --  it (llr_12_help.29).  The handle is `limited`: it cannot be copied,
   --  so ownership stays single.  If Document already owns an IR, the
   --  builder frees it first, so a recycled handle is valid; on failure the
   --  handle keeps whatever the failed build left and the caller releases it
   --  (Root_Command.Generate_Help does so on every path).
   --
   --  The spec `with`s Root_Command directly (no circular dependency:
   --  Root_Command only `with`s Aclida.CLI.Help, never Builder), so the
   --  `not null` access parameter below is expressible; the body calls the
   --  Root_Command accessors.
   --
   --  The builder copies the root's help layout and palette and the current
   --  terminal capabilities into the document before building any section
   --  (llr_19_config.3 / .13, plan P9), so a custom section renderer lays out
   --  and styles like the default renderer and a setting changed afterwards
   --  does not affect the document.
   --
   --  @param Root_Cmd   The root command (section customization + metadata)
   --  @param Command_Id The command to build help for
   --  @param Path       The full command path (for usage line)
   --  @param Use_Path   True: use Path in usage line; False: use command name only
   --  @param Width      Target rendering width (default 80)
   --  @param Document   The object to fill (cleared first)
   --
   --  Option value surface (ADR-0031): an optional-value option renders
   --  [-c, ]--color[=<COLOR>] (short only: -c[=<VALUE>]); a delimited option
   --  gets an Annot_Delimiters annotation after Annot_Repeatable; the
   --  default annotation reads Args.Get_Default_Display (FUNC-HELP-020).
   ---------------------------------------------------------------------------

   procedure Build_Help_Document
     (Root_Cmd   : not null Aclida.CLI.Commands.Root_Command.Root_Command_Access;
      Command_Id : Cmd.Command_Id;
      Path       : Cmd.Command_Path;
      Use_Path   : Boolean;
      Width      : Positive := Aclida.Defaults.Resolved_Terminal_Width;
      Document   : in out Aclida.CLI.Help.Help_Document)
   with Post => Aclida.CLI.Help.Is_Built (Document);
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-020) @relation(FUNC-HELP-021)

private

   ---------------------------------------------------------------------------
   --  Build_Help_Document_With_Capabilities
   --
   --  Parameterised implementation of Build_Help_Document: the same build,
   --  with the terminal capabilities supplied explicitly (plan P3).  The
   --  public procedure calls it with Termicap.Capabilities.Get; the
   --  test-project seam calls it with a colour-capable snapshot.  It is not a
   --  test hook: it is the implementation core.
   --
   --  @param Root_Cmd   The root command (section customization + metadata)
   --  @param Command_Id The command to build help for
   --  @param Path       The full command path (for usage line)
   --  @param Width      Target rendering width
   --  @param Caps       The terminal capabilities to snapshot and style with
   --  @param Document   The object to fill (cleared first)
   ---------------------------------------------------------------------------

   procedure Build_Help_Document_With_Capabilities
     (Root_Cmd   : not null Aclida.CLI.Commands.Root_Command.Root_Command_Access;
      Command_Id : Cmd.Command_Id;
      Path       : Cmd.Command_Path;
      Width      : Positive;
      Caps       : Termicap.Capabilities.Terminal_Capabilities;
      Document   : in out Aclida.CLI.Help.Help_Document)
   with SPARK_Mode => Off, Post => Aclida.CLI.Help.Is_Built (Document);

   --  Internal test seam (Track 2 A19 option A / W2RH-R3).  Not advertised
   --  user API: reachable only from the test suite through
   --  Aclida.CLI.Help.Builder.Test_Seam, so the overflow routing can be
   --  pinned at group limits 1 and 2 without changing the compile-time
   --  Max_Groups_Per_Section configuration constant (the Group_List capacity
   --  stays that constant).  Production callers use the default Limit.
   procedure Append_Group_Entry
     (Groups      : aliased in out Aclida.CLI.Help.Group_List;
      Title       : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String;
      Priority    : Integer;
      Def_Entry   : Aclida.CLI.Help.Definition_Entry;
      Limit       : Positive := Aclida.CLI.Help.Max_Groups_Per_Section)
   with Pre => Limit <= Aclida.CLI.Help.Max_Groups_Per_Section;

   --  Builder heap objects allocated and not yet released (registry and
   --  command copies; the IR itself is counted by Help.Live_Help_Documents).
   --  Observed only through the test-project seam Help.Builder.Test_Seam
   --  (A5, llr_12_help.29).
   Live_Builder_Allocations : Natural := 0;
   procedure Note_Builder_Allocated
   with SPARK_Mode => Off;
   procedure Note_Builder_Freed
   with SPARK_Mode => Off;

end Aclida.CLI.Help.Builder;
