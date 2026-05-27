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

with Ada.Characters.Handling;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;

package body Aclida.CLI.Help.Builder
  with SPARK_Mode => Off
is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;

   --  U+2026 HORIZONTAL ELLIPSIS encoded as UTF-8 (three bytes: 0xE2 0x80 0xA6).
   --  Used to mark variadic positional placeholders without embedding a
   --  non-Latin-1 literal directly. Falls back to three dots when unsupported
   --  by the selected string backend.
   --  @relation(FUNC-HELP-013)
   --  @relation(FUNC-HELP-014)
   Variadic_Ellipsis : constant String_Type :=
     Get_Value_Or
       (Decode_UTF_8
          (Character'Val (16#E2#)
           & Character'Val (16#80#)
           & Character'Val (16#A6#)),
        To_String_Type ("..."));

   function Find_Group_Index
     (Groups : Group_List; Title : String_Type) return Natural
   is
      Count : constant Natural := Natural (Group_Vectors.Length (Groups));
   begin
      for I in 1 .. Count loop
         if Group_Vectors.Element (Groups, I).Title = Title then
            return I;
         end if;
      end loop;
      return 0;
   end Find_Group_Index;

   function Comes_Before (Left, Right : Section_Group) return Boolean is
   begin
      return
        Left.Display_Priority < Right.Display_Priority
        or else (Left.Display_Priority = Right.Display_Priority
                 and then Left.Title < Right.Title);
   end Comes_Before;

   procedure Insert_Sorted_Group
     (Groups : in out Group_List; Group : Section_Group)
   is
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
            Group_Vectors.Replace_Element
              (Groups, I + 1, Group_Vectors.Element (Groups, I));
         end loop;
         Group_Vectors.Replace_Element (Groups, Pos, Group);
      end if;
   end Insert_Sorted_Group;

   procedure Append_Group_Entry
     (Groups      : in out Group_List;
      Title       : String_Type;
      Description : String_Type;
      Priority    : Integer;
      Def_Entry   : Definition_Entry)
   is
      Group_Index : constant Natural := Find_Group_Index (Groups, Title);
   begin
      if Group_Index = 0 then
         declare
            Group : Section_Group;
         begin
            Group.Title := Title;
            Group.Description := Description;
            Group.Display_Priority := Priority;
            Definition_Vectors.Append (Group.Entries, Def_Entry);
            Group_Vectors.Append (Groups, Group);
         end;
      else
         declare
            Group : Section_Group :=
              Group_Vectors.Element (Groups, Group_Index);
         begin
            Definition_Vectors.Append (Group.Entries, Def_Entry);
            Group_Vectors.Replace_Element (Groups, Group_Index, Group);
         end;
      end if;
   end Append_Group_Entry;

   function Sort_Groups (Groups : Group_List) return Group_List is
      Sorted        : Group_List (Max_Groups_Per_Section);
      Count         : constant Natural :=
        Natural (Group_Vectors.Length (Groups));
      Uncategorized : Natural := 0;
   begin
      for I in 1 .. Count loop
         declare
            Group : constant Section_Group :=
              Group_Vectors.Element (Groups, I);
         begin
            if Length (Group.Title) = 0 then
               Uncategorized := I;
            else
               Insert_Sorted_Group (Sorted, Group);
            end if;
         end;
      end loop;

      if Uncategorized /= 0 then
         Group_Vectors.Append
           (Sorted, Group_Vectors.Element (Groups, Uncategorized));
      end if;

      return Sorted;
   end Sort_Groups;

   --  Append a section to the document (capacity guarded).
   procedure Append_Sec (Doc : in out Help_Document; Sec : Help_Section) is
   begin
      if Natural (Section_Vectors.Length (Doc.Sections)) < Max_Sections then
         Section_Vectors.Append (Doc.Sections, Sec);
      end if;
   end Append_Sec;

   function Command_Has_Registered_Positionals
     (Root_Cmd : Root.Root_Command_Access; Target_Cmd_Id : Cmd.Command_Id)
      return Boolean
   is
      N : constant Natural :=
        Root.Get_Custom_Arg_Count (Root_Cmd, Target_Cmd_Id);
   begin
      for I in 1 .. N loop
         declare
            A : constant Args.Argument_Access :=
              Root.Get_Custom_Arg (Root_Cmd, Target_Cmd_Id, I);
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
   function Build_Positional_Placeholder
     (Arg : Args.Argument_Access) return String_Type
   is
      Name   : constant String_Type := Args.Get_Name (Arg);
      Open   : constant String_Type :=
        (if Args.Is_Required (Arg)
         then To_String_Type ("<")
         else To_String_Type ("["));
      Close  : constant String_Type :=
        (if Args.Is_Required (Arg)
         then To_String_Type (">")
         else To_String_Type ("]"));
      Suffix : constant String_Type :=
        (if Args.Is_Variadic (Arg) then Variadic_Ellipsis else Empty_String);
   begin
      return Open & Name & Suffix & Close;
   end Build_Positional_Placeholder;

   --  Build left-column text: [-X, ]--name[ <META>]
   --  @relation(FUNC-HELP-001)
   function Build_Left_Column (Arg : Args.Argument_Access) return String_Type
   is
      Long_Name   : constant String := To_Latin_1 (Args.Get_Name (Arg));
      Short_Ch    : constant Character := Args.Get_Short_Name (Arg);
      Is_Flg      : constant Boolean := Args.Is_Flag (Arg);
      Long_Pfx    : constant String :=
        (if Is_Flg and then not Args.Has_Negation_Suppressed (Arg)
         then "--[no-]"
         else "--");
      Meta        : String (1 .. Long_Name'Length);
      Meta_Suffix : constant String :=
        (if not Is_Flg and then Args.Is_Variadic (Arg)
         then To_Latin_1 (Variadic_Ellipsis)
         else "");
   begin
      for K in Long_Name'Range loop
         if Long_Name (K) = '-' then
            Meta (K) := '_';
         else
            Meta (K) := Ada.Characters.Handling.To_Upper (Long_Name (K));
         end if;
      end loop;
      if Short_Ch /= ASCII.NUL then
         if Is_Flg then
            return
              To_String_Type ("-" & Short_Ch & ", " & Long_Pfx & Long_Name);
         else
            return
              To_String_Type
                ("-"
                 & Short_Ch
                 & ", --"
                 & Long_Name
                 & " <"
                 & Meta
                 & Meta_Suffix
                 & ">");
         end if;
      else
         if Is_Flg then
            return To_String_Type (Long_Pfx & Long_Name);
         else
            return
              To_String_Type
                ("--" & Long_Name & " <" & Meta & Meta_Suffix & ">");
         end if;
      end if;
   end Build_Left_Column;

   --  Build and populate the annotation list for one option/flag entry.
   --  Order: Arity, Default, Allowed, Env, Deprecated (ÃÂ§4.2.1 canonical order).
   --  @relation(FUNC-HELP-005) @relation(FUNC-HELP-006) @relation(FUNC-HELP-007)
   --  @relation(FUNC-HELP-008)
   procedure Build_Annotations
     (Arg        : Args.Argument_Access;
      E          : in out Definition_Entry;
      Env_Prefix : String_Type := Empty_String) is
   begin
      --  1. Arity annotation
      declare
         Arity_S : constant String_Type :=
           To_String_Type (Get_Arity_Description (Args.Get_Arity (Arg)));
         Ann     : Annotation (Annot_Arity);
      begin
         if Length (Arity_S) > 0 then
            Ann.Text := Arity_S;
            if Natural (Annotation_Vectors.Length (E.Annotations))
              < Max_Annotations_Per_Entry
            then
               Annotation_Vectors.Append (E.Annotations, Ann);
            end if;
         end if;
      end;
      --  2. Default value annotation (options and visible flag defaults)
      if not Args.Is_Flag (Arg) or else not Args.Has_Default_Value_Hidden (Arg)
      then
         declare
            Def_S : constant String_Type :=
              Args.Get_Default_Value_As_String (Arg);
            Ann   : Annotation (Annot_Default_Value);
         begin
            if Length (Def_S) > 0 then
               Ann.Text := Def_S;
               if Natural (Annotation_Vectors.Length (E.Annotations))
                 < Max_Annotations_Per_Entry
               then
                  Annotation_Vectors.Append (E.Annotations, Ann);
               end if;
            end if;
         end;
      end if;
      --  3. Allowed values annotation
      declare
         Allowed_S : constant String_Type :=
           Args.Get_Allowed_Values_Description (Arg.all);
         Ann       : Annotation (Annot_Allowed_Values);
      begin
         if Length (Allowed_S) > 0 then
            Ann.Text := Allowed_S;
            if Natural (Annotation_Vectors.Length (E.Annotations))
              < Max_Annotations_Per_Entry
            then
               Annotation_Vectors.Append (E.Annotations, Ann);
            end if;
         end if;
      end;
      --  4. Env annotation Ã¢ÂÂ explicit or prefix-derived
      declare
         Has_Explicit : constant Boolean := Args.Is_Env_Explicit (Arg);
         Long_Name    : constant String_Type := Args.Get_Long_Name (Arg);
         Has_Prefix   : constant Boolean :=
           Length (Env_Prefix) > 0 and then Length (Long_Name) > 0;
      begin
         if Has_Explicit or else Has_Prefix then
            declare
               Ann : Annotation (Annot_Env);
            begin
               if Has_Explicit then
                  Ann.Env_Name := Args.Get_Env_Name (Arg);
               else
                  --  Derive env name: PREFIX_LONG_NAME (uppercase, dashesÃ¢ÂÂunderscores)
                  declare
                     Raw     : constant String :=
                       To_Latin_1 (Env_Prefix) & "_" & To_Latin_1 (Long_Name);
                     Derived : String := Raw;
                  begin
                     for I in Derived'Range loop
                        if Derived (I) in 'a' .. 'z' then
                           Derived (I) :=
                             Character'Val (Character'Pos (Derived (I)) - 32);
                        elsif Derived (I) = '-' then
                           Derived (I) := '_';
                        end if;
                     end loop;
                     Ann.Env_Name := To_String_Type (Derived);
                  end;
               end if;
               Ann.Is_Sensitive := Args.Is_Sensitive (Arg);
               Ann.Allow_Empty := Args.Has_Allow_Empty_Env (Arg);
               if Natural (Annotation_Vectors.Length (E.Annotations))
                 < Max_Annotations_Per_Entry
               then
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
            Ann.Text := Args.Get_Deprecation_Message (Arg);
            if Natural (Annotation_Vectors.Length (E.Annotations))
              < Max_Annotations_Per_Entry
            then
               Annotation_Vectors.Append (E.Annotations, Ann);
            end if;
         end;
      end if;
   end Build_Annotations;

   --  Build the Section_Options content (fully populated group list).
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-009) @relation(FUNC-HELP-012)
   function Build_Options_Section
     (Root_Cmd : Root.Root_Command_Access; Target_Cmd_Id : Cmd.Command_Id)
      return Help_Section
   is
      type Group_List_Ptr is access Group_List;

      Groups    : Group_List (Max_Groups_Per_Section);
      Target    : constant Cmd.Command_Id := Target_Cmd_Id;
      Is_Root_C : constant Boolean :=
        Target_Cmd_Id = Root.Get_Command_Id (Root_Cmd);

      --  Built-in flag descriptions
      Builtin_Help_Short    : constant Character := 'h';
      Builtin_Help_Long     : constant String_Type := To_String_Type ("help");
      Builtin_Help_Desc     : constant String_Type :=
        To_String_Type ("Display this help message and exit");
      Builtin_Version_Short : constant Character := 'V';
      Builtin_Version_Long  : constant String_Type :=
        To_String_Type ("version");
      Builtin_Version_Desc  : constant String_Type :=
        To_String_Type ("Display version information and exit");

      Actual_Help_Short : Character := Builtin_Help_Short;
      N                 : constant Natural :=
        Root.Get_Custom_Arg_Count (Root_Cmd, Target);

   begin
      --  Detect if -h was taken by a user option.
      for I in 1 .. N loop
         declare
            A : constant Args.Argument_Access :=
              Root.Get_Custom_Arg (Root_Cmd, Target, I);
         begin
            if Args.Get_Short_Name (A) = 'h' then
               Actual_Help_Short := '?';
            end if;
         end;
      end loop;

      --  Collect user-defined options/flags.
      for I in 1 .. N loop
         declare
            A : constant Args.Argument_Access :=
              Root.Get_Custom_Arg (Root_Cmd, Target, I);
         begin
            if not Args.Is_Hidden (A) and then not Args.Is_Argument (A) then
               declare
                  Category    : constant String_Type := Args.Get_Category (A);
                  Description : constant String_Type :=
                    (if Length (Category) > 0
                     then
                       Root.Get_Option_Category_Description
                         (Root_Cmd, Category)
                     else Empty_String);
                  Priority    : constant Integer :=
                    (if Length (Category) > 0
                     then
                       Root.Get_Option_Category_Display_Priority
                         (Root_Cmd, Category)
                     else 0);
                  E           : Definition_Entry;
               begin
                  E.Left_Column := Build_Left_Column (A);
                  E.Right_Column := Args.Get_Description (A);
                  E.Is_Hidden := False;
                  E.Is_Deprecated := Args.Is_Deprecated (A);
                  Build_Annotations (A, E, Root.Get_Env_Prefix (Root_Cmd));
                  Append_Group_Entry
                    (Groups, Category, Description, Priority, E);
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
           To_String_Type ("-" & Actual_Help_Short & ", --")
           & Builtin_Help_Long;
         Help_E.Right_Column := Builtin_Help_Desc;
         Help_E.Is_Hidden := False;
         Help_E.Is_Deprecated := False;
         Append_Group_Entry (Groups, Empty_String, Empty_String, 0, Help_E);

         if Is_Root_C then
            Version_E.Left_Column :=
              To_String_Type ("-" & Builtin_Version_Short & ", --")
              & Builtin_Version_Long;
            Version_E.Right_Column := Builtin_Version_Desc;
            Version_E.Is_Hidden := False;
            Version_E.Is_Deprecated := False;
            Append_Group_Entry
              (Groups, Empty_String, Empty_String, 0, Version_E);
         end if;
      end;

      declare
         type Section_Ptr is access Help_Section;
         Sorted_Groups : constant Group_List := Sort_Groups (Groups);
         Grps_Ptr      : constant Group_List_Ptr :=
           new Group_List (Max_Groups_Per_Section);
         Sec_Ptr       : Section_Ptr;
         Count         : constant Natural :=
           Natural (Group_Vectors.Length (Sorted_Groups));
      begin
         for I in 1 .. Count loop
            Group_Vectors.Append
              (Grps_Ptr.all, Group_Vectors.Element (Sorted_Groups, I));
         end loop;
         Sec_Ptr :=
           new Help_Section'
             (Kind        => Section_Options,
              Title       => To_String_Type ("Options:"),
              Description => Empty_String,
              Visible     => True,
              Content     =>
                (Kind => Content_Group_List, Groups => Grps_Ptr.all));
         return Sec_Ptr.all;
      end;
   end Build_Options_Section;

   function Build_Positional_Arguments_Section
     (Root_Cmd : Root.Root_Command_Access; Target_Cmd_Id : Cmd.Command_Id)
      return Help_Section
   is
      type Def_List_Ptr is access Definition_List;
      type Help_Section_Ptr is access Help_Section;

      Entries_Ptr : constant Def_List_Ptr :=
        new Definition_List (Max_Entries_Per_Section);
      N           : constant Natural :=
        Root.Get_Custom_Arg_Count (Root_Cmd, Target_Cmd_Id);
   begin
      for I in 1 .. N loop
         declare
            A : constant Args.Argument_Access :=
              Root.Get_Custom_Arg (Root_Cmd, Target_Cmd_Id, I);
         begin
            if Args.Is_Argument (A) and then not Args.Is_Hidden (A) then
               declare
                  E : Definition_Entry;
               begin
                  E.Left_Column := Build_Positional_Placeholder (A);
                  E.Right_Column := Args.Get_Description (A);
                  E.Is_Hidden := False;
                  E.Is_Deprecated := Args.Is_Deprecated (A);
                  Build_Annotations (A, E, Root.Get_Env_Prefix (Root_Cmd));

                  if Natural (Definition_Vectors.Length (Entries_Ptr.all))
                    < Max_Entries_Per_Section
                  then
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
            Content     =>
              (Kind           => Content_Free_Text,
               Text           => Empty_String,
               Wrap_On_Render => False));
      end if;

      declare
         Sec_Ptr : constant Help_Section_Ptr :=
           new Help_Section'
             (Kind        => Section_Positional_Arguments,
              Title       => To_String_Type ("Arguments:"),
              Description => Empty_String,
              Visible     => True,
              Content     =>
                (Kind => Content_Definition_List, Entries => Entries_Ptr.all));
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
              Content     =>
                (Kind           => Content_Free_Text,
                 Text           => Empty_String,
                 Wrap_On_Render => False));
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
               Nam     : constant String :=
                 To_Latin_1 (Root.Get_Name (Root_Cmd));
               Ver     : constant String :=
                 To_Latin_1 (Root.Get_Version (Root_Cmd));
               Authors : constant Args.String_Type_Array :=
                 Root.Get_Authors (Root_Cmd);
               Buf     : String (1 .. 2048) := [others => ' '];
               P       : Natural := 0;
            begin
               for C of Nam loop
                  P := P + 1;
                  Buf (P) := C;
               end loop;
               if Ver'Length > 0 then
                  P := P + 1;
                  Buf (P) := ' ';
                  for C of Ver loop
                     P := P + 1;
                     Buf (P) := C;
                  end loop;
               end if;
               --  Single-line authors: "Authors: A, B, C" (ÃÂ§4.2.1 Pass A).
               if Authors'Length > 0 then
                  declare
                     LF       : constant Character := ASCII.LF;
                     Auth_Hdr : constant String := "Authors: ";
                  begin
                     P := P + 1;
                     Buf (P) := LF;
                     for Ch of Auth_Hdr loop
                        P := P + 1;
                        Buf (P) := Ch;
                     end loop;
                     for I in Authors'Range loop
                        declare
                           Auth_S : constant String :=
                             To_Latin_1 (Authors (I));
                        begin
                           for Ch of Auth_S loop
                              P := P + 1;
                              Buf (P) := Ch;
                           end loop;
                        end;
                        if I < Authors'Last then
                           P := P + 1;
                           Buf (P) := ',';
                           P := P + 1;
                           Buf (P) := ' ';
                        end if;
                     end loop;
                  end;
               end if;
               return
                 (Kind        => Section_Header,
                  Title       => Empty_String,
                  Description => Empty_String,
                  Visible     => True,
                  Content     =>
                    (Kind           => Content_Free_Text,
                     Text           => To_String_Type (Buf (1 .. P)),
                     Wrap_On_Render => False));
            end;

         when Section_Usage                 =>
            declare
               Has_Sub          : constant Boolean :=
                 Cmd.Has_Subcommands (The_Cmd);
               Show_Positionals : constant Boolean :=
                 Command_Has_Registered_Positionals (Root_Cmd, Cmd_Id);
               Name_Str         : constant String_Type :=
                 Root.Get_Name (Root_Cmd);
               Prefix           : constant String_Type :=
                 To_String_Type ("Usage: ")
                 & (if Path_Str'Length > 0
                    then To_String_Type (Path_Str)
                    else Name_Str);
               Opts_Tag         : constant String_Type :=
                 To_String_Type ("[OPTIONS]");
               Cmd_Tag          : constant String_Type :=
                 To_String_Type ("[COMMAND]");
               N                : constant Natural :=
                 Root.Get_Custom_Arg_Count (Root_Cmd, Cmd_Id);
               Usage_Text       : String_Type := Empty_String;

               procedure Append_Text (Text : String_Type) is
               begin
                  Usage_Text := Usage_Text & Text;
               end Append_Text;
            begin
               Append_Text (Prefix);
               Append_Text (To_String_Type (" ") & Opts_Tag);
               if Has_Sub then
                  Append_Text (To_String_Type (" ") & Cmd_Tag);
               end if;

               if Show_Positionals then
                  for I in 1 .. N loop
                     declare
                        A : constant Args.Argument_Access :=
                          Root.Get_Custom_Arg (Root_Cmd, Cmd_Id, I);
                     begin
                        if Args.Is_Argument (A) and then not Args.Is_Hidden (A)
                        then
                           Append_Text
                             (To_String_Type (" ")
                              & Build_Positional_Placeholder (A));
                        end if;
                     end;
                  end loop;
               end if;

               return
                 (Kind        => Section_Usage,
                  Title       => Empty_String,
                  Description => Empty_String,
                  Visible     => True,
                  Content     =>
                    (Kind           => Content_Free_Text,
                     Text           => Usage_Text,
                     Wrap_On_Render => False));
            end;

         when Section_Description           =>
            declare
               Desc : String_Type;
            begin
               if Cmd.Has_Long_Description (The_Cmd) then
                  Desc := To_String_Type (Cmd.Get_Long_Description (The_Cmd));
               else
                  Desc := To_String_Type (Cmd.Get_Description (The_Cmd));
               end if;
               if Length (Desc) = 0 then
                  return Invisible_Section;
               end if;
               return
                 (Kind        => Section_Description,
                  Title       => Empty_String,
                  Description => Empty_String,
                  Visible     => True,
                  Content     =>
                    (Kind           => Content_Free_Text,
                     Text           => Desc,
                     Wrap_On_Render => True));
            end;

         when Section_Positional_Arguments  =>
            if not Command_Has_Registered_Positionals (Root_Cmd, Cmd_Id) then
               return Invisible_Section;
            end if;
            declare
               type Help_Section_Ptr is access Help_Section;
               Sec_Ptr : constant Help_Section_Ptr :=
                 new Help_Section'
                   (Build_Positional_Arguments_Section (Root_Cmd, Cmd_Id));
            begin
               return Sec_Ptr.all;
            end;

         when Section_Options               =>
            --  Fully populated options section (ÃÂ§4.2.2 Pass A).
            declare
               type Help_Section_Ptr is access Help_Section;
               Sid     : constant Cmd.Command_Id := Cmd_Id;
               Sec_Ptr : constant Help_Section_Ptr :=
                 new Help_Section'(Build_Options_Section (Root_Cmd, Sid));
            begin
               return Sec_Ptr.all;
            end;

         when Section_Subcommands           =>
            if not Cmd.Has_Subcommands (The_Cmd) then
               return Invisible_Section;
            end if;
            declare
               type Group_List_Ptr is access Group_List;

               Sub_N      : constant Natural := Cmd.Subcommand_Count (The_Cmd);
               Raw_Groups : Group_List (Max_Groups_Per_Section);
               Grps_Ptr   : constant Group_List_Ptr :=
                 new Group_List (Max_Groups_Per_Section);
            begin
               for J in 1 .. Sub_N loop
                  declare
                     Sid : constant Cmd.Command_Id :=
                       Cmd.Get_Subcommand_Id (The_Cmd, J);
                     Sc  : constant Cmd.Command :=
                       Cmd.Get_Command (Registry, Sid);
                  begin
                     if not Cmd.Is_Hidden (Sc) then
                        declare
                           Category    : constant String_Type :=
                             To_String_Type (Cmd.Get_Category (Sc));
                           Description : constant String_Type :=
                             (if Length (Category) > 0
                              then
                                Root.Get_Command_Category_Description
                                  (Root_Cmd, Category)
                              else Empty_String);
                           Priority    : constant Integer :=
                             (if Length (Category) > 0
                              then
                                Root.Get_Command_Category_Display_Priority
                                  (Root_Cmd, Category)
                              else 0);
                           E           : Definition_Entry;
                        begin
                           E.Left_Column := To_String_Type (Cmd.Get_Name (Sc));
                           E.Right_Column :=
                             To_String_Type (Cmd.Get_Description (Sc));
                           E.Is_Hidden := False;
                           E.Is_Deprecated := Cmd.Is_Deprecated (Sc);
                           if Cmd.Is_Deprecated (Sc) then
                              declare
                                 Ann : Annotation (Annot_Deprecated);
                              begin
                                 Ann.Text :=
                                   To_String_Type
                                     (Cmd.Get_Deprecation_Message (Sc));
                                 if Natural
                                      (Annotation_Vectors.Length
                                         (E.Annotations))
                                   < Max_Annotations_Per_Entry
                                 then
                                    Annotation_Vectors.Append
                                      (E.Annotations, Ann);
                                 end if;
                              end;
                           end if;
                           Append_Group_Entry
                             (Raw_Groups, Category, Description, Priority, E);
                        end;
                     end if;
                  end;
               end loop;

               declare
                  type Help_Section_Ptr is access Help_Section;
                  Sorted : constant Group_List := Sort_Groups (Raw_Groups);
                  Count  : constant Natural :=
                    Natural (Group_Vectors.Length (Sorted));
               begin
                  for I in 1 .. Count loop
                     Group_Vectors.Append
                       (Grps_Ptr.all, Group_Vectors.Element (Sorted, I));
                  end loop;

                  declare
                     Sec_Ptr : constant Help_Section_Ptr :=
                       new Help_Section'
                         (Kind        => Section_Subcommands,
                          Title       => To_String_Type ("Commands:"),
                          Description => Empty_String,
                          Visible     => True,
                          Content     =>
                            (Kind   => Content_Group_List,
                             Groups => Grps_Ptr.all));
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
               Epi : constant String_Type := Root.Get_Epilogue (Root_Cmd);
            begin
               if Length (Epi) = 0 then
                  return Invisible_Section;
               end if;
               return
                 (Kind        => Section_Epilogue,
                  Title       => Empty_String,
                  Description => Empty_String,
                  Visible     => True,
                  Content     =>
                    (Kind           => Content_Free_Text,
                     Text           => Epi,
                     Wrap_On_Render => False));
            end;

         when Section_Environment_Variables =>
            --  Only emit when explicitly enabled via Set_Env_Section_In_Help.
            if not Root.Get_Env_Section_In_Help (Root_Cmd) then
               return Invisible_Section;
            end if;
            declare
               type Def_List_Ptr is access Definition_List;
               type Help_Section_Ptr2 is access Help_Section;
               Entries_Ptr : constant Def_List_Ptr :=
                 new Definition_List (Max_Entries_Per_Section);
               Env_Prefix  : constant String_Type :=
                 Root.Get_Env_Prefix (Root_Cmd);
               Target      : constant Cmd.Command_Id := Cmd_Id;
               N           : constant Natural :=
                 Root.Get_Custom_Arg_Count (Root_Cmd, Target);
            begin
               for I in 1 .. N loop
                  declare
                     A         : constant Args.Argument_Access :=
                       Root.Get_Custom_Arg (Root_Cmd, Target, I);
                     Has_Exp   : constant Boolean := Args.Is_Env_Explicit (A);
                     Long_Name : constant String_Type :=
                       Args.Get_Long_Name (A);
                     Has_Der   : constant Boolean :=
                       Length (Env_Prefix) > 0 and then Length (Long_Name) > 0;
                  begin
                     if Has_Exp or else Has_Der then
                        declare
                           E        : Definition_Entry;
                           Env_Name : String_Type;
                        begin
                           if Has_Exp then
                              Env_Name := Args.Get_Env_Name (A);
                           else
                              declare
                                 Raw     : constant String :=
                                   To_Latin_1 (Env_Prefix)
                                   & "_"
                                   & To_Latin_1 (Long_Name);
                                 Derived : String := Raw;
                              begin
                                 for K in Derived'Range loop
                                    if Derived (K) in 'a' .. 'z' then
                                       Derived (K) :=
                                         Character'Val
                                           (Character'Pos (Derived (K)) - 32);
                                    elsif Derived (K) = '-' then
                                       Derived (K) := '_';
                                    end if;
                                 end loop;
                                 Env_Name := To_String_Type (Derived);
                              end;
                           end if;
                           E.Left_Column := Env_Name;
                           E.Right_Column :=
                             To_String_Type ("--" & To_Latin_1 (Long_Name));
                           E.Is_Hidden := False;
                           E.Is_Deprecated := False;
                           if Natural
                                (Definition_Vectors.Length (Entries_Ptr.all))
                             < Max_Entries_Per_Section
                           then
                              Definition_Vectors.Append (Entries_Ptr.all, E);
                           end if;
                        end;
                     end if;
                  end;
               end loop;

               if Natural (Definition_Vectors.Length (Entries_Ptr.all)) = 0
               then
                  return Invisible_Section;
               end if;

               declare
                  Sec_Ptr : constant Help_Section_Ptr2 :=
                    new Help_Section'
                      (Kind        => Section_Environment_Variables,
                       Title       =>
                         To_String_Type ("Environment variables:"),
                       Description => Empty_String,
                       Visible     => True,
                       Content     =>
                         (Kind    => Content_Definition_List,
                          Entries => Entries_Ptr.all));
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

   Default_Order :
     constant Aclida.CLI.Commands.Root_Command.Section_Order_Array :=
       [Section_Header,
        Section_Usage,
        Section_Description,
        Section_Positional_Arguments,
        Section_Options,
        Section_Subcommands,
        Section_Inherited_Options,
        Section_Environment_Variables,
        Section_Examples,
        Section_See_Also,
        Section_Epilogue,
        Section_Custom];

   ---------------------------------------------------------------------------
   --  Build_Help_Document
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   function Build_Help_Document
     (Root_Cmd   : Aclida.CLI.Commands.Root_Command.Root_Command_Access;
      Command_Id : Cmd.Command_Id;
      Path       : Cmd.Command_Path;
      Use_Path   : Boolean;
      Width      : Positive := Aclida.Defaults.Help.Default_Terminal_Width)
      return Aclida.CLI.Help.Help_Document
   is
      pragma Unreferenced (Use_Path);

      type Help_Document_Ptr is access Help_Document;
      type Command_Registry_Ptr is access Cmd.Command_Registry;
      type Command_Ptr is access Cmd.Command;
      Doc_Ptr  : constant Help_Document_Ptr := new Help_Document;
      Reg_Ptr  : constant Command_Registry_Ptr :=
        new Cmd.Command_Registry'(Root.Get_Registry (Root_Cmd));
      Cmd_Ptr  : constant Command_Ptr :=
        new Cmd.Command'(Cmd.Get_Command (Reg_Ptr.all, Command_Id));
      Doc      : Help_Document renames Doc_Ptr.all;
      Registry : Cmd.Command_Registry renames Reg_Ptr.all;
      The_Cmd  : Cmd.Command renames Cmd_Ptr.all;
      Is_Root  : constant Boolean := Cmd.Is_Root_Command (The_Cmd);

      Path_Str : constant String := Root.Get_Path_String (Root_Cmd, Path);

      Use_Custom_Order : constant Boolean := Root.Has_Section_Order (Root_Cmd);

      procedure Add_Section (Kind : Section_Kind) is
         type Help_Section_Ptr is access Help_Section;
         Ptr : constant Help_Section_Ptr :=
           new Help_Section'
             (Build_Section
                (Kind,
                 Root_Cmd,
                 The_Cmd,
                 Command_Id,
                 Registry,
                 Path_Str,
                 Is_Root));
      begin
         if Root.Is_Section_Hidden (Root_Cmd, Kind) then
            Ptr.Visible := False;
         end if;
         if Ptr.Visible then
            Append_Sec (Doc, Ptr.all);
         end if;
      end Add_Section;

   begin
      Doc.Width := Width;
      Doc.App_Name := Root.Get_Name (Root_Cmd);

      if Use_Custom_Order then
         declare
            Order_Raw :
              constant Aclida.CLI.Commands.Root_Command.Section_Order_Array :=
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

      return Doc;
   end Build_Help_Document;

end Aclida.CLI.Help.Builder;
