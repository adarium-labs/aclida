-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Builder - Help Document Builder Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-004)
--    @relation(FUNC-HELP-005)
--    @relation(FUNC-HELP-006)
--    @relation(FUNC-HELP-007)
--    @relation(FUNC-HELP-008)
--    @relation(FUNC-HELP-013)
--    @relation(FUNC-HELP-014)
--    @relation(FUNC-HELP-015)

with Aclida.CLI.Arguments;
with Aclida.CLI.Environment;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Occurrences;
with Aclida.Style;
with Ada.Strings;
with Ada.Strings.Fixed;
with Termicap.Capabilities;

package body Aclida.CLI.Help.Builder
  with SPARK_Mode => Off
is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Env renames Aclida.CLI.Environment;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   package Occ renames Aclida.CLI.Occurrences;

   use type Args.Category_Access;
   use type Cmd.Exit_Code;
   use type Occ.Occurrence_Declaration;

   --  U+2026 HORIZONTAL ELLIPSIS encoded as UTF-8 (three bytes: 0xE2 0x80 0xA6).
   --  Used to mark variadic positional placeholders without embedding a
   --  non-Latin-1 literal directly. Falls back to three dots when unsupported
   --  by the selected string backend.
   --  @relation(FUNC-HELP-013)
   --  @relation(FUNC-HELP-014)
   Variadic_Ellipsis : constant String_Type :=
     Get_Value_Or
       (Decode_UTF_8 (Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#)),
        To_String_Type ("..."));

   --  Index of the normal category group named Title, or 0.  The overflow
   --  group is skipped: it is identified by Is_Overflow, never by title
   --  (Q13), so an application category that happens to carry the overflow
   --  title is still found as a normal category.
   function Find_Group_Index (Groups : Group_List; Title : String_Type) return Natural is
      Count : constant Natural := Natural (Group_Vectors.Length (Groups));
   begin
      for I in 1 .. Count loop
         declare
            Group : constant Section_Group := Group_Vectors.Element (Groups, I);
         begin
            if not Group.Is_Overflow and then Group.Title = Title then
               return I;
            end if;
         end;
      end loop;
      return 0;
   end Find_Group_Index;

   --  Index of the explicit overflow group (Is_Overflow = True), or 0 when
   --  it has not been created yet (Q13).
   function Find_Overflow_Group (Groups : Group_List) return Natural is
      Count : constant Natural := Natural (Group_Vectors.Length (Groups));
   begin
      for I in 1 .. Count loop
         if Group_Vectors.Element (Groups, I).Is_Overflow then
            return I;
         end if;
      end loop;
      return 0;
   end Find_Overflow_Group;

   function Comes_Before (Left, Right : Section_Group) return Boolean is
   begin
      return
        Left.Display_Priority < Right.Display_Priority
        or else (Left.Display_Priority = Right.Display_Priority and then Left.Title < Right.Title);
   end Comes_Before;

   procedure Insert_Sorted_Group (Groups : in out Group_List; Group : Section_Group) is
      Count : constant Natural := Natural (Group_Vectors.Length (Groups));
      Pos   : Natural := Count + 1;
   begin
      for I in 1 .. Count loop
         if Comes_Before (Group, Group_Vectors.Element (Groups, I)) then
            Pos := I;
            exit;
         end if;
      end loop;

      if Pos = Count + 1 then
         Group_Vectors.Append (Groups, Group);
      else
         Group_Vectors.Append (Groups, Group);
         for I in reverse Pos .. Count loop
            Group_Vectors.Replace_Element (Groups, I + 1, Group_Vectors.Element (Groups, I));
         end loop;
         Group_Vectors.Replace_Element (Groups, Pos, Group);
      end if;
   end Insert_Sorted_Group;

   --  Maximum number of real entries a group may hold: the last slot is
   --  reserved for the overflow marker so a full group can always report
   --  what it dropped (C12).  Max_Entries_Per_Section is at least 1.
   Max_Real_Entries : constant Natural :=
     (if Max_Entries_Per_Section > 1 then Max_Entries_Per_Section - 1 else 0);

   --  The last group slot is reserved for an explicit, translatable
   --  overflow group (RRC-F1): when the group list is one entry short of
   --  its capacity, a new category no longer folds into an unrelated group
   --  -- every further new-category entry lands under the overflow title.
   --  With a group limit of 1 there is no spare slot: the single group is
   --  the only category while exactly one category exists, and it is
   --  retitled to the overflow title as soon as a second category arrives,
   --  so an entry is never shown under another category's title.  The
   --  routing routine derives the real-category slot count from its Limit
   --  parameter (default Max_Groups_Per_Section; the internal test seam
   --  passes 1 or 2 to exercise the boundary branches).

   --  Translatable title of the explicit overflow group (ctxt "help").
   function Overflow_Group_Title return String_Type
   is (I18n_Calls.Tr (To_String_Type ("Other options"), "help"));

   --  The final row of a saturated group: "… {0} more" (U+2026, or three
   --  dots on a backend without it).  The count travels as the template
   --  parameter so the row is translatable (RRC-F2); the leading ellipsis
   --  stays the capability-aware symbol used for every other ellipsis.
   function Overflow_Marker (Count : Positive) return String_Type is
      Count_Image : constant String_Type :=
        To_String_Type (Ada.Strings.Fixed.Trim (Positive'Image (Count), Ada.Strings.Both));
   begin
      return
        Variadic_Ellipsis
        & To_String_Type (" ")
        & I18n_Calls.Tr_Template
            (Msgid   => "{0} more",
             Ctxt    => "help",
             Params  => [1 => Count_Image],
             Default => Count_Image & To_String_Type (" more"));
   end Overflow_Marker;

   --  Append Def_Entry to Group, or count it as dropped and keep a visible
   --  marker as the last entry.  Never grows Group.Entries past its capacity.
   procedure Add_Entry (Group : in out Section_Group; Def_Entry : Definition_Entry) is
      Marker : Definition_Entry;
   begin
      if Group.Overflow_Count = 0
        and then Natural (Definition_Vectors.Length (Group.Entries)) < Max_Real_Entries
      then
         Definition_Vectors.Append (Group.Entries, Def_Entry);
         return;
      end if;

      Group.Overflow_Count := Group.Overflow_Count + 1;
      Marker.Left_Column := Overflow_Marker (Group.Overflow_Count);
      Marker.Right_Column := Empty_String;
      Marker.Is_Hidden := False;
      Marker.Is_Deprecated := False;

      if Group.Overflow_Count = 1 then
         --  The reserved slot is free: append the first marker.
         if Natural (Definition_Vectors.Length (Group.Entries)) < Max_Entries_Per_Section then
            Definition_Vectors.Append (Group.Entries, Marker);
         end if;
      elsif Natural (Definition_Vectors.Length (Group.Entries)) > 0 then
         --  A marker is already the last entry: refresh its count in place.
         Definition_Vectors.Replace_Element
           (Group.Entries, Natural (Definition_Vectors.Length (Group.Entries)), Marker);
      end if;
   end Add_Entry;

   --  Append Def_Entry to the group at Index, keeping the group-list
   --  element in sync.
   procedure Append_To_Group (Groups : in out Group_List; Index : Positive; Def_Entry : Definition_Entry) is
      Group : Section_Group := Group_Vectors.Element (Groups, Index);
   begin
      Add_Entry (Group, Def_Entry);
      Group_Vectors.Replace_Element (Groups, Index, Group);
   end Append_To_Group;

   --  Append a definition entry to the group named Title, creating the
   --  group when needed.  Capacity is checked before every Append; an entry
   --  that does not fit is reported through a "… N more" marker (C12).
   --  A new category that does not fit in a real category slot is routed to
   --  the explicit overflow group, never to a group of another category
   --  (RRC-F1).
   procedure Append_Group_Entry
     (Groups      : in out Group_List;
      Title       : String_Type;
      Description : String_Type;
      Priority    : Integer;
      Def_Entry   : Definition_Entry;
      Limit       : Positive := Aclida.CLI.Help.Max_Groups_Per_Section)
   is
      --  Category slots available before the reserved overflow slot.  A
      --  limit of 1 has one retitle slot (see below).
      Real_Limit  : constant Natural := (if Limit > 1 then Limit - 1 else 1);
      Group_Index : constant Natural := Find_Group_Index (Groups, Title);
   begin
      if Group_Index /= 0 then
         Append_To_Group (Groups, Group_Index, Def_Entry);
         return;
      end if;

      --  A new group.  While a real category slot is free, open the
      --  category (or the uncategorised) group.
      if Natural (Group_Vectors.Length (Groups)) < Real_Limit then
         declare
            Group : Section_Group;
         begin
            Group.Title := Title;
            Group.Description := Description;
            Group.Display_Priority := Priority;
            Add_Entry (Group, Def_Entry);
            Group_Vectors.Append (Groups, Group);
         end;
         return;
      end if;

      --  No real category slot left: route the entry to the reserved
      --  overflow group (created once, looked up by its flag), never to an
      --  unrelated category.
      declare
         Overflow_Title : constant String_Type := Overflow_Group_Title;
         Overflow_Index : constant Natural := Find_Overflow_Group (Groups);
      begin
         if Overflow_Index /= 0 then
            Append_To_Group (Groups, Overflow_Index, Def_Entry);
         elsif Natural (Group_Vectors.Length (Groups)) < Limit then
            --  The reserved slot is free: create the overflow group.
            declare
               Group : Section_Group;
            begin
               Group.Title := Overflow_Title;
               Group.Description := Empty_String;
               Group.Display_Priority := 0;
               Group.Is_Overflow := True;
               Add_Entry (Group, Def_Entry);
               Group_Vectors.Append (Groups, Group);
            end;
         else
            --  Limit = 1: the single group already holds the only
            --  category.  Retitle it to the overflow group so the
            --  new-category entry is not shown under that category's title.
            declare
               Group : Section_Group := Group_Vectors.Element (Groups, 1);
            begin
               Group.Title := Overflow_Title;
               Group.Description := Empty_String;
               Group.Display_Priority := 0;
               Group.Is_Overflow := True;
               Add_Entry (Group, Def_Entry);
               Group_Vectors.Replace_Element (Groups, 1, Group);
            end;
         end if;
      end;
   end Append_Group_Entry;

   function Sort_Groups (Groups : Group_List) return Group_List is
      Sorted        : Group_List (Max_Groups_Per_Section);
      Count         : constant Natural := Natural (Group_Vectors.Length (Groups));
      Uncategorized : Natural := 0;
   begin
      for I in 1 .. Count loop
         declare
            Group : constant Section_Group := Group_Vectors.Element (Groups, I);
         begin
            if Length (Group.Title) = 0 then
               Uncategorized := I;
            else
               Insert_Sorted_Group (Sorted, Group);
            end if;
         end;
      end loop;
      if Uncategorized /= 0 then
         Group_Vectors.Prepend (Sorted, Group_Vectors.Element (Groups, Uncategorized));
      end if;
      return Sorted;
   end Sort_Groups;

   --  Append a section to the document (capacity guarded).
   procedure Append_Sec (Doc : in out Help_Document_IR; Sec : Help_Section) is
   begin
      if Natural (Section_Vectors.Length (Doc.Sections)) < Max_Sections then
         Section_Vectors.Append (Doc.Sections, Sec);
      end if;
   end Append_Sec;

   function Command_Has_Registered_Positionals
     (Root_Cmd : Root.Root_Command_Access; Target_Cmd_Id : Cmd.Command_Id) return Boolean
   is
      N : constant Natural := Root.Get_Custom_Arg_Count (Root_Cmd, Target_Cmd_Id);
   begin
      for I in 1 .. N loop
         declare
            A : constant Args.Argument_Access := Root.Get_Custom_Arg (Root_Cmd, Target_Cmd_Id, I);
         begin
            if Args.Is_Argument (A) and then not Args.Is_Hidden (A) then
               return True;
            end if;
         end;
      end loop;

      return False;
   end Command_Has_Registered_Positionals;

   --  @relation(FUNC-HELP-013)
   --  @relation(FUNC-HELP-014)
   function Build_Positional_Placeholder (Arg : Args.Argument_Access) return String_Type is
      Name   : constant String_Type := Args.Get_Name (Arg);
      Open   : constant String_Type := (if Args.Is_Required (Arg) then To_String_Type ("<") else To_String_Type ("["));
      Close  : constant String_Type := (if Args.Is_Required (Arg) then To_String_Type (">") else To_String_Type ("]"));
      Suffix : constant String_Type := (if Args.Is_Variadic (Arg) then Variadic_Ellipsis else Empty_String);
   begin
      return Open & Name & Suffix & Close;
   end Build_Positional_Placeholder;

   --  Build left-column text: [-X, ]--name[ <META>]
   --  The <META…> ellipsis marks an option taking several values per
   --  occurrence or an option whose effective policy is Repeatable
   --  (FUNC-HELP-015); flags never carry a placeholder.
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-015)
   function Build_Left_Column
     (Arg : Args.Argument_Access; Default_Policy : Occ.Occurrence_Policy := Occ.Single) return String_Type
   is
      Long_Name  : constant String_Type := Args.Get_Name (Arg);
      Short_CT   : constant Character_Type := Args.Get_Short_Name (Arg);
      Short_Null : constant Character_Type := Character_Type'Val (0);
      Has_Short  : constant Boolean := Short_CT /= Short_Null;
      Is_Flg     : constant Boolean := Args.Is_Flag (Arg);
      Long_Pfx   : constant String_Type :=
        (if Is_Flg and then not Args.Has_Negation_Suppressed (Arg)
         then To_String_Type ("--[no-]")
         else To_String_Type ("--"));

      --  META is the uppercase variant of Long_Name with '-' → '_'.
      Dash       : constant Character_Type := Character_Type'Val (Character'Pos ('-'));
      Underscore : constant Character_Type := Character_Type'Val (Character'Pos ('_'));
      Upper_Name : constant String_Type := To_Upper (Long_Name);

      function Build_Meta return String_Type is
         Result : String_Type := Empty_String;
      begin
         for K in 1 .. Length (Upper_Name) loop
            declare
               C : constant Character_Type := Element (Upper_Name, K);
            begin
               if C = Dash then
                  Result := Result & From_Character (Underscore);
               else
                  Result := Result & From_Character (C);
               end if;
            end;
         end loop;
         return Result;
      end Build_Meta;

      Meta_ST : constant String_Type := Build_Meta;

      --  Keep the variadic ellipsis as a String_Type to preserve the U+2026
      --  code point across non-Latin-1 backends (e.g. VSS).
      Suffix_ST : constant String_Type :=
        (if not Is_Flg
           and then (Args.Is_Variadic (Arg) or else Args.Effective_Occurrences (Arg, Default_Policy) = Occ.Repeatable)
         then Variadic_Ellipsis
         else Empty_String);

      Short_ST : constant String_Type := (if Has_Short then From_Character (Short_CT) else Empty_String);

      --  Optional-value option (FUNC-HELP-021 AC1/AC2): the placeholder is
      --  bracketed and glued with '=': --color[=<COLOR>], --tags[=<TAGS…>].
      Optional : constant Boolean := not Is_Flg and then Args.Is_Optional_Value (Arg);
      Opt_Tail : constant String_Type := To_String_Type ("[=<") & Meta_ST & Suffix_ST & To_String_Type (">]");
   begin
      if Optional then
         if Length (Long_Name) = 0 then
            --  Short only: the docgen fallback name (tech spec Q5), with the
            --  same repeatable / variadic suffix as the long and non-optional
            --  short-only forms.
            return
              To_String_Type ("-")
              & Short_ST
              & To_String_Type ("[=<VALUE")
              & Suffix_ST
              & To_String_Type (">]");
         elsif Has_Short then
            return To_String_Type ("-") & Short_ST & To_String_Type (", --") & Long_Name & Opt_Tail;
         else
            return To_String_Type ("--") & Long_Name & Opt_Tail;
         end if;
      end if;
      if Has_Short then
         if Length (Long_Name) = 0 then
            --  Short-only.  A flag is just the switch; a value-taking option
            --  keeps its <VALUE> placeholder (with the variadic / repeatable
            --  suffix), mirroring the optional-value and long-name forms.
            if Is_Flg then
               return To_String_Type ("-") & Short_ST;
            else
               return
                 To_String_Type ("-")
                 & Short_ST
                 & To_String_Type (" <VALUE")
                 & Suffix_ST
                 & To_String_Type (">");
            end if;
         elsif Is_Flg then
            return To_String_Type ("-") & Short_ST & To_String_Type (", ") & Long_Pfx & Long_Name;
         else
            return
              To_String_Type ("-")
              & Short_ST
              & To_String_Type (", --")
              & Long_Name
              & To_String_Type (" <")
              & Meta_ST
              & Suffix_ST
              & To_String_Type (">");
         end if;
      else
         if Is_Flg then
            return Long_Pfx & Long_Name;
         else
            return
              To_String_Type ("--") & Long_Name & To_String_Type (" <") & Meta_ST & Suffix_ST & To_String_Type (">");
         end if;
      end if;
   end Build_Left_Column;

   --  Build and populate the annotation list for one option/flag entry.
   --  Order: Arity, Repeatable, Delimiters, Default, Allowed, Env,
   --  Deprecated (§4.2.1 canonical order, FUNC-HELP-021).
   --  When Hide_Env_Name is True, the Annot_Env annotation is marked so that
   --  renderers omit the env-name part (used by the Environment_Variables
   --  section where the name already appears in the left column).
   --  Options use the per-occurrence arity wording combined with their
   --  Required declaration (Get_Option_Arity_Description); positionals and
   --  environment entities keep Get_Arity_Description.
   --  @relation(FUNC-HELP-005) @relation(FUNC-HELP-006) @relation(FUNC-HELP-007)
   --  @relation(FUNC-HELP-008) @relation(FUNC-HELP-015) @relation(FUNC-HELP-020) @relation(FUNC-HELP-021)
   procedure Build_Annotations
     (Arg            : Args.Argument_Access;
      E              : in out Definition_Entry;
      Env_Prefix     : String_Type := Empty_String;
      Hide_Env_Name  : Boolean := False;
      Default_Policy : Occ.Occurrence_Policy := Occ.Single) is
   begin
      --  1. Arity annotation
      declare
         Arity_S : constant String_Type :=
           (if Args.Is_Option (Arg)
            then Get_Option_Arity_Description (Args.Get_Arity (Arg), Args.Is_Required (Arg))
            else Get_Arity_Description (Args.Get_Arity (Arg)));
         Ann     : Annotation (Annot_Arity);
      begin
         if Length (Arity_S) > 0 then
            Ann.Text := Arity_S;
            if Natural (Annotation_Vectors.Length (E.Annotations)) < Max_Annotations_Per_Entry then
               Annotation_Vectors.Append (E.Annotations, Ann);
            end if;
         end if;
      end;
      --  1b. Repeatable annotation (options and flags whose effective
      --      occurrence policy is Repeatable).  The text is the msgid
      --      "(repeatable)"; it is translated at render time (ctxt
      --      "annotation"), like the default-value envelope.
      --      @relation(FUNC-HELP-015)
      if (Args.Is_Option (Arg) or else Args.Is_Flag (Arg))
        and then Args.Effective_Occurrences (Arg, Default_Policy) = Occ.Repeatable
      then
         declare
            Ann : Annotation (Annot_Repeatable);
         begin
            Ann.Text := To_String_Type ("(repeatable)");
            if Natural (Annotation_Vectors.Length (E.Annotations)) < Max_Annotations_Per_Entry then
               Annotation_Vectors.Append (E.Annotations, Ann);
            end if;
         end;
      end if;
      --  1c. Delimiters annotation: the raw declared set, quoted and joined
      --      by the renderers (FUNC-HELP-021).
      if Args.Has_Delimiters (Arg) then
         declare
            Ann : Annotation (Annot_Delimiters);
         begin
            Ann.Text := Args.Get_Delimiters (Arg);
            if Natural (Annotation_Vectors.Length (E.Annotations)) < Max_Annotations_Per_Entry then
               Annotation_Vectors.Append (E.Annotations, Ann);
            end if;
         end;
      end if;
      --  2. Default value annotation (options and visible flag defaults):
      --     the declared default, else the display-only hint
      --     (FUNC-HELP-020).  A counter (Repeatable flag) has no meaningful
      --     default (FUNC-HELP-017).
      if not Args.Is_Flag (Arg)
        or else not (Args.Has_Default_Value_Hidden (Arg)
                     or else Args.Effective_Occurrences (Arg, Default_Policy) = Occ.Repeatable)
      then
         declare
            Def_S : constant String_Type := Args.Get_Default_Display (Arg);
            Ann   : Annotation (Annot_Default_Value);
         begin
            if Length (Def_S) > 0 then
               Ann.Text := Def_S;
               if Natural (Annotation_Vectors.Length (E.Annotations)) < Max_Annotations_Per_Entry then
                  Annotation_Vectors.Append (E.Annotations, Ann);
               end if;
            end if;
         end;
      end if;
      --  3. Allowed values annotation
      --  Prefer the structured per-value form when the entity carries at least
      --  one registered value description (constrained enumerations, FUNC-CE-002);
      --  otherwise fall back to the legacy single-line "Allowed: a, b, c" form.
      declare
         Details : constant Args.Allowed_Value_Details := Args.Get_Allowed_Values_Detailed (Arg.all);
      begin
         if Natural (Args.Allowed_Value_Detail_Vectors.Length (Details)) > 0 then
            declare
               Ann : Annotation (Annot_Allowed_Values_Detailed);
            begin
               Ann.Details := Details;
               if Natural (Annotation_Vectors.Length (E.Annotations)) < Max_Annotations_Per_Entry then
                  Annotation_Vectors.Append (E.Annotations, Ann);
               end if;
            end;
         else
            declare
               Allowed_S : constant String_Type := Args.Get_Allowed_Values_Description (Arg.all);
               Ann       : Annotation (Annot_Allowed_Values);
            begin
               if Length (Allowed_S) > 0 then
                  Ann.Text := Allowed_S;
                  if Natural (Annotation_Vectors.Length (E.Annotations)) < Max_Annotations_Per_Entry then
                     Annotation_Vectors.Append (E.Annotations, Ann);
                  end if;
               end if;
            end;
         end if;
      end;
      --  4. Env annotation — explicit or prefix-derived, via the single
      --     resolution point.  Single source of truth across runtime and
      --     help.  @relation(REQ-ENVPREF-002) @relation(REQ-ENVPREF-001)
      declare
         Effective : constant String_Type :=
           Env.Resolve_Effective_Name
             (Long_Name       => Args.Get_Long_Name (Arg),
              Prefix          => Env_Prefix,
              Env_Name        => Args.Get_Env_Name (Arg),
              Env_Is_Explicit => Args.Is_Env_Explicit (Arg));
      begin
         if Length (Effective) > 0 then
            declare
               Ann : Annotation (Annot_Env);
            begin
               Ann.Env_Name := Effective;
               Ann.Is_Sensitive := Args.Is_Sensitive (Arg);
               Ann.Allow_Empty := Args.Has_Allow_Empty_Env (Arg);
               Ann.Hide_Name := Hide_Env_Name;
               if Natural (Annotation_Vectors.Length (E.Annotations)) < Max_Annotations_Per_Entry then
                  Annotation_Vectors.Append (E.Annotations, Ann);
               end if;
            end;
         end if;
      end;
      --  5. Deprecated annotation
      if Args.Is_Deprecated (Arg) then
         declare
            Ann : Annotation (Annot_Deprecated);
         begin
            --  §4.6.J: deprecation messages are application-owned text
            --  (ctxt "app-text").
            Ann.Text := I18n_Calls.Tr (Args.Get_Deprecation_Message (Arg), "app-text");
            if Natural (Annotation_Vectors.Length (E.Annotations)) < Max_Annotations_Per_Entry then
               Annotation_Vectors.Append (E.Annotations, Ann);
            end if;
         end;
      end if;
   end Build_Annotations;

   --  Build the Section_Options content (fully populated group list).
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-009) @relation(FUNC-HELP-012)
   function Build_Options_Section
     (Root_Cmd : Root.Root_Command_Access; Target_Cmd_Id : Cmd.Command_Id) return Help_Section
   is
      type Group_List_Ptr is access Group_List;

      Groups    : Group_List (Max_Groups_Per_Section);
      Target    : constant Cmd.Command_Id := Target_Cmd_Id;
      Is_Root_C : constant Boolean := Target_Cmd_Id = Root.Get_Command_Id (Root_Cmd);

      --  Built-in flag descriptions (§4.6.C, ctxt "builtin-description"):
      --  msgid = the canonical en-US source from Aclida.Defaults.Config.
      Builtin_Help_Long    : constant String_Type := To_String_Type ("help");
      Builtin_Help_Desc    : constant String_Type :=
        I18n_Calls.Tr (Aclida.Defaults.Config.Builtin_Help_Description.all, "builtin-description");
      Builtin_Version_Long : constant String_Type := To_String_Type ("version");
      Builtin_Version_Desc : constant String_Type :=
        I18n_Calls.Tr (Aclida.Defaults.Config.Builtin_Version_Description.all, "builtin-description");

      --  Conflict-resolved short names, as the parser accepts them
      --  (FUNC-HELP-017, FUNC-PARSE-027).
      Help_Short    : constant Character_Type := Root.Builtin_Help_Short_Name (Root_Cmd);
      Version_Short : constant Character_Type := Root.Builtin_Version_Short_Name (Root_Cmd);
      No_Short      : constant Character_Type := Character_Type'Val (0);

      N : constant Natural := Root.Get_Custom_Arg_Count (Root_Cmd, Target);

   begin
      --  Collect user-defined options/flags.
      for I in 1 .. N loop
         declare
            A : constant Args.Argument_Access := Root.Get_Custom_Arg (Root_Cmd, Target, I);
         begin
            if not Args.Is_Hidden (A) and then not Args.Is_Argument (A) then
               declare
                  Cat_Ref     : constant Args.Category_Access := Args.Get_Category (A);
                  --  Application-owned text copied into the Help IR
                  --  (§4.6.J, ctxt "app-text"): category name/description.
                  Category    : constant String_Type :=
                    (if Cat_Ref /= null then I18n_Calls.Tr (Cat_Ref.Name, "app-text") else Empty_String);
                  Description : constant String_Type :=
                    (if Cat_Ref /= null then I18n_Calls.Tr (Cat_Ref.Description, "app-text") else Empty_String);
                  Priority    : constant Integer :=
                    (if Length (Category) > 0
                     then Root.Get_Option_Category_Display_Priority (Root_Cmd, Category)
                     else 0);
                  E           : Definition_Entry;
               begin
                  E.Left_Column := Build_Left_Column (A, Root.Get_Default_Occurrence_Policy (Root_Cmd));
                  --  §4.6.J: option descriptions translate like any
                  --  Right_Column (identifier-like left columns do not).
                  E.Right_Column := I18n_Calls.Tr (Args.Get_Description (A), "app-text");
                  E.Is_Hidden := False;
                  E.Is_Deprecated := Args.Is_Deprecated (A);
                  Build_Annotations
                    (A,
                     E,
                     Root.Get_Env_Prefix (Root_Cmd),
                     Default_Policy => Root.Get_Default_Occurrence_Policy (Root_Cmd));
                  Append_Group_Entry (Groups, Category, Description, Priority, E);
               end;
            end if;
         end;
      end loop;

      --  Add built-in flags to the uncategorised group.
      declare
         Help_E    : Definition_Entry;
         Version_E : Definition_Entry;
      begin
         Help_E.Left_Column :=
           To_String_Type ("-") & From_Character (Help_Short) & To_String_Type (", --") & Builtin_Help_Long;
         Help_E.Right_Column := Builtin_Help_Desc;
         Help_E.Is_Hidden := False;
         Help_E.Is_Deprecated := False;
         Append_Group_Entry (Groups, Empty_String, Empty_String, 0, Help_E);

         if Is_Root_C then
            Version_E.Left_Column :=
              (if Version_Short = No_Short
               then To_String_Type ("--") & Builtin_Version_Long
               else
                 To_String_Type ("-")
                 & From_Character (Version_Short)
                 & To_String_Type (", --")
                 & Builtin_Version_Long);
            Version_E.Right_Column := Builtin_Version_Desc;
            Version_E.Is_Hidden := False;
            Version_E.Is_Deprecated := False;
            Append_Group_Entry (Groups, Empty_String, Empty_String, 0, Version_E);
         end if;
      end;

      declare
         type Section_Ptr is access Help_Section;
         Sorted_Groups : constant Group_List := Sort_Groups (Groups);
         Grps_Ptr      : constant Group_List_Ptr := new Group_List (Max_Groups_Per_Section);
         Sec_Ptr       : Section_Ptr;
         Count         : constant Natural := Natural (Group_Vectors.Length (Sorted_Groups));
      begin
         for I in 1 .. Count loop
            Group_Vectors.Append (Grps_Ptr.all, Group_Vectors.Element (Sorted_Groups, I));
         end loop;
         Sec_Ptr :=
           new Help_Section'
             (Kind        => Section_Options,
              Title       => I18n_Calls.Tr (Aclida.Defaults.Config.Title_Options.all, "section-title"),
              Description => Empty_String,
              Visible     => True,
              Content     => (Kind => Content_Group_List, Groups => Grps_Ptr.all));
         return Sec_Ptr.all;
      end;
   end Build_Options_Section;

   --  Build the Section_Inherited_Options content: the inheritable options
   --  and flags of the ancestors of Target_Cmd_Id, nearest ancestor first,
   --  those the command or a nearer ancestor declares left out (the parse
   --  binding of FUNC-PARSE-027).  Invisible for the root, when disabled or
   --  when empty.
   --  @relation(FUNC-HELP-018)
   function Build_Inherited_Options_Section
     (Root_Cmd : Root.Root_Command_Access; Registry : Cmd.Command_Registry; Target_Cmd_Id : Cmd.Command_Id)
      return Help_Section
   is
      type Group_List_Ptr is access Group_List;
      type Section_Ptr is access Help_Section;

      Grps_Ptr : constant Group_List_Ptr := new Group_List (Max_Groups_Per_Section);
      Found    : Boolean := False;

      function Invisible_Section return Help_Section is
         Ptr : constant Section_Ptr :=
           new Help_Section'
             (Kind        => Section_Inherited_Options,
              Title       => Empty_String,
              Description => Empty_String,
              Visible     => False,
              Content     => (Kind => Content_Free_Text, Text => Empty_String, Wrap_On_Render => False));
      begin
         return Ptr.all;
      end Invisible_Section;

      --  An option or flag the help lists (positionals and hidden ones are
      --  not).
      function Is_Listed (A : Args.Argument_Access) return Boolean
      is (not Args.Is_Hidden (A) and then not Args.Is_Argument (A));

      function Same_Name (A, B : Args.Argument_Access) return Boolean
      is (if Length (Args.Get_Long_Name (A)) > 0
          then Args.Get_Long_Name (A) = Args.Get_Long_Name (B)
          else Args.Get_Short_Name (A) = Args.Get_Short_Name (B));

      --  True when command Id declares an option named like A; with
      --  Inheritable_Only, only its inheritable ones count.
      function Declares (Id : Cmd.Command_Id; A : Args.Argument_Access; Inheritable_Only : Boolean) return Boolean is
      begin
         for I in 1 .. Root.Get_Custom_Arg_Count (Root_Cmd, Id) loop
            declare
               B : constant Args.Argument_Access := Root.Get_Custom_Arg (Root_Cmd, Id, I);
            begin
               if Is_Listed (B)
                 and then (not Inheritable_Only or else Args.Is_Inheritable (B))
                 and then Same_Name (A, B)
               then
                  return True;
               end if;
            end;
         end loop;
         return False;
      end Declares;

      --  True when an ancestor strictly between Target_Cmd_Id and Ancestor
      --  already contributes an option named like A.
      function Nearer_Contributes (Ancestor : Cmd.Command_Id; A : Args.Argument_Access) return Boolean is
         Id : Cmd.Command_Id_Extended := Cmd.Get_Parent_Command (Registry, Target_Cmd_Id);
      begin
         while Id /= Cmd.No_Command and then Id /= Ancestor loop
            if Declares (Id, A, Inheritable_Only => True) then
               return True;
            end if;
            Id := Cmd.Get_Parent_Command (Registry, Id);
         end loop;
         return False;
      end Nearer_Contributes;

      Ancestor : Cmd.Command_Id_Extended := Cmd.Get_Parent_Command (Registry, Target_Cmd_Id);
   begin
      if Ancestor = Cmd.No_Command or else not Root.Has_Show_Inherited_Options (Root_Cmd) then
         return Invisible_Section;
      end if;

      while Ancestor /= Cmd.No_Command loop
         for I in 1 .. Root.Get_Custom_Arg_Count (Root_Cmd, Ancestor) loop
            declare
               A : constant Args.Argument_Access := Root.Get_Custom_Arg (Root_Cmd, Ancestor, I);
            begin
               if Is_Listed (A)
                 and then Args.Is_Inheritable (A)
                 and then not Declares (Target_Cmd_Id, A, Inheritable_Only => False)
                 and then not Nearer_Contributes (Ancestor, A)
               then
                  declare
                     E : Definition_Entry;
                  begin
                     E.Left_Column := Build_Left_Column (A, Root.Get_Default_Occurrence_Policy (Root_Cmd));
                     E.Right_Column := I18n_Calls.Tr (Args.Get_Description (A), "app-text");
                     E.Is_Hidden := False;
                     E.Is_Deprecated := Args.Is_Deprecated (A);
                     Build_Annotations
                       (A,
                        E,
                        Root.Get_Env_Prefix (Root_Cmd),
                        Default_Policy => Root.Get_Default_Occurrence_Policy (Root_Cmd));
                     Append_Group_Entry (Grps_Ptr.all, Empty_String, Empty_String, 0, E);
                     Found := True;
                  end;
               end if;
            end;
         end loop;
         Ancestor := Cmd.Get_Parent_Command (Registry, Ancestor);
      end loop;

      if not Found then
         return Invisible_Section;
      end if;

      declare
         Sec_Ptr : constant Section_Ptr :=
           new Help_Section'
             (Kind        => Section_Inherited_Options,
              Title       => I18n_Calls.Tr (Aclida.Defaults.Config.Title_Inherited_Options.all, "section-title"),
              Description => Empty_String,
              Visible     => True,
              Content     => (Kind => Content_Group_List, Groups => Grps_Ptr.all));
      begin
         return Sec_Ptr.all;
      end;
   end Build_Inherited_Options_Section;

   function Build_Positional_Arguments_Section
     (Root_Cmd : Root.Root_Command_Access; Target_Cmd_Id : Cmd.Command_Id) return Help_Section
   is
      type Def_List_Ptr is access Definition_List;
      type Help_Section_Ptr is access Help_Section;

      Entries_Ptr : constant Def_List_Ptr := new Definition_List (Max_Entries_Per_Section);
      N           : constant Natural := Root.Get_Custom_Arg_Count (Root_Cmd, Target_Cmd_Id);
   begin
      for I in 1 .. N loop
         declare
            A : constant Args.Argument_Access := Root.Get_Custom_Arg (Root_Cmd, Target_Cmd_Id, I);
         begin
            if Args.Is_Argument (A) and then not Args.Is_Hidden (A) then
               declare
                  E : Definition_Entry;
               begin
                  E.Left_Column := Build_Positional_Placeholder (A);
                  --  §4.6.J: argument descriptions translate like any
                  --  Right_Column.
                  E.Right_Column := I18n_Calls.Tr (Args.Get_Description (A), "app-text");
                  E.Is_Hidden := False;
                  E.Is_Deprecated := Args.Is_Deprecated (A);
                  Build_Annotations
                    (A,
                     E,
                     Root.Get_Env_Prefix (Root_Cmd),
                     Default_Policy => Root.Get_Default_Occurrence_Policy (Root_Cmd));

                  if Natural (Definition_Vectors.Length (Entries_Ptr.all)) < Max_Entries_Per_Section then
                     Definition_Vectors.Append (Entries_Ptr.all, E);
                  end if;
               end;
            end if;
         end;
      end loop;

      if Natural (Definition_Vectors.Length (Entries_Ptr.all)) = 0 then
         return
           (Kind        => Section_Positional_Arguments,
            Title       => Empty_String,
            Description => Empty_String,
            Visible     => False,
            Content     => (Kind => Content_Free_Text, Text => Empty_String, Wrap_On_Render => False));
      end if;

      declare
         Sec_Ptr : constant Help_Section_Ptr :=
           new Help_Section'
             (Kind        => Section_Positional_Arguments,
              Title       => I18n_Calls.Tr (Aclida.Defaults.Config.Title_Arguments.all, "section-title"),
              Description => Empty_String,
              Visible     => True,
              Content     => (Kind => Content_Definition_List, Entries => Entries_Ptr.all));
      begin
         return Sec_Ptr.all;
      end;
   end Build_Positional_Arguments_Section;

   --  Build the section for a given kind from command data.
   --  Returns a section record; Visible = False when kind not applicable.
   function Build_Section
     (Kind     : Section_Kind;
      Root_Cmd : Root.Root_Command_Access;
      The_Cmd  : Cmd.Command;
      Cmd_Id   : Cmd.Command_Id;
      Registry : Cmd.Command_Registry;
      Path_Str : String;
      Is_Root  : Boolean) return Help_Section
   is
      type Help_Section_Ptr is access Help_Section;

      function Invisible_Section return Help_Section is
         Ptr : constant Help_Section_Ptr :=
           new Help_Section'
             (Kind        => Kind,
              Title       => Empty_String,
              Description => Empty_String,
              Visible     => False,
              Content     => (Kind => Content_Free_Text, Text => Empty_String, Wrap_On_Render => False));
      begin
         return Ptr.all;
      end Invisible_Section;
   begin
      case Kind is

         when Section_Header                =>
            if not Is_Root then
               return Invisible_Section;
            end if;
            declare
               --  Deno-style header (§4.2.1 Pass A revision):
               --      <name>: <short description>
               --      version: <X.Y.Z>
               --      authors: <A, B, C>
               --  Lines after the first are emitted only when their content is
               --  non-empty.  The long description, when present, is rendered
               --  by Section_Description above the usage line.
               Name_S  : constant String_Type := Root.Get_Name (Root_Cmd);
               Ver_S   : constant String_Type := Root.Get_Version (Root_Cmd);
               --  §4.6.J: the short description is application-owned text
               --  (ctxt "app-text").
               Desc_S  : constant String_Type := I18n_Calls.Tr (Cmd.Get_Description (The_Cmd), "app-text");
               Authors : constant Args.String_Type_Array := Root.Get_Authors (Root_Cmd);
               Caps    : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
               LF_S    : constant String_Type := To_String_Type ([1 => ASCII.LF]);
               Space_S : constant String_Type := To_String_Type (" ");
               Text    : String_Type := Empty_String;
            begin
               --  Line 1: <name>[: <short description>]
               Text := Aclida.Style.Render (Aclida.Defaults.Help_Styles.Command_Name, Name_S, Caps);
               if Length (Desc_S) > 0 then
                  Text := Text & To_String_Type (": ") & Desc_S;
               end if;

               --  Line 2: version: <version>  (§4.6.B, ctxt "header-label")
               if Length (Ver_S) > 0 then
                  Text :=
                    Text
                    & LF_S
                    & Aclida.Style.Render
                        (Aclida.Defaults.Help_Styles.Section_Header,
                         I18n_Calls.Tr (To_String_Type ("version:"), "header-label"),
                         Caps)
                    & Space_S
                    & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Number_Value, Ver_S, Caps);
               end if;

               --  Line 3: authors: <A, B, C>
               if Authors'Length > 0 then
                  declare
                     Authors_List : String_Type := Empty_String;
                  begin
                     for I in Authors'Range loop
                        if I > Authors'First then
                           Authors_List := Authors_List & To_String_Type (", ");
                        end if;
                        Authors_List := Authors_List & Authors (I);
                     end loop;
                     Text :=
                       Text
                       & LF_S
                       & Aclida.Style.Render
                           (Aclida.Defaults.Help_Styles.Section_Header,
                            I18n_Calls.Tr (To_String_Type ("authors:"), "header-label"),
                            Caps)
                       & Space_S
                       & Authors_List;
                  end;
               end if;

               return
                 (Kind        => Section_Header,
                  Title       => Empty_String,
                  Description => Empty_String,
                  Visible     => True,
                  Content     => (Kind => Content_Free_Text, Text => Text, Wrap_On_Render => True));
            end;

         when Section_Usage                 =>
            declare
               Has_Sub          : constant Boolean := Cmd.Has_Subcommands (The_Cmd);
               Show_Positionals : constant Boolean := Command_Has_Registered_Positionals (Root_Cmd, Cmd_Id);
               Name_Str         : constant String_Type := Root.Get_Name (Root_Cmd);
               Caps             : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
               Path_Or_Name     : constant String_Type :=
                 (if Path_Str'Length > 0 then To_String_Type (Path_Str) else Name_Str);
               --  §4.6.B: usage prefix (ctxt "usage-prefix") and usage tags
               --  (ctxt "usage-tag").  The tags' identity rendering keeps
               --  today's bracket/word style split (brackets are syntax);
               --  a callback translates the whole "[OPTIONS]"/"[COMMAND]"
               --  msgid and the result is rendered verbatim in the tag
               --  style (D4 canonical-template rule).
               Prefix           : constant String_Type :=
                 Aclida.Style.Render
                   (Aclida.Defaults.Help_Styles.Section_Header,
                    I18n_Calls.Tr (To_String_Type ("Usage:"), "usage-prefix"),
                    Caps)
                 & To_String_Type (" ")
                 & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Command_Name, Path_Or_Name, Caps);
               Open_Br          : constant String_Type :=
                 Aclida.Style.Render (Aclida.Defaults.Help_Styles.Placeholder_Delimiter, To_String_Type ("["), Caps);
               Close_Br         : constant String_Type :=
                 Aclida.Style.Render (Aclida.Defaults.Help_Styles.Placeholder_Delimiter, To_String_Type ("]"), Caps);
               Opts_Tag         : constant String_Type :=
                 (if Aclida.CLI.I18n.Active_Translation_Installed
                  then
                    Aclida.Style.Render
                      (Aclida.Defaults.Help_Styles.Literal,
                       I18n_Calls.Tr (To_String_Type ("[OPTIONS]"), "usage-tag"),
                       Caps)
                  else
                    Open_Br
                    & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Literal, To_String_Type ("OPTIONS"), Caps)
                    & Close_Br);
               Cmd_Tag          : constant String_Type :=
                 (if Aclida.CLI.I18n.Active_Translation_Installed
                  then
                    Aclida.Style.Render
                      (Aclida.Defaults.Help_Styles.Literal,
                       I18n_Calls.Tr (To_String_Type ("[COMMAND]"), "usage-tag"),
                       Caps)
                  else
                    Open_Br
                    & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Command_Name, To_String_Type ("COMMAND"), Caps)
                    & Close_Br);
               N                : constant Natural := Root.Get_Custom_Arg_Count (Root_Cmd, Cmd_Id);
               Usage_Text       : String_Type := Empty_String;

               procedure Append_Text (Text : String_Type) is
               begin
                  Usage_Text := Usage_Text & Text;
               end Append_Text;

               function Style_Positional (S : String_Type) return String_Type is
                  --  Inspect bracket characters via Element/Slice so the
                  --  Unicode content between delimiters (e.g. the U+2026
                  --  variadic ellipsis) survives non-Latin-1 backends.
                  Len      : constant Natural := Length (S);
                  Is_Open  : constant Boolean :=
                    Len > 0
                    and then (Character_Type'Pos (Element (S, 1)) = Character'Pos ('<')
                              or else Character_Type'Pos (Element (S, 1)) = Character'Pos ('['));
                  Is_Close : constant Boolean :=
                    Len > 0
                    and then (Character_Type'Pos (Element (S, Len)) = Character'Pos ('>')
                              or else Character_Type'Pos (Element (S, Len)) = Character'Pos (']'));
               begin
                  if Len >= 2 and then Is_Open and then Is_Close then
                     declare
                        Open    : constant String_Type := Slice (S, 1, 1);
                        Content : constant String_Type := Slice (S, 2, Len - 1);
                        Close   : constant String_Type := Slice (S, Len, Len);
                     begin
                        return
                          Aclida.Style.Render (Aclida.Defaults.Help_Styles.Placeholder_Delimiter, Open, Caps)
                          & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Placeholder, Content, Caps)
                          & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Placeholder_Delimiter, Close, Caps);
                     end;
                  else
                     return Aclida.Style.Render (Aclida.Defaults.Help_Styles.Placeholder, S, Caps);
                  end if;
               end Style_Positional;
            begin
               Append_Text (Prefix);
               Append_Text (To_String_Type (" ") & Opts_Tag);
               if Has_Sub then
                  Append_Text (To_String_Type (" ") & Cmd_Tag);
               end if;

               if Show_Positionals then
                  for I in 1 .. N loop
                     declare
                        A : constant Args.Argument_Access := Root.Get_Custom_Arg (Root_Cmd, Cmd_Id, I);
                     begin
                        if Args.Is_Argument (A) and then not Args.Is_Hidden (A) then
                           Append_Text (To_String_Type (" ") & Style_Positional (Build_Positional_Placeholder (A)));
                        end if;
                     end;
                  end loop;
               end if;

               return
                 (Kind        => Section_Usage,
                  Title       => Empty_String,
                  Description => Empty_String,
                  Visible     => True,
                  Content     => (Kind => Content_Free_Text, Text => Usage_Text, Wrap_On_Render => False));
            end;

         when Section_Description           =>
            declare
               Desc : String_Type;
            begin
               if Cmd.Has_Long_Description (The_Cmd) then
                  --  §4.6.J: long descriptions are application-owned text
                  Desc := I18n_Calls.Tr (Cmd.Get_Long_Description (The_Cmd), "app-text");
               elsif not Is_Root then
                  --  For the root command, the short description already
                  --  appears on the first line of Section_Header.  Sub-commands
                  --  fall back to the short description as before.
                  Desc := I18n_Calls.Tr (Cmd.Get_Description (The_Cmd), "app-text");
               end if;
               --  A deprecated command says so in its own help, as in the
               --  command lists: "(DEPRECATED: <message>) <description>"
               --  (KI-034).  @relation(FUNC-DIAG-012)
               if Cmd.Is_Deprecated (The_Cmd) then
                  declare
                     Label   : constant String_Type :=
                       I18n_Calls.Tr (Aclida.Defaults.Config.Deprecated_Label.all, "annotation");
                     Message : constant String_Type :=
                       I18n_Calls.Tr (Cmd.Get_Deprecation_Message (The_Cmd), "app-text");
                     Inner   : constant String_Type :=
                       (if Length (Message) > 0 then Label & To_String_Type (": ") & Message else Label);
                     Notice  : constant String_Type :=
                       I18n_Calls.Tr_Template
                         (Msgid   => "({0})",
                          Ctxt    => "annotation",
                          Params  => [1 => Inner],
                          Default => To_String_Type ("(") & Inner & To_String_Type (")"));
                  begin
                     Desc := (if Length (Desc) > 0 then Notice & To_String_Type (" ") & Desc else Notice);
                  end;
               end if;
               if Length (Desc) = 0 then
                  return Invisible_Section;
               end if;
               return
                 (Kind        => Section_Description,
                  Title       => Empty_String,
                  Description => Empty_String,
                  Visible     => True,
                  Content     => (Kind => Content_Free_Text, Text => Desc, Wrap_On_Render => True));
            end;

         when Section_Positional_Arguments  =>
            if not Command_Has_Registered_Positionals (Root_Cmd, Cmd_Id) then
               return Invisible_Section;
            end if;
            declare
               type Help_Section_Ptr is access Help_Section;
               Sec_Ptr : constant Help_Section_Ptr :=
                 new Help_Section'(Build_Positional_Arguments_Section (Root_Cmd, Cmd_Id));
            begin
               return Sec_Ptr.all;
            end;

         when Section_Options               =>
            --  Fully populated options section (§4.2.2 Pass A).
            declare
               type Help_Section_Ptr is access Help_Section;
               Sid     : constant Cmd.Command_Id := Cmd_Id;
               Sec_Ptr : constant Help_Section_Ptr := new Help_Section'(Build_Options_Section (Root_Cmd, Sid));
            begin
               return Sec_Ptr.all;
            end;

         when Section_Inherited_Options     =>
            declare
               Sec_Ptr : constant Help_Section_Ptr :=
                 new Help_Section'(Build_Inherited_Options_Section (Root_Cmd, Registry, Cmd_Id));
            begin
               return Sec_Ptr.all;
            end;

         when Section_Examples              =>
            --  Usage examples: command line verbatim, description as
            --  application text (§4.6.J).  @relation(FUNC-HELP-019)
            declare
               type Def_List_Ptr is access Definition_List;
               Examples    : constant Example_Vector := Root.Get_Examples (Root_Cmd, Cmd_Id);
               Entries_Ptr : constant Def_List_Ptr := new Definition_List (Max_Entries_Per_Section);
            begin
               if Example_Count (Examples) = 0 then
                  return Invisible_Section;
               end if;
               for I in 1 .. Example_Count (Examples) loop
                  declare
                     Ex : constant Example_Entry := Example_Vectors.Element (Examples, I);
                     E  : Definition_Entry;
                  begin
                     E.Left_Column := Ex.Command;
                     E.Right_Column := I18n_Calls.Tr (Ex.Description, "app-text");
                     E.Is_Hidden := False;
                     E.Is_Deprecated := False;
                     if Natural (Definition_Vectors.Length (Entries_Ptr.all)) < Max_Entries_Per_Section then
                        Definition_Vectors.Append (Entries_Ptr.all, E);
                     end if;
                  end;
               end loop;
               declare
                  Sec_Ptr : constant Help_Section_Ptr :=
                    new Help_Section'
                      (Kind        => Section_Examples,
                       Title       => I18n_Calls.Tr (Aclida.Defaults.Config.Title_Examples.all, "section-title"),
                       Description => Empty_String,
                       Visible     => True,
                       Content     => (Kind => Content_Definition_List, Entries => Entries_Ptr.all));
               begin
                  return Sec_Ptr.all;
               end;
            end;

         when Section_Subcommands           =>
            if not Cmd.Has_Subcommands (The_Cmd) then
               return Invisible_Section;
            end if;
            declare
               type Group_List_Ptr is access Group_List;

               Sub_N      : constant Natural := Cmd.Subcommand_Count (The_Cmd);
               Raw_Groups : Group_List (Max_Groups_Per_Section);
               Grps_Ptr   : constant Group_List_Ptr := new Group_List (Max_Groups_Per_Section);
            begin
               for J in 1 .. Sub_N loop
                  declare
                     Sid : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Cmd, J);
                     Sc  : constant Cmd.Command := Cmd.Get_Command (Registry, Sid);
                  begin
                     if not Cmd.Is_Hidden (Sc) and then not Cmd.Is_Topic_Mode (Sc) then
                        --  Topics are excluded here: they are listed
                        --  separately in their own Section_Topics
                        --  (REQ-TOPIC-005, REQ-TOPIC-006).
                        declare
                           Cat_Ref     : constant Args.Category_Access := Cmd.Get_Category (Sc);
                           --  §4.6.J: category names/descriptions (app-text).
                           Category    : constant String_Type :=
                             (if Cat_Ref /= null then I18n_Calls.Tr (Cat_Ref.Name, "app-text") else Empty_String);
                           Description : constant String_Type :=
                             (if Cat_Ref /= null
                              then I18n_Calls.Tr (Cat_Ref.Description, "app-text")
                              else Empty_String);
                           Priority    : constant Integer :=
                             (if Length (Category) > 0
                              then Root.Get_Command_Category_Display_Priority (Root_Cmd, Category)
                              else 0);
                           E           : Definition_Entry;
                        begin
                           E.Left_Column := Cmd.Get_Name (Sc);
                           E.Right_Column := I18n_Calls.Tr (Cmd.Get_Description (Sc), "app-text");
                           E.Is_Hidden := False;
                           E.Is_Deprecated := Cmd.Is_Deprecated (Sc);
                           if Cmd.Is_Deprecated (Sc) then
                              declare
                                 Ann : Annotation (Annot_Deprecated);
                              begin
                                 --  §4.6.J: deprecation messages (app-text).
                                 Ann.Text := I18n_Calls.Tr (Cmd.Get_Deprecation_Message (Sc), "app-text");
                                 if Natural (Annotation_Vectors.Length (E.Annotations)) < Max_Annotations_Per_Entry then
                                    Annotation_Vectors.Append (E.Annotations, Ann);
                                 end if;
                              end;
                           end if;
                           Append_Group_Entry (Raw_Groups, Category, Description, Priority, E);
                        end;
                     end if;
                  end;
               end loop;

               declare
                  type Help_Section_Ptr is access Help_Section;
                  Sorted : constant Group_List := Sort_Groups (Raw_Groups);
                  Count  : constant Natural := Natural (Group_Vectors.Length (Sorted));
               begin
                  for I in 1 .. Count loop
                     Group_Vectors.Append (Grps_Ptr.all, Group_Vectors.Element (Sorted, I));
                  end loop;

                  declare
                     Sec_Ptr : constant Help_Section_Ptr :=
                       new Help_Section'
                         (Kind        => Section_Subcommands,
                          Title       => I18n_Calls.Tr (Aclida.Defaults.Config.Title_Commands.all, "section-title"),
                          Description => Empty_String,
                          Visible     => True,
                          Content     => (Kind => Content_Group_List, Groups => Grps_Ptr.all));
                  begin
                     return Sec_Ptr.all;
                  end;
               end;
            end;

         when Section_Epilogue              =>
            if not Is_Root then
               return Invisible_Section;
            end if;
            declare
               --  §4.6.J: epilogue is application-owned text (app-text).
               Epi : constant String_Type := I18n_Calls.Tr (Root.Get_Epilogue (Root_Cmd), "app-text");
            begin
               if Length (Epi) = 0 then
                  return Invisible_Section;
               end if;
               return
                 (Kind        => Section_Epilogue,
                  Title       => Empty_String,
                  Description => Empty_String,
                  Visible     => True,
                  Content     => (Kind => Content_Free_Text, Text => Epi, Wrap_On_Render => True));
            end;

         when Section_Environment_Variables =>
            --  Only emit when explicitly enabled via Set_Env_Section_In_Help.
            --  Pass 1: CLI options/flags with explicit or derivable env names.
            --  Pass 2: Standalone env entities from Add_Environment_Variable.
            --  @relation(FUNC-ENV-010)
            if not Root.Get_Env_Section_In_Help (Root_Cmd) then
               return Invisible_Section;
            end if;
            declare
               type Group_List_Ptr is access Group_List;
               N_Custom   : constant Natural := Root.Get_Custom_Arg_Count (Root_Cmd, Cmd_Id);
               N_Entities : constant Natural := Root.Get_Env_Entity_Count (Root_Cmd);
               Env_Prefix : constant String_Type := Root.Get_Env_Prefix (Root_Cmd);
               Raw_Groups : Group_List (Max_Groups_Per_Section);
               Grps_Ptr   : constant Group_List_Ptr := new Group_List (Max_Groups_Per_Section);
            begin
               --  Pass 1: CLI args/options that carry an explicit or derivable env name.
               --  Only shown when Show_Option_Env_In_Env_Section is enabled — these
               --  names already appear via [env: NAME] in the Options section.
               if Root.Get_Show_Option_Env_In_Env_Section (Root_Cmd) then
                  for I in 1 .. N_Custom loop
                     declare
                        A         : constant Args.Argument_Access := Root.Get_Custom_Arg (Root_Cmd, Cmd_Id, I);
                        --  Single resolution point: the section lists exactly the
                        --  names the runtime binder reads — explicit mappings
                        --  as-is, derived only when prefix and long name exist.
                        --  @relation(REQ-ENVPREF-002) @relation(REQ-ENVPREF-001)
                        Effective : constant String_Type :=
                          Env.Resolve_Effective_Name
                            (Long_Name       => Args.Get_Long_Name (A),
                             Prefix          => Env_Prefix,
                             Env_Name        => Args.Get_Env_Name (A),
                             Env_Is_Explicit => Args.Is_Env_Explicit (A));
                     begin
                        if Length (Effective) > 0 then
                           declare
                              E : Definition_Entry;
                           begin
                              E.Left_Column := Effective;
                              --  Identifier-like: "--" + flag name is NOT
                              --  translatable (tech-spec §3.2 / §4.6.J).
                              E.Right_Column := To_String_Type ("--") & Args.Get_Long_Name (A);
                              E.Is_Hidden := False;
                              E.Is_Deprecated := False;
                              --  Pseudo-category title copied into the group
                              --  (§4.6.J: Section_Group.Title, ctxt "app-text").
                              Append_Group_Entry
                                (Raw_Groups,
                                 I18n_Calls.Tr (To_String_Type ("Options"), "app-text"),
                                 Empty_String,
                                 0,
                                 E);
                           end;
                        end if;
                     end;
                  end loop;
               end if;

               --  Pass 2: Standalone env entities registered via
               --  Add_Environment_Variable that are in scope on this
               --  command (FUNC-ENV-014): the inheritable ones of each
               --  ancestor, root first, then the command's own ones;
               --  declaration order within one command.
               --  @relation(FUNC-ENV-014)
               declare
                  type Chain_Array is array (1 .. Cmd.Max_Commands) of Cmd.Command_Id;
                  Chain       : Chain_Array := [others => Cmd_Id];
                  Chain_Count : Natural := 1;
                  Current     : Cmd.Command_Id_Extended := Cmd.Get_Parent_Command (Registry, Cmd_Id);
               begin
                  --  Chain (1) = Cmd_Id, then its ancestors; bounded walk
                  --  (the registry rejects cycles, the bound keeps it total).
                  while Current /= Cmd.No_Command
                    and then Chain_Count < Chain'Last
                    and then Natural (Current) <= Cmd.Command_Count (Registry)
                  loop
                     Chain_Count := Chain_Count + 1;
                     Chain (Chain_Count) := Current;
                     Current := Cmd.Get_Parent_Command (Registry, Current);
                  end loop;

                  for Level in reverse 1 .. Chain_Count loop
                     for I in 1 .. N_Entities loop
                        if Root.Get_Env_Entity_Owner (Root_Cmd, I) = Chain (Level)
                          and then (Level = 1 or else Root.Is_Env_Entity_Inheritable (Root_Cmd, I))
                        then
                           declare
                              A           : constant Args.Argument_Access := Root.Get_Env_Entity (Root_Cmd, I);
                              Cat_Ref     : constant Args.Category_Access := Args.Get_Category (A);
                              --  §4.6.J: category names/descriptions (app-text).
                              Category    : constant String_Type :=
                                (if Cat_Ref /= null then I18n_Calls.Tr (Cat_Ref.Name, "app-text") else Empty_String);
                              Description : constant String_Type :=
                                (if Cat_Ref /= null
                                 then I18n_Calls.Tr (Cat_Ref.Description, "app-text")
                                 else Empty_String);
                              E           : Definition_Entry;
                           begin
                              if not Args.Is_Hidden (A) then
                                 E.Left_Column := Args.Get_Env_Name (A);
                                 --  §4.6.J: env-var descriptions (app-text).
                                 E.Right_Column := I18n_Calls.Tr (Args.Get_Description (A), "app-text");
                                 E.Is_Hidden := False;
                                 E.Is_Deprecated := False;
                                 Build_Annotations (A, E, Hide_Env_Name => True);
                                 Append_Group_Entry (Raw_Groups, Category, Description, 0, E);
                              end if;
                           end;
                        end if;
                     end loop;
                  end loop;
               end;

               if Natural (Group_Vectors.Length (Raw_Groups)) = 0 then
                  return Invisible_Section;
               end if;

               declare
                  type Help_Section_Ptr2 is access Help_Section;
                  Sorted : constant Group_List := Sort_Groups (Raw_Groups);
                  Count  : constant Natural := Natural (Group_Vectors.Length (Sorted));
               begin
                  for I in 1 .. Count loop
                     Group_Vectors.Append (Grps_Ptr.all, Group_Vectors.Element (Sorted, I));
                  end loop;

                  declare
                     Sec_Ptr : constant Help_Section_Ptr2 :=
                       new Help_Section'
                         (Kind        => Section_Environment_Variables,
                          Title       => I18n_Calls.Tr (Aclida.Defaults.Config.Title_Environment.all, "section-title"),
                          Description => Empty_String,
                          Visible     => True,
                          Content     => (Kind => Content_Group_List, Groups => Grps_Ptr.all));
                  begin
                     return Sec_Ptr.all;
                  end;
               end;
            end;

         when Section_Exit_Codes            =>
            --  Declared exit codes  @relation(REQ-EXIT-006) @relation(REQ-EXIT-002)
            --  Per-command surface only: the entries come from THIS command's
            --  Command record — no ancestor inheritance (REQ-EXIT-005).  When
            --  nothing is declared the section is omitted entirely, keeping
            --  every existing help output byte-identical (opt-in surface).
            --
            --  Builder emits entries in ascending numeric code order,
            --  regardless of declaration order (deterministic output);
            --  duplicates cannot occur (Add_Exit_Code replacement semantics).
            declare
               type Help_Section_PtrX is access Help_Section;
               type Def_List_PtrX is access Definition_List;
               Count       : constant Natural := Cmd.Get_Exit_Code_Count (The_Cmd);
               Sorted      : Cmd.Exit_Code_Entry_Array (1 .. Cmd.Max_Exit_Codes);
               Entries_Ptr : constant Def_List_PtrX := new Definition_List (Max_Entries_Per_Section);
            begin
               if Count = 0 then
                  return Invisible_Section;
               end if;

               --  Insertion-sort the declared entries ascending by Code.
               for Source_Idx in 1 .. Count loop
                  declare
                     Entry_In  : constant Cmd.Exit_Code_Entry := Cmd.Get_Exit_Code_Entry (The_Cmd, Source_Idx);
                     Insert_At : Positive := Source_Idx;
                  begin
                     while Insert_At > 1 and then Sorted (Insert_At - 1).Code > Entry_In.Code loop
                        Sorted (Insert_At) := Sorted (Insert_At - 1);
                        Insert_At := Insert_At - 1;
                     end loop;
                     Sorted (Insert_At) := Entry_In;
                  end;
               end loop;

               for Idx in 1 .. Count loop
                  exit when Natural (Definition_Vectors.Length (Entries_Ptr.all)) >= Max_Entries_Per_Section;
                  declare
                     E        : Definition_Entry;
                     --  Decimal image without the leading space 'Image adds.
                     Code_Str : constant String :=
                       Ada.Strings.Fixed.Trim (Integer'Image (Integer (Sorted (Idx).Code)), Ada.Strings.Both);
                  begin
                     E.Left_Column := To_String_Type (Code_Str);
                     --  §4.6.J: exit-code descriptions (including the
                     --  framework-owned sysexits strings living in the IR)
                     --  translate like any Right_Column (ctxt "app-text").
                     E.Right_Column := I18n_Calls.Tr (Sorted (Idx).Description, "app-text");
                     E.Is_Hidden := False;
                     E.Is_Deprecated := False;
                     Definition_Vectors.Append (Entries_Ptr.all, E);
                  end;
               end loop;

               declare
                  Sec_Ptr : constant Help_Section_PtrX :=
                    new Help_Section'
                      (Kind        => Section_Exit_Codes,
                       Title       => I18n_Calls.Tr (Aclida.Defaults.Config.Title_Exit_Status.all, "section-title"),
                       Description => Empty_String,
                       Visible     => True,
                       Content     => (Kind => Content_Definition_List, Entries => Entries_Ptr.all));
               begin
                  return Sec_Ptr.all;
               end;
            end;

         when Section_Topics                =>
            --  Declared help-only entries  @relation(REQ-TOPIC-005)
            --  Opt-in surface: populated ONLY when at least one non-hidden
            --  Mode_Topic child exists; omitted otherwise (Invisible_Section),
            --  keeping every existing help output byte-identical — the exact
            --  exit-codes emptiness rule.  Entries follow registration order
            --  (definition list: name -> short description), mirroring the
            --  Subcommands listing order @relation(REQ-TOPIC-001).
            declare
               type Help_Section_PtrT is access Help_Section;
               type Def_List_PtrT is access Definition_List;
               Sub_N       : constant Natural := Cmd.Subcommand_Count (The_Cmd);
               Entries_Ptr : constant Def_List_PtrT := new Definition_List (Max_Entries_Per_Section);
            begin
               for J in 1 .. Sub_N loop
                  exit when Natural (Definition_Vectors.Length (Entries_Ptr.all)) >= Max_Entries_Per_Section;
                  declare
                     Sid : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Cmd, J);
                     Sc  : constant Cmd.Command := Cmd.Get_Command (Registry, Sid);
                     E   : Definition_Entry;
                  begin
                     if Cmd.Is_Topic_Mode (Sc) and then not Cmd.Is_Hidden (Sc) then
                        E.Left_Column := Cmd.Get_Name (Sc);
                        --  §4.6.J: topic descriptions (app-text).
                        E.Right_Column := I18n_Calls.Tr (Cmd.Get_Description (Sc), "app-text");
                        E.Is_Hidden := False;
                        E.Is_Deprecated := False;
                        Definition_Vectors.Append (Entries_Ptr.all, E);
                     end if;
                  end;
               end loop;

               if Natural (Definition_Vectors.Length (Entries_Ptr.all)) = 0 then
                  return Invisible_Section;
               end if;

               declare
                  Sec_Ptr : constant Help_Section_PtrT :=
                    new Help_Section'
                      (Kind        => Section_Topics,
                       Title       => I18n_Calls.Tr (Aclida.Defaults.Config.Title_Topics.all, "section-title"),
                       --  @relation(REQ-TOPIC-006)
                       Description => Empty_String,
                       Visible     => True,
                       Content     => (Kind => Content_Definition_List, Entries => Entries_Ptr.all));
               begin
                  return Sec_Ptr.all;
               end;
            end;

         when others                        =>
            return Invisible_Section;

      end case;
   end Build_Section;

   ---------------------------------------------------------------------------
   --  Default section emit order when no custom order is set.
   ---------------------------------------------------------------------------

   Default_Order : constant Aclida.CLI.Commands.Root_Command.Section_Order_Array :=
     [Section_Header,
      Section_Description,
      Section_Usage,
      Section_Positional_Arguments,
      Section_Options,
      Section_Inherited_Options,
      Section_Subcommands,
      Section_Topics,
      Section_Environment_Variables,
      Section_Exit_Codes,
      Section_Examples,
      Section_See_Also,
      Section_Epilogue,
      Section_Custom];

   ---------------------------------------------------------------------------
   --  Build_Help_Document
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   procedure Build_Help_Document
     (Root_Cmd   : not null Aclida.CLI.Commands.Root_Command.Root_Command_Access;
      Command_Id : Cmd.Command_Id;
      Path       : Cmd.Command_Path;
      Use_Path   : Boolean;
      Width      : Positive := Aclida.Defaults.Resolved_Terminal_Width;
      Document   : in out Aclida.CLI.Help.Help_Document)
   is
      pragma Unreferenced (Use_Path);

      type Command_Registry_Ptr is access Cmd.Command_Registry;
      type Command_Ptr is access Cmd.Command;
      Reg_Ptr  : constant Command_Registry_Ptr := new Cmd.Command_Registry'(Root.Get_Registry (Root_Cmd));
      Cmd_Ptr  : constant Command_Ptr := new Cmd.Command'(Cmd.Get_Command (Reg_Ptr.all, Command_Id));
      Registry : Cmd.Command_Registry renames Reg_Ptr.all;
      The_Cmd  : Cmd.Command renames Cmd_Ptr.all;
      Is_Root  : constant Boolean := Cmd.Is_Root_Command (The_Cmd);

      Path_Str : constant String := As_UTF_8 (Root.Get_Path_String (Root_Cmd, Path));

      Use_Custom_Order : constant Boolean := Root.Has_Section_Order (Root_Cmd);

      procedure Add_Section (Kind : Section_Kind) is
         type Help_Section_Ptr is access Help_Section;
         Ptr : constant Help_Section_Ptr :=
           new Help_Section'(Build_Section (Kind, Root_Cmd, The_Cmd, Command_Id, Registry, Path_Str, Is_Root));
      begin
         if Root.Is_Section_Hidden (Root_Cmd, Kind) then
            Ptr.Visible := False;
         end if;
         if Ptr.Visible then
            Append_Sec (Document.IR.all, Ptr.all);
         end if;
      end Add_Section;

   begin
      --  Own the IR on the heap: release any previous document, allocate a
      --  fresh one, then fill it.  The handle never carries the IR by value
      --  (Track 2 / A22).
      if Document.IR /= null then
         Aclida.CLI.Help.Free (Document);
      end if;
      Document.IR := new Help_Document_IR;
      Aclida.CLI.Help.Note_Document_Allocated;

      declare
         IR : Help_Document_IR renames Document.IR.all;
      begin
         Section_Vectors.Clear (IR.Sections);
         IR.Width := Width;
         IR.App_Name := Root.Get_Name (Root_Cmd);

         if Use_Custom_Order then
            declare
               Order_Raw : constant Aclida.CLI.Commands.Root_Command.Section_Order_Array :=
                 Root.Get_Section_Order_Array (Root_Cmd);
            begin
               for Kind of Order_Raw loop
                  Add_Section (Kind);
               end loop;
            end;
         else
            for Kind of Default_Order loop
               Add_Section (Kind);
            end loop;
         end if;
      end;
   end Build_Help_Document;

end Aclida.CLI.Help.Builder;
