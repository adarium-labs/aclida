-------------------------------------------------------------------------------
--  Aclida_Unicode_Help_Tests - Help renderer Unicode survival (T8d)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  T8d (ADR-0019): end-to-end non-Latin-1 survival for the help pipeline.
--  Asserts that a command description carrying U+2026 (the variadic
--  ellipsis the original bug-class trigger) and an emoji ZWJ sequence
--  (U+1F468 U+200D U+1F4BB - "man technologist") flows byte-for-byte
--  from the Help_Document into the rendered output.

with Ada.Strings.Fixed;
with Aclida.UTF_8;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Builder;
with Aclida.CLI.Help.Renderer;
with Aclida.CLI.Help.Test_Seam;

package body Aclida_Unicode_Help_Tests is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Cmd renames Aclida.CLI.Command;
   package Args renames Aclida.CLI.Arguments;
   package Builder renames Aclida.CLI.Help.Builder;
   package Renderer renames Aclida.CLI.Help.Renderer;
   package Help renames Aclida.CLI.Help;

   use type Help.Annotation_Kind;

   --  Non-ASCII UTF-8 sequences for the constructor-to-reader tests, encoded
   --  byte by byte like the ones below:
   --    U+00E9 e-acute (C3 A9), U+2192 rightwards arrow (E2 86 92),
   --    U+1F600 grinning face (F0 9F 98 80)
   function Acute_Bytes return String
   is (Character'Val (16#C3#) & Character'Val (16#A9#));

   function Arrow_Bytes return String
   is (Character'Val (16#E2#) & Character'Val (16#86#) & Character'Val (16#92#));

   function Grin_Bytes return String
   is (Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#));

   --  UTF-8 byte sequences used as substrings to look for inside the
   --  rendered output. Encoded byte-by-byte (Character'Val (...)) so the
   --  literals stay 7-bit ASCII in the source file and survive every
   --  anystrings backend's source-encoding assumption.
   --
   --    U+2026 HORIZONTAL ELLIPSIS                     -> E2 80 A6
   --    U+1F468 U+200D U+1F4BB  (man technologist ZWJ) -> F0 9F 91 A8
   --                                                      E2 80 8D
   --                                                      F0 9F 92 BB
   function Ellipsis_Bytes return String
   is (Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#));

   function Emoji_ZWJ_Bytes return String
   is (Character'Val (16#F0#)
       & Character'Val (16#9F#)
       & Character'Val (16#91#)
       & Character'Val (16#A8#)
       & Character'Val (16#E2#)
       & Character'Val (16#80#)
       & Character'Val (16#8D#)
       & Character'Val (16#F0#)
       & Character'Val (16#9F#)
       & Character'Val (16#92#)
       & Character'Val (16#BB#));

   --  Helper: build a root command whose --truncate flag description
   --  carries the unicode payload. Returns the rendered help text.
   --
   --  Args.Set_Description / Args.Get_Description keep Aclida.UTF_8.UTF_8_String intact
   --  end-to-end, so the renderer is exercised on a path that preserves
   --  the original bytes; Cmd.Get_Description and Cmd.Get_Long_Description
   --  pre-existing return Standard.String via To_Latin_1 and discard
   --  non-Latin-1 code points, so they are not used here.
   function Render_Unicode_Help return Aclida.UTF_8.UTF_8_String is
      Unicode_Desc : constant Aclida.UTF_8.UTF_8_String :=
        ("Truncate output ") & (Ellipsis_Bytes) & (" with persona ") & (Emoji_ZWJ_Bytes);

      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "uhelp", Description => "ASCII-safe summary");

      Truncate_Flag : constant Args.Flag_Access := Args.New_Flag (Long_Name => "truncate", Description => Unicode_Desc);

      Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Root.Add_Flag (R, Truncate_Flag);
      Cmd.Path_Vectors.Append (Path, Root.Get_Command_Id (R));
      declare
         Doc : Aclida.CLI.Help.Help_Document;
      begin
         Builder.Build_Help_Document
           (Root_Cmd   => R,
            Command_Id => Root.Get_Command_Id (R),
            Path       => Path,
            Use_Path   => True,
            Width      => 120,
            Document   => Doc);
         return Renderer.Render (Doc, R);
      end;
   end Render_Unicode_Help;

   ---------------------------------------------------------------------------
   --  Test cases
   ---------------------------------------------------------------------------

   type Unicode_Help_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Unicode_Help_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Unicode_Help_Test_Case);

   procedure Test_Ellipsis_Survives (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Emoji_ZWJ_Survives (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Renderer_Does_Not_Crash (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Annotation_Text_Utf8_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Env_Annotation_Name_Utf8_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Definition_Columns_Utf8_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Example_Utf8_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Annotation_Equality_By_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Make_Annotation_Every_Text_Kind (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Annotation_Equality_By_Variant (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Unicode_Help_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Unicode Help Renderer Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Unicode_Help_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Ellipsis_Survives'Access, AUnit.Format ("U+2026 ellipsis bytes survive Renderer.Render")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Emoji_ZWJ_Survives'Access, AUnit.Format ("Emoji ZWJ sequence bytes survive Renderer.Render")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Renderer_Does_Not_Crash'Access,
          AUnit.Format ("Renderer.Render returns non-empty output for Unicode input")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Annotation_Text_Utf8_Round_Trip'Access,
          AUnit.Format ("Annotation text built from UTF-8 reads back byte for byte")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Annotation_Name_Utf8_Round_Trip'Access,
          AUnit.Format ("Env annotation name built from UTF-8 reads back byte for byte")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Definition_Columns_Utf8_Round_Trip'Access,
          AUnit.Format ("Definition entry columns built from UTF-8 read back byte for byte")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Example_Utf8_Round_Trip'Access, AUnit.Format ("Example description and command read back as UTF-8")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Annotation_Equality_By_Text'Access,
          AUnit.Format ("Annotations of one variant are equal exactly when their texts are equal")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Make_Annotation_Every_Text_Kind'Access,
          AUnit.Format ("Make_Annotation keeps the kind and the text of every text annotation kind")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Annotation_Equality_By_Variant'Access,
          AUnit.Format ("Annotations_Equal compares kind, then every component of the variant")));
   end Register_Tests;

   procedure Test_Ellipsis_Survives (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only that the U+2026 bytes reach the rendered help; no display-column width, padding or
      --  wrapping is measured (not llr_12_help.15)
      pragma Unreferenced (T);
      Output  : constant Aclida.UTF_8.UTF_8_String := Render_Unicode_Help;
      Pattern : constant Aclida.UTF_8.UTF_8_String := (Ellipsis_Bytes);
   begin
      Assert
        (Ada.Strings.Fixed.Index (Output, Pattern) > 0,
         "Rendered help must contain the U+2026 byte sequence end-to-end");
   end Test_Ellipsis_Survives;

   procedure Test_Emoji_ZWJ_Survives (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only that the emoji-ZWJ bytes reach the rendered help; no display-column width, padding or
      --  wrapping is measured (not llr_12_help.15)
      pragma Unreferenced (T);
      Output  : constant Aclida.UTF_8.UTF_8_String := Render_Unicode_Help;
      Pattern : constant Aclida.UTF_8.UTF_8_String := (Emoji_ZWJ_Bytes);
   begin
      Assert
        (Ada.Strings.Fixed.Index (Output, Pattern) > 0,
         "Rendered help must contain the emoji-ZWJ byte sequence end-to-end");
   end Test_Emoji_ZWJ_Survives;

   procedure Test_Renderer_Does_Not_Crash (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: robustness smoke test over Unicode input; no requirement states non-crash
      pragma Unreferenced (T);
      Output : constant Aclida.UTF_8.UTF_8_String := Render_Unicode_Help;
   begin
      Assert (Output'Length > 0, "Renderer must return non-empty output");
   end Test_Renderer_Does_Not_Crash;

   procedure Test_Annotation_Text_Utf8_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only that Text_Of returns the UTF-8 annotation text unchanged; no clause states it
      pragma Unreferenced (T);
      Text : constant Aclida.UTF_8.UTF_8_String := "caf" & Acute_Bytes & " " & Arrow_Bytes & " " & Grin_Bytes;
      Item : constant Help.Annotation := Help.Test_Seam.Make_Annotation (Help.Annot_Arity, Text);
   begin
      Assert (Help.Text_Of (Item) = Text, "Text_Of must return the UTF-8 text given to Make_Annotation unchanged");
   end Test_Annotation_Text_Utf8_Round_Trip;

   procedure Test_Env_Annotation_Name_Utf8_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only that Env_Name_Of returns the UTF-8 variable name unchanged; no clause states it
      pragma Unreferenced (T);
      Name : constant Aclida.UTF_8.UTF_8_String := "CAF" & Acute_Bytes & "_" & Grin_Bytes;
      Item : constant Help.Annotation :=
        Help.Test_Seam.Make_Env_Annotation (Env_Name => Name, Is_Sensitive => True, Allow_Empty => False);
   begin
      Assert
        (Help.Env_Name_Of (Item) = Name,
         "Env_Name_Of must return the UTF-8 environment variable name given to Make_Env_Annotation unchanged");
   end Test_Env_Annotation_Name_Utf8_Round_Trip;

   procedure Test_Definition_Columns_Utf8_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only that the column accessors return UTF-8 text unchanged; no layout is measured
      pragma Unreferenced (T);
      Left  : constant Aclida.UTF_8.UTF_8_String := "--caf" & Acute_Bytes & " " & Arrow_Bytes;
      Right : constant Aclida.UTF_8.UTF_8_String := "description " & Grin_Bytes;
      Item  : constant Help.Definition_Entry := Help.Test_Seam.Make_Definition_Entry (Left, Right);
   begin
      Assert (Help.Left_Column_Of (Item) = Left, "Left_Column_Of must return the left column unchanged");
      Assert (Help.Right_Column_Of (Item) = Right, "Right_Column_Of must return the right column unchanged");
   end Test_Definition_Columns_Utf8_Round_Trip;

   procedure Test_Example_Utf8_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only that Description_Of and Command_Of return the Make_Example texts unchanged; no
      --  clause states the constructor contract
      pragma Unreferenced (T);
      Description : constant Aclida.UTF_8.UTF_8_String := "Run " & Arrow_Bytes & " the server";
      Command     : constant Aclida.UTF_8.UTF_8_String := "app caf" & Acute_Bytes & " run " & Grin_Bytes;
      Item        : constant Help.Example_Entry := Help.Make_Example (Description, Command);
   begin
      Assert (Help.Description_Of (Item) = Description, "Description_Of must return the description unchanged");
      Assert (Help.Command_Of (Item) = Command, "Command_Of must return the command unchanged");
   end Test_Example_Utf8_Round_Trip;

   procedure Test_Annotation_Equality_By_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only that Annotations_Equal compares UTF-8 texts; no clause states the equality rule
      pragma Unreferenced (T);
      First : constant Help.Annotation := Help.Test_Seam.Make_Annotation (Help.Annot_Arity, "x" & Acute_Bytes);
      Same  : constant Help.Annotation := Help.Test_Seam.Make_Annotation (Help.Annot_Arity, "x" & Acute_Bytes);
      Other : constant Help.Annotation := Help.Test_Seam.Make_Annotation (Help.Annot_Arity, "x" & Arrow_Bytes);
   begin
      Assert (Help.Annotations_Equal (First, Same), "two text annotations of equal UTF-8 text must be equal");
      Assert
        (not Help.Annotations_Equal (First, Other), "two text annotations of different UTF-8 text must not be equal");
   end Test_Annotation_Equality_By_Text;

   procedure Test_Make_Annotation_Every_Text_Kind (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only the constructor postcondition (kind and text kept) for each text kind; no clause
      --  states the constructor contract
      pragma Unreferenced (T);
      Text : constant Aclida.UTF_8.UTF_8_String := "caf" & Acute_Bytes;
   begin
      for Kind in Help.Annotation_Kind loop
         if Kind /= Help.Annot_Env and then Kind /= Help.Annot_Allowed_Values_Detailed then
            declare
               Item : constant Help.Annotation := Help.Test_Seam.Make_Annotation (Kind, Text);
            begin
               Assert (Item.Kind = Kind, "Make_Annotation must keep the requested kind");
               Assert (Help.Text_Of (Item) = Text, "Make_Annotation must keep the text");
            end;
         end if;
      end loop;
   end Test_Make_Annotation_Every_Text_Kind;

   procedure Test_Annotation_Equality_By_Variant (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only the equivalence rule of Annotations_Equal over the three variants; no clause states
      --  the equality rule
      pragma Unreferenced (T);
      package AVD renames Args.Allowed_Value_Detail_Vectors;

      Env      : constant Help.Annotation := Help.Test_Seam.Make_Env_Annotation ("HOME", True, True, True);
      Env_Same : constant Help.Annotation := Help.Test_Seam.Make_Env_Annotation ("HOME", True, True, True);
      Env_Name : constant Help.Annotation := Help.Test_Seam.Make_Env_Annotation ("PATH", True, True, True);
      Env_Sens : constant Help.Annotation := Help.Test_Seam.Make_Env_Annotation ("HOME", False, True, True);
      Env_Empt : constant Help.Annotation := Help.Test_Seam.Make_Env_Annotation ("HOME", True, False, True);
      Env_Hide : constant Help.Annotation := Help.Test_Seam.Make_Env_Annotation ("HOME", True, True, False);

      Short, Long, Other_Label, Other_Description : AVD.Vector;
   begin
      AVD.Append (Short, Args.Make_Allowed_Value_Detail ("a", "first"));
      AVD.Append (Long, Args.Make_Allowed_Value_Detail ("a", "first"));
      AVD.Append (Long, Args.Make_Allowed_Value_Detail ("b", "second"));
      AVD.Append (Other_Label, Args.Make_Allowed_Value_Detail ("z", "first"));
      AVD.Append (Other_Description, Args.Make_Allowed_Value_Detail ("a", "other"));

      declare
         Detailed       : constant Help.Annotation := (Kind => Help.Annot_Allowed_Values_Detailed, Details => Short);
         Detailed_Same  : constant Help.Annotation := (Kind => Help.Annot_Allowed_Values_Detailed, Details => Short);
         Detailed_Long  : constant Help.Annotation := (Kind => Help.Annot_Allowed_Values_Detailed, Details => Long);
         Detailed_Label : constant Help.Annotation :=
           (Kind => Help.Annot_Allowed_Values_Detailed, Details => Other_Label);
         Detailed_Desc  : constant Help.Annotation :=
           (Kind => Help.Annot_Allowed_Values_Detailed, Details => Other_Description);
         Default_Text   : constant Help.Annotation := Help.Test_Seam.Make_Annotation (Help.Annot_Default_Value, "x");
         Arity_Text     : constant Help.Annotation := Help.Test_Seam.Make_Annotation (Help.Annot_Arity, "x");
      begin
         Assert (Help.Annotations_Equal (Env, Env_Same), "equal Env annotations must be equal");
         Assert (not Help.Annotations_Equal (Env, Env_Name), "Env annotations of different names must differ");
         Assert (not Help.Annotations_Equal (Env, Env_Sens), "Env annotations of different Is_Sensitive must differ");
         Assert (not Help.Annotations_Equal (Env, Env_Empt), "Env annotations of different Allow_Empty must differ");
         Assert (not Help.Annotations_Equal (Env, Env_Hide), "Env annotations of different Hide_Name must differ");
         Assert (Help.Annotations_Equal (Detailed, Detailed_Same), "equal detail lists must be equal");
         Assert (not Help.Annotations_Equal (Detailed, Detailed_Long), "detail lists of different length must differ");
         Assert (not Help.Annotations_Equal (Detailed, Detailed_Label), "detail lists of different label must differ");
         Assert
           (not Help.Annotations_Equal (Detailed, Detailed_Desc), "detail lists of different description must differ");
         Assert (not Help.Annotations_Equal (Default_Text, Arity_Text), "annotations of different kinds must differ");
         Assert (not Help.Annotations_Equal (Env, Detailed), "an Env and a detailed annotation must differ");
      end;
   end Test_Annotation_Equality_By_Variant;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Unicode_Help_Test_Case));
      return Result;
   end Suite;

end Aclida_Unicode_Help_Tests;
