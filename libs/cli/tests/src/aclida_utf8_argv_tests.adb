-------------------------------------------------------------------------------
--  Aclida_Utf8_Argv_Tests - Non-ASCII argv values through the Run pipeline
--  (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Native_Vectors;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Strings;

package body Aclida_Utf8_Argv_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Ctx renames Aclida.CLI.Context;

   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   use type Root.Exit_Code;

   function "+" (S : String) return String_Type renames To_String_Type;

   --  "café" as raw UTF-8 bytes (U+00E9 = C3 A9), exactly as the OS hands
   --  argv over; decoded once with From_UTF_8 (the portable entry point).
   Cafe_UTF_8 : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);

   ---------------------------------------------------------------------------
   --  Fixtures
   ---------------------------------------------------------------------------

   --  Counts handler invocations so a Run that binds the value but skips the
   --  handler (or fails after binding) is caught.
   Handler_Invocations : Natural := 0;

   --  Library-level handler spy (a stored access-to-subprogram must denote a
   --  library-level procedure).
   procedure Spy_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Handler_Invocations := Handler_Invocations + 1;
   end Spy_Handler;

   function Make_Root return Root.Root_Command_Access is
   begin
      return
        Root.New_Root_Command (Name => +"utf8app", Description => +"UTF-8 argv fixture", Handler => Spy_Handler'Access);
   end Make_Root;

   --  The decoded "café" (every backend carries U+00E9).
   function Cafe return String_Type is
      Decoded : constant UTF_8_Decode_Result := From_UTF_8 (Cafe_UTF_8);
   begin
      Assert (Is_Ok (Decoded), "fixture: ""café"" must decode on every backend");
      return Get_Value (Decoded);
   end Cafe;

   function Argv_Of (T1, T2 : String_Type) return Aclida.CLI.Native_Vectors.Vector is
      V : Aclida.CLI.Native_Vectors.Vector;
   begin
      Aclida.CLI.Native_Vectors.Append (V, To_UTF_8 (T1));
      Aclida.CLI.Native_Vectors.Append (V, To_UTF_8 (T2));
      return V;
   end Argv_Of;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Utf8_Argv_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Utf8_Argv_Test_Case) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Utf8_Argv_Test_Case);

   --  @relation(FUNC-CMD-011)
   procedure Test_Option_Value_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CMD-011)
   procedure Test_Attached_Option_Value_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CMD-011)
   procedure Test_Stored_Values_Compare (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Concat_Order_Length_And_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CMD-011) @relation(FUNC-PARSE-006)
   procedure Test_Positional_After_Delimiter_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Utf8_Argv_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Non-ASCII argv values through Run (all backends)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Utf8_Argv_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Option_Value_Non_ASCII'Access,
          AUnit.Format ("--name café binds the same code points (no double encoding)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Attached_Option_Value_Non_ASCII'Access,
          AUnit.Format ("--name=café binds the same code points (attached value)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Positional_After_Delimiter_Non_ASCII'Access,
          AUnit.Format ("-- café binds the same code points (positional after delimiter)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Stored_Values_Compare'Access, AUnit.Format ("stored value vectors compare by their stored text")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Concat_Order_Length_And_Bytes'Access,
           AUnit.Format ("the ""&"" operator appends in order and keeps multi-byte text")));
   end Register_Tests;

   procedure Test_Stored_Values_Compare (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.12 (stored value vector equality compares the stored texts)
      pragma Unreferenced (T);
      Left  : String_Args.Value_Vector := String_Args.Value_Vectors.Empty_Vector;
      Same  : String_Args.Value_Vector := String_Args.Value_Vectors.Empty_Vector;
      Other : String_Args.Value_Vector := String_Args.Value_Vectors.Empty_Vector;
      use type String_Args.Value_Vector;
   begin
      Left  := Left & Cafe_UTF_8;
      Same  := Same & Cafe_UTF_8;
      Other := Other & "Cafe";

      Assert (String_Args."=" (Left, Same), "vectors holding the same stored text are equal");
      Assert (not String_Args."=" (Left, Other), "a stored text differing in one octet makes the vectors differ");
   end Test_Stored_Values_Compare;

   procedure Test_Concat_Order_Length_And_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.12 (the "&" operator appends in order, octet for octet)
      pragma Unreferenced (T);
      use type String_Args.Value_Vector;
      Built      : constant String_Args.Value_Vector := String_Args.Value_Vectors.Empty_Vector & "*.tmp" & Cafe_UTF_8;
      Empty_Text : constant String_Args.Value_Vector := String_Args.Value_Vectors.Empty_Vector & "";
   begin
      Assert (Natural (String_Args.Value_Vectors.Length (Built)) = 2, "the operator adds one element per call");
      Assert
        (String_Args.Value_Vectors.Element (Built, 1) = To_String_Type ("*.tmp"),
         "the first element is the left-most text");
      Assert
        (To_UTF_8 (String_Args.Value_Vectors.Element (Built, 2)) = Cafe_UTF_8,
         "the multi-byte text is kept octet for octet");
      Assert (Natural (String_Args.Value_Vectors.Length (Empty_Text)) = 1, "the empty text is admitted as one element");
   end Test_Concat_Order_Length_And_Bytes;

   procedure Test_Option_Value_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: non-ASCII argv binding has no dedicated test-verified LLR
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Make_Root;
      Opt  : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => +"name", Description => +"A name");
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (App, Opt);
      Handler_Invocations := 0;
      Code := Root.Run (App, Argv_Of (+"--name", Cafe));

      Assert (Code = Root.Exit_Success, "Run must succeed on a valid non-ASCII argv");
      Assert (Handler_Invocations = 1, "the handler must run exactly once, got" & Handler_Invocations'Image);
      Assert (String_Args.Has_Value (Opt), "--name must be bound");
      Assert
        (String_Args.Get_Value (Opt) = Cafe_UTF_8,
         "the bound value must be the decoded ""café"", "
         & "got """
         & As_UTF_8 (To_String_Type (String_Args.Get_Value (Opt)))
         & """");
   end Test_Option_Value_Non_ASCII;

   procedure Test_Attached_Option_Value_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: non-ASCII attached-value binding has no dedicated test-verified LLR
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Make_Root;
      Opt  : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => +"name", Description => +"A name");
      Argv : Aclida.CLI.Native_Vectors.Vector;
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (App, Opt);
      Aclida.CLI.Native_Vectors.Append (Argv, To_UTF_8 (+"--name=" & Cafe));
      Handler_Invocations := 0;
      Code := Root.Run (App, Argv);

      Assert (Code = Root.Exit_Success, "Run must succeed on a valid attached non-ASCII value");
      Assert (Handler_Invocations = 1, "the handler must run exactly once, got" & Handler_Invocations'Image);
      Assert (String_Args.Has_Value (Opt), "--name=... must be bound");
      Assert
        (String_Args.Get_Value (Opt) = Cafe_UTF_8,
         "the attached value must be the decoded ""café"", "
         & "got """
         & As_UTF_8 (To_String_Type (String_Args.Get_Value (Opt)))
         & """");
   end Test_Attached_Option_Value_Non_ASCII;

   procedure Test_Positional_After_Delimiter_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Make_Root;
      Pos  : constant Args.Argument_Access := String_Args.Create_Argument (Name => +"word", Description => +"A word");
      Code : Root.Exit_Code;
   begin
      Root.Add_Argument (App, Pos);
      Handler_Invocations := 0;
      Code := Root.Run (App, Argv_Of (+"--", Cafe));

      Assert (Code = Root.Exit_Success, "Run must succeed on a valid non-ASCII positional");
      Assert (Handler_Invocations = 1, "the handler must run exactly once, got" & Handler_Invocations'Image);
      Assert (String_Args.Has_Value (Pos), "the positional after -- must be bound");
      Assert
        (String_Args.Get_Value (Pos) = Cafe_UTF_8,
         "the positional must be the decoded ""café"", "
         & "got """
         & As_UTF_8 (To_String_Type (String_Args.Get_Value (Pos)))
         & """");
   end Test_Positional_After_Delimiter_Non_ASCII;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Utf8_Argv_Test_Case));
      return Result;
   end Suite;

end Aclida_Utf8_Argv_Tests;
