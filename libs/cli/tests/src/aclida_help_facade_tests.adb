with Ada.Strings.Unbounded;
with Aclida.Style;
with Aclida.Terminal;
with String_Types;
with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;
-------------------------------------------------------------------------------
--  Aclida_Help_Facade_Tests - Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-002)
--    @relation(FUNC-HELP-004)
--    @relation(FUNC-ENV-010)

with Ada.Assertions;
with Ada.Strings.Fixed;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Builder;
with Aclida.CLI.Help.Builder.Test_Seam;
with Aclida.CLI.Help.Layout;
with Aclida.CLI.Help.Renderer;
with Aclida.CLI.Help.Test_Seam;
with Aclida.CLI.Types.Constrained.Strings;
with Termicap.Capabilities;
with Termicap.Color;

with Aclida_Occurrence_Test_Support;
with Aclida_Test_Terminal;

package body Aclida_Help_Facade_Tests is
   type Text_Access is access Aclida.UTF_8.UTF_8_String;

   function Words_Of (A1, A2 : Aclida.UTF_8.UTF_8_String) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (2);
   begin
      Aclida.Containers.String_Vectors.Append (Result, A1);
      Aclida.Containers.String_Vectors.Append (Result, A2);
      return Result;
   end Words_Of;

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Cmd renames Aclida.CLI.Command;
   package Help renames Aclida.CLI.Help;
   package Builder renames Aclida.CLI.Help.Builder;
   package Builder_Seam renames Aclida.CLI.Help.Builder.Test_Seam;
   package Doc_Seam renames Aclida.CLI.Help.Test_Seam;
   package Lay renames Aclida.CLI.Help.Layout;
   package Renderer renames Aclida.CLI.Help.Renderer;
   package Term renames Aclida_Test_Terminal;
   package Args renames Aclida.CLI.Arguments;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   use type Help.Section_Kind;
   use type Help.Section_Content_Kind;
   use type Root.Root_Command_Access;
   use type Term.Terminal_Buffer;
   use type Termicap.Color.Color_Level;

   --  Maximum-configuration bound of libs/cli/alire.toml (Max_Annotations
   --  _Per_Entry last = 32); the probe asserts the public types stay under
   --  8 KiB with it.
   Max_Config_Annotations : constant := 32;

   ---------------------------------------------------------------------------
   --  Fixture state and library-level renderers (Renderer_Func has
   --  library-level accessibility).
   ---------------------------------------------------------------------------

   Facade_Renderer_Error : exception;

   Last_Sub_Id : Cmd.Command_Id := Cmd.Command_Id'First;

   Last_Section_Kind : Help.Section_Kind := Help.Section_Custom;
   Last_Width        : Natural := 0;
   Last_Is_Built     : Boolean := False;
   Renderer_Calls    : Natural := 0;
   Observed_Allocs   : Natural := 0;

   Nested_Depth     : Natural := 0;
   Saved_Root       : Root.Root_Command_Access := null;
   Nested_Sub_Id    : Cmd.Command_Id := Cmd.Command_Id'First;
   Inside_Before    : Natural := 0;
   Inside_After     : Natural := 0;
   Nested_Non_Empty : Boolean := False;

   Connection_Cat : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Connection:", Description => "Options that control how the tool connects.");
   Output_Cat     : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Output:", Description => "Options that control output verbosity.");
   Env_Cat        : aliased constant Args.Category_Description :=
     Args.Make_Category
       (Name => "Environment variables:", Description => "Additional info line for the environment section.");
   Alpha_Cat      : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Alpha:", Description => "Alpha options.");
   Beta_Cat       : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Beta:", Description => "Beta options.");

   --  Measured objects for llr_12_help.27 (library level, a few KB).
   Annotations_Max    : Help.Annotation_List (Help.Max_Annotations_Per_Entry);
   Annotations_Config : Help.Annotation_List (Max_Config_Annotations);

   Free_Text_Kinds       : constant array (1 .. 4) of Help.Section_Kind :=
     [Help.Section_Header, Help.Section_Usage, Help.Section_Description, Help.Section_Epilogue];
   Definition_List_Kinds : constant array (1 .. 3) of Help.Section_Kind :=
     [Help.Section_Positional_Arguments, Help.Section_Examples, Help.Section_Exit_Codes];
   Group_List_Kinds      : constant array (1 .. 3) of Help.Section_Kind :=
     [Help.Section_Options, Help.Section_Subcommands, Help.Section_Environment_Variables];

   function Record_Desc_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Term.Terminal_Buffer is
   begin
      Last_Section_Kind := Help.Kind_Of (Document, Section);
      Last_Width := Help.Document_Width (Document);
      Last_Is_Built := Help.Is_Built (Document);
      return Aclida.Terminal.Plain (("CUSTOM-DESC" & ASCII.LF));
   end Record_Desc_Renderer;

   function Styled_Header_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Term.Terminal_Buffer
   is
      pragma Unreferenced (Section);
   begin
      return
        Aclida.Terminal.Styled (Help.Styles_Of (Document).Section_Header, "STYLED")
        & Aclida.Terminal.Plain ((String'(1 => ASCII.LF)));
   end Styled_Header_Renderer;

   function Empty_Desc_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Term.Terminal_Buffer
   is
      pragma Unreferenced (Document, Section);
   begin
      return Term.Empty_Buffer;
   end Empty_Desc_Renderer;

   function Counting_Examples_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Term.Terminal_Buffer
   is
      pragma Unreferenced (Document, Section);
   begin
      Renderer_Calls := Renderer_Calls + 1;
      return Aclida.Terminal.Plain (("COUNTED"));
   end Counting_Examples_Renderer;

   function Record_Alloc_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Term.Terminal_Buffer
   is
      pragma Unreferenced (Document, Section);
   begin
      Observed_Allocs := Builder_Seam.Live_Builder_Allocation_Count;
      return Aclida.Terminal.Plain (("ALLOC"));
   end Record_Alloc_Renderer;

   function Raising_Facade_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Term.Terminal_Buffer
   is
      pragma Unreferenced (Document, Section);
   begin
      raise Facade_Renderer_Error;
      return Term.Empty_Buffer;
   end Raising_Facade_Renderer;

   function Decoration_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Term.Terminal_Buffer is
   begin
      return
        Aclida.Terminal.Plain (("[[" & ASCII.LF))
        & Renderer.Render_Section (Document, Section)
        & Aclida.Terminal.Plain (("]]" & ASCII.LF));
   end Decoration_Renderer;

   function Nested_Desc_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Term.Terminal_Buffer
   is
      Ignored : Text_Access;
   begin
      if Nested_Depth = 0 and then Saved_Root /= null then
         Nested_Depth := 1;
         Inside_Before := Doc_Seam.Live_Document_Count;
         Ignored :=
           new Aclida.UTF_8.UTF_8_String'
             (String_Types.To_Latin_1
                (Root.Generate_Help (Root_Cmd => Saved_Root, Command_Id => Nested_Sub_Id, Width => 80)));
         Nested_Non_Empty := Ignored.all'Length > 0;
         Inside_After := Doc_Seam.Live_Document_Count;
         Nested_Depth := 0;
      end if;
      return Renderer.Render_Section (Document, Section);
   end Nested_Desc_Renderer;

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   function Contains (Source : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (Source, Pattern) > 0);

   function Image_Of (I : Positive) return String
   is (Ada.Strings.Fixed.Trim (Positive'Image (I), Ada.Strings.Both));

   function Root_Path (R : Root.Root_Command_Access) return Cmd.Command_Path is
      Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Cmd.Path_Vectors.Append (Path, Root.Get_Command_Id (R));
      return Path;
   end Root_Path;

   procedure Build_Doc (R : Root.Root_Command_Access; Doc : in out Help.Help_Document; Width : Positive := 100) is
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Root_Path (R),
         Use_Path   => True,
         Width      => Width,
         Document   => Doc);
   end Build_Doc;

   procedure Build_Sub_Doc
     (R : Root.Root_Command_Access; Id : Cmd.Command_Id; Doc : in out Help.Help_Document; Width : Positive := 100) is
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Id,
         Path       => Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth),
         Use_Path   => False,
         Width      => Width,
         Document   => Doc);
   end Build_Sub_Doc;

   --  The fixture of blueprint section 4.1: header metadata, a long
   --  description, two positionals, options in two categories (one
   --  prioritised), an inheritable option, a subcommand, an env-bound option
   --  plus an env-section info line, a declared exit code, an example and an
   --  epilogue.  No See Also.
   function Make_Facade_Root return Root.Root_Command_Access is
      R       : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "facadeapp", Description => "Facade fixture");
      Host    : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "host", Short_Name => 'H', Description => "Hostname");
      Quiet   : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "quiet", Short_Name => 'q', Description => "Suppress output");
      Verbose : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "verbose", Short_Name => 'v', Description => "Verbose output");
      Input   : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "input", Description => "Input file path");
      Output  : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "output", Description => "Output file path");
      Port    : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "port", Short_Name => 'p', Description => "Port to listen on");
      Env_Var : constant Args.Argument_Access :=
        String_Args.Create_Environment_Variable
          (Name => "APP_MODE", Description => "Application mode", Category => Env_Cat'Access);
      Serve   : Cmd.Command := Cmd.Make_Command ("serve", "Start the server");
   begin
      Root.Set_Version (R, (String_Types.To_String_Type ("1.2.3")));
      Root.Set_Authors (R, Words_Of ("Alice", "Bob"));
      Root.Set_Long_Description (R, "Extended description for the facade fixture.");
      Root.Add_Option (R, Input);
      Root.Add_Option (R, Output);
      Args.Set_Category (Host.all, Connection_Cat'Access);
      Args.Set_Category (Quiet.all, Output_Cat'Access);
      Root.Set_Option_Category_Display_Priority
        (Root => R, Category => (String_Types.To_String_Type ("Output:")), Priority => -1);
      Root.Add_Option (R, Host);
      Root.Add_Option (R, Quiet);
      Root.Add_Flag (R, Verbose);
      Args.Set_Env_Name (Port.all, "APP_PORT");
      Root.Add_Option (R, Port);
      Root.Set_Env_Section_In_Help (R, True);
      Root.Add_Environment_Variable (R, Env_Var);
      Root.Set_Show_Inherited_Options (R, True);
      Root.Add_Subcommand (Root => R, Cmd => Serve, Child_Id => Last_Sub_Id);
      Root.Add_Exit_Code (R, 5, "Configuration error");
      Root.Add_Example (R, Help.Make_Example (("Run it"), ("facadeapp run")));
      Root.Set_Epilogue (R, (String_Types.To_String_Type ("Epilogue text")));
      return R;
   end Make_Facade_Root;

   --  The Options-section entry whose left column contains Token (default
   --  when absent).
   function Find_Entry (Doc : Help.Help_Document; Section : Natural; Token : String) return Help.Definition_Entry is
      Result : Help.Definition_Entry;
   begin
      for G in 1 .. Help.Group_Count (Doc, Section) loop
         for I in 1 .. Help.Entry_Count (Doc, Section, G) loop
            if Ada.Strings.Fixed.Index ((Aclida.CLI.Help.Left_Column_Of (Help.Entry_At (Doc, Section, G, I))), Token)
              > 0
            then
               return Help.Entry_At (Doc, Section, G, I);
            end if;
         end loop;
      end loop;
      return Result;
   end Find_Entry;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Help_Facade_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Document-level queries (llr_12_help.22)
   ---------------------------------------------------------------------------

   procedure Set_Usage_First (R : Root.Root_Command_Access) is
      Order : constant Root.Section_Order_Array :=
        [Help.Section_Usage,
         Help.Section_Header,
         Help.Section_Description,
         Help.Section_Positional_Arguments,
         Help.Section_Options,
         Help.Section_Subcommands,
         Help.Section_Inherited_Options,
         Help.Section_Environment_Variables,
         Help.Section_Exit_Codes,
         Help.Section_Examples,
         Help.Section_See_Also,
         Help.Section_Epilogue,
         Help.Section_Custom];
   begin
      Root.Set_Section_Order (R, Order);
   end Set_Usage_First;

   procedure Test_Document_Queries (T : in out Help_Facade_Test) is
      --@covers llr_12_help.22
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc : Help.Help_Document;
   begin
      Build_Doc (R, Doc, 100);
      Assert (Help.Section_Count (Doc) > 0, "a built document has sections");
      Assert (Help.Section_Count (Doc) <= Help.Max_Sections, "Section_Count is bounded by Max_Sections");
      Assert (Help.Document_Width (Doc) = 100, "Document_Width returns the build width");
      Assert
        (Help.Application_Name (Doc) = Ada.Strings.Unbounded.To_String (Root.Get_Name (R)),
         "Application_Name returns the root name");
      Assert (Help.Kind_Of (Doc, 1) = Help.Section_Header, "the root document starts with the header");
      Help.Free (Doc);

      Set_Usage_First (R);
      Build_Doc (R, Doc, 100);
      Assert (Help.Kind_Of (Doc, 1) = Help.Section_Usage, "Kind_Of follows Set_Section_Order");
      Help.Free (Doc);
   end Test_Document_Queries;

   procedure Test_Find_Section_Present_And_Absent (T : in out Help_Facade_Test) is
      --@covers llr_12_help.22
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc : Help.Help_Document;
      Pos : Natural;
   begin
      Build_Doc (R, Doc);
      Pos := Help.Find_Section (Doc, Help.Section_Options);
      Assert (Pos > 0, "Find_Section finds the Options section");
      Assert (Help.Kind_Of (Doc, Pos) = Help.Section_Options, "the found position has the requested kind");
      Assert (Help.Has_Section (Doc, Help.Section_Options), "Has_Section agrees with Find_Section");
      Assert (Help.Find_Section (Doc, Help.Section_See_Also) = 0, "an absent section is 0");
      Assert (not Help.Has_Section (Doc, Help.Section_See_Also), "Has_Section is False for an absent section");
      Help.Free (Doc);

      Root.Hide_Section (R, Help.Section_Examples);
      Build_Doc (R, Doc);
      Assert (Help.Find_Section (Doc, Help.Section_Examples) = 0, "a hidden section is not in the document");
      Help.Free (Doc);
   end Test_Find_Section_Present_And_Absent;

   procedure Test_Index_Subtype_Bounds (T : in out Help_Facade_Test) is
      --@covers llr_12_help.22
      pragma Unreferenced (T);
   begin
      Assert
        (Help.Section_Index'First = 1 and then Help.Section_Index'Last = Help.Max_Sections, "Section_Index bounds");
      Assert
        (Help.Group_Index'First = 1 and then Help.Group_Index'Last = Help.Max_Groups_Per_Section, "Group_Index bounds");
      Assert
        (Help.Entry_Index'First = 1 and then Help.Entry_Index'Last = Help.Max_Entries_Per_Section,
         "Entry_Index bounds");
   end Test_Index_Subtype_Bounds;

   procedure Test_Document_Query_On_Unbuilt_Handle_Fails (T : in out Help_Facade_Test) is
      --@covers llr_12_help.22
      pragma Unreferenced (T);
      Raised : Boolean := False;
      R      : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc    : Help.Help_Document;
   begin
      Assert (not Help.Is_Built (Doc), "a default handle is not built");
      begin
         declare
            N : constant Natural := Help.Section_Count (Doc);
            pragma Unreferenced (N);
         begin
            null;
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised := True;
      end;
      Assert (Raised, "Section_Count on a never-built handle fails its precondition");

      Build_Doc (R, Doc);
      Help.Free (Doc);
      Raised := False;
      begin
         declare
            N : constant Natural := Help.Section_Count (Doc);
            pragma Unreferenced (N);
         begin
            null;
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised := True;
      end;
      Assert (Raised, "Section_Count on a freed handle fails its precondition");
   end Test_Document_Query_On_Unbuilt_Handle_Fails;

   procedure Test_Kind_Of_Past_Count_Fails (T : in out Help_Facade_Test) is
      --@covers llr_12_help.22
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc    : Help.Help_Document;
      Raised : Boolean := False;
   begin
      Build_Doc (R, Doc);
      if Help.Section_Count (Doc) < Help.Max_Sections then
         begin
            declare
               K : constant Help.Section_Kind := Help.Kind_Of (Doc, Help.Section_Count (Doc) + 1);
               pragma Unreferenced (K);
            begin
               null;
            end;
         exception
            when Ada.Assertions.Assertion_Error =>
               Raised := True;
         end;
         Assert (Raised, "Kind_Of past Section_Count fails its precondition");
      end if;
      Help.Free (Doc);
   end Test_Kind_Of_Past_Count_Fails;

   ---------------------------------------------------------------------------
   --  Section-level queries (llr_12_help.23)
   ---------------------------------------------------------------------------

   procedure Test_Section_Titles (T : in out Help_Facade_Test) is
      --@covers llr_12_help.23
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc : Help.Help_Document;
      Pos : Natural;
   begin
      Build_Doc (R, Doc);
      for Kind of Free_Text_Kinds loop
         Pos := Help.Find_Section (Doc, Kind);
         if Pos > 0 then
            Assert ((Help.Title_Of (Doc, Pos) = ""), "free-text sections have no stored title");
         end if;
      end loop;
      Pos := Help.Find_Section (Doc, Help.Section_Options);
      Assert (Pos > 0, "the fixture has an Options section");
      Assert ((Help.Title_Of (Doc, Pos)) = "Options:", "the Options title is stored");
      Assert ((Help.Description_Of (Doc, Pos) = ""), "Options has no description");
      Help.Free (Doc);
   end Test_Section_Titles;

   procedure Test_Env_Section_Description_Via_Facade (T : in out Help_Facade_Test) is
      --@covers llr_12_help.23 llr_17_env.19
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc   : Help.Help_Document;
      Pos   : Natural;
      Found : Boolean := False;
   begin
      Build_Doc (R, Doc);
      Pos := Help.Find_Section (Doc, Help.Section_Environment_Variables);
      if Pos > 0 then
         if Contains ((Help.Description_Of (Doc, Pos)), "Additional info line") then
            Found := True;
         end if;
         for G in 1 .. Help.Group_Count (Doc, Pos) loop
            if Contains ((Help.Group_Description (Doc, Pos, G)), "Additional info line") then
               Found := True;
            end if;
         end loop;
      end if;
      Assert (Found, "the env-section info line is reachable through the facade");
      Help.Free (Doc);
   end Test_Env_Section_Description_Via_Facade;

   procedure Test_Section_Content_Kinds (T : in out Help_Facade_Test) is
      --@covers llr_12_help.23
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc : Help.Help_Document;
      Pos : Natural;
   begin
      Build_Doc (R, Doc);
      for Kind of Free_Text_Kinds loop
         Pos := Help.Find_Section (Doc, Kind);
         if Pos > 0 then
            Assert (Help.Content_Kind_Of (Doc, Pos) = Help.Content_Free_Text, "free-text section kind");
         end if;
      end loop;
      for Kind of Definition_List_Kinds loop
         Pos := Help.Find_Section (Doc, Kind);
         if Pos > 0 then
            Assert (Help.Content_Kind_Of (Doc, Pos) = Help.Content_Definition_List, "definition-list section kind");
         end if;
      end loop;
      for Kind of Group_List_Kinds loop
         Pos := Help.Find_Section (Doc, Kind);
         if Pos > 0 then
            Assert (Help.Content_Kind_Of (Doc, Pos) = Help.Content_Group_List, "group-list section kind");
         end if;
      end loop;
      for I in 1 .. Help.Section_Count (Doc) loop
         Assert (Help.Is_Visible (Doc, I), "every section in the document is visible");
      end loop;
      Help.Free (Doc);
   end Test_Section_Content_Kinds;

   procedure Test_Free_Text_Queries (T : in out Help_Facade_Test) is
      --@covers llr_12_help.23
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc   : Help.Help_Document;
      Usage : Natural;
      Descr : Natural;
      Epil  : Natural;
   begin
      Build_Doc (R, Doc);
      Usage := Help.Find_Section (Doc, Help.Section_Usage);
      Descr := Help.Find_Section (Doc, Help.Section_Description);
      Epil := Help.Find_Section (Doc, Help.Section_Epilogue);
      Assert (Usage > 0 and then Contains ((Help.Text_Of (Doc, Usage)), "facadeapp"), "usage text names the program");
      if Descr > 0 then
         Assert (Help.Is_Wrapped_On_Render (Doc, Descr), "the description is wrapped on render");
      end if;
      if Epil > 0 then
         Assert (Help.Is_Wrapped_On_Render (Doc, Epil), "the epilogue is wrapped on render");
      end if;
      Help.Free (Doc);
   end Test_Free_Text_Queries;

   procedure Test_Group_Count_Normalised (T : in out Help_Facade_Test) is
      --@covers llr_12_help.23
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc   : Help.Help_Document;
      Usage : Natural;
      Args  : Natural;
      Opts  : Natural;
   begin
      Build_Doc (R, Doc);
      Usage := Help.Find_Section (Doc, Help.Section_Usage);
      Args := Help.Find_Section (Doc, Help.Section_Positional_Arguments);
      Opts := Help.Find_Section (Doc, Help.Section_Options);
      if Usage > 0 then
         Assert (Help.Group_Count (Doc, Usage) = 0, "a free-text section exposes no group");
      end if;
      if Args > 0 then
         Assert (Help.Group_Count (Doc, Args) = 1, "a definition-list section exposes one group");
      end if;
      Assert (Opts > 0, "the fixture has an Options section");
      Assert (Help.Group_Count (Doc, Opts) = 3, "the Options section exposes uncategorised + 2 categories");
      Assert (Help.Group_Count (Doc, Opts) <= Help.Max_Groups_Per_Section, "Group_Count is bounded");
      Help.Free (Doc);
   end Test_Group_Count_Normalised;

   procedure Test_Text_Of_On_List_Section_Fails (T : in out Help_Facade_Test) is
      --@covers llr_12_help.23
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc    : Help.Help_Document;
      Pos    : Natural;
      Raised : Boolean := False;
   begin
      Build_Doc (R, Doc);
      Pos := Help.Find_Section (Doc, Help.Section_Options);
      begin
         declare
            S : constant Aclida.UTF_8.UTF_8_String := Help.Text_Of (Doc, Pos);
            pragma Unreferenced (S);
         begin
            null;
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised := True;
      end;
      Assert (Raised, "Text_Of on a list section fails its precondition");
      Help.Free (Doc);
   end Test_Text_Of_On_List_Section_Fails;

   ---------------------------------------------------------------------------
   --  Group-level and entry-level queries (llr_12_help.24)
   ---------------------------------------------------------------------------

   procedure Test_Definition_List_As_One_Group (T : in out Help_Facade_Test) is
      --@covers llr_12_help.24
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc : Help.Help_Document;
      Pos : Natural;
   begin
      Build_Doc (R, Doc);
      Pos := Help.Find_Section (Doc, Help.Section_Positional_Arguments);
      Assert (Pos > 0, "the fixture has positional arguments");
      Assert ((Help.Group_Title (Doc, Pos, 1) = ""), "the virtual group has no title");
      Assert ((Help.Group_Description (Doc, Pos, 1) = ""), "the virtual group has no description");
      Assert (Help.Group_Display_Priority (Doc, Pos, 1) = 0, "the virtual group priority is 0");
      Assert (Help.Group_Overflow_Count (Doc, Pos, 1) = 0, "the virtual group has no overflow");
      Assert (not Help.Is_Overflow_Group (Doc, Pos, 1), "the virtual group is not the overflow group");
      Assert (Help.Entry_Count (Doc, Pos, 1) = 2, "the two positionals are two entries");
      Help.Free (Doc);
   end Test_Definition_List_As_One_Group;

   procedure Test_Group_List_Order_And_Metadata (T : in out Help_Facade_Test) is
      --@covers llr_12_help.24 llr_17_env.20
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc : Help.Help_Document;
      Pos : Natural;
   begin
      Build_Doc (R, Doc);
      Pos := Help.Find_Section (Doc, Help.Section_Options);
      Assert (Pos > 0, "the fixture has options");
      Assert (Help.Group_Count (Doc, Pos) = 3, "three option groups");
      Assert ((Help.Group_Title (Doc, Pos, 1) = ""), "the uncategorised group comes first");
      Assert ((Help.Group_Title (Doc, Pos, 2)) = "Output:", "the prioritised category comes second");
      Assert (Help.Group_Display_Priority (Doc, Pos, 2) = -1, "the display priority is exposed");
      Assert
        ((Help.Group_Description (Doc, Pos, 2)) = "Options that control output verbosity.",
         "the category description is exposed");
      Assert ((Help.Group_Title (Doc, Pos, 3)) = "Connection:", "the remaining category is last");
      Help.Free (Doc);
   end Test_Group_List_Order_And_Metadata;

   --  Sort_Groups_In_Place branches: an uncategorised group declared after
   --  categories moves to the front, and equal priorities order by title.
   procedure Test_Group_Order_Ties_And_Middle_Uncategorised (T : in out Help_Facade_Test) is
      --@covers llr_12_help.24
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "orderapp", Description => "Order fixture");
      Beta  : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "beta", Description => "Beta option");
      Loose : constant Args.Flag_Access := Args.New_Flag (Long_Name => "loose", Description => "Uncategorised flag");
      Alpha : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "alpha", Description => "Alpha option");
      Doc   : Help.Help_Document;
      Pos   : Natural;
   begin
      Args.Set_Category (Beta.all, Beta_Cat'Access);
      Args.Set_Category (Alpha.all, Alpha_Cat'Access);
      Root.Add_Option (R, Beta);
      Root.Add_Flag (R, Loose);
      Root.Add_Option (R, Alpha);
      Build_Doc (R, Doc);
      Pos := Help.Find_Section (Doc, Help.Section_Options);
      Assert (Pos > 0, "the fixture has options");
      Assert (Help.Group_Count (Doc, Pos) = 3, "the uncategorised group plus two categories");
      Assert ((Help.Group_Title (Doc, Pos, 1) = ""), "the uncategorised group moves to the front");
      Assert ((Help.Group_Title (Doc, Pos, 2)) = "Alpha:", "equal priorities order categories by title");
      Assert ((Help.Group_Title (Doc, Pos, 3)) = "Beta:", "the later title sorts last");
      Help.Free (Doc);
   end Test_Group_Order_Ties_And_Middle_Uncategorised;

   --  llr_17_env.22: with Pin_First the reserved option-env group stays at
   --  index 1 and the uncategorised group follows; unpinned, the
   --  uncategorised group moves first.
   procedure Test_Env_Section_Pinned_Reserved_Group (T : in out Help_Facade_Test) is
      --@covers llr_17_env.22
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "pinapp", Description => "Pinned fixture");
      Port : constant Args.Argument_Access := String_Args.Create_Option (Long_Name => "port", Description => "Port");
      Mode : constant Args.Argument_Access :=
        String_Args.Create_Environment_Variable (Name => "APP_MODE", Description => "Application mode");
      Doc  : Help.Help_Document;
      Pos  : Natural;
   begin
      Args.Set_Env_Name (Port.all, "APP_PORT");
      Root.Add_Option (R, Port);
      Root.Set_Env_Section_In_Help (R, True);
      Root.Set_Show_Option_Env_In_Env_Section (R, True);
      Root.Add_Environment_Variable (R, Mode);

      Build_Doc (R, Doc);
      Pos := Help.Find_Section (Doc, Help.Section_Environment_Variables);
      Assert (Pos > 0, "the environment section is shown");
      Assert (Help.Group_Count (Doc, Pos) = 2, "the reserved option-env group and the uncategorised group");
      Assert ((Help.Group_Title (Doc, Pos, 1) /= ""), "the pinned reserved group stays first");
      Assert ((Help.Group_Title (Doc, Pos, 2) = ""), "the uncategorised group follows the pin");
      Help.Free (Doc);

      Root.Set_Option_Env_Category_Pinned_First (R, False);
      Build_Doc (R, Doc);
      Pos := Help.Find_Section (Doc, Help.Section_Environment_Variables);
      Assert ((Help.Group_Title (Doc, Pos, 1) = ""), "unpinned, the uncategorised group moves first");
      Help.Free (Doc);
   end Test_Env_Section_Pinned_Reserved_Group;

   procedure Test_Entry_At_Round_Trips (T : in out Help_Facade_Test) is
      --@covers llr_12_help.24
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc  : Help.Help_Document;
      Args : Natural;
      Opts : Natural;
      E    : Help.Definition_Entry;
   begin
      Build_Doc (R, Doc);
      Args := Help.Find_Section (Doc, Help.Section_Positional_Arguments);
      Opts := Help.Find_Section (Doc, Help.Section_Options);
      if Args > 0 then
         E := Help.Entry_At (Doc, Args, 1, 1);
         Assert
           (Contains ((Aclida.CLI.Help.Left_Column_Of (E)), "input")
            or else Contains ((Aclida.CLI.Help.Left_Column_Of (E)), "INPUT"),
            "the first positional entry is the first declared argument");
      end if;
      if Opts > 0 then
         E := Find_Entry (Doc, Opts, "--host");
         Assert
           (Contains ((Aclida.CLI.Help.Right_Column_Of (E)), "Hostname"), "the --host entry carries its description");
         E := Find_Entry (Doc, Opts, "--port");
         Assert
           (Natural (Help.Annotation_Vectors.Length (E.Annotations)) > 0,
            "the env-bound --port entry carries an annotation");
      end if;
      Help.Free (Doc);
   end Test_Entry_At_Round_Trips;

   procedure Test_Overflow_Group_Exposed (T : in out Help_Facade_Test) is
      --@covers llr_12_help.24
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc  : Help.Help_Document;
      Pos  : Natural;
      Last : Natural;
   begin
      --  One more category than Max_Groups_Per_Section forces the overflow group.
      for I in 1 .. Help.Max_Groups_Per_Section + 1 loop
         declare
            Cat : constant Args.Category_Access :=
              new Args.Category_Description'(Args.Make_Category (Name => "cat" & Image_Of (I), Description => ""));
            Opt : constant Args.Argument_Access :=
              String_Args.Create_Option (Long_Name => "opt" & Image_Of (I), Description => "");
         begin
            Args.Set_Category (Opt.all, Cat);
            Root.Add_Option (R, Opt);
         end;
      end loop;
      Build_Doc (R, Doc);
      Pos := Help.Find_Section (Doc, Help.Section_Options);
      if Pos > 0 then
         Last := Help.Group_Count (Doc, Pos);
         Assert (Last > 0, "the overflow document still has groups");
         Assert (Help.Is_Overflow_Group (Doc, Pos, Last), "the last group is the explicit overflow group");
      end if;
      Help.Free (Doc);

      --  One more entry than Max_Entries_Per_Section in one category.  A root
      --  is capped at MAX_DECLARATIONS, so the overflow is driven through the
      --  builder routing fixture (A7 item 5).
      Builder_Seam.Reset_Routing_Fixture;
      for I in 1 .. Help.Max_Entries_Per_Section + 1 loop
         declare
            E : Help.Definition_Entry;
         begin
            E.Columns := Aclida.CLI.Help.Entry_Texts.Make_Columns ("e" & Image_Of (I), "");
            Builder_Seam.Route_Entry
              (Title       => ("all:"),
               Description => (""),
               Priority    => 0,
               Def_Entry   => E,
               Limit       => Help.Max_Groups_Per_Section);
         end;
      end loop;
      Assert (Builder_Seam.Routed_Group_Count >= 1, "the entries-overflow fixture has a group");
      Assert (Builder_Seam.Routed_Group_At (1).Overflow_Count >= 1, "the dropped entries are counted");
      Assert
        (Builder_Seam.Routed_Group_At (1).Entry_Count = Help.Max_Entries_Per_Section, "the group is at entry capacity");
   end Test_Overflow_Group_Exposed;

   procedure Test_Entry_Count_Bounded (T : in out Help_Facade_Test) is
      --@covers llr_12_help.24
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc : Help.Help_Document;
   begin
      Build_Doc (R, Doc);
      for S in 1 .. Help.Section_Count (Doc) loop
         for G in 1 .. Help.Group_Count (Doc, S) loop
            declare
               --  A plain Natural, not Help.Entry_Total: the subtype already
               --  carries the bound, which would make the comparison
               --  statically true.
               Count : constant Natural := Help.Entry_Count (Doc, S, G);
            begin
               Assert (Count <= Help.Max_Entries_Per_Section, "Entry_Count is bounded by Max_Entries_Per_Section");
            end;
            for I in 1 .. Help.Entry_Count (Doc, S, G) loop
               declare
                  E : constant Help.Definition_Entry := Help.Entry_At (Doc, S, G, I);
                  pragma Unreferenced (E);
               begin
                  null;
               end;
            end loop;
         end loop;
      end loop;
      Help.Free (Doc);
   end Test_Entry_Count_Bounded;

   ---------------------------------------------------------------------------
   --  Renderer_Func v2 and materialisation (llr_12_help.21)
   ---------------------------------------------------------------------------

   procedure Test_Renderer_Receives_Handle_And_Position (T : in out Help_Facade_Test) is
      --@covers llr_12_help.21
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Facade_Root;
      Output : Text_Access;
   begin
      Root.Set_Section_Renderer (R, Help.Section_Description, Record_Desc_Renderer'Access);
      Output := new Aclida.UTF_8.UTF_8_String'(Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 77)));
      Assert (Contains ((Output.all), "CUSTOM-DESC"), "the custom renderer's output is emitted");
      Assert
        (not Contains ((Output.all), "Extended description for the facade fixture."),
         "the default description rendering is replaced");
      Assert (Last_Section_Kind = Help.Section_Description, "the renderer received the section position");
      Assert (Last_Width = 77, "Document_Width inside the renderer is the request width");
      Assert (Last_Is_Built, "the handle is built for the duration of the call");
   end Test_Renderer_Receives_Handle_And_Position;

   procedure Test_Renderer_Buffer_Materialised_With_Caps (T : in out Help_Facade_Test) is
      --@covers llr_12_help.21
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Make_Facade_Root;
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Buf      : constant Term.Terminal_Buffer :=
        Aclida.Terminal.Styled (Help.Default_Help_Styles.Section_Header, "STYLED")
        & Aclida.Terminal.Plain ((String'(1 => ASCII.LF)));
      Expected : constant Aclida.UTF_8.UTF_8_String :=
        Aclida.Terminal.Render_To_Text (Buf, Caps, Term.Resolve_Background_Mode (Buf, Caps));
      Output   : Text_Access;
   begin
      Root.Set_Section_Renderer (R, Help.Section_Description, Styled_Header_Renderer'Access);
      Output := new Aclida.UTF_8.UTF_8_String'(Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      Assert
        (Contains ((Output.all), (Expected)), "the styled buffer is materialised against the terminal capabilities");
      if Caps.Color = Termicap.Color.None then
         Assert (Contains ((Output.all), "STYLED"), "the buffer text survives colour-off");
         Assert
           (Ada.Strings.Fixed.Index ((Output.all), String'(1 => Character'Val (27))) = 0,
            "colour-off output carries no ESC");
      end if;
   end Test_Renderer_Buffer_Materialised_With_Caps;

   procedure Test_Renderer_Empty_Buffer_Renders_Nothing (T : in out Help_Facade_Test) is
      --@covers llr_12_help.21
      pragma Unreferenced (T);
      R1 : constant Root.Root_Command_Access := Make_Facade_Root;
      R2 : constant Root.Root_Command_Access := Make_Facade_Root;
   begin
      Root.Set_Section_Renderer (R1, Help.Section_Description, Empty_Desc_Renderer'Access);
      Root.Hide_Section (R2, Help.Section_Description);
      Assert
        ((Ada.Strings.Unbounded.To_String (Root.Generate_Help (R1, Width => 80)))
         = (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R2, Width => 80))),
         "an empty buffer renders nothing, like a hidden section");
   end Test_Renderer_Empty_Buffer_Renders_Nothing;

   procedure Test_Renderer_Not_Called_For_Hidden_Section (T : in out Help_Facade_Test) is
      --@covers llr_12_help.21
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Facade_Root;
   begin
      Renderer_Calls := 0;
      Root.Set_Section_Renderer (R, Help.Section_Examples, Counting_Examples_Renderer'Access);
      Root.Hide_Section (R, Help.Section_Examples);
      declare
         Output : constant Aclida.UTF_8.UTF_8_String :=
           Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80));
         pragma Unreferenced (Output);
      begin
         null;
      end;
      Assert (Renderer_Calls = 0, "the renderer is never called for a hidden section");
   end Test_Renderer_Not_Called_For_Hidden_Section;

   ---------------------------------------------------------------------------
   --  Render_Section (llr_12_help.25)
   ---------------------------------------------------------------------------

   procedure Test_Render_Section_Concatenation_Equals_Plain_Render (T : in out Help_Facade_Test) is
      --@covers llr_12_help.25
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc    : Help.Help_Document;
      Concat : String_Types.String_Type := String_Types.Empty_String;
   begin
      Build_Sub_Doc (R, Last_Sub_Id, Doc);
      for I in 1 .. Help.Section_Count (Doc) loop
         Concat :=
           String_Types.To_String_Type
             (Ada.Strings.Unbounded.To_String (Concat) & Aclida.Terminal.Text (Renderer.Render_Section (Doc, I)));
      end loop;
      Assert
        ((Ada.Strings.Unbounded.To_String (Concat)) = (Aclida.Style.Strip_Ansi (Renderer.Render (Doc))),
         "the concatenated per-section renders equal the plain render");
      Help.Free (Doc);
   end Test_Render_Section_Concatenation_Equals_Plain_Render;

   procedure Test_Render_Section_Unstyled (T : in out Help_Facade_Test) is
      --@covers llr_12_help.25
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc : Help.Help_Document;
   begin
      Build_Doc (R, Doc);
      for I in 1 .. Help.Section_Count (Doc) loop
         declare
            B : constant Term.Terminal_Buffer := Renderer.Render_Section (Doc, I);
         begin
            Assert (Aclida_Test_Terminal.Span_Count (B) = 0, "Render_Section adds no style span");
            Assert
              (Ada.Strings.Fixed.Index ((Aclida.Terminal.Text (B)), String'(1 => Character'Val (27))) = 0,
               "Render_Section text carries no ESC");
         end;
      end loop;
      Help.Free (Doc);
   end Test_Render_Section_Unstyled;

   procedure Test_Render_Section_Ignores_Override (T : in out Help_Facade_Test) is
      --@covers llr_12_help.25
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc  : Help.Help_Document;
      Pos  : Natural;
      Text : Text_Access;
   begin
      Root.Set_Section_Renderer (R, Help.Section_Description, Record_Desc_Renderer'Access);
      Build_Doc (R, Doc);
      Pos := Help.Find_Section (Doc, Help.Section_Description);
      Assert (Pos > 0, "the fixture has a description section");
      Text := new Aclida.UTF_8.UTF_8_String'(Aclida.Terminal.Text (Renderer.Render_Section (Doc, Pos)));
      Assert
        (Contains ((Text.all), "Extended description for the facade fixture."), "Render_Section renders the default");
      Assert (not Contains ((Text.all), "CUSTOM-DESC"), "Render_Section ignores an installed override");
      Help.Free (Doc);
   end Test_Render_Section_Ignores_Override;

   procedure Test_Render_Section_Decoration (T : in out Help_Facade_Test) is
      --@covers llr_12_help.25
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Facade_Root;
      Output : Text_Access;
   begin
      Root.Set_Section_Renderer (R, Help.Section_Options, Decoration_Renderer'Access);
      Output := new Aclida.UTF_8.UTF_8_String'(Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      Assert (Contains ((Output.all), "[["), "the decoration opener is emitted");
      Assert (Contains ((Output.all), "--host"), "the decorated section's default content is emitted");
      Assert (Contains ((Output.all), "]]"), "the decoration closer is emitted");
      Assert
        (Ada.Strings.Fixed.Index ((Output.all), "[[") < Ada.Strings.Fixed.Index ((Output.all), "--host")
         and then Ada.Strings.Fixed.Index ((Output.all), "--host") < Ada.Strings.Fixed.Index ((Output.all), "]]"),
         "the decoration wraps the section in order");
   end Test_Render_Section_Decoration;

   procedure Test_Render_Section_Default_Options_Format (T : in out Help_Facade_Test) is
      --@covers llr_12_help.25
      pragma Unreferenced (T);
      R                 : constant Root.Root_Command_Access := Make_Facade_Root;
      Doc               : Help.Help_Document;
      Pos               : Natural;
      Config            : Root.Options_Format_Config;
      Section_Text      : Text_Access;
      Default_Output    : Text_Access;
      Configured_Output : Text_Access;
   begin
      --  A configuration that keeps only the long flag: the configured
      --  Options block loses the short flag and every description, so it is
      --  observably different from the default two-column format.
      Config.Length := 1;
      Config.Fields (1) :=
        (Field     => Root.Field_Long_Flag,
         Placement => Root.Placement_Left,
         Separator => (String_Types.To_String_Type (" ")));
      Assert
        (Aclida.CLI.Types.Validation_Results.Is_Ok (Root.Set_Options_Format_Config (R, Config)),
         "Set_Options_Format_Config must store a valid configuration");
      Build_Doc (R, Doc);
      Pos := Help.Find_Section (Doc, Help.Section_Options);
      Assert (Pos > 0, "the fixture has options");

      Section_Text := new Aclida.UTF_8.UTF_8_String'(Aclida.Terminal.Text (Renderer.Render_Section (Doc, Pos)));

      --  (a) Render_Section renders the DEFAULT options format: its text is
      --  exactly the Options slice of the default (no-root) rendering, which
      --  keeps the short flag and the description column.
      Default_Output := new Aclida.UTF_8.UTF_8_String'(Aclida.Style.Strip_Ansi (Renderer.Render (Doc)));
      Assert
        (Contains ((Default_Output.all), (Section_Text.all)),
         "Render_Section text is the Options slice of the default rendering");
      Assert (Contains ((Section_Text.all), "-H, --host"), "the default format keeps the short flag");
      Assert (Contains ((Section_Text.all), "Hostname"), "the default format keeps the description column");

      --  (b) the configured root renders a different Options block: only the
      --  long flags survive, so the default slice is absent and the
      --  description column is gone.
      Configured_Output :=
        new Aclida.UTF_8.UTF_8_String'
          (Aclida.Style.Strip_Ansi (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80))));
      Assert
        (not Contains ((Configured_Output.all), (Section_Text.all)),
         "the configured root does not render the default Options block");
      Assert (not Contains ((Configured_Output.all), "Hostname"), "the configured root drops the description column");
      Help.Free (Doc);
   end Test_Render_Section_Default_Options_Format;

   ---------------------------------------------------------------------------
   --  Handle lifetime and nested generation (llr_12_help.26)
   ---------------------------------------------------------------------------

   procedure Test_Nested_Generate_Help_From_Renderer (T : in out Help_Facade_Test) is
      --@covers llr_12_help.26
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Make_Facade_Root;
      Baseline : Natural;
      Output   : Text_Access;
   begin
      Baseline := Doc_Seam.Live_Document_Count;
      Saved_Root := R;
      Nested_Sub_Id := Last_Sub_Id;
      Nested_Depth := 0;
      Root.Set_Section_Renderer (R, Help.Section_Options, Nested_Desc_Renderer'Access);
      Output := new Aclida.UTF_8.UTF_8_String'(Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      Assert (Output.all'Length > 0, "the outer rendering produced output");
      Assert (Nested_Non_Empty, "the nested help generated inside the renderer is non-empty");
      Assert
        (Inside_Before = Baseline + 1 and then Inside_After = Baseline + 1,
         "the nested generation releases its own document while the outer one stays live");
      Assert (Doc_Seam.Live_Document_Count = Baseline, "the outer document is released after rendering");
      Saved_Root := null;
   end Test_Nested_Generate_Help_From_Renderer;

   ---------------------------------------------------------------------------
   --  Public type bound (llr_12_help.27)
   ---------------------------------------------------------------------------

   procedure Test_Public_Help_Types_Within_8KiB (T : in out Help_Facade_Test) is
      --@covers llr_12_help.27
      pragma Unreferenced (T);
   begin
      Assert (Help.Help_Document'Size / 8 <= 8192, "Help_Document at most 8 KiB");
      Assert (Help.Definition_Entry'Size / 8 <= 8192, "Definition_Entry at most 8 KiB");
      Assert (Help.Annotation'Size / 8 <= 8192, "Annotation at most 8 KiB");
      Assert (Annotations_Max'Size / 8 <= 8192, "Annotation_List at maximum config at most 8 KiB");
      Assert (Help.Example_Entry'Size / 8 <= 8192, "Example_Entry at most 8 KiB");
      Assert (Help.Help_Layout'Size / 8 <= 8192, "Help_Layout at most 8 KiB");
      Assert (Help.Help_Styles'Size / 8 <= 8192, "Help_Styles at most 8 KiB");
      Assert (Term.Terminal_Buffer'Size / 8 <= 8192, "Terminal_Buffer at most 8 KiB");
      Assert (Annotations_Config'Size / 8 <= 8192, "Annotation_List at the probe config at most 8 KiB");
      Assert
        ((Help.Definition_Entry'Size - Annotations_Max'Size + Annotations_Config'Size) / 8 <= 8192,
         "the worst configured Definition_Entry is at most 8 KiB");
   end Test_Public_Help_Types_Within_8KiB;

   ---------------------------------------------------------------------------
   --  Private help surface (llr_12_help.28)
   --
   --  The compile-time negative probes in check_help_surface.sh are the
   --  primary evidence; this routine verifies the public primitives that
   --  remain usable in their place.
   ---------------------------------------------------------------------------

   procedure Test_Layout_Public_Primitives_Only (T : in out Help_Facade_Test) is
      --@covers llr_12_help.28
      pragma Unreferenced (T);
   begin
      Assert (Lay.Percent_Of (100, 40) = 40, "Percent_Of stays public");
      Assert (Lay.Word_Wrap ("one two", 3)'Length > 0, "Word_Wrap stays public");
      Assert (Lay.Hanging_Wrap ("one two", 8, 2)'Length > 0, "Hanging_Wrap stays public");
      Assert (Lay.Wrap_Lines ("one two", 3)'Length > 0, "Wrap_Lines stays public");
      Assert (Lay.Pad_Right ("ab", 4) = "ab  ", "Pad_Right stays public");
   end Test_Layout_Public_Primitives_Only;

   ---------------------------------------------------------------------------
   --  In-place builder construction (llr_12_help.29)
   ---------------------------------------------------------------------------

   procedure Test_Repeated_Builds_Leave_No_Builder_Allocation (T : in out Help_Facade_Test) is
      --@covers llr_12_help.29
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Make_Facade_Root;
      Sub      : constant Cmd.Command_Id := Last_Sub_Id;
      Baseline : Natural;
      Doc      : Help.Help_Document;
   begin
      Baseline := Doc_Seam.Live_Document_Count;
      for Iter in 1 .. 5 loop
         Build_Doc (R, Doc);
         Assert (Builder_Seam.Live_Builder_Allocation_Count = 0, "a root build leaves no builder allocation");
         Assert (Doc_Seam.Live_Document_Count = Baseline + 1, "the built document is live until freed");
         Help.Free (Doc);
         Assert (Doc_Seam.Live_Document_Count = Baseline, "Free releases the document");
      end loop;
      for Iter in 1 .. 5 loop
         Build_Sub_Doc (R, Sub, Doc);
         Assert (Builder_Seam.Live_Builder_Allocation_Count = 0, "a sub-command build leaves no builder allocation");
         Help.Free (Doc);
         Assert (Doc_Seam.Live_Document_Count = Baseline, "Free releases the sub-command document");
      end loop;
      for Iter in 1 .. 5 loop
         declare
            Output : constant Aclida.UTF_8.UTF_8_String :=
              Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80));
            pragma Unreferenced (Output);
         begin
            null;
         end;
         Assert (Builder_Seam.Live_Builder_Allocation_Count = 0, "Generate_Help leaves no builder allocation");
         Assert (Doc_Seam.Live_Document_Count = Baseline, "Generate_Help releases its document");
      end loop;
   end Test_Repeated_Builds_Leave_No_Builder_Allocation;

   procedure Test_Builder_Temporaries_Released_Before_Render (T : in out Help_Facade_Test) is
      --@covers llr_12_help.29
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Facade_Root;
   begin
      Observed_Allocs := Natural'Last;
      Root.Set_Section_Renderer (R, Help.Section_Options, Record_Alloc_Renderer'Access);
      declare
         Output : constant Aclida.UTF_8.UTF_8_String :=
           Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80));
         pragma Unreferenced (Output);
      begin
         null;
      end;
      Assert
        (Observed_Allocs = 0,
         "no builder temporary survives into the render callback (observed" & Natural'Image (Observed_Allocs) & ")");
   end Test_Builder_Temporaries_Released_Before_Render;

   procedure Test_Raising_Renderer_Leaves_No_Builder_Allocation (T : in out Help_Facade_Test) is
      --@covers llr_12_help.29 llr_12_help.26
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Make_Facade_Root;
      Baseline : constant Natural := Doc_Seam.Live_Document_Count;
      Raised   : Boolean := False;
   begin
      Root.Set_Section_Renderer (R, Help.Section_Options, Raising_Facade_Renderer'Access);
      begin
         declare
            Output : constant Aclida.UTF_8.UTF_8_String :=
              Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80));
            pragma Unreferenced (Output);
         begin
            null;
         end;
      exception
         when Facade_Renderer_Error =>
            Raised := True;
      end;
      Assert (Raised, "the renderer exception propagates unchanged");
      Assert (Doc_Seam.Live_Document_Count = Baseline, "the raising path releases the document");
      Assert (Builder_Seam.Live_Builder_Allocation_Count = 0, "the raising path releases every builder allocation");
   end Test_Raising_Renderer_Leaves_No_Builder_Allocation;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   --  A malformed UTF-8 option description (C3 followed by an ASCII byte) is
   --  refused at the description API (ADR-0045): the option keeps an empty
   --  description, and the help renders its row without the ill-formed octets.
   procedure Test_Help_Rejects_Malformed_Description (T : in out Help_Facade_Test) is
      --@covers none: TAG-GAP, llr_12_help.15 width and alignment are not asserted by this test
      pragma Unreferenced (T);
      Bad_Description : constant String := [Character'Val (16#C3#), '(', 'x'];
      R               : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "badapp", Description => "Malformed description fixture");
      Mode            : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "mode", Short_Name => 'm', Description => "");
   begin
      --  The description API takes UTF_8_String (ADR-0045): an ill-formed description is refused at the boundary
      --  (Dynamic_Predicate), so the option row keeps its empty description.
      begin
         Aclida.CLI.Arguments.Set_Description (Mode.all, Bad_Description);
         Assert (False, "an ill-formed description SHALL be refused by the UTF-8 description API");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Aclida.CLI.Arguments.Get_Description (Mode) = "", "the refused description leaves an empty text");
      Root.Add_Option (R, Mode);
      declare
         Bad_Octets : constant String := [Character'Val (16#C3#), '('];
         Out_Sink   : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
         Err_Sink   : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
         Code       : constant Root.Exit_Code :=
           Root.Run (R, Aclida_Occurrence_Test_Support.Argv ("--help"), Out_Sink, Err_Sink);
         Output     : constant String := (Aclida.Terminal.Captured (Out_Sink));
      begin
         Assert (Integer (Code) = 0, "--help must exit with status 0");
         Assert (Ada.Strings.Fixed.Index (Output, "-m, --mode") > 0, "--help must render the malformed option row");
         Assert (Ada.Strings.Fixed.Index (Output, Bad_Octets) = 0, "--help must not emit the ill-formed octets C3 28");
      end;
   end Test_Help_Rejects_Malformed_Description;

   package Caller is new AUnit.Test_Caller (Help_Facade_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test (Caller.Create ("facade: document-level queries", Test_Document_Queries'Access));
      S.Add_Test
        (Caller.Create
           ("facade: malformed option description is rejected", Test_Help_Rejects_Malformed_Description'Access));
      S.Add_Test (Caller.Create ("facade: Find_Section present/absent", Test_Find_Section_Present_And_Absent'Access));
      S.Add_Test (Caller.Create ("facade: index subtype bounds", Test_Index_Subtype_Bounds'Access));
      S.Add_Test
        (Caller.Create ("facade: unbuilt/freed handle assertion", Test_Document_Query_On_Unbuilt_Handle_Fails'Access));
      S.Add_Test (Caller.Create ("facade: Kind_Of past count", Test_Kind_Of_Past_Count_Fails'Access));
      S.Add_Test (Caller.Create ("facade: section titles", Test_Section_Titles'Access));
      S.Add_Test (Caller.Create ("facade: env section description", Test_Env_Section_Description_Via_Facade'Access));
      S.Add_Test (Caller.Create ("facade: section content kinds", Test_Section_Content_Kinds'Access));
      S.Add_Test (Caller.Create ("facade: free-text queries", Test_Free_Text_Queries'Access));
      S.Add_Test (Caller.Create ("facade: normalised group count", Test_Group_Count_Normalised'Access));
      S.Add_Test (Caller.Create ("facade: Text_Of on a list section", Test_Text_Of_On_List_Section_Fails'Access));
      S.Add_Test (Caller.Create ("facade: definition list is one group", Test_Definition_List_As_One_Group'Access));
      S.Add_Test (Caller.Create ("facade: group order and metadata", Test_Group_List_Order_And_Metadata'Access));
      S.Add_Test
        (Caller.Create
           ("facade: group order ties and middle uncategorised",
            Test_Group_Order_Ties_And_Middle_Uncategorised'Access));
      S.Add_Test (Caller.Create ("facade: pinned reserved env group", Test_Env_Section_Pinned_Reserved_Group'Access));
      S.Add_Test (Caller.Create ("facade: Entry_At round trips", Test_Entry_At_Round_Trips'Access));
      S.Add_Test (Caller.Create ("facade: overflow group exposed", Test_Overflow_Group_Exposed'Access));
      S.Add_Test (Caller.Create ("facade: entry count bounded", Test_Entry_Count_Bounded'Access));
      S.Add_Test (Caller.Create ("v2: renderer handle + position", Test_Renderer_Receives_Handle_And_Position'Access));
      S.Add_Test
        (Caller.Create ("v2: buffer materialised with caps", Test_Renderer_Buffer_Materialised_With_Caps'Access));
      S.Add_Test
        (Caller.Create ("v2: empty buffer renders nothing", Test_Renderer_Empty_Buffer_Renders_Nothing'Access));
      S.Add_Test
        (Caller.Create ("v2: no call for a hidden section", Test_Renderer_Not_Called_For_Hidden_Section'Access));
      S.Add_Test
        (Caller.Create
           ("v2: Render_Section concatenation equals plain render",
            Test_Render_Section_Concatenation_Equals_Plain_Render'Access));
      S.Add_Test (Caller.Create ("v2: Render_Section unstyled", Test_Render_Section_Unstyled'Access));
      S.Add_Test (Caller.Create ("v2: Render_Section ignores override", Test_Render_Section_Ignores_Override'Access));
      S.Add_Test (Caller.Create ("v2: Render_Section decoration", Test_Render_Section_Decoration'Access));
      S.Add_Test
        (Caller.Create ("v2: Render_Section default format", Test_Render_Section_Default_Options_Format'Access));
      S.Add_Test
        (Caller.Create ("v2: nested Generate_Help from a renderer", Test_Nested_Generate_Help_From_Renderer'Access));
      S.Add_Test (Caller.Create ("v2: public help types within 8 KiB", Test_Public_Help_Types_Within_8KiB'Access));
      S.Add_Test (Caller.Create ("v2: public layout primitives only", Test_Layout_Public_Primitives_Only'Access));
      S.Add_Test
        (Caller.Create
           ("v2: repeated builds leave no builder allocation",
            Test_Repeated_Builds_Leave_No_Builder_Allocation'Access));
      S.Add_Test
        (Caller.Create
           ("v2: no builder temporary survives into the render",
            Test_Builder_Temporaries_Released_Before_Render'Access));
      S.Add_Test
        (Caller.Create
           ("v2: raising renderer leaves no allocation", Test_Raising_Renderer_Leaves_No_Builder_Allocation'Access));
      return S;
   end Suite;

end Aclida_Help_Facade_Tests;
