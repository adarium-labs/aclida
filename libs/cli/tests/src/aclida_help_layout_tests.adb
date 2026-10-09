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

with Ada.Strings;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Command.Serialization;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Builder;
with Aclida.CLI.Help.Builder.Test_Seam;
with Aclida.CLI.Help.Layout;
with Aclida.CLI.I18n;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.Style;

with Aclida_Integration_Support; use Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;

package body Aclida_Help_Layout_Tests is

   package Args renames Aclida_Occurrence_Test_Support.Args;
   package Cmd renames Aclida_Occurrence_Test_Support.Cmd;
   package Strs renames Aclida_Occurrence_Test_Support.String_Args;
   package Ser renames Aclida.CLI.Command.Serialization;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Help renames Aclida.CLI.Help;
   package Builder renames Aclida.CLI.Help.Builder;
   package Seam renames Aclida.CLI.Help.Builder.Test_Seam;
   package Lay renames Aclida.CLI.Help.Layout;
   package I18n renames Aclida.CLI.I18n;

   use type Root.Exit_Code;
   use type Help.Section_Kind;
   use type Help.Section_Content_Kind;

   function "+" (S : String) return String_Type renames To_String_Type;

   --  U+2026 HORIZONTAL ELLIPSIS as UTF-8 bytes.
   ELLIPSIS : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);

   --  U+754C CJK "world", display width 2 (multi-byte in every backend).
   CJK_WIDE : constant String := Character'Val (16#E7#) & Character'Val (16#95#) & Character'Val (16#8C#);
   --  "e" followed by U+0301 COMBINING ACUTE ACCENT: one display column.
   COMBINING : constant String := "e" & Character'Val (16#CC#) & Character'Val (16#81#);

   --  Decode UTF-8 bytes portably; fall back to the raw bytes on a backend
   --  that cannot carry them (the widths exercised below are UTF-8 input).
   function U8 (Bytes : String) return String_Type
   is (Get_Value_Or (From_UTF_8 (Bytes), To_String_Type (Bytes)));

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
   Cat_1 : aliased constant Args.Category_Description :=
     (Name => +"Category 1:", Description => Empty_String);
   Cat_2 : aliased constant Args.Category_Description :=
     (Name => +"Category 2:", Description => Empty_String);
   Cat_3 : aliased constant Args.Category_Description :=
     (Name => +"Category 3:", Description => Empty_String);
   Cat_4 : aliased constant Args.Category_Description :=
     (Name => +"Category 4:", Description => Empty_String);
   Cat_5 : aliased constant Args.Category_Description :=
     (Name => +"Category 5:", Description => Empty_String);
   Cat_6 : aliased constant Args.Category_Description :=
     (Name => +"Category 6:", Description => Empty_String);
   Cat_7 : aliased constant Args.Category_Description :=
     (Name => +"Category 7:", Description => Empty_String);
   Cat_8 : aliased constant Args.Category_Description :=
     (Name => +"Category 8:", Description => Empty_String);
   Cat_9 : aliased constant Args.Category_Description :=
     (Name => +"Category 9:", Description => Empty_String);
   Cat_10 : aliased constant Args.Category_Description :=
     (Name => +"Category 10:", Description => Empty_String);
   Cat_11 : aliased constant Args.Category_Description :=
     (Name => +"Category 11:", Description => Empty_String);
   Cat_12 : aliased constant Args.Category_Description :=
     (Name => +"Category 12:", Description => Empty_String);
   Cat_13 : aliased constant Args.Category_Description :=
     (Name => +"Category 13:", Description => Empty_String);
   Cat_14 : aliased constant Args.Category_Description :=
     (Name => +"Category 14:", Description => Empty_String);
   Cat_15 : aliased constant Args.Category_Description :=
     (Name => +"Category 15:", Description => Empty_String);
   Cat_16 : aliased constant Args.Category_Description :=
     (Name => +"Category 16:", Description => Empty_String);
   Cat_17 : aliased constant Args.Category_Description :=
     (Name => +"Category 17:", Description => Empty_String);
   Cat_18 : aliased constant Args.Category_Description :=
     (Name => +"Category 18:", Description => Empty_String);
   --  Application category whose title is exactly the overflow title (Q13).
   Cat_Other_Options : aliased constant Args.Category_Description :=
     (Name => +"Other options", Description => Empty_String);
   --  Application category whose host translation is the overflow title (Q13).
   Cat_Weird : aliased constant Args.Category_Description :=
     (Name => +"Weird", Description => Empty_String);

   Category_Of : constant array (1 .. 18) of Args.Category_Access :=
     [1 => Cat_1'Access,
      2 => Cat_2'Access,
      3 => Cat_3'Access,
      4 => Cat_4'Access,
      5 => Cat_5'Access,
      6 => Cat_6'Access,
      7 => Cat_7'Access,
      8 => Cat_8'Access,
      9 => Cat_9'Access,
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
   is (To_UTF_8 (Root.Generate_Help (App, Width => Width)));

   function New_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := Root.New_Root_Command (+"app", +"Demo");
   begin
      Root.Clear_Translation_Function (App);
      return App;
   end New_App;

   function Plain_Flag (Long : String; Short : Character; Description : String) return Args.Flag_Access
   is (Args.New_Flag
         (Long_Name          => +Long,
          Short_Name         => Character_Type'Val (Character'Pos (Short)),
          Description        => +Description,
          No_Negation        => True,
          Hide_Default_Value => True));

   --  Build the Help IR for App with 120 columns (the group structure is
   --  independent of the width).
   function Build_Doc (App : Root.Root_Command_Access) return Help.Help_Document
   is (Builder.Build_Help_Document
         (Root_Cmd   => App,
          Command_Id => Root.Get_Command_Id (App),
          Path       => Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth),
          Use_Path   => False,
          Width      => 120));

   --  Title of the Options-section group whose entries contain Token
   --  ("" when no entry matches).
   function Group_Title_Of_Option (Doc : Help.Help_Document; Token : String) return String is
   begin
      for S in 1 .. Natural (Help.Section_Vectors.Length (Doc.Sections)) loop
         declare
            Sec : constant Help.Help_Section := Help.Section_Vectors.Element (Doc.Sections, S);
         begin
            if Sec.Kind = Help.Section_Options and then Sec.Content.Kind = Help.Content_Group_List then
               for G in 1 .. Natural (Help.Group_Vectors.Length (Sec.Content.Groups)) loop
                  declare
                     Grp : constant Help.Section_Group := Help.Group_Vectors.Element (Sec.Content.Groups, G);
                  begin
                     for I in 1 .. Natural (Help.Definition_Vectors.Length (Grp.Entries)) loop
                        if Ada.Strings.Fixed.Index
                             (To_UTF_8 (Help.Definition_Vectors.Element (Grp.Entries, I).Left_Column), Token) > 0
                        then
                           return To_UTF_8 (Grp.Title);
                        end if;
                     end loop;
                  end;
               end loop;
            end if;
         end;
      end loop;
      return "";
   end Group_Title_Of_Option;

   --  True when any grouped entry of any section has Token in its left
   --  column (used for the Environment variables overflow marker).
   function Doc_Has_Group_Entry (Doc : Help.Help_Document; Token : String) return Boolean is
   begin
      for S in 1 .. Natural (Help.Section_Vectors.Length (Doc.Sections)) loop
         declare
            Sec : constant Help.Help_Section := Help.Section_Vectors.Element (Doc.Sections, S);
         begin
            if Sec.Content.Kind = Help.Content_Group_List then
               for G in 1 .. Natural (Help.Group_Vectors.Length (Sec.Content.Groups)) loop
                  declare
                     Grp : constant Help.Section_Group := Help.Group_Vectors.Element (Sec.Content.Groups, G);
                  begin
                     for I in 1 .. Natural (Help.Definition_Vectors.Length (Grp.Entries)) loop
                        if Ada.Strings.Fixed.Index
                             (To_UTF_8 (Help.Definition_Vectors.Element (Grp.Entries, I).Left_Column), Token) > 0
                        then
                           return True;
                        end if;
                     end loop;
                  end;
               end loop;
            end if;
         end;
      end loop;
      return False;
   end Doc_Has_Group_Entry;

   --  The first Options-section group whose entries contain Token; its Title
   --  is "" when no group matches.  Used by the overflow-collision tests to
   --  identify a group by content, never by title alone (Q13).
   function Group_Containing (Doc : Help.Help_Document; Token : String) return Help.Section_Group is
      Empty_Group : Help.Section_Group;
   begin
      for S in 1 .. Natural (Help.Section_Vectors.Length (Doc.Sections)) loop
         declare
            Sec : constant Help.Help_Section := Help.Section_Vectors.Element (Doc.Sections, S);
         begin
            if Sec.Kind = Help.Section_Options and then Sec.Content.Kind = Help.Content_Group_List then
               for G in 1 .. Natural (Help.Group_Vectors.Length (Sec.Content.Groups)) loop
                  declare
                     Grp : constant Help.Section_Group := Help.Group_Vectors.Element (Sec.Content.Groups, G);
                  begin
                     for I in 1 .. Natural (Help.Definition_Vectors.Length (Grp.Entries)) loop
                        if Ada.Strings.Fixed.Index
                             (To_UTF_8 (Help.Definition_Vectors.Element (Grp.Entries, I).Left_Column), Token) > 0
                        then
                           return Grp;
                        end if;
                     end loop;
                  end;
               end loop;
            end if;
         end;
      end loop;
      return Empty_Group;
   end Group_Containing;

   --  True when Grp has an entry whose left column contains Token.
   function Group_Contains_Token (Grp : Help.Section_Group; Token : String) return Boolean is
   begin
      for I in 1 .. Natural (Help.Definition_Vectors.Length (Grp.Entries)) loop
         if Ada.Strings.Fixed.Index
              (To_UTF_8 (Help.Definition_Vectors.Element (Grp.Entries, I).Left_Column), Token) > 0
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
      Msgid       : String_Type;
      Msgctxt     : String_Type;
      Param_Count : Natural;
      Param_1     : String_Type;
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

   function Marker_Spy (Request : I18n.Translation_Request) return String_Type is
      Text : constant String := To_Latin_1 (Request.Msgid);
   begin
      if Spy_Count < Max_Spy_Records then
         Spy_Count := Spy_Count + 1;
         Spy_Records (Spy_Count) :=
           (Msgid       => Request.Msgid,
            Msgctxt     => Request.Msgctxt,
            Param_Count => Natural (Request.Param_Count),
            Param_1     => (if Request.Param_Count >= 1 then Request.Params (1) else Empty_String));
      end if;
      if Request.Param_Count >= 1 then
         return +("T(" & Replace_First (Text, "{0}", To_Latin_1 (Request.Params (1))) & ")");
      end if;
      return +("T(" & Text & ")");
   end Marker_Spy;

   function Spy_Requested (Msgid : String; Ctxt : String) return Boolean is
   begin
      for I in 1 .. Spy_Count loop
         if To_Latin_1 (Spy_Records (I).Msgid) = Msgid and then To_Latin_1 (Spy_Records (I).Msgctxt) = Ctxt then
            return True;
         end if;
      end loop;
      return False;
   end Spy_Requested;

   --  Parameter of the last recorded "{0} more" request ("" when absent).
   function Spy_Marker_Param return String is
      Result : String_Type := Empty_String;
   begin
      for I in 1 .. Spy_Count loop
         if To_Latin_1 (Spy_Records (I).Msgid) = "{0} more" and then Spy_Records (I).Param_Count = 1 then
            Result := Spy_Records (I).Param_1;
         end if;
      end loop;
      return To_Latin_1 (Result);
   end Spy_Marker_Param;

   --  Translation seam for the Q13 collision test: the application category
   --  "Weird" translates to the overflow title, everything else passes
   --  through unchanged.
   function Collision_Spy (Request : I18n.Translation_Request) return String_Type is
   begin
      if To_Latin_1 (Request.Msgctxt) = "app-text" and then To_Latin_1 (Request.Msgid) = "Weird" then
         return +"Other options";
      end if;
      return Request.Msgid;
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
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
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
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Format  : constant Args.Argument_Access :=
        Strs.Create_Option (Long_Name => +"format", Short_Name => 'f', Description => +"Output format");
      Allowed : Strs.Value_Vector := Strs.Value_Vectors.Empty_Vector;
   begin
      Strs.Value_Vectors.Append (Allowed, +"json");
      Strs.Value_Vectors.Append (Allowed, +"yaml");
      Strs.Value_Vectors.Append (Allowed, +"text");
      Strs.Value_Vectors.Append (Allowed, +"markdown");
      Strs.Value_Vectors.Append (Allowed, +"html");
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
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Set_Epilogue
        (App,
         +("Examples:"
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
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option
        (App,
         Strs.Create_Option
           (Long_Name => +"tag", Short_Name => 't', Description => +"Tag", Occurrences => Args.Repeatable));
      Root.Add_Option (App, Strs.Create_Option (Long_Name => +"output", Short_Name => 'o', Description => +"Output"));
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
   function Detail (Label : String_Type; Description : String_Type) return Args.Allowed_Value_Detail
   is ((Label => Label, Description => Description));

   procedure Test_Detailed_Allowed_Layout_Wide_Labels (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      Details : Args.Allowed_Value_Details;
      Ann     : Help.Annotation (Help.Annot_Allowed_Values_Detailed);
      Def_Entry : Help.Definition_Entry;
      List    : Help.Definition_List (Help.Max_Entries_Per_Section);
      Text    : String_Type;
      Col_1   : Natural;
      Col_2   : Natural;
      Col_3   : Natural;
   begin
      Args.Allowed_Value_Detail_Vectors.Append (Details, Detail (U8 ("a"), +"desc-one"));
      Args.Allowed_Value_Detail_Vectors.Append (Details, Detail (U8 (CJK_WIDE), +"desc-two"));
      Args.Allowed_Value_Detail_Vectors.Append (Details, Detail (U8 (COMBINING), +"desc-three"));
      Ann.Details := Details;
      Def_Entry.Left_Column := +"-a";
      Def_Entry.Right_Column := +"Alpha";
      Def_Entry.Is_Deprecated := False;
      Def_Entry.Is_Hidden := False;
      Help.Annotation_Vectors.Append (Def_Entry.Annotations, Ann);
      Help.Definition_Vectors.Append (List, Def_Entry);

      Text := Lay.Render_Definition_List (List, 10, 80);
      Col_1 := Column_Of (To_UTF_8 (Text), "desc-one");
      Col_2 := Column_Of (To_UTF_8 (Text), "desc-two");
      Col_3 := Column_Of (To_UTF_8 (Text), "desc-three");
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
      App  : constant Root.Root_Command_Access := New_App;
      Opt  : constant Args.Argument_Access := Axis_Enums.Create_Option (Long_Name => +"axis");
   begin
      Axis_Enums.Reset_Descriptions;
      Axis_Enums.Reset_Representation_Configuration;
      Axis_Enums.Set_Value_Representation (Horizontal, U8 ("a"));
      Axis_Enums.Set_Value_Representation (Vertical, U8 (CJK_WIDE));
      Axis_Enums.Set_Value_Representation (Diagonal, U8 (COMBINING));
      Axis_Enums.Set_Value_Description (Horizontal, +"desc-one");
      Axis_Enums.Set_Value_Description (Vertical, +"desc-two");
      Axis_Enums.Set_Value_Description (Diagonal, +"desc-three");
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
   --  R1 / W2RH-R1: the legacy registry/format renderer
   --  (Render_Allowed_Block, reached through the public Help.Format_Argument)
   --  must measure its allowed-value labels in display columns too.
   ---------------------------------------------------------------------------

   procedure Test_Legacy_Allowed_Block_Wide_Labels (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access := Axis_Enums.Create_Option (Long_Name => +"axis");
   begin
      Axis_Enums.Reset_Descriptions;
      Axis_Enums.Reset_Representation_Configuration;
      Axis_Enums.Set_Value_Representation (Horizontal, U8 ("a"));
      Axis_Enums.Set_Value_Representation (Vertical, U8 (CJK_WIDE));
      Axis_Enums.Set_Value_Representation (Diagonal, U8 (COMBINING));
      Axis_Enums.Set_Value_Description (Horizontal, +"desc-one");
      Axis_Enums.Set_Value_Description (Vertical, +"desc-two");
      Axis_Enums.Set_Value_Description (Diagonal, +"desc-three");

      declare
         Text  : constant String := To_UTF_8 (Help.Format_Argument (Opt, 80));
         Col_1 : constant Natural := Column_Of (Text, "desc-one");
         Col_2 : constant Natural := Column_Of (Text, "desc-two");
         Col_3 : constant Natural := Column_Of (Text, "desc-three");
      begin
         Axis_Enums.Reset_Descriptions;
         Axis_Enums.Reset_Representation_Configuration;
         Assert
           (Col_1 = Col_2 and then Col_2 = Col_3,
            "legacy Render_Allowed_Block: wide/combining labels must align with ASCII, got"
            & Natural'Image (Col_1)
            & "/"
            & Natural'Image (Col_2)
            & "/"
            & Natural'Image (Col_3));
      end;
   end Test_Legacy_Allowed_Block_Wide_Labels;

   ---------------------------------------------------------------------------
   --  T2 / sol:F9: a value-taking option that has only a short name keeps
   --  its <VALUE> placeholder (and the repeatable suffix) in terminal help.
   ---------------------------------------------------------------------------

   procedure Test_Short_Only_Option_Keeps_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Single  : constant Args.Argument_Access :=
        Strs.Create_Option (Short_Name => 'x', Description => +"Xray");
      Repeat  : constant Args.Argument_Access :=
        Strs.Create_Option (Short_Name => 'y', Description => +"Yank", Occurrences => Args.Repeatable);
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
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Single  : constant Args.Argument_Access :=
        Strs.Create_Optional_Value_Option (Short_Name => 'x', Implicit_Value => +"auto", Description => +"Xray");
      Repeat  : constant Args.Argument_Access :=
        Strs.Create_Optional_Value_Option
          (Short_Name  => 'y',
           Implicit_Value => +"auto",
           Description => +"Yank",
           Occurrences => Args.Repeatable);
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

   ---------------------------------------------------------------------------
   --  FUNC-HELP-017: constrained-string allowed text
   ---------------------------------------------------------------------------

   procedure Test_Constrained_String_Allowed_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);

      function Text (Arg : Args.Argument_Access) return String
      is (To_UTF_8 (Args.Get_Allowed_Values_Description (Arg.all)));

      Values : constant Args.Argument_Access := Strs.Create_Option (Long_Name => +"speed");
      Both   : constant Args.Argument_Access := Strs.Create_Option (Long_Name => +"user");
      Min    : constant Args.Argument_Access := Strs.Create_Option (Long_Name => +"name");
      List   : Strs.Value_Vector := Strs.Value_Vectors.Empty_Vector;
   begin
      Strs.Value_Vectors.Append (List, +"quick");
      Strs.Value_Vectors.Append (List, +"slow");
      Strs.Value_Vectors.Append (List, +"debug");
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
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Flag
        (App,
         Args.New_Flag
           (Long_Name   => +"debug",
            Short_Name  => 'd',
            Description => +"Debug",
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

   procedure Test_Builtin_Rows_Follow_Conflicts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Sub : Cmd.Command := Cmd.Make_Command (+"run", +"Run it");
      Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (App, Sub, Id);
      --  -V and -h are taken by a sub-command only: the run-time check
      --  covers the whole tree, so the root rows change too.
      Root.Add_Flag (App, Id, Plain_Flag ("verbose", 'V', "Verbose"));
      Root.Add_Flag (App, Id, Plain_Flag ("human", 'h', "Human sizes"));
      Assert_Text
        (Section (Help_Of (App, 80), "Options:"),
         "  -?, --help  Display this help message and exit"
         & LF
         & "  --version   Display version information and exit"
         & LF,
         "root rows");
      declare
         R : constant Captured_Run := Run_Captured (App, "--help");
      begin
         Assert (Has (R.Stdout, LF & "  --version   Display version information and exit" & LF), "run: " & R.Stdout);
      end;
   end Test_Builtin_Rows_Follow_Conflicts;

   ---------------------------------------------------------------------------
   --  REQ-IRJSON-015: flag facets
   ---------------------------------------------------------------------------

   --  Dump of Root_C, with Arg as its one feed entry when With_Arg.
   function Dump_Root (Root_C : Cmd.Command; Arg : Args.Argument_Access; With_Arg : Boolean) return String is
      Reg     : Cmd.Command_Registry := Cmd.Create_Registry;
      Root_Id : Cmd.Command_Id;
   begin
      Cmd.Add_Command (Reg, Root_C, Root_Id);
      declare
         Input : Ser.Dump_Input :=
           Ser.Make_Dump_Input (Reg, Root_Id, App_Version => Empty_String, Env_Prefix => Empty_String);
      begin
         if With_Arg then
            Ser.Add_Dump_Arg (Input, Root_Id, Arg);
         end if;
         return To_UTF_8 (Ser.Serialize_To_JSON (Input));
      end;
   end Dump_Root;

   function Dump (Root_C : Cmd.Command; Arg : Args.Argument_Access) return String
   is (Dump_Root (Root_C, Arg, With_Arg => True));

   function Dump (Root_C : Cmd.Command) return String
   is (Dump_Root (Root_C, Args.To_Argument_Access (Args.New_Flag (Long_Name => +"unused")), With_Arg => False));

   procedure Test_IR_Builtin_Help_Has_No_Negation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root_C : Cmd.Command := Cmd.Make_Root_Command (+"irapp", +"IR fixture");
   begin
      Cmd.Add_Option (Root_C, Par.Def_Flag ('h', +"help", +"Display this help message and exit"));
      declare
         Json : constant String := Dump (Root_C);
      begin
         Assert (Has (Json, """x-aclida-no-negation"": true"), "registry-only flag: " & Json);
      end;
   end Test_IR_Builtin_Help_Has_No_Negation;

   procedure Test_IR_Counter_Has_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Counter : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"debug", Description => +"Debug", Occurrences => Args.Repeatable);
      Plain   : constant Args.Flag_Access := Args.New_Flag (Long_Name => +"quiet", Description => +"Quiet");
   begin
      declare
         Json : constant String :=
           Dump (Cmd.Make_Root_Command (+"irapp", +"IR fixture"), Args.To_Argument_Access (Counter));
      begin
         Assert (not Has (Json, """x-aclida-default"""), "counter carries no default: " & Json);
      end;
      declare
         Json : constant String :=
           Dump (Cmd.Make_Root_Command (+"irapp", +"IR fixture"), Args.To_Argument_Access (Plain));
      begin
         Assert (Has (Json, """x-aclida-default"": ""false"""), "plain flag keeps its default: " & Json);
      end;
   end Test_IR_Counter_Has_No_Default;

   ---------------------------------------------------------------------------
   --  C5: width arithmetic is overflow-safe at every legal width
   ---------------------------------------------------------------------------

   procedure Test_Measure_Definition_Width_At_Positive_Last (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      Entries  : Help.Definition_List (Help.Max_Entries_Per_Section);
      Entry_1  : Help.Definition_Entry;
      Measured : Natural;
   begin
      Entry_1.Left_Column := +"--verbose";
      Entry_1.Right_Column := +"Enable verbose output";
      Entry_1.Is_Deprecated := False;
      Entry_1.Is_Hidden := False;
      Help.Definition_Vectors.Append (Entries, Entry_1);

      --  Pre-fix the measurement overflows at Width * 40 / 100 and raises
      --  Constraint_Error before any assertion runs.
      Measured := Lay.Measure_Definition_Width (Entries, Positive'Last);
      Assert
        (Measured = Length (Entry_1.Left_Column),
         "measurement at Positive'Last must stay the natural column width");
   end Test_Measure_Definition_Width_At_Positive_Last;

   procedure Test_Configured_Renderer_At_Positive_Last (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Config : Root.Options_Format_Config;
   begin
      --  A non-default config routes Options rendering through the configured
      --  path (Measure_Configured_Left_Width), the renderer's C5 site.
      Config.Length := 1;
      Config.Fields (1) :=
        (Field => Root.Field_Long_Flag, Placement => Root.Placement_Left, Separator => +" ");
      Root.Set_Options_Format_Config (App, Config);
      Root.Add_Option (App, Strs.Create_Option (Long_Name => +"alpha", Description => +"Alpha option"));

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
      --@covers llr_12_help.8 llr_12_help.15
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
              Strs.Create_Option (Long_Name => +("opt" & Image_Of (I)), Description => +"An option");
         begin
            Args.Set_Category (Option.all, Category);
            Root.Add_Option (App, Option);
         end;
      end loop;

      declare
         Run : constant Captured_Run := Run_Captured (App, "--help");
      begin
         Assert
           (Run.Code = Root.Exit_Success,
            "help with MAX_DECLARATIONS options and 9 categories must exit 0");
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
      --@covers llr_12_help.8 llr_12_help.15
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
              Strs.Create_Option (Long_Name => +("cat" & Image_Of (I)), Description => +"An option");
         begin
            Args.Set_Category (Option.all, Category_Of (I));
            Root.Add_Option (App, Option);
         end;
      end loop;
      Doc := Build_Doc (App);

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
      --@covers llr_12_help.8 llr_12_help.15
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Doc : Help.Help_Document;
   begin
      I18n.Deactivate;
      Spy_Count := 0;
      for I in 1 .. 18 loop
         declare
            Option : constant Args.Argument_Access :=
              Strs.Create_Option (Long_Name => +("cat" & Image_Of (I)), Description => +"An option");
         begin
            Args.Set_Category (Option.all, Category_Of (I));
            Root.Add_Option (App, Option);
         end;
      end loop;
      I18n.Activate (Marker_Spy'Access, Empty_String);
      Doc := Build_Doc (App);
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
      --@covers llr_12_help.8 llr_12_help.15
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
         Root.Add_Environment_Variable
           (App, Strs.Create_Environment_Variable (Name => +("APP_VAR_" & Image_Of (I))));
      end loop;
      I18n.Activate (Marker_Spy'Access, Empty_String);
      Doc := Build_Doc (App);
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

   procedure Test_Overflow_App_Category_Named_Overflow_Title
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_12_help.8 llr_12_help.15
      pragma Unreferenced (T);
      App            : constant Root.Root_Command_Access := New_App;
      Doc            : Help.Help_Document;
      App_Group      : Help.Section_Group;
      Overflow_Group : Help.Section_Group;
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
              Strs.Create_Option (Long_Name => +("cat" & Image_Of (I)), Description => +"An option");
         begin
            Args.Set_Category (Option.all, Category);
            Root.Add_Option (App, Option);
         end;
      end loop;
      Doc := Build_Doc (App);

      App_Group      := Group_Containing (Doc, "--cat1 ");
      Overflow_Group := Group_Containing (Doc, "--cat16 ");

      Assert (not App_Group.Is_Overflow, "the application category is a normal (non-overflow) group");
      Assert (Overflow_Group.Is_Overflow, "the overflowing category is the overflow group");
      Assert_Text
        (To_UTF_8 (App_Group.Title), "Other options", "the application category keeps its title");
      Assert
        (Natural (Help.Definition_Vectors.Length (App_Group.Entries)) = 1,
         "the application category titled 'Other options' must hold only its own entry, got"
         & Natural'Image (Natural (Help.Definition_Vectors.Length (App_Group.Entries))));
      Assert
        (not Group_Contains_Token (App_Group, "--cat16 "),
         "the application category must not receive an overflowing category's entry");

      Assert_Text
        (To_UTF_8 (Overflow_Group.Title),
         "Other options",
         "the overflowing entries sit under the overflow group title");
      Assert
        (Group_Contains_Token (Overflow_Group, "--cat17 ")
         and then Group_Contains_Token (Overflow_Group, "--cat18 "),
         "the overflow group must hold every overflowing category entry");
      Assert
        (not Group_Contains_Token (Overflow_Group, "--cat1 "),
         "the overflow group must not hold the application category's entry");
   end Test_Overflow_App_Category_Named_Overflow_Title;

   procedure Test_Overflow_Category_Translated_To_Overflow_Title
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_12_help.8 llr_12_help.15
      pragma Unreferenced (T);
      App            : constant Root.Root_Command_Access := New_App;
      Doc            : Help.Help_Document;
      App_Group      : Help.Section_Group;
      Overflow_Group : Help.Section_Group;
   begin
      I18n.Deactivate;
      for I in 1 .. 18 loop
         declare
            Category : constant Args.Category_Access :=
              (if I = 1 then Cat_Weird'Access else Category_Of (I - 1));
            Option   : constant Args.Argument_Access :=
              Strs.Create_Option (Long_Name => +("cat" & Image_Of (I)), Description => +"An option");
         begin
            Args.Set_Category (Option.all, Category);
            Root.Add_Option (App, Option);
         end;
      end loop;
      I18n.Activate (Collision_Spy'Access, Empty_String);
      Doc := Build_Doc (App);
      I18n.Deactivate;

      App_Group      := Group_Containing (Doc, "--cat1 ");
      Overflow_Group := Group_Containing (Doc, "--cat16 ");

      Assert (not App_Group.Is_Overflow, "the application category is a normal (non-overflow) group");
      Assert (Overflow_Group.Is_Overflow, "the overflowing category is the overflow group");
      Assert_Text
        (To_UTF_8 (App_Group.Title),
         "Other options",
         "the translated application category keeps the overflow title as its own");
      Assert
        (Natural (Help.Definition_Vectors.Length (App_Group.Entries)) = 1,
         "the translated application category must hold only its own entry, got"
         & Natural'Image (Natural (Help.Definition_Vectors.Length (App_Group.Entries))));
      Assert
        (not Group_Contains_Token (App_Group, "--cat16 "),
         "the translated application category must not receive an overflowing category's entry");

      Assert_Text
        (To_UTF_8 (Overflow_Group.Title),
         "Other options",
         "the overflowing entries sit under the overflow group title");
      Assert
        (Group_Contains_Token (Overflow_Group, "--cat17 ")
         and then Group_Contains_Token (Overflow_Group, "--cat18 "),
         "the overflow group must hold every overflowing category entry");
      Assert
        (not Group_Contains_Token (Overflow_Group, "--cat1 "),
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
     (App : Root.Root_Command_Access; Count : Natural; Collision_Of : Args.Category_Access)
   is
   begin
      for I in 1 .. Count loop
         declare
            Option : constant Args.Argument_Access :=
              Strs.Create_Option (Long_Name => +("cat" & Image_Of (I)), Description => +"An option");
         begin
            Args.Set_Category (Option.all, Category_Of (I));
            Root.Add_Option (App, Option);
         end;
      end loop;
      declare
         Late_Option : constant Args.Argument_Access :=
           Strs.Create_Option (Long_Name => +"late", Description => +"Late option");
      begin
         Args.Set_Category (Late_Option.all, Collision_Of);
         Root.Add_Option (App, Late_Option);
      end;
   end Add_Categories_Then_Collision;

   procedure Test_Overflow_Late_Literal_Collision (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.8 llr_12_help.15
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Doc      : Help.Help_Document;
      Late_Grp : Help.Section_Group;
   begin
      I18n.Deactivate;
      Add_Categories_Then_Collision
        (App, Real_Group_Slots + 1, Cat_Other_Options'Access);
      Doc := Build_Doc (App);
      Late_Grp := Group_Containing (Doc, "--late ");
      Assert
        (Late_Grp.Is_Overflow,
         "a late category literally titled 'Other options' must route into the overflow group");
      Assert_Text (To_UTF_8 (Late_Grp.Title), "Other options", "the overflow group carries its title");
      Assert
        (Group_Contains_Token (Late_Grp, "--cat" & Image_Of (Real_Group_Slots + 1) & " "),
         "the overflow group keeps the earlier overflowing entry alongside the late category");
   end Test_Overflow_Late_Literal_Collision;

   procedure Test_Overflow_Late_Translated_Collision (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.8 llr_12_help.15
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Doc      : Help.Help_Document;
      Late_Grp : Help.Section_Group;
   begin
      I18n.Deactivate;
      Add_Categories_Then_Collision (App, Real_Group_Slots + 1, Cat_Weird'Access);
      I18n.Activate (Collision_Spy'Access, Empty_String);
      Doc := Build_Doc (App);
      I18n.Deactivate;
      Late_Grp := Group_Containing (Doc, "--late ");
      Assert
        (Late_Grp.Is_Overflow,
         "a late category translated to 'Other options' must route into the overflow group");
      Assert_Text
        (To_UTF_8 (Late_Grp.Title),
         "Other options",
         "the overflow group carries the translated overflow title");
      Assert
        (Group_Contains_Token (Late_Grp, "--cat" & Image_Of (Real_Group_Slots + 1) & " "),
         "the overflow group keeps the earlier overflowing entry alongside the late category");
   end Test_Overflow_Late_Translated_Collision;

   ---------------------------------------------------------------------------
   --  R3 / W2RH-R3: overflow routing at group limits 1 and 2 through the
   --  internal test seam (Track 2 A19 option A).  The Group_List capacity
   --  stays the compile-time constant; only the routing limit varies.
   ---------------------------------------------------------------------------

   --  Append one entry whose left column is Token to Groups at an explicit
   --  group limit.
   procedure Seam_Append
     (Groups : in out Help.Group_List;
      Title  : String_Type;
      Token  : String_Type;
      Limit  : Positive)
   is
      E : Help.Definition_Entry;
   begin
      E.Left_Column := Token;
      E.Right_Column := Empty_String;
      E.Is_Deprecated := False;
      E.Is_Hidden := False;
      Seam.Append_Group_Entry (Groups, Title, Empty_String, 0, E, Limit);
   end Seam_Append;

   procedure Test_Overflow_Seam_Limit_Two (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.8 llr_12_help.15
      pragma Unreferenced (T);
      Groups   : Help.Group_List (Help.Max_Groups_Per_Section);
      First    : Help.Section_Group;
      Overflow : Help.Section_Group;
   begin
      --  Limit 2: one real category slot plus the reserved overflow slot.
      Seam_Append (Groups, +"Category 1:", +"--cat1 ", 2);
      Seam_Append (Groups, +"Category 2:", +"--cat2 ", 2);
      Seam_Append (Groups, +"Category 3:", +"--cat3 ", 2);
      --  A late category whose resolved title (literal or translated) equals
      --  the overflow title; routing keys on Is_Overflow, not the title.
      Seam_Append (Groups, +"Other options", +"--late1 ", 2);
      I18n.Activate (Collision_Spy'Access, Empty_String);
      declare
         Translated : constant String_Type :=
           I18n.Translate ((Msgid => +"Weird", Msgctxt => +"app-text", others => <>));
      begin
         Seam_Append (Groups, Translated, +"--late2 ", 2);
      end;
      I18n.Deactivate;

      Assert
        (Natural (Help.Group_Vectors.Length (Groups)) = 2,
         "limit 2 must keep one normal group and one overflow group, got"
         & Natural'Image (Natural (Help.Group_Vectors.Length (Groups))));
      First    := Help.Group_Vectors.Element (Groups, 1);
      Overflow := Help.Group_Vectors.Element (Groups, 2);
      Assert (not First.Is_Overflow, "the first group is a normal category");
      Assert_Text (To_UTF_8 (First.Title), "Category 1:", "the first group keeps its title");
      Assert (Group_Contains_Token (First, "--cat1 "), "the first group holds its own entry");
      Assert
        (not Group_Contains_Token (First, "--cat2 "),
         "the first group must be untouched when the overflow group is created");
      Assert (Overflow.Is_Overflow, "the second group is the explicit overflow group");
      Assert_Text (To_UTF_8 (Overflow.Title), "Other options", "the overflow group carries its title");
      Assert
        (Group_Contains_Token (Overflow, "--cat2 ")
         and then Group_Contains_Token (Overflow, "--cat3 ")
         and then Group_Contains_Token (Overflow, "--late1 ")
         and then Group_Contains_Token (Overflow, "--late2 "),
         "every overflowing category, literal or translated, lands in the overflow group");
   end Test_Overflow_Seam_Limit_Two;

   procedure Test_Overflow_Seam_Limit_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.8 llr_12_help.15
      pragma Unreferenced (T);
      Groups : Help.Group_List (Help.Max_Groups_Per_Section);
      Only   : Help.Section_Group;
   begin
      Seam_Append (Groups, +"Category 1:", +"--cat1 ", 1);
      Seam_Append (Groups, +"Category 2:", +"--cat2 ", 1);
      --  Accepted behavior at limit 1 (Track 2 A16/A19): the single normal
      --  group is retitled to the overflow title and flagged Is_Overflow,
      --  keeping the entries of both categories under the overflow header.
      Assert
        (Natural (Help.Group_Vectors.Length (Groups)) = 1,
         "limit 1 keeps a single group, got" & Natural'Image (Natural (Help.Group_Vectors.Length (Groups))));
      Only := Help.Group_Vectors.Element (Groups, 1);
      Assert (Only.Is_Overflow, "limit 1 retitles and flags the single group as the overflow group");
      Assert_Text (To_UTF_8 (Only.Title), "Other options", "the retitled group carries the overflow title");
      Assert
        (Group_Contains_Token (Only, "--cat1 ") and then Group_Contains_Token (Only, "--cat2 "),
         "the retitled group keeps both categories' entries");

      --  A late overflow-titled category routes into the retitled group.
      Seam_Append (Groups, +"Other options", +"--late1 ", 1);
      Only := Help.Group_Vectors.Element (Groups, 1);
      Assert
        (Group_Contains_Token (Only, "--late1 "),
         "a late overflow-titled category at limit 1 lands in the retitled group");
   end Test_Overflow_Seam_Limit_One;

   procedure Test_Overflow_Seam_Collision_Before_Overflow (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.8 llr_12_help.15
      pragma Unreferenced (T);
      Groups   : Help.Group_List (Help.Max_Groups_Per_Section);
      First    : Help.Section_Group;
      Overflow : Help.Section_Group;
   begin
      --  At limit 2 a single "Other options" category arriving before the
      --  overflow group exists is a normal group (Is_Overflow = False),
      --  distinct from the overflow group created later.
      Seam_Append (Groups, +"Other options", +"--first ", 2);
      Seam_Append (Groups, +"Category 2:", +"--cat2 ", 2);

      Assert
        (Natural (Help.Group_Vectors.Length (Groups)) = 2,
         "an early overflow-titled category and a later category are two groups, got"
         & Natural'Image (Natural (Help.Group_Vectors.Length (Groups))));
      First    := Help.Group_Vectors.Element (Groups, 1);
      Overflow := Help.Group_Vectors.Element (Groups, 2);
      Assert (not First.Is_Overflow, "the early overflow-titled category is a normal group");
      Assert_Text (To_UTF_8 (First.Title), "Other options", "the early category keeps its own title");
      Assert (Group_Contains_Token (First, "--first "), "the early category holds its own entry");
      Assert
        (not Group_Contains_Token (First, "--cat2 "),
         "the early category must not receive the overflowing entry");
      Assert (Overflow.Is_Overflow, "the later category overflows into the explicit overflow group");
      Assert (Group_Contains_Token (Overflow, "--cat2 "), "the overflow group holds the late entry");
      Assert
        (not Group_Contains_Token (Overflow, "--first "),
         "the overflow group must not absorb the early category's entry");
   end Test_Overflow_Seam_Collision_Before_Overflow;

   procedure Test_Overflow_Seam_Collision_Before_Overflow_Translated
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_12_help.8 llr_12_help.15
      pragma Unreferenced (T);
      Groups   : Help.Group_List (Help.Max_Groups_Per_Section);
      First    : Help.Section_Group;
      Overflow : Help.Section_Group;
   begin
      I18n.Activate (Collision_Spy'Access, Empty_String);
      declare
         Translated : constant String_Type :=
           I18n.Translate ((Msgid => +"Weird", Msgctxt => +"app-text", others => <>));
      begin
         Seam_Append (Groups, Translated, +"--first ", 2);
      end;
      Seam_Append (Groups, +"Category 2:", +"--cat2 ", 2);
      I18n.Deactivate;

      First    := Help.Group_Vectors.Element (Groups, 1);
      Overflow := Help.Group_Vectors.Element (Groups, 2);
      Assert (not First.Is_Overflow, "the translated early category is a normal group");
      Assert_Text (To_UTF_8 (First.Title), "Other options", "the translation resolves to the overflow title");
      Assert (Group_Contains_Token (First, "--first "), "the translated early category holds its own entry");
      Assert (Overflow.Is_Overflow, "the later category overflows into the explicit overflow group");
      Assert (Group_Contains_Token (Overflow, "--cat2 "), "the overflow group holds the late entry");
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
      Add (Test_Epilogue_Wrapped_Line_By_Line'Access, "FUNC-HELP-016: epilogue wrapped line by line");
      Add (Test_Ellipsis_Counts_One_Column'Access, "FUNC-HELP-016: ellipsis is one display column");
      Add
        (Test_Detailed_Allowed_Layout_Wide_Labels'Access,
         "T1: layout detailed allowed labels align with wide/combining Unicode");
      Add
        (Test_Detailed_Allowed_Renderer_Wide_Labels'Access,
         "T1: renderer detailed allowed labels align with wide/combining Unicode");
      Add
        (Test_Short_Only_Option_Keeps_Placeholder'Access,
         "T2: short-only value option keeps its <VALUE> placeholder");
      Add
        (Test_Legacy_Allowed_Block_Wide_Labels'Access,
         "R1: legacy Render_Allowed_Block aligns wide/combining labels");
      Add
        (Test_Short_Only_Optional_Value_Keeps_Placeholder'Access,
         "R2: short-only optional-value option keeps its <VALUE> placeholder");
      Add (Test_Constrained_String_Allowed_Text'Access, "FUNC-HELP-017: constrained-string allowed text");
      Add (Test_Counter_Shows_No_Default'Access, "FUNC-HELP-017: counter shows no default");
      Add (Test_Builtin_Rows_Follow_Conflicts'Access, "FUNC-HELP-017: built-in rows follow the tree-wide conflicts");
      Add (Test_IR_Builtin_Help_Has_No_Negation'Access, "REQ-IRJSON-015: registry-only flag has no negation");
      Add (Test_IR_Counter_Has_No_Default'Access, "REQ-IRJSON-015: counter has no default");
      Add
        (Test_Measure_Definition_Width_At_Positive_Last'Access,
         "C5: Measure_Definition_Width at Positive'Last");
      Add
        (Test_Configured_Renderer_At_Positive_Last'Access,
         "C5: configured renderer measurement at Positive'Last");
      Add
        (Test_Max_Options_And_Many_Categories'Access,
         "C12: MAX_DECLARATIONS options in one group with 9 categories");
      Add
        (Test_Overflow_Group_Holds_New_Categories'Access,
         "RRC-F1: a new category beyond the group capacity goes to the overflow group");
      Add
        (Test_Overflow_Group_Title_Translated'Access,
         "RRC-F2: the overflow group title is translated");
      Add
        (Test_Overflow_Marker_Translated'Access,
         "RRC-F2: the overflow marker is translated");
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
      Add
        (Test_Overflow_Seam_Limit_One'Access,
         "R3: limit 1 retitles the single group to the overflow group");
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
      Result.Add_Test (new Layout_Test);
      return Result;
   end Suite;

end Aclida_Help_Layout_Tests;
