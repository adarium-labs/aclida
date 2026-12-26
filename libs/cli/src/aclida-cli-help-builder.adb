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
with Aclida.CLI.Text_Seam;
with String_Types;
with Aclida.UTF_8;
with Aclida.UTF_8_Storage;
with Aclida.CLI.Short_Names;
with Aclida.UTF_8.Simple_Case;
with Aclida.CLI.Environment;
with Aclida.Containers.String_Vectors;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Commands.Root_Command.Internal;
with Ada.Finalization;
with Ada.Strings;
with Ada.Strings.Fixed;
with Ada.Unchecked_Deallocation;

package body Aclida.CLI.Help.Builder
  with SPARK_Mode => Off
is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Env renames Aclida.CLI.Environment;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;
   package Stored_Text renames Aclida.UTF_8_Storage;

   use type Aclida.UTF_8_Storage.Stored_String;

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
   Variadic_Ellipsis : constant Aclida.UTF_8.UTF_8_String :=
     Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);

   ---------------------------------------------------------------------------
   --  Builder live-allocation counter (A5, llr_12_help.29)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Note_Builder_Allocated with SPARK_Mode => Off is
   begin
      Live_Builder_Allocations := Live_Builder_Allocations + 1;
   end Note_Builder_Allocated;

   procedure Note_Builder_Freed with SPARK_Mode => Off is
   begin
      if Live_Builder_Allocations > 0 then
         Live_Builder_Allocations := Live_Builder_Allocations - 1;
      end if;
   end Note_Builder_Freed;

   ---------------------------------------------------------------------------
   --  Group routing and ordering
   ---------------------------------------------------------------------------

   --  Index of the normal category group named Title, or 0.  The overflow
   --  group is skipped: it is identified by Is_Overflow, never by title
   --  (Q13), so an application category that happens to carry the overflow
   --  title is still found as a normal category.
   function Find_Group_Index (Groups : aliased Group_List; Title : Aclida.UTF_8.UTF_8_String) return Natural is
      Count : constant Natural := Natural (Group_Vectors.Length (Groups));
   begin
      for I in 1 .. Count loop
         declare
            Group : constant not null access constant Section_Group := Group_Vectors.Constant_Reference (Groups, I);
         begin
            if not Group.Is_Overflow and then Aclida.UTF_8_Storage.Value (Group.Title) = Title then
               return I;
            end if;
         end;
      end loop;
      return 0;
   end Find_Group_Index;

   --  Index of the explicit overflow group (Is_Overflow = True), or 0 when
   --  it has not been created yet (Q13).
   function Find_Overflow_Group (Groups : aliased Group_List) return Natural is
      Count : constant Natural := Natural (Group_Vectors.Length (Groups));
   begin
      for I in 1 .. Count loop
         if Group_Vectors.Constant_Reference (Groups, I).Is_Overflow then
            return I;
         end if;
      end loop;
      return 0;
   end Find_Overflow_Group;

   function Comes_Before (Left, Right : not null access constant Section_Group) return Boolean is
   begin
      --  The synthetic overflow group is pinned after every real category.
      if Left.Is_Overflow /= Right.Is_Overflow then
         return not Left.Is_Overflow;
      end if;
      return
        Left.Display_Priority < Right.Display_Priority
        or else (Left.Display_Priority = Right.Display_Priority
                 and then Aclida.UTF_8_Storage.Value (Left.Title) < Aclida.UTF_8_Storage.Value (Right.Title));
   end Comes_Before;

   --  Maximum number of real entries a group may hold: the last slot is
   --  reserved for the overflow marker so a full group can always report
   --  what it dropped (C12).  Max_Entries_Per_Section is at least 1.
   Max_Real_Entries : constant Natural := (if Max_Entries_Per_Section > 1 then Max_Entries_Per_Section - 1 else 0);

   --  The last group slot is reserved for an explicit, translatable
   --  overflow group (RRC-F1): when the group list is one entry short of
   --  its capacity, another category no longer folds into an unrelated group
   --  -- every further new-category entry lands under the overflow title.
   --  With a group limit of 1 there is no spare slot: the single group is
   --  the only category while exactly one category exists, and it is
   --  retitled to the overflow title as soon as a second category arrives,
   --  so an entry is never shown under another category's title.  The
   --  routing routine derives the real-category slot count from its Limit
   --  parameter (default Max_Groups_Per_Section; the internal test seam
   --  passes 1 or 2 to exercise the boundary branches).

   --  Translatable title of the explicit overflow group (ctxt "help").
   function Overflow_Group_Title return Aclida.UTF_8.UTF_8_String
   is ((I18n_Calls.Tr ("Other options", "help")));

   --  The final row of a saturated group: "… {0} more" (U+2026, or three
   --  dots on a backend without it).  The count travels as the template
   --  parameter so the row is translatable (RRC-F2); the leading ellipsis
   --  stays the capability-aware symbol used for every other ellipsis.
   function Overflow_Marker (Count : Positive) return Aclida.UTF_8.UTF_8_String is
      Count_Image : constant Aclida.UTF_8.UTF_8_String :=
        (Ada.Strings.Fixed.Trim (Positive'Image (Count), Ada.Strings.Both));
   begin
      return
        Variadic_Ellipsis
        & (" ")
        & (I18n_Calls.Tr_Template
             (Msgid   => "{0} more",
              Ctxt    => "help",
              Params  => [1 => I18n_Calls.To_Param ((Count_Image))],
              Default => (Count_Image & (" more"))));
   end Overflow_Marker;

   --  A blank section-group seed appended to a fresh group list slot before
   --  its fields are set in place (no Section_Group stack temporary,
   --  llr_12_help.29).
   Blank_Group : constant Section_Group :=
     (Title            => Stored_Text.To_Stored (""),
      Description      => Stored_Text.To_Stored (""),
      Display_Priority => 0,
      Entries          => <>,
      Overflow_Count   => 0,
      Is_Overflow      => False);

   --  Set one column of an entry; the other column keeps its text.
   procedure Set_Left_Column (Item : in out Definition_Entry; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Columns := Entry_Texts.Make_Columns (Value, Right_Column_Of (Item));
   end Set_Left_Column;

   procedure Set_Right_Column (Item : in out Definition_Entry; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Columns := Entry_Texts.Make_Columns (Left_Column_Of (Item), Value);
   end Set_Right_Column;

   --  Append Def_Entry to Group, or count it as dropped and keep a visible
   --  marker as the last entry.  Never grows Group.Entries past its capacity.
   procedure Add_Entry (Group : in out Section_Group; Def_Entry : Definition_Entry) is
      Marker : Definition_Entry;
   begin
      if Group.Overflow_Count = 0 and then Natural (Definition_Vectors.Length (Group.Entries)) < Max_Real_Entries then
         Definition_Vectors.Append (Group.Entries, Def_Entry);
         return;
      end if;

      Group.Overflow_Count := Group.Overflow_Count + 1;
      Marker := Make_Definition_Entry (Overflow_Marker (Group.Overflow_Count), "");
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

   --  Append a definition entry to the group named Title, creating the
   --  group when needed.  Capacity is checked before every Append; an entry
   --  that does not fit is reported through a "… N more" marker (C12).
   --  A category that does not fit in a real category slot is routed to
   --  the explicit overflow group, never to a group of another category
   --  (RRC-F1).
   procedure Append_Group_Entry
     (Groups      : aliased in out Group_List;
      Title       : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String;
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
         Add_Entry (Group_Vectors.Reference (Groups, Group_Index).all, Def_Entry);
         return;
      end if;

      --  A fresh group.  While a real category slot is free, open the
      --  category (or the uncategorised) group.
      if Natural (Group_Vectors.Length (Groups)) < Real_Limit then
         Group_Vectors.Append (Groups, Blank_Group);
         declare
            Group : constant not null access Section_Group :=
              Group_Vectors.Reference (Groups, Group_Vectors.Last_Index (Groups));
         begin
            Group.Title := Stored_Text.To_Stored (Title);
            Group.Description := Stored_Text.To_Stored (Description);
            Group.Display_Priority := Priority;
            Add_Entry (Group.all, Def_Entry);
         end;
         return;
      end if;

      --  No real category slot left: route the entry to the reserved
      --  overflow group (created once, looked up by its flag), never to an
      --  unrelated category.
      declare
         Overflow_Title : constant Aclida.UTF_8.UTF_8_String := Overflow_Group_Title;
         Overflow_Index : constant Natural := Find_Overflow_Group (Groups);
      begin
         if Overflow_Index /= 0 then
            Add_Entry (Group_Vectors.Reference (Groups, Overflow_Index).all, Def_Entry);
         elsif Natural (Group_Vectors.Length (Groups)) < Limit then
            --  The reserved slot is free: create the overflow group.
            Group_Vectors.Append (Groups, Blank_Group);
            declare
               Group : constant not null access Section_Group :=
                 Group_Vectors.Reference (Groups, Group_Vectors.Last_Index (Groups));
            begin
               Group.Title := Stored_Text.To_Stored (Overflow_Title);
               Group.Description := Stored_Text.To_Stored ("");
               Group.Display_Priority := 0;
               Group.Is_Overflow := True;
               Add_Entry (Group.all, Def_Entry);
            end;
         else
            --  Limit = 1: the single group already holds the only
            --  category.  Retitle it to the overflow group so the
            --  new-category entry is not shown under that category's title.
            declare
               Group : constant not null access Section_Group := Group_Vectors.Reference (Groups, 1);
            begin
               Group.Title := Stored_Text.To_Stored (Overflow_Title);
               Group.Description := Stored_Text.To_Stored ("");
               Group.Display_Priority := 0;
               Group.Is_Overflow := True;
               Add_Entry (Group.all, Def_Entry);
            end;
         end if;
      end;
   end Append_Group_Entry;

   --  Heap scratch for Sort_Groups_In_Place.  A Section_Group holds a whole
   --  Definition_List (about 121 KB), and Group_Vectors.Swap copies the whole
   --  16-group array (about 1.9 MB) into a stack temporary, which overflows the
   --  8 MiB task stack (KI-037).  One heap element avoids both.
   type Group_Access is access Section_Group;
   procedure Free_Group is new Ada.Unchecked_Deallocation (Section_Group, Group_Access);

   --  Owns the scratch element.  Finalize frees it on every exit path, normal
   --  or exceptional, so the sort needs no exception handler.
   type Scratch_Holder is limited new Ada.Finalization.Limited_Controlled with record
      Ptr : Group_Access := null;
   end record;

   overriding
   procedure Finalize (Holder : in out Scratch_Holder);

   overriding
   procedure Finalize (Holder : in out Scratch_Holder) is
   begin
      Free_Group (Holder.Ptr);
   end Finalize;

   --  Sort Groups in place: the uncategorised group (empty title) first,
   --  then a stable insertion sort of the rest by (Display_Priority,
   --  Title).  Equivalent to the old Insert_Sorted_Group order; no list is
   --  returned by value (llr_12_help.29).
   procedure Sort_Groups_In_Place (Groups : aliased in out Group_List; Pin_First : Boolean := False) is
      Count         : constant Natural := Natural (Group_Vectors.Length (Groups));
      --  A pinned first group (the reserved option-bound env category,
      --  llr_17_env.22) stays at index 1; the uncategorised-first rule then
      --  applies from index 2.
      Base          : constant Positive := (if Pin_First then 2 else 1);
      Uncategorized : Natural := 0;
      First         : Positive;

      --  One scratch element serves every swap; it is allocated on the first
      --  move and released when Scratch leaves scope, however the sort ends.
      Scratch : Scratch_Holder;

      procedure Swap_Groups (Left, Right : Positive) is
         Left_Group  : constant not null access Section_Group := Group_Vectors.Reference (Groups, Left);
         Right_Group : constant not null access Section_Group := Group_Vectors.Reference (Groups, Right);
      begin
         if Scratch.Ptr = null then
            Scratch.Ptr := new Section_Group;
         end if;
         Scratch.Ptr.all := Left_Group.all;
         Left_Group.all := Right_Group.all;
         Right_Group.all := Scratch.Ptr.all;
      end Swap_Groups;
   begin
      for I in Base .. Count loop
         if Stored_Text.Length (Group_Vectors.Constant_Reference (Groups, I).Title) = 0 then
            Uncategorized := I;
            exit;
         end if;
      end loop;

      --  Move the uncategorised group to the base index with successive swaps,
      --  preserving the relative order of the others.
      if Uncategorized > Base then
         for J in reverse Base + 1 .. Uncategorized loop
            Swap_Groups (J - 1, J);
         end loop;
      end if;

      First := Base + (if Uncategorized /= 0 then 1 else 0);
      for I in Base + 1 .. Count loop
         declare
            J : Natural := I;
         begin
            while J > First
              and then Comes_Before
                         (Group_Vectors.Constant_Reference (Groups, J),
                          Group_Vectors.Constant_Reference (Groups, J - 1))
            loop
               Swap_Groups (J - 1, J);
               J := J - 1;
            end loop;
         end;
      end loop;
   end Sort_Groups_In_Place;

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
   function Build_Positional_Placeholder (Arg : Args.Argument_Access) return Aclida.UTF_8.UTF_8_String is
      Name   : constant Aclida.UTF_8.UTF_8_String := (Args.Get_Name (Arg));
      Open   : constant Aclida.UTF_8.UTF_8_String := (if Args.Is_Required (Arg) then ("<") else ("["));
      Close  : constant Aclida.UTF_8.UTF_8_String := (if Args.Is_Required (Arg) then (">") else ("]"));
      Suffix : constant Aclida.UTF_8.UTF_8_String := (if Args.Is_Variadic (Arg) then Variadic_Ellipsis else "");
   begin
      return Open & Name & Suffix & Close;
   end Build_Positional_Placeholder;

   --  Build left-column text: [-X, ]--name[ <META>]
   --  The <META…> ellipsis marks an option taking several values per
   --  occurrence or an option whose effective policy is Repeatable
   --  (FUNC-HELP-015); flags never carry a placeholder.
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-015)
   function Build_Left_Column
     (Arg : Args.Argument_Access; Default_Policy : Occ.Occurrence_Policy := Occ.Single) return Aclida.UTF_8.UTF_8_String
   is
      Long_Name : constant Aclida.UTF_8.UTF_8_String := (Args.Get_Name (Arg));
      Short_CT  : constant Aclida.CLI.Short_Names.Optional_Short_Name := Args.Get_Short_Name (Arg);
      Has_Short : constant Boolean := Short_CT /= Aclida.CLI.Short_Names.No_Short;
      Is_Flg    : constant Boolean := Args.Is_Flag (Arg);
      Long_Pfx  : constant Aclida.UTF_8.UTF_8_String :=
        (if Is_Flg and then not Args.Has_Negation_Suppressed (Arg) then ("--[no-]") else ("--"));

      --  META is the uppercase variant of Long_Name with '-' -> '_' (ASCII
      --  letters only: the bytes of a multi-byte sequence are never changed).
      function Build_Meta return Aclida.UTF_8.UTF_8_String is
         --  Byte-for-byte mapping: '-' becomes '_' and ASCII lower-case letters
         --  become upper-case, so no octet of a multi-byte sequence changes and
         --  the result keeps the length and the well-formedness of Long_Name.
         Result : String (1 .. Long_Name'Length);
      begin
         for I in Long_Name'Range loop
            declare
               C : constant Character := Long_Name (I);
            begin
               Result (I - Long_Name'First + 1) :=
                 (if C = '-' then '_' elsif C in 'a' .. 'z' then Character'Val (Character'Pos (C) - 32) else C);
            end;
         end loop;
         return Result;
      end Build_Meta;

      Meta_ST : constant Aclida.UTF_8.UTF_8_String := Build_Meta;

      --  Keep the variadic ellipsis as a Aclida.UTF_8.UTF_8_String to preserve the U+2026
      --  code point across non-Latin-1 backends (e.g. VSS).
      Suffix_ST : constant Aclida.UTF_8.UTF_8_String :=
        (if not Is_Flg
           and then (Args.Is_Variadic (Arg) or else Args.Effective_Occurrences (Arg, Default_Policy) = Occ.Repeatable)
         then Variadic_Ellipsis
         else "");

      --  The short name's text is its UTF-8 bytes, never a Character'Val of the code point.
      Short_ST : constant Aclida.UTF_8.UTF_8_String :=
        (if Has_Short then (Aclida.UTF_8.Simple_Case.UTF_8_Of (Wide_Wide_Character'Pos (Short_CT))) else "");

      --  Optional-value option (FUNC-HELP-021 AC1/AC2): the placeholder is
      --  bracketed and glued with '=': --color[=<COLOR>], --tags[=<TAGS…>].
      Optional : constant Boolean := not Is_Flg and then Args.Is_Optional_Value (Arg);
      Opt_Tail : constant Aclida.UTF_8.UTF_8_String := ("[=<") & Meta_ST & Suffix_ST & (">]");
   begin
      if Optional then
         if Long_Name'Length = 0 then
            --  Short only: the docgen fallback name (tech spec Q5), with the
            --  same repeatable / variadic suffix as the long and non-optional
            --  short-only forms.
            return ("-") & Short_ST & ("[=<VALUE") & Suffix_ST & (">]");
         elsif Has_Short then
            return ("-") & Short_ST & (", --") & Long_Name & Opt_Tail;
         else
            return ("--") & Long_Name & Opt_Tail;
         end if;
      end if;
      if Has_Short then
         if Long_Name'Length = 0 then
            --  Short-only.  A flag is just the switch; a value-taking option
            --  keeps its <VALUE> placeholder (with the variadic / repeatable
            --  suffix), mirroring the optional-value and long-name forms.
            if Is_Flg then
               return ("-") & Short_ST;
            else
               return ("-") & Short_ST & (" <VALUE") & Suffix_ST & (">");
            end if;
         elsif Is_Flg then
            return ("-") & Short_ST & (", ") & Long_Pfx & Long_Name;
         else
            return ("-") & Short_ST & (", --") & Long_Name & (" <") & Meta_ST & Suffix_ST & (">");
         end if;
      else
         if Is_Flg then
            return Long_Pfx & Long_Name;
         else
            return ("--") & Long_Name & (" <") & Meta_ST & Suffix_ST & (">");
         end if;
      end if;
   end Build_Left_Column;

   --  The type word of an entity's placeholder for the Environment variables
   --  section: the upper-case image of its Value_Type_Kind, matching the
   --  vocabulary of the registry dump (llr_17_env.21).
   function Env_Type_Label (Kind : Args.Value_Type_Kind) return Aclida.UTF_8.UTF_8_String
   is (case Kind is
         when Args.Kind_Integer                              => ("INTEGER"),
         when Args.Kind_Modular                              => ("MODULAR"),
         when Args.Kind_Float                                => ("FLOAT"),
         when Args.Kind_Fixed_Point                          => ("FIXED_POINT"),
         when Args.Kind_Enumeration                          => ("ENUMERATION"),
         when Args.Kind_Text                                 => ("STRING"),
         when Args.Kind_Boolean | Args.Kind_Boolean_Presence => ("BOOLEAN"),
         when Args.Kind_Untyped | Args.Kind_Flag             => ("VALUE"));

   --  The Environment variables section's left column: the variable name
   --  followed by its placeholder -- '<NAME>' for a required entity, '[TYPE]'
   --  for an optional one (llr_17_env.21).
   function Build_Env_Left_Column
     (Arg : Args.Argument_Access; Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      if Args.Is_Required (Arg) then
         return Name & (" <") & Name & (">");
      else
         return Name & (" [") & Env_Type_Label (Args.Get_Type_Info (Arg.all).Kind) & ("]");
      end if;
   end Build_Env_Left_Column;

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
      Context        : Rendering_Context;
      Env_Prefix     : Aclida.UTF_8.UTF_8_String := "";
      Hide_Env_Name  : Boolean := False;
      Default_Policy : Occ.Occurrence_Policy := Occ.Single)
   is
      --  llr_17_env.24 (standalone env entity) and llr_17_env.34 (A55/A56,
      --  option or flag bound to an env variable): a sensitive entity shows
      --  only its identity (name(s), description, value placeholder,
      --  required/optional status) and the [sensitive] marker.  Every other
      --  annotation (repeatable, delimiter, default, allowed values,
      --  deprecation) is suppressed, whether or not it happens to carry the
      --  secret today.  The arity annotation stays: it is the
      --  required/optional status the statements allow.
      function Identity_Only return Boolean
      is (Args.Is_Sensitive (Arg)
          and then (Arg.all in Args.Environment_Variable'Class
                    or else Aclida.CLI.Text_Seam.Message_Text_Of
                              (Env.Resolve_Effective_Name
                                 (Long_Name       => String_Types.To_String_Type (Args.Get_Long_Name (Arg)),
                                  Prefix          => String_Types.To_String_Type (Env_Prefix),
                                  Env_Name        => String_Types.To_String_Type (Args.Get_Env_Name (Arg)),
                                  Env_Is_Explicit => Args.Is_Env_Explicit (Arg)))
                            /= ""));
   begin
      --  1. Arity annotation
      declare
         Arity_S : constant Aclida.UTF_8.UTF_8_String :=
           (if Args.Is_Option (Arg)
            then Get_Option_Arity_Description (Args.Get_Arity (Arg), Args.Is_Required (Arg))
            else Arity_Description (Args.Get_Arity (Arg), Context.Styles.Required_Marker, Context.Caps));
         Ann     : Annotation (Annot_Arity);
      begin
         if Arity_S'Length > 0 then
            Ann.Text := Annotation_Texts.Make_Text (Arity_S);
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
      if not Identity_Only
        and then (Args.Is_Option (Arg) or else Args.Is_Flag (Arg))
        and then Args.Effective_Occurrences (Arg, Default_Policy) = Occ.Repeatable
      then
         declare
            Ann : Annotation (Annot_Repeatable);
         begin
            Ann.Text := Annotation_Texts.Make_Text (("(repeatable)"));
            if Natural (Annotation_Vectors.Length (E.Annotations)) < Max_Annotations_Per_Entry then
               Annotation_Vectors.Append (E.Annotations, Ann);
            end if;
         end;
      end if;
      --  1c. Delimiters annotation: the raw declared set, quoted and joined
      --      by the renderers (FUNC-HELP-021).
      if not Identity_Only and then Args.Has_Delimiters (Arg) then
         declare
            Ann : Annotation (Annot_Delimiters);
         begin
            Ann.Text := Annotation_Texts.Make_Text ((Args.Get_Delimiters (Arg)));
            if Natural (Annotation_Vectors.Length (E.Annotations)) < Max_Annotations_Per_Entry then
               Annotation_Vectors.Append (E.Annotations, Ann);
            end if;
         end;
      end if;
      --  2. Default value annotation (options and visible flag defaults):
      --     the declared default, else the display-only hint
      --     (FUNC-HELP-020).  A counter (Repeatable flag) has no meaningful
      --     default (FUNC-HELP-017).
      if (not Args.Is_Flag (Arg)
          or else not (Args.Has_Default_Value_Hidden (Arg)
                       or else Args.Effective_Occurrences (Arg, Default_Policy) = Occ.Repeatable))
        and then not Identity_Only
      then
         declare
            Def_S : constant Aclida.UTF_8.UTF_8_String :=
              Aclida.CLI.Text_Seam.Message_Text_Of (Args.Get_Default_Display (Arg));
            Ann   : Annotation (Annot_Default_Value);
         begin
            if Def_S'Length > 0 then
               Ann.Text := Annotation_Texts.Make_Text (Def_S);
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
         if Natural (Args.Allowed_Value_Detail_Vectors.Length (Details)) > 0 and then not Identity_Only then
            declare
               Ann : Annotation (Annot_Allowed_Values_Detailed);
            begin
               Ann.Details := Details;
               if Natural (Annotation_Vectors.Length (E.Annotations)) < Max_Annotations_Per_Entry then
                  Annotation_Vectors.Append (E.Annotations, Ann);
               end if;
            end;
         elsif not Identity_Only then
            declare
               Allowed_S : constant Aclida.UTF_8.UTF_8_String := (Args.Get_Allowed_Values_Description (Arg.all));
               Ann       : Annotation (Annot_Allowed_Values);
            begin
               if Allowed_S'Length > 0 then
                  Ann.Text := Annotation_Texts.Make_Text (Allowed_S);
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
         Effective : constant Aclida.UTF_8.UTF_8_String :=
           Aclida.CLI.Text_Seam.Message_Text_Of
             (Env.Resolve_Effective_Name
                (Long_Name       => String_Types.To_String_Type (Args.Get_Long_Name (Arg)),
                 Prefix          => String_Types.To_String_Type (Env_Prefix),
                 Env_Name        => String_Types.To_String_Type (Args.Get_Env_Name (Arg)),
                 Env_Is_Explicit => Args.Is_Env_Explicit (Arg)));
      begin
         if Effective'Length > 0 then
            declare
               Ann : Annotation (Annot_Env);
            begin
               Ann.Env_Name := Annotation_Texts.Make_Text (Effective);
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
      if not Identity_Only and then Args.Is_Deprecated (Arg) then
         declare
            Ann : Annotation (Annot_Deprecated);
         begin
            --  §4.6.J: deprecation messages are application-owned text
            --  (ctxt "app-text").
            Ann.Text := Annotation_Texts.Make_Text ((I18n_Calls.Tr (Args.Get_Deprecation_Message (Arg), "app-text")));
            if Natural (Annotation_Vectors.Length (E.Annotations)) < Max_Annotations_Per_Entry then
               Annotation_Vectors.Append (E.Annotations, Ann);
            end if;
         end;
      end if;
   end Build_Annotations;

   ---------------------------------------------------------------------------
   --  Section fillers (in-place construction in the heap IR, llr_12_help.29)
   ---------------------------------------------------------------------------

   --  Fill the Section_Options content (fully populated group list) into
   --  Sec.Content.Groups.
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-009) @relation(FUNC-HELP-012)
   procedure Fill_Options_Section
     (Sec           : not null access Help_Section;
      Root_Cmd      : Root.Root_Command_Access;
      Target_Cmd_Id : Cmd.Command_Id;
      Context       : Rendering_Context)
   is
      Target    : constant Cmd.Command_Id := Target_Cmd_Id;
      Is_Root_C : constant Boolean := Target_Cmd_Id = Root.Get_Command_Id (Root_Cmd);

      --  Built-in flag descriptions (§4.6.C, ctxt "builtin-description"):
      --  msgid = the fixed published literal.
      Builtin_Help_Long    : constant Aclida.UTF_8.UTF_8_String :=
        Aclida.CLI.Text_Seam.Message_Text_Of (Root.Builtin_Help_Long_Name (Root_Cmd));
      Builtin_Help_Desc    : constant Aclida.UTF_8.UTF_8_String :=
        (I18n_Calls.Tr ("Display this help message and exit", "builtin-description"));
      Builtin_Version_Long : constant Aclida.UTF_8.UTF_8_String :=
        Aclida.CLI.Text_Seam.Message_Text_Of (Root.Builtin_Version_Long_Name (Root_Cmd));
      Builtin_Version_Desc : constant Aclida.UTF_8.UTF_8_String :=
        (I18n_Calls.Tr ("Display version information and exit", "builtin-description"));

      --  Conflict-resolved short names, as the parser accepts them
      --  (FUNC-HELP-017, FUNC-PARSE-027).
      Help_Short    : constant Aclida.CLI.Short_Names.Optional_Short_Name :=
        Root.Builtin_Help_Short_Name (Root_Cmd, Target);
      Version_Short : constant Aclida.CLI.Short_Names.Optional_Short_Name := Root.Builtin_Version_Short_Name (Root_Cmd);
      No_Short      : constant Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;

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
                  Category    : constant Aclida.UTF_8.UTF_8_String :=
                    (if Cat_Ref /= null
                     then (I18n_Calls.Tr (Aclida.CLI.Arguments.Name_Of (Cat_Ref.all), "app-text"))
                     else "");
                  Description : constant Aclida.UTF_8.UTF_8_String :=
                    (if Cat_Ref /= null
                     then (I18n_Calls.Tr (Aclida.CLI.Arguments.Description_Of (Cat_Ref.all), "app-text"))
                     else "");
                  Priority    : constant Integer :=
                    (if Category'Length > 0
                     then Root.Get_Option_Category_Display_Priority (Root_Cmd, String_Types.To_String_Type (Category))
                     else 0);
                  E           : Definition_Entry;
               begin
                  Set_Left_Column (E, Build_Left_Column (A, Root.Get_Default_Occurrence_Policy (Root_Cmd)));
                  --  §4.6.J: option descriptions translate like any
                  --  Right_Column (identifier-like left columns do not).
                  Set_Right_Column (E, (I18n_Calls.Tr (Args.Get_Description (A), "app-text")));
                  E.Is_Hidden := False;
                  E.Is_Deprecated := Args.Is_Deprecated (A);
                  Build_Annotations
                    (A,
                     E,
                     Context,
                     Aclida.CLI.Text_Seam.Message_Text_Of (Root.Get_Env_Prefix (Root_Cmd)),
                     Default_Policy => Root.Get_Default_Occurrence_Policy (Root_Cmd));
                  Append_Group_Entry (Sec.Content.Groups, Category, Description, Priority, E);
               end;
            end if;
         end;
      end loop;

      --  Add built-in flags to the uncategorised group.
      declare
         Help_E    : Definition_Entry;
         Version_E : Definition_Entry;
      begin
         Set_Left_Column
           (Help_E,
            (if Help_Short = No_Short
             then ("--") & Builtin_Help_Long
             else
               ("-")
               & (Aclida.UTF_8.Simple_Case.UTF_8_Of (Wide_Wide_Character'Pos (Help_Short)))
               & (", --")
               & Builtin_Help_Long));
         Set_Right_Column (Help_E, Builtin_Help_Desc);
         Help_E.Is_Hidden := False;
         Help_E.Is_Deprecated := False;
         Append_Group_Entry (Sec.Content.Groups, "", "", 0, Help_E);

         if Is_Root_C then
            Set_Left_Column
              (Version_E,
               (if Version_Short = No_Short
                then ("--") & Builtin_Version_Long
                else
                  ("-")
                  & (Aclida.UTF_8.Simple_Case.UTF_8_Of (Wide_Wide_Character'Pos (Version_Short)))
                  & (", --")
                  & Builtin_Version_Long));
            Set_Right_Column (Version_E, Builtin_Version_Desc);
            Version_E.Is_Hidden := False;
            Version_E.Is_Deprecated := False;
            Append_Group_Entry (Sec.Content.Groups, "", "", 0, Version_E);
         end if;
      end;

      Sort_Groups_In_Place (Sec.Content.Groups);
      Sec.Title := Stored_Text.To_Stored ((I18n_Calls.Tr ("Options:", "section-title")));
   end Fill_Options_Section;

   --  Fill the Section_Inherited_Options content: the inheritable options
   --  and flags of the ancestors of Target_Cmd_Id, nearest ancestor first,
   --  those the command or a nearer ancestor declares left out (the parse
   --  binding of FUNC-PARSE-027).  Invisible for the root, when disabled or
   --  when empty.
   --  @relation(FUNC-HELP-018)
   procedure Fill_Inherited_Options_Section
     (Sec           : not null access Help_Section;
      Root_Cmd      : Root.Root_Command_Access;
      Registry      : Cmd.Command_Registry;
      Target_Cmd_Id : Cmd.Command_Id;
      Context       : Rendering_Context)
   is
      Found : Boolean := False;

      --  An option or flag the help lists (positionals and hidden ones are
      --  not).
      function Is_Listed (A : Args.Argument_Access) return Boolean
      is (not Args.Is_Hidden (A) and then not Args.Is_Argument (A));

      function Same_Name (A, B : Args.Argument_Access) return Boolean
      is (if Args.Get_Long_Name (A)'Length > 0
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
         Sec.Visible := False;
         return;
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
                     Set_Left_Column (E, Build_Left_Column (A, Root.Get_Default_Occurrence_Policy (Root_Cmd)));
                     Set_Right_Column (E, (I18n_Calls.Tr (Args.Get_Description (A), "app-text")));
                     E.Is_Hidden := False;
                     E.Is_Deprecated := Args.Is_Deprecated (A);
                     Build_Annotations
                       (A,
                        E,
                        Context,
                        Aclida.CLI.Text_Seam.Message_Text_Of (Root.Get_Env_Prefix (Root_Cmd)),
                        Default_Policy => Root.Get_Default_Occurrence_Policy (Root_Cmd));
                     Append_Group_Entry (Sec.Content.Groups, "", "", 0, E);
                     Found := True;
                  end;
               end if;
            end;
         end loop;
         Ancestor := Cmd.Get_Parent_Command (Registry, Ancestor);
      end loop;

      if not Found then
         Sec.Visible := False;
         return;
      end if;

      Sort_Groups_In_Place (Sec.Content.Groups);
      Sec.Title := Stored_Text.To_Stored ((I18n_Calls.Tr ("Inherited Options:", "section-title")));
   end Fill_Inherited_Options_Section;

   procedure Fill_Positional_Arguments_Section
     (Sec           : not null access Help_Section;
      Root_Cmd      : Root.Root_Command_Access;
      Target_Cmd_Id : Cmd.Command_Id;
      Context       : Rendering_Context)
   is
      N : constant Natural := Root.Get_Custom_Arg_Count (Root_Cmd, Target_Cmd_Id);
   begin
      for I in 1 .. N loop
         declare
            A : constant Args.Argument_Access := Root.Get_Custom_Arg (Root_Cmd, Target_Cmd_Id, I);
         begin
            if Args.Is_Argument (A) and then not Args.Is_Hidden (A) then
               declare
                  E : Definition_Entry;
               begin
                  Set_Left_Column (E, Build_Positional_Placeholder (A));
                  --  §4.6.J: argument descriptions translate like any
                  --  Right_Column.
                  Set_Right_Column (E, (I18n_Calls.Tr (Args.Get_Description (A), "app-text")));
                  E.Is_Hidden := False;
                  E.Is_Deprecated := Args.Is_Deprecated (A);
                  Build_Annotations
                    (A,
                     E,
                     Context,
                     Aclida.CLI.Text_Seam.Message_Text_Of (Root.Get_Env_Prefix (Root_Cmd)),
                     Default_Policy => Root.Get_Default_Occurrence_Policy (Root_Cmd));

                  if Natural (Definition_Vectors.Length (Sec.Content.Entries)) < Max_Entries_Per_Section then
                     Definition_Vectors.Append (Sec.Content.Entries, E);
                  end if;
               end;
            end if;
         end;
      end loop;

      if Natural (Definition_Vectors.Length (Sec.Content.Entries)) = 0 then
         Sec.Visible := False;
         return;
      end if;

      Sec.Title := Stored_Text.To_Stored ((I18n_Calls.Tr ("Arguments:", "section-title")));
   end Fill_Positional_Arguments_Section;

   --  The content shape a section kind is built with (the seed Begin_Section
   --  switches to before the filler runs, ADR-0036 decision P4).
   function Content_Kind_For (Kind : Section_Kind) return Section_Content_Kind is
   begin
      case Kind is
         when Section_Positional_Arguments | Section_Examples | Section_Exit_Codes | Section_Topics             =>
            return Content_Definition_List;

         when Section_Options | Section_Inherited_Options | Section_Subcommands | Section_Environment_Variables =>
            return Content_Group_List;

         when others                                                                                            =>
            return Content_Free_Text;
      end case;
   end Content_Kind_For;

   --  Fill the section at Sec (already created with the right content shape)
   --  for Kind.  Sets Sec.Visible := False when the section does not apply.
   procedure Fill_Section
     (Kind     : Section_Kind;
      Sec      : not null access Help_Section;
      Root_Cmd : Root.Root_Command_Access;
      The_Cmd  : Cmd.Command;
      Cmd_Id   : Cmd.Command_Id;
      Registry : Cmd.Command_Registry;
      Path_Str : String;
      Is_Root  : Boolean;
      Context  : Rendering_Context) is
   begin
      case Kind is

         when Section_Header                =>
            if not Is_Root then
               Sec.Visible := False;
               return;
            end if;
            declare
               --  Deno-style header (§4.2.1 Pass A revision):
               --      <name>: <short description>
               --      version: <X.Y.Z>
               --      authors: <A, B, C>
               --  Lines after the first are emitted only when their content is
               --  non-empty.  The long description, when present, is rendered
               --  by Section_Description above the usage line.
               Name_S  : constant Aclida.UTF_8.UTF_8_String :=
                 Aclida.CLI.Text_Seam.Message_Text_Of (Root.Get_Name (Root_Cmd));
               Ver_S   : constant Aclida.UTF_8.UTF_8_String :=
                 Aclida.CLI.Text_Seam.Message_Text_Of (Root.Get_Version (Root_Cmd));
               --  §4.6.J: the short description is application-owned text
               --  (ctxt "app-text").
               Desc_S  : constant Aclida.UTF_8.UTF_8_String :=
                 (I18n_Calls.Tr (Cmd.Get_Description (The_Cmd), "app-text"));
               Authors : constant Aclida.Containers.String_Vectors.Vector := Root.Get_Authors (Root_Cmd);
               Caps    : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
               LF_S    : constant Aclida.UTF_8.UTF_8_String := ([1 => ASCII.LF]);
               Space_S : constant Aclida.UTF_8.UTF_8_String := (" ");
               Text    : Stored_Text.Stored_String;
            begin
               --  Line 1: <name>[: <short description>]
               Text := Stored_Text.To_Stored (Aclida.Style.Render (Context.Styles.Command_Name, Name_S, Caps));
               if Desc_S'Length > 0 then
                  Stored_Text.Append (Text, (": ") & Desc_S);
               end if;

               --  Line 2: version: <version>  (§4.6.B, ctxt "header-label")
               if Ver_S'Length > 0 then
                  Stored_Text.Append
                    (Text,
                     LF_S
                     & Aclida.Style.Render
                         (Context.Styles.Section_Header, (I18n_Calls.Tr ("version:", "header-label")), Caps)
                     & Space_S
                     & Aclida.Style.Render (Context.Styles.Number_Value, Ver_S, Caps));
               end if;

               --  Line 3: authors: <A, B, C>
               if not Aclida.Containers.String_Vectors.Is_Empty (Authors) then
                  declare
                     Authors_List : Stored_Text.Stored_String;
                  begin
                     for I in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Authors)) loop
                        if I > 1 then
                           Stored_Text.Append (Authors_List, ", ");
                        end if;
                        Stored_Text.Append (Authors_List, Aclida.Containers.String_Vectors.Element (Authors, I));
                     end loop;
                     Stored_Text.Append
                       (Text,
                        LF_S
                        & Aclida.Style.Render
                            (Context.Styles.Section_Header, (I18n_Calls.Tr ("authors:", "header-label")), Caps)
                        & Space_S
                        & Stored_Text.Value (Authors_List));
                  end;
               end if;

               Sec.Content.Text := Text;
               Sec.Content.Wrap_On_Render := True;
            end;

         when Section_Usage                 =>
            declare
               Has_Sub          : constant Boolean := Cmd.Has_Subcommands (The_Cmd);
               Show_Positionals : constant Boolean := Command_Has_Registered_Positionals (Root_Cmd, Cmd_Id);
               Name_Str         : constant Aclida.UTF_8.UTF_8_String :=
                 Aclida.CLI.Text_Seam.Message_Text_Of (Root.Get_Name (Root_Cmd));
               Caps             : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
               Path_Or_Name     : constant Aclida.UTF_8.UTF_8_String :=
                 (if Path_Str'Length > 0 then (Path_Str) else Name_Str);
               --  §4.6.B: usage prefix (ctxt "usage-prefix") and usage tags
               --  (ctxt "usage-tag").  The tags' identity rendering keeps
               --  today's bracket/word style split (brackets are syntax);
               --  a callback translates the whole "[OPTIONS]"/"[COMMAND]"
               --  msgid and the result is rendered verbatim in the tag
               --  style (D4 canonical-template rule).
               Prefix           : constant Aclida.UTF_8.UTF_8_String :=
                 Aclida.Style.Render (Context.Styles.Usage_Prefix, (I18n_Calls.Tr ("Usage:", "usage-prefix")), Caps)
                 & (" ")
                 & Aclida.Style.Render (Context.Styles.Command_Name, Path_Or_Name, Caps);
               Open_Br          : constant Aclida.UTF_8.UTF_8_String :=
                 Aclida.Style.Render (Context.Styles.Placeholder_Delimiter, ("["), Caps);
               Close_Br         : constant Aclida.UTF_8.UTF_8_String :=
                 Aclida.Style.Render (Context.Styles.Placeholder_Delimiter, ("]"), Caps);
               Opts_Tag         : constant Aclida.UTF_8.UTF_8_String :=
                 (if Aclida.CLI.I18n.Active_Translation_Installed
                  then Aclida.Style.Render (Context.Styles.Literal, (I18n_Calls.Tr ("[OPTIONS]", "usage-tag")), Caps)
                  else Open_Br & Aclida.Style.Render (Context.Styles.Literal, ("OPTIONS"), Caps) & Close_Br);
               Cmd_Tag          : constant Aclida.UTF_8.UTF_8_String :=
                 (if Aclida.CLI.I18n.Active_Translation_Installed
                  then Aclida.Style.Render (Context.Styles.Literal, (I18n_Calls.Tr ("[COMMAND]", "usage-tag")), Caps)
                  else Open_Br & Aclida.Style.Render (Context.Styles.Command_Name, ("COMMAND"), Caps) & Close_Br);
               N                : constant Natural := Root.Get_Custom_Arg_Count (Root_Cmd, Cmd_Id);
               Usage_Text       : Stored_Text.Stored_String;

               procedure Append_Text (Text : Aclida.UTF_8.UTF_8_String) is
               begin
                  Stored_Text.Append (Usage_Text, Text);
               end Append_Text;

               function Style_Positional (S : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
                  --  Inspect the bracket octets directly so the
                  --  Unicode content between delimiters (e.g. the U+2026
                  --  variadic ellipsis) survives non-Latin-1 backends.
                  Len      : constant Natural := S'Length;
                  Is_Open  : constant Boolean := Len > 0 and then (S (S'First) = '<' or else S (S'First) = '[');
                  Is_Close : constant Boolean := Len > 0 and then (S (S'Last) = '>' or else S (S'Last) = ']');
               begin
                  if Len >= 2 and then Is_Open and then Is_Close then
                     declare
                        Open    : constant Aclida.UTF_8.UTF_8_String := S (S'First .. S'First);
                        Content : constant Aclida.UTF_8.UTF_8_String := S (S'First + 1 .. S'Last - 1);
                        Close   : constant Aclida.UTF_8.UTF_8_String := S (S'Last .. S'Last);
                     begin
                        return
                          Aclida.Style.Render (Context.Styles.Placeholder_Delimiter, Open, Caps)
                          & Aclida.Style.Render (Context.Styles.Placeholder, Content, Caps)
                          & Aclida.Style.Render (Context.Styles.Placeholder_Delimiter, Close, Caps);
                     end;
                  else
                     return Aclida.Style.Render (Context.Styles.Placeholder, S, Caps);
                  end if;
               end Style_Positional;
            begin
               Append_Text (Prefix);
               Append_Text ((" ") & Opts_Tag);
               if Has_Sub then
                  Append_Text ((" ") & Cmd_Tag);
               end if;

               if Show_Positionals then
                  for I in 1 .. N loop
                     declare
                        A : constant Args.Argument_Access := Root.Get_Custom_Arg (Root_Cmd, Cmd_Id, I);
                     begin
                        if Args.Is_Argument (A) and then not Args.Is_Hidden (A) then
                           Append_Text ((" ") & Style_Positional (Build_Positional_Placeholder (A)));
                        end if;
                     end;
                  end loop;
               end if;

               Sec.Content.Text := Usage_Text;
               Sec.Content.Wrap_On_Render := False;
            end;

         when Section_Description           =>
            declare
               Desc : Stored_Text.Stored_String;
            begin
               if Cmd.Has_Long_Description (The_Cmd) then
                  --  §4.6.J: long descriptions are application-owned text
                  Desc := Stored_Text.To_Stored ((I18n_Calls.Tr (Cmd.Get_Long_Description (The_Cmd), "app-text")));
               elsif not Is_Root then
                  --  For the root command, the short description already
                  --  appears on the first line of Section_Header.  Sub-commands
                  --  fall back to the short description as before.
                  Desc := Stored_Text.To_Stored ((I18n_Calls.Tr (Cmd.Get_Description (The_Cmd), "app-text")));
               end if;
               --  A deprecated command says so in its own help, as in the
               --  command lists: "(DEPRECATED: <message>) <description>"
               --  (KI-034).  @relation(FUNC-DIAG-012)
               if Cmd.Is_Deprecated (The_Cmd) then
                  declare
                     Label   : constant Aclida.UTF_8.UTF_8_String := (I18n_Calls.Tr ("DEPRECATED", "annotation"));
                     Message : constant Aclida.UTF_8.UTF_8_String :=
                       (I18n_Calls.Tr (Cmd.Get_Deprecation_Message (The_Cmd), "app-text"));
                     Inner   : constant Aclida.UTF_8.UTF_8_String :=
                       (if Message'Length > 0 then Label & (": ") & Message else Label);
                     Notice  : constant Aclida.UTF_8.UTF_8_String :=

                        (I18n_Calls.Tr_Template
                           (Msgid   => "({0})",
                            Ctxt    => "annotation",
                            Params  => [1 => I18n_Calls.To_Param ((Inner))],
                            Default =>

                               (("(") & Inner & (")"))));
                  begin
                     Desc :=
                       Stored_Text.To_Stored
                         (if Stored_Text.Length (Desc) > 0 then Notice & (" ") & Stored_Text.Value (Desc) else Notice);
                  end;
               end if;
               if Stored_Text.Length (Desc) = 0 then
                  Sec.Visible := False;
                  return;
               end if;
               Sec.Content.Text := Desc;
               Sec.Content.Wrap_On_Render := True;
            end;

         when Section_Positional_Arguments  =>
            if not Command_Has_Registered_Positionals (Root_Cmd, Cmd_Id) then
               Sec.Visible := False;
               return;
            end if;
            Fill_Positional_Arguments_Section (Sec, Root_Cmd, Cmd_Id, Context);

         when Section_Options               =>
            --  Fully populated options section (§4.2.2 Pass A).
            Fill_Options_Section (Sec, Root_Cmd, Cmd_Id, Context);

         when Section_Inherited_Options     =>
            Fill_Inherited_Options_Section (Sec, Root_Cmd, Registry, Cmd_Id, Context);

         when Section_Examples              =>
            --  Usage examples: command line verbatim, description as
            --  application text (§4.6.J).  @relation(FUNC-HELP-019)
            declare
               N : constant Natural := Root.Example_Count (Root_Cmd, Cmd_Id);
            begin
               if N = 0 then
                  Sec.Visible := False;
                  return;
               end if;
               for I in 1 .. N loop
                  declare
                     Ex : constant Example_Entry := Root.Example_At (Root_Cmd, Cmd_Id, I);
                     E  : Definition_Entry;
                  begin
                     Set_Left_Column (E, Command_Of (Ex));
                     Set_Right_Column
                       (E,

                        (I18n_Calls.Tr ((Description_Of (Ex)), "app-text")));
                     E.Is_Hidden := False;
                     E.Is_Deprecated := False;
                     if Natural (Definition_Vectors.Length (Sec.Content.Entries)) < Max_Entries_Per_Section then
                        Definition_Vectors.Append (Sec.Content.Entries, E);
                     end if;
                  end;
               end loop;
               Sec.Title := Stored_Text.To_Stored ((I18n_Calls.Tr ("Examples:", "section-title")));
            end;

         when Section_Subcommands           =>
            if not Cmd.Has_Subcommands (The_Cmd) then
               Sec.Visible := False;
               return;
            end if;
            declare
               Sub_N : constant Natural := Cmd.Subcommand_Count (The_Cmd);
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
                           Category    : constant Aclida.UTF_8.UTF_8_String :=
                             (if Cat_Ref /= null
                              then (I18n_Calls.Tr (Aclida.CLI.Arguments.Name_Of (Cat_Ref.all), "app-text"))
                              else "");
                           Description : constant Aclida.UTF_8.UTF_8_String :=
                             (if Cat_Ref /= null
                              then

                                 (I18n_Calls.Tr (Aclida.CLI.Arguments.Description_Of (Cat_Ref.all), "app-text"))
                              else "");
                           Priority    : constant Integer :=
                             (if Category'Length > 0
                              then
                                Root.Get_Command_Category_Display_Priority
                                  (Root_Cmd, String_Types.To_String_Type (Category))
                              else 0);
                           E           : Definition_Entry;
                        begin
                           Set_Left_Column (E, (Cmd.Get_Name (Sc)));
                           Set_Right_Column (E, (I18n_Calls.Tr (Cmd.Get_Description (Sc), "app-text")));
                           E.Is_Hidden := False;
                           E.Is_Deprecated := Cmd.Is_Deprecated (Sc);
                           if Cmd.Is_Deprecated (Sc) then
                              declare
                                 Ann : Annotation (Annot_Deprecated);
                              begin
                                 --  §4.6.J: deprecation messages (app-text).
                                 Ann.Text :=
                                   Annotation_Texts.Make_Text
                                     ((I18n_Calls.Tr (Cmd.Get_Deprecation_Message (Sc), "app-text")));
                                 if Natural (Annotation_Vectors.Length (E.Annotations)) < Max_Annotations_Per_Entry then
                                    Annotation_Vectors.Append (E.Annotations, Ann);
                                 end if;
                              end;
                           end if;
                           Append_Group_Entry (Sec.Content.Groups, Category, Description, Priority, E);
                        end;
                     end if;
                  end;
               end loop;

               Sort_Groups_In_Place (Sec.Content.Groups);
               Sec.Title := Stored_Text.To_Stored ((I18n_Calls.Tr ("Commands:", "section-title")));
            end;

         when Section_Epilogue              =>
            if not Is_Root then
               Sec.Visible := False;
               return;
            end if;
            declare
               --  §4.6.J: epilogue is application-owned text (app-text).
               Epi : constant Aclida.UTF_8.UTF_8_String :=

                  (I18n_Calls.Tr ((Aclida.CLI.Text_Seam.Message_Text_Of (Root.Get_Epilogue (Root_Cmd))), "app-text"));
            begin
               if Epi'Length = 0 then
                  Sec.Visible := False;
                  return;
               end if;
               Sec.Content.Text := Stored_Text.To_Stored (Epi);
               --  llr_12_help.15: the epilogue is wrapped to the help width,
               --  like the header and the long description.
               Sec.Content.Wrap_On_Render := True;
            end;

         when Section_Environment_Variables =>
            --  Only emit when explicitly enabled via Set_Env_Section_In_Help.
            --  Pass 1: CLI options/flags with explicit or derivable env names.
            --  Pass 2: Standalone env entities from Add_Environment_Variable.
            --  @relation(FUNC-ENV-010)
            if not Root.Get_Env_Section_In_Help (Root_Cmd) then
               Sec.Visible := False;
               return;
            end if;
            declare
               N_Custom     : constant Natural := Root.Get_Custom_Arg_Count (Root_Cmd, Cmd_Id);
               N_Entities   : constant Natural := Root.Get_Env_Entity_Count (Root_Cmd);
               Env_Prefix   : constant Aclida.UTF_8.UTF_8_String :=
                 Aclida.CLI.Text_Seam.Message_Text_Of (Root.Get_Env_Prefix (Root_Cmd));
               --  Whether pass 1 created the reserved option-bound category:
               --  when it exists it is the first group and stays first
               --  (llr_17_env.22).
               Has_Reserved : Boolean := False;
            begin
               --  Pass 1: CLI args/options that carry an explicit or derivable env name.
               --  Only shown when Show_Option_Env_In_Env_Section is enabled — these
               --  names already appear via [env: NAME] in the Options section.
               if Root.Get_Show_Option_Env_In_Env_Section (Root_Cmd)
                 and then not Root.Is_Option_Env_Category_Hidden (Root_Cmd)
               then
                  for I in 1 .. N_Custom loop
                     declare
                        A         : constant Args.Argument_Access := Root.Get_Custom_Arg (Root_Cmd, Cmd_Id, I);
                        --  Single resolution point: the section lists exactly the
                        --  names the runtime binder reads — explicit mappings
                        --  as-is, derived only when prefix and long name exist.
                        --  @relation(REQ-ENVPREF-002) @relation(REQ-ENVPREF-001)
                        Effective : constant Aclida.UTF_8.UTF_8_String :=
                          Aclida.CLI.Text_Seam.Message_Text_Of
                            (Env.Resolve_Effective_Name
                               (Long_Name       => String_Types.To_String_Type (Args.Get_Long_Name (A)),
                                Prefix          => String_Types.To_String_Type (Env_Prefix),
                                Env_Name        => String_Types.To_String_Type (Args.Get_Env_Name (A)),
                                Env_Is_Explicit => Args.Is_Env_Explicit (A)));
                     begin
                        if Effective'Length > 0 then
                           declare
                              E : Definition_Entry;
                           begin
                              Set_Left_Column (E, Build_Env_Left_Column (A, Effective));
                              --  Identifier-like: "--" + flag name is NOT
                              --  translatable (tech-spec §3.2 / §4.6.J).
                              Set_Right_Column (E, ("--") & Args.Get_Long_Name (A));
                              E.Is_Hidden := False;
                              E.Is_Deprecated := False;
                              --  Pseudo-category title copied into the group
                              --  (§4.6.J: Section_Group.Title, ctxt "app-text").
                              Append_Group_Entry
                                (Sec.Content.Groups,
                                 (I18n_Calls.Tr ("Options", "app-text")),
                                 "",
                                 Root.Get_Option_Env_Category_Display_Priority (Root_Cmd),
                                 E);
                           end;
                        end if;
                     end;
                  end loop;
               end if;
               Has_Reserved := Natural (Group_Vectors.Length (Sec.Content.Groups)) > 0;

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
                              Category    : constant Aclida.UTF_8.UTF_8_String :=
                                (if Cat_Ref /= null
                                 then

                                    (I18n_Calls.Tr (Aclida.CLI.Arguments.Name_Of (Cat_Ref.all), "app-text"))
                                 else "");
                              Description : constant Aclida.UTF_8.UTF_8_String :=
                                (if Cat_Ref /= null
                                 then

                                    (I18n_Calls.Tr (Aclida.CLI.Arguments.Description_Of (Cat_Ref.all), "app-text"))
                                 else "");
                              E           : Definition_Entry;
                           begin
                              if not Args.Is_Hidden (A) then
                                 Set_Left_Column (E, Build_Env_Left_Column (A, (Args.Get_Env_Name (A))));
                                 --  §4.6.J: env-var descriptions (app-text).
                                 Set_Right_Column (E, (I18n_Calls.Tr (Args.Get_Description (A), "app-text")));
                                 E.Is_Hidden := False;
                                 E.Is_Deprecated := False;
                                 Build_Annotations (A, E, Context, Hide_Env_Name => True);
                                 Append_Group_Entry (Sec.Content.Groups, Category, Description, 0, E);
                              end if;
                           end;
                        end if;
                     end loop;
                  end loop;
               end;

               if Natural (Group_Vectors.Length (Sec.Content.Groups)) = 0 then
                  Sec.Visible := False;
                  return;
               end if;

               Sort_Groups_In_Place
                 (Sec.Content.Groups,
                  Pin_First => Has_Reserved and then Root.Is_Option_Env_Category_Pinned_First (Root_Cmd));
               Sec.Title := Stored_Text.To_Stored ((I18n_Calls.Tr ("Environment variables:", "section-title")));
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
               Count  : constant Natural := Cmd.Get_Exit_Code_Count (The_Cmd);
               Sorted : Cmd.Exit_Code_Entry_Array (1 .. Cmd.Max_Exit_Codes);
            begin
               if Count = 0 then
                  Sec.Visible := False;
                  return;
               end if;

               --  Insertion-sort the declared entries ascending by Code.
               for Source_Idx in 1 .. Count loop
                  declare
                     Entry_In  : constant Cmd.Exit_Code_Entry := Cmd.Get_Exit_Code_Entry (The_Cmd, Source_Idx);
                     Insert_At : Positive := Source_Idx;
                  begin
                     while Insert_At > 1 and then Cmd.Entry_Code (Sorted (Insert_At - 1)) > Cmd.Entry_Code (Entry_In)
                     loop
                        Sorted (Insert_At) := Sorted (Insert_At - 1);
                        Insert_At := Insert_At - 1;
                     end loop;
                     Sorted (Insert_At) := Entry_In;
                  end;
               end loop;

               for Idx in 1 .. Count loop
                  exit when Natural (Definition_Vectors.Length (Sec.Content.Entries)) >= Max_Entries_Per_Section;
                  declare
                     E        : Definition_Entry;
                     --  Decimal image without the leading space 'Image adds.
                     Code_Str : constant String :=
                       Ada.Strings.Fixed.Trim
                         (Integer'Image (Integer (Cmd.Entry_Code (Sorted (Idx)))), Ada.Strings.Both);
                  begin
                     Set_Left_Column (E, (Code_Str));
                     --  §4.6.J: exit-code descriptions (including the
                     --  framework-owned sysexits strings living in the IR)
                     --  translate like any Right_Column (ctxt "app-text").
                     Set_Right_Column (E, (I18n_Calls.Tr (Cmd.Entry_Description (Sorted (Idx)), "app-text")));
                     E.Is_Hidden := False;
                     E.Is_Deprecated := False;
                     Definition_Vectors.Append (Sec.Content.Entries, E);
                  end;
               end loop;

               Sec.Title := Stored_Text.To_Stored ((I18n_Calls.Tr ("Exit status:", "section-title")));
            end;

         when Section_Topics                =>
            --  Declared help-only entries  @relation(REQ-TOPIC-005)
            --  Opt-in surface: populated ONLY when at least one non-hidden
            --  Mode_Topic child exists; omitted otherwise (invisible),
            --  keeping every existing help output byte-identical — the exact
            --  exit-codes emptiness rule.  Entries follow registration order
            --  (definition list: name -> short description), mirroring the
            --  Subcommands listing order @relation(REQ-TOPIC-001).
            declare
               Sub_N : constant Natural := Cmd.Subcommand_Count (The_Cmd);
            begin
               for J in 1 .. Sub_N loop
                  exit when Natural (Definition_Vectors.Length (Sec.Content.Entries)) >= Max_Entries_Per_Section;
                  declare
                     Sid : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Cmd, J);
                     Sc  : constant Cmd.Command := Cmd.Get_Command (Registry, Sid);
                     E   : Definition_Entry;
                  begin
                     if Cmd.Is_Topic_Mode (Sc) and then not Cmd.Is_Hidden (Sc) then
                        Set_Left_Column (E, (Cmd.Get_Name (Sc)));
                        --  §4.6.J: topic descriptions (app-text).
                        Set_Right_Column (E, (I18n_Calls.Tr (Cmd.Get_Description (Sc), "app-text")));
                        E.Is_Hidden := False;
                        E.Is_Deprecated := False;
                        Definition_Vectors.Append (Sec.Content.Entries, E);
                     end if;
                  end;
               end loop;

               if Natural (Definition_Vectors.Length (Sec.Content.Entries)) = 0 then
                  Sec.Visible := False;
                  return;
               end if;

               Sec.Title := Stored_Text.To_Stored ((I18n_Calls.Tr ("Topics:", "section-title")));
            --  @relation(REQ-TOPIC-006)
            end;

         when others                        =>
            Sec.Visible := False;

      end case;
   end Fill_Section;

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
   begin
      Build_Help_Document_With_Capabilities (Root_Cmd, Command_Id, Path, Width, Termicap.Capabilities.Get, Document);
   end Build_Help_Document;

   procedure Build_Help_Document_With_Capabilities
     (Root_Cmd   : not null Aclida.CLI.Commands.Root_Command.Root_Command_Access;
      Command_Id : Cmd.Command_Id;
      Path       : Cmd.Command_Path;
      Width      : Positive;
      Caps       : Termicap.Capabilities.Terminal_Capabilities;
      Document   : in out Aclida.CLI.Help.Help_Document)
   is
      --  The registry and command copies the builder needs live behind one
      --  heap allocation so one release pair covers both (A5/P6).
      type Builder_Copies is record
         Registry : Cmd.Command_Registry;
         Command  : Cmd.Command;
      end record;
      type Builder_Copies_Ptr is access Builder_Copies;
      procedure Free_Copies is new Ada.Unchecked_Deallocation (Builder_Copies, Builder_Copies_Ptr);

      Copies : Builder_Copies_Ptr := null;

   begin
      --  Own the IR on the heap: release any previous document, allocate a
      --  fresh one, then fill it.  The handle never carries the IR by value
      --  (Track 2 / A22).
      if Document.IR /= null then
         Aclida.CLI.Help.Free (Document);
      end if;
      Document.IR := new Help_Document_IR;
      Aclida.CLI.Help.Note_Document_Allocated;

      --  P9: snapshot layout, palette and capabilities before any section is
      --  filled, because the fillers style while building.
      Document.IR.Layout := Root.Get_Help_Layout (Root_Cmd);
      Document.IR.Styles := Root.Get_Help_Styles (Root_Cmd);
      Document.IR.Caps := Caps;

      begin
         --  Snapshot the registry into the allocated record through the
         --  internal copy-out seam: a by-value return of Command_Registry
         --  (the public Get_Registry that ADR-0043 L5 removed) is built in
         --  this frame as a ~9 MB temporary, which overflows the
         --  8 MiB stack under vss (KI-037). Root_Command.Internal stays
         --  (ADR-0043, T3-10).
         Copies := new Builder_Copies'(Registry => <>, Command => <>);
         Note_Builder_Allocated;
         Aclida.CLI.Commands.Root_Command.Internal.Copy_Registry (Root_Cmd, Copies.Registry);
         Copies.Command := Cmd.Get_Command (Copies.Registry, Command_Id);

         declare
            Registry : Cmd.Command_Registry renames Copies.Registry;
            The_Cmd  : Cmd.Command renames Copies.Command;
            Is_Root  : constant Boolean := Cmd.Is_Root_Command (The_Cmd);
            Path_Str : constant Aclida.UTF_8.UTF_8_String :=
              Aclida.CLI.Text_Seam.Message_Text_Of (Root.Get_Path_String (Root_Cmd, Path));

            Use_Custom_Order : constant Boolean := Root.Has_Section_Order (Root_Cmd);
         begin
            declare
               IR : Help_Document_IR renames Document.IR.all;

               --  Append a blank section of Kind / Content to IR.Sections and
               --  return a reference to it, so the filler writes it in place
               --  (ADR-0036 decision P4/P5).
               function Begin_Section
                 (Kind : Section_Kind; Content : Section_Content_Kind) return not null access Help_Section is
               begin
                  Section_Vectors.Append (IR.Sections, IR.Seed_Section);
                  declare
                     S : constant not null access Help_Section :=
                       Section_Vectors.Reference (IR.Sections, Section_Vectors.Last_Index (IR.Sections));
                  begin
                     S.Kind := Kind;
                     S.Title := Stored_Text.To_Stored ("");
                     S.Description := Stored_Text.To_Stored ("");
                     S.Visible := True;
                     case Content is
                        when Content_Definition_List =>
                           S.Content := IR.Seed_Entries;

                        when Content_Group_List      =>
                           S.Content := IR.Seed_Groups;

                        when Content_Free_Text       =>
                           null;
                     end case;
                  end;
                  return Section_Vectors.Reference (IR.Sections, Section_Vectors.Last_Index (IR.Sections));
               end Begin_Section;

               procedure Drop_Last_Section is
               begin
                  Section_Vectors.Delete_Last (IR.Sections);
               end Drop_Last_Section;

               procedure Add_Section (Kind : Section_Kind) is
               begin
                  --  Capacity guard: a section that does not fit is not built
                  --  (it could not be appended anyway).  Observable output is
                  --  unchanged.
                  if Natural (Section_Vectors.Length (IR.Sections)) >= Max_Sections then
                     return;
                  end if;
                  declare
                     S : constant not null access Help_Section := Begin_Section (Kind, Content_Kind_For (Kind));
                  begin
                     Fill_Section
                       (Kind,
                        S,
                        Root_Cmd,
                        The_Cmd,
                        Command_Id,
                        Registry,
                        Path_Str,
                        Is_Root,
                        Aclida.CLI.Help.Context_Of (Document));
                     --  P13: a hidden section is still built (same i18n
                     --  call sequence) and then dropped.
                     if Root.Is_Section_Hidden (Root_Cmd, Kind) or else not S.Visible then
                        Drop_Last_Section;
                     end if;
                  end;
               end Add_Section;
            begin
               Section_Vectors.Clear (IR.Sections);
               IR.Width := Width;
               IR.App_Name := Stored_Text.To_Stored (Aclida.CLI.Text_Seam.Message_Text_Of (Root.Get_Name (Root_Cmd)));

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
         end;
      exception
         when others =>
            --  Release the registry / command copies on every path; the IR
            --  handle is released by the caller (Generate_Help).
            if Copies /= null then
               Free_Copies (Copies);
               Note_Builder_Freed;
               Copies := null;
            end if;
            raise;
      end;

      --  Normal path: release both copies, then the counter observes 0.
      Free_Copies (Copies);
      Note_Builder_Freed;
   end Build_Help_Document_With_Capabilities;

end Aclida.CLI.Help.Builder;
