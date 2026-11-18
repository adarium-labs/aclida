-------------------------------------------------------------------------------
--  Help Demo Scenarios - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;
with Ada.Text_IO;
with String_Types; use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Renderer;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.Terminal;

package body Help_Demo_Scenarios is

   package IO renames Ada.Text_IO;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Hlp renames Aclida.CLI.Help;
   package Term renames Aclida.Terminal;
   use type Hlp.Section_Content_Kind;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;
   type Demo_Log_Level is (Debug, Info, Warn, Error);
   type Demo_Port is range 1 .. 65_535;
   package Log_Level_Options is new Aclida.CLI.Types.Constrained.Enumerations (T => Demo_Log_Level);
   package Port_Options is new Aclida.CLI.Types.Constrained.Integers (T => Demo_Port);

   --  Help-category constants.  Use 'Access references everywhere instead of
   --  raw string names so typos cannot silently spawn new sections.
   --  Descriptions live on the record itself.
   Connection_Cat_Storage : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Connection"),
      Description => To_String_Type ("Options controlling the network endpoint."));
   Output_Cat_Storage     : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Output"),
      Description => To_String_Type ("Options that control logging and output verbosity."));

   procedure Print_Banner (Title : String);
   function Build_Demo_App return Root.Root_Command_Access;

   procedure Scenario_1_Default_Rendering;
   procedure Scenario_2_Custom_Section_Order;
   procedure Scenario_3_Hide_Sections;
   function Ascii_Box_Description_Renderer
     (Document : Hlp.Help_Document; Section : Hlp.Section_Index) return Term.Terminal_Buffer;
   procedure Scenario_4_Custom_Section_Renderer;
   procedure Scenario_5_Group_Display_Priority;
   procedure Scenario_6_Width_Variation;
   procedure Scenario_7_String_Type_Output;

   Separator : constant String := "======================================================================";

   procedure Print_Banner (Title : String) is
   begin
      IO.New_Line;
      IO.Put_Line (Separator);
      IO.Put_Line ("=== " & Title);
      IO.Put_Line (Separator);
      IO.New_Line;
   end Print_Banner;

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

      Root.Add_Option
        (App,
         Strings.Create_Option
           (Long_Name   => To_String_Type ("host"),
            Short_Name  => 'H',
            Description => To_String_Type ("Hostname or IP address to bind"),
            Category    => Connection_Cat_Storage'Access));

      declare
         Port_Option : constant Args.Argument_Access :=
           Port_Options.Create_Option
             (Long_Name   => To_String_Type ("port"),
              Short_Name  => 'p',
              Description => To_String_Type ("TCP port to listen on"),
              Default     => 8080);
      begin
         Args.Set_Category (Port_Option.all, Connection_Cat_Storage'Access);
         Root.Add_Option (App, Port_Option);
      end;

      --  Per-value help descriptions (FUNC-CE-002).  Because at least one
      --  Demo_Log_Level value carries a non-empty description, --help renders
      --  the log-level option's allowed values as an aligned per-value list
      --  instead of the single-line "Allowed: debug, info, warn, error" form.
      --  Warn also gets a custom representation so its help label ("warning")
      --  differs from both its Ada image and its description.
      Log_Level_Options.Set_Value_Representation (Warn, To_String_Type ("warning"));
      Log_Level_Options.Set_Value_Description (Debug, To_String_Type ("Verbose diagnostic tracing"));
      Log_Level_Options.Set_Value_Description (Warn, To_String_Type ("Recoverable problems only"));
      Log_Level_Options.Set_Value_Description (Error, To_String_Type ("Fatal, unrecoverable failures"));
      --  Info is deliberately left without a description to show that
      --  undescribed values are still listed, with an empty description column.

      declare
         Log_Level_Option : constant Args.Argument_Access :=
           Log_Level_Options.Create_Option
             (Long_Name   => To_String_Type ("log-level"),
              Short_Name  => 'L',
              Description => To_String_Type ("Log level"),
              Default     => Info);
      begin
         Args.Set_Category (Log_Level_Option.all, Output_Cat_Storage'Access);
         Root.Add_Option (App, Log_Level_Option);
      end;

      Root.Add_Flag
        (App,
         Args.New_Flag
           (Long_Name   => To_String_Type ("verbose"),
            Short_Name  => 'v',
            Description => To_String_Type ("Enable verbose diagnostic output"),
            Category    => Output_Cat_Storage'Access));

      Root.Add_Subcommand (App, Serve_Cmd, null);

      return App;
   end Build_Demo_App;

   procedure Scenario_1_Default_Rendering is
      App       : constant Root.Root_Command_Access := Build_Demo_App;
      Help_Text : String_Type;
   begin
      Print_Banner ("Scenario 1: Default Rendering (Width => 80)");
      Help_Text := Root.Generate_Help (App, Width => 80);
      IO.Put_Line (To_Latin_1 (Help_Text));
   end Scenario_1_Default_Rendering;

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

   procedure Scenario_3_Hide_Sections is

      use Hlp;

      App       : constant Root.Root_Command_Access := Build_Demo_App;
      Help_Text : String_Type;
   begin
      Print_Banner ("Scenario 3: Hide Sections (Options, Epilogue)");
      Root.Hide_Section (App, Section_Options);
      Root.Hide_Section (App, Section_Epilogue);
      IO.Put_Line ("--- Hidden rendering (Options, Epilogue) ---");
      Help_Text := Root.Generate_Help (App, Width => 80);
      IO.Put_Line (To_Latin_1 (Help_Text));
      Root.Show_Section (App, Section_Epilogue);
      IO.Put_Line ("--- After Show_Section (Epilogue) ---");
      Help_Text := Root.Generate_Help (App, Width => 80);
      IO.Put_Line (To_Latin_1 (Help_Text));
      IO.Put_Line ("(Epilogue section restored via Show_Section)");
   end Scenario_3_Hide_Sections;

   --  A box exactly Width columns wide; the (ASCII) description is word-wrapped
   --  inside it, one "| ... |" line per wrapped line. A blank line follows the
   --  box, as it follows the default Description section.
   --  v2 contract: pulls the section through the help facade and returns a
   --  Terminal_Buffer.
   function Ascii_Box_Description_Renderer
     (Document : Hlp.Help_Document; Section : Hlp.Section_Index) return Term.Terminal_Buffer
   is
      Width    : constant Positive := Hlp.Document_Width (Document);
      Title    : constant String := "+--- Description ";
      Inner    : constant Positive := Positive'Max (Width - 4, 10);
      Top_Line : constant String := Title & String'(1 .. Inner + 3 - Title'Length => '-') & "+";
      Bot_Line : constant String := "+" & String'(1 .. Inner + 2 => '-') & "+";

      --  "| " & Line padded to Inner columns & " |" & LF
      function Boxed (Line : String) return String
      is ("| " & Line & String'(1 .. Inner - Line'Length => ' ') & " |" & ASCII.LF);

      --  Greedy word wrap of Text into lines of at most Inner columns.
      function Wrapped (Text : String) return String;

      function Wrapped (Text : String) return String is
         First : Positive := Text'First;
         Last  : Natural;
      begin
         while First <= Text'Last and then Text (First) = ' ' loop
            First := First + 1;
         end loop;
         if First > Text'Last then
            return "";
         end if;
         if Text'Last - First + 1 <= Inner then
            return Boxed (Text (First .. Text'Last));
         end if;
         Last := First + Inner - 1;
         while Last >= First and then Text (Last + 1) /= ' ' loop
            Last := Last - 1;
         end loop;
         if Last < First then
            Last := First + Inner - 1;
         end if;
         return Boxed (Text (First .. Last)) & Wrapped (Text (Last + 1 .. Text'Last));
      end Wrapped;
   begin
      if Hlp.Content_Kind_Of (Document, Section) = Hlp.Content_Free_Text then
         return
           Term.Plain
             (To_String_Type
                (Top_Line
                 & ASCII.LF
                 & Wrapped (To_Latin_1 (Hlp.Text_Of (Document, Section)))
                 & Bot_Line
                 & ASCII.LF
                 & ASCII.LF));
      else
         return Hlp.Renderer.Render_Section (Document, Section);
      end if;
   end Ascii_Box_Description_Renderer;

   procedure Scenario_4_Custom_Section_Renderer is

      use Hlp;

      App       : constant Root.Root_Command_Access := Build_Demo_App;
      Help_Text : String_Type;
   begin
      Print_Banner ("Scenario 4: Custom Section Renderer (ASCII box for Description)");
      Root.Set_Section_Renderer (App, Section_Description, Ascii_Box_Description_Renderer'Access);
      IO.Put_Line ("--- Boxed rendering ---");
      Help_Text := Root.Generate_Help (App, Width => 80);
      IO.Put_Line (To_Latin_1 (Help_Text));
      Root.Clear_Section_Renderer (App, Section_Description);
      IO.Put_Line ("--- After Clear_Section_Renderer (default rendering) ---");
      Help_Text := Root.Generate_Help (App, Width => 80);
      IO.Put_Line (To_Latin_1 (Help_Text));
      IO.Put_Line ("(Renderer cleared -- default rendering restored)");
   end Scenario_4_Custom_Section_Renderer;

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
            & Ada.Strings.Fixed.Trim (Integer'Image (Output_Priority), Ada.Strings.Left)
            & "  Connection priority: "
            & Ada.Strings.Fixed.Trim (Integer'Image (Connection_Priority), Ada.Strings.Left));
      end;
   end Scenario_5_Group_Display_Priority;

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

   procedure Scenario_7_String_Type_Output is
      App         : constant Root.Root_Command_Access := Build_Demo_App;
      Help_String : constant String_Type := Root.Generate_Help (App);
   begin
      Print_Banner ("Scenario 7: String_Type Generate_Help Output");
      IO.Put_Line
        ("(String_Type length: "
         & Ada.Strings.Fixed.Trim (Natural'Image (Code_Point_Length (Help_String)), Ada.Strings.Left)
         & " chars)");
      IO.Put_Line (To_Latin_1 (Help_String));
   end Scenario_7_String_Type_Output;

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
