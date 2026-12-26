-------------------------------------------------------------------------------
--  Aclida_Help_Stack_Probe_Tests - Production --help path on an 8 MiB stack
--  (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-HELP-001)

with Ada.Exceptions;
with Ada.Strings.Unbounded;
with Aclida.UTF_8;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida.CLI.Arguments;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Builder;
with Aclida.CLI.Help.Renderer;
with Aclida.CLI.Help.Test_Seam;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida_Integration_Support; use Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;

with Aclida_Test_Terminal;

package body Aclida_Help_Stack_Probe_Tests is
   type Text_Access is access Aclida.UTF_8.UTF_8_String;

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida_Occurrence_Test_Support.Cmd;
   package Help renames Aclida.CLI.Help;
   package Doc_Seam renames Aclida.CLI.Help.Test_Seam;
   package Term renames Aclida_Test_Terminal;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   use type Root.Root_Command_Access;
   use type Root.Exit_Code;

   function Has (S : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (S, Pattern) > 0);

   --  Fixture with two option categories (so the Options section carries
   --  groups and entries) and one sub-command.
   Connection_Cat : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Connection", Description => "Options controlling the network endpoint.");
   Output_Cat     : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Output", Description => "Options that control output verbosity.");

   function New_App return Root.Root_Command_Access is
      App   : constant Root.Root_Command_Access := Root.New_Root_Command ("probe", "Stack probe application");
      Serve : Cmd.Command := Cmd.Make_Command ("serve", "Start the server");
      Id    : Cmd.Command_Id;
   begin
      Root.Clear_Translation_Function (App);
      Root.Add_Option
        (App,
         Strings.Create_Option
           (Long_Name => "host", Short_Name => 'H', Description => "Host", Category => Connection_Cat'Access));
      Root.Add_Option
        (App,
         Strings.Create_Option
           (Long_Name => "port", Short_Name => 'p', Description => "Port", Category => Connection_Cat'Access));
      Root.Add_Flag
        (App,
         Args.New_Flag
           (Long_Name => "verbose", Short_Name => 'v', Description => "Verbose output", Category => Output_Cat'Access));
      Root.Add_Subcommand (App, Serve, Id);
      return App;
   end New_App;

   ---------------------------------------------------------------------------
   --  Nested-help renderer for the 8 MiB nested-generation probe (llr_12_help.26)
   ---------------------------------------------------------------------------

   --  Current nesting depth.  The override map is root-wide, so a renderer
   --  that generates the help of another command would re-enter itself on the
   --  nested Options section; the guard runs the nested generation only once.
   Depth      : Natural := 0;
   Probe_Root : Root.Root_Command_Access := null;
   Sub_Id     : Cmd.Command_Id := Cmd.Command_Id'First;

   --  Renders Section_Options: walks every group and entry through the
   --  facade, renders its own section and the document description through
   --  Render_Section, and (at depth 0) generates a nested sub-command help.
   --  The probe only consumes what it reads: it sums the lengths of the text
   --  it is handed and stores no text.
   function Custom_Options_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Term.Terminal_Buffer
   is
      --  Sum of the byte lengths read from the entries and the nested help.
      Consumed_Bytes : Natural := 0;
      Desc           : constant Natural := Help.Find_Section (Document, Help.Section_Description);
      Scratch        : Term.Terminal_Buffer;
      --  The two Scratch assignments render a section only to exercise nested
      --  renderer re-entry; the buffers themselves are intentionally unused.
      pragma Unreferenced (Scratch);
   begin
      for G in 1 .. Help.Group_Count (Document, Section) loop
         for I in 1 .. Help.Entry_Count (Document, Section, G) loop
            Consumed_Bytes :=
              Consumed_Bytes + Aclida.CLI.Help.Left_Column_Of (Help.Entry_At (Document, Section, G, I))'Length;
         end loop;
      end loop;
      Scratch := Help.Renderer.Render_Section (Document, Section);
      if Desc > 0 then
         Scratch := Help.Renderer.Render_Section (Document, Desc);
      end if;
      if Depth = 0 and then Probe_Root /= null then
         Depth := 1;
         --  Read-only: the length of the nested help, no copy kept.
         Consumed_Bytes :=
           Consumed_Bytes
           + Ada.Strings.Unbounded.Length (Root.Generate_Help (Root_Cmd => Probe_Root, Command_Id => Sub_Id));
         Depth := 0;
      end if;
      return Help.Renderer.Render_Section (Document, Section);
   end Custom_Options_Renderer;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Stack_Probe_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Stack_Probe_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Stack_Probe_Test);

   overriding
   function Name (T : Stack_Probe_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Help pipeline: production --help on an 8 MiB stack (A20)");
   end Name;

   ---------------------------------------------------------------------------
   --  Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Production_Help_Fits_8MiB_Stack (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: production-help 8 MiB stack fit is not stated by a test-verified requirement (llr_12_help.1
      --  specifies help structure)
      pragma Unreferenced (T);
      App         : constant Root.Root_Command_Access := New_App;
      Ok          : Boolean := False;
      Root_Code   : Root.Exit_Code := Root.Exit_Failure;
      Sub_Code    : Root.Exit_Code := Root.Exit_Failure;
      Root_Output : Boolean := False;
      Sub_Output  : Boolean := False;
      Failure     : Ada.Exceptions.Exception_Id := Ada.Exceptions.Exception_Identity (Ada.Exceptions.Null_Occurrence);
   begin
      --  The task's 8 MiB stack is the probe: any by-value Help_Document
      --  (12-31 MB) on this path raises Storage_Error, recorded as Ok =
      --  False.  The block waits for the task before the assertions run.
      declare
         task Probe
           with Storage_Size => 8 * 1024 * 1024;
         task body Probe is
         begin
            declare
               R : constant Captured_Run := Run_Captured (App, "--help");
            begin
               Root_Code := R.Code;
               Root_Output := Has (R.Stdout, "Usage: probe") and then Has (R.Stdout, "Connection");
            end;
            declare
               R : constant Captured_Run := Run_Captured (App, "serve --help");
            begin
               Sub_Code := R.Code;
               Sub_Output := Has (R.Stdout, "Usage: probe serve");
            end;
            Ok := True;
         exception
            when E : others =>
               Ok := False;
               Failure := Ada.Exceptions.Exception_Identity (E);
         end Probe;
      begin
         null;
      end;

      Assert
        (Ok,
         "the production --help path must not overflow an 8 MiB task stack (A20); exception: "
         & (if Ok then "" else Ada.Exceptions.Exception_Name (Failure)));
      Assert
        (Root_Code = Root.Exit_Success and then Root_Output,
         "root --help must succeed on an 8 MiB stack and render Usage + option categories; ok=" & Boolean'Image (Ok));
      Assert
        (Sub_Code = Root.Exit_Success and then Sub_Output,
         "sub-command --help must succeed on an 8 MiB stack and render its own Usage line");
   end Test_Production_Help_Fits_8MiB_Stack;

   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-002)
   procedure Test_Builder_Renderer_Handle_Fits_8MiB_Stack (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the builder/renderer handle 8 MiB stack fit is not stated by a test-verified requirement
      pragma Unreferenced (T);
      App       : constant Root.Root_Command_Access := New_App;
      Ok        : Boolean := False;
      Non_Empty : Boolean := False;
      Failure   : Ada.Exceptions.Exception_Id := Ada.Exceptions.Exception_Identity (Ada.Exceptions.Null_Occurrence);
   begin
      --  The public Builder / Renderer handle API, driven directly on an
      --  8 MiB task stack.  The handle is small; the 12-31 MB IR lives on
      --  the heap, so no Storage_Error may be raised (A22).
      declare
         task Probe
           with Storage_Size => 8 * 1024 * 1024;
         task body Probe is
            Document : Aclida.CLI.Help.Help_Document;
            Text     : Text_Access;
         begin
            Aclida.CLI.Help.Builder.Build_Help_Document
              (Root_Cmd   => App,
               Command_Id => Root.Get_Command_Id (App),
               Path       => Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth),
               Use_Path   => False,
               Width      => 80,
               Document   => Document);
            Text := new Aclida.UTF_8.UTF_8_String'(Aclida.CLI.Help.Renderer.Render (Document));
            Non_Empty := Text.all'Length > 0;
            Aclida.CLI.Help.Free (Document);
            Ok := True;
         exception
            when E : others =>
               Ok := False;
               Failure := Ada.Exceptions.Exception_Identity (E);
         end Probe;
      begin
         null;
      end;

      Assert
        (Ok,
         "the public Builder/Renderer handle API must not overflow an 8 MiB task stack (A22); exception: "
         & (if Ok then "" else Ada.Exceptions.Exception_Name (Failure)));
      Assert (Non_Empty, "the Builder/Renderer handle probe must render non-empty help");
   end Test_Builder_Renderer_Handle_Fits_8MiB_Stack;

   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-002)
   procedure Test_Custom_Renderer_Fits_8MiB_Stack (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.26
      pragma Unreferenced (T);
      App       : constant Root.Root_Command_Access := New_App;
      Serve     : Cmd.Command := Cmd.Make_Command ("serve", "Start the server");
      Id        : Cmd.Command_Id;
      Ok        : Boolean := False;
      Non_Empty : Boolean := False;
      Before    : Natural;
      Failure   : Ada.Exceptions.Exception_Id := Ada.Exceptions.Exception_Identity (Ada.Exceptions.Null_Occurrence);
   begin
      Root.Add_Subcommand (App, Serve, Id);
      Root.Set_Section_Renderer (App, Help.Section_Options, Custom_Options_Renderer'Access);
      Probe_Root := App;
      Sub_Id := Id;
      Before := Doc_Seam.Live_Document_Count;

      declare
         task Probe
           with Storage_Size => 8 * 1024 * 1024;
         task body Probe is
         begin
            --  Read-only: the length of the help, no copy kept.
            Non_Empty := Ada.Strings.Unbounded.Length (Root.Generate_Help (App, Width => 80)) > 0;
            Ok := True;
         exception
            when E : others =>
               Ok := False;
               Failure := Ada.Exceptions.Exception_Identity (E);
         end Probe;
      begin
         null;
      end;

      Assert
        (Ok,
         "a custom renderer walking groups, rendering a section and generating nested help must fit 8 MiB; exception: "
         & (if Ok then "" else Ada.Exceptions.Exception_Name (Failure)));
      Assert (Non_Empty, "the custom-renderer stack probe must produce non-empty help");
      Assert
        (Doc_Seam.Live_Document_Count = Before,
         "the nested-generation probe must release every help document (outer and nested)");
   end Test_Custom_Renderer_Fits_8MiB_Stack;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Stack_Probe_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine
        (T, (Test_Production_Help_Fits_8MiB_Stack'Access, AUnit.Format ("A20: production --help fits an 8 MiB stack")));
      Add_Routine
        (T,
         (Test_Builder_Renderer_Handle_Fits_8MiB_Stack'Access,
          AUnit.Format ("A22: public Builder/Renderer handle fits an 8 MiB stack")));
      Add_Routine
        (T,
         (Test_Custom_Renderer_Fits_8MiB_Stack'Access,
          AUnit.Format ("v2: custom renderer walking entries and nested help fits an 8 MiB stack")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Stack_Probe_Test));
      return Result;
   end Suite;

end Aclida_Help_Stack_Probe_Tests;
