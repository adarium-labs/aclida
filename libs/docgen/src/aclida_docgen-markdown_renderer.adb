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
         when H_Commands          => "Commands",
         when H_Environment       => "Environment",
         when H_Examples          => "Examples",
         when H_Exit_Status       => "Exit status",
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
         if Length (O.Default_Value) > 0 then
            Add_Part (Escape_Table_Cell ("default: " & To_String (O.Default_Value)));
         elsif Length (O.Default_Hint) > 0 then
            Add_Part (Escape_Table_Cell ("default: " & To_String (O.Default_Hint)));
         end if;
         --  Dump text inside the cell is escaped like the description
         --  (FUNC-MKDN-016: a '|' or '<' must not break the table)
         if O.Has_Allowed then
            Add_Part (Escape_Table_Cell ("allowed: " & To_String (O.Allowed_Text)));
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

      procedure Emit_Description (B : in out Buffer; Node : Command_Ptr) is
         Source : constant String :=
           (if Length (Node.all.Long_Description) > 0
            then To_String (Node.all.Long_Description)
            else To_String (Node.all.Description));
      begin
         if Source'Length = 0 and then not Node.all.Deprecated then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Description));
         if Source'Length > 0 then
            Append_Paragraphs (B, Source);
         end if;
         if Node.all.Deprecated then
            Append_Blank (B);
            if Length (Node.all.Deprecation_Message) > 0 then
               Append_Raw_Line (B, "**Deprecated:** " & Escape_Text (To_String (Node.all.Deprecation_Message)));
            else
               Append_Raw_Line (B, "**Deprecated.**");
            end if;
         end if;
      end Emit_Description;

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
      end Emit_Inherited;

      --  @relation(FUNC-MKDN-009)
      procedure Emit_Arguments (B : in out Buffer; Node : Command_Ptr) is
         Have_Argument : constant Boolean := (for some Arg_It of Node.all.Arguments => not Arg_It.Hidden);
      begin
         if not Have_Argument then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Arguments));
         Append_Table_Header (B, "Argument", "Description");
         for Arg_It of Node.all.Arguments loop
            if not Arg_It.Hidden then
               declare
                  Parts : Unbounded_String;

                  procedure Add_Part (S : String) is
                  begin
                     if Length (Parts) > 0 then
                        Parts := Parts & "; ";
                     end if;
                     Parts := Parts & S;
                  end Add_Part;
               begin
                  if Arg_It.Required then
                     Add_Part ("required");
                  end if;
                  if Arg_It.Arity_Max > 1 then
                     Add_Part ("variadic");
                  end if;
                  if Arg_It.Has_Kind then
                     Add_Part (Escape_Table_Cell ("kind: " & To_String (Arg_It.Kind)));
                  end if;
                  if Arg_It.Has_Env then
                     Add_Part (Escape_Table_Cell ("env: " & To_String (Arg_It.Env_Name)));
                  end if;
                  declare
                     Full : Unbounded_String :=
                       To_Unbounded_String (Escape_Table_Cell (To_String (Arg_It.Description)));
                  begin
                     if Length (Parts) > 0 then
                        if Length (Full) > 0 then
                           Full := Full & " (" & Parts & ")";
                        else
                           Full := "(" & Parts & ")";
                        end if;
                     end if;
                     Append_Table_Row (B, Code_Span (To_String (Arg_It.Name)), To_String (Full));
                  end;
               end;
            end if;
         end loop;
      end Emit_Arguments;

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

      --  @relation(FUNC-MKDN-012)
      procedure Emit_Environment (B : in out Buffer; Chain : Command_Ptr_Vectors.Vector) is
         Node : constant Command_Ptr := Chain.Element (Chain.Last_Index);

         type Env_Entry is record
            Name   : Unbounded_String;
            Effect : Unbounded_String;
         end record;
         package Env_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Env_Entry);

         Entries : Env_Vectors.Vector;

         function Already_Present (Name_Image : String) return Boolean is
            Known : Boolean := False;
         begin
            for E of Entries loop
               if To_String (E.Name) = Name_Image then
                  Known := True;
               end if;
            end loop;
            return Known;
         end Already_Present;

         procedure Add_Entry (Name_Image : String; Effect : String) is
         begin
            if not Already_Present (Name_Image) then
               Entries.Append
                 (Env_Entry'(Name => To_Unbounded_String (Name_Image), Effect => To_Unbounded_String (Effect)));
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
      begin
         --  Standalone entities in scope first (REQ-IRJSON-013,
         --  FUNC-ENV-014): the inheritable ones of each ancestor, root
         --  first, then the page's own ones.
         --  @relation(FUNC-ENV-014)
         for Level in Chain.First_Index .. Chain.Last_Index loop
            for Standalone of Chain.Element (Level).all.Environments loop
               if not Standalone.Hidden and then (Level = Chain.Last_Index or else Standalone.Inheritable) then
                  declare
                     Effect : Unbounded_String :=
                       To_Unbounded_String (Escape_Table_Cell (To_String (Standalone.Description)));
                  begin
                     if Length (Standalone.Default) > 0 then
                        Effect := Effect & " (default: " & Escape_Table_Cell (To_String (Standalone.Default)) & ")";
                     elsif Length (Standalone.Default_Hint) > 0 then
                        --  @relation(REQ-MKDN-007)
                        Effect :=
                          Effect & " (default: " & Escape_Table_Cell (To_String (Standalone.Default_Hint)) & ")";
                     end if;
                     if Length (Standalone.Allowed) > 0 then
                        Effect := Effect & " (allowed: " & Escape_Table_Cell (To_String (Standalone.Allowed)) & ")";
                     end if;
                     Add_Entry (To_String (Standalone.Name), To_String (Effect));
                  end;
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

         --  Uncovered envNames roll-up names (empty effect cell).
         for Rollup_Name of Node.all.Env_Names loop
            Add_Entry (To_String (Rollup_Name), "");
         end loop;

         if Natural (Entries.Length) = 0 then
            return;
         end if;
         Begin_Section (B, Heading_Image (H_Environment));
         Append_Table_Header (B, "Variable", "Effect");
         for E of Entries loop
            Append_Table_Row (B, Code_Span (To_String (E.Name)), To_String (E.Effect));
         end loop;
      end Emit_Environment;

      --  Usage examples: the command line as a code span (a "|" escaped for
      --  the GFM table), then its caption (REQ-IRJSON-016).
      --  @relation(FUNC-HELP-019)
      procedure Emit_Examples (B : in out Buffer; Node : Command_Ptr) is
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

      procedure Emit_See_Also (B : in out Buffer; Chain : Command_Ptr_Vectors.Vector) is
         Node : constant Command_Ptr := Chain.Element (Chain.Last_Index);
      begin
         if Natural (Chain.Length) = 1 then
            return;
         end if;
         declare
            Parent_Node  : constant Command_Ptr := Chain.Element (Chain.Last_Index - 1);
            Parent_Chain : Command_Ptr_Vectors.Vector;
         begin
            for I in Chain.First_Index .. Chain.Last_Index - 1 loop
               Parent_Chain.Append (Chain.Element (I));
            end loop;

            Begin_Section (B, Heading_Image (H_See_Also));
            Append_List_Item (B, Link_Of (Parent_Chain));
            for Sibling of Visible_Subcommands (Parent_Node) loop
               if Sibling /= Node then
                  declare
                     Sibling_Chain : Command_Ptr_Vectors.Vector := Parent_Chain;
                  begin
                     Sibling_Chain.Append (Sibling);
                     Append_List_Item (B, Link_Of (Sibling_Chain));
                  end;
               end if;
            end loop;
         end;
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
         Emit_Description (B, Node);
         Emit_Options (B, Node);
         Emit_Inherited (B, Chain);
         Emit_Arguments (B, Node);
         Emit_Commands (B, Chain);
         Emit_Environment (B, Chain);
         Emit_Examples (B, Node);
         Emit_Exit_Status (B, Node);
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
