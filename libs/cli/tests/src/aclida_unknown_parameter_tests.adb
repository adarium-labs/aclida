-------------------------------------------------------------------------------
--  Aclida_Unknown_Parameter_Tests - Unit Tests for Unknown Parameter Handling
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-007)

with AUnit.Assertions;
with AUnit.Test_Caller;

with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Lexer.Test_Seam;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Context;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida_Occurrence_Test_Support;
with String_Types; use String_Types;

with Aclida_Parse_Support;

package body Aclida_Unknown_Parameter_Tests is

   use AUnit.Assertions;

   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Lex_Seam renames Aclida.CLI.Parsing.Lexer.Test_Seam;
   package AST renames Aclida.CLI.Parsing.AST;
   package Occ_Support renames Aclida_Occurrence_Test_Support;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Ctx renames Aclida.CLI.Context;
   package Cmd renames Aclida.CLI.Command;
   package Root renames Aclida.CLI.Commands.Root_Command;

   use type Par.Unknown_Parameter_Mode;

   ---------------------------------------------------------------------------
   --  Helper: Build an Option_Vector with a single known --verbose/-v flag
   ---------------------------------------------------------------------------

   function Known_Verbose_Options return Par.Option_Vector is
      Options : Par.Option_Vector (Par.Max_Options);
   begin
      Par.Option_Vectors.Append
        (Options, Par.Def_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Enable verbose output")));
      return Options;
   end Known_Verbose_Options;

   ---------------------------------------------------------------------------
   --  Helper: Build an Option_Vector with --verbose/-v flag and --output/-o
   ---------------------------------------------------------------------------

   function Known_Verbose_And_Output_Options return Par.Option_Vector is
      Options : Par.Option_Vector (Par.Max_Options);
   begin
      Par.Option_Vectors.Append
        (Options, Par.Def_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Enable verbose output")));
      Par.Option_Vectors.Append
        (Options, Par.Def_Option ('o', To_String_Type ("output"), True, To_String_Type ("Output file")));
      return Options;
   end Known_Verbose_And_Output_Options;

   ---------------------------------------------------------------------------
   --  Helper: Tokenize a string and return the result, asserting success
   ---------------------------------------------------------------------------

   function Tokenize_OK (Input : String) return Lex.Tokenize_Result is
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type (Input));
   begin
      Assert (Lex.Is_Success (Result), String'("Lexer should succeed for: ") & Input);
      return Result;
   end Tokenize_OK;

   ---------------------------------------------------------------------------
   --  Group 1: Mode Configuration Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-007)
   procedure Test_Default_Mode_Is_Strict (T : in out Unknown_Param_Test) is
      --@covers llr_8_parse.9
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "testapp", Description => "Test application");
   begin
      Assert
        (Root.Get_Unknown_Parameter_Mode (App) = Par.Mode_Strict,
         "Default unknown parameter mode should be Mode_Strict");
   end Test_Default_Mode_Is_Strict;

   --  @relation(FUNC-PARSE-007)
   procedure Test_Set_Mode_Permissive (T : in out Unknown_Param_Test) is
      --@covers llr_8_parse.9
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "testapp", Description => "Test application");
   begin
      Root.Set_Unknown_Parameter_Mode (App, Par.Mode_Permissive);
      Assert
        (Root.Get_Unknown_Parameter_Mode (App) = Par.Mode_Permissive,
         "Unknown parameter mode should be Mode_Permissive after setting");
   end Test_Set_Mode_Permissive;

   --  @relation(FUNC-PARSE-007)
   procedure Test_Set_Mode_Collector (T : in out Unknown_Param_Test) is
      --@covers llr_8_parse.9
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "testapp", Description => "Test application");
   begin
      Root.Set_Unknown_Parameter_Mode (App, Par.Mode_Collector);
      Assert
        (Root.Get_Unknown_Parameter_Mode (App) = Par.Mode_Collector,
         "Unknown parameter mode should be Mode_Collector after setting");
   end Test_Set_Mode_Collector;

   --  @relation(FUNC-PARSE-007)
   procedure Test_Set_Per_Command_Mode (T : in out Unknown_Param_Test) is
      --@covers none: the per-command mode is never read back, and llr_8_parse.9 states no per-command mode override
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "testapp", Description => "Test application");
      Sub_Cmd  : Cmd.Command := Cmd.Make_Command (Name => "sub", Description => "A subcommand");
      Child_Id : Cmd.Command_Id;
   begin
      --  Root uses Permissive mode
      Root.Set_Unknown_Parameter_Mode (App, Par.Mode_Permissive);

      --  Add subcommand and get its ID
      Root.Add_Subcommand (App, Sub_Cmd, Child_Id);

      --  Override subcommand to Collector mode
      Root.Set_Unknown_Parameter_Mode (App, Child_Id, Par.Mode_Collector);

      --  Root should still be Permissive
      Assert (Root.Get_Unknown_Parameter_Mode (App) = Par.Mode_Permissive, "Root mode should remain Mode_Permissive");

   --  Note: Per-command mode is stored on the command record and verified
   --  at integration time through Run(). We verify the root mode is unchanged.
   end Test_Set_Per_Command_Mode;

   ---------------------------------------------------------------------------
   --  Group 2: Parser Strict Mode Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-007)
   procedure Test_Strict_Rejects_Unknown_Long_Option (T : in out Unknown_Param_Test) is
      --@covers llr_8_parse.9
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Tokenize_OK ("--unknown");
      Options    : constant Par.Option_Vector := Known_Verbose_Options;
      Result     : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options, Par.Mode_Strict);
   begin
      Assert (Par.Is_Error (Result), "Strict mode should reject unknown long option --unknown");
   end Test_Strict_Rejects_Unknown_Long_Option;

   --  @relation(FUNC-PARSE-007)
   procedure Test_Strict_Rejects_Unknown_Short_Option (T : in out Unknown_Param_Test) is
      --@covers llr_8_parse.9
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Tokenize_OK ("-x");
      Options    : constant Par.Option_Vector := Known_Verbose_Options;
      Result     : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options, Par.Mode_Strict);
   begin
      Assert (Par.Is_Error (Result), "Strict mode should reject unknown short option -x");
   end Test_Strict_Rejects_Unknown_Short_Option;

   --  @relation(FUNC-PARSE-007)
   procedure Test_Strict_Accepts_Known_Options (T : in out Unknown_Param_Test) is
      --@covers llr_8_parse.9
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Tokenize_OK ("-v --output=file.txt");
      Options    : constant Par.Option_Vector := Known_Verbose_And_Output_Options;
      Result     : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options, Par.Mode_Strict);
   begin
      Assert (Par.Is_Success (Result), "Strict mode should accept all known options");
      Assert (Result.Tree.Flag_Count = 1, "Should have 1 flag (verbose)");
      Assert (Result.Tree.Option_Count = 1, "Should have 1 option (output)");
   end Test_Strict_Accepts_Known_Options;

   ---------------------------------------------------------------------------
   --  Group 3: Parser Permissive Mode Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-007)
   procedure Test_Permissive_Ignores_Unknown_Long_Option (T : in out Unknown_Param_Test) is
      --@covers llr_8_parse.9
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Tokenize_OK ("--unknown --verbose");
      Options    : constant Par.Option_Vector := Known_Verbose_Options;
      Result     : constant Par.Parse_Result :=
        Par.Parse_With_Options (Lex_Result.Tokens, Options, Par.Mode_Permissive);
   begin
      Assert (Par.Is_Success (Result), "Permissive mode should succeed even with unknown --unknown");
      Assert
        (Aclida_Parse_Support.Flag_Present (Result.Tree, To_String_Type ("verbose")),
         "Known flag --verbose should be parsed");
   end Test_Permissive_Ignores_Unknown_Long_Option;

   --  @relation(FUNC-PARSE-007)
   procedure Test_Permissive_Ignores_Unknown_Short_Option (T : in out Unknown_Param_Test) is
      --@covers llr_8_parse.9
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Tokenize_OK ("-x -v");
      Options    : constant Par.Option_Vector := Known_Verbose_Options;
      Result     : constant Par.Parse_Result :=
        Par.Parse_With_Options (Lex_Result.Tokens, Options, Par.Mode_Permissive);
   begin
      Assert (Par.Is_Success (Result), "Permissive mode should succeed even with unknown -x");
      Assert (Aclida_Parse_Support.Flag_Present (Result.Tree, To_String_Type ("v")), "Known flag -v should be parsed");
   end Test_Permissive_Ignores_Unknown_Short_Option;

   --  @relation(FUNC-PARSE-007)
   procedure Test_Permissive_Preserves_Known_Options (T : in out Unknown_Param_Test) is
      --@covers llr_8_parse.9
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Tokenize_OK ("--unknown -v --output=result.txt --bogus");
      Options    : constant Par.Option_Vector := Known_Verbose_And_Output_Options;
      Result     : constant Par.Parse_Result :=
        Par.Parse_With_Options (Lex_Result.Tokens, Options, Par.Mode_Permissive);
   begin
      Assert (Par.Is_Success (Result), "Permissive mode should succeed with mixed known/unknown");
      Assert (Result.Tree.Flag_Count = 1, "Should have 1 flag (verbose)");
      Assert (Result.Tree.Option_Count = 1, "Should have 1 option (output)");
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("output")) = To_String_Type ("result.txt"),
         "Output option value should be 'result.txt'");
   end Test_Permissive_Preserves_Known_Options;

   ---------------------------------------------------------------------------
   --  Group 4: Parser Collector Mode Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-007)
   procedure Test_Collector_Stores_Unknown_Long_Option (T : in out Unknown_Param_Test) is
      --@covers llr_8_parse.9
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Tokenize_OK ("--unknown");
      Options    : constant Par.Option_Vector := Known_Verbose_Options;
      Result     : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options, Par.Mode_Collector);
   begin
      Assert (Par.Is_Success (Result), "Collector mode should succeed with unknown --unknown");
      Assert (AST.Unknown_Count (Result.Tree) = 1, "Should have collected 1 unknown parameter");
   end Test_Collector_Stores_Unknown_Long_Option;

   --  @relation(FUNC-PARSE-007)
   procedure Test_Collector_Stores_Unknown_With_Equals_Value (T : in out Unknown_Param_Test) is
      --@covers llr_8_parse.9
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Tokenize_OK ("--unknown=foo");
      Options    : constant Par.Option_Vector := Known_Verbose_Options;
      Result     : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options, Par.Mode_Collector);
      Collected  : AST.Unknown_Parameter;
   begin
      Assert (Par.Is_Success (Result), "Collector mode should succeed with --unknown=foo");
      Assert (AST.Unknown_Count (Result.Tree) = 1, "Should have collected 1 unknown parameter");

      Collected := AST.Get_Unknown (Result.Tree, 1);
      Assert
        (To_Latin_1 (Aclida_Parse_Support.Name_Text (Collected)) = "unknown",
         "Collected unknown name should be 'unknown'");
      Assert
        (To_Latin_1 (Aclida_Parse_Support.Value_Text (Collected)) = "foo", "Collected unknown value should be 'foo'");
   end Test_Collector_Stores_Unknown_With_Equals_Value;

   --  @relation(FUNC-PARSE-007)
   procedure Test_Collector_Stores_Multiple_Unknowns (T : in out Unknown_Param_Test) is
      --@covers llr_8_parse.9
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Tokenize_OK ("--foo --bar");
      Options    : constant Par.Option_Vector := Known_Verbose_Options;
      Result     : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options, Par.Mode_Collector);
   begin
      Assert (Par.Is_Success (Result), "Collector mode should succeed with multiple unknowns");
      Assert (AST.Unknown_Count (Result.Tree) = 2, "Should have collected 2 unknown parameters");
   end Test_Collector_Stores_Multiple_Unknowns;

   --  @relation(FUNC-PARSE-007)
   procedure Test_Collector_Unknown_Is_Long (T : in out Unknown_Param_Test) is
      --@covers llr_8_parse.9
      pragma Unreferenced (T);
      Lex_Result    : constant Lex.Tokenize_Result := Tokenize_OK ("--long-form -x");
      Options       : constant Par.Option_Vector := Known_Verbose_Options;
      Result        : constant Par.Parse_Result :=
        Par.Parse_With_Options (Lex_Result.Tokens, Options, Par.Mode_Collector);
      Long_Unknown  : AST.Unknown_Parameter;
      Short_Unknown : AST.Unknown_Parameter;
   begin
      Assert (Par.Is_Success (Result), "Collector mode should succeed");
      Assert (AST.Unknown_Count (Result.Tree) = 2, "Should have collected 2 unknown parameters");

      Long_Unknown := AST.Get_Unknown (Result.Tree, 1);
      Assert (Long_Unknown.Is_Long, "First unknown (--long-form) should have Is_Long = True");

      Short_Unknown := AST.Get_Unknown (Result.Tree, 2);
      Assert (not Short_Unknown.Is_Long, "Second unknown (-x) should have Is_Long = False");
   end Test_Collector_Unknown_Is_Long;

   --  @relation(FUNC-PARSE-007)
   procedure Test_Collector_Preserves_Known_Options (T : in out Unknown_Param_Test) is
      --@covers llr_8_parse.9
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Tokenize_OK ("-v --unknown --output=file.txt");
      Options    : constant Par.Option_Vector := Known_Verbose_And_Output_Options;
      Result     : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options, Par.Mode_Collector);
   begin
      Assert (Par.Is_Success (Result), "Collector mode should succeed with mixed known/unknown");
      Assert (Result.Tree.Flag_Count = 1, "Should have 1 known flag (verbose)");
      Assert (Result.Tree.Option_Count = 1, "Should have 1 known option (output)");
      Assert (AST.Unknown_Count (Result.Tree) = 1, "Should have collected 1 unknown parameter");
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("output")) = To_String_Type ("file.txt"),
         "Known option value should be 'file.txt'");
   end Test_Collector_Preserves_Known_Options;

   ---------------------------------------------------------------------------
   --  Group 5: Context Integration Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-007)
   procedure Test_Context_No_Unknown_Parameters_By_Default (T : in out Unknown_Param_Test) is
      --@covers none: fresh-context initial state is not a behaviour stated by llr_8_parse.9
      pragma Unreferenced (T);
      Context : constant Ctx.Execution_Context := Ctx.Create_Context;
   begin
      Assert (not Ctx.Has_Unknown_Parameters (Context), "Fresh context should have no unknown parameters");
      Assert (Ctx.Unknown_Parameter_Count (Context) = 0, "Fresh context unknown parameter count should be 0");
   end Test_Context_No_Unknown_Parameters_By_Default;

   --  @relation(FUNC-PARSE-007)
   procedure Test_Context_Add_And_Retrieve_Unknown (T : in out Unknown_Param_Test) is
      --@covers none: a direct context storage round-trip is not the collector-mode behaviour of llr_8_parse.9
      pragma Unreferenced (T);
      Context   : Ctx.Execution_Context := Ctx.Create_Context;
      Param     : constant AST.Unknown_Parameter :=
        (Aclida_Parse_Support.Make_Unknown_T
           (Name     => To_String_Type ("custom-opt"),
            Value    => To_String_Type ("custom-val"),
            Is_Long  => True,
            Position => 3));
      Retrieved : AST.Unknown_Parameter;
   begin
      Ctx.Add_Unknown_Parameter (Context, Param);
      Assert (Ctx.Has_Unknown_Parameters (Context), "Context should have unknown parameters after adding one");
      Assert (Ctx.Unknown_Parameter_Count (Context) = 1, "Context should have 1 unknown parameter");

      Retrieved := Ctx.Get_Unknown_Parameter (Context, 1);
      Assert
        (To_Latin_1 (Aclida_Parse_Support.Name_Text (Retrieved)) = "custom-opt", "Retrieved unknown name should match");
      Assert
        (To_Latin_1 (Aclida_Parse_Support.Value_Text (Retrieved)) = "custom-val",
         "Retrieved unknown value should match");
      Assert (Retrieved.Is_Long, "Retrieved unknown Is_Long should be True");
      Assert (Retrieved.Position = 3, "Retrieved unknown Position should be 3");
   end Test_Context_Add_And_Retrieve_Unknown;

   ---------------------------------------------------------------------------
   --  Group 6: AST Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-007)
   procedure Test_AST_Empty_Tree_No_Unknowns (T : in out Unknown_Param_Test) is
      --@covers none: empty-tree initial state is not a behaviour stated by llr_8_parse.9
      pragma Unreferenced (T);
      Tree : constant AST.Parse_Tree := AST.Empty_Tree;
   begin
      Assert (AST.Unknown_Count (Tree) = 0, "Empty parse tree should have 0 unknown parameters");
   end Test_AST_Empty_Tree_No_Unknowns;

   --  @relation(FUNC-PARSE-007)
   procedure Test_AST_Add_Unknown (T : in out Unknown_Param_Test) is
      --@covers none: a direct AST storage round-trip is not the collector-mode behaviour of llr_8_parse.9
      pragma Unreferenced (T);
      Tree      : AST.Parse_Tree := AST.Empty_Tree;
      Param     : constant AST.Unknown_Parameter :=
        (Aclida_Parse_Support.Make_Unknown_T
           (Name => To_String_Type ("test-opt"), Value => Empty_String, Is_Long => True, Position => 1));
      Retrieved : AST.Unknown_Parameter;
   begin
      AST.Add_Unknown (Tree, Param);
      Assert (AST.Unknown_Count (Tree) = 1, "Parse tree should have 1 unknown after adding");

      Retrieved := AST.Get_Unknown (Tree, 1);
      Assert
        (To_Latin_1 (Aclida_Parse_Support.Name_Text (Retrieved)) = "test-opt",
         "Retrieved unknown name should be 'test-opt'");
      Assert (Retrieved.Is_Long, "Retrieved unknown Is_Long should be True");
   end Test_AST_Add_Unknown;

   ---------------------------------------------------------------------------
   --  Suite Registration
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Unknown_Param_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Group 1: Mode Configuration Tests
      S.Add_Test (Caller.Create ("Test_Default_Mode_Is_Strict", Test_Default_Mode_Is_Strict'Access));
      S.Add_Test (Caller.Create ("Test_Set_Mode_Permissive", Test_Set_Mode_Permissive'Access));
      S.Add_Test (Caller.Create ("Test_Set_Mode_Collector", Test_Set_Mode_Collector'Access));
      S.Add_Test (Caller.Create ("Test_Set_Per_Command_Mode", Test_Set_Per_Command_Mode'Access));

      --  Group 2: Parser Strict Mode Tests
      S.Add_Test
        (Caller.Create ("Test_Strict_Rejects_Unknown_Long_Option", Test_Strict_Rejects_Unknown_Long_Option'Access));
      S.Add_Test
        (Caller.Create ("Test_Strict_Rejects_Unknown_Short_Option", Test_Strict_Rejects_Unknown_Short_Option'Access));
      S.Add_Test (Caller.Create ("Test_Strict_Accepts_Known_Options", Test_Strict_Accepts_Known_Options'Access));

      --  Group 3: Parser Permissive Mode Tests
      S.Add_Test
        (Caller.Create
           ("Test_Permissive_Ignores_Unknown_Long_Option", Test_Permissive_Ignores_Unknown_Long_Option'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Permissive_Ignores_Unknown_Short_Option", Test_Permissive_Ignores_Unknown_Short_Option'Access));
      S.Add_Test
        (Caller.Create ("Test_Permissive_Preserves_Known_Options", Test_Permissive_Preserves_Known_Options'Access));

      --  Group 4: Parser Collector Mode Tests
      S.Add_Test
        (Caller.Create ("Test_Collector_Stores_Unknown_Long_Option", Test_Collector_Stores_Unknown_Long_Option'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Collector_Stores_Unknown_With_Equals_Value", Test_Collector_Stores_Unknown_With_Equals_Value'Access));
      S.Add_Test
        (Caller.Create ("Test_Collector_Stores_Multiple_Unknowns", Test_Collector_Stores_Multiple_Unknowns'Access));
      S.Add_Test (Caller.Create ("Test_Collector_Unknown_Is_Long", Test_Collector_Unknown_Is_Long'Access));
      S.Add_Test
        (Caller.Create ("Test_Collector_Preserves_Known_Options", Test_Collector_Preserves_Known_Options'Access));

      --  Group 5: Context Integration Tests
      S.Add_Test
        (Caller.Create
           ("Test_Context_No_Unknown_Parameters_By_Default", Test_Context_No_Unknown_Parameters_By_Default'Access));
      S.Add_Test
        (Caller.Create ("Test_Context_Add_And_Retrieve_Unknown", Test_Context_Add_And_Retrieve_Unknown'Access));

      --  Group 6: AST Tests
      S.Add_Test (Caller.Create ("Test_AST_Empty_Tree_No_Unknowns", Test_AST_Empty_Tree_No_Unknowns'Access));
      S.Add_Test (Caller.Create ("Test_AST_Add_Unknown", Test_AST_Add_Unknown'Access));

      return S;
   end Suite;

end Aclida_Unknown_Parameter_Tests;
