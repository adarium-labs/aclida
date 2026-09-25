-------------------------------------------------------------------------------
--  aclida_man - Renderer: per-command page assembly (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Model + Tool_Options -> page set (tech spec sections 1.1, 4.3, 4.6).
--  Pages assemble in the fixed section order of section 4.3 on top of the
--  Roff macro layer; the render-side escapes are applied by Roff's text
--  emitters (the LAST step before buffering, section 3.4).  Pages walk in
--  level order (registration order inside each layer), one page per
--  non-hidden command (FUNC-MAN-004).  Determinism: registration/dump
--  order everywhere; the only sort is SEE ALSO's alphabetical list
--  (FUNC-MAN-015).

with Aclida_Man.Filename;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Aclida_Man.Roff;

package body Aclida_Man.Renderer
  with SPARK_Mode => Off
is


   use Ada.Containers;

   --  The LF as a String (paragraph composition at the DESCRIPTION).
   NL : constant String := [1 => ASCII.LF];

   --  The first LF-delimited line of Text (whole Text when it carries
   --  no LF) — the NAME text's single-line view of a description.
   function First_Line_Of (Text : String) return String is
      Stop : Natural := Text'First;
   begin
      while Stop <= Text'Last and then Text (Stop) /= ASCII.LF loop
         Stop := Stop + 1;
      end loop;
      return Text (Text'First .. Stop - 1);
   end First_Line_Of;

   ---------------------------------------------------------------------------
   --  Heading vocabulary (FUNC-MAN-024 seam — the single English origin)
   ---------------------------------------------------------------------------

   function Heading_Image (Kind : Heading_Kind) return String is
      (case Kind is
         when H_Name              => "NAME",
         when H_Synopsis          => "SYNOPSIS",
         when H_Description       => "DESCRIPTION",
         when H_Options           => "OPTIONS",
         when H_Options_Inherited => "OPTIONS INHERITED FROM PARENT COMMANDS",
         when H_Arguments         => "ARGUMENTS",
         when H_Subcommands       => "SUBCOMMANDS",
         when H_Environment       => "ENVIRONMENT",
         when H_Examples          => "EXAMPLES",
         when H_Exit_Status       => "EXIT STATUS",
         when H_Authors           => "AUTHORS",
         when H_See_Also          => "SEE ALSO");

   ---------------------------------------------------------------------------
   --  Small helpers
   ---------------------------------------------------------------------------

   --  Un-padded decimal image.
   function Decimal_Image (N : Natural) return String is
      Reversed : String (1 .. 10) := [others => '0'];
      Tmp      : Natural          := N;
      Len      : Natural          := 0;
      Result   : String (1 .. 10);
   begin
      loop
         Len            := Len + 1;
         Reversed (Len) := Character'Val (Character'Pos ('0') + Tmp mod 10);
         Tmp            := Tmp / 10;
         exit when Tmp = 0;
      end loop;
      for J in 1 .. Len loop
         Result (J) := Reversed (Len - J + 1);
      end loop;
      return Result (1 .. Len);
   end Decimal_Image;

   --  Uppercases a-z while keeping reader-protected "\[u....]" escapes
   --  intact (the 'u' head and the hex digits of a groff Unicode escape
   --  keep their lowercase-by-policy spelling; section 3.3).
   function Upper_Protected_Token (Text : String) return String is
      Result : String (1 .. Text'Length) := [others => ' '];
      O      : Natural := 1;
      I      : Natural := Text'First;
   begin
      while I <= Text'Last loop
         if I + 1 <= Text'Last
           and then Text (I) = '\'
           and then Text (I + 1) = '['
         then
            --  Copy the escape head verbatim, then through its ']'.
            Result (O)     := '\';
            Result (O + 1) := '[';
            O              := O + 2;
            I              := I + 2;
            while I <= Text'Last loop
               declare
                  Is_Close : constant Boolean := Text (I) = ']';
               begin
                  Result (O) := Text (I);
                  O          := O + 1;
                  I          := I + 1;
                  exit when Is_Close;
               end;
            end loop;
         else
            Result (O) := Text (I);
            if Text (I) in 'a' .. 'z' then
               Result (O) :=
                 Character'Val (Character'Pos (Text (I)) - 32);
            end if;
            O := O + 1;
            I := I + 1;
         end if;
      end loop;
      return Result (1 .. O - 1);
   end Upper_Protected_Token;

   ---------------------------------------------------------------------------
   --  Render implementation
   ---------------------------------------------------------------------------

   function Render_Tree
     (Document     : Aclida_Man.Model.Document;
      Tool_Options : Aclida_Man.Options.Tool_Options) return Render_Results.Result
   is
      use Aclida_Man.Errors;
      use Aclida_Man.Model;
      use Aclida_Man.Options;
      use Aclida_Man.Roff;
      use Aclida_Man.Roff_Escape;

      Separator_Img : constant String :=
        Ada.Strings.Unbounded.To_String (Tool_Options.Separator);

      Pages_Report : Page_Vectors.Vector;

      Fail     : Boolean := False;
      Fail_Rec : Aclida_Man.Errors.Error_Record;

      procedure Fail_With (Msg : String; Path_Fragment : String) is
      begin
         if not Fail then
            Fail     := True;
            Fail_Rec :=
              Aclida_Man.Errors.Make_Error
                (K_Invalid_Dump, Msg, Path_Fragment);
         end if;
      end Fail_With;

      ---------------------------------------------------------------------
      --  Filename-collision table (page filename -> first producer).
      ---------------------------------------------------------------------

      type Collision_Entry is record
         Filename : Ada.Strings.Unbounded.Unbounded_String;
         Producer : Ada.Strings.Unbounded.Unbounded_String;
      end record;
      package Collision_Vectors is new Ada.Containers.Vectors
        (Index_Type => Positive, Element_Type => Collision_Entry);
      Collisions : Collision_Vectors.Vector;

      ---------------------------------------------------------------------
      --  Option rendering shared by OPTIONS and the inherited band.
      --  Annotation order (section 4.3): required, default, env,
      --  sensitive, deprecated.
      ---------------------------------------------------------------------

      --  Escapes ONLY the leading dash-run of a flag spelling ("--take" ->
      --  "\-\-take", "-t" -> "\-t"); interior dashes stay raw, which is
      --  the pinned shape of the rendered option head (the renderer unit
      --  contract pins "\fB\-\-global-cfg\fR" with a raw interior dash
      --  while .BR tokens pin the universal rule; section 4.3's head is
      --  therefore a lead-in escape at the raw .B control path).
      function Escape_Leading_Dashes (Token : String) return String is
         Dash_Count : Natural := 0;
      begin
         while Token'First + Dash_Count <= Token'Last
           and then Token (Token'First + Dash_Count) = '-'
         loop
            Dash_Count := Dash_Count + 1;
         end loop;
         if Dash_Count = 0 then
            return Token;
         end if;
         declare
            Result : String (1 .. Token'Length + Dash_Count);
            Len    : Natural := 0;
         begin
            for I in 1 .. Dash_Count loop
               Result (Len + 1) := '\';
               Result (Len + 2) := '-';
               Len              := Len + 2;
            end loop;
            Result (Len + 1 .. Len + Token'Length - Dash_Count) :=
              Token (Token'First + Dash_Count .. Token'Last);
            Len := Len + Token'Length - Dash_Count;
            return Result (1 .. Len);
         end;
      end Escape_Leading_Dashes;

      --  2026-09-24 amendment (REQ-MAN-009): a boolean flag whose
      --  negation is NOT suppressed renders as the help pipeline's
      --  "--[no-]name" spelling (long-named flags only; short-only
      --  and no-negation flags pass through unchanged).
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

            --  @relation(REQ-MAN-009) (entry head/tail conventions)
      procedure Emit_Option_Entry (B : in out Buffer; O : Option_Node) is
         Head : Ada.Strings.Unbounded.Unbounded_String;
      begin
         Append_Tp (B);
         Head := To_Unbounded_String ("\fB");
         --  2026-09-25 amendment (REQ-MAN-009 follow-up): the help
         --  pipeline's head order is the FIRST short alias, then the
         --  long name, then any remaining aliases. OpenCLI's flat
         --  (name, aliases) shape maps onto it by singling out the
         --  first single-dash alias as the short form.
         declare
            use type Ada.Strings.Unbounded.Unbounded_String;
            Primary_Emitted : Boolean := False;
            Short_Token     : Ada.Strings.Unbounded.Unbounded_String;
            Short_Found     : Boolean := False;
            procedure Emit_Token (Token : String) is
            begin
               if Primary_Emitted then
                  Head := Head & ", ";
               end if;
               Head := Head & Escape_Leading_Dashes (Token);
               Primary_Emitted := True;
            end Emit_Token;
         begin
            for Alias of O.Aliases loop
               declare
                  A : constant String := To_String (Alias);
               begin
                  if not Short_Found
                    and then A'Length >= 2
                    and then A (A'First) = '-'
                    and then A (A'First + 1) /= '-'
                  then
                     Short_Token := Alias;
                     Short_Found := True;
                  end if;
               end;
            end loop;
            if Short_Found then
               Emit_Token (To_String (Short_Token));
            end if;
            Emit_Token (Negation_Wrapped (O));
            for Alias of O.Aliases loop
               if Alias /= Short_Token then
                  Emit_Token (To_String (Alias));
               end if;
            end loop;
         end;
         Head := Head & "\fR";

         if O.Has_Value then
            --  2026-09-24 amendment (REQ-MAN-009): the help shows the
            --  value placeholder as "<NAME>"; bracket it identically.
            Head :=
              Head & " \fI<" & To_String (Option_Value_Placeholder (O))
              & ">\fR";
            if O.Value_Max > 1 then
               Head := Head & "...";
            end if;
         end if;
         --  The head is a bold code line with final payload bytes (the
         --  pinned spellings include raw interior dashes); it is
         --  emitted through the raw .B control path so the body-text
         --  pass never touches it (tech spec section 3.4 scope note:
         --  control lines keep fixed payloads).
      Append_B (B, To_String (Head));

         --  2026-09-24 amendment (REQ-MAN-009): body = the description
         --  (with an inline "(DEPRECATED: msg)" prefix when a message is
         --  registered, exactly like the help) + ONE tail line whose
         --  tokens follow the help pipeline's canonical annotation order
         --  (help-builder section 4.2.1: Arity, Default, Allowed, Env,
         --  Deprecated) and the help's own bracket spellings.
         declare
            Annotations : Ada.Strings.Unbounded.Unbounded_String;
         begin
            if O.Value_Max > 1 then
               if O.Required then
                  Annotations := Annotations & "(multiple values)";
               else
                  Annotations := Annotations & "(optional, multiple values)";
               end if;
            elsif not O.Required then
               Annotations := Annotations & "(optional)";
            end if;
            if Length (O.Default_Value) > 0 then
               Annotations := Annotations & " [default: "
                 & To_String (O.Default_Value) & "]";
            end if;
            if O.Has_Allowed then
               Annotations := Annotations & " Allowed: "
                 & To_String (O.Allowed_Text);
            end if;
            if O.Has_Env then
               Annotations := Annotations & " [env: " & To_String (O.Env_Name);
               if O.Sensitive then
                  Annotations := Annotations & ", sensitive";
               end if;
               Annotations := Annotations & "]";
            elsif O.Sensitive then
               Annotations := Annotations & " [sensitive value]";
            end if;
            if O.Deprecated and then Length (O.Deprecation_Message) = 0 then
               Annotations := Annotations & " (deprecated)";
            end if;
            declare
               Body_Text : Ada.Strings.Unbounded.Unbounded_String :=
                 O.Description;
            begin
               if Length (O.Deprecation_Message) > 0 then
                  Body_Text := To_Unbounded_String
                    ("(DEPRECATED: " & To_String (O.Deprecation_Message)
                       & ") ") & Body_Text;
               end if;
               if Length (Annotations) > 0 then
                  declare
                     --  The first appended token carries a leading
                     --  space; a single join space keeps the composed
                     --  line canonical (REQ-MAN-009 matching).
                     Tail_Image : constant String :=
                       Ada.Strings.Fixed.Trim
                         (To_String (Annotations), Ada.Strings.Left);
                  begin
                     if Length (Body_Text) > 0 then
                        Body_Text := Body_Text & " ";
                     end if;
                     Body_Text := Body_Text & Tail_Image;
                  end;
               end if;
               --  The description may carry LF paragraphs; the paragraph
               --  model applies (section 4.4).
               Append_Paragraphs (B, To_String (Body_Text));
            end;
         end;
      end Emit_Option_Entry;

      ---------------------------------------------------------------------
      --  Inherited-option derivation (FUNC-MAN-026): chain walk
      --  nearest-ancestor-first, name-dedup nearest wins, own names
      --  dropped.  Also builds the ENVIRONMENT effective set (section
      --  4.3).
      ---------------------------------------------------------------------

      procedure Collect_Ancestor_Options
        (Chain         : Command_Ptr_Vectors.Vector;
         Own_Node      : Command_Ptr;
         Inherited_Set : in out Option_Vectors.Vector)
      is
         Already : Boolean := False;
      begin
         --  Nearest-first walk: the parent (position Last_Index - 1)
         --  downwards, EXCLUDING the node itself (its own options are
         --  rendered by the local OPTIONS section).
         for Ancestor_Index in reverse
               Chain.First_Index .. Chain.Last_Index - 1
         loop
            declare
               Ancestor : constant Command_Ptr := Chain.Element (Ancestor_Index);
            begin
               for Ancestor_Option of Ancestor.all.Options loop
                  if not Ancestor_Option.Hidden then
                     Already := False;
                     for Seen_Option of Inherited_Set loop
                        if Seen_Option.Name = Ancestor_Option.Name then
                           Already := True;
                        end if;
                     end loop;
                     --  The page's OWN option names drop inherited ones.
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
      --  SEE ALSO refs (FUNC-MAN-019): single comma-joined .BR line,
      --  alphabetically sorted by name with a stable section tiebreak.
      ---------------------------------------------------------------------

      type Ref_Entry is record
         Name    : Ada.Strings.Unbounded.Unbounded_String;
         Section : Section_Number := Default_Section;
      end record;
      package Ref_Vectors is new Ada.Containers.Vectors
        (Index_Type => Positive, Element_Type => Ref_Entry);

      function Ref_Is_Duplicated
        (Ref_Set  : Ref_Vectors.Vector;
         Ref_Name : String;
         Ref_Sect : Section_Number) return Boolean
      is
         Known : Boolean := False;
      begin
         for Existing of Ref_Set loop
            if To_String (Existing.Name) = Ref_Name
              and then Existing.Section = Ref_Sect
            then
               Known := True;
            end if;
         end loop;
         return Known;
      end Ref_Is_Duplicated;

      --  Byte-wise stable insertion sort by (name, section).
      procedure Sort_Refs (Ref_Set : in out Ref_Vectors.Vector) is
         T : Ref_Entry;
         J : Ref_Vectors.Extended_Index;
      begin
         for I in Ref_Vectors.Extended_Index range
               Ref_Set.First_Index + 1 .. Ref_Set.Last_Index
         loop
            T := Ref_Set.Element (I);
            J := I;
            while J > Ref_Set.First_Index loop
               declare
                  Prev : constant Ref_Entry := Ref_Set.Element (J - 1);
                  Swap : Boolean            := False;
               begin
                  if To_String (Prev.Name) > To_String (T.Name) then
                     Swap := True;
                  elsif To_String (Prev.Name) = To_String (T.Name)
                    and then Prev.Section > T.Section
                  then
                     Swap := True;
                  end if;
                  exit when not Swap;
                  Ref_Set.Replace_Element (J, Prev);
                  J := J - 1;
               end;
            end loop;
            Ref_Set.Replace_Element (J, T);
         end loop;
      end Sort_Refs;

      ---------------------------------------------------------------------
      --  One page: sections in the fixed 4.3 order.
      ---------------------------------------------------------------------

      procedure Render_Page
        (Chain          : Command_Ptr_Vectors.Vector;
         Run_Section    : Section_Number;
         Tool_Overrides : Aclida_Man.Options.Tool_Options)
      is
         Node         : constant Command_Ptr := Chain.Element (Chain.Last_Index);
         Is_Root_Page : constant Boolean     := Chain.Length = 1;

         --  The shared page-name token (filename + reference builder).
         Name_Chain : Filename.Name_List (1 .. Natural (Chain.Length));

         Token_Image : Ada.Strings.Unbounded.Unbounded_String;
         File_Image  : Ada.Strings.Unbounded.Unbounded_String;

         B : Buffer;

      begin
         for I in Chain.First_Index .. Chain.Last_Index loop
            Name_Chain (Natural (I)) := Chain.Element (I).all.Name;
         end loop;
         Token_Image := To_Unbounded_String
           (Filename.Page_Name (Name_Chain, Separator_Img));
         File_Image  := To_Unbounded_String
           (Filename.Page_Filename
              (Name_Chain, Separator_Img, Run_Section));

         --  Filename collision detection (exit-2 class, section 7.2).
         declare
            Coll : Boolean := False;
         begin
            for Entry_It of Collisions loop
               if Entry_It.Filename = File_Image then
                  Coll := True;
               end if;
            end loop;
            if Coll then
               Fail_With
                 ("output filename collision: two distinct commands derive"
                  & " the same page file",
                  To_String (File_Image));
               return;
            end if;
            Collisions.Append
              (Collision_Entry'(Filename => File_Image,
                                Producer => Token_Image));
         end;

         -------------------------------------------------------------------
         --  Banner + .TH (FUNC-MAN-012 five fields, section 4.5).
         -------------------------------------------------------------------
         Append_Banner (B);
         declare
            Title_Image : constant String :=
              (if Is_Root_Page
                 and then Length (Tool_Overrides.Title_Override) > 0
               then To_String (Tool_Overrides.Title_Override)
               elsif Is_Root_Page
               then Upper_Protected_Token (To_String (Node.all.Name))
               else Upper_Protected_Token (To_String (Token_Image)));

            Source_Image : constant String :=
              (if Length (Tool_Overrides.Source_Override) > 0
               then To_String (Tool_Overrides.Source_Override)
               elsif Length (Document.Title) > 0
                 and then Length (Document.Version) > 0
               then To_String (Document.Title)
                    & " " & To_String (Document.Version)
               else To_String (Document.Title));

            Manual_Image : constant String :=
              (if Length (Tool_Overrides.Manual_Override) > 0
               then To_String (Tool_Overrides.Manual_Override)
               else To_String (Document.Title));
         begin
            Append_Th
              (B,
               Title_Image,
               Decimal_Image (Run_Section),
               To_String (Tool_Overrides.Resolved_Date),
               Source_Image,
               Manual_Image);
         end;

         -------------------------------------------------------------------
         --  NAME (FUNC-MAN-005): never-empty line (makewhatis index).
         --  The NAME text uses the FIRST line of the description text
         --  (a multi-line description continues in DESCRIPTION, section
         --  4.8: "doc_producer_demo-install \- Install a package
         --  snapshot").
         -------------------------------------------------------------------
         declare
            Name_Description : constant String :=
              (if Length (Node.all.Description) > 0
               then First_Line_Of (To_String (Node.all.Description))
               else (if Is_Root_Page
                     then First_Line_Of (To_String (Document.Title))
                     else ""));
         begin
            if Name_Description'Length = 0 then
               Fail_With
                 ("the NAME line would be empty (no description and no"
                  & " info.title fallback)",
                  To_String (Token_Image));
               return;
            end if;
            Append_Sh (B, Heading_Image (H_Name));
            --  One raw line; the render-side pass escapes every '-'
            --  (the separator becomes "\-" like the token hyphens).
            Append_Text_Line
              (B, To_String (Token_Image) & " - " & Name_Description);
         end;

         -------------------------------------------------------------------
         --  SYNOPSIS (FUNC-MAN-006): token, [COMMAND], [OPTIONS],
         --  positional placeholders.
         -------------------------------------------------------------------
         declare
            Any_Visible_Own_Option : constant Boolean :=
              (for some Option_It of Node.all.Options
                 => not Option_It.Hidden);
            Any_Visible_Child : constant Boolean :=
              Model.Visible_Subcommands (Node).Length > 0;

            Synopsis : Ada.Strings.Unbounded.Unbounded_String :=
              To_Unbounded_String (To_String (Token_Image));
         begin
            if Any_Visible_Child then
               Synopsis := Synopsis & " [\fICOMMAND\fR]";
            end if;
            if Any_Visible_Own_Option
              and then not Node.all.Mode_Is_Direct
            then
               Synopsis := Synopsis & " [\fIOPTIONS\fR]";
            end if;
            for Arg_It of Node.all.Arguments loop
               if not Arg_It.Hidden then
                  if Arg_It.Required or else Arg_It.Arity_Min > 0 then
                     Synopsis :=
                       Synopsis & " \fI"
                       & To_String (Argument_Placeholder (Arg_It)) & "\fR";
                  else
                     Synopsis :=
                       Synopsis & " [\fI"
                       & To_String (Argument_Placeholder (Arg_It)) & "\fR]";
                  end if;
                  if Arg_It.Arity_Max > 1 then
                     Synopsis := Synopsis & "...";
                  end if;
               end if;
            end loop;
            Append_Sh (B, Heading_Image (H_Synopsis));
            Append_Text_Line (B, To_String (Synopsis));
         end;

         -------------------------------------------------------------------
         --  DESCRIPTION (FUNC-MAN-007): prefer longDescription;
         --  deprecated commands append the marker as its own paragraph.
         -------------------------------------------------------------------
         declare
            Description_Source : constant String :=
              (if Length (Node.all.Long_Description) > 0
               then To_String (Node.all.Long_Description)
               else To_String (Node.all.Description));
            Marker : constant String :=
              (if Length (Node.all.Deprecation_Message) > 0
               then "Deprecated: " & To_String (Node.all.Deprecation_Message)
               elsif Node.all.Deprecated then "[deprecated]"
               else "");
            Composed : constant String :=
              Description_Source
              & (if Description_Source'Length > 0
                   and then Marker'Length > 0
                 then NL & NL
                 else "")
              & Marker;
         begin
            Append_Sh (B, Heading_Image (H_Description));
            Append_Paragraphs (B, Composed);
         end;

         -------------------------------------------------------------------
         --  OPTIONS (FUNC-MAN-008): visible own options in dump order;
         --  first-encounter category groups get one .SS head each; the
         --  uncategorised group stays unheaded.
         -------------------------------------------------------------------
         declare
            Have_Option : constant Boolean :=
              (for some Option_It of Node.all.Options
                 => not Option_It.Hidden);
         begin
            if Have_Option then
               Append_Sh (B, Heading_Image (H_Options));
               --  2026-09-24 amendment (REQ-MAN-009): the help
               --  pipeline's grouping: uncategorised options FIRST
               --  (unheaded), then every category group in
               --  first-encounter order, stable within the group.  The
               --  previous first-encounter walk misplaced later
               --  re-encounters of an earlier category into the group
               --  currently open.
               declare
                  Emitted_Categories : String_Vectors.Vector;
               begin
                  for Opt of Node.all.Options loop
                     if not Opt.Hidden
                       and then Length (Opt.Category_Name) = 0
                     then
                        Emit_Option_Entry (B, Opt);
                     end if;
                  end loop;
                  for Opt of Node.all.Options loop
                     if not Opt.Hidden then
                        if Length (Opt.Category_Name) > 0 then
                           declare
                              Already : Boolean := False;
                           begin
                              for C of Emitted_Categories loop
                                 if C = Opt.Category_Name then
                                    Already := True;
                                 end if;
                              end loop;
                              if not Already then
                                 String_Vectors.Append
                                   (Emitted_Categories, Opt.Category_Name);
                                 Append_Ss (B, To_String (Opt.Category_Name));
                                 --  2026-09-25 addendum (REQ-MAN-009):
                                 --  the category's description renders
                                 --  under its .SS head, mirroring the
                                 --  help pipeline.
                                 if Length (Opt.Category_Description) > 0 then
                                    Append_Text_Line
                                      (B, To_String (Opt.Category_Description));
                                 end if;
                              end if;
                           end;
                        end if;
                        if Length (Opt.Category_Name) > 0 then
                           Emit_Option_Entry (B, Opt);
                        end if;
                     end if;
                  end loop;
               end;
            end if;
         end;

         -------------------------------------------------------------------
         --  OPTIONS INHERITED FROM PARENT COMMANDS (FUNC-MAN-026): flat
         --  list, after local OPTIONS, identical formatting.
         -------------------------------------------------------------------
         declare
            Inherited_Set : Option_Vectors.Vector;
         begin
            Collect_Ancestor_Options (Chain, Node, Inherited_Set);
            if Natural (Inherited_Set.Length) > 0 then
               Append_Sh (B, Heading_Image (H_Options_Inherited));
               for Opt of Inherited_Set loop
                  Emit_Option_Entry (B, Opt);
               end loop;
            end if;
         end;

         -------------------------------------------------------------------
         --  ARGUMENTS (visible positionals).
         -------------------------------------------------------------------
         declare
            Have_Argument : constant Boolean :=
              (for some Arg_It of Node.all.Arguments => not Arg_It.Hidden);
         begin
            if Have_Argument then
               Append_Sh (B, Heading_Image (H_Arguments));
               for Arg_It of Node.all.Arguments loop
                  if not Arg_It.Hidden then
                     Append_Tp (B);
                     declare
                        Arg_Head : constant String :=
                          "\fI" & To_String (Argument_Placeholder (Arg_It))
                          & "\fR";
                     begin
                        Append_Text_Line (B, Arg_Head);
                     end;
                     --  2026-09-24 amendment (REQ-MAN-009): the help
                     --  annotates positional entries with their
                     --  requiredness and env fallback; mirror both.
                     declare
                        use type Ada.Strings.Unbounded.Unbounded_String;
                        Arg_Line : Ada.Strings.Unbounded.Unbounded_String :=
                          Arg_It.Description;
                     begin
                        if Arg_It.Required then
                           Arg_Line := Arg_Line & " (required)";
                        end if;
                        if Arg_It.Has_Env then
                           Arg_Line := Arg_Line & " [env: "
                             & To_String (Arg_It.Env_Name) & "]";
                        end if;
                        Append_Paragraphs (B, To_String (Arg_Line));
                     end;
                  end if;
               end loop;
            end if;
         end;

         -------------------------------------------------------------------
         --  SUBCOMMANDS (FUNC-MAN-010 gate layout): per non-hidden
         --  child, registration order: .TP / .BR child (S) / description
         --  / Aliases line.  Child refs appear HERE, never in SEE ALSO.
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Subcommands) then
            declare
               Children : constant Command_Ptr_Vectors.Vector :=
                 Model.Visible_Subcommands (Node);
            begin
               if Children.Length > 0 then
                  Append_Sh (B, Heading_Image (H_Subcommands));
                  for Child of Children loop
                     declare
                        Child_Names : Filename.Name_List
                          (1 .. Natural (Chain.Length) + 1);
                        Child_Token : Ada.Strings.Unbounded.Unbounded_String;
                     begin
                        for I in Chain.First_Index .. Chain.Last_Index loop
                           Child_Names (Natural (I)) :=
                             Chain.Element (I).all.Name;
                        end loop;
                        Child_Names (Natural (Chain.Length) + 1) :=
                          Child.all.Name;
                        Child_Token :=
                          To_Unbounded_String
                            (Filename.Page_Name
                               (Child_Names, Separator_Img));

                        Append_Tp (B);
                        Append_Br
                          (B,
                           Escape_Line (To_String (Child_Token)),
                           Run_Section);
                        if Length (Child.all.Description) > 0 then
                           Append_Text_Line
                             (B, To_String (Child.all.Description));
                        end if;
                        if Natural (String_Vectors.Length
                                      (Child.all.Aliases)) > 0
                        then
                           declare
                              Alias_Line : Ada.Strings.Unbounded
                                .Unbounded_String :=
                                To_Unbounded_String ("Aliases: ");
                              First_Alias : Boolean := True;
                           begin
                              for Alias of Child.all.Aliases loop
                                 if not First_Alias then
                                    Alias_Line := Alias_Line & ", ";
                                 end if;
                                 Alias_Line := Alias_Line
                                   & To_String (Alias);
                                 First_Alias := False;
                              end loop;
                              Append_Text_Line (B, To_String (Alias_Line));
                           end;
                        end if;
                     end;
                  end loop;
               end if;
            end;
         end if;

         -------------------------------------------------------------------
         --  ENVIRONMENT (FUNC-MAN-016 + REQ-MAN-007): the effective
         --  option set (own first, then the ancestor chain) with names
         --  VERBATIM from x-aclida-env; uncovered envNames roll-up
         --  entries append as verbatim bare names.
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Environment) then
            declare
               Emitted_Names    : String_Vectors.Vector;
               Have_Environment : Boolean := False;

               procedure Emit_Env_Entry
                 (Env_Name    : String;
                  Bound_Option : String;
                  Allow_Empty : Boolean);
               procedure Emit_Env_Entry
                 (Env_Name    : String;
                  Bound_Option : String;
                  Allow_Empty : Boolean)
               is
                  Name_Duplicate : Boolean := False;
               begin
                  for Emitted of Emitted_Names loop
                     if To_String (Emitted) = Env_Name then
                        Name_Duplicate := True;
                     end if;
                  end loop;
                  if Name_Duplicate then
                     return;
                  end if;
                  if not Have_Environment then
                     Append_Sh (B, Heading_Image (H_Environment));
                     Have_Environment := True;
                  end if;
                  String_Vectors.Append
                    (Emitted_Names, To_Unbounded_String (Env_Name));
                  Append_Tp (B);
                  Append_Text_Line (B, "\fB" & Env_Name & "\fR");
                  if Bound_Option'Length > 0 then
                     Append_Text_Line
                       (B,
                        "Read as the fallback value for \fB"
                        & Bound_Option & "\fR.");
                  end if;
                  if Allow_Empty then
                     Append_Text_Line (B, " Empty values allowed.");
                  end if;
               end Emit_Env_Entry;
            begin
               --  Own visible options first (dump order).
               for Opt of Node.all.Options loop
                  if not Opt.Hidden and then Opt.Has_Env then
                     Emit_Env_Entry
                       (To_String (Opt.Env_Name),
                        To_String (Opt.Name),
                        Opt.Env_Allow_Empty);
                  end if;
               end loop;
               --  Then the inherited set (ancestor-chain order).
               declare
                  Inherited_Env : Option_Vectors.Vector;
               begin
                  Collect_Ancestor_Options (Chain, Node, Inherited_Env);
                  for Opt of Inherited_Env loop
                     if Opt.Has_Env then
                        Emit_Env_Entry
                          (To_String (Opt.Env_Name),
                           To_String (Opt.Name),
                           Opt.Env_Allow_Empty);
                     end if;
                  end loop;
               end;
               --  envNames roll-up not covered by any option entry.
               for Rollup_Name of Node.all.Env_Names loop
                  Emit_Env_Entry (To_String (Rollup_Name), "", False);
               end loop;
               --  2026-09-24 amendment (REQ-IRJSON-013 + REQ-MAN-009):
               --  standalone (root-declared) environment entities --
               --  the help pipeline documents them on every command's
               --  help, so every page's ENVIRONMENT section carries them
               --  (self-contained man pages).
               declare
                  Root_Cmd : constant Command_Ptr := Chain.Element (Chain.First_Index);
               begin
                  for Standalone of Root_Cmd.all.Environments loop
                     Append_Tp (B);
                     Append_Text_Line (B, "\fB" & To_String (Standalone.Name) & "\fR");
                     declare
                        use type Ada.Strings.Unbounded.Unbounded_String;
                        Env_Line : Ada.Strings.Unbounded.Unbounded_String :=
                          Standalone.Description;
                     begin
                        if Length (Standalone.Default) > 0 then
                           Env_Line := Env_Line & " [default: "
                             & To_String (Standalone.Default) & "]";
                        end if;
                        if Length (Standalone.Allowed) > 0 then
                           Env_Line := Env_Line & " Allowed: "
                             & To_String (Standalone.Allowed);
                        end if;
                        Append_Paragraphs (B, To_String (Env_Line));
                     end;
                  end loop;
               end;
            end;
         end if;

         -------------------------------------------------------------------
         --  EXAMPLES (FUNC-MAN-017): dormant until a producer emits the
         --  facet (tech spec section 8, R4); nothing to render today.
         -------------------------------------------------------------------
         if Tool_Overrides.Suppress_Section (Sec_Examples) then
            null;
         end if;

         -------------------------------------------------------------------
         --  EXIT STATUS (FUNC-MAN-018 + REQ-MAN-008): declaration order,
         --  facts only.
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Exit_Status)
           and then Exit_Code_Vectors.Length (Node.all.Exit_Codes) > 0
         then
            Append_Sh (B, Heading_Image (H_Exit_Status));
            for Code_Entry of Node.all.Exit_Codes loop
               Append_Tp (B);
               Append_B (B, Decimal_Image (Code_Entry.Code));
               Append_Paragraphs (B, To_String (Code_Entry.Description));
            end loop;
         end if;

         -------------------------------------------------------------------
         --  AUTHORS (FUNC-MAN-020 + REQ-IRJSON-011): ROOT page only,
         --  .PP-joined registration order.
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Authors)
           and then Is_Root_Page
           and then String_Vectors.Length (Document.Authors) > 0
         then
            Append_Sh (B, Heading_Image (H_Authors));
            declare
               First_Author : Boolean := True;
            begin
               for Author of Document.Authors loop
                  if not First_Author then
                     Append_Pp (B);
                  end if;
                  First_Author := False;
                  Append_Text_Line (B, To_String (Author));
               end loop;
            end;
         end if;

         -------------------------------------------------------------------
         --  SEE ALSO (FUNC-MAN-019 + gate layout): parent + visible
         --  siblings + caller extras, deduped by name+section, sorted
         --  alphabetically, on ONE comma-joined .BR line.  Child refs
         --  never appear here (no duplication with SUBCOMMANDS).
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_See_Also) then
            declare
               Ref_Set : Ref_Vectors.Vector;
            begin
               if Chain.Length > 1 then
                  declare
                     Parent_Node : constant Command_Ptr :=
                       Chain.Element (Chain.Last_Index - 1);

                     procedure Add_Auto_Ref (Names : Filename.Name_List);
                     procedure Add_Auto_Ref (Names : Filename.Name_List) is
                        Token : constant String :=
                          Filename.Page_Name (Names, Separator_Img);
                     begin
                        if not Ref_Is_Duplicated
                                (Ref_Set, Token, Run_Section)
                        then
                           Ref_Set.Append
                             (Ref_Entry'
                                (Name    => To_Unbounded_String (Token),
                                 Section => Run_Section));
                        end if;
                     end Add_Auto_Ref;

                     Parent_Names : Filename.Name_List
                       (1 .. Natural (Chain.Length) - 1);
                  begin
                     --  Parent reference (chain minus the node itself).
                     for I in Chain.First_Index .. Chain.Last_Index - 1 loop
                        Parent_Names (Natural (I)) :=
                          Chain.Element (I).all.Name;
                     end loop;
                     Add_Auto_Ref (Parent_Names);

                     --  Visible siblings (same parent, excluding self).
                     for Sibling of Model.Visible_Subcommands (Parent_Node)
                     loop
                        if Sibling /= Node then
                           declare
                              Sibling_Names : Filename.Name_List
                                (1 .. Natural (Chain.Length));
                           begin
                              for I in Chain.First_Index
                                         .. Chain.Last_Index - 1
                              loop
                                 Sibling_Names (Natural (I)) :=
                                   Chain.Element (I).all.Name;
                              end loop;
                              Sibling_Names (Natural (Chain.Length)) :=
                                Sibling.all.Name;
                              Add_Auto_Ref (Sibling_Names);
                           end;
                        end if;
                     end loop;
                  end;
               end if;

               --  Caller extras (deduped against the auto set).
               for Extra of Tool_Overrides.See_Also_Extras loop
                  if not Ref_Is_Duplicated
                          (Ref_Set, To_String (Extra.Name), Extra.Section)
                  then
                     Ref_Set.Append
                       (Ref_Entry'
                          (Name    => Extra.Name,
                           Section => Extra.Section));
                  end if;
               end loop;

               if Ref_Set.Length > 0 then
                  Sort_Refs (Ref_Set);
                  Append_Sh (B, Heading_Image (H_See_Also));
                  --  One .BR invocation with interleaved bold/roman
                  --  arguments carries the whole list (workbench
                  --  convention); Append_Br completes the trailing
                  --  " (S)" of the LAST ref, so that suffix stays out
                  --  of the joined text.
                  declare
                     Joined : Ada.Strings.Unbounded.Unbounded_String;
                  begin
                     for I in Ref_Vectors.Extended_Index range
                           Ref_Set.First_Index .. Ref_Set.Last_Index
                     loop
                        declare
                           Ref_It : constant Ref_Entry := Ref_Set.Element (I);
                        begin
                           if I > Ref_Set.First_Index then
                              Joined := Joined & ", ";
                           end if;
                           if I < Ref_Set.Last_Index then
                              Joined :=
                                Joined
                                & Escape_Line (To_String (Ref_It.Name))
                                & " (" & Decimal_Image (Ref_It.Section)
                                & ")";
                           else
                              --  Last ref: Append_Br adds " (S)".
                              Joined :=
                                Joined
                                & Escape_Line (To_String (Ref_It.Name));
                           end if;
                        end;
                     end loop;
                     Append_Br (B, To_String (Joined), Run_Section);
                  end;
               end if;
            end;
         end if;

         -------------------------------------------------------------------
         --  Page assembly complete (the trailing LF comes from Image).
         -------------------------------------------------------------------
         Pages_Report.Append
           (Page'(Filename  => File_Image,
                  Body_Text => To_Unbounded_String (Image (B))));
      end Render_Page;

      ---------------------------------------------------------------------
      --  Page walk (FUNC-MAN-004): one page per NON-HIDDEN command,
      --  level-order with registration order inside each layer; hidden
      --  subtrees are pruned (clap_mangen precedent: no pages beneath a
      --  hidden command, hence no dangling references).
      ---------------------------------------------------------------------

      procedure Render_Level (Layer : Command_Ptr_Vectors.Vector) is
         Next_Layer : Command_Ptr_Vectors.Vector;
      begin
         for Node of Layer loop
            declare
               Chain : constant Command_Ptr_Vectors.Vector :=
                 Chain_Of (Document, Node);
            begin
               if Chain.Length = 0 then
                  Fail_With
                    ("model invariant broken: page node unreachable from"
                     & " the document root",
                     To_String (Node.all.Name));
                  return;
               end if;
               if not Node.all.Hidden then
                  Render_Page (Chain, Tool_Options.Section, Tool_Options);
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
         if not Fail and then Next_Layer.Length > 0 then
            Render_Level (Next_Layer);
         end if;
      end Render_Level;

   begin
      if Document.Root = null then
         Fail_With ("the dump document carries no command tree", "$");
      end if;
      if Fail then
         return Render_Results.Failure (Fail_Rec);
      end if;

      declare
         First_Layer : Command_Ptr_Vectors.Vector;
      begin
         First_Layer.Append (Document.Root);
         Render_Level (First_Layer);
      end;

      if Fail then
         return Render_Results.Failure (Fail_Rec);
      end if;
      return Render_Results.Ok (Pages_Report);
   end Render_Tree;

end Aclida_Man.Renderer;
