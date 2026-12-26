-------------------------------------------------------------------------------
--  Aclida_Help_Layout_Tests - Help wrapping, display width and annotation
--  spelling (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-HELP-016) @relation(FUNC-HELP-017) @relation(REQ-IRJSON-015)
--
--  KI-020: every expected text is compared byte for byte.  Widths are
--  passed explicitly to Generate_Help so the tests do not depend on the
--  terminal the suite runs in.

with Ada.Strings.Unbounded;
with Aclida.Style;
with String_Types;
with Aclida_Registry_Test_Support;
with Ada.Strings;
with Ada.Strings.Fixed;
with Aclida.UTF_8;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Command.Serialization;
with Aclida_Dump_Feed_Support;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Builder;
with Aclida.CLI.Help.Builder.Test_Seam;
with Aclida.CLI.Help.Test_Seam;
with Aclida.CLI.I18n;
with Aclida_Parse_Support;
with Aclida.CLI.Types.Constrained.Enumerations;

with Aclida_Integration_Support; use Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;

package body Aclida_Help_Layout_Tests is
   type Text_Access is access Aclida.UTF_8.UTF_8_String;

   package Args renames Aclida_Occurrence_Test_Support.Args;
   package Cmd renames Aclida_Occurrence_Test_Support.Cmd;
   package Strs renames Aclida_Occurrence_Test_Support.String_Args;
   package Doc_Seam renames Aclida.CLI.Help.Test_Seam;
   package Ser renames Aclida.CLI.Command.Serialization;

   --  The document of a dump that must not report a provider exception.
   function Dump_Document (Input : Ser.Dump_Input) return Aclida.UTF_8.UTF_8_String is
      Doc     : String_Types.String_Type;
      Outcome : Aclida.CLI.Callback_Outcome.Outcome;
   begin
      Ser.Serialize_To_JSON (Input, Doc, Outcome);
      if not Aclida.CLI.Callback_Outcome.Is_Ok (Outcome) then
         raise Program_Error with "the dump reported a provider exception";
      end if;
      return Ada.Strings.Unbounded.To_String (Doc);
   end Dump_Document;
   package Help renames Aclida.CLI.Help;
   package Builder renames Aclida.CLI.Help.Builder;
   package Seam renames Aclida.CLI.Help.Builder.Test_Seam;
   package I18n renames Aclida.CLI.I18n;

   use type Root.Exit_Code;
   use type Help.Section_Kind;

   ELLIPSIS : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);

   --  U+754C CJK "world", display width 2 (multi-byte in every backend).
   CJK_WIDE  : constant String := Character'Val (16#E7#) & Character'Val (16#95#) & Character'Val (16#8C#);
   --  "e" followed by U+0301 COMBINING ACUTE ACCENT: one display column.
   COMBINING : constant String := "e" & Character'Val (16#CC#) & Character'Val (16#81#);

   --  Decode UTF-8 bytes portably; fall back to the raw bytes on a backend
   --  that cannot carry them (the widths exercised below are UTF-8 input).
   function U8 (Bytes : String) return Aclida.UTF_8.UTF_8_String
   is (Bytes);

   --  Display column at which Token starts in Text (0 when absent).  Uses
   --  Visible_Width so the assertion itself is independent of byte length.
   function Column_Of (Text : String; Token : String) return Natural is
      Position   : constant Natural := Ada.Strings.Fixed.Index (Text, Token);
      Line_First : Positive;
   begin
      if Position = 0 then
         return 0;
      end if;
      Line_First := Position;
      while Line_First > Text'First and then Text (Line_First - 1) /= ASCII.LF loop
         Line_First := Line_First - 1;
      end loop;
      return Aclida.Style.Visible_Width (U8 (Text (Line_First .. Position - 1)));
   end Column_Of;

   function Has (S : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (S, Pattern) > 0);

   --  Decimal image of I without the leading space Image adds.
   function Image_Of (I : Positive) return String
   is (Ada.Strings.Fixed.Trim (Positive'Image (I), Ada.Strings.Both));

   --  Number of non-overlapping occurrences of Pattern in S.
   function Occurrences (S : String; Pattern : String) return Natural is
      Result : Natural := 0;
      From   : Positive := S'First;
      Pos    : Natural;
   begin
      if S'Length = 0 or else Pattern'Length = 0 then
         return 0;
      end if;
      loop
         Pos := Ada.Strings.Fixed.Index (S, Pattern, From);
         exit when Pos = 0;
         Result := Result + 1;
         exit when Pos >= S'Last;
         From := Pos + 1;
      end loop;
      return Result;
   end Occurrences;

   --  Nine distinct categories, carried by long-lived aliased constants
   --  (Category_Access must point at constants).  More than the pre-fix
   --  Max_Groups_Per_Section default (8) to reproduce C12.
   Cat_1             : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 1:", Description => "");
   Cat_2             : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 2:", Description => "");
   Cat_3             : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 3:", Description => "");
   Cat_4             : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 4:", Description => "");
   Cat_5             : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 5:", Description => "");
   Cat_6             : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 6:", Description => "");
   Cat_7             : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 7:", Description => "");
   Cat_8             : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 8:", Description => "");
   Cat_9             : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 9:", Description => "");
   Cat_10            : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 10:", Description => "");
   Cat_11            : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 11:", Description => "");
   Cat_12            : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 12:", Description => "");
   Cat_13            : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 13:", Description => "");
   Cat_14            : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 14:", Description => "");
   Cat_15            : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 15:", Description => "");
   Cat_16            : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 16:", Description => "");
   Cat_17            : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 17:", Description => "");
   Cat_18            : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Category 18:", Description => "");
   --  Application category whose title is exactly the overflow title (Q13).
   Cat_Other_Options : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Other options", Description => "");
   --  Application category whose host translation is the overflow title (Q13).
   Cat_Weird         : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Weird", Description => "");

   Category_Of : constant array (1 .. 18) of Args.Category_Access :=
     [1  => Cat_1'Access,
      2  => Cat_2'Access,
      3  => Cat_3'Access,
      4  => Cat_4'Access,
      5  => Cat_5'Access,
      6  => Cat_6'Access,
      7  => Cat_7'Access,
      8  => Cat_8'Access,
      9  => Cat_9'Access,
      10 => Cat_10'Access,
      11 => Cat_11'Access,
      12 => Cat_12'Access,
      13 => Cat_13'Access,
      14 => Cat_14'Access,
      15 => Cat_15'Access,
      16 => Cat_16'Access,
      17 => Cat_17'Access,
      18 => Cat_18'Access];

   --  Byte-exact comparison with both texts in the failure message.
   procedure Assert_Text (Actual : String; Expected : String; Label : String) is
   begin
      Assert
        (Actual = Expected, Label & ": expected" & LF & "[" & Expected & "]" & LF & "got" & LF & "[" & Actual & "]");
   end Assert_Text;

   --  The text of Help between the line equal to Title and the next blank
   --  line (the section body, each line ending with LF).
   function Section (Help : String; Title : String) return String is
      Start : constant Natural := Ada.Strings.Fixed.Index (Help, Title & LF);
   begin
      if Start = 0 then
         return "<no " & Title & " section>";
      end if;
      declare
         Body_First : constant Positive := Start + Title'Length + 1;
         Stop       : constant Natural := Ada.Strings.Fixed.Index (Help (Body_First .. Help'Last), LF & LF);
      begin
         return (if Stop = 0 then Help (Body_First .. Help'Last) else Help (Body_First .. Stop));
      end;
   end Section;

   function Help_Of (App : Root.Root_Command_Access; Width : Positive) return String
   is ((Ada.Strings.Unbounded.To_String (Root.Generate_Help (App, Width => Width))));

   function New_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
   begin
      Root.Clear_Translation_Function (App);
      return App;
   end New_App;

   function Plain_Flag (Long : String; Short : Character; Description : String) return Args.Flag_Access
   is (Args.New_Flag
         (Long_Name          => Long,
          Short_Name         => Wide_Wide_Character'Val (Character'Pos (Short)),
          Description        => Description,
          No_Negation        => True,
          Hide_Default_Value => True));

   --  Build the Help IR for App with 120 columns (the group structure is
   --  independent of the width).
   procedure Build_Doc (App : Root.Root_Command_Access; Doc : in out Help.Help_Document) is
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => App,
         Command_Id => Root.Get_Command_Id (App),
         Path       => Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth),
         Use_Path   => False,
         Width      => 120,
         Document   => Doc);
   end Build_Doc;

   --  Position of a group inside a built document (0/0 when absent).
   type Group_Position is record
      Section : Natural := 0;
      Group   : Natural := 0;
   end record;

   --  Title of the Options-section group whose entries contain Token
   --  ("" when no entry matches).
   function Group_Title_Of_Option (Doc : Help.Help_Document; Token : String) return String is
      Pos : constant Natural := Help.Find_Section (Doc, Help.Section_Options);
   begin
      if Pos = 0 then
         return "";
      end if;
      for G in 1 .. Help.Group_Count (Doc, Pos) loop
         for I in 1 .. Help.Entry_Count (Doc, Pos, G) loop
            if Ada.Strings.Fixed.Index ((Aclida.CLI.Help.Left_Column_Of (Help.Entry_At (Doc, Pos, G, I))), Token) > 0
            then
               return (Help.Group_Title (Doc, Pos, G));
            end if;
         end loop;
      end loop;
      return "";
   end Group_Title_Of_Option;

   --  True when any entry of any group of any section has Token in its left
   --  column (used for the Environment variables overflow marker).
   function Doc_Has_Group_Entry (Doc : Help.Help_Document; Token : String) return Boolean is
   begin
      for S in 1 .. Help.Section_Count (Doc) loop
         for G in 1 .. Help.Group_Count (Doc, S) loop
            for I in 1 .. Help.Entry_Count (Doc, S, G) loop
               if Ada.Strings.Fixed.Index ((Aclida.CLI.Help.Left_Column_Of (Help.Entry_At (Doc, S, G, I))), Token) > 0
               then
                  return True;
               end if;
            end loop;
         end loop;
      end loop;
      return False;
   end Doc_Has_Group_Entry;

   --  The first Options-section group whose entries contain Token; (0, 0)
   --  when no group matches.  Used by the overflow-collision tests to
   --  identify a group by content, never by title alone (Q13).
   function Group_Containing (Doc : Help.Help_Document; Token : String) return Group_Position is
      Pos : constant Natural := Help.Find_Section (Doc, Help.Section_Options);
   begin
      if Pos = 0 then
         return (Section => 0, Group => 0);
      end if;
      for G in 1 .. Help.Group_Count (Doc, Pos) loop
         for I in 1 .. Help.Entry_Count (Doc, Pos, G) loop
            if Ada.Strings.Fixed.Index ((Aclida.CLI.Help.Left_Column_Of (Help.Entry_At (Doc, Pos, G, I))), Token) > 0
            then
               return (Section => Pos, Group => G);
            end if;
         end loop;
      end loop;
      return (Section => 0, Group => 0);
   end Group_Containing;

   --  True when the group at Pos has an entry whose left column contains Token.
   function Group_Contains_Token (Doc : Help.Help_Document; Pos : Group_Position; Token : String) return Boolean is
   begin
      if Pos.Group = 0 then
         return False;
      end if;
      for I in 1 .. Help.Entry_Count (Doc, Pos.Section, Pos.Group) loop
         if Ada.Strings.Fixed.Index
              ((Aclida.CLI.Help.Left_Column_Of (Help.Entry_At (Doc, Pos.Section, Pos.Group, I))), Token)
           > 0
         then
            return True;
         end if;
      end loop;
      return False;
   end Group_Contains_Token;

   ---------------------------------------------------------------------------
   --  Test translation function: records every request and returns a
   --  recognisable host translation (T(...), with {0} substituted).
   ---------------------------------------------------------------------------

   type Spy_Record is record
      Msgid       : Text_Access;
      Msgctxt     : Text_Access;
      Param_Count : Natural;
      Param_1     : Text_Access;
   end record;

   Max_Spy_Records : constant := 4096;
   Spy_Records     : array (1 .. Max_Spy_Records) of Spy_Record;
   Spy_Count       : Natural := 0;

   function Replace_First (Source : String; Token : String; By : String) return String is
      Position : constant Natural := Ada.Strings.Fixed.Index (Source, Token);
   begin
      if Position = 0 then
         return Source;
      end if;
      return Source (Source'First .. Position - 1) & By & Source (Position + Token'Length .. Source'Last);
   end Replace_First;

   function Marker_Spy (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      Text : constant String := ((I18n.Msgid (Request)));
   begin
      if Spy_Count < Max_Spy_Records then
         Spy_Count := Spy_Count + 1;
         Spy_Records (Spy_Count) :=
           (Msgid       => new Aclida.UTF_8.UTF_8_String'(I18n.Msgid (Request)),
            Msgctxt     => new Aclida.UTF_8.UTF_8_String'(I18n.Msgctxt (Request)),
            Param_Count => Natural (I18n.Param_Count (Request)),
            Param_1     =>
              new Aclida.UTF_8.UTF_8_String'
                ((if I18n.Param_Count (Request) >= 1 then (I18n.Param (Request, 1)) else (""))));
      end if;
      if I18n.Param_Count (Request) >= 1 then
         return "T(" & Replace_First (Text, "{0}", I18n.Param (Request, 1)) & ")";
      end if;
      return "T(" & Text & ")";
   end Marker_Spy;

   function Spy_Requested (Msgid : String; Ctxt : String) return Boolean is
   begin
      for I in 1 .. Spy_Count loop
         if (Spy_Records (I).Msgid.all) = Msgid and then (Spy_Records (I).Msgctxt.all) = Ctxt then
            return True;
         end if;
      end loop;
      return False;
   end Spy_Requested;

   --  Parameter of the last recorded "{0} more" request ("" when absent).
   function Spy_Marker_Param return String is
      Found : Text_Access := null;
   begin
      for I in 1 .. Spy_Count loop
         if Spy_Records (I).Msgid.all = "{0} more" and then Spy_Records (I).Param_Count = 1 then
            Found := Spy_Records (I).Param_1;
         end if;
      end loop;
      if Found = null then
         return "";
      end if;
      return Found.all;
   end Spy_Marker_Param;

   --  Translation seam for the Q13 collision test: the application category
   --  "Weird" translates to the overflow title, everything else passes
   --  through unchanged.
   function Collision_Spy (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      if ((I18n.Msgctxt (Request))) = "app-text" and then ((I18n.Msgid (Request))) = "Weird" then
         return "Other options";
      end if;
      return I18n.Msgid (Request);
   end Collision_Spy;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Layout_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Layout_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Layout_Test);
   overriding
   procedure Set_Up (T : in out Layout_Test);
   overriding
   procedure Tear_Down (T : in out Layout_Test);

   overriding
   function Name (T : Layout_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Help layout: wrapping, display width, annotations (KI-020)");
   end Name;

   overriding
   procedure Set_Up (T : in out Layout_Test) is
      pragma Unreferenced (T);
   begin
      Use_No_Color;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Layout_Test) is
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      Restore_Env;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  FUNC-HELP-016: hanging indent
   ---------------------------------------------------------------------------

   procedure Test_Continuation_At_Description_Column (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Flag (App, Plain_Flag ("all", 'a', "Include entries whose names begin with a dot"));
      Assert_Text
        (Section (Help_Of (App, 40), "Options:"),
         "  -a, --all      Include entries whose"
         & LF
         & "                 names begin with a dot"
         & LF
         & "  -h, --help     Display this help"
         & LF
         & "                 message and exit"
         & LF
         & "  -V, --version  Display version"
         & LF
         & "                 information and exit"
         & LF,
         "width 40");
   end Test_Continuation_At_Description_Column;

   procedure Test_Annotations_Wrap_At_Description_Column (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Format  : constant Args.Argument_Access :=
        Strs.Create_Option (Long_Name => "format", Short_Name => 'f', Description => "Output format");
      Allowed : Strs.Value_Vector := Strs.Value_Vectors.Empty_Vector;
   begin
      Strs.Value_Vectors.Append (Allowed, "json");
      Strs.Value_Vectors.Append (Allowed, "yaml");
      Strs.Value_Vectors.Append (Allowed, "text");
      Strs.Value_Vectors.Append (Allowed, "markdown");
      Strs.Value_Vectors.Append (Allowed, "html");
      Strs.Allow_Values (Format, Allowed);
      Root.Add_Option (App, Format);
      Assert_Text
        (Section (Help_Of (App, 60), "Options:"),
         "  -f, --format <FORMAT>  Output format"
         & LF
         & "                         Allowed: ['json', 'yaml', 'text',"
         & LF
         & "                         'markdown', 'html']"
         & LF
         & "  -h, --help             Display this help message and exit"
         & LF
         & "  -V, --version          Display version information and"
         & LF
         & "                         exit"
         & LF,
         "width 60");
   end Test_Annotations_Wrap_At_Description_Column;

   procedure Test_Epilogue_Wrapped_Line_By_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Set_Epilogue
        (App,
         String_Types.To_String_Type
           ("Examples:"
            & LF
            & "  app --all /very/long/path/that/goes/beyond the limit"
            & LF
            & "See the manual for more details about every option."));
      declare
         Text     : constant String := Help_Of (App, 40);
         Expected : constant String :=
           LF
           & "Examples:"
           & LF
           & "  app --all"
           & LF
           & "  /very/long/path/that/goes/beyond the"
           & LF
           & "  limit"
           & LF
           & "See the manual for more details about"
           & LF
           & "every option."
           & LF;
      begin
         Assert
           (Has (Text, Expected), "epilogue wrapped at width 40: expected" & LF & Expected & LF & "got" & LF & Text);
      end;
   end Test_Epilogue_Wrapped_Line_By_Line;

   ---------------------------------------------------------------------------
   --  FUNC-HELP-016: display columns, not bytes
   ---------------------------------------------------------------------------

   procedure Test_Ellipsis_Counts_One_Column (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option
        (App,
         Strs.Create_Option
           (Long_Name => "tag", Short_Name => 't', Description => "Tag", Occurrences => Args.Repeatable));
      Root.Add_Option (App, Strs.Create_Option (Long_Name => "output", Short_Name => 'o', Description => "Output"));
      Assert_Text
        (Section (Help_Of (App, 80), "Options:"),
         "  -t, --tag <TAG"
         & ELLIPSIS
         & ">       Tag  (repeatable)"
         & LF
         & "  -o, --output <OUTPUT>  Output"
         & LF
         & "  -h, --help             Display this help message and exit"
         & LF
         & "  -V, --version          Display version information and exit"
         & LF,
         "ellipsis aligned");
   end Test_Ellipsis_Counts_One_Column;

   ---------------------------------------------------------------------------
   --  T1 / sol:F8: detailed allowed-value labels are measured in display
   --  columns, so a wide (CJK) or combining label lines up with ASCII.
   ---------------------------------------------------------------------------

   --  One (label, description) pair for the structured allowed-value block.
   function Detail
     (Label : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String) return Args.Allowed_Value_Detail
   is (Args.Make_Allowed_Value_Detail (Label, Description));

   procedure Test_Detailed_Allowed_Layout_Wide_Labels (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      Details   : Args.Allowed_Value_Details;
      Ann       : Help.Annotation (Help.Annot_Allowed_Values_Detailed);
      Def_Entry : Help.Definition_Entry;
      Text      : Text_Access;
      Col_1     : Natural;
      Col_2     : Natural;
      Col_3     : Natural;
   begin
      Args.Allowed_Value_Detail_Vectors.Append (Details, Detail (U8 ("a"), "desc-one"));
      Args.Allowed_Value_Detail_Vectors.Append (Details, Detail (U8 (CJK_WIDE), "desc-two"));
      Args.Allowed_Value_Detail_Vectors.Append (Details, Detail (U8 (COMBINING), "desc-three"));
      Ann.Details := Details;
      Def_Entry.Columns := Aclida.CLI.Help.Entry_Texts.Make_Columns ("-a", "Alpha");
      Def_Entry.Is_Deprecated := False;
      Def_Entry.Is_Hidden := False;
      Help.Annotation_Vectors.Append (Def_Entry.Annotations, Ann);
      Doc_Seam.Reset_Layout_Fixture;
      Doc_Seam.Append_Layout_Entry (Def_Entry);

      Text := new Aclida.UTF_8.UTF_8_String'(Doc_Seam.Render_Layout_Fixture (10, 80));
      Col_1 := Column_Of ((Text.all), "desc-one");
      Col_2 := Column_Of ((Text.all), "desc-two");
      Col_3 := Column_Of ((Text.all), "desc-three");
      Assert
        (Col_1 = Col_2 and then Col_2 = Col_3,
         "layout detailed block: wide/combining labels must align with ASCII, got"
         & Natural'Image (Col_1)
         & "/"
         & Natural'Image (Col_2)
         & "/"
         & Natural'Image (Col_3));
   end Test_Detailed_Allowed_Layout_Wide_Labels;

   --  The renderer's own detailed block (high-level help path).
   type Axis is (Horizontal, Vertical, Diagonal);
   package Axis_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Axis);

   procedure Test_Detailed_Allowed_Renderer_Wide_Labels (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := Axis_Enums.Create_Option (Long_Name => Aclida.UTF_8.UTF_8_String'("axis"));
   begin
      Axis_Enums.Reset_Descriptions;
      Axis_Enums.Reset_Representation_Configuration;
      Axis_Enums.Set_Value_Representation (Horizontal, Aclida.UTF_8.UTF_8_String'("a"));
      Axis_Enums.Set_Value_Representation (Vertical, CJK_WIDE);
      Axis_Enums.Set_Value_Representation (Diagonal, COMBINING);
      Axis_Enums.Set_Value_Description (Horizontal, Aclida.UTF_8.UTF_8_String'("desc-one"));
      Axis_Enums.Set_Value_Description (Vertical, Aclida.UTF_8.UTF_8_String'("desc-two"));
      Axis_Enums.Set_Value_Description (Diagonal, Aclida.UTF_8.UTF_8_String'("desc-three"));
      Root.Add_Option (App, Opt);

      declare
         Text  : constant String := Help_Of (App, 80);
         Col_1 : constant Natural := Column_Of (Text, "desc-one");
         Col_2 : constant Natural := Column_Of (Text, "desc-two");
         Col_3 : constant Natural := Column_Of (Text, "desc-three");
      begin
         Axis_Enums.Reset_Descriptions;
         Axis_Enums.Reset_Representation_Configuration;
         Assert
           (Col_1 = Col_2 and then Col_2 = Col_3,
            "renderer detailed block: wide/combining labels must align with ASCII, got"
            & Natural'Image (Col_1)
            & "/"
            & Natural'Image (Col_2)
            & "/"
            & Natural'Image (Col_3));
      end;
   end Test_Detailed_Allowed_Renderer_Wide_Labels;

   ---------------------------------------------------------------------------
   --  T2 / sol:F9: a value-taking option that has only a short name keeps
   --  its <VALUE> placeholder (and the repeatable suffix) in terminal help.
   ---------------------------------------------------------------------------

   procedure Test_Short_Only_Option_Keeps_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.14
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Single : constant Args.Argument_Access := Strs.Create_Option (Short_Name => 'x', Description => "Xray");
      Repeat : constant Args.Argument_Access :=
        Strs.Create_Option (Short_Name => 'y', Description => "Yank", Occurrences => Args.Repeatable);
   begin
      Root.Add_Option (App, Single);
      Root.Add_Option (App, Repeat);
      declare
         Text : constant String := Help_Of (App, 80);
      begin
         Assert (Has (Text, "-x <VALUE>"), "a short-only value option must keep its <VALUE> placeholder: " & Text);
         Assert
           (Has (Text, "-y <VALUE" & ELLIPSIS & ">"),
            "a short-only repeatable option must keep its placeholder and suffix: " & Text);
      end;
   end Test_Short_Only_Option_Keeps_Placeholder;

   ---------------------------------------------------------------------------
   --  R2 / W2RH-R2: a short-only OPTIONAL-value option keeps the <VALUE>
   --  fallback name (tech spec Q5) and, when repeatable/variadic, the same
   --  ellipsis suffix the long form carries.
   ---------------------------------------------------------------------------

   procedure Test_Short_Only_Optional_Value_Keeps_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.20
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Single : constant Args.Argument_Access :=
        Strs.Create_Optional_Value_Option (Short_Name => 'x', Implicit_Value => "auto", Description => "Xray");
      Repeat : constant Args.Argument_Access :=
        Strs.Create_Optional_Value_Option
          (Short_Name => 'y', Implicit_Value => "auto", Description => "Yank", Occurrences => Args.Repeatable);
   begin
      Root.Add_Option (App, Single);
      Root.Add_Option (App, Repeat);
      declare
         Text : constant String := Help_Of (App, 80);
      begin
         Assert
           (Has (Text, "-x[=<VALUE>]"),
            "a short-only optional-value option must keep its <VALUE> placeholder: " & Text);
         Assert
           (Has (Text, "-y[=<VALUE" & ELLIPSIS & ">]"),
            "a short-only repeatable optional-value option must keep its placeholder and suffix: " & Text);
      end;
   end Test_Short_Only_Optional_Value_Keeps_Placeholder;

   --  ADR-0043 D16f: an optional-value option with no implicit value shows the
   --  optional-value syntax only.
   procedure Test_No_Implicit_Value_Help_Syntax (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.20
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      Long  : constant Args.Argument_Access :=
        Strs.Create_Optional_Value_Option
          (Long_Name => "opt", Short_Name => 'o', Description => "Opt", Implicit_Values => Strs.No_Implicit_Values);
      Short : constant Args.Argument_Access :=
        Strs.Create_Optional_Value_Option
          (Short_Name => 'x', Description => "Xray", Implicit_Values => Strs.No_Implicit_Values);
   begin
      Root.Add_Option (App, Long);
      Root.Add_Option (App, Short);
      declare
         Text : constant String := Help_Of (App, 80);
      begin
         Assert (Has (Text, "-o, --opt[=<OPT>]"), "a zero-implicit option shows [=<OPT>]: " & Text);
         Assert (Has (Text, "-x[=<VALUE>]"), "a short-only zero-implicit option shows [=<VALUE>]: " & Text);
         Assert (not Has (Text, "--opt <OPT>"), "no value-required syntax for a zero-implicit option: " & Text);
      end;
   end Test_No_Implicit_Value_Help_Syntax;

   ---------------------------------------------------------------------------
   --  FUNC-HELP-017: constrained-string allowed text
   ---------------------------------------------------------------------------

   procedure Test_Constrained_String_Allowed_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.16
      pragma Unreferenced (T);

      function Text (Arg : Args.Argument_Access) return String
      is (Args.Get_Allowed_Values_Description (Arg.all));

      Values : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "speed");
      Both   : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "user");
      Min    : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "name");
      List   : Strs.Value_Vector := Strs.Value_Vectors.Empty_Vector;
   begin
      Strs.Value_Vectors.Append (List, "quick");
      Strs.Value_Vectors.Append (List, "slow");
      Strs.Value_Vectors.Append (List, "debug");
      Strs.Allow_Values (Values, List);
      Assert_Text (Text (Values), "['quick', 'slow', 'debug']", "value list");

      Strs.Length_In_Range (Both, Min => 3, Max => 32);
      Assert_Text (Text (Both), "[length 3 .. 32]", "length range");

      Strs.Require_Non_Empty (Min);
      Strs.Length_At_Least (Min, 2);
      Assert_Text (Text (Min), "[non-empty; length >= 2]", "non-empty and minimum");
   end Test_Constrained_String_Allowed_Text;

   ---------------------------------------------------------------------------
   --  FUNC-HELP-017: counters and built-in flags (through the Capture sinks)
   ---------------------------------------------------------------------------

   procedure Test_Counter_Shows_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.16
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Flag
        (App,
         Args.New_Flag
           (Long_Name   => "debug",
            Short_Name  => 'd',
            Description => "Debug",
            No_Negation => True,
            Occurrences => Args.Repeatable));
      declare
         R : constant Captured_Run := Run_Captured (App, "--help");
      begin
         Assert
           (Has (R.Stdout, LF & "  -d, --debug    Debug  (repeatable)" & LF),
            "counter row without [default: false], got" & LF & R.Stdout);
      end;
   end Test_Counter_Shows_No_Default;

   procedure Test_Builtin_Rows_Per_Level (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.16 llr_1_cmd.15
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Sub : Cmd.Command := Cmd.Make_Command ("run", "Run it");
      Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (App, Sub, Id);
      --  -h is taken at the sub-command level only (follow-up D review): the
      --  root rows keep -h and -V, and the sub-command's own help shows --help
      --  alone: there is no -? fallback (A-U5c-14).
      Root.Add_Flag (App, Id, Plain_Flag ("human", 'h', "Human sizes"));
      Assert_Text
        (Section (Help_Of (App, 80), "Options:"),
         "  -h, --help     Display this help message and exit"
         & LF
         & "  -V, --version  Display version information and exit"
         & LF,
         "root rows");
      declare
         R : constant Captured_Run := Run_Captured (App, "run --help");
      begin
         Assert (Has (R.Stdout, "--help"), "run row --help alone: " & R.Stdout);
         Assert (not Has (R.Stdout, "-?"), "run rows never use -?: " & R.Stdout);
      end;
   end Test_Builtin_Rows_Per_Level;

   ---------------------------------------------------------------------------
   --  REQ-IRJSON-015: flag facets
   ---------------------------------------------------------------------------

   --  Dump of Root_C, with Arg as its one feed entry when With_Arg.
   function Dump_Root (Root_C : Cmd.Command; Arg : Args.Argument_Access; With_Arg : Boolean) return String is
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_Id    : Cmd.Command_Id;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      declare
         Input : Ser.Dump_Input := Ser.Make_Dump_Input (Reg, Root_Id, (others => <>));
      begin
         if With_Arg then
            Aclida_Dump_Feed_Support.Add_Arg (Input, Root_Id, Arg);
         end if;
         return (Dump_Document (Input));
      end;
   end Dump_Root;

   function Dump (Root_C : Cmd.Command; Arg : Args.Argument_Access) return String
   is (Dump_Root (Root_C, Arg, With_Arg => True));

   function Dump (Root_C : Cmd.Command) return String
   is (Dump_Root (Root_C, Args.To_Argument_Access (Args.New_Flag (Long_Name => "unused")), With_Arg => False));

   procedure Test_IR_Builtin_Help_Has_No_Negation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.18
      pragma Unreferenced (T);
      Root_C : Cmd.Command := Cmd.Make_Root_Command ("irapp", "IR fixture");
   begin
      Cmd.Add_Option
        (Root_C,
         Aclida_Parse_Support.Def_Flag
           ('h',
            String_Types.To_String_Type ("help"),
            String_Types.To_String_Type ("Display this help message and exit")));
      declare
         Json : constant String := Dump (Root_C);
      begin
         Assert (Has (Json, """x-aclida-no-negation"": true"), "registry-only flag: " & Json);
      end;
   end Test_IR_Builtin_Help_Has_No_Negation;

   procedure Test_IR_Counter_Has_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.18
      pragma Unreferenced (T);
      Counter : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "debug", Description => "Debug", Occurrences => Args.Repeatable);
      Plain   : constant Args.Flag_Access := Args.New_Flag (Long_Name => "quiet", Description => "Quiet");
   begin
      declare
         Json : constant String :=
           Dump (Cmd.Make_Root_Command ("irapp", "IR fixture"), Args.To_Argument_Access (Counter));
      begin
         Assert (not Has (Json, """x-aclida-default"""), "counter carries no default: " & Json);
      end;
      declare
         Json : constant String :=
           Dump (Cmd.Make_Root_Command ("irapp", "IR fixture"), Args.To_Argument_Access (Plain));
      begin
         Assert (Has (Json, """x-aclida-default"": ""false"""), "plain flag keeps its default: " & Json);
      end;
   end Test_IR_Counter_Has_No_Default;

   ---------------------------------------------------------------------------
   --  C5: width arithmetic is overflow-safe at every legal width
   ---------------------------------------------------------------------------

   procedure Test_Measure_Definition_Width_At_Positive_Last (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: overflow-free width arithmetic at Positive'Last (absence of run-time error) is not stated by any
      --  test-verified LLR
      pragma Unreferenced (T);
      Entry_1  : Help.Definition_Entry;
      Measured : Natural;
   begin
      Entry_1.Columns := Aclida.CLI.Help.Entry_Texts.Make_Columns ("--verbose", "Enable verbose output");
      Entry_1.Is_Deprecated := False;
      Entry_1.Is_Hidden := False;
      Doc_Seam.Reset_Layout_Fixture;
      Doc_Seam.Append_Layout_Entry (Entry_1);

      --  Pre-fix the measurement overflows at Width * 40 / 100 and raises
      --  Constraint_Error before any assertion runs.
      Measured := Doc_Seam.Measure_Layout_Fixture (Positive'Last);
      Assert
        (Measured = Aclida.CLI.Help.Left_Column_Of (Entry_1)'Length,
         "measurement at Positive'Last must stay the natural column width");
   end Test_Measure_Definition_Width_At_Positive_Last;

   procedure Test_Configured_Renderer_At_Positive_Last (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: overflow-free configured rendering at Positive'Last (absence of run-time error) is not stated by
      --  any test-verified LLR
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Config : Root.Options_Format_Config;
   begin
      --  A non-default config routes Options rendering through the configured
      --  path (Measure_Configured_Left_Width), the renderer's C5 site.
      Config.Length := 1;
      Config.Fields (1) :=
        (Field     => Root.Field_Long_Flag,
         Placement => Root.Placement_Left,
         Separator => String_Types.To_String_Type (" "));
      Assert
        (Aclida.CLI.Types.Validation_Results.Is_Ok (Root.Set_Options_Format_Config (App, Config)),
         "Set_Options_Format_Config must store a valid configuration");
      Root.Add_Option (App, Strs.Create_Option (Long_Name => "alpha", Description => "Alpha option"));

      declare
         Output : constant String := Help_Of (App, Positive'Last);
      begin
         Assert (Output'Length > 0, "configured help at Positive'Last must render");
         Assert (Has (Output, "--alpha"), "configured help must list the option");
      end;
   end Test_Configured_Renderer_At_Positive_Last;

   ---------------------------------------------------------------------------
   --  C12: a command at the declaration maximum with more than 8 categories
   ---------------------------------------------------------------------------

   procedure Test_Max_Options_And_Many_Categories (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: help at MAX_DECLARATIONS options with 9 categories renders every option (capacity robustness); no
      --  grouping (llr_12_help.8) or width (llr_12_help.15) is asserted
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      --  MAX_DECLARATIONS is the largest number of options a command can
      --  legally declare (Root_Command enforces it); Max_Options only
      --  sizes the parser storage.  The first MAX_DECLARATIONS - 8 options
      --  share one category (so a single group must hold almost every
      --  option); the last 8 spread over the remaining categories, giving
      --  9 groups.
      for I in 1 .. Root.MAX_DECLARATIONS loop
         declare
            Category : constant Args.Category_Access :=
              (if I <= Root.MAX_DECLARATIONS - 8
               then Category_Of (1)
               else Category_Of (1 + (I - (Root.MAX_DECLARATIONS - 8))));
            Option   : constant Args.Argument_Access :=
              Strs.Create_Option (Long_Name => ("opt" & Image_Of (I)), Description => "An option");
         begin
            Args.Set_Category (Option.all, Category);
            Root.Add_Option (App, Option);
         end;
      end loop;

      declare
         Run : constant Captured_Run := Run_Captured (App, "--help");
      begin
         Assert (Run.Code = Root.Exit_Success, "help with MAX_DECLARATIONS options and 9 categories must exit 0");
         Assert (Run.Stdout'Length > 0, "help must render");
         Assert
           (Occurrences (Run.Stdout, "--opt") = Root.MAX_DECLARATIONS,
            "every option must be listed, got" & Natural'Image (Occurrences (Run.Stdout, "--opt")));
      end;
   end Test_Max_Options_And_Many_Categories;

   ---------------------------------------------------------------------------
   --  RRC-F1: a new category beyond the group capacity is shown under an
   --  explicit overflow group, never under another category's title.
   ---------------------------------------------------------------------------

   procedure Test_Overflow_Group_Holds_New_Categories (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.8
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Doc : Help.Help_Document;
   begin
      --  Eighteen categories exceed the default Max_Groups_Per_Section (16);
      --  the last slot is reserved for the overflow group, so the first 15
      --  categories keep their own group and the 16th onward overflow.
      I18n.Deactivate;
      for I in 1 .. 18 loop
         declare
            Option : constant Args.Argument_Access :=
              Strs.Create_Option (Long_Name => ("cat" & Image_Of (I)), Description => "An option");
         begin
            Args.Set_Category (Option.all, Category_Of (I));
            Root.Add_Option (App, Option);
         end;
      end loop;
      Build_Doc (App, Doc);

      for I in 1 .. 15 loop
         Assert_Text
           (Group_Title_Of_Option (Doc, "--cat" & Image_Of (I) & " "),
            "Category " & Image_Of (I) & ":",
            "category " & Image_Of (I) & " keeps its own group");
      end loop;

      for I in 16 .. 18 loop
         Assert_Text
           (Group_Title_Of_Option (Doc, "--cat" & Image_Of (I) & " "),
            "Other options",
            "new category " & Image_Of (I) & " goes to the explicit overflow group");
      end loop;

      --  The overflow entries are not silently attached to a category.
      for I in 16 .. 18 loop
         Assert
           (Group_Title_Of_Option (Doc, "--cat" & Image_Of (I) & " ") /= "Category 15:",
            "overflow option --cat" & Image_Of (I) & " must not sit under another category's title");
      end loop;
   end Test_Overflow_Group_Holds_New_Categories;

   ---------------------------------------------------------------------------
   --  RRC-F2: the overflow group title and the overflow marker pass through
   --  the translation seam (test translation function).
   ---------------------------------------------------------------------------

   procedure Test_Overflow_Group_Title_Translated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.1 llr_16_i18n.3
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Doc : Help.Help_Document;
   begin
      I18n.Deactivate;
      Spy_Count := 0;
      for I in 1 .. 18 loop
         declare
            Option : constant Args.Argument_Access :=
              Strs.Create_Option (Long_Name => ("cat" & Image_Of (I)), Description => "An option");
         begin
            Args.Set_Category (Option.all, Category_Of (I));
            Root.Add_Option (App, Option);
         end;
      end loop;
      I18n.Activate (Marker_Spy'Access, "");
      Build_Doc (App, Doc);
      I18n.Deactivate;

      Assert_Text
        (Group_Title_Of_Option (Doc, "--cat16 "),
         "T(Other options)",
         "the overflow group title is the host translation");
      Assert
        (Spy_Requested ("Other options", "help"),
         "the overflow group title must be consulted as msgid 'Other options' in context 'help'");
   end Test_Overflow_Group_Title_Translated;

   procedure Test_Overflow_Marker_Translated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.3 llr_16_i18n.4
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Doc      : Help.Help_Document;
      Entities : constant := 129;
   begin
      --  129 environment entities in one group: Max_Entries_Per_Section is
      --  128, so two entries are dropped and the marker reports them.  The
      --  marker is the only translatable overflow row; the test translation
      --  function must receive it with the count as its parameter.
      I18n.Deactivate;
      Spy_Count := 0;
      Root.Set_Env_Section_In_Help (App, True);
      Root.Set_Show_Option_Env_In_Env_Section (App, False);
      for I in 1 .. Entities loop
         Root.Add_Environment_Variable (App, Strs.Create_Environment_Variable (Name => ("APP_VAR_" & Image_Of (I))));
      end loop;
      I18n.Activate (Marker_Spy'Access, "");
      Build_Doc (App, Doc);
      I18n.Deactivate;

      Assert
        (Doc_Has_Group_Entry (Doc, "T(2 more)"),
         "the rendered overflow marker must be the host translation of the count");
      Assert
        (Spy_Requested ("{0} more", "help"),
         "the overflow marker must be consulted as msgid '{0} more' in context 'help'");
      Assert_Text (Spy_Marker_Param, "2", "the dropped count travels as the marker parameter");
   end Test_Overflow_Marker_Translated;

   ---------------------------------------------------------------------------
   --  Q13: the overflow group is identified by a non-display flag, never
   --  by its (translated) title.  An application category that happens to
   --  carry the overflow title stays a normal category.
   ---------------------------------------------------------------------------

   procedure Test_Overflow_App_Category_Named_Overflow_Title (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.8 llr_12_help.24
      pragma Unreferenced (T);
      App            : constant Root.Root_Command_Access := New_App;
      Doc            : Help.Help_Document;
      App_Group      : Group_Position;
      Overflow_Group : Group_Position;
   begin
      --  The first application category is literally titled "Other options"
      --  (the overflow title); enough further categories overflow the group
      --  list.  The application category must keep only its own entry and
      --  the overflowing entries must go to a distinct overflow group.
      I18n.Deactivate;
      for I in 1 .. 18 loop
         declare
            Category : constant Args.Category_Access :=
              (if I = 1 then Cat_Other_Options'Access else Category_Of (I - 1));
            Option   : constant Args.Argument_Access :=
              Strs.Create_Option (Long_Name => ("cat" & Image_Of (I)), Description => "An option");
         begin
            Args.Set_Category (Option.all, Category);
            Root.Add_Option (App, Option);
         end;
      end loop;
      Build_Doc (App, Doc);

      App_Group := Group_Containing (Doc, "--cat1 ");
      Overflow_Group := Group_Containing (Doc, "--cat16 ");

      Assert
        (not Help.Is_Overflow_Group (Doc, App_Group.Section, App_Group.Group),
         "the application category is a normal (non-overflow) group");
      Assert
        (Help.Is_Overflow_Group (Doc, Overflow_Group.Section, Overflow_Group.Group),
         "the overflowing category is the overflow group");
      Assert_Text
        ((Help.Group_Title (Doc, App_Group.Section, App_Group.Group)),
         "Other options",
         "the application category keeps its title");
      Assert
        (Help.Entry_Count (Doc, App_Group.Section, App_Group.Group) = 1,
         "the application category titled 'Other options' must hold only its own entry, got"
         & Natural'Image (Help.Entry_Count (Doc, App_Group.Section, App_Group.Group)));
      Assert
        (not Group_Contains_Token (Doc, App_Group, "--cat16 "),
         "the application category must not receive an overflowing category's entry");

      Assert_Text
        ((Help.Group_Title (Doc, Overflow_Group.Section, Overflow_Group.Group)),
         "Other options",
         "the overflowing entries sit under the overflow group title");
      Assert
        (Group_Contains_Token (Doc, Overflow_Group, "--cat17 ")
         and then Group_Contains_Token (Doc, Overflow_Group, "--cat18 "),
         "the overflow group must hold every overflowing category entry");
      Assert
        (not Group_Contains_Token (Doc, Overflow_Group, "--cat1 "),
         "the overflow group must not hold the application category's entry");
   end Test_Overflow_App_Category_Named_Overflow_Title;

   procedure Test_Overflow_Category_Translated_To_Overflow_Title (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.8 llr_12_help.24
      pragma Unreferenced (T);
      App            : constant Root.Root_Command_Access := New_App;
      Doc            : Help.Help_Document;
      App_Group      : Group_Position;
      Overflow_Group : Group_Position;
   begin
      I18n.Deactivate;
      for I in 1 .. 18 loop
         declare
            Category : constant Args.Category_Access := (if I = 1 then Cat_Weird'Access else Category_Of (I - 1));
            Option   : constant Args.Argument_Access :=
              Strs.Create_Option (Long_Name => ("cat" & Image_Of (I)), Description => "An option");
         begin
            Args.Set_Category (Option.all, Category);
            Root.Add_Option (App, Option);
         end;
      end loop;
      I18n.Activate (Collision_Spy'Access, "");
      Build_Doc (App, Doc);
      I18n.Deactivate;

      App_Group := Group_Containing (Doc, "--cat1 ");
      Overflow_Group := Group_Containing (Doc, "--cat16 ");

      Assert
        (not Help.Is_Overflow_Group (Doc, App_Group.Section, App_Group.Group),
         "the application category is a normal (non-overflow) group");
      Assert
        (Help.Is_Overflow_Group (Doc, Overflow_Group.Section, Overflow_Group.Group),
         "the overflowing category is the overflow group");
      Assert_Text
        ((Help.Group_Title (Doc, App_Group.Section, App_Group.Group)),
         "Other options",
         "the translated application category keeps the overflow title as its own");
      Assert
        (Help.Entry_Count (Doc, App_Group.Section, App_Group.Group) = 1,
         "the translated application category must hold only its own entry, got"
         & Natural'Image (Help.Entry_Count (Doc, App_Group.Section, App_Group.Group)));
      Assert
        (not Group_Contains_Token (Doc, App_Group, "--cat16 "),
         "the translated application category must not receive an overflowing category's entry");

      Assert_Text
        ((Help.Group_Title (Doc, Overflow_Group.Section, Overflow_Group.Group)),
         "Other options",
         "the overflowing entries sit under the overflow group title");
      Assert
        (Group_Contains_Token (Doc, Overflow_Group, "--cat17 ")
         and then Group_Contains_Token (Doc, Overflow_Group, "--cat18 "),
         "the overflow group must hold every overflowing category entry");
      Assert
        (not Group_Contains_Token (Doc, Overflow_Group, "--cat1 "),
         "the overflow group must not hold the translated application category's entry");
   end Test_Overflow_Category_Translated_To_Overflow_Title;

   ---------------------------------------------------------------------------
   --  A16: the overflow policy at the group-capacity boundary.  When no real
   --  category slot is left, every new category overflows into the explicit
   --  overflow group, whatever its (literal or translated) title -- including
   --  a category named like the overflow group.  The routine is written over
   --  the compiled capacity so the same code covers Max_Groups_Per_Section
   --  = 1 and = 2 as well as the default 16; the standard suite fixes 16.
   ---------------------------------------------------------------------------

   --  Real category slots before the reserved overflow slot (mirrors
   --  Help.Builder's Max_Real_Groups: capacity 1 has one retitle slot).
   function Real_Group_Slots return Natural
   is (Natural'Max (1, Help.Max_Groups_Per_Section - 1));

   --  Add one option per category Category_Of (1 .. Count) to fill and then
   --  exhaust the real slots (Count = slots + 1 forces the overflow group to
   --  exist), followed by a late "collision" category.
   procedure Add_Categories_Then_Collision
     (App : Root.Root_Command_Access; Count : Natural; Collision_Of : Args.Category_Access) is
   begin
      for I in 1 .. Count loop
         declare
            Option : constant Args.Argument_Access :=
              Strs.Create_Option (Long_Name => ("cat" & Image_Of (I)), Description => "An option");
         begin
            Args.Set_Category (Option.all, Category_Of (I));
            Root.Add_Option (App, Option);
         end;
      end loop;
      declare
         Late_Option : constant Args.Argument_Access :=
           Strs.Create_Option (Long_Name => "late", Description => "Late option");
      begin
         Args.Set_Category (Late_Option.all, Collision_Of);
         Root.Add_Option (App, Late_Option);
      end;
   end Add_Categories_Then_Collision;

   procedure Test_Overflow_Late_Literal_Collision (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.24
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Doc      : Help.Help_Document;
      Late_Grp : Group_Position;
   begin
      I18n.Deactivate;
      Add_Categories_Then_Collision (App, Real_Group_Slots + 1, Cat_Other_Options'Access);
      Build_Doc (App, Doc);
      Late_Grp := Group_Containing (Doc, "--late ");
      Assert
        (Help.Is_Overflow_Group (Doc, Late_Grp.Section, Late_Grp.Group),
         "a late category literally titled 'Other options' must route into the overflow group");
      Assert_Text
        ((Help.Group_Title (Doc, Late_Grp.Section, Late_Grp.Group)),
         "Other options",
         "the overflow group carries its title");
      Assert
        (Group_Contains_Token (Doc, Late_Grp, "--cat" & Image_Of (Real_Group_Slots + 1) & " "),
         "the overflow group keeps the earlier overflowing entry alongside the late category");
   end Test_Overflow_Late_Literal_Collision;

   procedure Test_Overflow_Late_Translated_Collision (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.24
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Doc      : Help.Help_Document;
      Late_Grp : Group_Position;
   begin
      I18n.Deactivate;
      Add_Categories_Then_Collision (App, Real_Group_Slots + 1, Cat_Weird'Access);
      I18n.Activate (Collision_Spy'Access, "");
      Build_Doc (App, Doc);
      I18n.Deactivate;
      Late_Grp := Group_Containing (Doc, "--late ");
      Assert
        (Help.Is_Overflow_Group (Doc, Late_Grp.Section, Late_Grp.Group),
         "a late category translated to 'Other options' must route into the overflow group");
      Assert_Text
        ((Help.Group_Title (Doc, Late_Grp.Section, Late_Grp.Group)),
         "Other options",
         "the overflow group carries the translated overflow title");
      Assert
        (Group_Contains_Token (Doc, Late_Grp, "--cat" & Image_Of (Real_Group_Slots + 1) & " "),
         "the overflow group keeps the earlier overflowing entry alongside the late category");
   end Test_Overflow_Late_Translated_Collision;

   ---------------------------------------------------------------------------
   --  R3 / W2RH-R3: overflow routing at group limits 1 and 2 through the
   --  internal test seam (Track 2 A19 option A).  The Group_List capacity
   --  stays the compile-time constant; only the routing limit varies.
   ---------------------------------------------------------------------------

   --  Append one entry whose left column is Token at an explicit group
   --  limit, through the builder routing seam (the Group_List type is
   --  private since ADR-0036).
   procedure Seam_Append (Title : Aclida.UTF_8.UTF_8_String; Token : Aclida.UTF_8.UTF_8_String; Limit : Positive) is
      E : Help.Definition_Entry;
   begin
      E.Columns := Aclida.CLI.Help.Entry_Texts.Make_Columns (Token, "");
      E.Is_Deprecated := False;
      E.Is_Hidden := False;
      Seam.Route_Entry (Title, "", 0, E, Limit);
   end Seam_Append;

   --  True when the routed group at Group has an entry whose left column
   --  contains Token.
   function Routed_Contains (Group : Positive; Token : String) return Boolean is
   begin
      for J in 1 .. Seam.Routed_Group_At (Group).Entry_Count loop
         if Ada.Strings.Fixed.Index ((Aclida.CLI.Help.Left_Column_Of (Seam.Routed_Entry_At (Group, J))), Token) > 0 then
            return True;
         end if;
      end loop;
      return False;
   end Routed_Contains;

   procedure Test_Overflow_Seam_Limit_Two (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: builder overflow routing at group limit 2 through the internal test seam; no test-verified LLR
      --  states the overflow routing policy
      pragma Unreferenced (T);
      First    : Seam.Routed_Group;
      Overflow : Seam.Routed_Group;
   begin
      --  Limit 2: one real category slot plus the reserved overflow slot.
      Seam.Reset_Routing_Fixture;
      Seam_Append ("Category 1:", "--cat1 ", 2);
      Seam_Append ("Category 2:", "--cat2 ", 2);
      Seam_Append ("Category 3:", "--cat3 ", 2);
      --  A late category whose resolved title (literal or translated) equals
      --  the overflow title; routing keys on Is_Overflow, not the title.
      Seam_Append ("Other options", "--late1 ", 2);
      I18n.Activate (Collision_Spy'Access, "");
      declare
         Translated : constant Aclida.UTF_8.UTF_8_String :=

            (I18n.Translate
               (I18n.Make_Request (Kind => I18n.Message_Simple, Msgid_Text => "Weird", Msgctxt_Text => "app-text")));
      begin
         Seam_Append (Translated, "--late2 ", 2);
      end;
      I18n.Deactivate;

      Assert
        (Seam.Routed_Group_Count = 2,
         "limit 2 must keep one normal group and one overflow group, got" & Natural'Image (Seam.Routed_Group_Count));
      First := Seam.Routed_Group_At (1);
      Overflow := Seam.Routed_Group_At (2);
      Assert (not First.Is_Overflow, "the first group is a normal category");
      Assert_Text ((Ada.Strings.Unbounded.To_String (First.Title)), "Category 1:", "the first group keeps its title");
      Assert (Routed_Contains (1, "--cat1 "), "the first group holds its own entry");
      Assert
        (not Routed_Contains (1, "--cat2 "), "the first group must be untouched when the overflow group is created");
      Assert (Overflow.Is_Overflow, "the second group is the explicit overflow group");
      Assert_Text
        ((Ada.Strings.Unbounded.To_String (Overflow.Title)), "Other options", "the overflow group carries its title");
      Assert
        (Routed_Contains (2, "--cat2 ")
         and then Routed_Contains (2, "--cat3 ")
         and then Routed_Contains (2, "--late1 ")
         and then Routed_Contains (2, "--late2 "),
         "every overflowing category, literal or translated, lands in the overflow group");
   end Test_Overflow_Seam_Limit_Two;

   procedure Test_Overflow_Seam_Limit_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: builder overflow routing at group limit 1 through the internal test seam; no test-verified LLR
      --  states the overflow routing policy
      pragma Unreferenced (T);
      Only : Seam.Routed_Group;
   begin
      Seam.Reset_Routing_Fixture;
      Seam_Append ("Category 1:", "--cat1 ", 1);
      Seam_Append ("Category 2:", "--cat2 ", 1);
      --  Accepted behavior at limit 1 (Track 2 A16/A19): the single normal
      --  group is retitled to the overflow title and flagged Is_Overflow,
      --  keeping the entries of both categories under the overflow header.
      Assert
        (Seam.Routed_Group_Count = 1, "limit 1 keeps a single group, got" & Natural'Image (Seam.Routed_Group_Count));
      Only := Seam.Routed_Group_At (1);
      Assert (Only.Is_Overflow, "limit 1 retitles and flags the single group as the overflow group");
      Assert_Text
        ((Ada.Strings.Unbounded.To_String (Only.Title)),
         "Other options",
         "the retitled group carries the overflow title");
      Assert
        (Routed_Contains (1, "--cat1 ") and then Routed_Contains (1, "--cat2 "),
         "the retitled group keeps both categories' entries");

      --  A late overflow-titled category routes into the retitled group.
      Seam_Append ("Other options", "--late1 ", 1);
      Only := Seam.Routed_Group_At (1);
      Assert
        (Routed_Contains (1, "--late1 "), "a late overflow-titled category at limit 1 lands in the retitled group");
   end Test_Overflow_Seam_Limit_One;

   procedure Test_Overflow_Seam_Collision_Before_Overflow (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: builder overflow routing of an early overflow-titled category through the internal test seam; no
      --  test-verified LLR states the overflow routing policy
      pragma Unreferenced (T);
      First    : Seam.Routed_Group;
      Overflow : Seam.Routed_Group;
   begin
      --  At limit 2 a single "Other options" category arriving before the
      --  overflow group exists is a normal group (Is_Overflow = False),
      --  distinct from the overflow group created later.
      Seam.Reset_Routing_Fixture;
      Seam_Append ("Other options", "--first ", 2);
      Seam_Append ("Category 2:", "--cat2 ", 2);

      Assert
        (Seam.Routed_Group_Count = 2,
         "an early overflow-titled category and a later category are two groups, got"
         & Natural'Image (Seam.Routed_Group_Count));
      First := Seam.Routed_Group_At (1);
      Overflow := Seam.Routed_Group_At (2);
      Assert (not First.Is_Overflow, "the early overflow-titled category is a normal group");
      Assert_Text
        ((Ada.Strings.Unbounded.To_String (First.Title)), "Other options", "the early category keeps its own title");
      Assert (Routed_Contains (1, "--first "), "the early category holds its own entry");
      Assert (not Routed_Contains (1, "--cat2 "), "the early category must not receive the overflowing entry");
      Assert (Overflow.Is_Overflow, "the later category overflows into the explicit overflow group");
      Assert (Routed_Contains (2, "--cat2 "), "the overflow group holds the late entry");
      Assert (not Routed_Contains (2, "--first "), "the overflow group must not absorb the early category's entry");
   end Test_Overflow_Seam_Collision_Before_Overflow;

   procedure Test_Overflow_Seam_Collision_Before_Overflow_Translated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: builder overflow routing of an early translated overflow-titled category through the internal test
      --  seam; no test-verified LLR states the overflow routing policy
      pragma Unreferenced (T);
      First    : Seam.Routed_Group;
      Overflow : Seam.Routed_Group;
   begin
      Seam.Reset_Routing_Fixture;
      I18n.Activate (Collision_Spy'Access, "");
      declare
         Translated : constant Aclida.UTF_8.UTF_8_String :=

            (I18n.Translate
               (I18n.Make_Request (Kind => I18n.Message_Simple, Msgid_Text => "Weird", Msgctxt_Text => "app-text")));
      begin
         Seam_Append (Translated, "--first ", 2);
      end;
      Seam_Append ("Category 2:", "--cat2 ", 2);
      I18n.Deactivate;

      First := Seam.Routed_Group_At (1);
      Overflow := Seam.Routed_Group_At (2);
      Assert (not First.Is_Overflow, "the translated early category is a normal group");
      Assert_Text
        ((Ada.Strings.Unbounded.To_String (First.Title)),
         "Other options",
         "the translation resolves to the overflow title");
      Assert (Routed_Contains (1, "--first "), "the translated early category holds its own entry");
      Assert (Overflow.Is_Overflow, "the later category overflows into the explicit overflow group");
      Assert (Routed_Contains (2, "--cat2 "), "the overflow group holds the late entry");
   end Test_Overflow_Seam_Collision_Before_Overflow_Translated;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Layout_Test) is
      use AUnit.Test_Cases;

      procedure Add (Routine : Test_Routine; Label : String) is
      begin
         Add_Routine (T, (Routine, AUnit.Format (Label)));
      end Add;
   begin
      Add (Test_Continuation_At_Description_Column'Access, "FUNC-HELP-016: continuation at description column");
      Add (Test_Annotations_Wrap_At_Description_Column'Access, "FUNC-HELP-016: Allowed list wraps like the text");
      Add (Test_No_Implicit_Value_Help_Syntax'Access, "D16f: a zero-implicit optional value shows the syntax only");
      Add (Test_Epilogue_Wrapped_Line_By_Line'Access, "FUNC-HELP-016: epilogue wrapped line by line");
      Add (Test_Ellipsis_Counts_One_Column'Access, "FUNC-HELP-016: ellipsis is one display column");
      Add
        (Test_Detailed_Allowed_Layout_Wide_Labels'Access,
         "T1: layout detailed allowed labels align with wide/combining Unicode");
      Add
        (Test_Detailed_Allowed_Renderer_Wide_Labels'Access,
         "T1: renderer detailed allowed labels align with wide/combining Unicode");
      Add
        (Test_Short_Only_Option_Keeps_Placeholder'Access, "T2: short-only value option keeps its <VALUE> placeholder");
      Add
        (Test_Short_Only_Optional_Value_Keeps_Placeholder'Access,
         "R2: short-only optional-value option keeps its <VALUE> placeholder");
      Add (Test_Constrained_String_Allowed_Text'Access, "FUNC-HELP-017: constrained-string allowed text");
      Add (Test_Counter_Shows_No_Default'Access, "FUNC-HELP-017: counter shows no default");
      Add (Test_Builtin_Rows_Per_Level'Access, "FUNC-HELP-017: built-in rows follow the per-level conflicts");
      Add (Test_IR_Builtin_Help_Has_No_Negation'Access, "REQ-IRJSON-015: registry-only flag has no negation");
      Add (Test_IR_Counter_Has_No_Default'Access, "REQ-IRJSON-015: counter has no default");
      Add (Test_Measure_Definition_Width_At_Positive_Last'Access, "C5: Measure_Definition_Width at Positive'Last");
      Add (Test_Configured_Renderer_At_Positive_Last'Access, "C5: configured renderer measurement at Positive'Last");
      Add (Test_Max_Options_And_Many_Categories'Access, "C12: MAX_DECLARATIONS options in one group with 9 categories");
      Add
        (Test_Overflow_Group_Holds_New_Categories'Access,
         "RRC-F1: a new category beyond the group capacity goes to the overflow group");
      Add (Test_Overflow_Group_Title_Translated'Access, "RRC-F2: the overflow group title is translated");
      Add (Test_Overflow_Marker_Translated'Access, "RRC-F2: the overflow marker is translated");
      Add
        (Test_Overflow_App_Category_Named_Overflow_Title'Access,
         "Q13: an application category titled 'Other options' keeps its own entries");
      Add
        (Test_Overflow_Category_Translated_To_Overflow_Title'Access,
         "Q13: an application category translated to the overflow title keeps its own entries");
      Add
        (Test_Overflow_Late_Literal_Collision'Access,
         "A16: a late literal 'Other options' category overflows into the overflow group");
      Add
        (Test_Overflow_Late_Translated_Collision'Access,
         "A16: a late translated 'Other options' category overflows into the overflow group");
      Add
        (Test_Overflow_Seam_Limit_Two'Access,
         "R3: limit 2 creates the overflow group and routes later categories into it");
      Add (Test_Overflow_Seam_Limit_One'Access, "R3: limit 1 retitles the single group to the overflow group");
      Add
        (Test_Overflow_Seam_Collision_Before_Overflow'Access,
         "R3: an early overflow-titled category stays a normal group");
      Add
        (Test_Overflow_Seam_Collision_Before_Overflow_Translated'Access,
         "R3: an early translated overflow-title category stays a normal group");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Layout_Test));
      return Result;
   end Suite;

end Aclida_Help_Layout_Tests;
