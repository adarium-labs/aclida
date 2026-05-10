-------------------------------------------------------------------------------
--  Help Demo Scenarios - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Implements all seven scenarios that demonstrate the new help-pipeline
--  customization API.  Each scenario creates a Root_Command, applies a
--  specific feature, calls Generate_Help, and prints the result.
--
--  These scenarios exercise the currently implemented runtime help
--  customization surface.
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with String_Types; use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Help;

package body Help_Demo_Scenarios is

   package IO renames Ada.Text_IO;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Hlp renames Aclida.CLI.Help;

   ---------------------------------------------------------------------------
   --  Forward declarations for internal helpers
   ---------------------------------------------------------------------------

   procedure Print_Banner (Title : String);
   function Build_Demo_App return Root.Root_Command_Access;

   procedure Scenario_1_Default_Rendering;
   procedure Scenario_2_Custom_Section_Order;
   procedure Scenario_3_Hide_Sections;
   function Ascii_Box_Description_Renderer (Section : Hlp.Help_Section; Width : Positive) return String_Type;
   procedure Scenario_4_Custom_Section_Renderer;
   procedure Scenario_5_Group_Display_Priority;
   procedure Scenario_6_Width_Variation;
   procedure Scenario_7_String_Type_Output;

   ---------------------------------------------------------------------------
   --  Internal: print a scenario banner
   ---------------------------------------------------------------------------

   Separator : constant String := "======================================================================";

   procedure Print_Banner (Title : String) is
   begin
      IO.New_Line;
      IO.Put_Line (Separator);
      IO.Put_Line ("=== " & Title);
      IO.Put_Line (Separator);
      IO.New_Line;
   end Print_Banner;

   ---------------------------------------------------------------------------
   --  Internal: Build_Demo_App
   --
   --  Returns a Root_Command_Access pre-populated with version, long
   --  description, epilogue, two option categories ("Connection", "Output"),
   --  two options, one flag, and one subcommand.
   ---------------------------------------------------------------------------

   function Build_Demo_App return Root.Root_Command_Access is

      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name        => To_String_Type ("myserver"),
           Description => To_String_Type ("A demonstration server showcasing the Aclida help pipeline."),
           Handler     => null);

      Serve_Cmd : Cmd.Command :=
        Cmd.Make_Command
          (Name => To_String_Type ("serve"), Description => To_String_Type ("Start the server in foreground mode"));

   begin
      Root.Set_Version (App, To_String_Type ("2.0.0-beta"));
      Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

      Root.Set_Long_Description
        (App,
         To_String_Type
           ("myserver is a multi-mode network server used to demonstrate "
            & "how the Aclida help pipeline produces structured, readable "
            & "output from a strongly-typed intermediate representation."));

      Root.Set_Epilogue (App, To_String_Type ("See https://aclida.example.com for full documentation."));

      --  Category descriptions  @relation(FUNC-HELP-012)
      Root.Set_Option_Category_Description
        (App,
         Category    => To_String_Type ("Connection"),
         Description => To_String_Type ("Options controlling the network endpoint."));

      Root.Set_Option_Category_Description
        (App,
         Category    => To_String_Type ("Output"),
         Description => To_String_Type ("Options that control logging and output verbosity."));

      --  Connection options
      Root.Add_Option
        (App,
         Args.New_Option
           (Long_Name   => To_String_Type ("host"),
            Short_Name  => 'H',
            Description => To_String_Type ("Hostname or IP address to bind"),
            Category    => To_String_Type ("Connection")));

      Root.Add_Option
        (App,
         Args.New_Option
           (Long_Name   => To_String_Type ("port"),
            Short_Name  => 'p',
            Description => To_String_Type ("TCP port to listen on (default: 8080)"),
            Category    => To_String_Type ("Connection")));

      --  Output options
      Root.Add_Option
        (App,
         Args.New_Option
           (Long_Name   => To_String_Type ("log-level"),
            Short_Name  => 'L',
            Description => To_String_Type ("Log level: debug, info, warn, error"),
            Category    => To_String_Type ("Output")));

      Root.Add_Flag
        (App,
         Args.New_Flag
           (Long_Name   => To_String_Type ("verbose"),
            Short_Name  => 'v',
            Description => To_String_Type ("Enable verbose diagnostic output"),
            Category    => To_String_Type ("Output")));

      --  Subcommand
      Root.Add_Subcommand (App, Serve_Cmd, null);

      return App;
   end Build_Demo_App;

   ---------------------------------------------------------------------------
   --  Scenario 1 -- Default rendering
   --  @relation(FUNC-HELP-001)
   --
   --  Build a representative app and call Generate_Help with Width => 80.
   --  No customization applied; shows standard section ordering.
   ---------------------------------------------------------------------------

   procedure Scenario_1_Default_Rendering is
      App       : constant Root.Root_Command_Access := Build_Demo_App;
      Help_Text : String_Type;
   begin
      Print_Banner ("Scenario 1: Default Rendering (Width => 80)");
      Help_Text := Root.Generate_Help (App, Width => 80);
      IO.Put_Line (To_Latin_1 (Help_Text));
   end Scenario_1_Default_Rendering;

   ---------------------------------------------------------------------------
   --  Scenario 2 -- Custom section order
   --  @relation(FUNC-HELP-004)
   --
   --  Use Set_Section_Order to put Section_Examples before Section_Options.
   --  The order array must list every Section_Kind (none are hidden here).
   ---------------------------------------------------------------------------

   procedure Scenario_2_Custom_Section_Order is

      use Hlp;

      App : constant Root.Root_Command_Access := Build_Demo_App;

      Custom_Order : constant Root.Section_Order_Array :=
        [Section_Header,
         Section_Usage,
         Section_Description,
         Section_Examples,
         Section_Options,
         Section_Inherited_Options,
         Section_Positional_Arguments,
         Section_Subcommands,
         Section_Environment_Variables,
         Section_See_Also,
         Section_Epilogue,
         Section_Custom];

      Help_Text : String_Type;
   begin
      Print_Banner ("Scenario 2: Custom Section Order (Examples before Options)");
      Root.Set_Section_Order (App, Custom_Order);
      Help_Text := Root.Generate_Help (App, Width => 80);
      IO.Put_Line (To_Latin_1 (Help_Text));
   end Scenario_2_Custom_Section_Order;

   ---------------------------------------------------------------------------
   --  Scenario 3 -- Hide sections
   --  @relation(FUNC-HELP-004)
   --
   --  Hide Section_See_Also and Section_Inherited_Options before rendering.
   --  Show_Section is also demonstrated to exercise that API.
   ---------------------------------------------------------------------------

   procedure Scenario_3_Hide_Sections is

      use Hlp;

      App       : constant Root.Root_Command_Access := Build_Demo_App;
      Help_Text : String_Type;
   begin
      Print_Banner ("Scenario 3: Hide Sections (See_Also, Inherited_Options)");
      Root.Hide_Section (App, Section_See_Also);
      Root.Hide_Section (App, Section_Inherited_Options);
      Help_Text := Root.Generate_Help (App, Width => 80);
      IO.Put_Line (To_Latin_1 (Help_Text));
      Root.Show_Section (App, Section_See_Also);
      IO.Put_Line ("(See_Also section restored via Show_Section)");
   end Scenario_3_Hide_Sections;

   ---------------------------------------------------------------------------
   --  ASCII-box renderer for Section_Description
   --  @relation(FUNC-HELP-004)
   --
   --  NOTE on Set_Section_Header / Set_Section_Footer:
   --    These procedures are NOT part of the approved Phase 3 spec
   --    (docs/tech-specs/help-pipeline-redesign.md section 4.4).  This
   --    custom Renderer_Func achieves the equivalent visual effect by
   --    prepending and appending border lines around the section body.
   ---------------------------------------------------------------------------

   function Ascii_Box_Description_Renderer (Section : Hlp.Help_Section; Width : Positive) return String_Type is
      pragma Unreferenced (Width);

      Top_Line : constant String := "+--- Description " & String'(1 .. 56 => '-') & "+";
      Bot_Line : constant String := "+" & String'(1 .. 77 => '-') & "+";
   begin
      case Section.Content.Kind is
         when Hlp.Content_Free_Text =>
            return
              To_String_Type (Top_Line & ASCII.LF & "| ")
              & Section.Content.Text
              & To_String_Type (" |" & ASCII.LF & Bot_Line & ASCII.LF);

         when others                =>
            return Section.Title & To_String_Type ("" & ASCII.LF);
      end case;
   end Ascii_Box_Description_Renderer;

   ---------------------------------------------------------------------------
   --  Scenario 4 -- Custom section renderer
   --  @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   procedure Scenario_4_Custom_Section_Renderer is

      use Hlp;

      App       : constant Root.Root_Command_Access := Build_Demo_App;
      Help_Text : String_Type;
   begin
      Print_Banner ("Scenario 4: Custom Section Renderer (ASCII box for Description)");
      Root.Set_Section_Renderer (App, Section_Description, Ascii_Box_Description_Renderer'Access);
      Help_Text := Root.Generate_Help (App, Width => 80);
      IO.Put_Line (To_Latin_1 (Help_Text));
      Root.Clear_Section_Renderer (App, Section_Description);
      IO.Put_Line ("(Renderer cleared -- default rendering restored)");
   end Scenario_4_Custom_Section_Renderer;

   ---------------------------------------------------------------------------
   --  Scenario 5 -- Group display priority
   --  @relation(FUNC-HELP-009)
   --
   --  By default groups sort alphabetically: "Connection" < "Output".
   --  Assign "Output" priority -10 so it sorts before "Connection".
   ---------------------------------------------------------------------------

   procedure Scenario_5_Group_Display_Priority is

      App       : constant Root.Root_Command_Access := Build_Demo_App;
      Help_Text : String_Type;
   begin
      Print_Banner ("Scenario 5: Group Display Priority (Output before Connection)");
      Root.Set_Option_Category_Display_Priority (App, To_String_Type ("Output"), -10);
      Help_Text := Root.Generate_Help (App, Width => 80);
      IO.Put_Line (To_Latin_1 (Help_Text));
      declare
         Output_Priority     : constant Integer :=
           Root.Get_Option_Category_Display_Priority (App, To_String_Type ("Output"));
         Connection_Priority : constant Integer :=
           Root.Get_Option_Category_Display_Priority (App, To_String_Type ("Connection"));
      begin
         IO.Put_Line
           ("Output priority: "
            & Integer'Image (Output_Priority)
            & "  Connection priority: "
            & Integer'Image (Connection_Priority));
      end;
   end Scenario_5_Group_Display_Priority;

   ---------------------------------------------------------------------------
   --  Scenario 6 -- Width variation
   --  @relation(FUNC-HELP-001)
   --
   --  Render the same app at Width => 40 and Width => 120 to confirm the
   --  two-pass layout wraps text differently.
   ---------------------------------------------------------------------------

   procedure Scenario_6_Width_Variation is
      App         : constant Root.Root_Command_Access := Build_Demo_App;
      Help_At_40  : String_Type;
      Help_At_120 : String_Type;
   begin
      Print_Banner ("Scenario 6: Width Variation (40 vs 120 columns)");
      Help_At_40 := Root.Generate_Help (App, Width => 40);
      Help_At_120 := Root.Generate_Help (App, Width => 120);
      IO.Put_Line ("--- Width 40 ---");
      IO.Put_Line (To_Latin_1 (Help_At_40));
      IO.New_Line;
      IO.Put_Line ("--- Width 120 ---");
      IO.Put_Line (To_Latin_1 (Help_At_120));
   end Scenario_6_Width_Variation;

   ---------------------------------------------------------------------------
   --  Scenario 7 -- String_Type Generate_Help output
   --  @relation(FUNC-HELP-001)
   --
   --  Generate_Help now returns String_Type; callers convert explicitly at
   --  the output site with To_Latin_1.
   ---------------------------------------------------------------------------

   procedure Scenario_7_String_Type_Output is
      App         : constant Root.Root_Command_Access := Build_Demo_App;
      Help_String : constant String_Type := Root.Generate_Help (App);
   begin
      Print_Banner ("Scenario 7: String_Type Generate_Help Output");
      IO.Put_Line ("(String_Type length: " & Natural'Image (Length (Help_String)) & " chars)");
      IO.Put_Line (To_Latin_1 (Help_String));
   end Scenario_7_String_Type_Output;

   ---------------------------------------------------------------------------
   --  Run_All_Scenarios
   ---------------------------------------------------------------------------

   procedure Run_All_Scenarios is
   begin
      Scenario_1_Default_Rendering;
      Scenario_2_Custom_Section_Order;
      Scenario_3_Hide_Sections;
      Scenario_4_Custom_Section_Renderer;
      Scenario_5_Group_Display_Priority;
      Scenario_6_Width_Variation;
      Scenario_7_String_Type_Output;
   end Run_All_Scenarios;

end Help_Demo_Scenarios;
