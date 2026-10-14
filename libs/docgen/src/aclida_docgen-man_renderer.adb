-------------------------------------------------------------------------------
--  aclida_docgen - Man_Renderer: per-command man page assembly (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Model + Tool_Options -> page set (tech spec sections 1.1, 4.3, 4.6).
--  Pages assemble in the fixed section order of section 4.3 on top of the
--  Roff macro layer.  Model text is format-neutral decoded UTF-8; the man
--  render side re-encodes it to the golden roff form by applying
--  Roff_Escape.Protect_Output_Line at every model-text boundary, while the
--  fixed roff markup lines keep their own payloads (section 3.4 scope note).
--  Pages walk level-order (registration order inside each layer), one page
--  per non-hidden command (FUNC-MAN-004).  Determinism: registration/dump
--  order everywhere; the only sort is SEE ALSO's alphabetical list
--  (FUNC-MAN-015).

with Aclida_Docgen.Constraints;
with Aclida_Docgen.Filename;
with Ada.Containers;
with Ada.Containers.Vectors;
with Ada.Strings.Fixed;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Roff;
with Aclida_Docgen.Unicode;

package body Aclida_Docgen.Man_Renderer
  with SPARK_Mode => Off
is

   use Ada.Containers;
   use Ada.Strings.Unbounded;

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

   --  @relation(FUNC-MAN-024)
   function Heading_Image (Kind : Heading_Kind) return String
   is (case Kind is
         when H_Name              => "NAME",
         when H_Synopsis          => "SYNOPSIS",
         when H_Description       => "DESCRIPTION",
         when H_Options           => "OPTIONS",
         when H_Options_Inherited => "OPTIONS INHERITED FROM PARENT COMMANDS",
         when H_Arguments         => "ARGUMENTS",
         when H_Constraints       => "CONSTRAINTS",
         when H_Subcommands       => "SUBCOMMANDS",
         when H_Shortcuts         => "SHORTCUTS",
         when H_Environment       => "ENVIRONMENT",
         when H_Files             => "FILES",
         when H_Examples          => "EXAMPLES",
         when H_Exit_Status       => "EXIT STATUS",
         when H_Standards         => "STANDARDS",
         when H_History           => "HISTORY",
         when H_Notes             => "NOTES",
         when H_Bugs              => "BUGS",
         when H_Custom_Sections   => "",
         when H_Metadata          => "METADATA",
         when H_Authors           => "AUTHORS",
         when H_Copyright         => "COPYRIGHT",
         when H_See_Also          => "SEE ALSO");

   --  A .SH / .SS argument: protected (hyphens, backslashes, non-ASCII) and
   --  free of double quotes, which would end a quoted argument (a quote is
   --  spelled \(dq).
   function Safe_Heading (Text : String) return String is
      Protected_Text : constant String := Aclida_Docgen.Roff_Escape.Protect_Output_Line (Text);
      Result         : Ada.Strings.Unbounded.Unbounded_String;
   begin
      for C of Protected_Text loop
         if C = '"' then
            Ada.Strings.Unbounded.Append (Result, "\(dq");
         else
            Ada.Strings.Unbounded.Append (Result, C);
         end if;
      end loop;
      return Ada.Strings.Unbounded.To_String (Result);
   end Safe_Heading;

   --  @relation(REQ-MAN-017)
   function Custom_Heading_Image (Title : String) return String is
      Upper : String := Title;
   begin
      for C of Upper loop
         if C in 'a' .. 'z' then
            C := Character'Val (Character'Pos (C) - 32);
         elsif C = ASCII.LF or else C = ASCII.HT then
            C := ' ';
         end if;
      end loop;
      --  Upper-cased BEFORE the protection, so no escape is altered.
      return '"' & Safe_Heading (Upper) & '"';
   end Custom_Heading_Image;

   --  @relation(REQ-MAN-017)
   --  @relation(FUNC-MAN-009)
   function Effective_Section
     (Document : Aclida_Docgen.Model.Document; Tool_Options : Aclida_Docgen.Options.Tool_Options)
      return Aclida_Docgen.Options.Section_Number
   is (if Tool_Options.Section_Given
       then Tool_Options.Section
       elsif Document.Man.Section in Aclida_Docgen.Options.Section_Number
       then Document.Man.Section
       else Tool_Options.Section);

   --  "<name> <email>, <url>" with the declared members only (the email and
   --  the URL in angle brackets, the usual author-line form).
   function Contact_Line (Contact : Contact_Facts) return String is
      Line : Unbounded_String := Contact.Name;
   begin
      if Length (Contact.Email) > 0 then
         if Length (Line) > 0 then
            Append (Line, " ");
         end if;
         Append (Line, "<" & To_String (Contact.Email) & ">");
      end if;
      if Length (Contact.Url) > 0 then
         if Length (Line) > 0 then
            Append (Line, ", ");
         end if;
         Append (Line, "<" & To_String (Contact.Url) & ">");
      end if;
      return To_String (Line);
   end Contact_Line;

   --  "<name> (<identifier>), <url>" with the declared members only.
   function License_Line (License : License_Facts) return String
   is (To_String (License.Name)
       & (if Length (License.Identifier) > 0 then " (" & To_String (License.Identifier) & ")" else "")
       & (if Length (License.Url) > 0 then ", <" & To_String (License.Url) & ">" else ""));

   ---------------------------------------------------------------------------
   --  Small helpers
   ---------------------------------------------------------------------------

   --  Un-padded decimal image.
   function Decimal_Image (N : Natural) return String is
      Reversed : String (1 .. 10) := [others => '0'];
      Tmp      : Natural := N;
      Len      : Natural := 0;
      Result   : String (1 .. 10);
   begin
      loop
         Len := Len + 1;
         Reversed (Len) := Character'Val (Character'Pos ('0') + Tmp mod 10);
         Tmp := Tmp / 10;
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
         if I + 1 <= Text'Last and then Text (I) = '\' and then Text (I + 1) = '[' then
            --  Copy the escape head verbatim, then through its ']'.
            Result (O) := '\';
            Result (O + 1) := '[';
            O := O + 2;
            I := I + 2;
            while I <= Text'Last loop
               declare
                  Is_Close : constant Boolean := Text (I) = ']';
               begin
                  Result (O) := Text (I);
                  O := O + 1;
                  I := I + 1;
                  exit when Is_Close;
               end;
            end loop;
         else
            Result (O) := Text (I);
            if Text (I) in 'a' .. 'z' then
               Result (O) := Character'Val (Character'Pos (Text (I)) - 32);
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

   function Render_Man_Tree
     (Document : Aclida_Docgen.Model.Document; Tool_Options : Aclida_Docgen.Options.Tool_Options)
      return Aclida_Docgen.Renderer.Render_Results.Result
   is
      use Aclida_Docgen.Errors;
      use Aclida_Docgen.Options;
      use Aclida_Docgen.Roff;
      use Aclida_Docgen.Roff_Escape;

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
      --  Filename-collision table (page filename -> first producer).
      ---------------------------------------------------------------------

      type Collision_Entry is record
         Filename : Ada.Strings.Unbounded.Unbounded_String;
         Producer : Ada.Strings.Unbounded.Unbounded_String;
      end record;
      package Collision_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Collision_Entry);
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
         while Token'First + Dash_Count <= Token'Last and then Token (Token'First + Dash_Count) = '-' loop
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
               Len := Len + 2;
            end loop;
            Result (Len + 1 .. Len + Token'Length - Dash_Count) := Token (Token'First + Dash_Count .. Token'Last);
            Len := Len + Token'Length - Dash_Count;
            return Result (1 .. Len);
         end;
      end Escape_Leading_Dashes;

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

      --  Opens the .SS group of Name (and its description line) the first
      --  time Name is met in Emitted (first-encounter order).
      procedure Open_Category
        (B           : in out Buffer;
         Emitted     : in out String_Vectors.Vector;
         Name        : Ada.Strings.Unbounded.Unbounded_String;
         Description : Ada.Strings.Unbounded.Unbounded_String) is
      begin
         if not (for some C of Emitted => C = Name) then
            String_Vectors.Append (Emitted, Name);
            Append_Ss (B, Safe_Heading (To_String (Name)));
            if Length (Description) > 0 then
               Append_Text_Line (B, Protect_Output_Line (To_String (Description)));
            end if;
         end if;
      end Open_Category;

      function Seen_Category
        (Emitted : String_Vectors.Vector; Name : Ada.Strings.Unbounded.Unbounded_String) return Boolean
      is (for some C of Emitted => C = Name);

      --  True when an enumeration value carries a description or an alias:
      --  the values block replaces the Allowed token (REQ-MAN-013).
      function Has_Value_Details (Facts : Type_Facts) return Boolean
      is (for some V of Facts.Values => Length (V.Description) > 0 or else not String_Vectors.Is_Empty (V.Aliases));

      --  The values block of REQ-MAN-013 after an entry body: ".RS 4",
      --  "Allowed:", per value a .TP entry (the value spelling in bold, never
      --  the Ada image; the description, then "(aliases: a, b)"), ".RE".
      --  @relation(REQ-MAN-013)
      procedure Emit_Values_Block (B : in out Buffer; Facts : Type_Facts) is
      begin
         Append_Indent_Begin (B, "4");
         Append_Text_Line (B, "Allowed:");
         for V of Facts.Values loop
            Append_Tp (B);
            Append_Text_Line (B, "\fB" & Protect_Output_Line (To_String (V.Value)) & "\fR");
            declare
               Detail : Ada.Strings.Unbounded.Unbounded_String := V.Description;
               First  : Boolean := True;
            begin
               if not String_Vectors.Is_Empty (V.Aliases) then
                  if Length (Detail) > 0 then
                     Append (Detail, " ");
                  end if;
                  Append (Detail, "(aliases: ");
                  for Alias of V.Aliases loop
                     if not First then
                        Append (Detail, ", ");
                     end if;
                     Append (Detail, Alias);
                     First := False;
                  end loop;
                  Append (Detail, ")");
               end if;
               if Length (Detail) > 0 then
                  Append_Paragraphs (B, Protect_Output_Line (To_String (Detail)));
               end if;
            end;
         end loop;
         Append_Indent_End (B);
      end Emit_Values_Block;

      --  The first value of a default list ("" when none).
      function First_Of (Values : String_Vectors.Vector) return Ada.Strings.Unbounded.Unbounded_String
      is (if String_Vectors.Is_Empty (Values)
          then Ada.Strings.Unbounded.Null_Unbounded_String
          else Values.First_Element);

      --  Description led by a deprecation message and followed by the
      --  annotation Tail (single-space joined, no leading blank when the
      --  description is empty).
      function Entry_Body
        (Description : Ada.Strings.Unbounded.Unbounded_String;
         Deprecation : Ada.Strings.Unbounded.Unbounded_String;
         Tail        : Ada.Strings.Unbounded.Unbounded_String) return String
      is
         Text : Ada.Strings.Unbounded.Unbounded_String := Description;
      begin
         if Length (Deprecation) > 0 then
            Text :=
              To_Unbounded_String ("(DEPRECATED: " & To_String (Deprecation) & ")")
              & (if Length (Description) > 0 then " " & Description else Null_Unbounded_String);
         end if;
         if Length (Tail) > 0 then
            if Length (Text) > 0 then
               Append (Text, " ");
            end if;
            Append (Text, Tail);
         end if;
         return To_String (Text);
      end Entry_Body;

      --  @relation(REQ-MAN-009) (entry head/tail conventions)
      procedure Emit_Option_Entry (B : in out Buffer; O : Option_Node) is
         Head : Ada.Strings.Unbounded.Unbounded_String;
      begin
         Append_Tp (B);
         Head := To_Unbounded_String ("\fB");
         --  2026-09-25 amendment (REQ-MAN-009 follow-up): the help
         --  pipeline's head order is the FIRST short alias, then the
         --  long name, then any remaining aliases.
         declare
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
                  if not Short_Found and then A'Length >= 2 and then A (A'First) = '-' and then A (A'First + 1) /= '-'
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

         if O.Has_Value and then O.Value_Optional then
            --  Optional value (REQ-MAN-010 AC-2): bracketed, glued to the
            --  last spelling, the "..." inside the brackets.
            Head := Head & "[=\fI<" & To_String (Option_Value_Placeholder (O)) & ">\fR";
            if O.Value_Max > 1 or else O.Occurrences = Policy_Repeatable then
               Head := Head & "...";
            end if;
            Head := Head & "]";
         elsif O.Has_Value then
            Head := Head & " \fI<" & To_String (Option_Value_Placeholder (O)) & ">\fR";
            --  One ASCII "..." for a variadic holder OR a repeatable
            --  option (2026-09-28 amendment, ADR-0029: the help's single
            --  "<X...>" form).
            if O.Value_Max > 1 or else O.Occurrences = Policy_Repeatable then
               Head := Head & "...";
            end if;
         end if;
         Append_B (B, To_String (Head));

         declare
            Annotations : Ada.Strings.Unbounded.Unbounded_String;
         begin
            --  Arity token "(optional[, multiple values][, repeatable])";
            --  a required option drops "optional", and so does a flag, which
            --  is never required (REQ-MAN-009, KI-020).
            declare
               Arity_Tokens : Ada.Strings.Unbounded.Unbounded_String;
               procedure Add_Arity_Token (Token : String) is
               begin
                  if Length (Arity_Tokens) > 0 then
                     Arity_Tokens := Arity_Tokens & ", ";
                  end if;
                  Arity_Tokens := Arity_Tokens & Token;
               end Add_Arity_Token;
            begin
               if O.Has_Value and then not O.Required then
                  Add_Arity_Token ("optional");
               end if;
               if O.Value_Max > 1 then
                  Add_Arity_Token ("multiple values");
               end if;
               if O.Occurrences = Policy_Repeatable then
                  Add_Arity_Token ("repeatable");
               end if;
               if Length (Arity_Tokens) > 0 then
                  Annotations := "(" & Arity_Tokens & ")";
               end if;
            end;
            --  Delimiters right after the arity token (REQ-MAN-010 AC-3)
            if Length (O.Delimiters) > 0 then
               Annotations := Annotations & " " & Delimiter_Annotation (To_String (O.Delimiters));
            end if;
            --  The declared default(s), every value joined by ", " (the
            --  help's text, FUNC-HELP-007), else the display-only hint
            --  (AC-1)
            declare
               Default_Image : constant String :=
                 To_String (Default_Text (O.Default_Value, O.Default_Values, O.Default_Hint));
            begin
               if Default_Image'Length > 0 then
                  Annotations := Annotations & " [default: " & Default_Image & "]";
               end if;
            end;
            --  The Allowed text, unless the values block states the
            --  values (REQ-MAN-013), then the case-insensitivity token
            if O.Has_Allowed and then not Has_Value_Details (O.Value_Type) then
               Annotations := Annotations & " Allowed: " & To_String (O.Allowed_Text);
            end if;
            if O.Value_Type.Case_Insensitive then
               Annotations := Annotations & " (case-insensitive)";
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
            Append_Paragraphs
              (B,
               Protect_Output_Line
                 (Entry_Body
                    (O.Description,
                     O.Deprecation_Message,
                     To_Unbounded_String (Ada.Strings.Fixed.Trim (To_String (Annotations), Ada.Strings.Left)))));
            if Has_Value_Details (O.Value_Type) then
               Emit_Values_Block (B, O.Value_Type);
            end if;
         end;
      end Emit_Option_Entry;

      --  A positional entry (REQ-MAN-014): the italic placeholder head; the
      --  body is "(DEPRECATED: msg) " + the description + the tail in the
      --  canonical order — (required), (kind: K), [default: x], Allowed: or
      --  the values block, (case-insensitive), [env: E[, sensitive]] or
      --  [sensitive value], (deprecated) — as the options (one annotation
      --  routine in the help).
      --  @relation(REQ-MAN-013) @relation(REQ-MAN-014)
      procedure Emit_Argument_Entry (B : in out Buffer; Arg_It : Argument_Node) is
         Tail : Ada.Strings.Unbounded.Unbounded_String;

         procedure Add (Token : String) is
         begin
            if Length (Tail) > 0 then
               Append (Tail, " ");
            end if;
            Append (Tail, Token);
         end Add;

         Default_Image : constant String :=
           To_String (Default_Text (First_Of (Arg_It.Default_Values), Arg_It.Default_Values, Arg_It.Default_Hint));
      begin
         Append_Tp (B);
         Append_Text_Line (B, "\fI" & Protect_Output_Line (To_String (Argument_Placeholder (Arg_It))) & "\fR");
         if Arg_It.Required or else Arg_It.Arity_Min > 0 then
            Add ("(required)");
         end if;
         if Arg_It.Has_Kind then
            Add ("(kind: " & To_String (Arg_It.Kind) & ")");
         end if;
         if Default_Image'Length > 0 then
            Add ("[default: " & Default_Image & "]");
         end if;
         if Length (Arg_It.Allowed_Text) > 0 and then not Has_Value_Details (Arg_It.Value_Type) then
            Add ("Allowed: " & To_String (Arg_It.Allowed_Text));
         end if;
         if Arg_It.Value_Type.Case_Insensitive then
            Add ("(case-insensitive)");
         end if;
         if Arg_It.Has_Env then
            Add ("[env: " & To_String (Arg_It.Env_Name) & (if Arg_It.Sensitive then ", sensitive" else "") & "]");
         elsif Arg_It.Sensitive then
            Add ("[sensitive value]");
         end if;
         if Arg_It.Deprecated and then Length (Arg_It.Deprecation_Message) = 0 then
            Add ("(deprecated)");
         end if;
         Append_Paragraphs (B, Protect_Output_Line (Entry_Body (Arg_It.Description, Arg_It.Deprecation_Message, Tail)));
         if Has_Value_Details (Arg_It.Value_Type) then
            Emit_Values_Block (B, Arg_It.Value_Type);
         end if;
      end Emit_Argument_Entry;

      --  The body of a standalone environment entry (REQ-MAN-014): the
      --  description, then (required), (kind: K), [default: x], Allowed: or
      --  the values block, (case-insensitive), [sensitive value], the
      --  sentence "Empty values allowed." and, for a presence-mode variable,
      --  the presence sentence.
      --  @relation(REQ-MAN-013) @relation(REQ-MAN-014)
      procedure Emit_Standalone_Body (B : in out Buffer; Standalone : Environment_Node) is
         Tail : Ada.Strings.Unbounded.Unbounded_String;

         procedure Add (Token : String) is
         begin
            if Length (Tail) > 0 then
               Append (Tail, " ");
            end if;
            Append (Tail, Token);
         end Add;

         Default_Image : constant String :=
           To_String (Default_Text (Standalone.Default, Standalone.Default_Values, Standalone.Default_Hint));
      begin
         if Standalone.Required then
            Add ("(required)");
         end if;
         if Standalone.Value_Type.Has_Type and then Length (Standalone.Value_Type.Kind) > 0 then
            Add ("(kind: " & To_String (Standalone.Value_Type.Kind) & ")");
         end if;
         if Default_Image'Length > 0 then
            Add ("[default: " & Default_Image & "]");
         end if;
         if Length (Standalone.Allowed) > 0 and then not Has_Value_Details (Standalone.Value_Type) then
            Add ("Allowed: " & To_String (Standalone.Allowed));
         end if;
         if Standalone.Value_Type.Case_Insensitive then
            Add ("(case-insensitive)");
         end if;
         if Standalone.Sensitive then
            Add ("[sensitive value]");
         end if;
         if Standalone.Allow_Empty then
            Add ("Empty values allowed.");
         end if;
         if To_String (Standalone.Value_Type.Kind) = "boolean_presence" then
            Add
              ("Presence-mode: setting the variable, whatever its value, means "
               & (if Standalone.Value_Type.Presence_Means then "true" else "false")
               & ".");
         end if;
         declare
            Text : constant String := Entry_Body (Standalone.Description, Null_Unbounded_String, Tail);
         begin
            if Text'Length > 0 then
               Append_Paragraphs (B, Protect_Output_Line (Text));
            end if;
         end;
         if Has_Value_Details (Standalone.Value_Type) then
            Emit_Values_Block (B, Standalone.Value_Type);
         end if;
      end Emit_Standalone_Body;

      --  One constraint bullet (REQ-MAN-012): "[<id>: ]<sentence>[ (warning)]"
      --  with the argument references in bold and the literal values in
      --  italic, then the custom message as a "Reported as" line of the
      --  same bullet.
      --  @relation(REQ-MAN-012)
      procedure Emit_Constraint (B : in out Buffer; Item : Constraint_Node) is
         Line : Ada.Strings.Unbounded.Unbounded_String;
      begin
         if Length (Item.Id) > 0 then
            Append (Line, "\fB" & Protect_Inline (To_String (Item.Id)) & "\fR: ");
         end if;
         for Sentence_Part of Aclida_Docgen.Constraints.Describe (Item) loop
            declare
               Image : constant String := Protect_Inline (To_String (Sentence_Part.Text));
            begin
               case Sentence_Part.Kind is
                  when Aclida_Docgen.Constraints.Text_Part      =>
                     Append (Line, Image);

                  when Aclida_Docgen.Constraints.Reference_Part =>
                     Append (Line, "\fB" & Image & "\fR");

                  when Aclida_Docgen.Constraints.Literal_Part   =>
                     Append (Line, "\fI" & Image & "\fR");
               end case;
            end;
         end loop;
         case Item.Severity is
            when Aclida_Docgen.Model.Severity_Warning =>
               Append (Line, " (warning)");

            when Aclida_Docgen.Model.Severity_Error   =>
               null;

            when Aclida_Docgen.Model.Severity_Fatal   =>
               Append (Line, " (fatal)");
         end case;
         Append_Ip_Bullet (B);
         Append_Text_Line (B, To_String (Line));
         if Length (Item.Message) > 0 then
            Append_Break (B);
            Append_Text_Line (B, "Reported as: " & Protect_Inline (To_String (Item.Message)));
         end if;
      end Emit_Constraint;

      --  The value-precedence sentence of the root DESCRIPTION (REQ-MAN-015);
      --  Providers is not empty.
      --  @relation(REQ-MAN-015)
      function Value_Precedence_Sentence (Providers : String_Vectors.Vector) return String is
         Joined : Ada.Strings.Unbounded.Unbounded_String;
         First  : Boolean := True;
      begin
         for Provider of Providers loop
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

      ---------------------------------------------------------------------
      --  Inherited-option derivation (FUNC-MAN-026): chain walk
      --  nearest-ancestor-first, name-dedup nearest wins, own names
      --  dropped, non-inheritable options skipped (REQ-IRJSON-017).  Also
      --  builds the ENVIRONMENT effective set.
      ---------------------------------------------------------------------

      --  @relation(FUNC-MAN-026)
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
      --  SEE ALSO refs (FUNC-MAN-019): single comma-joined .BR line,
      --  alphabetically sorted by name with a stable section tiebreak.
      ---------------------------------------------------------------------

      --  Has_Section is False for a dump entry without a section (section 0)
      --  or one the page-reference parser rejects: a bare name (REQ-MAN-017).
      type Ref_Entry is record
         Name        : Ada.Strings.Unbounded.Unbounded_String;
         Section     : Section_Number := Default_Section;
         Has_Section : Boolean := True;
      end record;
      package Ref_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Ref_Entry);

      function Ref_Is_Duplicated
        (Ref_Set : Ref_Vectors.Vector; Ref_Name : String; Ref_Sect : Section_Number; Has_Section : Boolean := True)
         return Boolean
      is
         Known : Boolean := False;
      begin
         for Existing of Ref_Set loop
            if To_String (Existing.Name) = Ref_Name
              and then Existing.Has_Section = Has_Section
              and then (not Has_Section or else Existing.Section = Ref_Sect)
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
         for I in Ref_Vectors.Extended_Index range Ref_Set.First_Index + 1 .. Ref_Set.Last_Index loop
            T := Ref_Set.Element (I);
            J := I;
            while J > Ref_Set.First_Index loop
               declare
                  Prev : constant Ref_Entry := Ref_Set.Element (J - 1);
                  Swap : Boolean := False;
               begin
                  if To_String (Prev.Name) > To_String (T.Name) then
                     Swap := True;
                  elsif To_String (Prev.Name) = To_String (T.Name)
                    and then (if Prev.Has_Section = T.Has_Section
                              then Prev.Has_Section and then Prev.Section > T.Section
                              else Prev.Has_Section)
                  then
                     --  Same name: a bare entry first, then by section.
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
         Tool_Overrides : Aclida_Docgen.Options.Tool_Options)
      is
         Node         : constant Command_Ptr := Chain.Element (Chain.Last_Index);
         Is_Root_Page : constant Boolean := Chain.Length = 1;

         Name_Chain : Filename.Name_List (1 .. Natural (Chain.Length));

         Token_Image : Ada.Strings.Unbounded.Unbounded_String;
         File_Image  : Ada.Strings.Unbounded.Unbounded_String;

         B : Buffer;

      begin
         for I in Chain.First_Index .. Chain.Last_Index loop
            Name_Chain (Natural (I)) := Chain.Element (I).all.Name;
         end loop;
         Token_Image := To_Unbounded_String (Filename.Page_Name (Name_Chain, Separator_Img));
         File_Image := To_Unbounded_String (Filename.Page_Filename (Name_Chain, Separator_Img, Run_Section));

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
                 ("output filename collision: two distinct commands derive" & " the same page file",
                  To_String (File_Image));
               return;
            end if;
            Collisions.Append (Collision_Entry'(Filename => File_Image, Producer => Token_Image));
         end;

         -------------------------------------------------------------------
         --  Banner + .TH (FUNC-MAN-012 five fields, section 4.5).  Each
         --  field: the aclida-doc option, else the dump's x-aclida-man
         --  member, else the derived default (REQ-MAN-017, ADR-0035).
         --  @relation(REQ-MAN-017)
         -------------------------------------------------------------------
         Append_Banner (B);
         declare
            Title_Image : constant String :=
              (if Is_Root_Page and then Length (Tool_Overrides.Title_Override) > 0
               then To_String (Tool_Overrides.Title_Override)
               elsif Is_Root_Page and then Length (Document.Man.Title) > 0
               then To_String (Document.Man.Title)
               elsif Is_Root_Page
               then Upper_Protected_Token (To_String (Node.all.Name))
               else Upper_Protected_Token (To_String (Token_Image)));

            Source_Image : constant String :=
              (if Length (Tool_Overrides.Source_Override) > 0
               then To_String (Tool_Overrides.Source_Override)
               elsif Length (Document.Man.Source) > 0
               then To_String (Document.Man.Source)
               elsif Length (Document.Title) > 0 and then Length (Document.Version) > 0
               then To_String (Document.Title) & " " & To_String (Document.Version)
               else To_String (Document.Title));

            Manual_Image : constant String :=
              (if Length (Tool_Overrides.Manual_Override) > 0
               then To_String (Tool_Overrides.Manual_Override)
               elsif Length (Document.Man.Manual) > 0
               then To_String (Document.Man.Manual)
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
         --  @relation(FUNC-MAN-005)
         -------------------------------------------------------------------
         declare
            Name_Description : constant String :=
              (if Length (Node.all.Description) > 0
               then First_Line_Of (To_String (Node.all.Description))
               else (if Is_Root_Page then First_Line_Of (To_String (Document.Title)) else ""));
         begin
            if Name_Description'Length = 0 then
               Fail_With
                 ("the NAME line would be empty (no description and no" & " info.title fallback)",
                  To_String (Token_Image));
               return;
            end if;
            Append_Sh (B, Heading_Image (H_Name));
            Append_Text_Line (B, Protect_Output_Line (To_String (Token_Image) & " - " & Name_Description));
         end;

         -------------------------------------------------------------------
         --  SYNOPSIS (FUNC-MAN-006).
         -------------------------------------------------------------------
         declare
            Any_Visible_Own_Option : constant Boolean :=
              (for some Option_It of Node.all.Options => not Option_It.Hidden);
            Any_Visible_Child      : constant Boolean := Model.Visible_Subcommands (Node).Length > 0;

            Synopsis : Ada.Strings.Unbounded.Unbounded_String :=
              To_Unbounded_String (Protect_Output_Line (To_String (Token_Image)));
         begin
            if Any_Visible_Child then
               Synopsis := Synopsis & " [\fICOMMAND\fR]";
            end if;
            if Any_Visible_Own_Option and then not Node.all.Mode_Is_Direct then
               Synopsis := Synopsis & " [\fIOPTIONS\fR]";
            end if;
            for Arg_It of Node.all.Arguments loop
               if not Arg_It.Hidden then
                  declare
                     Placeholder : constant String := Protect_Output_Line (To_String (Argument_Placeholder (Arg_It)));
                  begin
                     if Arg_It.Required or else Arg_It.Arity_Min > 0 then
                        Synopsis := Synopsis & " \fI" & Placeholder & "\fR";
                     else
                        Synopsis := Synopsis & " [\fI" & Placeholder & "\fR]";
                     end if;
                     if Arg_It.Arity_Max > 1 then
                        Synopsis := Synopsis & "...";
                     end if;
                  end;
               end if;
            end loop;
            Append_Sh (B, Heading_Image (H_Synopsis));
            Append_Text_Line (B, To_String (Synopsis));
         end;

         -------------------------------------------------------------------
         --  DESCRIPTION (FUNC-MAN-007).
         -------------------------------------------------------------------
         declare
            --  info.description (ADR-0035) is the root long description:
            --  a fallback of the root page, never a second paragraph.
            Description_Source : constant String :=
              (if Length (Node.all.Long_Description) > 0
               then To_String (Node.all.Long_Description)
               elsif Is_Root_Page and then Length (Document.Description) > 0
               then To_String (Document.Description)
               else To_String (Node.all.Description));
            Marker             : constant String :=
              (if Length (Node.all.Deprecation_Message) > 0
               then "Deprecated: " & To_String (Node.all.Deprecation_Message)
               elsif Node.all.Deprecated
               then "[deprecated]"
               else "");
            Base_Text          : constant String :=
              Description_Source
              & (if Description_Source'Length > 0 and then Marker'Length > 0 then NL & NL else "")
              & Marker;
            --  REQ-MAN-015: the root page ends with the value precedence
            --  when providers are registered (none: no sentence).
            Precedence         : constant String :=
              (if Is_Root_Page and then not String_Vectors.Is_Empty (Document.Value_Providers)
               then Value_Precedence_Sentence (Document.Value_Providers)
               else "");
            Composed           : constant String :=
              Base_Text & (if Base_Text'Length > 0 and then Precedence'Length > 0 then NL & NL else "") & Precedence;
         begin
            Append_Sh (B, Heading_Image (H_Description));
            Append_Paragraphs (B, Protect_Output_Line (Composed));
         end;

         -------------------------------------------------------------------
         --  OPTIONS (FUNC-MAN-008).
         -------------------------------------------------------------------
         declare
            Have_Option : constant Boolean := (for some Option_It of Node.all.Options => not Option_It.Hidden);
         begin
            if Have_Option then
               Append_Sh (B, Heading_Image (H_Options));
               declare
                  Emitted_Categories : String_Vectors.Vector;
               begin
                  for Opt of Node.all.Options loop
                     if not Opt.Hidden and then Length (Opt.Category_Name) = 0 then
                        Emit_Option_Entry (B, Opt);
                     end if;
                  end loop;
                  --  Then each category group in first-encounter order, all
                  --  its options together (dump order inside the group)
                  for Opt of Node.all.Options loop
                     if not Opt.Hidden
                       and then Length (Opt.Category_Name) > 0
                       and then not Seen_Category (Emitted_Categories, Opt.Category_Name)
                     then
                        Open_Category (B, Emitted_Categories, Opt.Category_Name, Opt.Category_Description);
                        for Grouped of Node.all.Options loop
                           if not Grouped.Hidden and then Grouped.Category_Name = Opt.Category_Name then
                              Emit_Option_Entry (B, Grouped);
                           end if;
                        end loop;
                     end if;
                  end loop;
               end;
            end if;
         end;

         -------------------------------------------------------------------
         --  OPTIONS INHERITED FROM PARENT COMMANDS (FUNC-MAN-026).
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
            Have_Argument : constant Boolean := (for some Arg_It of Node.all.Arguments => not Arg_It.Hidden);
         begin
            if Have_Argument then
               Append_Sh (B, Heading_Image (H_Arguments));
               --  Ungrouped positionals first, then each category group in
               --  first-encounter order (REQ-MAN-014)
               for Arg_It of Node.all.Arguments loop
                  if not Arg_It.Hidden and then Length (Arg_It.Category_Name) = 0 then
                     Emit_Argument_Entry (B, Arg_It);
                  end if;
               end loop;
               declare
                  Emitted_Categories : String_Vectors.Vector;
               begin
                  for Arg_It of Node.all.Arguments loop
                     if not Arg_It.Hidden
                       and then Length (Arg_It.Category_Name) > 0
                       and then not Seen_Category (Emitted_Categories, Arg_It.Category_Name)
                     then
                        Open_Category (B, Emitted_Categories, Arg_It.Category_Name, Arg_It.Category_Description);
                        for Grouped of Node.all.Arguments loop
                           if not Grouped.Hidden and then Grouped.Category_Name = Arg_It.Category_Name then
                              Emit_Argument_Entry (B, Grouped);
                           end if;
                        end loop;
                     end if;
                  end loop;
               end;
            end if;
         end;

         -------------------------------------------------------------------
         --  CONSTRAINTS (REQ-MAN-012): the constraints in scope on this
         --  page's command (inheritable ones of the ancestors, root first,
         --  then its own; none that names a hidden entity, ADR-0034), one
         --  bullet each.
         --  @relation(REQ-MAN-012)
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Constraints) then
            declare
               Items : constant Model.Constraint_Vectors.Vector :=
                 Aclida_Docgen.Constraints.Page_Constraints (Document, Chain);
            begin
               if not Items.Is_Empty then
                  Append_Sh (B, Heading_Image (H_Constraints));
                  for Item of Items loop
                     Emit_Constraint (B, Item);
                  end loop;
               end if;
            end;
         end if;

         -------------------------------------------------------------------
         --  SUBCOMMANDS (FUNC-MAN-010 gate layout).
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Subcommands) then
            declare
               Children : constant Command_Ptr_Vectors.Vector := Model.Visible_Subcommands (Node);
            begin
               if Children.Length > 0 then
                  Append_Sh (B, Heading_Image (H_Subcommands));
                  for Child of Children loop
                     declare
                        Child_Names : Filename.Name_List (1 .. Natural (Chain.Length) + 1);
                        Child_Token : Ada.Strings.Unbounded.Unbounded_String;
                     begin
                        for I in Chain.First_Index .. Chain.Last_Index loop
                           Child_Names (Natural (I)) := Chain.Element (I).all.Name;
                        end loop;
                        Child_Names (Natural (Chain.Length) + 1) := Child.all.Name;
                        Child_Token := To_Unbounded_String (Filename.Page_Name (Child_Names, Separator_Img));

                        Append_Tp (B);
                        Append_Br (B, Protect_Output_Line (To_String (Child_Token)), Run_Section);
                        if Length (Child.all.Description) > 0 then
                           Append_Text_Line (B, Protect_Output_Line (To_String (Child.all.Description)));
                        end if;
                        if Natural (String_Vectors.Length (Child.all.Aliases)) > 0 then
                           declare
                              Alias_Line  : Ada.Strings.Unbounded.Unbounded_String := To_Unbounded_String ("Aliases: ");
                              First_Alias : Boolean := True;
                           begin
                              for Alias of Child.all.Aliases loop
                                 if not First_Alias then
                                    Alias_Line := Alias_Line & ", ";
                                 end if;
                                 Alias_Line := Alias_Line & To_String (Alias);
                                 First_Alias := False;
                              end loop;
                              Append_Text_Line (B, Protect_Output_Line (To_String (Alias_Line)));
                           end;
                        end if;
                     end;
                  end loop;
               end if;
            end;
         end if;

         -------------------------------------------------------------------
         --  SHORTCUTS (REQ-MAN-015, root page only): the provider chain,
         --  then per provider with entries a ".SS" group and one entry per
         --  alias; a provider without entries (dynamic) is only named.
         --  @relation(REQ-MAN-015)
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Shortcuts)
           and then Is_Root_Page
           and then not Shortcut_Provider_Vectors.Is_Empty (Document.Shortcut_Providers)
         then
            Append_Sh (B, Heading_Image (H_Shortcuts));
            declare
               Chain_Image : Ada.Strings.Unbounded.Unbounded_String;
               First_Name  : Boolean := True;
            begin
               for Provider of Document.Shortcut_Providers loop
                  if not First_Name then
                     Append (Chain_Image, ", ");
                  end if;
                  Append (Chain_Image, Provider.Name);
                  First_Name := False;
               end loop;
               Append_Text_Line
                 (B, "Shortcut providers, consulted in this order: " & Protect_Inline (To_String (Chain_Image)) & ".");
            end;
            for Provider of Document.Shortcut_Providers loop
               if not Shortcut_Entry_Vectors.Is_Empty (Provider.Entries) then
                  Append_Ss (B, Safe_Heading ("Provider " & To_String (Provider.Name)));
                  for Shortcut of Provider.Entries loop
                     declare
                        Expansion : Ada.Strings.Unbounded.Unbounded_String := Document.Root.all.Name;
                     begin
                        for Token of Shortcut.Expansion loop
                           Append (Expansion, " ");
                           Append (Expansion, Token);
                        end loop;
                        Append_Tp (B);
                        Append_Text_Line (B, "\fB" & Protect_Inline (To_String (Shortcut.Alias)) & "\fR");
                        Append_Text_Line (B, "Expands to " & Protect_Inline (To_String (Expansion)) & ".");
                     end;
                  end loop;
               end if;
            end loop;
         end if;

         -------------------------------------------------------------------
         --  ENVIRONMENT (FUNC-MAN-016 + REQ-MAN-007 + REQ-MAN-009 +
         --  REQ-MAN-014): the standalone entities in scope first
         --  (FUNC-ENV-014: the inheritable ones of each ancestor, root
         --  first, then the page's own ones), then the own option-bound
         --  rows, the own positional-bound rows, the inherited option-bound
         --  rows and the uncovered env names — the Markdown order.  One
         --  entry per variable name (first wins); the heading opens with
         --  the first entry.  A categorised standalone entry takes its name
         --  at its place in that order but is DISPLAYED last, in a ".SS"
         --  group per category (a group would swallow the rows after it).
         --  @relation(FUNC-MAN-016) @relation(REQ-MAN-009) @relation(REQ-MAN-014)
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Environment) then
            declare
               Emitted_Names    : String_Vectors.Vector;
               Have_Environment : Boolean := False;
               Deferred         : Environment_Vectors.Vector;

               procedure Ensure_Heading is
               begin
                  if not Have_Environment then
                     Append_Sh (B, Heading_Image (H_Environment));
                     Have_Environment := True;
                  end if;
               end Ensure_Heading;

               function Name_Taken (Env_Name : String) return Boolean
               is (for some Emitted of Emitted_Names => To_String (Emitted) = Env_Name);

               --  The .TP + bold name of an entry.
               procedure Emit_Env_Head (Env_Name : String) is
               begin
                  Ensure_Heading;
                  Append_Tp (B);
                  Append_Text_Line (B, "\fB" & Protect_Output_Line (Env_Name) & "\fR");
               end Emit_Env_Head;

               --  Opens the entry of Env_Name (heading on the first one,
               --  .TP + bold name); False when the name is already listed.
               function Begin_Env_Entry (Env_Name : String) return Boolean is
               begin
                  if Name_Taken (Env_Name) then
                     return False;
                  end if;
                  String_Vectors.Append (Emitted_Names, To_Unbounded_String (Env_Name));
                  Emit_Env_Head (Env_Name);
                  return True;
               end Begin_Env_Entry;

               --  A bound row: Bound_Head is the already protected spelling
               --  of the option or positional; "" for a roll-up name.
               procedure Emit_Env_Entry (Env_Name : String; Bound_Head : String; Allow_Empty : Boolean) is
               begin
                  if not Begin_Env_Entry (Env_Name) then
                     return;
                  end if;
                  if Bound_Head'Length > 0 then
                     Append_Text_Line (B, "Read as the fallback value for " & Bound_Head & ".");
                  end if;
                  if Allow_Empty then
                     Append_Text_Line (B, " Empty values allowed.");
                  end if;
               end Emit_Env_Entry;

               function Option_Head (Opt : Option_Node) return String
               is ("\fB" & Protect_Output_Line (To_String (Opt.Name)) & "\fR");
            begin
               --  @relation(FUNC-ENV-014)
               for Level in Chain.First_Index .. Chain.Last_Index loop
                  for Standalone of Chain.Element (Level).all.Environments loop
                     if not Standalone.Hidden
                       and then (Level = Chain.Last_Index or else Standalone.Inheritable)
                       and then not Name_Taken (To_String (Standalone.Name))
                     then
                        if Length (Standalone.Category_Name) > 0 then
                           String_Vectors.Append (Emitted_Names, Standalone.Name);
                           Deferred.Append (Standalone);
                        elsif Begin_Env_Entry (To_String (Standalone.Name)) then
                           Emit_Standalone_Body (B, Standalone);
                        end if;
                     end if;
                  end loop;
               end loop;
               for Opt of Node.all.Options loop
                  if not Opt.Hidden and then Opt.Has_Env then
                     Emit_Env_Entry (To_String (Opt.Env_Name), Option_Head (Opt), Opt.Env_Allow_Empty);
                  end if;
               end loop;
               for Arg_It of Node.all.Arguments loop
                  if not Arg_It.Hidden and then Arg_It.Has_Env then
                     Emit_Env_Entry
                       (To_String (Arg_It.Env_Name),
                        "\fI" & Protect_Output_Line (To_String (Argument_Placeholder (Arg_It))) & "\fR",
                        False);
                  end if;
               end loop;
               declare
                  Inherited_Env : Option_Vectors.Vector;
               begin
                  Collect_Ancestor_Options (Chain, Node, Inherited_Env);
                  for Opt of Inherited_Env loop
                     if Opt.Has_Env then
                        Emit_Env_Entry (To_String (Opt.Env_Name), Option_Head (Opt), Opt.Env_Allow_Empty);
                     end if;
                  end loop;
               end;
               for Rollup_Name of Node.all.Env_Names loop
                  Emit_Env_Entry (To_String (Rollup_Name), "", False);
               end loop;
               --  The categorised standalone entries, one group per category
               declare
                  Emitted_Categories : String_Vectors.Vector;
               begin
                  for Standalone of Deferred loop
                     if not Seen_Category (Emitted_Categories, Standalone.Category_Name) then
                        Ensure_Heading;
                        Open_Category
                          (B, Emitted_Categories, Standalone.Category_Name, Standalone.Category_Description);
                        for Grouped of Deferred loop
                           if Grouped.Category_Name = Standalone.Category_Name then
                              Emit_Env_Head (To_String (Grouped.Name));
                              Emit_Standalone_Body (B, Grouped);
                           end if;
                        end loop;
                     end if;
                  end loop;
               end;
            end;
         end if;

         -------------------------------------------------------------------
         --  FILES (REQ-MAN-017): one .TP per file, registration order; the
         --  path in italic (man-pages(7) convention for file names), the
         --  description as the body.
         --  @relation(REQ-MAN-017)
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Files) and then not File_Vectors.Is_Empty (Node.all.Files) then
            Append_Sh (B, Heading_Image (H_Files));
            for File of Node.all.Files loop
               Append_Tp (B);
               Append_Text_Line (B, "\fI" & Protect_Output_Line (To_String (File.Path)) & "\fR");
               if Length (File.Description) > 0 then
                  Append_Paragraphs (B, Protect_Output_Line (To_String (File.Description)));
               end if;
            end loop;
         end if;

         -------------------------------------------------------------------
         --  EXAMPLES (FUNC-MAN-017 + REQ-IRJSON-016): each command line in
         --  bold on its own text line (never a macro argument, so quotes
         --  stay literal), then its caption.
         --  @relation(FUNC-MAN-017)
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Examples) and then Example_Vectors.Length (Node.all.Examples) > 0
         then
            Append_Sh (B, Heading_Image (H_Examples));
            for Example of Node.all.Examples loop
               Append_Tp (B);
               Append_Text_Line (B, "\fB" & Protect_Output_Line (To_String (Example.Command)) & "\fR");
               if Length (Example.Description) > 0 then
                  Append_Paragraphs (B, Protect_Output_Line (To_String (Example.Description)));
               end if;
            end loop;
         end if;

         -------------------------------------------------------------------
         --  EXIT STATUS (FUNC-MAN-018 + REQ-MAN-008).
         --  @relation(FUNC-MAN-025) (consumes the IR exit-code metadata)
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Exit_Status)
           and then Exit_Code_Vectors.Length (Node.all.Exit_Codes) > 0
         then
            Append_Sh (B, Heading_Image (H_Exit_Status));
            for Code_Entry of Node.all.Exit_Codes loop
               Append_Tp (B);
               Append_B
                 (B, Protect_Output_Line (Ada.Strings.Fixed.Trim (Integer'Image (Code_Entry.Code), Ada.Strings.Left)));
               Append_Paragraphs (B, Protect_Output_Line (To_String (Code_Entry.Description)));
            end loop;
         end if;

         -------------------------------------------------------------------
         --  STANDARDS and HISTORY (REQ-MAN-017): one paragraph per standard,
         --  the history text through the paragraph model.
         --  @relation(REQ-MAN-017)
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Standards)
           and then not String_Vectors.Is_Empty (Node.all.Standards)
         then
            Append_Sh (B, Heading_Image (H_Standards));
            declare
               First_Standard : Boolean := True;
            begin
               for Standard of Node.all.Standards loop
                  if not First_Standard then
                     Append_Pp (B);
                  end if;
                  First_Standard := False;
                  Append_Paragraphs (B, Protect_Output_Line (To_String (Standard)));
               end loop;
            end;
         end if;

         if not Tool_Overrides.Suppress_Section (Sec_History) and then Length (Node.all.History) > 0 then
            Append_Sh (B, Heading_Image (H_History));
            Append_Paragraphs (B, Protect_Output_Line (To_String (Node.all.History)));
         end if;

         -------------------------------------------------------------------
         --  NOTES (REQ-MAN-015, root page only): the epilogue through the
         --  paragraph model, closing remarks before AUTHORS / SEE ALSO.
         --  @relation(REQ-MAN-015)
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Notes)
           and then Is_Root_Page
           and then Length (Document.Epilogue) > 0
         then
            Append_Sh (B, Heading_Image (H_Notes));
            Append_Paragraphs (B, Protect_Output_Line (To_String (Document.Epilogue)));
         end if;

         -------------------------------------------------------------------
         --  BUGS, then the custom sections in registration order, each under
         --  its declared title upper-cased (REQ-MAN-017).
         --  @relation(REQ-MAN-017)
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Bugs) and then Length (Node.all.Bugs) > 0 then
            Append_Sh (B, Heading_Image (H_Bugs));
            Append_Paragraphs (B, Protect_Output_Line (To_String (Node.all.Bugs)));
         end if;

         if not Tool_Overrides.Suppress_Section (Sec_Custom_Sections) then
            for Custom of Node.all.Custom_Sections loop
               Append_Sh (B, Custom_Heading_Image (To_String (Custom.Title)));
               Append_Paragraphs (B, Protect_Output_Line (To_String (Custom.Content)));
            end loop;
         end if;

         -------------------------------------------------------------------
         --  METADATA (REQ-MAN-015, root page only): one entry per root
         --  metadata pair, in dump order (the name in bold, the value as
         --  the body).
         --  @relation(REQ-MAN-015)
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Metadata)
           and then Is_Root_Page
           and then not Metadata_Vectors.Is_Empty (Node.all.Metadata)
         then
            Append_Sh (B, Heading_Image (H_Metadata));
            for Pair of Node.all.Metadata loop
               Append_Tp (B);
               Append_Text_Line (B, "\fB" & Protect_Output_Line (To_String (Pair.Name)) & "\fR");
               if Length (Pair.Value) > 0 then
                  Append_Paragraphs (B, Protect_Output_Line (To_String (Pair.Value)));
               end if;
            end loop;
         end if;

         -------------------------------------------------------------------
         --  AUTHORS (FUNC-MAN-020 + REQ-IRJSON-011): ROOT page only.
         --  @relation(FUNC-MAN-020)
         -------------------------------------------------------------------
         --  The contact (info.contact, REQ-MAN-017) closes the section:
         --  "Contact: <name> <email>, <url>" (declared members only).
         --  @relation(REQ-MAN-017)
         if not Tool_Overrides.Suppress_Section (Sec_Authors)
           and then Is_Root_Page
           and then (String_Vectors.Length (Document.Authors) > 0 or else Document.Contact.Present)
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
                  Append_Text_Line (B, Protect_Output_Line (To_String (Author)));
               end loop;
               if Document.Contact.Present then
                  if not First_Author then
                     Append_Pp (B);
                  end if;
                  Append_Text_Line (B, Protect_Output_Line ("Contact: " & Contact_Line (Document.Contact)));
               end if;
            end;
         end if;

         -------------------------------------------------------------------
         --  COPYRIGHT (REQ-MAN-017, root page only): the license.
         --  @relation(REQ-MAN-017)
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_Copyright) and then Is_Root_Page and then Document.License.Present
         then
            Append_Sh (B, Heading_Image (H_Copyright));
            Append_Text_Line (B, Protect_Output_Line ("License: " & License_Line (Document.License)));
         end if;

         -------------------------------------------------------------------
         --  SEE ALSO (FUNC-MAN-019 + gate layout).
         -------------------------------------------------------------------
         if not Tool_Overrides.Suppress_Section (Sec_See_Also) then
            declare
               Ref_Set : Ref_Vectors.Vector;
            begin
               if Chain.Length > 1 then
                  declare
                     Parent_Node : constant Command_Ptr := Chain.Element (Chain.Last_Index - 1);

                     procedure Add_Auto_Ref (Names : Filename.Name_List);
                     procedure Add_Auto_Ref (Names : Filename.Name_List) is
                        Token : constant String := Filename.Page_Name (Names, Separator_Img);
                     begin
                        if not Ref_Is_Duplicated (Ref_Set, Token, Run_Section) then
                           Ref_Set.Append
                             (Ref_Entry'
                                (Name => To_Unbounded_String (Token), Section => Run_Section, Has_Section => True));
                        end if;
                     end Add_Auto_Ref;

                     Parent_Names : Filename.Name_List (1 .. Natural (Chain.Length) - 1);
                  begin
                     for I in Chain.First_Index .. Chain.Last_Index - 1 loop
                        Parent_Names (Natural (I)) := Chain.Element (I).all.Name;
                     end loop;
                     Add_Auto_Ref (Parent_Names);

                     for Sibling of Model.Visible_Subcommands (Parent_Node) loop
                        if Sibling /= Node then
                           declare
                              Sibling_Names : Filename.Name_List (1 .. Natural (Chain.Length));
                           begin
                              for I in Chain.First_Index .. Chain.Last_Index - 1 loop
                                 Sibling_Names (Natural (I)) := Chain.Element (I).all.Name;
                              end loop;
                              Sibling_Names (Natural (Chain.Length)) := Sibling.all.Name;
                              Add_Auto_Ref (Sibling_Names);
                           end;
                        end if;
                     end loop;
                  end;
               end if;

               --  The page's own x-aclida-see-also entries (REQ-MAN-017):
               --  NAME(S) keeps S; a bare NAME (section 0) and an unparsable
               --  entry are bare names without a section (ADR-0035).
               for Spec of Node.all.See_Also loop
                  declare
                     Ref_Name    : Ada.Strings.Unbounded.Unbounded_String;
                     Ref_Section : Model.Declared_Man_Section;
                  begin
                     if not Model.Parse_Page_Reference (To_String (Spec), Ref_Name, Ref_Section) then
                        if not Ref_Is_Duplicated (Ref_Set, To_String (Spec), Run_Section, Has_Section => False) then
                           Ref_Set.Append (Ref_Entry'(Name => Spec, Section => Run_Section, Has_Section => False));
                        end if;
                     elsif Ref_Section = 0 then
                        --  Section 0 = no section (ADR-0035): a bare name.
                        if not Ref_Is_Duplicated (Ref_Set, To_String (Ref_Name), Run_Section, Has_Section => False) then
                           Ref_Set.Append (Ref_Entry'(Name => Ref_Name, Section => Run_Section, Has_Section => False));
                        end if;
                     elsif not Ref_Is_Duplicated (Ref_Set, To_String (Ref_Name), Ref_Section) then
                        Ref_Set.Append (Ref_Entry'(Name => Ref_Name, Section => Ref_Section, Has_Section => True));
                     end if;
                  end;
               end loop;

               for Extra of Tool_Overrides.See_Also_Extras loop
                  declare
                     Bound : constant Section_Number :=
                       (if Extra.Bound_To_Run_Section then Run_Section else Extra.Section);
                  begin
                     if not Ref_Is_Duplicated (Ref_Set, To_String (Extra.Name), Bound) then
                        Ref_Set.Append (Ref_Entry'(Name => Extra.Name, Section => Bound, Has_Section => True));
                     end if;
                  end;
               end loop;

               --  One .BR line alternating bold names and roman "(S),"
               --  tails; each entry carries its own section.  A name with a
               --  space is quoted; a bare entry has a roman "," only.
               if Ref_Set.Length > 0 then
                  Sort_Refs (Ref_Set);
                  Append_Sh (B, Heading_Image (H_See_Also));
                  declare
                     Joined : Ada.Strings.Unbounded.Unbounded_String;
                  begin
                     for I in Ref_Vectors.Extended_Index range Ref_Set.First_Index .. Ref_Set.Last_Index loop
                        declare
                           Ref_It   : constant Ref_Entry := Ref_Set.Element (I);
                           Is_Last  : constant Boolean := I = Ref_Set.Last_Index;
                           Name_Arg : constant String := Protect_Output_Line (To_String (Ref_It.Name));
                           Tail     : constant String :=
                             (if Ref_It.Has_Section then "(" & Decimal_Image (Ref_It.Section) & ")" else "")
                             & (if Is_Last then "" else ",");
                        begin
                           if I > Ref_Set.First_Index then
                              Joined := Joined & " ";
                           end if;
                           if Ada.Strings.Fixed.Index (Name_Arg, " ") > 0 or else Name_Arg'Length = 0 then
                              Joined := Joined & '"' & Safe_Heading (To_String (Ref_It.Name)) & '"';
                           else
                              Joined := Joined & Name_Arg;
                           end if;
                           if Tail'Length > 0 then
                              Joined := Joined & " " & Tail;
                           end if;
                        end;
                     end loop;
                     Append_Br_Arguments (B, To_String (Joined));
                  end;
               end if;
            end;
         end if;

         -------------------------------------------------------------------
         --  Page assembly complete (the trailing LF comes from Image).
         -------------------------------------------------------------------
         Pages_Report.Append
           (Aclida_Docgen.Renderer.Page'(Filename => File_Image, Body_Text => To_Unbounded_String (Image (B))));
      end Render_Page;

      ---------------------------------------------------------------------
      --  Page walk (FUNC-MAN-004): level-order, hidden subtrees pruned.
      ---------------------------------------------------------------------

      procedure Render_Level (Layer : Command_Ptr_Vectors.Vector) is
         Next_Layer : Command_Ptr_Vectors.Vector;
      begin
         for Node of Layer loop
            declare
               Chain : constant Command_Ptr_Vectors.Vector := Chain_Of (Document, Node);
            begin
               if Chain.Length = 0 then
                  Fail_With
                    ("model invariant broken: page node unreachable from" & " the document root",
                     To_String (Node.all.Name));
                  return;
               end if;
               if not Node.all.Hidden then
                  Render_Page (Chain, Effective_Section (Document, Tool_Options), Tool_Options);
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
      return Aclida_Docgen.Renderer.Render_Results.Ok (Pages_Report);
   end Render_Man_Tree;

end Aclida_Docgen.Man_Renderer;
