-------------------------------------------------------------------------------
--  Aclida_Command_Options_Tests - Unit Tests for Extended Options (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-008) @relation(FUNC-PARSE-009)
--    @relation(FUNC-PARSE-010) @relation(FUNC-PARSE-011)
--    @relation(FUNC-PARSE-012) @relation(FUNC-PARSE-013)

with Aclida_Registry_Test_Support;
with AUnit.Assertions;
with AUnit.Test_Caller;

with String_Types; use String_Types;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Value_State;

package body Aclida_Command_Options_Tests is

   use AUnit.Assertions;

   package Cmd renames Aclida.CLI.Command;
   package Opt renames Aclida.CLI.Command.Options;
   package Par renames Aclida.CLI.Parsing.Parser;

   package Vs renames Aclida.CLI.Value_State;

   use type Opt.Flag_Kind;
   use type Opt.Option_Scope;
   use type Vs.Value_State;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Creation
   ---------------------------------------------------------------------------

   procedure Test_Make_Flag (T : in out Options_Test) is
      --@covers llr_8_parse.12
      pragma Unreferenced (T);
      Flag : constant Opt.Extended_Option :=
        Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Enable verbose output"));
   begin
      Assert (Opt.Get_Short (Flag) = 'v', "Short name should be 'v'");
      Assert (To_Latin_1 (Opt.Get_Long (Flag)) = "verbose", "Long name should be 'verbose'");
      Assert (Opt.Get_Kind (Flag) = Opt.Flag_Standard, "Kind should be Flag_Standard");
      Assert (Opt.Is_Flag (Flag), "Should be a flag");
      Assert (not Opt.Is_Negatable (Flag), "Should not be negatable");
      Assert (As_UTF_8 (Opt.Get_Description (Flag)) = "Enable verbose output", "Description should match");
   end Test_Make_Flag;

   procedure Test_Make_Negatable_Flag (T : in out Options_Test) is
      --@covers llr_8_parse.12
      pragma Unreferenced (T);
      Flag : constant Opt.Extended_Option :=
        Opt.Make_Negatable_Flag ('c', To_String_Type ("color"), To_String_Type ("Enable colors"), Default => True);
   begin
      Assert (Opt.Get_Short (Flag) = 'c', "Short name should be 'c'");
      Assert (To_Latin_1 (Opt.Get_Long (Flag)) = "color", "Long name should be 'color'");
      Assert (Opt.Get_Kind (Flag) = Opt.Flag_Negatable, "Kind should be Flag_Negatable");
      Assert (Opt.Is_Flag (Flag), "Should be a flag");
      Assert (Opt.Is_Negatable (Flag), "Should be negatable");
      Assert (Opt.Get_Default (Flag) = To_String_Type ("true"), "Default should be 'true'");
   end Test_Make_Negatable_Flag;

   --  @relation(FUNC-PARSE-010)
   procedure Test_Negatable_Flag_Default_Value (T : in out Options_Test) is
      --@covers llr_8_parse.12
      pragma Unreferenced (T);
      Flag_True  : constant Opt.Extended_Option :=
        Opt.Make_Negatable_Flag
          ('t', To_String_Type ("timestamps"), To_String_Type ("Show timestamps"), Default => True);
      Flag_False : constant Opt.Extended_Option :=
        Opt.Make_Negatable_Flag
          ('n', To_String_Type ("notify"), To_String_Type ("Enable notifications"), Default => False);
   begin
      --  Verify kind is negatable for both
      Assert (Opt.Get_Kind (Flag_True) = Opt.Flag_Negatable, "Flag with default True should be Flag_Negatable");
      Assert (Opt.Get_Kind (Flag_False) = Opt.Flag_Negatable, "Flag with default False should be Flag_Negatable");

      --  Verify default values
      Assert (Opt.Get_Default (Flag_True) = To_String_Type ("true"), "Default should be 'true' for Flag_True");
      Assert (Opt.Get_Default (Flag_False) = To_String_Type ("false"), "Default should be 'false' for Flag_False");

      --  Verify flag value reflects default when not provided
      Assert (Opt.Get_Flag_Value (Flag_True), "Flag with default True should return True when not provided");
      Assert (not Opt.Get_Flag_Value (Flag_False), "Flag with default False should return False when not provided");

      --  Verify negatable property
      Assert (Opt.Is_Negatable (Flag_True), "Flag_True should be negatable");
      Assert (Opt.Is_Negatable (Flag_False), "Flag_False should be negatable");
   end Test_Negatable_Flag_Default_Value;

   --  @relation(FUNC-PARSE-010)
   procedure Test_Non_Negatable_Flag (T : in out Options_Test) is
      --@covers llr_8_parse.12
      pragma Unreferenced (T);
      Standard_Flag : constant Opt.Extended_Option :=
        Opt.Make_Flag ('q', To_String_Type ("quiet"), To_String_Type ("Quiet mode"));
   begin
      --  Standard flag should not be negatable
      Assert (Opt.Get_Kind (Standard_Flag) = Opt.Flag_Standard, "Kind should be Flag_Standard");
      Assert (not Opt.Is_Negatable (Standard_Flag), "Standard flag should not be negatable");
      Assert (Opt.Is_Flag (Standard_Flag), "Should be a flag");

      --  Standard flag should not match negated form
      Assert
        (not Opt.Matches_Negated (Standard_Flag, To_String_Type ("no-quiet")),
         "Standard flag should not match negated form 'no-quiet'");

      --  Verify it still matches normal forms
      Assert (Opt.Matches_Short (Standard_Flag, 'q'), "Should match short name 'q'");
      Assert (Opt.Matches_Long (Standard_Flag, To_String_Type ("quiet")), "Should match long name 'quiet'");
   end Test_Non_Negatable_Flag;

   procedure Test_Make_Version_Flag (T : in out Options_Test) is
      --@covers none: the Command.Options Make_Version_Flag factory marks its result global, but Root_Command does not
      --  build its built-in --version from it, so the root-only built-in of llr_8_parse.15 is not
      --  exercised
      pragma Unreferenced (T);
      Flag : constant Opt.Extended_Option := Opt.Make_Version_Flag;
   begin
      Assert (Opt.Get_Short (Flag) = 'V', "Default short should be 'V'");
      Assert (To_Latin_1 (Opt.Get_Long (Flag)) = "version", "Default long should be 'version'");
      Assert (Opt.Get_Kind (Flag) = Opt.Flag_Version, "Kind should be Flag_Version");
      Assert (Opt.Is_Global (Flag), "Version flag should be global");
   end Test_Make_Version_Flag;

   procedure Test_Make_Help_Flag (T : in out Options_Test) is
      --@covers none: the Command.Options Make_Help_Flag factory marks its result global, but Root_Command does not
      --  build its built-in --help from it, so the framework's global-by-default built-in of llr_8_parse.15 is not
      --  exercised
      pragma Unreferenced (T);
      Flag : constant Opt.Extended_Option := Opt.Make_Help_Flag;
   begin
      Assert (Opt.Get_Short (Flag) = 'h', "Default short should be 'h'");
      Assert (To_Latin_1 (Opt.Get_Long (Flag)) = "help", "Default long should be 'help'");
      Assert (Opt.Get_Kind (Flag) = Opt.Flag_Help, "Kind should be Flag_Help");
      Assert (Opt.Is_Global (Flag), "Help flag should be global");
   end Test_Make_Help_Flag;

   procedure Test_Make_Option (T : in out Options_Test) is
      --@covers none: Extended_Option factory and accessors (names, kind, default); the declaration API is
      --  review-verified (llr_8_parse.10 / llr_8_parse.11)
      pragma Unreferenced (T);
      O : constant Opt.Extended_Option :=
        Opt.Make_Option
          ('o', To_String_Type ("output"), To_String_Type ("Output file"), Default => To_String_Type ("out.txt"));
   begin
      Assert (Opt.Get_Short (O) = 'o', "Short name should be 'o'");
      Assert (To_Latin_1 (Opt.Get_Long (O)) = "output", "Long name should be 'output'");
      Assert (Opt.Get_Kind (O) = Opt.Option_Single, "Kind should be Option_Single");
      Assert (not Opt.Is_Flag (O), "Should not be a flag");
      Assert (Opt.Get_Default (O) = To_String_Type ("out.txt"), "Default should be 'out.txt'");
   end Test_Make_Option;

   procedure Test_Make_Long_Option (T : in out Options_Test) is
      --@covers none: long-only option declaration/accessors; the declaration API is review-verified (llr_8_parse.10 /
      --  llr_8_parse.11)
      pragma Unreferenced (T);
      O : constant Opt.Extended_Option :=
        Opt.Make_Long_Option (To_String_Type ("config-file"), To_String_Type ("Configuration file"));
   begin
      Assert (Opt.Get_Short (O) = Opt.No_Short, "Should have no short name");
      Assert (not Opt.Has_Short (O), "Has_Short should be False");
      Assert (To_Latin_1 (Opt.Get_Long (O)) = "config-file", "Long name should match");
      Assert (Opt.Has_Long (O), "Has_Long should be True");
   end Test_Make_Long_Option;

   procedure Test_Make_Multi_Option (T : in out Options_Test) is
      --@covers none: Make_Multi_Option factory kind and Accepts_Multiple predicate only; no occurrence is parsed,
      --  accumulated or bound (llr_8_parse.13)
      pragma Unreferenced (T);
      O : constant Opt.Extended_Option :=
        Opt.Make_Multi_Option ('f', To_String_Type ("file"), To_String_Type ("Input files"));
   begin
      Assert (Opt.Get_Kind (O) = Opt.Option_Multiple, "Kind should be Option_Multiple");
      Assert (Opt.Accepts_Multiple (O), "Should accept multiple values");
   end Test_Make_Multi_Option;

   ---------------------------------------------------------------------------
   --  Test Cases - Short-Only Options and Flags
   ---------------------------------------------------------------------------

   procedure Test_Make_Short_Only_Flag (T : in out Options_Test) is
      --@covers none: short-only flag declaration; the declaration API is review-verified (llr_8_parse.10 /
      --  llr_8_parse.11)
      pragma Unreferenced (T);
      Flag : constant Opt.Extended_Option := Opt.Make_Flag ('v', Description => To_String_Type ("Verbose output"));
   begin
      Assert (Opt.Get_Short (Flag) = 'v', "Short name should be 'v'");
      Assert (not Opt.Has_Long (Flag), "Should not have a long name");
      Assert (Opt.Has_Short (Flag), "Should have a short name");
      Assert (Opt.Get_Kind (Flag) = Opt.Flag_Standard, "Kind should be Flag_Standard");
      Assert (Opt.Is_Flag (Flag), "Should be a flag");
   end Test_Make_Short_Only_Flag;

   procedure Test_Make_Short_Only_Option (T : in out Options_Test) is
      --@covers none: short-only option declaration; the declaration API is review-verified (llr_8_parse.10 /
      --  llr_8_parse.11)
      pragma Unreferenced (T);
      O : constant Opt.Extended_Option :=
        Opt.Make_Option ('o', Description => To_String_Type ("Output file"), Default => To_String_Type ("out.txt"));
   begin
      Assert (Opt.Get_Short (O) = 'o', "Short name should be 'o'");
      Assert (not Opt.Has_Long (O), "Should not have a long name");
      Assert (Opt.Has_Short (O), "Should have a short name");
      Assert (Opt.Get_Kind (O) = Opt.Option_Single, "Kind should be Option_Single");
      Assert (Opt.Get_Default (O) = To_String_Type ("out.txt"), "Default should be 'out.txt'");
   end Test_Make_Short_Only_Option;

   procedure Test_Make_Short_Only_Multi_Option (T : in out Options_Test) is
      --@covers none: values are appended with Add_Value by the test; no repeated or multi-value occurrence is parsed
      --  (llr_8_parse.13)
      pragma Unreferenced (T);
      O : Opt.Extended_Option := Opt.Make_Multi_Option ('f', Description => To_String_Type ("Input files"));
   begin
      Assert (Opt.Get_Kind (O) = Opt.Option_Multiple, "Kind should be Option_Multiple");
      Assert (Opt.Accepts_Multiple (O), "Should accept multiple values");
      Assert (not Opt.Has_Long (O), "Should not have a long name");

      Opt.Add_Value (O, To_String_Type ("file1.txt"));
      Opt.Add_Value (O, To_String_Type ("file2.txt"));
      Assert (Opt.Value_Count (O) = 2, "Should have 2 values");
   end Test_Make_Short_Only_Multi_Option;

   procedure Test_Short_Only_No_Long_Match (T : in out Options_Test) is
      --@covers none: short-only name matching on the extended-option type; no test-verified requirement
      pragma Unreferenced (T);
      Flag : constant Opt.Extended_Option := Opt.Make_Flag ('v', Description => To_String_Type ("Verbose"));
   begin
      Assert (Opt.Matches_Short (Flag, 'v'), "Should match short name");
      Assert (not Opt.Matches_Long (Flag, To_String_Type ("")), "Should not match empty long name");
      Assert (not Opt.Matches_Long (Flag, To_String_Type ("verbose")), "Should not match any long name");
      Assert (Opt.Matches_Any (Flag, To_String_Type ("v")), "Matches_Any should find by short");
      Assert (not Opt.Matches_Any (Flag, To_String_Type ("verbose")), "Matches_Any should not find by long");
   end Test_Short_Only_No_Long_Match;

   procedure Test_Short_Only_Equality (T : in out Options_Test) is
      --@covers none: Extended_Options_Equal payload equality; no test-verified requirement
      pragma Unreferenced (T);
      Flag_V  : constant Opt.Extended_Option := Opt.Make_Flag ('v', Description => To_String_Type ("Verbose"));
      Flag_Q  : constant Opt.Extended_Option := Opt.Make_Flag ('q', Description => To_String_Type ("Quiet"));
      Flag_V2 : constant Opt.Extended_Option := Opt.Make_Flag ('v', Description => To_String_Type ("Verbose copy"));
   begin
      Assert (not Opt.Extended_Options_Equal (Flag_V, Flag_Q), "Different short-only flags should not be equal");
      Assert (Opt.Extended_Options_Equal (Flag_V, Flag_V2), "Same short-only flags should be equal");
   end Test_Short_Only_Equality;

   procedure Test_Extended_Options_Equal_Long (T : in out Options_Test) is
      --@covers none: Extended_Options_Equal payload equality; no test-verified requirement
      pragma Unreferenced (T);
      Long_A : constant Opt.Extended_Option := Opt.Make_Flag ('v', To_String_Type ("verbose"));
      Long_B : constant Opt.Extended_Option := Opt.Make_Flag ('x', To_String_Type ("verbose"));
      Long_C : constant Opt.Extended_Option := Opt.Make_Flag ('v', To_String_Type ("quiet"));
      Short  : constant Opt.Extended_Option := Opt.Make_Flag ('v');
   begin
      Assert (Opt.Extended_Options_Equal (Long_A, Long_B), "Same long name should be equal whatever the short name");
      Assert (not Opt.Extended_Options_Equal (Long_A, Long_C), "Different long names should differ");
      Assert (not Opt.Extended_Options_Equal (Long_A, Short), "A long name on the left should differ from short-only");
      Assert (not Opt.Extended_Options_Equal (Short, Long_A), "A long name on the right should differ from short-only");
   end Test_Extended_Options_Equal_Long;

   --  One entry of the Is_Recorded and Consistent_Occurrence tables
   function Entry_Of
     (Flag : Boolean; Present : Boolean; State : Vs.Value_State; Values : Natural; First : String; Continues : Boolean)
      return Opt.Extended_Option
   is
      Result : Opt.Extended_Option :=
        (if Flag
         then Opt.Make_Flag ('v', To_String_Type ("verbose"))
         else Opt.Make_Option ('o', To_String_Type ("out")));
   begin
      Result.Occurrence := State;
      Result.Is_Continuation := Continues;
      if not Flag then
         for I in 1 .. Values loop
            Opt.Add_Value (Result, To_String_Type (if I = 1 then First else "more"));
         end loop;
      else
         --  A flag stores no value: Values > 0 on a flag is set directly on the vector
         for I in 1 .. Values loop
            declare
               Item_Text : constant String_Type := To_String_Type (if I = 1 then First else "more");
            begin
               Opt.Stored_Value_Vectors.Append
                 (Result.Values, Opt.Option_Values.Make (Item_Text, To_UTF_8 (Item_Text)));
            end;
         end loop;
      end if;
      Result.Is_Present := Present;
      return Result;
   end Entry_Of;

   procedure Test_Is_Recorded_Entries (T : in out Options_Test) is
      --@covers none: Is_Recorded truth table of the context entry predicate; the entries are built by hand, no
      --  occurrence is parsed
      pragma Unreferenced (T);

      procedure Check
        (Label     : String;
         Flag      : Boolean;
         Present   : Boolean;
         State     : Vs.Value_State;
         Values    : Natural;
         First     : String;
         Continues : Boolean;
         Expected  : Boolean) is
      begin
         Assert
           (Opt.Is_Recorded (Entry_Of (Flag, Present, State, Values, First, Continues)) = Expected,
            "Is_Recorded: " & Label);
      end Check;
   begin
      --  Options
      Check ("given value", False, True, Vs.Given, 1, "x", False, True);
      Check ("not present", False, False, Vs.Given, 1, "x", False, False);
      Check ("absent state", False, True, Vs.Absent, 1, "x", False, False);
      Check ("bare without value", False, True, Vs.Bare, 0, "", False, True);
      Check ("bare with value", False, True, Vs.Bare, 1, "x", False, True);
      Check ("given without value", False, True, Vs.Given, 0, "", False, False);
      Check ("empty with the empty value", False, True, Vs.Empty, 1, "", False, True);
      Check ("empty without value", False, True, Vs.Empty, 0, "", False, False);
      Check ("empty with a non-empty value", False, True, Vs.Empty, 1, "x", False, False);
      Check ("empty continuation with a non-empty value", False, True, Vs.Empty, 1, "x", True, True);
      Check ("empty continuation with the empty value", False, True, Vs.Empty, 1, "", True, True);
      Check ("given continuation", False, True, Vs.Given, 1, "x", True, True);
      Check ("given continuation without value", False, True, Vs.Given, 0, "", True, False);
      Check ("bare continuation without value", False, True, Vs.Bare, 0, "", True, False);
      Check ("bare continuation with value", False, True, Vs.Bare, 1, "x", True, True);
      --  Flags
      Check ("given flag", True, True, Vs.Given, 0, "", False, True);
      Check ("not present flag", True, False, Vs.Given, 0, "", False, False);
      Check ("absent flag", True, True, Vs.Absent, 0, "", False, False);
      Check ("bare flag", True, True, Vs.Bare, 0, "", False, False);
      Check ("flag with a value", True, True, Vs.Given, 1, "x", False, False);
      Check ("flag continuation", True, True, Vs.Given, 0, "", True, False);
   end Test_Is_Recorded_Entries;

   procedure Test_Consistent_Occurrence_Table (T : in out Options_Test) is
      --@covers none: Consistent_Occurrence truth table of the Make_Occurrence precondition; no occurrence is parsed
      pragma Unreferenced (T);

      procedure Check
        (Label     : String;
         Flag      : Boolean;
         State     : Vs.Value_State;
         Has_Value : Boolean;
         Value     : String;
         Continues : Boolean;
         Expected  : Boolean) is
      begin
         Assert
           (Opt.Consistent_Occurrence (Flag, State, Has_Value, To_String_Type (Value), Continues) = Expected,
            "Consistent_Occurrence: " & Label);
      end Check;
   begin
      Check ("given value", False, Vs.Given, True, "x", False, True);
      Check ("absent state", False, Vs.Absent, True, "x", False, False);
      Check ("given flag", True, Vs.Given, False, "", False, True);
      Check ("bare flag", True, Vs.Bare, False, "", False, False);
      Check ("flag continuation", True, Vs.Given, False, "", True, False);
      Check ("bare without value", False, Vs.Bare, False, "", False, True);
      Check ("given without value", False, Vs.Given, False, "", False, False);
      Check ("bare continuation without value", False, Vs.Bare, False, "", True, False);
      Check ("bare continuation with value", False, Vs.Bare, True, "x", True, True);
      Check ("empty with the empty value", False, Vs.Empty, True, "", False, True);
      Check ("empty with a non-empty value", False, Vs.Empty, True, "x", False, False);
      Check ("empty continuation with a non-empty value", False, Vs.Empty, True, "x", True, True);
   end Test_Consistent_Occurrence_Table;

   procedure Test_Make_Occurrence_Classified (T : in out Options_Test) is
      --@covers none: Classify_Occurrence and Make_Occurrence of the context entry constructor; no occurrence is
      --  parsed
      pragma Unreferenced (T);
      Token : constant String_Type := To_String_Type ("x");
      Empty : constant String_Type := To_String_Type ("");
   begin
      Assert (Opt.Classify_Occurrence (True, False, Empty) = Vs.Given, "A flag is Given");
      Assert (Opt.Classify_Occurrence (False, False, Empty) = Vs.Bare, "No token is Bare");
      Assert (Opt.Classify_Occurrence (False, True, Empty) = Vs.Empty, "An empty token is Empty");
      Assert (Opt.Classify_Occurrence (False, True, Token) = Vs.Given, "A token is Given");

      declare
         Flag_Entry   : constant Opt.Recorded_Option :=
           Opt.Make_Occurrence
             ('v', To_String_Type ("verbose"), True, Vs.Given, False, Empty, "", Cmd.No_Command, False, False);
         Option_Entry : constant Opt.Recorded_Option :=
           Opt.Make_Occurrence
             ('o', To_String_Type ("out"), False, Vs.Given, True, Token, "x", Cmd.No_Command, False, False);
         Bare_Entry   : constant Opt.Recorded_Option :=
           Opt.Make_Occurrence
             ('o', To_String_Type ("out"), False, Vs.Bare, False, Empty, "", Cmd.No_Command, False, False);
      begin
         Assert (Opt.Is_Recorded (Flag_Entry), "A flag entry should be recorded");
         Assert (Opt.Get_Flag_Value (Flag_Entry), "A flag entry reads true");
         Assert
           (not Opt.Get_Flag_Value
                  (Opt.Make_Occurrence
                     ('v', To_String_Type ("verbose"), True, Vs.Given, False, Empty, "", Cmd.No_Command, False, True)),
            "A negated flag entry reads false");
         Assert (Opt.Value_Count (Flag_Entry) = 0, "A flag entry stores no value");
         Assert (Opt.Value_Count (Option_Entry) = 1, "An option entry stores its value");
         Assert (To_Latin_1 (Opt.First_Text (Option_Entry)) = "x", "First_Text should be the value");
         Assert (Opt.Value_Count (Bare_Entry) = 0, "A bare entry stores no value");
         Assert (To_Latin_1 (Opt.First_Text (Bare_Entry)) = "", "First_Text of a bare entry is empty");
      end;
   end Test_Make_Occurrence_Classified;

   --  Two stored values are equal when their text and their raw value are both equal: the same text
   --  received as other octets is another stored value (ADR-0045 section 4).
   procedure Test_Stored_Value_Equal_Needs_Same_Raw (T : in out Options_Test) is
      --@covers none: Option_Values.Equal, the stored-value equality of ADR-0045 section 4; no LLR states it
      pragma Unreferenced (T);
      Received_A : constant Opt.Option_Values.Stored_Value := Opt.Option_Values.Make (To_String_Type ("x"), "a");
      Received_B : constant Opt.Option_Values.Stored_Value := Opt.Option_Values.Make (To_String_Type ("x"), "b");
      Same_A     : constant Opt.Option_Values.Stored_Value := Opt.Option_Values.Make (To_String_Type ("x"), "a");
   begin
      Assert
        (not Opt.Option_Values.Equal (Received_A, Received_B),
         "The same text received as other octets is not an equal stored value");
      Assert (Opt.Option_Values.Equal (Received_A, Same_A), "The same text and the same octets are equal");
      Assert
        (not Opt.Option_Values.Equal (Received_A, Opt.Option_Values.Make (To_String_Type ("y"), "a")),
         "The same octets with another text are not an equal stored value");
   end Test_Stored_Value_Equal_Needs_Same_Raw;

   --  The raw value of a stored value is the octets it was received as, not the UTF-8 of its text
   --  (ADR-0045 section 4): the text is the replacement of C3 28, the raw value is C3 28.
   procedure Test_Raw_Value_Keeps_Received_Octets (T : in out Options_Test) is
      --@covers llr_8_parse.63
      pragma Unreferenced (T);
      Text     : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#) & "(";
      Received : constant String := Character'Val (16#C3#) & Character'Val (16#28#);
      Recorded : constant Opt.Recorded_Option :=
        Opt.Make_Occurrence
          ('n',
           To_String_Type ("name"),
           False,
           Vs.Given,
           True,
           To_String_Type (Text),
           Received,
           Cmd.No_Command,
           False,
           False);
   begin
      Assert (Opt.Get_Value_At (Recorded, 1) = To_String_Type (Text), "The text is the replacement of the octets");
      Assert (Opt.Get_Raw_Value_At (Recorded, 1) = Received, "The raw value is the octets received, C3 28");
      Assert (Opt.Get_Raw_Value (Recorded) = Received, "Get_Raw_Value is the raw value of the only value");
   end Test_Raw_Value_Keeps_Received_Octets;

   --  A default is not received: its raw value is the UTF-8 of its text. Repeated values keep their own raw
   --  value at their own index, and a copy of the option keeps both.
   procedure Test_Raw_Value_Of_Default_And_Repeats (T : in out Options_Test) is
      --@covers llr_8_parse.64
      pragma Unreferenced (T);
      Accent : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Repeat : constant String := Character'Val (16#C3#) & Character'Val (16#28#);
      Option : Opt.Extended_Option :=
        Opt.Make_Option ('d', To_String_Type ("default"), Default => To_String_Type (Accent));
      Copy   : Opt.Extended_Option;
   begin
      Assert (Opt.Get_Raw_Value (Option) = Accent, "A default without a stored value has the UTF-8 of its text");

      Opt.Add_Value (Option, To_String_Type ("a"));
      Opt.Stored_Value_Vectors.Append (Option.Values, Opt.Option_Values.Make (To_String_Type ("?("), Repeat));

      Assert (Opt.Get_Raw_Value_At (Option, 1) = "a", "An added value has the UTF-8 of its text");
      Assert (Opt.Get_Raw_Value_At (Option, 2) = Repeat, "The second value keeps its own received octets");
      Assert (Opt.Get_Value_At (Option, 2) = To_String_Type ("?("), "The second text is kept");

      Copy := Option;
      Assert
        (Opt.Get_Raw_Value_At (Copy, 2) = Repeat and then Opt.Get_Value_At (Copy, 2) = To_String_Type ("?("),
         "A copy keeps the text and the raw value at the same index");
   end Test_Raw_Value_Of_Default_And_Repeats;

   procedure Test_Find_Short_Only_By_Name (T : in out Options_Test) is
      --@covers none: Find_By_Name / Find_By_Short option-vector lookup; no test-verified requirement
      pragma Unreferenced (T);
      Opts : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
   begin
      Opt.Extended_Option_Vectors.Append (Opts, Opt.Make_Flag ('v', Description => To_String_Type ("Verbose")));
      Opt.Extended_Option_Vectors.Append (Opts, Opt.Make_Option ('o', Description => To_String_Type ("Output")));

      Assert (Opt.Find_By_Name (Opts, To_String_Type ("v")) = 1, "Should find short-only flag by short name");
      Assert (Opt.Find_By_Name (Opts, To_String_Type ("o")) = 2, "Should find short-only option by short name");
      Assert (Opt.Find_By_Short (Opts, 'v') = 1, "Find_By_Short should find short-only flag");
      Assert (Opt.Find_By_Long (Opts, To_String_Type ("v")) = 0, "Find_By_Long should not find short-only flag");
   end Test_Find_Short_Only_By_Name;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Aliases
   ---------------------------------------------------------------------------

   procedure Test_Add_Long_Alias (T : in out Options_Test) is
      --@covers none: option alias API; no test-verified requirement names aliases
      pragma Unreferenced (T);
      O : Opt.Extended_Option := Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose output"));
   begin
      Opt.Add_Long_Alias (O, To_String_Type ("debug"));
      Opt.Add_Long_Alias (O, To_String_Type ("trace"));

      --  Verify aliases work for matching
      Assert (Opt.Matches_Long (O, To_String_Type ("verbose")), "Should match primary name");
      Assert (Opt.Matches_Long (O, To_String_Type ("debug")), "Should match first alias");
      Assert (Opt.Matches_Long (O, To_String_Type ("trace")), "Should match second alias");
      Assert (not Opt.Matches_Long (O, To_String_Type ("silent")), "Should not match unknown");
   end Test_Add_Long_Alias;

   procedure Test_Add_Short_Alias (T : in out Options_Test) is
      --@covers none: option alias API; no test-verified requirement names aliases
      pragma Unreferenced (T);
      O : Opt.Extended_Option := Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose output"));
   begin
      Opt.Add_Short_Alias (O, 'd');

      Assert (Opt.Matches_Short (O, 'v'), "Should match primary short");
      Assert (Opt.Matches_Short (O, 'd'), "Should match alias short");
      Assert (not Opt.Matches_Short (O, 'x'), "Should not match unknown");
   end Test_Add_Short_Alias;

   procedure Test_Matches_Long_Alias (T : in out Options_Test) is
      --@covers none: alias matching on the extended-option type; no test-verified requirement names aliases
      pragma Unreferenced (T);
      O : Opt.Extended_Option := Opt.Make_Option ('o', To_String_Type ("output"), To_String_Type ("Output file"));
   begin
      Opt.Add_Long_Alias (O, To_String_Type ("out"));
      Opt.Add_Long_Alias (O, To_String_Type ("destination"));

      Assert (Opt.Matches_Any (O, To_String_Type ("output")), "Should match primary");
      Assert (Opt.Matches_Any (O, To_String_Type ("out")), "Should match 'out' alias");
      Assert (Opt.Matches_Any (O, To_String_Type ("destination")), "Should match 'destination' alias");
   end Test_Matches_Long_Alias;

   procedure Test_Matches_Short_Alias (T : in out Options_Test) is
      --@covers none: alias matching on the extended-option type; no test-verified requirement names aliases
      pragma Unreferenced (T);
      O : Opt.Extended_Option := Opt.Make_Flag ('h', To_String_Type ("help"), To_String_Type ("Show help"));
   begin
      Opt.Add_Short_Alias (O, '?');

      Assert (Opt.Matches_Any (O, To_String_Type ("h")), "Should match 'h'");
      Assert (Opt.Matches_Any (O, To_String_Type ("?")), "Should match '?' alias");
   end Test_Matches_Short_Alias;

   ---------------------------------------------------------------------------
   --  Test Cases - Name Matching
   ---------------------------------------------------------------------------

   procedure Test_Matches_Short (T : in out Options_Test) is
      --@covers none: short-name matching on the extended-option type; no test-verified requirement
      pragma Unreferenced (T);
      O : constant Opt.Extended_Option := Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose"));
   begin
      Assert (Opt.Matches_Short (O, 'v'), "Should match 'v'");
      Assert (not Opt.Matches_Short (O, 'x'), "Should not match 'x'");
      Assert (not Opt.Matches_Short (O, 'V'), "Should not match 'V' (case sensitive for short)");
   end Test_Matches_Short;

   procedure Test_Matches_Long_Case_Insensitive (T : in out Options_Test) is
      --@covers none: case-insensitive long-name matching on the extended-option type; no test-verified requirement
      pragma Unreferenced (T);
      O : constant Opt.Extended_Option := Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose"));
   begin
      Assert (Opt.Matches_Long (O, To_String_Type ("verbose")), "Should match lowercase");
      Assert (Opt.Matches_Long (O, To_String_Type ("VERBOSE")), "Should match uppercase");
      Assert (Opt.Matches_Long (O, To_String_Type ("Verbose")), "Should match mixed case");
      Assert (not Opt.Matches_Long (O, To_String_Type ("verb")), "Should not match partial");
   end Test_Matches_Long_Case_Insensitive;

   procedure Test_Matches_Negated (T : in out Options_Test) is
      --@covers llr_8_parse.12
      pragma Unreferenced (T);
      Neg : constant Opt.Extended_Option :=
        Opt.Make_Negatable_Flag ('c', To_String_Type ("color"), To_String_Type ("Colors"));
      Std : constant Opt.Extended_Option := Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose"));
   begin
      Assert (Opt.Matches_Negated (Neg, To_String_Type ("no-color")), "Negatable should match 'no-color'");
      Assert (Opt.Matches_Negated (Neg, To_String_Type ("NO-COLOR")), "Should match case-insensitive");
      Assert (not Opt.Matches_Negated (Neg, To_String_Type ("color")), "Should not match non-negated form");
      Assert
        (not Opt.Matches_Negated (Std, To_String_Type ("no-verbose")), "Standard flag should not match negated form");
   end Test_Matches_Negated;

   procedure Test_Matches_Any (T : in out Options_Test) is
      --@covers llr_8_parse.12
      pragma Unreferenced (T);
      O : Opt.Extended_Option := Opt.Make_Negatable_Flag ('c', To_String_Type ("color"), To_String_Type ("Colors"));
   begin
      Opt.Add_Long_Alias (O, To_String_Type ("colours"));

      Assert (Opt.Matches_Any (O, To_String_Type ("c")), "Should match short");
      Assert (Opt.Matches_Any (O, To_String_Type ("color")), "Should match long");
      Assert (Opt.Matches_Any (O, To_String_Type ("colours")), "Should match alias");
      Assert (Opt.Matches_Any (O, To_String_Type ("no-color")), "Should match negated");
      Assert (Opt.Matches_Any (O, To_String_Type ("no-colours")), "Should match negated alias");
   end Test_Matches_Any;

   ---------------------------------------------------------------------------
   --  Test Cases - Flag Values
   ---------------------------------------------------------------------------

   procedure Test_Standard_Flag_Value (T : in out Options_Test) is
      --@covers none: flag value state accessors (Set_Present / Get_Flag_Value); no test-verified requirement
      pragma Unreferenced (T);
      F : Opt.Extended_Option := Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose"));
   begin
      Assert (not Opt.Get_Flag_Value (F), "Default should be False");

      Opt.Set_Present (F);
      Assert (Opt.Get_Flag_Value (F), "After Set_Present should be True");
   end Test_Standard_Flag_Value;

   procedure Test_Negatable_Flag_Default (T : in out Options_Test) is
      --@covers llr_8_parse.12
      pragma Unreferenced (T);
      F1 : constant Opt.Extended_Option :=
        Opt.Make_Negatable_Flag ('c', To_String_Type ("color"), To_String_Type ("Colors"), Default => True);
      F2 : constant Opt.Extended_Option :=
        Opt.Make_Negatable_Flag ('n', To_String_Type ("notify"), To_String_Type ("Notify"), Default => False);
   begin
      Assert (Opt.Get_Flag_Value (F1), "Default True should return True");
      Assert (not Opt.Get_Flag_Value (F2), "Default False should return False");
   end Test_Negatable_Flag_Default;

   procedure Test_Negatable_Flag_Set (T : in out Options_Test) is
      --@covers llr_8_parse.12
      pragma Unreferenced (T);
      F : Opt.Extended_Option :=
        Opt.Make_Negatable_Flag ('c', To_String_Type ("color"), To_String_Type ("Colors"), Default => False);
   begin
      Opt.Set_Present (F);  --  --color used

      Assert (Opt.Was_Provided (F), "Should be marked as provided");
      Assert (not Opt.Was_Negated (F), "Should not be negated");
      Assert (Opt.Get_Flag_Value (F), "--color should be True");
   end Test_Negatable_Flag_Set;

   procedure Test_Negatable_Flag_Negated (T : in out Options_Test) is
      --@covers llr_8_parse.12
      pragma Unreferenced (T);
      F : Opt.Extended_Option :=
        Opt.Make_Negatable_Flag ('c', To_String_Type ("color"), To_String_Type ("Colors"), Default => True);
   begin
      Opt.Set_Negated (F);  --  --no-color used

      Assert (Opt.Was_Provided (F), "Should be marked as provided");
      Assert (Opt.Was_Negated (F), "Should be negated");
      Assert (not Opt.Get_Flag_Value (F), "--no-color should be False");
   end Test_Negatable_Flag_Negated;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Values
   ---------------------------------------------------------------------------

   procedure Test_Single_Option_Value (T : in out Options_Test) is
      --@covers none: option value storage accessors; no test-verified requirement
      pragma Unreferenced (T);
      O : Opt.Extended_Option := Opt.Make_Option ('o', To_String_Type ("output"), To_String_Type ("Output"));
   begin
      Opt.Add_Value (O, To_String_Type ("myfile.txt"));

      Assert (Opt.Was_Provided (O), "Should be marked as provided");
      Assert (Opt.Value_Count (O) = 1, "Should have 1 value");
      Assert (Opt.Get_Value (O) = To_String_Type ("myfile.txt"), "Value should match");
      Assert (Opt.Get_Value_At (O, 1) = To_String_Type ("myfile.txt"), "Value at 1 should match");
   end Test_Single_Option_Value;

   procedure Test_Option_Default_Value (T : in out Options_Test) is
      --@covers none: declared default accessor on the extended-option type; no test-verified requirement covers this
      --  API
      pragma Unreferenced (T);
      O : constant Opt.Extended_Option :=
        Opt.Make_Option
          ('o', To_String_Type ("output"), To_String_Type ("Output"), Default => To_String_Type ("default.txt"));
   begin
      Assert (not Opt.Was_Provided (O), "Should not be provided yet");
      Assert (Opt.Value_Count (O) = 0, "Should have 0 values");
      Assert (Opt.Get_Value (O) = To_String_Type ("default.txt"), "Should return default");
   end Test_Option_Default_Value;

   procedure Test_Multiple_Option_Values (T : in out Options_Test) is
      --@covers none: values are appended with Add_Value by the test; no repeated or multi-value occurrence is parsed
      --  and accumulated (llr_8_parse.13)
      pragma Unreferenced (T);
      O : Opt.Extended_Option := Opt.Make_Multi_Option ('f', To_String_Type ("file"), To_String_Type ("Files"));
   begin
      Opt.Add_Value (O, To_String_Type ("file1.txt"));
      Opt.Add_Value (O, To_String_Type ("file2.txt"));
      Opt.Add_Value (O, To_String_Type ("file3.txt"));

      Assert (Opt.Value_Count (O) = 3, "Should have 3 values");
      Assert (Opt.Get_Value (O) = To_String_Type ("file1.txt"), "First value via Get_Value");
      Assert (Opt.Get_Value_At (O, 1) = To_String_Type ("file1.txt"), "Value at 1");
      Assert (Opt.Get_Value_At (O, 2) = To_String_Type ("file2.txt"), "Value at 2");
      Assert (Opt.Get_Value_At (O, 3) = To_String_Type ("file3.txt"), "Value at 3");
   end Test_Multiple_Option_Values;

   procedure Test_Clear_State (T : in out Options_Test) is
      --@covers none: option state clearing; no test-verified requirement
      pragma Unreferenced (T);
      O : Opt.Extended_Option := Opt.Make_Multi_Option ('f', To_String_Type ("file"), To_String_Type ("Files"));
   begin
      Opt.Add_Value (O, To_String_Type ("file1.txt"));
      Opt.Add_Value (O, To_String_Type ("file2.txt"));

      Opt.Clear_State (O);

      Assert (not Opt.Was_Provided (O), "Should not be provided after clear");
      Assert (Opt.Value_Count (O) = 0, "Should have 0 values after clear");
   end Test_Clear_State;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Properties
   ---------------------------------------------------------------------------

   procedure Test_Option_Visibility (T : in out Options_Test) is
      --@covers llr_8_parse.14
      pragma Unreferenced (T);
      Visible_Opt  : constant Opt.Extended_Option :=
        Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose"), Visibility => Opt.Visible);
      Hidden_Opt   : constant Opt.Extended_Option :=
        Opt.Make_Flag ('d', To_String_Type ("debug"), To_String_Type ("Debug"), Visibility => Opt.Hidden);
      Internal_Opt : constant Opt.Extended_Option :=
        Opt.Make_Flag ('i', To_String_Type ("internal"), To_String_Type ("Internal"), Visibility => Opt.Internal);
   begin
      Assert (not Opt.Is_Hidden (Visible_Opt), "Visible should not be hidden");
      Assert (Opt.Is_Hidden (Hidden_Opt), "Hidden should be hidden");
      Assert (Opt.Is_Hidden (Internal_Opt), "Internal should be hidden");
   end Test_Option_Visibility;

   procedure Test_Option_Scope (T : in out Options_Test) is
      --@covers none: Is_Global reflects the Scope field of a factory-built option; no root command, subcommand or
      --  placement is exercised (llr_8_parse.15)
      pragma Unreferenced (T);
      Local_Opt  : constant Opt.Extended_Option :=
        Opt.Make_Flag ('l', To_String_Type ("local"), To_String_Type ("Local"), Scope => Opt.Scope_Local);
      Global_Opt : constant Opt.Extended_Option :=
        Opt.Make_Flag ('g', To_String_Type ("global"), To_String_Type ("Global"), Scope => Opt.Scope_Global);
   begin
      Assert (not Opt.Is_Global (Local_Opt), "Local should not be global");
      Assert (Opt.Is_Global (Global_Opt), "Global should be global");
   end Test_Option_Scope;

   procedure Test_Deprecated_Option (T : in out Options_Test) is
      --@covers llr_8_parse.14
      pragma Unreferenced (T);
      O : Opt.Extended_Option := Opt.Make_Flag ('o', To_String_Type ("old"), To_String_Type ("Old option"));
   begin
      Assert (not Opt.Is_Deprecated (O), "Should not be deprecated initially");

      Opt.Set_Deprecated (O, To_String_Type ("Use --new instead"));

      Assert (Opt.Is_Deprecated (O), "Should be deprecated after Set_Deprecated");
   end Test_Deprecated_Option;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Collection
   ---------------------------------------------------------------------------

   procedure Test_Find_By_Short (T : in out Options_Test) is
      --@covers none: option collection lookup; no test-verified requirement
      pragma Unreferenced (T);
      Opts : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
   begin
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose")));
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('q', To_String_Type ("quiet"), To_String_Type ("Quiet")));
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Option ('o', To_String_Type ("output"), To_String_Type ("Output")));

      Assert (Opt.Find_By_Short (Opts, 'v') = 1, "Should find 'v' at index 1");
      Assert (Opt.Find_By_Short (Opts, 'q') = 2, "Should find 'q' at index 2");
      Assert (Opt.Find_By_Short (Opts, 'o') = 3, "Should find 'o' at index 3");
      Assert (Opt.Find_By_Short (Opts, 'x') = 0, "Should not find 'x'");
   end Test_Find_By_Short;

   --  Simple case folding of a non-ASCII long name: the capitals of the input find the option whose
   --  long name holds the small letters ("ÉTÉ" for "été"), on every back end.
   procedure Test_Find_By_Long_Non_ASCII_Case_Insensitive (T : in out Options_Test) is
      --@covers none: option collection lookup; no test-verified requirement
      pragma Unreferenced (T);
      E_Acute : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#E9#);
      C_Acute : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#C9#);
      Opts    : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
   begin
      Opt.Extended_Option_Vectors.Append
        (Opts,
         Opt.Make_Flag
           ('e', From_Wide_Wide_String (Wide_Wide_String'(E_Acute & "t" & E_Acute)), To_String_Type ("Summer")));

      Assert
        (Opt.Find_By_Long (Opts, From_Wide_Wide_String (Wide_Wide_String'(C_Acute & "T" & C_Acute))) = 1,
         "the capitals of a non-ASCII long name shall find the option");
      Assert (Opt.Find_By_Long (Opts, To_String_Type ("ete")) = 0, "a plain ASCII look-alike shall not find it");
   end Test_Find_By_Long_Non_ASCII_Case_Insensitive;

   --  Simple folding keeps the sharp s: "STRASSE" does not find the long name "straße", while the
   --  capitals with the sharp s kept ("STRAßE") do, on every back end.
   procedure Test_Find_By_Long_Sharp_S_Simple_Folding (T : in out Options_Test) is
      --@covers none: no LLR states option long-name case folding (checked llr_1_cmd.2 and llr_11 aliases)
      pragma Unreferenced (T);
      Sharp_S : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#DF#);
      Opts    : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
   begin
      Opt.Extended_Option_Vectors.Append
        (Opts,
         Opt.Make_Flag
           ('s', From_Wide_Wide_String (Wide_Wide_String'("stra" & Sharp_S & "e")), To_String_Type ("Street")));

      Assert
        (Opt.Find_By_Long (Opts, From_Wide_Wide_String (Wide_Wide_String'("STRA" & Sharp_S & "E"))) = 1,
         "the capitals with the sharp s kept shall find the option");
      Assert
        (Opt.Find_By_Long (Opts, From_Wide_Wide_String (Wide_Wide_String'("S" & "tra" & Sharp_S & "e"))) = 1,
         "the mixed-case spelling with the sharp s kept shall find the option");
      Assert
        (Opt.Find_By_Long (Opts, To_String_Type ("STRASSE")) = 0,
         "STRASSE shall not find the sharp-s option: simple folding is length-preserving");
   end Test_Find_By_Long_Sharp_S_Simple_Folding;

   procedure Test_Find_By_Long (T : in out Options_Test) is
      --@covers none: option collection lookup; no test-verified requirement
      pragma Unreferenced (T);
      Opts : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
   begin
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose")));
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('q', To_String_Type ("quiet"), To_String_Type ("Quiet")));

      Assert (Opt.Find_By_Long (Opts, To_String_Type ("verbose")) = 1, "Should find 'verbose'");
      Assert (Opt.Find_By_Long (Opts, To_String_Type ("QUIET")) = 2, "Should find 'QUIET' (case-insensitive)");
      Assert (Opt.Find_By_Long (Opts, To_String_Type ("unknown")) = 0, "Should not find 'unknown'");
   end Test_Find_By_Long;

   procedure Test_Find_By_Name (T : in out Options_Test) is
      --@covers none: option collection lookup by name or alias; no test-verified requirement
      pragma Unreferenced (T);
      Opts : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      O    : Opt.Extended_Option := Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose"));
   begin
      Opt.Add_Long_Alias (O, To_String_Type ("debug"));
      Opt.Extended_Option_Vectors.Append (Opts, O);

      Assert (Opt.Find_By_Name (Opts, To_String_Type ("v")) = 1, "Should find by short");
      Assert (Opt.Find_By_Name (Opts, To_String_Type ("verbose")) = 1, "Should find by long");
      Assert (Opt.Find_By_Name (Opts, To_String_Type ("debug")) = 1, "Should find by alias");
   end Test_Find_By_Name;

   procedure Test_Get_Global_Options (T : in out Options_Test) is
      --@covers none: filters an in-memory vector by its Scope field (Get_Global_Options is not used by the run path);
      --  no root/subcommand propagation or placement (llr_8_parse.15)
      pragma Unreferenced (T);
      Opts    : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      Globals : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
   begin
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose"), Scope => Opt.Scope_Local));
      Opt.Extended_Option_Vectors.Append (Opts, Opt.Make_Version_Flag);
      Opt.Extended_Option_Vectors.Append (Opts, Opt.Make_Help_Flag);
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('q', To_String_Type ("quiet"), To_String_Type ("Quiet"), Scope => Opt.Scope_Local));

      Globals := Opt.Get_Global_Options (Opts);

      Assert (Opt.Option_Count (Globals) = 2, "Should have 2 global options (version, help)");
   end Test_Get_Global_Options;

   procedure Test_Get_Visible_Options (T : in out Options_Test) is
      --@covers llr_8_parse.14
      pragma Unreferenced (T);
      Opts    : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      Visible : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
   begin
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose"), Visibility => Opt.Visible));
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('d', To_String_Type ("debug"), To_String_Type ("Debug"), Visibility => Opt.Hidden));
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('i', To_String_Type ("internal"), To_String_Type ("Int"), Visibility => Opt.Internal));

      Visible := Opt.Get_Visible_Options (Opts);

      Assert (Opt.Option_Count (Visible) = 1, "Should have 1 visible option");
   end Test_Get_Visible_Options;

   ---------------------------------------------------------------------------
   --  Test Cases - Hierarchical Access
   ---------------------------------------------------------------------------

   procedure Test_Get_Local_Option (T : in out Options_Test) is
      --@covers none: hierarchical local option lookup; no test-verified requirement
      pragma Unreferenced (T);
      Opts   : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      Result : Opt.Option_Lookup_Result;
   begin
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose")));

      Result := Opt.Get_Local_Option (Opts, To_String_Type ("verbose"));

      Assert (Opt.Has_Option (Result), "Should find 'verbose'");
      Assert (To_Latin_1 (Opt.Get_Long (Result.Option)) = "verbose", "Found option should be 'verbose'");

      Result := Opt.Get_Local_Option (Opts, To_String_Type ("unknown"));
      Assert (not Opt.Has_Option (Result), "Should not find 'unknown'");
   end Test_Get_Local_Option;

   procedure Test_Get_Option_Chain (T : in out Options_Test) is
      --@covers none: hierarchical value lookup of hand-appended values; no repeated or multi-value occurrence is parsed
      --  (llr_8_parse.13)
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root            : constant Cmd.Command := Cmd.Make_Root_Command (To_String_Type ("app"), To_String_Type ("App"));
      Root_Id         : Cmd.Command_Id;
      Opts            : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      O               : Opt.Extended_Option :=
        Opt.Make_Multi_Option ('f', To_String_Type ("file"), To_String_Type ("Files"));
      Chain           : Opt.Value_Vector (Opt.Max_Stored_Values);
   begin
      Cmd.Initialize_Root (Registry, Root, Root_Id);

      Opt.Add_Value (O, To_String_Type ("file1.txt"));
      Opt.Add_Value (O, To_String_Type ("file2.txt"));
      Opt.Extended_Option_Vectors.Append (Opts, O);

      Chain := Opt.Get_Option_Chain (Registry, Root_Id, To_String_Type ("file"), Opts);

      Assert (Natural (Opt.Value_Vectors.Length (Chain)) = 2, "Chain should have 2 values");
   end Test_Get_Option_Chain;

   ---------------------------------------------------------------------------
   --  Test Cases - Conversion
   ---------------------------------------------------------------------------

   procedure Test_To_Basic_Option (T : in out Options_Test) is
      --@covers none: conversion of extended options to parser Option_Def; no test-verified requirement
      pragma Unreferenced (T);
      Ext   : constant Opt.Extended_Option :=
        Opt.Make_Option ('o', To_String_Type ("output"), To_String_Type ("Output file"));
      Basic : Par.Option_Def;
   begin
      Basic := Opt.To_Basic_Option (Ext);

      Assert (Basic.Short_Name = 'o', "Short name should be 'o'");
      Assert (Basic.Requires_Value, "Should require value");
   end Test_To_Basic_Option;

   procedure Test_To_Basic_Options (T : in out Options_Test) is
      --@covers none: conversion of extended option vectors to parser Option_Def; no test-verified requirement
      pragma Unreferenced (T);
      Ext_Opts   : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      Basic_Opts : Par.Option_Vector (Par.Max_Options);
   begin
      Opt.Extended_Option_Vectors.Append
        (Ext_Opts, Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose")));
      Opt.Extended_Option_Vectors.Append
        (Ext_Opts, Opt.Make_Option ('o', To_String_Type ("output"), To_String_Type ("Output")));

      Basic_Opts := Opt.To_Basic_Options (Ext_Opts);

      Assert (Par.Option_Length (Basic_Opts) = 2, "Should have 2 basic options");
   end Test_To_Basic_Options;

   ---------------------------------------------------------------------------
   --  Test Cases - Global and Persistent Flags (FUNC-PARSE-013)
   ---------------------------------------------------------------------------
   --  @relation(FUNC-PARSE-013)

   procedure Test_Make_Global_Flag (T : in out Options_Test) is
      --@covers none: Scope_Global factory field and accessors only; no root command, subcommand propagation or
      --  placement (llr_8_parse.15)
      pragma Unreferenced (T);
      Flag : constant Opt.Extended_Option :=
        Opt.Make_Flag
          ('g', To_String_Type ("global-flag"), To_String_Type ("A global flag"), Scope => Opt.Scope_Global);
   begin
      Assert (Opt.Is_Global (Flag), "Flag with Scope_Global should be global");
      Assert (Flag.Scope = Opt.Scope_Global, "Scope field should be Scope_Global");
      Assert (Opt.Get_Kind (Flag) = Opt.Flag_Standard, "Kind should still be Flag_Standard");
      Assert (Opt.Get_Short (Flag) = 'g', "Short name should be 'g'");
      Assert (To_Latin_1 (Opt.Get_Long (Flag)) = "global-flag", "Long name should match");
   end Test_Make_Global_Flag;

   procedure Test_Make_Local_Flag (T : in out Options_Test) is
      --@covers none: local-scope declaration defaults; no test-verified LLR applies (no root/subcommand tree, so
      --  llr_8_parse.15 is not exercised)
      pragma Unreferenced (T);
      Flag_Default  : constant Opt.Extended_Option :=
        Opt.Make_Flag ('l', To_String_Type ("local-flag"), To_String_Type ("A local flag"));
      Flag_Explicit : constant Opt.Extended_Option :=
        Opt.Make_Flag ('e', To_String_Type ("explicit"), To_String_Type ("Explicit local"), Scope => Opt.Scope_Local);
   begin
      --  Default scope should be Scope_Local
      Assert (not Opt.Is_Global (Flag_Default), "Default scope should not be global");
      Assert (Flag_Default.Scope = Opt.Scope_Local, "Default scope should be Scope_Local");

      --  Explicit Scope_Local should also be local
      Assert (not Opt.Is_Global (Flag_Explicit), "Explicit Scope_Local should not be global");
      Assert (Flag_Explicit.Scope = Opt.Scope_Local, "Explicit scope should be Scope_Local");
   end Test_Make_Local_Flag;

   procedure Test_Get_Global_Options_Mixed (T : in out Options_Test) is
      --@covers none: filters an in-memory vector by its Scope field; no root command, subcommand propagation or
      --  placement (llr_8_parse.15)
      pragma Unreferenced (T);
      Opts    : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      Globals : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
   begin
      --  Add a mix of local and global options
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose"), Scope => Opt.Scope_Local));
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('d', To_String_Type ("debug"), To_String_Type ("Debug"), Scope => Opt.Scope_Global));
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Option ('o', To_String_Type ("output"), To_String_Type ("Output"), Scope => Opt.Scope_Local));
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('q', To_String_Type ("quiet"), To_String_Type ("Quiet"), Scope => Opt.Scope_Global));
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Option ('c', To_String_Type ("config"), To_String_Type ("Config"), Scope => Opt.Scope_Global));

      Globals := Opt.Get_Global_Options (Opts);

      --  Should have exactly 3 global options: debug, quiet, config
      Assert (Opt.Option_Count (Globals) = 3, "Should have 3 global options from mixed collection");

      --  Verify all returned options are global
      for I in 1 .. Opt.Option_Count (Globals) loop
         Assert
           (Opt.Is_Global (Opt.Extended_Option_Vectors.Element (Globals, I)), "All returned options should be global");
      end loop;
   end Test_Get_Global_Options_Mixed;

   procedure Test_Make_Global_Option (T : in out Options_Test) is
      --@covers none: Scope_Global factory field and accessors only; no root command, subcommand propagation or
      --  placement (llr_8_parse.15)
      pragma Unreferenced (T);
      O : constant Opt.Extended_Option :=
        Opt.Make_Option
          ('c',
           To_String_Type ("config"),
           To_String_Type ("Config file"),
           Default => To_String_Type ("app.conf"),
           Scope   => Opt.Scope_Global);
   begin
      Assert (Opt.Is_Global (O), "Option with Scope_Global should be global");
      Assert (O.Scope = Opt.Scope_Global, "Scope field should be Scope_Global");
      Assert (Opt.Get_Kind (O) = Opt.Option_Single, "Kind should be Option_Single");
      Assert (Opt.Get_Short (O) = 'c', "Short name should be 'c'");
      Assert (To_Latin_1 (Opt.Get_Long (O)) = "config", "Long name should be 'config'");
      Assert (Opt.Get_Default (O) = To_String_Type ("app.conf"), "Default should be 'app.conf'");
   end Test_Make_Global_Option;

   --  @relation(FUNC-PARSE-013)
   procedure Test_Global_Flag_Propagation (T : in out Options_Test) is
      --@covers none: the test itself copies the filtered globals into a subcommand vector ("simulating propagation");
      --  the framework's root-to-subcommand propagation and placement of llr_8_parse.15 are not exercised
      pragma Unreferenced (T);
      --  Simulate root-level options: some global, some local
      Root_Opts : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      Sub_Opts  : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      Globals   : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      Idx       : Natural;
   begin
      --  Root command defines a global verbose flag and a local output option
      Opt.Extended_Option_Vectors.Append
        (Root_Opts,
         Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose"), Scope => Opt.Scope_Global));
      Opt.Extended_Option_Vectors.Append
        (Root_Opts,
         Opt.Make_Option ('o', To_String_Type ("output"), To_String_Type ("Output"), Scope => Opt.Scope_Local));

      --  Extract global options that would propagate to subcommands
      Globals := Opt.Get_Global_Options (Root_Opts);

      --  Only the global flag should propagate
      Assert (Opt.Option_Count (Globals) = 1, "Only 1 global option should propagate");
      Assert
        (To_Latin_1 (Opt.Get_Long (Opt.Extended_Option_Vectors.Element (Globals, 1))) = "verbose",
         "Propagated option should be 'verbose'");

      --  Subcommand has its own local option
      Opt.Extended_Option_Vectors.Append
        (Sub_Opts, Opt.Make_Flag ('d', To_String_Type ("debug"), To_String_Type ("Debug"), Scope => Opt.Scope_Local));

      --  Merge propagated globals into subcommand options (simulating propagation)
      for I in 1 .. Opt.Option_Count (Globals) loop
         Opt.Extended_Option_Vectors.Append (Sub_Opts, Opt.Extended_Option_Vectors.Element (Globals, I));
      end loop;

      --  Subcommand should now see both its own option and the propagated global
      Assert (Opt.Option_Count (Sub_Opts) = 2, "Subcommand should have 2 options after propagation");

      --  Verify the global flag is findable by name in the subcommand
      Idx := Opt.Find_By_Long (Sub_Opts, To_String_Type ("verbose"));
      Assert (Idx > 0, "Global 'verbose' should be findable in subcommand options");
      Assert
        (Opt.Is_Global (Opt.Extended_Option_Vectors.Element (Sub_Opts, Idx)),
         "Found 'verbose' should still be marked global");

      --  Local option should not be global
      Idx := Opt.Find_By_Long (Sub_Opts, To_String_Type ("debug"));
      Assert (Idx > 0, "Local 'debug' should be findable");
      Assert
        (not Opt.Is_Global (Opt.Extended_Option_Vectors.Element (Sub_Opts, Idx)), "Local 'debug' should not be global");
   end Test_Global_Flag_Propagation;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Options_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Option creation tests
      S.Add_Test (Caller.Create ("Test_Make_Flag", Test_Make_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Make_Negatable_Flag", Test_Make_Negatable_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Negatable_Flag_Default_Value", Test_Negatable_Flag_Default_Value'Access));
      S.Add_Test (Caller.Create ("Test_Non_Negatable_Flag", Test_Non_Negatable_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Make_Version_Flag", Test_Make_Version_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Make_Help_Flag", Test_Make_Help_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Make_Option", Test_Make_Option'Access));
      S.Add_Test (Caller.Create ("Test_Make_Long_Option", Test_Make_Long_Option'Access));
      S.Add_Test (Caller.Create ("Test_Make_Multi_Option", Test_Make_Multi_Option'Access));

      --  Short-only tests
      S.Add_Test (Caller.Create ("Test_Make_Short_Only_Flag", Test_Make_Short_Only_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Make_Short_Only_Option", Test_Make_Short_Only_Option'Access));
      S.Add_Test (Caller.Create ("Test_Make_Short_Only_Multi_Option", Test_Make_Short_Only_Multi_Option'Access));
      S.Add_Test (Caller.Create ("Test_Short_Only_No_Long_Match", Test_Short_Only_No_Long_Match'Access));
      S.Add_Test (Caller.Create ("Test_Short_Only_Equality", Test_Short_Only_Equality'Access));
      S.Add_Test (Caller.Create ("Test_Find_Short_Only_By_Name", Test_Find_Short_Only_By_Name'Access));
      S.Add_Test (Caller.Create ("Test_Extended_Options_Equal_Long", Test_Extended_Options_Equal_Long'Access));
      S.Add_Test (Caller.Create ("Test_Is_Recorded_Entries", Test_Is_Recorded_Entries'Access));
      S.Add_Test (Caller.Create ("Test_Consistent_Occurrence_Table", Test_Consistent_Occurrence_Table'Access));
      S.Add_Test (Caller.Create ("Test_Make_Occurrence_Classified", Test_Make_Occurrence_Classified'Access));
      S.Add_Test (Caller.Create ("Test_Raw_Value_Keeps_Received_Octets", Test_Raw_Value_Keeps_Received_Octets'Access));
      S.Add_Test
        (Caller.Create ("Test_Raw_Value_Of_Default_And_Repeats", Test_Raw_Value_Of_Default_And_Repeats'Access));

      --  Alias tests
      S.Add_Test (Caller.Create ("Test_Add_Long_Alias", Test_Add_Long_Alias'Access));
      S.Add_Test (Caller.Create ("Test_Add_Short_Alias", Test_Add_Short_Alias'Access));
      S.Add_Test (Caller.Create ("Test_Matches_Long_Alias", Test_Matches_Long_Alias'Access));
      S.Add_Test (Caller.Create ("Test_Matches_Short_Alias", Test_Matches_Short_Alias'Access));

      --  Name matching tests
      S.Add_Test (Caller.Create ("Test_Matches_Short", Test_Matches_Short'Access));
      S.Add_Test (Caller.Create ("Test_Matches_Long_Case_Insensitive", Test_Matches_Long_Case_Insensitive'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Find_By_Long_Non_ASCII_Case_Insensitive", Test_Find_By_Long_Non_ASCII_Case_Insensitive'Access));
      S.Add_Test
        (Caller.Create ("Test_Find_By_Long_Sharp_S_Simple_Folding", Test_Find_By_Long_Sharp_S_Simple_Folding'Access));
      S.Add_Test (Caller.Create ("Test_Matches_Negated", Test_Matches_Negated'Access));
      S.Add_Test (Caller.Create ("Test_Matches_Any", Test_Matches_Any'Access));

      --  Flag value tests
      S.Add_Test (Caller.Create ("Test_Standard_Flag_Value", Test_Standard_Flag_Value'Access));
      S.Add_Test (Caller.Create ("Test_Negatable_Flag_Default", Test_Negatable_Flag_Default'Access));
      S.Add_Test (Caller.Create ("Test_Negatable_Flag_Set", Test_Negatable_Flag_Set'Access));
      S.Add_Test (Caller.Create ("Test_Negatable_Flag_Negated", Test_Negatable_Flag_Negated'Access));

      --  Option value tests
      S.Add_Test (Caller.Create ("Test_Single_Option_Value", Test_Single_Option_Value'Access));
      S.Add_Test (Caller.Create ("Test_Option_Default_Value", Test_Option_Default_Value'Access));
      S.Add_Test (Caller.Create ("Test_Multiple_Option_Values", Test_Multiple_Option_Values'Access));
      S.Add_Test
        (Caller.Create ("Test_Stored_Value_Equal_Needs_Same_Raw", Test_Stored_Value_Equal_Needs_Same_Raw'Access));
      S.Add_Test (Caller.Create ("Test_Clear_State", Test_Clear_State'Access));

      --  Property tests
      S.Add_Test (Caller.Create ("Test_Option_Visibility", Test_Option_Visibility'Access));
      S.Add_Test (Caller.Create ("Test_Option_Scope", Test_Option_Scope'Access));
      S.Add_Test (Caller.Create ("Test_Deprecated_Option", Test_Deprecated_Option'Access));

      --  Collection tests
      S.Add_Test (Caller.Create ("Test_Find_By_Short", Test_Find_By_Short'Access));
      S.Add_Test (Caller.Create ("Test_Find_By_Long", Test_Find_By_Long'Access));
      S.Add_Test (Caller.Create ("Test_Find_By_Name", Test_Find_By_Name'Access));
      S.Add_Test (Caller.Create ("Test_Get_Global_Options", Test_Get_Global_Options'Access));
      S.Add_Test (Caller.Create ("Test_Get_Visible_Options", Test_Get_Visible_Options'Access));

      --  Hierarchical access tests
      S.Add_Test (Caller.Create ("Test_Get_Local_Option", Test_Get_Local_Option'Access));
      S.Add_Test (Caller.Create ("Test_Get_Option_Chain", Test_Get_Option_Chain'Access));

      --  Conversion tests
      S.Add_Test (Caller.Create ("Test_To_Basic_Option", Test_To_Basic_Option'Access));
      S.Add_Test (Caller.Create ("Test_To_Basic_Options", Test_To_Basic_Options'Access));

      --  Global and persistent flags tests (FUNC-PARSE-013)
      S.Add_Test (Caller.Create ("Test_Make_Global_Flag", Test_Make_Global_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Make_Local_Flag", Test_Make_Local_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Get_Global_Options_Mixed", Test_Get_Global_Options_Mixed'Access));
      S.Add_Test (Caller.Create ("Test_Make_Global_Option", Test_Make_Global_Option'Access));
      S.Add_Test (Caller.Create ("Test_Global_Flag_Propagation", Test_Global_Flag_Propagation'Access));

      return S;
   end Suite;

end Aclida_Command_Options_Tests;
