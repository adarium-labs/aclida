-------------------------------------------------------------------------------
--  aclida_docgen - Markdown_Renderer: per-command GFM page assembly (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Model + Tool_Options -> GFM page set (MARKDOWN-DOC-GEN, tech spec
--  sections 4.1-4.6).  One Markdown page per non-hidden command, level-order
--  in registration order (matching the man renderer); each page assembles
--  its sections in the fixed 4.3 order with conditional omission.  Token
--  fields go through Markdown_Escape.Code_Span, free text through
--  Escape_Text/Escape_Table_Cell; model text is emitted as UTF-8 bytes
--  (FUNC-MKDN-017).  Determinism: registration/dump order everywhere, no
--  sorting, no wall clock (FUNC-MKDN-018).

with Ada.Containers;
with Ada.Containers.Vectors;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Aclida_Docgen.Constraints;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Filename;
with Aclida_Docgen.Markdown;
with Aclida_Docgen.Markdown_Escape;
with Aclida_Docgen.Unicode;

package body Aclida_Docgen.Markdown_Renderer
  with SPARK_Mode => Off
is

   use Ada.Containers;

   ---------------------------------------------------------------------------
   --  Heading vocabulary (single English origin)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MKDN-002)
   function Heading_Image (Kind : Heading_Kind) return String
   is (case Kind is
         when H_Usage             => "Usage",
         when H_Description       => "Description",
         when H_Options           => "Options",
         when H_Options_Inherited => "Options inherited from parent commands",
         when H_Arguments         => "Arguments",
         when H_Constraints       => "Constraints",
         when H_Commands          => "Commands",
         when H_Shortcuts         => "Shortcuts",
         when H_Environment       => "Environment",
         when H_Files             => "Files",
         when H_Examples          => "Examples",
         when H_Exit_Status       => "Exit status",
         when H_Standards         => "Standards",
         when H_History           => "History",
         when H_Notes             => "Notes",
         when H_Bugs              => "Bugs",
         when H_Custom_Sections   => "",
         when H_Metadata          => "Metadata",
         when H_License           => "License",
         when H_See_Also          => "See also");

   ---------------------------------------------------------------------------
   --  Tree rendering
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MKDN-001)
   --  @relation(REQ-MKDN-001)
   --  @relation(REQ-MKDN-006)
   function Render_Markdown_Tree
     (Document : Aclida_Docgen.Model.Document; Tool_Options : Aclida_Docgen.Options.Tool_Options)
      return Aclida_Docgen.Renderer.Render_Results.Result
   is
      use Ada.Strings.Unbounded;
      use Aclida_Docgen.Errors;
      use Aclida_Docgen.Options;
      use Aclida_Docgen.Markdown;
      use Aclida_Docgen.Markdown_Escape;

      Separator_Img : constant String := Ada.Strings.Unbounded.To_String (Tool_Options.Separator);

      Pages_Report : Aclida_Docgen.Renderer.Page_Vectors.Vector;

      Fail     : Boolean := False;
      Fail_Rec : Aclida_Docgen.Errors.Error_Record;

      procedure Fail_With (Msg : String; Path_Fragment : String) is
      begin
         if not Fail then
            Fail := True;
            Fail_Rec := Aclida_Docgen.Errors.Make_Error (K_Invalid_Dump, Msg, Path_Fragment);
         end if;
      end Fail_With;

      ---------------------------------------------------------------------
      --  Name / filename / link helpers (shared Filename builder).
      ---------------------------------------------------------------------

      function Names_Of (Chain : Command_Ptr_Vectors.Vector) return Filename.Name_List is
         Result : Filename.Name_List (1 .. Natural (Chain.Length));
      begin
         for I in Chain.First_Index .. Chain.Last_Index loop
            Result (Natural (I)) := Chain.Element (I).all.Name;
         end loop;
         return Result;
      end Names_Of;

      --  Qualified DISPLAY name: command names joined with a space.
      function Display_Name (Chain : Command_Ptr_Vectors.Vector) return String is
         Result : Unbounded_String;
      begin
         for I in Chain.First_Index .. Chain.Last_Index loop
            if I > Chain.First_Index then
               Result := Result & " ";
            end if;
            Result := Result & Chain.Element (I).all.Name;
         end loop;
         return To_String (Result);
      end Display_Name;

      function File_Name (Chain : Command_Ptr_Vectors.Vector) return String
      is (Filename.Page_Filename_With_Extension (Names_Of (Chain), Separator_Img, "md"));

      --  "[\`display\`](file.md)" — the Commands/See-also link form.
      function Link_Of (Chain : Command_Ptr_Vectors.Vector) return String
      is ("[" & Code_Span (Display_Name (Chain)) & "](" & File_Name (Chain) & ")");

      --  Exit code image: signed (REQ-IRJSON-004), no leading space.
      function Code_Image (N : Integer) return String
      is (Ada.Strings.Fixed.Trim (Integer'Image (N), Ada.Strings.Left));

      --  Starts a section: blank, "## <heading>", blank.
      procedure Begin_Section (B : in out Buffer; Heading : String) is
      begin
         Append_Blank (B);
         Append_Heading (B, 2, Heading);
         Append_Blank (B);
      end Begin_Section;

      ---------------------------------------------------------------------
      --  Inherited-option derivation (FUNC-MKDN-015): chain walk
      --  nearest-ancestor-first, name-dedup nearest wins, own names
      --  dropped, non-inheritable options skipped (REQ-IRJSON-017).  Also
      --  reused for the Environment option-bound set.
      ---------------------------------------------------------------------

      --  @relation(FUNC-MKDN-015)
      procedure Collect_Ancestor_Options
        (Chain : Command_Ptr_Vectors.Vector; Own_Node : Command_Ptr; Inherited_Set : in out Option_Vectors.Vector)
      is
         Already : Boolean := False;
      begin
         for Ancestor_Index in reverse Chain.First_Index .. Chain.Last_Index - 1 loop
            declare
               Ancestor : constant Command_Ptr := Chain.Element (Ancestor_Index);
            begin
               for Ancestor_Option of Ancestor.all.Options loop
                  if not Ancestor_Option.Hidden and then Ancestor_Option.Inheritable then
                     Already := False;
                     for Seen_Option of Inherited_Set loop
                        if Seen_Option.Name = Ancestor_Option.Name then
                           Already := True;
                        end if;
                     end loop;
                     for Own_Option of Own_Node.all.Options loop
                        if Own_Option.Name = Ancestor_Option.Name then
                           Already := True;
                        end if;
                     end loop;
                     if not Already then
                        Inherited_Set.Append (Ancestor_Option);
                     end if;
                  end if;
               end loop;
            end;
         end loop;
      end Collect_Ancestor_Options;

      ---------------------------------------------------------------------
      --  Shared pieces of the annotation suffixes (REQ-MKDN-009/010).
      ---------------------------------------------------------------------

      --  A literal "|" escaped as "\|" so it cannot break a table row, also
      --  inside a code span (FUNC-MKDN-016).
      function Table_Safe (Text : String) return String is
         Result : Unbounded_String;
      begin
         for C of Text loop
            if C = '|' then
               Append (Result, "\|");
            else
               Append (Result, C);
            end if;
         end loop;
         return To_String (Result);
      end Table_Safe;

      --  The em dash (U+2014) as UTF-8 bytes: the separator of a values-list
      --  item (REQ-MKDN-009).
      EM_DASH : constant String := [Character'Val (16#E2#), Character'Val (16#80#), Character'Val (16#94#)];

      --  True when an enumeration value carries a description or an alias:
      --  the values list replaces the "allowed:" part (REQ-MKDN-009).
      function Has_Value_Details (Facts : Type_Facts) return Boolean
      is (for some V of Facts.Values => Length (V.Description) > 0 or else not String_Vectors.Is_Empty (V.Aliases));

      --  The values list of REQ-MKDN-009 that follows the table holding the
      --  row of Name: "Allowed values for `<name>`:", a blank line, then one
      --  item per value in declaration order, "- `<value>` — <description>
      --  (aliases: `a`, `b`)" (the value spelling, never the Ada image).
      --  @relation(REQ-MKDN-009)
      procedure Emit_Values_List (B : in out Buffer; Name : String; Facts : Type_Facts) is
      begin
         Append_Blank (B);
         Append_Raw_Line (B, "Allowed values for " & Code_Span (Name) & ":");
         Append_Blank (B);
         for V of Facts.Values loop
            declare
               Item  : Unbounded_String := To_Unbounded_String (Code_Span (To_String (V.Value)));
               First : Boolean := True;
            begin
               if Length (V.Description) > 0 then
                  Append (Item, " " & EM_DASH & " " & Escape_Text (To_String (V.Description)));
               end if;
               if not String_Vectors.Is_Empty (V.Aliases) then
                  Append (Item, " (aliases: ");
                  for Alias of V.Aliases loop
                     if not First then
                        Append (Item, ", ");
                     end if;
                     Append (Item, Code_Span (To_String (Alias)));
                     First := False;
                  end loop;
                  Append (Item, ")");
               end if;
               Append_List_Item (B, To_String (Item));
            end;
         end loop;
      end Emit_Values_List;

      --  The first value of a default list ("" when none).
      function First_Of (Values : String_Vectors.Vector) return Unbounded_String
      is (if String_Vectors.Is_Empty (Values) then Null_Unbounded_String else Values.First_Element);

      --  A description cell: the escaped description followed by the
      --  consolidated suffix "(part; part; ...)" when Parts is not empty.
      function Cell_With_Parts (Description : Unbounded_String; Parts : Unbounded_String) return String is
         Full : Unbounded_String := To_Unbounded_String (Escape_Table_Cell (To_String (Description)));
      begin
         if Length (Parts) > 0 then
            if Length (Full) > 0 then
               Full := Full & " (" & Parts & ")";
            else
               Full := "(" & Parts & ")";
            end if;
         end if;
         return To_String (Full);
      end Cell_With_Parts;

      ---------------------------------------------------------------------
      --  Option cells (FUNC-MKDN-008).
      ---------------------------------------------------------------------

      --  "(values separated by ',', ';' or ':')": each declared
      --  delimiter character (UTF-8) quoted, joined with ", " and a final
      --  " or ", the help's English wording (FUNC-HELP-021, tech spec
      --  section 4.13).  Not translated (docgen).
      --  @relation(REQ-MAN-010) @relation(REQ-MKDN-007)
      function Delimiter_Annotation (Delimiters : String) return String is
         Chars  : array (1 .. Delimiters'Length) of Ada.Strings.Unbounded.Unbounded_String;
         Count  : Natural := 0;
         Index  : Positive := Delimiters'First;
         Code   : Aclida_Docgen.Unicode.Code_Point;
         Ok     : Boolean;
         Joined : Ada.Strings.Unbounded.Unbounded_String;
      begin
         while Index <= Delimiters'Last loop
            declare
               Start : constant Positive := Index;
            begin
               Aclida_Docgen.Unicode.Decode_Next (Delimiters, Index, Code, Ok);
               if not Ok then
                  Index := Start + 1;
               end if;
               Count := Count + 1;
               Chars (Count) := To_Unbounded_String ("'" & Delimiters (Start .. Index - 1) & "'");
            end;
         end loop;
         for K in 1 .. Count loop
            if K = 1 then
               Joined := Chars (K);
            elsif K < Count then
               Append (Joined, ", " & To_String (Chars (K)));
            else
               Append (Joined, " or " & To_String (Chars (K)));
            end if;
         end loop;
         return "(values separated by " & To_String (Joined) & ")";
      end Delimiter_Annotation;

      --  A boolean flag whose negation is NOT suppressed
      --  (x-aclida-no-negation absent, REQ-IRJSON-015) renders as the help
      --  pipeline's "--[no-]name" spelling, like the man renderer
      --  (REQ-MAN-009); long-named flags only, short-only and no-negation
      --  flags pass through unchanged.
      --  @relation(FUNC-MKDN-008)
      function Negation_Wrapped (O : Option_Node) return String is
         N : constant String := To_String (O.Name);
      begin
         if not O.Has_Value
           and then not O.No_Negation
           and then N'Length >= 2
           and then N (N'First) = '-'
           and then N (N'First + 1) = '-'
         then
            return "--[no-]" & N (N'First + 2 .. N'Last);
         end if;
         return N;
      end Negation_Wrapped;

      --  @relation(FUNC-MKDN-008)
      function Option_Cell (O : Option_Node) return String is
         Spellings : Unbounded_String := To_Unbounded_String (Negation_Wrapped (O));
      begin
         for Alias of O.Aliases loop
            Spellings := Spellings & ", " & Alias;
         end loop;
         if O.Has_Value and then O.Value_Optional then
            --  Optional value (REQ-MKDN-007 AC-2): --color[=WHEN],
            --  --tags[=TAGS...]
            Spellings := Spellings & "[=" & Option_Value_Placeholder (O);
            if O.Value_Max > 1 or else O.Occurrences = Policy_Repeatable then
               Spellings := Spellings & "...";
            end if;
            Spellings := Spellings & "]";
         elsif O.Has_Value then
            Spellings := Spellings & " " & Option_Value_Placeholder (O);
            --  One ASCII "..." for a variadic holder OR a repeatable
            --  option (2026-09-28 amendment, ADR-0029).
            if O.Value_Max > 1 or else O.Occurrences = Policy_Repeatable then
               Spellings := Spellings & "...";
            end if;
         end if;
         return Code_Span (To_String (Spellings));
      end Option_Cell;

      --  @relation(FUNC-MKDN-008)
      function Option_Description_Cell (O : Option_Node) return String is
         Parts : Unbounded_String;

         procedure Add_Part (S : String) is
         begin
            if Length (Parts) > 0 then
               Parts := Parts & "; ";
            end if;
            Parts := Parts & S;
         end Add_Part;
      begin
         if O.Required then
            Add_Part ("required");
         end if;
         if O.Occurrences = Policy_Repeatable then
            Add_Part ("repeatable");
         end if;
         --  After repeatable, before default (REQ-MKDN-007 AC-3)
         if Length (O.Delimiters) > 0 then
            declare
               Annotation : constant String := Delimiter_Annotation (To_String (O.Delimiters));
            begin
               --  Without its parentheses: the part list adds them
               Add_Part (Escape_Table_Cell (Annotation (Annotation'First + 1 .. Annotation'Last - 1)));
            end;
         end if;
         --  The declared default, else the display-only hint; the text is
         --  escaped with its "default: " lead, so the line-start guard never
         --  fires inside the cell (REQ-MKDN-007 AC-1, tech spec R7)
         --  Several declared defaults: every value, ", " joined (the
         --  help's text, FUNC-HELP-007); an explicit empty default: no part
         declare
            Default_Image : constant String :=
              To_String (Default_Text (O.Default_Value, O.Default_Values, O.Default_Hint));
         begin
            if Default_Image'Length > 0 then
               Add_Part (Escape_Table_Cell ("default: " & Default_Image));
            end if;
         end;
         --  Dump text inside the cell is escaped like the description
         --  (FUNC-MKDN-016: a '|' or '<' must not break the table); the
         --  values list replaces the part when per-value details exist
         --  (REQ-MKDN-009)
         if O.Has_Allowed and then not Has_Value_Details (O.Value_Type) then
            Add_Part (Escape_Table_Cell ("allowed: " & To_String (O.Allowed_Text)));
         end if;
         if O.Value_Type.Case_Insensitive then
            Add_Part ("case-insensitive");
         end if;
         if O.Has_Env then
            Add_Part (Escape_Table_Cell ("env: " & To_String (O.Env_Name)));
         end if;
         if O.Sensitive then
            Add_Part ("sensitive value");
         end if;
         if O.Deprecated then
            if Length (O.Deprecation_Message) > 0 then
               Add_Part (Escape_Table_Cell ("deprecated: " & To_String (O.Deprecation_Message)));
            else
               Add_Part ("deprecated");
            end if;
         end if;

         declare
            Full : Unbounded_String := To_Unbounded_String (Escape_Table_Cell (To_String (O.Description)));
         begin
            if Length (Parts) > 0 then
               if Length (Full) > 0 then
                  Full := Full & " (" & Parts & ")";
               else
                  Full := "(" & Parts & ")";
               end if;
            end if;
            return To_String (Full);
         end;
      end Option_Description_Cell;

      ---------------------------------------------------------------------
      --  Page sections.
      ---------------------------------------------------------------------

      ---------------------------------------------------------------------
      --  Documentation facts helpers (REQ-MKDN-013)
      ---------------------------------------------------------------------

      --  True when Text can be a CommonMark autolink: an absolute URI (a
      --  scheme of 2..32 letters, digits, '+', '.', '-' starting with a
      --  letter, then ':') or an email address (one '@' inside), and no
      --  space, '<', '>', '\' or control character.
      function Is_Autolink_Safe (Text : String) return Boolean is
         At_Count : Natural := 0;
         Colon_At : Natural := 0;
      begin
         if Text'Length = 0 then
            return False;
         end if;
         for I in Text'Range loop
            if Text (I) <= ' ' or else Text (I) in '<' | '>' | '\' | Character'Val (127) then
               return False;
            elsif Text (I) = '@' then
               At_Count := At_Count + 1;
            elsif Text (I) = ':' and then Colon_At = 0 then
               Colon_At := I;
            end if;
         end loop;
         if Colon_At - Text'First in 2 .. 32
           and then Text (Text'First) in 'a' .. 'z' | 'A' .. 'Z'
           and then (for all C of Text (Text'First .. Colon_At - 1) =>
                       C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '+' | '.' | '-')
         then
            return True;
         end if;
         return At_Count = 1 and then Text (Text'First) /= '@' and then Text (Text'Last) /= '@';
      end Is_Autolink_Safe;

      --  "<Text>" (a CommonMark autolink) when safe, else escaped text.
      function Autolink (Text : String) return String
      is (if Is_Autolink_Safe (Text) then "<" & Text & ">" else Escape_Table_Cell (Text));

      --  "<name> <email>, <url>" with the declared members only.
      function Contact_Line (Contact : Contact_Facts) return String is
         Line : Unbounded_String := To_Unbounded_String (Escape_Table_Cell (To_String (Contact.Name)));
      begin
         if Length (Contact.Email) > 0 then
            if Length (Line) > 0 then
               Append (Line, " ");
            end if;
            Append (Line, Autolink (To_String (Contact.Email)));
         end if;
         if Length (Contact.Url) > 0 then
            if Length (Line) > 0 then
               Append (Line, ", ");
            end if;
            Append (Line, Autolink (To_String (Contact.Url)));
         end if;
         return To_String (Line);
      end Contact_Line;

      --  @relation(FUNC-MKDN-005)
      procedure Emit_Header (B : in out Buffer; Chain : Command_Ptr_Vectors.Vector; Is_Root_Page : Boolean) is
         Node : constant Command_Ptr := Chain.Element (Chain.Last_Index);
      begin
         if Is_Root_Page then
            declare
               Title_Text : constant String :=
                 (if Length (Document.Title) > 0 then To_String (Document.Title) else To_String (Node.all.Name));
            begin
               Append_Heading (B, 1, Code_Span (Title_Text));
            end;
         else
            Append_Heading (B, 1, Code_Span (Display_Name (Chain)));
         end if;

         if Is_Root_Page then
            declare
               Summary : constant String :=
                 (if Length (Document.Summary) > 0
                  then To_String (Document.Summary)
                  else To_String (Node.all.Description));
            begin
               if Summary'Length > 0 then
                  Append_Blank (B);
                  Append_Paragraphs (B, Summary);
               end if;
            end;
            if Length (Document.Version) > 0 then
               Append_Blank (B);
               Append_Text_Line (B, "Version " & To_String (Document.Version));
            end if;
            if Natural (String_Vectors.Length (Document.Authors)) > 0 then
               declare
                  Authors_Line : Unbounded_String := To_Unbounded_String ("Authors: ");
                  First_Author : Boolean := True;
               begin
                  for Author of Document.Authors loop
                     if not First_Author then
                        Authors_Line := Authors_Line & ", ";
                     end if;
                     Authors_Line := Authors_Line & Author;
                     First_Author := False;
                  end loop;
                  Append_Blank (B);
                  Append_Text_Line (B, To_String (Authors_Line));
               end;
            end if;
            --  The contact (info.contact, REQ-MKDN-013) follows the authors.
            if Document.Contact.Present then
               Append_Blank (B);
               Append_Raw_Line (B, "Contact: " & Contact_Line (Document.Contact));
            end if;
         end if;
      end Emit_Header;

      procedure Emit_Usage (B : in out Buffer; Chain : Command_Ptr_Vectors.Vector) is
         Node : constant Command_Ptr := Chain.Element (Chain.Last_Index);
      begin
         Begin_Section (B, Heading_Image (H_Usage));
         Append_Fence_Begin (B);
         declare
            Invocation         : Unbounded_String := To_Unbounded_String (Display_Name (Chain));
            Any_Visible_Option : constant Boolean := (for some Option_It of Node.all.Options => not Option_It.Hidden);
         begin
            if Natural (Visible_Subcommands (Node).Length) > 0 then
               Invocation := Invocation & " [COMMAND]";
            end if;
            if Any_Visible_Option and then not Node.all.Mode_Is_Direct then
               Invocation := Invocation & " [OPTIONS]";
            end if;
            for Arg_It of Node.all.Arguments loop
               if not Arg_It.Hidden then
                  declare
                     Placeholder : constant String := To_String (Argument_Placeholder (Arg_It));
                  begin
                     if Arg_It.Required or else Arg_It.Arity_Min > 0 then
                        Invocation := Invocation & " <" & Placeholder & ">";
                     else
                        Invocation := Invocation & " [" & Placeholder & "]";
                     end if;
                     if Arg_It.Arity_Max > 1 then
                        Invocation := Invocation & "...";
                     end if;
                  end;
               end if;
            end loop;
            Append_Raw_Line (B, To_String (Invocation));
         end;
         Append_Fence_End (B);
      end Emit_Usage;

      --  The value-precedence sentence closing the root Description when
      --  value providers are registered (REQ-MKDN-011); "" otherwise.
      --  @relation(REQ-MKDN-011)
      function Value_Precedence_Sentence return String is
         Joined : Unbounded_String;
         First  : Boolean := True;
      begin
         if String_Vectors.Is_Empty (Document.Value_Providers) then
            return "";
         end if;
         for Provider of Document.Value_Providers loop
            if not First then
               Append (Joined, ", ");
            end if;
            Append (Joined, Provider);
            First := False;
         end loop;
         return
           "Value precedence: command line, then environment, then configuration providers ("
           & To_String (Joined)
           & "; the first provider holding a value wins), then declared defaults.";
      end Value_Precedence_Sentence;

      procedure Emit_Description (B : in out Buffer; Node : Command_Ptr; Is_Root_Page : Boolean) is
         --  info.description (ADR-0035) is the root long description: a
         --  fallback of the root page, never a second paragraph.
         Source     : constant String :=
           (if Length (Node.all.Long_Description) > 0
            then To_String (Node.all.Long_Description)
            elsif Is_Root_Page and then Length (Document.Description) > 0
            then To_String (Document.Description)
            else To_String (Node.all.Description));
         Precedence : constant String := (if Is_Root_Page then Value_Precedence_Sentence else "");
         Have_Text  : Boolean := False;
      begin
         if Source'Length = 0 and then not Node.all.Deprecated and then Precedence'Length = 0 then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Description));
         if Source'Length > 0 then
            Append_Paragraphs (B, Source);
            Have_Text := True;
         end if;
         if Node.all.Deprecated then
            Append_Blank (B);
            if Length (Node.all.Deprecation_Message) > 0 then
               Append_Raw_Line (B, "**Deprecated:** " & Escape_Text (To_String (Node.all.Deprecation_Message)));
            else
               Append_Raw_Line (B, "**Deprecated.**");
            end if;
            Have_Text := True;
         end if;
         if Precedence'Length > 0 then
            if Have_Text then
               Append_Blank (B);
            end if;
            Append_Raw_Line (B, Escape_Text (Precedence));
         end if;
      end Emit_Description;

      --  The values lists that follow a table of option rows (REQ-MKDN-009),
      --  in row order.
      procedure Emit_Option_Value_Lists
        (B : in out Buffer; Options : Option_Vectors.Vector; Category : Unbounded_String; Grouped : Boolean) is
      begin
         for Opt of Options loop
            if not Opt.Hidden
              and then (if Grouped then Opt.Category_Name = Category else Length (Opt.Category_Name) = 0)
              and then Has_Value_Details (Opt.Value_Type)
            then
               Emit_Values_List (B, To_String (Opt.Name), Opt.Value_Type);
            end if;
         end loop;
      end Emit_Option_Value_Lists;

      --  @relation(FUNC-MKDN-008)
      procedure Emit_Options (B : in out Buffer; Node : Command_Ptr) is
         Have_Option : constant Boolean := (for some Option_It of Node.all.Options => not Option_It.Hidden);
      begin
         if not Have_Option then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Options));

         --  Uncategorised options first (unheaded), dump order.
         if (for some Option_It of Node.all.Options =>
               not Option_It.Hidden and then Length (Option_It.Category_Name) = 0)
         then
            Append_Table_Header (B, "Option", "Description");
            for Opt of Node.all.Options loop
               if not Opt.Hidden and then Length (Opt.Category_Name) = 0 then
                  Append_Table_Row (B, Option_Cell (Opt), Option_Description_Cell (Opt));
               end if;
            end loop;
            Emit_Option_Value_Lists (B, Node.all.Options, Null_Unbounded_String, False);
         end if;

         --  Then every category group in first-encounter order.
         declare
            Emitted : String_Vectors.Vector;
         begin
            for Opt of Node.all.Options loop
               if not Opt.Hidden and then Length (Opt.Category_Name) > 0 then
                  declare
                     Already : Boolean := False;
                  begin
                     for C of Emitted loop
                        if C = Opt.Category_Name then
                           Already := True;
                        end if;
                     end loop;
                     if not Already then
                        String_Vectors.Append (Emitted, Opt.Category_Name);
                        Append_Blank (B);
                        Append_Raw_Line (B, "**" & Escape_Text (To_String (Opt.Category_Name)) & "**");
                        if Length (Opt.Category_Description) > 0 then
                           Append_Text_Line (B, To_String (Opt.Category_Description));
                        end if;
                        Append_Blank (B);
                        Append_Table_Header (B, "Option", "Description");
                        for Grouped of Node.all.Options loop
                           if not Grouped.Hidden and then Grouped.Category_Name = Opt.Category_Name then
                              Append_Table_Row (B, Option_Cell (Grouped), Option_Description_Cell (Grouped));
                           end if;
                        end loop;
                        Emit_Option_Value_Lists (B, Node.all.Options, Opt.Category_Name, True);
                     end if;
                  end;
               end if;
            end loop;
         end;
      end Emit_Options;

      --  @relation(FUNC-MKDN-015)
      procedure Emit_Inherited (B : in out Buffer; Chain : Command_Ptr_Vectors.Vector) is
         Node      : constant Command_Ptr := Chain.Element (Chain.Last_Index);
         Inherited : Option_Vectors.Vector;
      begin
         Collect_Ancestor_Options (Chain, Node, Inherited);
         if Natural (Inherited.Length) = 0 then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Options_Inherited));
         Append_Table_Header (B, "Option", "Description");
         for Opt of Inherited loop
            Append_Table_Row (B, Option_Cell (Opt), Option_Description_Cell (Opt));
         end loop;
         for Opt of Inherited loop
            if Has_Value_Details (Opt.Value_Type) then
               Emit_Values_List (B, To_String (Opt.Name), Opt.Value_Type);
            end if;
         end loop;
      end Emit_Inherited;

      --  The consolidated suffix parts of a positional row, in the canonical
      --  order of REQ-MKDN-010: required; variadic; kind; default; allowed or
      --  the values list; case-insensitive; env; sensitive value;
      --  deprecated[: <msg>].
      --  @relation(FUNC-MKDN-009) @relation(REQ-MKDN-010)
      function Argument_Cell (Arg_It : Argument_Node) return String is
         Parts : Unbounded_String;

         procedure Add_Part (S : String) is
         begin
            if Length (Parts) > 0 then
               Parts := Parts & "; ";
            end if;
            Parts := Parts & S;
         end Add_Part;

         Default_Image : constant String :=
           To_String (Default_Text (First_Of (Arg_It.Default_Values), Arg_It.Default_Values, Arg_It.Default_Hint));
      begin
         if Arg_It.Required or else Arg_It.Arity_Min > 0 then
            Add_Part ("required");
         end if;
         if Arg_It.Arity_Max > 1 then
            Add_Part ("variadic");
         end if;
         if Arg_It.Has_Kind then
            Add_Part (Escape_Table_Cell ("kind: " & To_String (Arg_It.Kind)));
         end if;
         if Default_Image'Length > 0 then
            Add_Part (Escape_Table_Cell ("default: " & Default_Image));
         end if;
         if Length (Arg_It.Allowed_Text) > 0 and then not Has_Value_Details (Arg_It.Value_Type) then
            Add_Part (Escape_Table_Cell ("allowed: " & To_String (Arg_It.Allowed_Text)));
         end if;
         if Arg_It.Value_Type.Case_Insensitive then
            Add_Part ("case-insensitive");
         end if;
         if Arg_It.Has_Env then
            Add_Part (Escape_Table_Cell ("env: " & To_String (Arg_It.Env_Name)));
         end if;
         if Arg_It.Sensitive then
            Add_Part ("sensitive value");
         end if;
         if Arg_It.Deprecated then
            if Length (Arg_It.Deprecation_Message) > 0 then
               Add_Part (Escape_Table_Cell ("deprecated: " & To_String (Arg_It.Deprecation_Message)));
            else
               Add_Part ("deprecated");
            end if;
         end if;
         return Cell_With_Parts (Arg_It.Description, Parts);
      end Argument_Cell;

      --  The arguments of one table (the uncategorised ones when Grouped is
      --  False, else those of Category) and the values lists that follow it.
      procedure Emit_Argument_Table
        (B : in out Buffer; Node : Command_Ptr; Category : Unbounded_String; Grouped : Boolean)
      is
         function Listed (Arg_It : Argument_Node) return Boolean
         is (not Arg_It.Hidden
             and then (if Grouped then Arg_It.Category_Name = Category else Length (Arg_It.Category_Name) = 0));
      begin
         Append_Table_Header (B, "Argument", "Description");
         for Arg_It of Node.all.Arguments loop
            if Listed (Arg_It) then
               Append_Table_Row (B, Code_Span (To_String (Arg_It.Name)), Argument_Cell (Arg_It));
            end if;
         end loop;
         for Arg_It of Node.all.Arguments loop
            if Listed (Arg_It) and then Has_Value_Details (Arg_It.Value_Type) then
               Emit_Values_List (B, To_String (Arg_It.Name), Arg_It.Value_Type);
            end if;
         end loop;
      end Emit_Argument_Table;

      --  @relation(FUNC-MKDN-009) @relation(REQ-MKDN-010)
      procedure Emit_Arguments (B : in out Buffer; Node : Command_Ptr) is
         Have_Argument : constant Boolean := (for some Arg_It of Node.all.Arguments => not Arg_It.Hidden);
         Main_Shown    : constant Boolean :=
           (for some Arg_It of Node.all.Arguments => not Arg_It.Hidden and then Length (Arg_It.Category_Name) = 0);
         Emitted       : String_Vectors.Vector;
      begin
         if not Have_Argument then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Arguments));
         --  Ungrouped positionals first, then each category group (bold
         --  label, its description, its own table) in first-encounter order
         if Main_Shown then
            Emit_Argument_Table (B, Node, Null_Unbounded_String, False);
         end if;
         for Arg_It of Node.all.Arguments loop
            if not Arg_It.Hidden
              and then Length (Arg_It.Category_Name) > 0
              and then not (for some C of Emitted => C = Arg_It.Category_Name)
            then
               if Main_Shown or else not Emitted.Is_Empty then
                  Append_Blank (B);
               end if;
               String_Vectors.Append (Emitted, Arg_It.Category_Name);
               Append_Raw_Line (B, "**" & Escape_Text (To_String (Arg_It.Category_Name)) & "**");
               if Length (Arg_It.Category_Description) > 0 then
                  Append_Text_Line (B, To_String (Arg_It.Category_Description));
               end if;
               Append_Blank (B);
               Emit_Argument_Table (B, Node, Arg_It.Category_Name, True);
            end if;
         end loop;
      end Emit_Arguments;

      --  Constraints (REQ-MKDN-008): one list item per constraint the page's
      --  scope shows, "[`<id>`: ]<sentence>[ (warning)][ Reported as: <msg>]",
      --  the references and the literal values in code spans.
      --  @relation(REQ-MKDN-008)
      procedure Emit_Constraints (B : in out Buffer; Chain : Command_Ptr_Vectors.Vector) is
         Opened : Boolean := False;

         --  The custom message on one line (a list item is one line).
         function One_Line (Text : String) return String is
            Result : String := Text;
         begin
            for C of Result loop
               if C = ASCII.LF or else C = ASCII.HT then
                  C := ' ';
               end if;
            end loop;
            return Result;
         end One_Line;
      begin
         --  The constraints in scope on the page's command (ADR-0034)
         for Item of Aclida_Docgen.Constraints.Page_Constraints (Document, Chain) loop
            if not Opened then
               Begin_Section (B, Heading_Image (H_Constraints));
               Opened := True;
            end if;
            declare
               Line : Unbounded_String;
            begin
               if Length (Item.Id) > 0 then
                  Append (Line, Code_Span (To_String (Item.Id)) & ": ");
               end if;
               for Sentence_Part of Aclida_Docgen.Constraints.Describe (Item) loop
                  case Sentence_Part.Kind is
                     when Aclida_Docgen.Constraints.Text_Part                                               =>
                        Append (Line, Escape_Text (To_String (Sentence_Part.Text)));

                     when Aclida_Docgen.Constraints.Reference_Part | Aclida_Docgen.Constraints.Literal_Part =>
                        Append (Line, Code_Span (To_String (Sentence_Part.Text)));
                  end case;
               end loop;
               case Item.Severity is
                  when Aclida_Docgen.Model.Severity_Warning =>
                     Append (Line, " (warning)");

                  when Aclida_Docgen.Model.Severity_Error   =>
                     null;

                  when Aclida_Docgen.Model.Severity_Fatal   =>
                     Append (Line, " (fatal)");
               end case;
               if Length (Item.Message) > 0 then
                  Append (Line, " " & Escape_Text ("Reported as: " & One_Line (To_String (Item.Message))));
               end if;
               Append_List_Item (B, To_String (Line));
            end;
         end loop;
      end Emit_Constraints;

      --  @relation(FUNC-MKDN-013) ("(topic)" marker on topic-command rows)
      procedure Emit_Commands (B : in out Buffer; Chain : Command_Ptr_Vectors.Vector) is
         Node     : constant Command_Ptr := Chain.Element (Chain.Last_Index);
         Children : constant Command_Ptr_Vectors.Vector := Visible_Subcommands (Node);

         procedure Emit_Row (Child : Command_Ptr) is
            Child_Chain : Command_Ptr_Vectors.Vector := Chain;
            Desc        : Unbounded_String := Child.all.Description;
         begin
            Child_Chain.Append (Child);
            if Natural (String_Vectors.Length (Child.all.Aliases)) > 0 then
               Desc := Desc & " (aliases: ";
               declare
                  First_Alias : Boolean := True;
               begin
                  for Alias of Child.all.Aliases loop
                     if not First_Alias then
                        Desc := Desc & ", ";
                     end if;
                     Desc := Desc & Alias;
                     First_Alias := False;
                  end loop;
               end;
               Desc := Desc & ")";
            end if;
            if Child.all.Mode_Is_Topic then
               Desc := Desc & " (topic)";
            end if;
            Append_Table_Row (B, Link_Of (Child_Chain), Escape_Table_Cell (To_String (Desc)));
         end Emit_Row;
      begin
         if Natural (Children.Length) = 0 then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Commands));

         if (for some Child of Children => Length (Child.all.Category_Name) = 0) then
            Append_Table_Header (B, "Command", "Description");
            for Child of Children loop
               if Length (Child.all.Category_Name) = 0 then
                  Emit_Row (Child);
               end if;
            end loop;
         end if;

         declare
            Emitted : String_Vectors.Vector;
         begin
            for Child of Children loop
               if Length (Child.all.Category_Name) > 0 then
                  declare
                     Already : Boolean := False;
                  begin
                     for C of Emitted loop
                        if C = Child.all.Category_Name then
                           Already := True;
                        end if;
                     end loop;
                     if not Already then
                        String_Vectors.Append (Emitted, Child.all.Category_Name);
                        Append_Blank (B);
                        Append_Raw_Line (B, "**" & Escape_Text (To_String (Child.all.Category_Name)) & "**");
                        if Length (Child.all.Category_Description) > 0 then
                           Append_Text_Line (B, To_String (Child.all.Category_Description));
                        end if;
                        Append_Blank (B);
                        Append_Table_Header (B, "Command", "Description");
                        for Grouped of Children loop
                           if Grouped.all.Category_Name = Child.all.Category_Name then
                              Emit_Row (Grouped);
                           end if;
                        end loop;
                     end if;
                  end;
               end if;
            end loop;
         end;
      end Emit_Commands;

      --  Shortcuts (REQ-MKDN-011, root page only): the provider chain in a
      --  paragraph, then per provider with entries a bold label and an
      --  "Alias | Expansion" table; a provider without entries is only named.
      --  @relation(REQ-MKDN-011)
      procedure Emit_Shortcuts (B : in out Buffer; Is_Root_Page : Boolean) is
      begin
         if not Is_Root_Page or else Shortcut_Provider_Vectors.Is_Empty (Document.Shortcut_Providers) then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Shortcuts));
         declare
            Names : Unbounded_String;
            First : Boolean := True;
         begin
            for Provider of Document.Shortcut_Providers loop
               if not First then
                  Append (Names, ", ");
               end if;
               Append (Names, Code_Span (To_String (Provider.Name)));
               First := False;
            end loop;
            Append_Raw_Line (B, "Shortcut providers, consulted in this order: " & To_String (Names) & ".");
         end;
         for Provider of Document.Shortcut_Providers loop
            if not Shortcut_Entry_Vectors.Is_Empty (Provider.Entries) then
               Append_Blank (B);
               Append_Raw_Line (B, "**Provider " & Code_Span (To_String (Provider.Name)) & "**");
               Append_Blank (B);
               Append_Table_Header (B, "Alias", "Expansion");
               for Shortcut of Provider.Entries loop
                  declare
                     Expansion : Unbounded_String := Document.Root.all.Name;
                  begin
                     for Token of Shortcut.Expansion loop
                        Append (Expansion, " ");
                        Append (Expansion, Token);
                     end loop;
                     Append_Table_Row
                       (B,
                        Table_Safe (Code_Span (To_String (Shortcut.Alias))),
                        Table_Safe (Code_Span (To_String (Expansion))));
                  end;
               end loop;
            end if;
         end loop;
      end Emit_Shortcuts;

      --  The environment table(s) (FUNC-MKDN-012, REQ-MKDN-010): the
      --  standalone entries in scope, the bound rows, then the uncovered
      --  names decide the rows (one per name, the first wins); the
      --  categorised standalone rows are displayed after the others, one
      --  table per category.
      --  @relation(FUNC-MKDN-012) @relation(REQ-MKDN-009) @relation(REQ-MKDN-010)
      procedure Emit_Environment (B : in out Buffer; Chain : Command_Ptr_Vectors.Vector) is
         Node : constant Command_Ptr := Chain.Element (Chain.Last_Index);

         type Env_Entry is record
            Name                 : Unbounded_String;
            Effect               : Unbounded_String;
            Facts                : Type_Facts;
            Category             : Unbounded_String;
            Category_Description : Unbounded_String;
         end record;
         package Env_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Env_Entry);

         Entries : Env_Vectors.Vector;

         function Already_Present (Name_Image : String) return Boolean
         is (for some E of Entries => To_String (E.Name) = Name_Image);

         procedure Add_Entry (Name_Image : String; Effect : String) is
         begin
            if not Already_Present (Name_Image) then
               Entries.Append
                 (Env_Entry'
                    (Name => To_Unbounded_String (Name_Image), Effect => To_Unbounded_String (Effect), others => <>));
            end if;
         end Add_Entry;

         procedure Add_Bound_Entry (Name_Image : String; Option_Name : String; Allow_Empty : Boolean) is
            Effect : Unbounded_String :=
              To_Unbounded_String ("Read as the fallback value for " & Code_Span (Option_Name) & ".");
         begin
            if Allow_Empty then
               Effect := Effect & " Empty values allowed.";
            end if;
            Add_Entry (Name_Image, To_String (Effect));
         end Add_Bound_Entry;

         --  The consolidated suffix of a standalone entry (REQ-MKDN-010).
         function Standalone_Effect (Standalone : Environment_Node) return String is
            Parts : Unbounded_String;

            procedure Add_Part (S : String) is
            begin
               if Length (Parts) > 0 then
                  Parts := Parts & "; ";
               end if;
               Parts := Parts & S;
            end Add_Part;

            Default_Image : constant String :=
              To_String (Default_Text (Standalone.Default, Standalone.Default_Values, Standalone.Default_Hint));
         begin
            if Standalone.Required then
               Add_Part ("required");
            end if;
            if Standalone.Value_Type.Has_Type and then Length (Standalone.Value_Type.Kind) > 0 then
               Add_Part (Escape_Table_Cell ("kind: " & To_String (Standalone.Value_Type.Kind)));
            end if;
            if Default_Image'Length > 0 then
               Add_Part (Escape_Table_Cell ("default: " & Default_Image));
            end if;
            if Length (Standalone.Allowed) > 0 and then not Has_Value_Details (Standalone.Value_Type) then
               Add_Part (Escape_Table_Cell ("allowed: " & To_String (Standalone.Allowed)));
            end if;
            if Standalone.Value_Type.Case_Insensitive then
               Add_Part ("case-insensitive");
            end if;
            if Standalone.Sensitive then
               Add_Part ("sensitive value");
            end if;
            if Standalone.Allow_Empty then
               Add_Part ("empty values allowed");
            end if;
            if To_String (Standalone.Value_Type.Kind) = "boolean_presence" then
               Add_Part
                 ("presence-mode: setting the variable, whatever its value, means "
                  & (if Standalone.Value_Type.Presence_Means then "true" else "false"));
            end if;
            return Cell_With_Parts (Standalone.Description, Parts);
         end Standalone_Effect;

         --  The rows of Entries whose category is Category (the
         --  uncategorised ones when Category is empty), then their lists.
         procedure Emit_Env_Table (Category : Unbounded_String) is
         begin
            Append_Table_Header (B, "Variable", "Effect");
            for E of Entries loop
               if E.Category = Category then
                  Append_Table_Row (B, Code_Span (To_String (E.Name)), To_String (E.Effect));
               end if;
            end loop;
            for E of Entries loop
               if E.Category = Category and then Has_Value_Details (E.Facts) then
                  Emit_Values_List (B, To_String (E.Name), E.Facts);
               end if;
            end loop;
         end Emit_Env_Table;
      begin
         --  Standalone entities in scope first (REQ-IRJSON-013,
         --  FUNC-ENV-014): the inheritable ones of each ancestor, root
         --  first, then the page's own ones.
         --  @relation(FUNC-ENV-014)
         for Level in Chain.First_Index .. Chain.Last_Index loop
            for Standalone of Chain.Element (Level).all.Environments loop
               if not Standalone.Hidden
                 and then (Level = Chain.Last_Index or else Standalone.Inheritable)
                 and then not Already_Present (To_String (Standalone.Name))
               then
                  Entries.Append
                    (Env_Entry'
                       (Name                 => Standalone.Name,
                        Effect               => To_Unbounded_String (Standalone_Effect (Standalone)),
                        Facts                => Standalone.Value_Type,
                        Category             => Standalone.Category_Name,
                        Category_Description => Standalone.Category_Description));
               end if;
            end loop;
         end loop;

         --  Bound effective entries: own options, own positionals (the
         --  runtime reads their env fallback too, REQ-IRJSON-012), then the
         --  options inherited from the chain.
         for Opt of Node.all.Options loop
            if not Opt.Hidden and then Opt.Has_Env then
               Add_Bound_Entry (To_String (Opt.Env_Name), To_String (Opt.Name), Opt.Env_Allow_Empty);
            end if;
         end loop;
         for Arg_It of Node.all.Arguments loop
            if not Arg_It.Hidden and then Arg_It.Has_Env then
               Add_Bound_Entry (To_String (Arg_It.Env_Name), To_String (Arg_It.Name), False);
            end if;
         end loop;
         declare
            Inherited_Env : Option_Vectors.Vector;
         begin
            Collect_Ancestor_Options (Chain, Node, Inherited_Env);
            for Opt of Inherited_Env loop
               if Opt.Has_Env then
                  Add_Bound_Entry (To_String (Opt.Env_Name), To_String (Opt.Name), Opt.Env_Allow_Empty);
               end if;
            end loop;
         end;

         --  Uncovered env-name list names (empty effect cell).
         for Rollup_Name of Node.all.Env_Names loop
            Add_Entry (To_String (Rollup_Name), "");
         end loop;

         if Natural (Entries.Length) = 0 then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Environment));
         --  The uncategorised rows, then one labelled table per category
         --  in first-encounter order
         declare
            Main_Shown : constant Boolean := (for some E of Entries => Length (E.Category) = 0);
            Emitted    : String_Vectors.Vector;
         begin
            if Main_Shown then
               Emit_Env_Table (Null_Unbounded_String);
            end if;
            for E of Entries loop
               if Length (E.Category) > 0 and then not (for some C of Emitted => C = E.Category) then
                  if Main_Shown or else not Emitted.Is_Empty then
                     Append_Blank (B);
                  end if;
                  String_Vectors.Append (Emitted, E.Category);
                  Append_Raw_Line (B, "**" & Escape_Text (To_String (E.Category)) & "**");
                  if Length (E.Category_Description) > 0 then
                     Append_Text_Line (B, To_String (E.Category_Description));
                  end if;
                  Append_Blank (B);
                  Emit_Env_Table (E.Category);
               end if;
            end loop;
         end;
      end Emit_Environment;

      --  Usage examples: the command line as a code span (a "|" escaped for
      --  the GFM table), then its caption (REQ-IRJSON-016).
      --  @relation(FUNC-HELP-019)
      procedure Emit_Examples (B : in out Buffer; Node : Command_Ptr) is
      begin
         if Natural (Example_Vectors.Length (Node.all.Examples)) = 0 then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Examples));
         Append_Table_Header (B, "Example", "Description");
         for Example of Node.all.Examples loop
            Append_Table_Row
              (B,
               Table_Safe (Code_Span (To_String (Example.Command))),
               Escape_Table_Cell (To_String (Example.Description)));
         end loop;
      end Emit_Examples;

      --  @relation(FUNC-MKDN-011)
      procedure Emit_Exit_Status (B : in out Buffer; Node : Command_Ptr) is
      begin
         if Natural (Exit_Code_Vectors.Length (Node.all.Exit_Codes)) = 0 then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Exit_Status));
         Append_Table_Header (B, "Code", "Meaning");
         for Code_Entry of Node.all.Exit_Codes loop
            Append_Table_Row (B, Code_Image (Code_Entry.Code), Escape_Table_Cell (To_String (Code_Entry.Description)));
         end loop;
      end Emit_Exit_Status;

      --  Notes (REQ-MKDN-011, root page only): the epilogue through the
      --  paragraph model.
      --  @relation(REQ-MKDN-011)
      procedure Emit_Notes (B : in out Buffer; Is_Root_Page : Boolean) is
      begin
         if not Is_Root_Page or else Length (Document.Epilogue) = 0 then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Notes));
         Append_Paragraphs (B, To_String (Document.Epilogue));
      end Emit_Notes;

      --  Metadata (REQ-MKDN-011, root page only): a "Name | Value" table,
      --  one row per root metadata pair in dump order.  No YAML front matter
      --  (not CommonMark).
      --  @relation(REQ-MKDN-011)
      procedure Emit_Metadata (B : in out Buffer; Node : Command_Ptr; Is_Root_Page : Boolean) is
      begin
         if not Is_Root_Page or else Metadata_Vectors.Is_Empty (Node.all.Metadata) then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Metadata));
         Append_Table_Header (B, "Name", "Value");
         for Pair of Node.all.Metadata loop
            Append_Table_Row (B, Code_Span (To_String (Pair.Name)), Escape_Table_Cell (To_String (Pair.Value)));
         end loop;
      end Emit_Metadata;

      ---------------------------------------------------------------------
      --  Documentation facts (REQ-MKDN-013, ADR-0035): on the page of the
      --  command that declares them, in the man relative order.
      ---------------------------------------------------------------------

      --  Files: "- `path`: description", registration order.
      --  @relation(REQ-MKDN-013)
      procedure Emit_Files (B : in out Buffer; Node : Command_Ptr) is
      begin
         if File_Vectors.Is_Empty (Node.all.Files) then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Files));
         for File of Node.all.Files loop
            Append_List_Item
              (B,
               Code_Span (To_String (File.Path))
               & (if Length (File.Description) > 0
                  then ": " & Escape_Table_Cell (To_String (File.Description))
                  else ""));
         end loop;
      end Emit_Files;

      --  Standards: one paragraph per entry.
      --  @relation(REQ-MKDN-013)
      procedure Emit_Standards (B : in out Buffer; Node : Command_Ptr) is
         First : Boolean := True;
      begin
         if String_Vectors.Is_Empty (Node.all.Standards) then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Standards));
         for Standard of Node.all.Standards loop
            if not First then
               Append_Blank (B);
            end if;
            First := False;
            Append_Paragraphs (B, To_String (Standard));
         end loop;
      end Emit_Standards;

      --  History or Bugs: the text through the paragraph model.
      --  @relation(REQ-MKDN-013)
      procedure Emit_Text_Section (B : in out Buffer; Kind : Heading_Kind; Text : Unbounded_String) is
      begin
         if Length (Text) = 0 then
            return;
         end if;
         Begin_Section (B, Heading_Image (Kind));
         Append_Paragraphs (B, To_String (Text));
      end Emit_Text_Section;

      --  The custom sections, registration order, each under its title as
      --  declared (one line, escaped).
      --  @relation(REQ-MKDN-013)
      procedure Emit_Custom_Sections (B : in out Buffer; Node : Command_Ptr) is
      begin
         for Custom of Node.all.Custom_Sections loop
            Begin_Section (B, Escape_Table_Cell (To_String (Custom.Title)));
            Append_Paragraphs (B, To_String (Custom.Content));
         end loop;
      end Emit_Custom_Sections;

      --  License (root page only): "<name> (`<identifier>`), <url>".
      --  @relation(REQ-MKDN-013)
      procedure Emit_License (B : in out Buffer; Is_Root_Page : Boolean) is
         License : Model.License_Facts renames Document.License;
      begin
         if not Is_Root_Page or else not License.Present then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_License));
         Append_Raw_Line
           (B,
            Escape_Table_Cell (To_String (License.Name))
            & (if Length (License.Identifier) > 0 then " (" & Code_Span (To_String (License.Identifier)) & ")" else "")
            & (if Length (License.Url) > 0 then ", " & Autolink (To_String (License.Url)) else ""));
      end Emit_License;

      --  See also: the parent and the visible siblings (links), then the
      --  page's x-aclida-see-also entries as code spans, verbatim, in dump
      --  order without duplicates (REQ-MKDN-013; also on the root page).
      procedure Emit_See_Also (B : in out Buffer; Chain : Command_Ptr_Vectors.Vector) is
         Node   : constant Command_Ptr := Chain.Element (Chain.Last_Index);
         Opened : Boolean := False;

         procedure Item (Text : String) is
         begin
            if not Opened then
               Begin_Section (B, Heading_Image (H_See_Also));
               Opened := True;
            end if;
            Append_List_Item (B, Text);
         end Item;
      begin
         if Natural (Chain.Length) > 1 then
            declare
               Parent_Node  : constant Command_Ptr := Chain.Element (Chain.Last_Index - 1);
               Parent_Chain : Command_Ptr_Vectors.Vector;
            begin
               for I in Chain.First_Index .. Chain.Last_Index - 1 loop
                  Parent_Chain.Append (Chain.Element (I));
               end loop;

               Item (Link_Of (Parent_Chain));
               for Sibling of Visible_Subcommands (Parent_Node) loop
                  if Sibling /= Node then
                     declare
                        Sibling_Chain : Command_Ptr_Vectors.Vector := Parent_Chain;
                     begin
                        Sibling_Chain.Append (Sibling);
                        Item (Link_Of (Sibling_Chain));
                     end;
                  end if;
               end loop;
            end;
         end if;
         for Index in Node.all.See_Also.First_Index .. Node.all.See_Also.Last_Index loop
            declare
               Spec : constant Unbounded_String := Node.all.See_Also.Element (Index);
            begin
               if not (for some Earlier in Node.all.See_Also.First_Index .. Index - 1 =>
                         Node.all.See_Also.Element (Earlier) = Spec)
               then
                  Item (Code_Span (To_String (Spec)));
               end if;
            end;
         end loop;
      end Emit_See_Also;

      ---------------------------------------------------------------------
      --  One page.
      ---------------------------------------------------------------------

      --  @relation(FUNC-MKDN-019) (every Emit_* but Usage omits its absent facet)
      procedure Render_Page (Chain : Command_Ptr_Vectors.Vector; Is_Root_Page : Boolean) is
         Node : constant Command_Ptr := Chain.Element (Chain.Last_Index);
         B    : Buffer;
      begin
         Append_Banner (B);
         Emit_Header (B, Chain, Is_Root_Page);
         Emit_Usage (B, Chain);
         Emit_Description (B, Node, Is_Root_Page);
         Emit_Options (B, Node);
         Emit_Inherited (B, Chain);
         Emit_Arguments (B, Node);
         Emit_Constraints (B, Chain);
         Emit_Commands (B, Chain);
         Emit_Shortcuts (B, Is_Root_Page);
         Emit_Environment (B, Chain);
         Emit_Files (B, Node);
         Emit_Examples (B, Node);
         Emit_Exit_Status (B, Node);
         Emit_Standards (B, Node);
         Emit_Text_Section (B, H_History, Node.all.History);
         Emit_Notes (B, Is_Root_Page);
         Emit_Text_Section (B, H_Bugs, Node.all.Bugs);
         Emit_Custom_Sections (B, Node);
         Emit_Metadata (B, Node, Is_Root_Page);
         Emit_License (B, Is_Root_Page);
         Emit_See_Also (B, Chain);

         Pages_Report.Append
           (Aclida_Docgen.Renderer.Page'
              (Filename => To_Unbounded_String (File_Name (Chain)), Body_Text => To_Unbounded_String (Image (B))));
      end Render_Page;

      ---------------------------------------------------------------------
      --  Page walk: level-order, hidden subtrees pruned.
      ---------------------------------------------------------------------

      --  @relation(FUNC-MKDN-004)
      --  @relation(FUNC-MKDN-013) (topic commands get pages through the same walk)
      procedure Render_Level (Layer : Command_Ptr_Vectors.Vector) is
         Next_Layer : Command_Ptr_Vectors.Vector;
      begin
         for Node of Layer loop
            declare
               Chain : constant Command_Ptr_Vectors.Vector := Chain_Of (Document, Node);
            begin
               if Natural (Chain.Length) = 0 then
                  Fail_With
                    ("model invariant broken: page node unreachable from" & " the document root",
                     To_String (Node.all.Name));
                  return;
               end if;
               if not Node.all.Hidden then
                  Render_Page (Chain, Chain.Length = 1);
               end if;
               if Fail then
                  return;
               end if;
               if not Node.all.Hidden then
                  for Child of Node.all.Subcommands loop
                     if not Child.all.Hidden then
                        Next_Layer.Append (Child);
                     end if;
                  end loop;
               end if;
            end;
         end loop;
         if not Fail and then Natural (Next_Layer.Length) > 0 then
            Render_Level (Next_Layer);
         end if;
      end Render_Level;

   begin
      if Document.Root = null then
         Fail_With ("the dump document carries no command tree", "$");
      end if;
      if Fail then
         return Aclida_Docgen.Renderer.Render_Results.Failure (Fail_Rec);
      end if;

      declare
         First_Layer : Command_Ptr_Vectors.Vector;
      begin
         First_Layer.Append (Document.Root);
         Render_Level (First_Layer);
      end;

      if Fail then
         return Aclida_Docgen.Renderer.Render_Results.Failure (Fail_Rec);
      end if;

      --  Output-filename collision detection (exit-2 class, section 7.2).
      declare
         Seen : String_Vectors.Vector;
      begin
         for I in Pages_Report.First_Index .. Pages_Report.Last_Index loop
            declare
               Name      : constant String := To_String (Pages_Report.Element (I).Filename);
               Duplicate : Boolean := False;
            begin
               for Existing of Seen loop
                  if To_String (Existing) = Name then
                     Duplicate := True;
                  end if;
               end loop;
               if Duplicate then
                  return
                    Aclida_Docgen.Renderer.Render_Results.Failure
                      (Aclida_Docgen.Errors.Make_Error
                         (K_Invalid_Dump,
                          "output filename collision: two distinct commands" & " derive the same page file",
                          Name));
               end if;
               Seen.Append (To_Unbounded_String (Name));
            end;
         end loop;
      end;

      return Aclida_Docgen.Renderer.Render_Results.Ok (Pages_Report);
   end Render_Markdown_Tree;

end Aclida_Docgen.Markdown_Renderer;
