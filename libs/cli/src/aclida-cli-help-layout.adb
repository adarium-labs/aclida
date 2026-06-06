-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Layout - SPARK Layout Primitives for Help Rendering (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @relation(FUNC-HELP-001)
--  @relation(FUNC-HELP-005)
--  @relation(FUNC-HELP-006)
--  @relation(FUNC-HELP-007)
--  @relation(FUNC-HELP-008)

with Ada.Characters.Latin_1;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Aclida.Defaults;
with Aclida.Style;
with Termicap.Capabilities;

package body Aclida.CLI.Help.Layout
  with SPARK_Mode => Off
is

   package UB renames Ada.Strings.Unbounded;

   LF : constant Character := Ada.Characters.Latin_1.LF;

   ---------------------------------------------------------------------------
   --  Internal helpers (String-based for simplicity; SPARK_Mode Off body)
   ---------------------------------------------------------------------------

   --  Append a plain string to an Unbounded_String.
   procedure Append (UBS : in out UB.Unbounded_String; S : String) renames UB.Append;

   --  Append an annotation line to UBS, indented by Indent spaces.
   procedure Append_Annotation_Line (UBS : in out UB.Unbounded_String; Indent : Natural; Text : String) is
      Indent_Str : constant String (1 .. Indent) := [others => ' '];
   begin
      Append (UBS, Indent_Str);
      Append (UBS, Text);
      Append (UBS, String'(1 => LF));
   end Append_Annotation_Line;

   ---------------------------------------------------------------------------
   --  Pad_Right
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Pad_Right (Text : String_Type; Width : Positive) return String_Type is
      Len    : constant Natural := Length (Text);
      S      : constant String := To_Latin_1 (Text);
      Result : String (1 .. Width) := [others => ' '];
   begin
      --  Pre: Len <= Width (checked by caller / precondition)
      if Len <= Width then
         Result (1 .. Len) := S;
      else
         --  Precondition violated: truncate defensively.
         Result := S (S'First .. S'First + Width - 1);
      end if;
      return To_String_Type (Result);
   end Pad_Right;

   ---------------------------------------------------------------------------
   --  Measure_Definition_Width
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Measure_Definition_Width (Entries : Aclida.CLI.Help.Definition_List; Width : Positive) return Natural is
      Max_Left : Natural := 0;
      Cap      : constant Natural := Width * 40 / 100;
      Count    : constant Natural := Natural (Aclida.CLI.Help.Definition_Vectors.Length (Entries));
   begin
      for I in 1 .. Count loop
         declare
            E   : constant Aclida.CLI.Help.Definition_Entry := Aclida.CLI.Help.Definition_Vectors.Element (Entries, I);
            Len : constant Natural := Length (E.Left_Column);
         begin
            if not E.Is_Hidden and then Len > Max_Left then
               Max_Left := Len;
            end if;
         end;
      end loop;

      --  Cap at 40% of Width.
      if Max_Left > Cap then
         Max_Left := Cap;
      end if;

      --  Ensure result <= Width.
      if Max_Left > Width then
         Max_Left := Width;
      end if;

      return Max_Left;
   end Measure_Definition_Width;

   ---------------------------------------------------------------------------
   --  Word_Wrap
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Word_Wrap (Text : String_Type; Width : Positive; Indent : Natural := 0) return String_Type is
      S               : constant String := To_Latin_1 (Text);
      Result          : UB.Unbounded_String := UB.Null_Unbounded_String;
      Line_Length     : Natural := 0;
      Word_Start      : Positive := S'First;
      In_Word         : Boolean := False;
      Indent_Str      : constant String (1 .. Indent) := [others => ' '];
      Effective_Width : constant Positive := (if Width > Indent then Width - Indent else 1);
   begin
      if S'Length = 0 then
         return Empty_String;
      end if;

      for I in S'Range loop
         if S (I) = ' ' or else S (I) = LF then
            if In_Word then
               declare
                  Word : constant String := S (Word_Start .. I - 1);
               begin
                  if Line_Length = 0 then
                     Append (Result, Indent_Str);
                     Append (Result, Word);
                     Line_Length := Word'Length;
                  elsif Line_Length + 1 + Word'Length <= Effective_Width then
                     Append (Result, " ");
                     Append (Result, Word);
                     Line_Length := Line_Length + 1 + Word'Length;
                  else
                     --  Break before this word.
                     Append (Result, String'(1 => LF));
                     Append (Result, Indent_Str);
                     Append (Result, Word);
                     Line_Length := Word'Length;
                  end if;
               end;
               In_Word := False;
            end if;
            if S (I) = LF then
               Append (Result, String'(1 => LF));
               Line_Length := 0;
            end if;
         else
            if not In_Word then
               Word_Start := I;
               In_Word := True;
            end if;
         end if;
      end loop;

      --  Flush last word.
      if In_Word then
         declare
            Word : constant String := S (Word_Start .. S'Last);
         begin
            if Line_Length = 0 then
               Append (Result, Indent_Str);
               Append (Result, Word);
            elsif Line_Length + 1 + Word'Length <= Effective_Width then
               Append (Result, " ");
               Append (Result, Word);
            else
               Append (Result, String'(1 => LF));
               Append (Result, Indent_Str);
               Append (Result, Word);
            end if;
         end;
      end if;

      return To_String_Type (UB.To_String (Result));
   end Word_Wrap;

   ---------------------------------------------------------------------------
   --  Render_Definition_List
   --  @relation(FUNC-HELP-005) @relation(FUNC-HELP-006)
   --  @relation(FUNC-HELP-007) @relation(FUNC-HELP-008)
   ---------------------------------------------------------------------------

   function Render_Definition_List
     (Entries : Aclida.CLI.Help.Definition_List; Left_Width : Natural; Total_Width : Positive; Indent : Natural := 2)
      return String_Type
   is
      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
      Count  : constant Natural := Natural (Aclida.CLI.Help.Definition_Vectors.Length (Entries));

      --  The gap between left and right columns.
      Gap         : constant Natural := 2;
      Right_Start : constant Natural := Indent + Left_Width + Gap;
      Right_Width : Natural;
      Indent_Str  : constant String (1 .. Indent) := [others => ' '];
   begin
      if Right_Start < Total_Width then
         Right_Width := Total_Width - Right_Start;
      else
         Right_Width := 1;
      end if;

      for I in 1 .. Count loop
         declare
            E       : constant Aclida.CLI.Help.Definition_Entry :=
              Aclida.CLI.Help.Definition_Vectors.Element (Entries, I);
            Left_S  : constant String := To_Latin_1 (E.Left_Column);
            Right_S : constant String := To_Latin_1 (E.Right_Column);
         begin
            if not E.Is_Hidden then
               Append (Result, Indent_Str);

               if Left_S'Length <= Left_Width then
                  --  Pad left column to Left_Width + Gap.
                  declare
                     Padded : constant String (1 .. Left_Width) := [others => ' '];
                     P      : String := Padded;
                  begin
                     P (1 .. Left_S'Length) := Left_S;
                     Append (Result, P);
                  end;
                  --  Gap spaces.
                  Append (Result, String'(1 .. Gap => ' '));
                  --  Right column, word-wrapped.
                  declare
                     Wrapped : constant String :=
                       To_Latin_1 (Word_Wrap (To_String_Type (Right_S), (if Right_Width > 0 then Right_Width else 1)));
                  begin
                     Append (Result, Wrapped);
                  end;
                  Append (Result, String'(1 => LF));
               else
                  --  Left column overflows — put on its own line, then right.
                  Append (Result, Left_S);
                  Append (Result, String'(1 => LF));
                  Append (Result, String'(1 .. Indent + Left_Width + Gap => ' '));
                  declare
                     Wrapped : constant String :=
                       To_Latin_1 (Word_Wrap (To_String_Type (Right_S), (if Right_Width > 0 then Right_Width else 1)));
                  begin
                     Append (Result, Wrapped);
                  end;
                  Append (Result, String'(1 => LF));
               end if;

               --  Render annotations.
               declare
                  Ann_Count  : constant Natural := Natural (Aclida.CLI.Help.Annotation_Vectors.Length (E.Annotations));
                  Ann_Indent : constant Natural := Indent + Left_Width + Gap;
               begin
                  for J in 1 .. Ann_Count loop
                     declare
                        Ann : constant Aclida.CLI.Help.Annotation :=
                          Aclida.CLI.Help.Annotation_Vectors.Element (E.Annotations, J);
                     begin
                        case Ann.Kind is
                           when Aclida.CLI.Help.Annot_Default_Value  =>
                              Append_Annotation_Line (Result, Ann_Indent, "[default: " & To_Latin_1 (Ann.Text) & "]");

                           when Aclida.CLI.Help.Annot_Arity          =>
                              Append_Annotation_Line (Result, Ann_Indent, To_Latin_1 (Ann.Text));

                           when Aclida.CLI.Help.Annot_Allowed_Values =>
                               declare
                                  Caps     : constant Termicap.Capabilities.Terminal_Capabilities :=
                                    Termicap.Capabilities.Get;
                                  S_Lat    : constant String := To_Latin_1 (Ann.Text);
                                  Dim      : constant Aclida.Style.Style_Type :=
                                    Aclida.Defaults.Help_Styles.Allowed_Annotation;
                                  Num      : constant Aclida.Style.Style_Type :=
                                    Aclida.Defaults.Help_Styles.Number_Value;
                                  DD_Pos   : Natural := 0;
                                  Is_Range : Boolean := False;
                               begin
                                  if S_Lat'Length >= 7
                                    and then S_Lat (S_Lat'First) = '['
                                    and then S_Lat (S_Lat'Last) = ']'
                                  then
                                     DD_Pos :=
                                       Ada.Strings.Fixed.Index
                                         (S_Lat (S_Lat'First + 1 .. S_Lat'Last - 1), " .. ");
                                     Is_Range := DD_Pos > 0;
                                  end if;
                                  if Is_Range then
                                     declare
                                        Inner : constant String :=
                                          S_Lat (S_Lat'First + 1 .. S_Lat'Last - 1);
                                     begin
                                        Append_Annotation_Line
                                          (Result, Ann_Indent,
                                           "Allowed: "
                                           & To_Latin_1
                                               (Aclida.Style.Render (Dim, To_String_Type ("["), Caps)
                                                & Aclida.Style.Render
                                                    (Num,
                                                     To_String_Type (Inner (Inner'First .. DD_Pos - 1)),
                                                     Caps)
                                                & Aclida.Style.Render (Dim, To_String_Type (" .. "), Caps)
                                                & Aclida.Style.Render
                                                    (Num,
                                                     To_String_Type (Inner (DD_Pos + 4 .. Inner'Last)),
                                                     Caps)
                                                & Aclida.Style.Render (Dim, To_String_Type ("]"), Caps)));
                                     end;
                                   else
                                      declare
                                         Str_S  : constant Aclida.Style.Style_Type :=
                                           Aclida.Defaults.Help_Styles.String_Value;
                                         Pos    : Natural     := S_Lat'First;
                                         Styled : String_Type := To_String_Type ("");
                                      begin
                                         while Pos <= S_Lat'Last loop
                                            declare
                                               Rest  : constant String  :=
                                                 S_Lat (Pos .. S_Lat'Last);
                                               C_Pos : constant Natural :=
                                                 Ada.Strings.Fixed.Index (Rest, ", ");
                                               S_Pos : constant Natural :=
                                                 Ada.Strings.Fixed.Index (Rest, "/");
                                               Next  : Natural := 0;
                                               S_Len : Natural := 0;
                                            begin
                                               if C_Pos > 0
                                                 and then (S_Pos = 0 or else C_Pos <= S_Pos)
                                               then
                                                  Next  := C_Pos;
                                                  S_Len := 2;
                                               elsif S_Pos > 0 then
                                                  Next  := S_Pos;
                                                  S_Len := 1;
                                               end if;
                                               if Next = 0 then
                                                  Styled := Styled & Aclida.Style.Render
                                                    ((if Rest'Length > 0
                                                         and then Rest (Rest'First)
                                                                    in '0' .. '9' | '-' | '+'
                                                      then Num else Str_S),
                                                     To_String_Type (Rest), Caps);
                                                  Pos := S_Lat'Last + 1;
                                               else
                                                  if Next > Pos then
                                                     Styled := Styled & Aclida.Style.Render
                                                       ((if S_Lat (Pos) in '0' .. '9' | '-' | '+'
                                                         then Num else Str_S),
                                                        To_String_Type (S_Lat (Pos .. Next - 1)),
                                                        Caps);
                                                  end if;
                                                  Styled := Styled & Aclida.Style.Render
                                                    (Dim,
                                                     To_String_Type
                                                       (S_Lat (Next .. Next + S_Len - 1)),
                                                     Caps);
                                                  Pos := Next + S_Len;
                                               end if;
                                            end;
                                         end loop;
                                         Append_Annotation_Line
                                           (Result, Ann_Indent,
                                            "Allowed: " & To_Latin_1 (Styled));
                                      end;
                                   end if;
                               end;

                           when Aclida.CLI.Help.Annot_Env            =>
                              if Ann.Hide_Name then
                                 --  Suppress env name in Environment_Variables
                                 --  section (already shown in the left column).
                                 if Ann.Is_Sensitive and Ann.Allow_Empty then
                                    Append_Annotation_Line (Result, Ann_Indent, "[sensitive, empty value accepted]");
                                 elsif Ann.Is_Sensitive then
                                    Append_Annotation_Line (Result, Ann_Indent, "[sensitive]");
                                 elsif Ann.Allow_Empty then
                                    Append_Annotation_Line (Result, Ann_Indent, "[empty value accepted]");
                                 end if;
                              else
                                 declare
                                    Caps     : constant Termicap.Capabilities.Terminal_Capabilities :=
                                      Termicap.Capabilities.Get;
                                    Attrs    : UB.Unbounded_String := UB.Null_Unbounded_String;
                                 begin
                                    if Ann.Is_Sensitive then
                                       UB.Append (Attrs, ", sensitive");
                                    end if;
                                    if Ann.Allow_Empty then
                                       UB.Append (Attrs, ", empty value accepted");
                                    end if;
                                    Append_Annotation_Line
                                      (Result,
                                       Ann_Indent,
                                       "[env: "
                                       & To_Latin_1
                                           (Aclida.Style.Render
                                              (Aclida.Defaults.Help_Styles.Literal, Ann.Env_Name, Caps))
                                       & UB.To_String (Attrs)
                                       & "]");
                                 end;
                              end if;

                           when Aclida.CLI.Help.Annot_Deprecated     =>
                              declare
                                 Caps  : constant Termicap.Capabilities.Terminal_Capabilities :=
                                   Termicap.Capabilities.Get;
                                 Label : constant String :=
                                   To_Latin_1 (Aclida.Defaults.Config.Deprecated_Label.all);
                                 Inner : constant String :=
                                   (if Length (Ann.Text) > 0
                                    then Label & ": " & To_Latin_1 (Ann.Text)
                                    else Label);
                              begin
                                 Append_Annotation_Line
                                   (Result,
                                    Ann_Indent,
                                    "("
                                    & To_Latin_1
                                        (Aclida.Style.Render
                                           (Aclida.Defaults.Help_Styles.Deprecated_Annotation,
                                            To_String_Type (Inner),
                                            Caps))
                                    & ")");
                              end;

                           when Aclida.CLI.Help.Annot_Sensitive      =>
                              Append_Annotation_Line (Result, Ann_Indent, "[sensitive]");
                        end case;
                     end;
                  end loop;
               end;
            end if;
         end;
      end loop;

      return To_String_Type (UB.To_String (Result));
   end Render_Definition_List;

end Aclida.CLI.Help.Layout;
