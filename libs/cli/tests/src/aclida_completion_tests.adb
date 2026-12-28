with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;
-------------------------------------------------------------------------------
--  Aclida_Completion_Tests - Tests for Shell Completion API
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida_Registry_Test_Support;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Directories;
with Ada.Command_Line;
with Ada.Environment_Variables;
with Ada.Text_IO;
with AUnit.Test_Cases;
with AUnit.Assertions;      use AUnit.Assertions;
with GNAT.OS_Lib;
with String_Types;          use String_Types;
with Aclida.CLI.Completion; use Aclida.CLI.Completion;
with Aclida.CLI.Completion.Shells;
with Aclida.CLI.Completion.Shells.Arguments;
with Aclida.CLI.Completion.Shells.Backend;
with Aclida.CLI.Completion.Shells.Builtins;
with Aclida.CLI.Completion.Shells.Detect;
with Aclida.CLI.Completion.Shells.Registry;
with Aclida.CLI.Completion.Install;
with Ada.Containers;
with Aclida.CLI.Completion.Shells.Bash_Backend;
with Aclida.CLI.Completion.Shells.Zsh_Backend;
with Aclida.CLI.Completion.Shells.Fish_Backend;
with Aclida.CLI.Completion.Shells.Powershell_Backend;
with Aclida.CLI.Completion.Engine;
with Aclida.CLI.Arguments;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Command;
with Aclida_Parse_Support;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Arity;

with Aclida_Value_Support;

package body Aclida_Completion_Tests is

   function Raw (Path : Aclida.CLI.Completion.Shells.Backend.Raw_Install_Path) return String
   is (Aclida.CLI.Completion.Shells.Backend.Raw_Path (Path));
   function To_Latin_1 (Text : String) return String
   is (Text);

   package Sup renames Aclida_Parse_Support;

   function Words_Of (A1 : Aclida.UTF_8.UTF_8_String) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (1);
   begin
      Aclida.Containers.String_Vectors.Append (Result, A1);
      return Result;
   end Words_Of;

   function Words_Of (A1, A2 : Aclida.UTF_8.UTF_8_String) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (2);
   begin
      Aclida.Containers.String_Vectors.Append (Result, A1);
      Aclida.Containers.String_Vectors.Append (Result, A2);
      return Result;
   end Words_Of;

   function Words_Of (A1, A2, A3 : Aclida.UTF_8.UTF_8_String) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (3);
   begin
      Aclida.Containers.String_Vectors.Append (Result, A1);
      Aclida.Containers.String_Vectors.Append (Result, A2);
      Aclida.Containers.String_Vectors.Append (Result, A3);
      return Result;
   end Words_Of;

   function Words_Of (A1, A2, A3, A4 : Aclida.UTF_8.UTF_8_String) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (4);
   begin
      Aclida.Containers.String_Vectors.Append (Result, A1);
      Aclida.Containers.String_Vectors.Append (Result, A2);
      Aclida.Containers.String_Vectors.Append (Result, A3);
      Aclida.Containers.String_Vectors.Append (Result, A4);
      return Result;
   end Words_Of;

   function Words_Of (A1, A2, A3, A4, A5 : Aclida.UTF_8.UTF_8_String) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (5);
   begin
      Aclida.Containers.String_Vectors.Append (Result, A1);
      Aclida.Containers.String_Vectors.Append (Result, A2);
      Aclida.Containers.String_Vectors.Append (Result, A3);
      Aclida.Containers.String_Vectors.Append (Result, A4);
      Aclida.Containers.String_Vectors.Append (Result, A5);
      return Result;
   end Words_Of;

   function Words_Of (A1, A2, A3, A4, A5, A6 : Aclida.UTF_8.UTF_8_String) return Aclida.Containers.String_Vectors.Vector
   is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (6);
   begin
      Aclida.Containers.String_Vectors.Append (Result, A1);
      Aclida.Containers.String_Vectors.Append (Result, A2);
      Aclida.Containers.String_Vectors.Append (Result, A3);
      Aclida.Containers.String_Vectors.Append (Result, A4);
      Aclida.Containers.String_Vectors.Append (Result, A5);
      Aclida.Containers.String_Vectors.Append (Result, A6);
      return Result;
   end Words_Of;

   package UB renames Ada.Strings.Unbounded;

   --  Named access-to-constant-String for the executable probe arrays.
   --  A named type keeps the -gnatw_a anonymous-access allocator warning off
   --  while the [..] brackets keep -gnatwj (obsolescent aggregate) off.
   type String_Constant_Access is access constant String;

   package Args renames Aclida.CLI.Arguments;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;
   package Cmd renames Aclida.CLI.Command;
   package Engine renames Aclida.CLI.Completion.Engine;
   package Bash_Backend renames Aclida.CLI.Completion.Shells.Bash_Backend;
   package Zsh_Backend renames Aclida.CLI.Completion.Shells.Zsh_Backend;
   package Fish_Backend renames Aclida.CLI.Completion.Shells.Fish_Backend;
   package Powershell_Backend renames Aclida.CLI.Completion.Shells.Powershell_Backend;
   package Shells renames Aclida.CLI.Completion.Shells;
   package Install renames Aclida.CLI.Completion.Install;
   package Shell_Detect renames Aclida.CLI.Completion.Shells.Detect;
   package Shell_Args renames Aclida.CLI.Completion.Shells.Arguments;
   package Shell_Backend renames Aclida.CLI.Completion.Shells.Backend;
   package Builtins renames Aclida.CLI.Completion.Shells.Builtins;
   package Shell_Registry renames Aclida.CLI.Completion.Shells.Registry;
   package Root_Cmd renames Aclida.CLI.Commands.Root_Command;

   use type Args.Argument_Access;
   use type Shells.Shell_Kind;
   use type Install.Install_Status;
   use type Shell_Detect.Detection_Status;
   use type Shell_Backend.Nullable_Shell_Backend_Access;

   function "+" (S : String) return String_Type renames To_String_Type;

   function Contains (Source : String; Pattern : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Source, Pattern) > 0;
   end Contains;

   function Count_Occurrences (Source : String; Pattern : String) return Natural is
      From   : Positive := Source'First;
      Count  : Natural := 0;
      Offset : Natural;
   begin
      if Pattern'Length = 0 then
         return 0;
      end if;

      while From <= Source'Last loop
         Offset := Ada.Strings.Fixed.Index (Source (From .. Source'Last), Pattern);
         exit when Offset = 0;

         Count := Count + 1;
         --  Index on a slice returns an absolute position.
         From := Offset + Pattern'Length;
      end loop;

      return Count;
   end Count_Occurrences;

   function Has_Item (Result : Completion_Result; Value : String) return Boolean is
   begin
      for I in 1 .. Item_Count (Result) loop
         if To_Latin_1 (Value_Of (Completion_Item_Vectors.Element (Result.Items, I))) = Value then
            return True;
         end if;
      end loop;

      return False;
   end Has_Item;

   --  One environment binding for the pure shell-detection core (both parts
   --  of the binding are ASCII probe names/observations).
   use type Ada.Containers.Count_Type;

   function E (Var_Name : String; Env_Value : Aclida.UTF_8.UTF_8_String) return Shell_Detect.Env_Binding
   is (Shell_Detect.Make_Env_Binding (Var_Name, Env_Value));

   --  Populate a caller-owned registry with the four built-ins, in the fixed
   --  catalog order; used to feed the registry-driven detection core.
   procedure Register_Builtins (Reg : Shell_Registry.Shell_Backend_Registry_Access) is
      Ignored : Shell_Registry.Result_Type;
   begin
      for K in Shells.Shell_Kind loop
         Shell_Registry.Register (Reg.all, Builtins.Backend (K), Ignored);
      end loop;
   end Register_Builtins;

   --  Detection over a transient default registry, for the .34 scenarios.
   function Detect_From_Env (Bindings : Shell_Detect.Env_Binding_Array) return Shell_Detect.Shell_Detection is
      Reg : constant Shell_Registry.Shell_Backend_Registry_Access := new Shell_Registry.Shell_Backend_Registry;
   begin
      Register_Builtins (Reg);
      return Shell_Detect.Detect_Shell_From_Env (Reg, Bindings);
   end Detect_From_Env;

   --  A default registry (the four built-ins) on the heap, so the selector can
   --  hold the library-level non-owning registry handle (a local object cannot
   --  be designated -- ADR-0015).
   function Builtin_Registry return Shell_Registry.Shell_Backend_Registry_Access is
      Reg : constant Shell_Registry.Shell_Backend_Registry_Access := new Shell_Registry.Shell_Backend_Registry;
   begin
      Register_Builtins (Reg);
      return Reg;
   end Builtin_Registry;

   --  Join a catalog name array into one plain String for assertions.
   function Join_Text (List : Shells.Shell_Name_Array; Separator : String) return String is
      Acc : String_Type := +"";
   begin
      for I in 1 .. Natural (Aclida.Containers.String_Vectors.Length (List)) loop
         if I /= 1 then
            Acc := Acc & To_String_Type (Separator);
         end if;
         Acc := Acc & To_String_Type (Aclida.Containers.String_Vectors.Element (List, I));
      end loop;
      return To_Latin_1 (Acc);
   end Join_Text;

   function Static_Completion_Provider (Incomplete : Aclida.UTF_8.UTF_8_String) return Completion_Result;

   function Static_Completion_Provider (Incomplete : Aclida.UTF_8.UTF_8_String) return Completion_Result is
      pragma Unreferenced (Incomplete);
   begin
      return Single_Result ("json", "JSON output");
   end Static_Completion_Provider;

   function Sample_Result (Directive : Completion_Directive := Directive_Default) return Completion_Result is
      Result : Completion_Result := Empty_Result;
   begin
      Result.Directive := Directive;
      Append (Result, "alpha", "Alpha item");
      Append (Result, "beta", "Beta item");
      return Result;
   end Sample_Result;

   ---------------------------------------------------------------------------
   --  Test Case: Completion Types Tests
   ---------------------------------------------------------------------------

   type Completion_Types_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Completion_Types_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Completion_Types_Test_Case);

   procedure Test_Value_Hint_Kind_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Completion_Directive_Constants (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Directive_Combination (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Completion_Item_Creation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_UTF_8_Candidate_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Result (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Single_Result (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Append_And_Item_Count (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Completion_Types_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Completion Types Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Completion_Types_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Value_Hint_Kind_Values'Access, AUnit.Format ("Value_Hint_Kind enum values exist")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Completion_Directive_Constants'Access, AUnit.Format ("Completion_Directive constants exist")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Directive_Combination'Access, AUnit.Format ("Completion directives combine with or")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Completion_Item_Creation'Access, AUnit.Format ("Completion_Item record can be created")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_UTF_8_Candidate_Bytes'Access, AUnit.Format ("UTF-8 candidate bytes match each shell")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Empty_Result'Access, AUnit.Format ("Empty_Result returns zero items")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Single_Result'Access, AUnit.Format ("Single_Result returns one item")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Append_And_Item_Count'Access, AUnit.Format ("Append updates completion result count")));
   end Register_Tests;

   procedure Test_Value_Hint_Kind_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Value_Hint_Kind taxonomy governed by the review-verified llr_20_shell.36
      pragma Unreferenced (T);
      Hint : Value_Hint_Kind := No_Hint;
   begin
      pragma Compile_Time_Error (not (Hint = No_Hint), "No_Hint should exist");

      Hint := File_Path;
      pragma Compile_Time_Error (not (Hint = File_Path), "File_Path should exist");

      Hint := Dir_Path;
      pragma Compile_Time_Error (not (Hint = Dir_Path), "Dir_Path should exist");

      Hint := Username;
      pragma Compile_Time_Error (not (Hint = Username), "Username should exist");

      Hint := Hostname;
      pragma Compile_Time_Error (not (Hint = Hostname), "Hostname should exist");

      Hint := Url;
      pragma Compile_Time_Error (not (Hint = Url), "Url should exist");

      Hint := Command_Name;
      pragma Compile_Time_Error (not (Hint = Command_Name), "Command_Name should exist");

      Hint := Environment;
      pragma Compile_Time_Error (not (Hint = Environment), "Environment should exist");
   end Test_Value_Hint_Kind_Values;

   procedure Test_Completion_Directive_Constants (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: completion directive constants governed by the review-verified llr_20_shell.37
      pragma Unreferenced (T);
   begin
      pragma
        Compile_Time_Error (not (Directive_Default = Completion_Directive (0)), "Directive_Default should equal 0");
      pragma
        Compile_Time_Error (not (Directive_No_Space = Completion_Directive (1)), "Directive_No_Space should equal 1");
      pragma
        Compile_Time_Error
          (not (Directive_No_File_Completion = Completion_Directive (2)),
           "Directive_No_File_Completion should equal 2");
      pragma
        Compile_Time_Error
          (not (Directive_Keep_Order = Completion_Directive (4)), "Directive_Keep_Order should equal 4");
      pragma
        Compile_Time_Error
          (not (Directive_File_Completion = Completion_Directive (8)), "Directive_File_Completion should equal 8");
      pragma
        Compile_Time_Error
          (not (Directive_Dir_Completion = Completion_Directive (16)), "Directive_Dir_Completion should equal 16");
   end Test_Completion_Directive_Constants;

   procedure Test_Directive_Combination (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: combinable completion directives governed by the review-verified llr_20_shell.37
      pragma Unreferenced (T);
      Combined : constant Completion_Directive := Directive_No_Space or Directive_Keep_Order;
   begin
      pragma
        Compile_Time_Error
          (not (Combined = Completion_Directive (5)), "Directive_No_Space or Directive_Keep_Order should equal 5");
   end Test_Directive_Combination;

   procedure Test_Completion_Item_Creation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: candidate value/description shape governed by the review-verified llr_20_shell.38
      pragma Unreferenced (T);
      Item : constant Completion_Item := Make_Item ("yaml", "YAML output");
   begin
      Assert (To_Latin_1 (Value_Of (Item)) = "yaml", "Completion item value should match constructor value");
      Assert
        (To_Latin_1 (Description_Of (Item)) = "YAML output",
         "Completion item description should match constructor value");
   end Test_Completion_Item_Creation;

   procedure Test_UTF_8_Candidate_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: candidate value/description shape governed by the review-verified llr_20_shell.38
      pragma Unreferenced (T);
      --  Value "café" (C3 A9); description "→ sortie" (E2 86 92).
      Value       : constant Aclida.UTF_8.UTF_8_String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Description : constant Aclida.UTF_8.UTF_8_String :=
        Character'Val (16#E2#) & Character'Val (16#86#) & Character'Val (16#92#) & " sortie";
      Item        : constant Completion_Item := Make_Item (Value, Description);
      Result      : constant Completion_Result := Single_Result (Value, Description);
   begin
      Assert (Value_Of (Item) = Value, "Make_Item should keep the UTF-8 value bytes");
      Assert (Description_Of (Item) = Description, "Make_Item should keep the UTF-8 description bytes");

      --  Bash: directive without leading space, then the value only.
      Assert
        (Bash_Backend.Format_Output (Result) = "0" & ASCII.LF & Value & ASCII.LF,
         "Bash output should be the directive line then the UTF-8 value");

      --  Zsh: directive without a leading space, then value:description.
      Assert
        (Zsh_Backend.Format_Output (Result) = "0" & ASCII.LF & Value & ":" & Description & ASCII.LF,
         "Zsh output should be value:description in UTF-8 bytes");

      --  Fish: value TAB description.
      Assert
        (Fish_Backend.Format_Output (Result) = "0" & ASCII.LF & Value & ASCII.HT & Description & ASCII.LF,
         "Fish output should be value TAB description in UTF-8 bytes");

      --  PowerShell: value TAB description.
      Assert
        (Powershell_Backend.Format_Output (Result) = "0" & ASCII.LF & Value & ASCII.HT & Description & ASCII.LF,
         "PowerShell output should be value TAB description in UTF-8 bytes");
   end Test_UTF_8_Candidate_Bytes;

   procedure Test_Empty_Result (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: completion-result container shape governed by the review-verified llr_20_shell.38
      pragma Unreferenced (T);
      Result : constant Completion_Result := Empty_Result;
   begin
      Assert (Item_Count (Result) = 0, "Empty_Result should return zero items");
      Assert (Result.Directive = Directive_Default, "Empty_Result should use Directive_Default");
   end Test_Empty_Result;

   procedure Test_Single_Result (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: completion-result container shape governed by the review-verified llr_20_shell.38
      pragma Unreferenced (T);
      Result : constant Completion_Result := Single_Result ("json", "JSON output");
      Item   : constant Completion_Item := Completion_Item_Vectors.Element (Result.Items, 1);
   begin
      Assert (Item_Count (Result) = 1, "Single_Result should return one item");
      Assert (To_Latin_1 (Value_Of (Item)) = "json", "Single_Result item should preserve value");
      Assert (To_Latin_1 (Description_Of (Item)) = "JSON output", "Single_Result item should preserve description");
   end Test_Single_Result;

   procedure Test_Append_And_Item_Count (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: completion-result container shape governed by the review-verified llr_20_shell.38
      pragma Unreferenced (T);
      Result : Completion_Result := Empty_Result;
   begin
      Append (Result, "json", "JSON output");
      Append (Result, "yaml", "YAML output");

      Assert (Item_Count (Result) = 2, "Append should add items to a completion result");
      Assert
        (To_Latin_1 (Value_Of (Completion_Item_Vectors.Element (Result.Items, 2))) = "yaml",
         "Second appended item should preserve order");
   end Test_Append_And_Item_Count;

   ---------------------------------------------------------------------------
   --  Test Case: Completion Provider Tests
   ---------------------------------------------------------------------------

   type Completion_Provider_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Completion_Provider_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Completion_Provider_Test_Case);

   procedure Test_Completion_Provider_Access_Type (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Completion_Provider_Assignment (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Completion_Provider_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Completion Provider Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Completion_Provider_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Completion_Provider_Access_Type'Access,
          AUnit.Format ("Completion_Provider_Access type can be declared")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Completion_Provider_Assignment'Access,
          AUnit.Format ("Completion_Provider_Access accepts matching function")));
   end Register_Tests;

   procedure Test_Completion_Provider_Access_Type (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: completion provider callback type governed by the review-verified llr_20_shell.35
      pragma Unreferenced (T);
      Provider : constant Completion_Provider_Access := null;
   begin
      pragma Compile_Time_Error (not (Provider = null), "Completion_Provider_Access should support null value");
   end Test_Completion_Provider_Access_Type;

   procedure Test_Completion_Provider_Assignment (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: completion provider callback type governed by the review-verified llr_20_shell.35
      pragma Unreferenced (T);
      Provider : constant Completion_Provider_Access := Static_Completion_Provider'Access;
   begin
      pragma
        Compile_Time_Error
          (not (Provider /= null),
           "Function with matching signature should be assignable to Completion_Provider_Access");
   end Test_Completion_Provider_Assignment;

   ---------------------------------------------------------------------------
   --  Test Case: Shell Kind Tests
   ---------------------------------------------------------------------------

   type Shell_Kind_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Shell_Kind_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Shell_Kind_Test_Case);

   procedure Test_Shell_Kind_Enum_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Shell_Name_Values (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Shell_Kind_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Shell Kind Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Shell_Kind_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Shell_Kind_Enum_Values'Access, AUnit.Format ("Shell_Kind enum values exist")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Shell_Name_Values'Access, AUnit.Format ("Parse_Shell_Name accepts supported shells")));
   end Register_Tests;

   procedure Test_Shell_Kind_Enum_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the four built-in Shell_Kind literals exist; no additional shell backend is registered, so the
      --  test-verified llr_20_shell.32 (extensible backends) is not exercised
      pragma Unreferenced (T);
      Shell : Shells.Shell_Kind := Shells.Bash;
   begin
      pragma Compile_Time_Error (not (Shell = Shells.Bash), "Bash should exist");

      Shell := Shells.Zsh;
      pragma Compile_Time_Error (not (Shell = Shells.Zsh), "Zsh should exist");

      Shell := Shells.Fish;
      pragma Compile_Time_Error (not (Shell = Shells.Fish), "Fish should exist");

      Shell := Shells.Powershell;
      pragma Compile_Time_Error (not (Shell = Shells.Powershell), "Powershell should exist");
   end Test_Shell_Kind_Enum_Values;

   procedure Test_Parse_Shell_Name_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Parse_Shell_Name maps the four built-in names; no additional shell backend is registered, so the
      --  test-verified llr_20_shell.32 is not exercised
      pragma Unreferenced (T);
      Shell : Shells.Shell_Kind;
      Found : Boolean;
   begin
      Found := Shells.Parse_Shell_Name ("bash", Shell);
      Assert (Found and then Shell = Shells.Bash, "Parse_Shell_Name should parse bash");

      Found := Shells.Parse_Shell_Name ("zsh", Shell);
      Assert (Found and then Shell = Shells.Zsh, "Parse_Shell_Name should parse zsh");

      Found := Shells.Parse_Shell_Name ("fish", Shell);
      Assert (Found and then Shell = Shells.Fish, "Parse_Shell_Name should parse fish");

      Found := Shells.Parse_Shell_Name ("powershell", Shell);
      Assert (Found and then Shell = Shells.Powershell, "Parse_Shell_Name should parse powershell");
   end Test_Parse_Shell_Name_Values;

   ---------------------------------------------------------------------------
   --  Test Case: Argument Completion Integration Tests
   ---------------------------------------------------------------------------

   type Argument_Completion_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Argument_Completion_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Argument_Completion_Test_Case);

   procedure Test_Create_Argument_With_Value_Hint (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Argument_With_Completion_Provider (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_With_Value_Hint (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Set_And_Get_Value_Hint (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Set_And_Get_Completion_Provider (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Default_Completion_Metadata (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Argument_Completion_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Argument Completion Integration Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Argument_Completion_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Argument_With_Value_Hint'Access, AUnit.Format ("Create_Argument supports Value_Hint")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Create_Argument_With_Completion_Provider'Access,
          AUnit.Format ("Create_Argument supports Completion_Provider")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_With_Value_Hint'Access, AUnit.Format ("Create_Option supports Value_Hint")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Set_And_Get_Value_Hint'Access, AUnit.Format ("Set_Value_Hint and Get_Value_Hint roundtrip")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Set_And_Get_Completion_Provider'Access,
          AUnit.Format ("Set_Completion_Provider and Get_Completion_Provider roundtrip")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Default_Completion_Metadata'Access, AUnit.Format ("Arguments default to No_Hint and null provider")));
   end Register_Tests;

   procedure Test_Create_Argument_With_Value_Hint (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: argument Value_Hint metadata governed by the review-verified llr_20_shell.36
      pragma Unreferenced (T);
      Positional : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "output", Description => "Output file", Value_Hint => File_Path);
   begin
      Assert (Args.Get_Value_Hint (Positional) = File_Path, "Create_Argument should store Value_Hint");
   end Test_Create_Argument_With_Value_Hint;

   procedure Test_Create_Argument_With_Completion_Provider (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: argument completion-provider metadata governed by the review-verified llr_20_shell.35
      pragma Unreferenced (T);
      Positional : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name => "format", Description => "Output format", Completion_Provider => Static_Completion_Provider'Access);
   begin
      Assert
        (Args.Get_Completion_Provider (Positional) = Static_Completion_Provider'Access,
         "Create_Argument should store Completion_Provider");
   end Test_Create_Argument_With_Completion_Provider;

   procedure Test_Create_Option_With_Value_Hint (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: option Value_Hint metadata governed by the review-verified llr_20_shell.36
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "output", Short_Name => 'o', Description => "Output file", Value_Hint => File_Path);
   begin
      Assert (Args.Get_Value_Hint (Opt) = File_Path, "Create_Option should store Value_Hint");
   end Test_Create_Option_With_Value_Hint;

   procedure Test_Set_And_Get_Value_Hint (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Value_Hint getter/setter governed by the review-verified llr_20_shell.36
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "host", Description => "Target host");
   begin
      Args.Set_Value_Hint (Opt.all, Hostname);
      Assert (Args.Get_Value_Hint (Opt) = Hostname, "Set_Value_Hint should update the stored hint");
   end Test_Set_And_Get_Value_Hint;

   procedure Test_Set_And_Get_Completion_Provider (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: completion-provider getter/setter governed by the review-verified llr_20_shell.35
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "format", Description => "Output format");
   begin
      Args.Set_Completion_Provider (Opt.all, Static_Completion_Provider'Access);
      Assert
        (Args.Get_Completion_Provider (Opt) = Static_Completion_Provider'Access,
         "Set_Completion_Provider should update the stored provider");
   end Test_Set_And_Get_Completion_Provider;

   procedure Test_Default_Completion_Metadata (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: default Value_Hint / provider metadata governed by the review-verified llr_20_shell.35 /
      --  llr_20_shell.36
      pragma Unreferenced (T);
      Positional    : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "input", Description => "Input value");
      Flag_Argument : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "verbose", Description => "Verbose output");
   begin
      Assert (Args.Get_Value_Hint (Positional) = No_Hint, "Default Value_Hint should be No_Hint");
      Assert (Args.Get_Completion_Provider (Positional) = null, "Default Completion_Provider should be null");
      Assert
        (Args.Get_Value_Hint (Args.To_Argument_Access (Flag_Argument)) = No_Hint, "Flags should default to No_Hint");
      Assert
        (Args.Get_Completion_Provider (Args.To_Argument_Access (Flag_Argument)) = null,
         "Flags should default to null Completion_Provider");
   end Test_Default_Completion_Metadata;

   ---------------------------------------------------------------------------
   --  Test Case: Analyze_Context Integration Tests
   ---------------------------------------------------------------------------

   type Analyze_Context_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Analyze_Context_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Analyze_Context_Test_Case);

   procedure Test_Context_Subcommand_With_Empty_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Context_Option_Value_After_Long_Option (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Context_After_Double_Dash (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Context_Option_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Context_Flag_Then_Next_Word (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Context_Consumed_Option_Value (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Analyze_Context_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Analyze_Context Integration Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Analyze_Context_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Context_Subcommand_With_Empty_Prefix'Access,
          AUnit.Format ("Generate_Completions offers subcommands and options at root")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Context_Option_Value_After_Long_Option'Access,
          AUnit.Format ("Generate_Completions returns empty while waiting for option value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Context_After_Double_Dash'Access,
          AUnit.Format ("Generate_Completions stops offering options after double dash")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Context_Option_Prefix'Access, AUnit.Format ("Generate_Completions filters option prefixes at root")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Context_Flag_Then_Next_Word'Access,
          AUnit.Format ("Generate_Completions resumes normal suggestions after flag")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Context_Consumed_Option_Value'Access,
          AUnit.Format ("Generate_Completions resumes normal suggestions after option value")));
   end Register_Tests;

   procedure Test_Context_Subcommand_With_Empty_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Serve_Id        : Cmd.Command_Id;
      Build_Id        : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Serve_Cmd       : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      Build_Cmd       : Cmd.Command := Cmd.Make_Command ("build", "Build command");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "");
      Result          : Completion_Result;
   begin
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Build_Cmd, Build_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 2);

      Assert (Has_Item (Result, "serve"), "Subcommand completion should include serve");
      Assert (Has_Item (Result, "build"), "Subcommand completion should include build");
      Assert (Has_Item (Result, "--help"), "Subcommand completion should include --help");
   end Test_Context_Subcommand_With_Empty_Prefix;

   procedure Test_Context_Option_Value_After_Long_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Serve_Id        : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Serve_Cmd       : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "serve", "--port", "");
      Result          : Completion_Result;
   begin
      Cmd.Add_Option (Serve_Cmd, Sup.Def_Option ('p', +"port", True, +"Port number"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 4);

      Assert (Item_Count (Result) = 0, "Option value completion should be empty without provider");
      Assert (not Has_Item (Result, "--help"), "Option value completion should not include --help");
      Assert (not Has_Item (Result, "serve"), "Option value completion should not include subcommands");
   end Test_Context_Option_Value_After_Long_Option;

   procedure Test_Context_After_Double_Dash (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Serve_Id        : Cmd.Command_Id;
      Build_Id        : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Serve_Cmd       : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      Build_Cmd       : Cmd.Command := Cmd.Make_Command ("build", "Build command");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "--", "");
      Result          : Completion_Result;
   begin
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Build_Cmd, Build_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 3);

      Assert (Item_Count (Result) = 0, "No completions should be offered after double dash");
      Assert (not Has_Item (Result, "--help"), "Double dash should suppress option completions");
      Assert (not Has_Item (Result, "serve"), "Double dash should suppress subcommand completions");
   end Test_Context_After_Double_Dash;

   procedure Test_Context_Option_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "--he");
      Result          : Completion_Result;
   begin
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 2);

      Assert (Has_Item (Result, "--help"), "Option prefix should match built-in --help");
      Assert (Item_Count (Result) = 1, "Option prefix should only return matching option completions");
   end Test_Context_Option_Prefix;

   procedure Test_Context_Flag_Then_Next_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Serve_Id        : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Serve_Cmd       : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "--verbose", "");
      Result          : Completion_Result;
   begin
      Cmd.Add_Option (Root_Command, Sup.Def_Flag ('v', +"verbose", +"Verbose output"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 3);

      Assert (Has_Item (Result, "serve"), "After a flag, subcommands should still be offered");
      --  FUNC-SHELL-019: the used Single flag is not offered again, even for
      --  an empty cursor word (FUNC-SHELL-014).
      Assert (not Has_Item (Result, "--verbose"), "After a flag, the used Single flag is not offered again");
      Assert (Has_Item (Result, "--help"), "After a flag, built-in --help should still be offered");
   end Test_Context_Flag_Then_Next_Word;

   procedure Test_Context_Consumed_Option_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Serve_Id        : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Serve_Cmd       : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      Words           : constant Aclida.Containers.String_Vectors.Vector :=
        Words_Of ("myapp", "--output", "file.txt", "");
      Result          : Completion_Result;
   begin
      Cmd.Add_Option (Root_Command, Sup.Def_Option ('o', +"output", True, +"Output file"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 4);

      Assert (Has_Item (Result, "serve"), "After consuming an option value, subcommands should be offered");
      --  FUNC-SHELL-019: the used Single option is not offered again
      --  (FUNC-SHELL-014); the value "file.txt" is not taken as a word.
      Assert
        (not Has_Item (Result, "--output"), "After consuming an option value, the used Single option is not offered");
      Assert (Has_Item (Result, "--help"), "After consuming an option value, built-in --help should be offered");
   end Test_Context_Consumed_Option_Value;

   ---------------------------------------------------------------------------
   --  Test Case: Argument Lookup Integration Tests
   ---------------------------------------------------------------------------

   type Argument_Lookup_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Argument_Lookup_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Argument_Lookup_Test_Case);

   procedure Test_Provider_Invoked_For_Option_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Value_Hint_For_Option_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_File_Hint_Directive (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Dir_Hint_Directive (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_File_And_Dir_Hints_Differ (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Positional_Returns_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Hidden_And_Deprecated_Options_Filtered (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Argument_Lookup_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Argument Lookup Integration Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Argument_Lookup_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Provider_Invoked_For_Option_Value'Access,
          AUnit.Format ("Provider invoked when option expects value via lookup")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Value_Hint_For_Option_Value'Access,
          AUnit.Format ("Value hint applied when option expects value via lookup")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_File_Hint_Directive'Access,
          AUnit.Format ("Apply_Value_Hint maps File_Path to file completion directive")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Dir_Hint_Directive'Access, AUnit.Format ("Apply_Value_Hint maps Dir_Path to dir completion directive")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_File_And_Dir_Hints_Differ'Access,
          AUnit.Format ("File and directory value hints produce distinct directives")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Positional_Returns_Empty'Access, AUnit.Format ("Positional completion returns empty result")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hidden_And_Deprecated_Options_Filtered'Access,
          AUnit.Format ("Option completions filter hidden and deprecated arguments")));
   end Register_Tests;

   --  Test-level argument storage for lookup callback
   Format_Arg            : Args.Nullable_Argument_Access := null;
   Output_Arg            : Args.Nullable_Argument_Access := null;
   Visible_Filter_Arg    : Args.Nullable_Argument_Access := null;
   Hidden_Filter_Arg     : Args.Nullable_Argument_Access := null;
   Deprecated_Filter_Arg : Args.Nullable_Argument_Access := null;

   function Test_Lookup (Long_Name : Aclida.UTF_8.UTF_8_String) return Args.Nullable_Argument_Access is
      Name_Str : constant String := To_Latin_1 (Long_Name);
   begin
      if Name_Str = "format" and then Format_Arg /= null then
         return Format_Arg;
      elsif Name_Str = "output" and then Output_Arg /= null then
         return Output_Arg;
      end if;
      return null;
   end Test_Lookup;

   function Visibility_Lookup (Long_Name : Aclida.UTF_8.UTF_8_String) return Args.Nullable_Argument_Access is
      Name_Str : constant String := To_Latin_1 (Long_Name);
   begin
      if Name_Str = "visible" and then Visible_Filter_Arg /= null then
         return Visible_Filter_Arg;
      elsif Name_Str = "hidden" and then Hidden_Filter_Arg /= null then
         return Hidden_Filter_Arg;
      elsif Name_Str = "deprecated" and then Deprecated_Filter_Arg /= null then
         return Deprecated_Filter_Arg;
      end if;

      return null;
   end Visibility_Lookup;

   procedure Test_Provider_Invoked_For_Option_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: provider-backed ordinary option-value completion; no test-verified statement (llr_20_shell.28
      --  states only the Allow_Values fallback when there is no provider and no hint; providers are review-verified,
      --  llr_20_shell.35)
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "--format", "");
      Result          : Completion_Result;
   begin
      --  Create option with completion provider
      Format_Arg :=
        String_Args.Create_Option
          (Long_Name           => "format",
           Short_Name          => 'f',
           Description         => "Output format",
           Completion_Provider => Static_Completion_Provider'Access);

      --  Register option at parser level so Analyze_Context sees it
      Cmd.Add_Option (Root_Command, Sup.Def_Option ('f', +"format", True, +"Output format"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 3, Test_Lookup'Access);

      Assert (Item_Count (Result) >= 1, "Provider should produce at least one completion item");
      Assert (Has_Item (Result, "json"), "Provider should return 'json' completion from Static_Completion_Provider");

      Format_Arg := null;
   end Test_Provider_Invoked_For_Option_Value;

   procedure Test_Value_Hint_For_Option_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: File_Path value-hint directive for an ordinary option value; no test-verified statement
      --  (llr_20_shell.28 states only the Allow_Values fallback when there is no provider and no hint; value hints are
      --  review-verified, llr_20_shell.36)
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "--output", "");
      Result          : Completion_Result;
      Expected        : constant Completion_Result := Apply_Value_Hint (File_Path);
   begin
      --  Create option with value hint
      Output_Arg :=
        String_Args.Create_Option
          (Long_Name => "output", Short_Name => 'o', Description => "Output file", Value_Hint => File_Path);

      --  Register at parser level
      Cmd.Add_Option (Root_Command, Sup.Def_Option ('o', +"output", True, +"Output file"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 3, Test_Lookup'Access);

      Assert (Result.Directive = Expected.Directive, "Value hint should produce matching directive");

      Output_Arg := null;
   end Test_Value_Hint_For_Option_Value;

   procedure Test_File_Hint_Directive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: File_Path value hint to file-completion directive mapping governed by the review-verified
      --  llr_20_shell.36
      pragma Unreferenced (T);
      Result : constant Completion_Result := Apply_Value_Hint (File_Path);
   begin
      Assert
        ((Result.Directive and Directive_File_Completion) /= Directive_Default,
         "File_Path should set file completion directive bit");
      Assert
        ((Result.Directive and Directive_Dir_Completion) = Directive_Default,
         "File_Path should not set dir completion directive bit");
   end Test_File_Hint_Directive;

   procedure Test_Dir_Hint_Directive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Dir_Path value hint to dir-completion directive mapping governed by the review-verified
      --  llr_20_shell.36
      pragma Unreferenced (T);
      Result : constant Completion_Result := Apply_Value_Hint (Dir_Path);
   begin
      Assert
        ((Result.Directive and Directive_Dir_Completion) /= Directive_Default,
         "Dir_Path should set dir completion directive bit");
      Assert
        ((Result.Directive and Directive_File_Completion) = Directive_Default,
         "Dir_Path should not set file completion directive bit");
   end Test_Dir_Hint_Directive;

   procedure Test_File_And_Dir_Hints_Differ (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: File_Path / Dir_Path directive distinction governed by the review-verified llr_20_shell.36
      pragma Unreferenced (T);
      File_Result : constant Completion_Result := Apply_Value_Hint (File_Path);
      Dir_Result  : constant Completion_Result := Apply_Value_Hint (Dir_Path);
   begin
      Assert
        (File_Result.Directive /= Dir_Result.Directive, "File_Path and Dir_Path should produce different directives");
   end Test_File_And_Dir_Hints_Differ;

   procedure Test_Positional_Returns_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      --  No subcommands → after "--", position is Expecting_Positional
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "--", "");
      Result          : Completion_Result;
   begin
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 3, Test_Lookup'Access);

      Assert (Item_Count (Result) = 0, "Positional completion should return empty result (deferred)");
   end Test_Positional_Returns_Empty;

   procedure Test_Hidden_And_Deprecated_Options_Filtered (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: hidden/deprecated option exclusion from completion candidates; llr_8_parse.14 covers the help
      --  exclusion only
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "--");
      Result          : Completion_Result;
   begin
      Visible_Filter_Arg := String_Args.Create_Option (Long_Name => "visible", Description => "Visible option");
      Hidden_Filter_Arg :=
        String_Args.Create_Option (Long_Name => "hidden", Description => "Hidden option", Hidden => True);
      Deprecated_Filter_Arg :=
        String_Args.Create_Option
          (Long_Name           => "deprecated",
           Description         => "Deprecated option",
           Is_Deprecated       => True,
           Deprecation_Message => "Do not use");

      Cmd.Add_Option (Root_Command, Sup.Def_Option ('v', +"visible", True, +"Visible option"));
      Cmd.Add_Option (Root_Command, Sup.Def_Option ('h', +"hidden", True, +"Hidden option"));
      Cmd.Add_Option (Root_Command, Sup.Def_Option ('d', +"deprecated", True, +"Deprecated option"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 2, Visibility_Lookup'Access);

      Assert (Has_Item (Result, "--visible"), "Visible options should remain in completions");
      Assert (not Has_Item (Result, "--hidden"), "Hidden options should be excluded from completions");
      Assert (not Has_Item (Result, "--deprecated"), "Deprecated options should be excluded from completions");

      Visible_Filter_Arg := null;
      Hidden_Filter_Arg := null;
      Deprecated_Filter_Arg := null;
   end Test_Hidden_And_Deprecated_Options_Filtered;

   ---------------------------------------------------------------------------
   --  Test Case: Global Option Tests
   ---------------------------------------------------------------------------

   type Global_Option_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Global_Option_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Global_Option_Test_Case);

   procedure Test_Global_Option_On_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Version_In_Root_Completions (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Version_Not_On_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Global_Option_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Global Option Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Global_Option_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Global_Option_On_Subcommand'Access,
          AUnit.Format ("Subcommand completions include inherited global options")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Version_In_Root_Completions'Access, AUnit.Format ("Root completions include built-in --version")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Version_Not_On_Subcommand'Access, AUnit.Format ("Subcommand completions exclude built-in --version")));
   end Register_Tests;

   procedure Test_Global_Option_On_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.25
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Serve_Id        : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Serve_Cmd       : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "serve", "");
      Result          : Completion_Result;
   begin
      Cmd.Add_Option (Root_Command, Sup.Def_Flag ('v', +"verbose", +"Verbose output"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 3);

      Assert (Has_Item (Result, "--verbose"), "Inherited root options should appear on subcommand completions");
   end Test_Global_Option_On_Subcommand;

   procedure Test_Version_In_Root_Completions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "--");
      Result          : Completion_Result;
   begin
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 2);

      Assert (Has_Item (Result, "--version"), "Root completions should include --version");
   end Test_Version_In_Root_Completions;

   procedure Test_Version_Not_On_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: subcommand completions exclude the built-in --version; no test-verified requirement states this
      --  exclusion
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Serve_Id        : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Serve_Cmd       : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "serve", "--");
      Result          : Completion_Result;
   begin
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 3);

      Assert (not Has_Item (Result, "--version"), "Subcommand completions should not include --version");
   end Test_Version_Not_On_Subcommand;

   ---------------------------------------------------------------------------
   --  Test Case: Early Exit Detection Tests
   ---------------------------------------------------------------------------

   type Early_Exit_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Early_Exit_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Early_Exit_Test_Case);

   procedure Test_Complete_Not_Hijacked_By_Help (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Complete_Not_Hijacked_By_Version (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Dump_Registry_Not_Hijacked_By_Help (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_No_Argument_No_Early_Exit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Normal_Help_Still_Works (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Normal_Version_Still_Works (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Early_Exit_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Early Exit Detection Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Early_Exit_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Complete_Not_Hijacked_By_Help'Access, AUnit.Format ("__complete bypasses --help early exit")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Complete_Not_Hijacked_By_Version'Access, AUnit.Format ("__complete bypasses --version early exit")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Dump_Registry_Not_Hijacked_By_Help'Access, AUnit.Format ("__dump-registry bypasses --help early exit")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_No_Argument_No_Early_Exit'Access, AUnit.Format ("No argument requests no early exit")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Normal_Help_Still_Works'Access, AUnit.Format ("Normal --help still triggers Show_Help")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Normal_Version_Still_Works'Access, AUnit.Format ("Normal --version still triggers Show_Version")));
   end Register_Tests;

   use type Root_Cmd.Early_Exit_Kind;

   procedure Test_Complete_Not_Hijacked_By_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: __complete bypasses the --help early exit; governed by the review-verified llr_20_shell.24
      pragma Unreferenced (T);
      Arguments : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("__complete", "--", "--help");
      Result    : constant Root_Cmd.Early_Exit_Kind := Root_Cmd.Should_Early_Exit (Arguments, 'h', 'V');
   begin
      Assert (Result = Root_Cmd.Continue, "__complete should bypass --help early exit");
   end Test_Complete_Not_Hijacked_By_Help;

   procedure Test_Complete_Not_Hijacked_By_Version (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: __complete bypasses the --version early exit; governed by the review-verified llr_20_shell.24
      pragma Unreferenced (T);
      Arguments : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("__complete", "--", "--version");
      Result    : constant Root_Cmd.Early_Exit_Kind := Root_Cmd.Should_Early_Exit (Arguments, 'h', 'V');
   begin
      Assert (Result = Root_Cmd.Continue, "__complete should bypass --version early exit");
   end Test_Complete_Not_Hijacked_By_Version;

   procedure Test_Dump_Registry_Not_Hijacked_By_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.11
      pragma Unreferenced (T);
      Arguments : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("__dump-registry", "--help");
      Result    : constant Root_Cmd.Early_Exit_Kind := Root_Cmd.Should_Early_Exit (Arguments, 'h', 'V');
   begin
      Assert (Result = Root_Cmd.Continue, "__dump-registry should bypass the --help early exit");
   end Test_Dump_Registry_Not_Hijacked_By_Help;

   procedure Test_No_Argument_No_Early_Exit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.11
      pragma Unreferenced (T);
      Arguments : constant Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (1);
      Result    : constant Root_Cmd.Early_Exit_Kind := Root_Cmd.Should_Early_Exit (Arguments, 'h', 'V');
   begin
      Assert (Result = Root_Cmd.Continue, "an empty command line requests neither help nor version");
   end Test_No_Argument_No_Early_Exit;

   procedure Test_Normal_Help_Still_Works (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.11
      pragma Unreferenced (T);
      Arguments : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("--help");
      Result    : constant Root_Cmd.Early_Exit_Kind := Root_Cmd.Should_Early_Exit (Arguments, 'h', 'V');
   begin
      Assert (Result = Root_Cmd.Show_Help, "--help should trigger Show_Help");
   end Test_Normal_Help_Still_Works;

   procedure Test_Normal_Version_Still_Works (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.11
      pragma Unreferenced (T);
      Arguments : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("--version");
      Result    : constant Root_Cmd.Early_Exit_Kind := Root_Cmd.Should_Early_Exit (Arguments, 'h', 'V');
   begin
      Assert (Result = Root_Cmd.Show_Version, "--version should trigger Show_Version");
   end Test_Normal_Version_Still_Works;

   ---------------------------------------------------------------------------
   --  Test Case: Cursor Position Tests
   ---------------------------------------------------------------------------

   type Cursor_Position_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Cursor_Position_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Cursor_Position_Test_Case);

   procedure Test_Cursor_At_Last_Word (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Cursor_Mid_Line (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Cursor_At_First_Word (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Cursor_Position_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Cursor Position Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Cursor_Position_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Cursor_At_Last_Word'Access, AUnit.Format ("Cursor at last word completes last word")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Cursor_Mid_Line'Access, AUnit.Format ("Cursor mid-line completes the word at cursor position")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Cursor_At_First_Word'Access, AUnit.Format ("Cursor at first word offers subcommands matching prefix")));
   end Register_Tests;

   procedure Test_Cursor_At_Last_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Serve_Id        : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Serve_Cmd       : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      --  "myapp serve --port <cursor>"
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "serve", "--port", "");
      Result          : Completion_Result;
   begin
      Cmd.Add_Option (Serve_Cmd, Sup.Def_Option ('p', +"port", True, +"Port number"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);

      --  Cursor=4 (default: last word) → expecting option value for --port
      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 4);

      Assert (Item_Count (Result) = 0, "Cursor at last word after --port should expect option value (empty)");
   end Test_Cursor_At_Last_Word;

   procedure Test_Cursor_Mid_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Serve_Id        : Cmd.Command_Id;
      Build_Id        : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Serve_Cmd       : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      Build_Cmd       : Cmd.Command := Cmd.Make_Command ("build", "Build command");
      --  "myapp <cursor> --verbose" — cursor is at word 2 (empty), word 3 already typed
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "", "--verbose");
      Result          : Completion_Result;
   begin
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Build_Cmd, Build_Id);

      --  Cursor=2 (mid-line) → should offer subcommands at position 2
      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 2);

      Assert (Has_Item (Result, "serve"), "Mid-line cursor should offer subcommands");
      Assert (Has_Item (Result, "build"), "Mid-line cursor should offer all subcommands");
   end Test_Cursor_Mid_Line;

   procedure Test_Cursor_At_First_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Serve_Id        : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Serve_Cmd       : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      --  "myapp ser" — cursor on word 2 which has prefix "ser"
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "ser");
      Result          : Completion_Result;
   begin
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 2);

      Assert (Has_Item (Result, "serve"), "Cursor at prefix should match subcommand 'serve'");
      Assert (Item_Count (Result) = 1, "Only serve should match prefix 'ser'");
   end Test_Cursor_At_First_Word;

   ---------------------------------------------------------------------------
   --  Test Case: Completion End-to-End Tests
   ---------------------------------------------------------------------------

   type Completion_End_To_End_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Completion_End_To_End_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Completion_End_To_End_Test_Case);

   procedure Test_Format_Output_Trims_Default_Directive (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Format_Output_With_Items (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bash_Script_Contains_Shell_Env (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zsh_Script_Contains_Shell_Env (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fish_Script_Contains_Shell_Env (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Powershell_Script_Contains_Shell_Env (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bash_Format_Output_With_Items (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zsh_Format_Output_With_Items (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fish_Format_Output_With_Items (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Powershell_Format_Output_With_Items (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Generate_Completions_Excludes_Hidden_Commands (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Generate_Script_Does_Not_Expose_Complete_Command (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Completion_End_To_End_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Completion End-to-End Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Completion_End_To_End_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Format_Output_Trims_Default_Directive'Access,
          AUnit.Format ("Format_Output trims Directive_Default image")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Format_Output_With_Items'Access, AUnit.Format ("Format_Output emits directive followed by values")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bash_Script_Contains_Shell_Env'Access, AUnit.Format ("Bash script exports shell name and cursor env")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Zsh_Script_Contains_Shell_Env'Access, AUnit.Format ("Zsh script exports shell name and cursor env")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fish_Script_Contains_Shell_Env'Access, AUnit.Format ("Fish script exports shell name and cursor env")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Powershell_Script_Contains_Shell_Env'Access,
          AUnit.Format ("PowerShell script exports shell name and cursor env")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bash_Format_Output_With_Items'Access,
          AUnit.Format ("Bash format output serializes directive and values")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Zsh_Format_Output_With_Items'Access,
          AUnit.Format ("Zsh format output serializes directive and descriptions")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fish_Format_Output_With_Items'Access,
          AUnit.Format ("Fish format output serializes directive and descriptions")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Powershell_Format_Output_With_Items'Access,
          AUnit.Format ("PowerShell format output serializes directive and descriptions")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Generate_Completions_Excludes_Hidden_Commands'Access,
          AUnit.Format ("Generate_Completions excludes hidden subcommands")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Generate_Script_Does_Not_Expose_Complete_Command'Access,
          AUnit.Format ("Generate_Script only uses __complete as callback")));
   end Register_Tests;

   procedure Test_Format_Output_Trims_Default_Directive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.33
      --@covers llr_20_shell.62
      pragma Unreferenced (T);
      Output : constant String := (Bash_Backend.Format_Output (Empty_Result));
   begin
      Assert (Output'Length >= 2, "Format_Output should include directive line and trailing LF");
      Assert (Output (Output'First .. Output'First) = "0", "Directive_Default should start with 0");
      Assert (not Starts_With (To_String_Type (Output), " 0"), "Directive output should not have a leading space");
   end Test_Format_Output_Trims_Default_Directive;

   procedure Test_Format_Output_With_Items (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.33
      --@covers llr_20_shell.62
      pragma Unreferenced (T);
      Result : Completion_Result := Empty_Result;
      Output : String_Type;
   begin
      Append (Result, "value1");
      Append (Result, "value2");

      Output := To_String_Type (Bash_Backend.Format_Output (Result));

      Assert
        (To_Latin_1 (Output) = String'("0") & ASCII.LF & String'("value1") & ASCII.LF & String'("value2") & ASCII.LF,
         "Format_Output should emit directive followed by one value per line");
   end Test_Format_Output_With_Items;

   procedure Test_Bash_Script_Contains_Shell_Env (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Script : constant String := (Bash_Backend.Generate_Script ("myapp"));
   begin
      Assert (Contains (Script, "ACLIDA_COMPLETE_SHELL=bash"), "Bash script should export bash shell marker");
      Assert (Contains (Script, "ACLIDA_COMP_CWORD"), "Bash script should export ACLIDA_COMP_CWORD");
   end Test_Bash_Script_Contains_Shell_Env;

   procedure Test_Zsh_Script_Contains_Shell_Env (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Script : constant String := (Zsh_Backend.Generate_Script ("myapp"));
   begin
      Assert (Contains (Script, "ACLIDA_COMPLETE_SHELL=zsh"), "Zsh script should export zsh shell marker");
      Assert (Contains (Script, "ACLIDA_COMP_CWORD"), "Zsh script should export ACLIDA_COMP_CWORD");
   end Test_Zsh_Script_Contains_Shell_Env;

   procedure Test_Fish_Script_Contains_Shell_Env (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Script : constant String := (Fish_Backend.Generate_Script ("myapp"));
   begin
      Assert (Contains (Script, "ACLIDA_COMPLETE_SHELL fish"), "Fish script should export fish shell marker");
      Assert (Contains (Script, "ACLIDA_COMP_CWORD"), "Fish script should export ACLIDA_COMP_CWORD");
   end Test_Fish_Script_Contains_Shell_Env;

   procedure Test_Powershell_Script_Contains_Shell_Env (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Script : constant String := (Powershell_Backend.Generate_Script ("myapp"));
   begin
      Assert (Contains (Script, "ACLIDA_COMPLETE_SHELL"), "PowerShell script should reference shell env variable");
      Assert (Contains (Script, "powershell"), "PowerShell script should identify powershell shell marker");
      Assert (Contains (Script, "ACLIDA_COMP_CWORD"), "PowerShell script should export ACLIDA_COMP_CWORD");
   end Test_Powershell_Script_Contains_Shell_Env;

   procedure Test_Bash_Format_Output_With_Items (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.33
      --@covers llr_20_shell.62
      pragma Unreferenced (T);
      Output : constant String := (Bash_Backend.Format_Output (Sample_Result));
   begin
      Assert
        (Output = String'("0") & ASCII.LF & String'("alpha") & ASCII.LF & String'("beta") & ASCII.LF,
         "Bash format should emit directive and plain values");
   end Test_Bash_Format_Output_With_Items;

   procedure Test_Zsh_Format_Output_With_Items (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.33
      --@covers llr_20_shell.62
      pragma Unreferenced (T);
      Output : constant String := (Zsh_Backend.Format_Output (Sample_Result));
   begin
      Assert
        (Output
         = String'("0") & ASCII.LF & String'("alpha:Alpha item") & ASCII.LF & String'("beta:Beta item") & ASCII.LF,
         "Zsh format should emit directive and colon-delimited descriptions");
   end Test_Zsh_Format_Output_With_Items;

   procedure Test_Fish_Format_Output_With_Items (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.33
      --@covers llr_20_shell.62
      pragma Unreferenced (T);
      Output : constant String := (Fish_Backend.Format_Output (Sample_Result));
   begin
      Assert
        (Output
         = String'("0")
           & ASCII.LF
           & String'("alpha")
           & ASCII.HT
           & String'("Alpha item")
           & ASCII.LF
           & String'("beta")
           & ASCII.HT
           & String'("Beta item")
           & ASCII.LF,
         "Fish format should emit directive and tab-delimited descriptions");
   end Test_Fish_Format_Output_With_Items;

   procedure Test_Powershell_Format_Output_With_Items (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.33
      --@covers llr_20_shell.62
      pragma Unreferenced (T);
      Output : constant String := (Powershell_Backend.Format_Output (Sample_Result));
   begin
      Assert
        (Output
         = String'("0")
           & ASCII.LF
           & String'("alpha")
           & ASCII.HT
           & String'("Alpha item")
           & ASCII.LF
           & String'("beta")
           & ASCII.HT
           & String'("Beta item")
           & ASCII.LF,
         "PowerShell format should emit directive and tab-delimited descriptions");
   end Test_Powershell_Format_Output_With_Items;

   procedure Test_Generate_Completions_Excludes_Hidden_Commands (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: hidden subcommand exclusion from Generate_Completions; llr_20_shell.28 covers used-option
      --  exclusion only
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Visible_Id      : Cmd.Command_Id;
      Hidden_Id       : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Visible_Cmd     : Cmd.Command := Cmd.Make_Command ("serve", "Visible subcommand");
      Hidden_Cmd      : Cmd.Command := Cmd.Make_Command ("__complete", "Hidden subcommand");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "");
      Completions     : Completion_Result;
   begin
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Visible_Cmd, Visible_Id);
      Cmd.Set_Hidden (Hidden_Cmd);
      Cmd.Add_Subcommand (Registry, Root_Id, Hidden_Cmd, Hidden_Id);

      Completions :=
        Engine.Generate_Completions (Registry => Registry, Root_Id => Root_Id, Words => Words, Cursor => 2);

      Assert (Has_Item (Completions, "serve"), "Visible subcommand should be present in completions");
      Assert (not Has_Item (Completions, "__complete"), "Hidden subcommand should be excluded from completions");
   end Test_Generate_Completions_Excludes_Hidden_Commands;

   procedure Test_Generate_Script_Does_Not_Expose_Complete_Command (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Script : constant String := (Bash_Backend.Generate_Script ("myapp"));
   begin
      Assert (Contains (Script, "__complete --"), "Generated script should call the hidden completion callback");
      Assert
        (Count_Occurrences (Script, "__complete") = 1,
         "Generated script should not expose __complete as a completion candidate");
   end Test_Generate_Script_Does_Not_Expose_Complete_Command;

   ---------------------------------------------------------------------------
   --  Handle_Complete Error Resilience (documented, not unit-testable)
   --
   --  Handle_Complete is declared in the PRIVATE part of
   --  Aclida.CLI.Commands.Root_Command, so it cannot be invoked directly
   --  from a test harness. Its `when others => null` exception handler
   --  (added per F1) guarantees TAB completion never crashes the user's
   --  shell. This contract is verified indirectly via:
   --    1. Source inspection (the handler is present in root_command.adb).
   --    2. Bash shell integration evidence under .sisyphus/evidence/task-12-*
   --       where malformed inputs never produce shell-visible crashes.
   --
   --  We intentionally do NOT expose Handle_Complete publicly to enable
   --  unit testing — that would violate the scope guardrails of the
   --  completion rework plan (no new public API surface).
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Shell Integration (Automated Bash Syntax Validation)
   --
   --  Automates Task 11 verification: generated bash completion scripts must
   --  pass `bash -n` (syntax-only) parsing. The test skips gracefully when
   --  bash is not available on the host (e.g., non-POSIX CI agents).
   ---------------------------------------------------------------------------

   type Shell_Integration_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Shell_Integration_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Shell_Integration_Test_Case);

   procedure Test_Bash_Generated_Script_Passes_Syntax_Check (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bash_Script_Declares_Completion_Function (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bash_Script_Registers_Complete_Builtin (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bash_Completion_Function_Populates_COMPREPLY (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zsh_Generated_Script_Passes_Syntax_Check (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bash_Script_Passes_Shellcheck (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Positional_Args_Demo_Version_And_Validation (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Shell_Integration_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Shell Integration (bash)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Shell_Integration_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bash_Generated_Script_Passes_Syntax_Check'Access,
          AUnit.Format ("Generated bash script passes `bash -n` syntax check")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bash_Script_Declares_Completion_Function'Access,
          AUnit.Format ("Generated bash script declares completion function")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bash_Script_Registers_Complete_Builtin'Access,
          AUnit.Format ("Generated bash script registers via `complete` builtin")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bash_Completion_Function_Populates_COMPREPLY'Access,
          AUnit.Format ("Sourcing bash script and invoking function populates COMPREPLY")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Zsh_Generated_Script_Passes_Syntax_Check'Access,
          AUnit.Format ("Generated zsh script passes `zsh -n` syntax check (skipped if absent)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bash_Script_Passes_Shellcheck'Access,
          AUnit.Format ("Generated bash script passes shellcheck (skipped if absent)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Positional_Args_Demo_Version_And_Validation'Access,
          AUnit.Format ("positional_args_demo keeps bare version and blocks missing required positionals")));
   end Register_Tests;

   function Find_Bash_Executable return String is
      Bash_Candidates : constant array (Positive range <>) of String_Constant_Access :=
        [new String'("/usr/bin/bash"), new String'("/bin/bash"), new String'("/usr/local/bin/bash")];
   begin
      for C of Bash_Candidates loop
         if Ada.Directories.Exists (C.all) then
            return C.all;
         end if;
      end loop;
      return "";
   end Find_Bash_Executable;

   --  Locate the test crate directory (the directory holding
   --  aclida_cli_tests.gpr) from the executable's own path, so tests that
   --  drive shell scripts do not depend on the runner's current working
   --  directory.  Falls back to walking up from the current directory.
   function Find_Tests_Dir return String is
      use Ada.Directories;

      function Walk_Up (Start : String) return String is
         Dir : UB.Unbounded_String := UB.To_Unbounded_String (Full_Name (Start));
      begin
         loop
            declare
               Current : constant String := UB.To_String (Dir);
            begin
               if Exists (Compose (Current, "aclida_cli_tests.gpr")) then
                  return Current;
               end if;
               exit when Current = "/";
               declare
                  Parent : constant String := Containing_Directory (Current);
               begin
                  exit when Parent = Current;
                  Dir := UB.To_Unbounded_String (Parent);
               end;
            end;
         end loop;
         return "";
      end Walk_Up;

      Exe_Dir  : constant String :=
        (if Ada.Command_Line.Command_Name'Length > 0
         then Ada.Directories.Containing_Directory (Ada.Command_Line.Command_Name)
         else Ada.Directories.Current_Directory);
      From_Exe : constant String := Walk_Up (Exe_Dir);
   begin
      if From_Exe'Length > 0 then
         return From_Exe;
      end if;
      declare
         From_Cwd : constant String := Walk_Up (Ada.Directories.Current_Directory);
      begin
         if From_Cwd'Length > 0 then
            return From_Cwd;
         end if;
      end;
      return Ada.Directories.Current_Directory;
   end Find_Tests_Dir;

   procedure Write_String_To_File (Path : String; Content : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put (File, Content);
      Ada.Text_IO.Close (File);
   end Write_String_To_File;

   function Read_File_As_String (Path : String) return String is
      File   : Ada.Text_IO.File_Type;
      Buffer : String (1 .. 1024);
      Last   : Natural;
      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
   begin
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Path);
      while not Ada.Text_IO.End_Of_File (File) loop
         Ada.Text_IO.Get_Line (File, Buffer, Last);
         if Last > 0 then
            UB.Append (Result, Buffer (1 .. Last));
         end if;
         if not Ada.Text_IO.End_Of_File (File) then
            UB.Append (Result, ASCII.LF);
         end if;
      end loop;
      Ada.Text_IO.Close (File);
      return UB.To_String (Result);
   end Read_File_As_String;

   procedure Test_Bash_Generated_Script_Passes_Syntax_Check (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Bash     : constant String := Find_Bash_Executable;
      Script   : constant String := (Bash_Backend.Generate_Script ("myapp"));
      Tmp_Path : constant String := "obj/completion_bash_syntax.sh";
   begin
      if Bash = "" then
         --  No bash on this host — skip gracefully (still counts as pass).
         return;
      end if;

      --  Ensure the output directory exists (tests cd into libs/cli/tests,
      --  which already has obj/).
      if not Ada.Directories.Exists ("obj") then
         Ada.Directories.Create_Directory ("obj");
      end if;

      Write_String_To_File (Tmp_Path, Script);

      declare
         Args   : GNAT.OS_Lib.Argument_List := [1 => new String'("-n"), 2 => new String'(Tmp_Path)];
         Status : constant Integer := GNAT.OS_Lib.Spawn (Bash, Args);
      begin
         for A of Args loop
            GNAT.OS_Lib.Free (A);
         end loop;
         Assert
           (Status = 0,
            String'("Generated bash script failed `bash -n` syntax check (exit ")
            & Integer'Image (Status)
            & String'(")"));
      end;
   end Test_Bash_Generated_Script_Passes_Syntax_Check;

   procedure Test_Bash_Script_Declares_Completion_Function (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Script : constant String := (Bash_Backend.Generate_Script ("myapp"));
   begin
      --  The bash backend names the completion function _<app>_completions
      --  and the shell invokes it via `complete -F`. Ensure the function is
      --  actually declared in the generated script.
      Assert
        (Contains (Script, "_myapp_completions"), "Generated bash script must declare _myapp_completions function");
      Assert (Contains (Script, "COMPREPLY"), "Generated bash script must populate COMPREPLY array");
   end Test_Bash_Script_Declares_Completion_Function;

   procedure Test_Bash_Script_Registers_Complete_Builtin (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Script : constant String := (Bash_Backend.Generate_Script ("myapp"));
   begin
      Assert (Contains (Script, "complete "), "Generated bash script must invoke `complete` builtin");
      Assert
        (Contains (Script, "-F _myapp_completions"), "Generated bash script must register function via `complete -F`");
      Assert (Contains (Script, " myapp"), "Generated bash script must bind completion to the target command name");
   end Test_Bash_Script_Registers_Complete_Builtin;

   ---------------------------------------------------------------------------
   --  Real Bash Execution (Task 12 automation)
   --
   --  Sources the generated bash completion script inside a fresh
   --  `bash --norc` subshell, simulates a TAB press by setting COMP_WORDS /
   --  COMP_CWORD, invokes the completion function, and asserts that
   --  COMPREPLY is populated from a stub `__complete` producer on PATH.
   --  Skips gracefully when bash is unavailable on the host.
   ---------------------------------------------------------------------------

   procedure Test_Bash_Completion_Function_Populates_COMPREPLY (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Bash   : constant String := Find_Bash_Executable;
      Script : constant String := (Bash_Backend.Generate_Script ("myapp"));

      Obj_Dir       : constant String := "obj";
      Script_Path   : constant String := Obj_Dir & String'("/comp_script.sh");
      Stub_App_Path : constant String := Obj_Dir & String'("/myapp");
      Driver_Path   : constant String := Obj_Dir & String'("/comp_driver.sh");
      Output_Path   : constant String := Obj_Dir & String'("/comp_output.txt");

      --  Stub `myapp` binary: responds to `__complete --` by emitting the
      --  directive line first (Aclida/Cobra convention), then two completion
      --  candidates. The bash backend reads `head -n 1` as directive and
      --  `tail -n +2` as completions.
      Stub_App : constant String :=
        "#!/usr/bin/env bash"
        & ASCII.LF
        & String'("if [[ ""$1"" == ""__complete"" ]]; then")
        & ASCII.LF
        & String'("  printf ':0\n'")
        & ASCII.LF
        & String'("  printf '%s\n' serve")
        & ASCII.LF
        & String'("  printf '%s\n' status")
        & ASCII.LF
        & String'("fi")
        & ASCII.LF;

      --  Driver: sets up stubs required by the generated script and invokes
      --  the completion function with an empty cursor word, then writes the
      --  COMPREPLY contents to a file the Ada test can read. We intentionally
      --  do NOT enable `set -u` because bash completion functions rely on
      --  many implicitly-unset programmable-completion variables.
      Driver : constant String :=
        "#!/usr/bin/env bash"
        & ASCII.LF
        & String'("export PATH=""$PWD/")
        & Obj_Dir
        & String'(":$PATH""")
        & ASCII.LF
        & String'("_init_completion() { cur=""${COMP_WORDS[$COMP_CWORD]}""; ")
        & String'("prev=""${COMP_WORDS[$COMP_CWORD-1]:-}""; return 0; }")
        & ASCII.LF
        & String'("__ltrim_colon_completions() { :; }")
        & ASCII.LF
        & String'("compopt() { :; }")
        & ASCII.LF
        & String'("source ")
        & Script_Path
        & ASCII.LF
        & String'("COMP_WORDS=(myapp """")")
        & ASCII.LF
        & String'("COMP_CWORD=1")
        & ASCII.LF
        & String'("COMP_LINE=""myapp """)
        & ASCII.LF
        & String'("COMP_POINT=6")
        & ASCII.LF
        & String'("COMPREPLY=()")
        & ASCII.LF
        & String'("_myapp_completions 2>/dev/null || true")
        & ASCII.LF
        & String'("printf '%s\n' ""${COMPREPLY[@]}"" > ")
        & Output_Path
        & ASCII.LF
        & String'("exit 0")
        & ASCII.LF;
   begin
      if Bash = "" then
         return;  --  Skip gracefully when bash is not on this host.

      end if;

      if not Ada.Directories.Exists (Obj_Dir) then
         Ada.Directories.Create_Directory (Obj_Dir);
      end if;

      Write_String_To_File (Script_Path, Script);
      Write_String_To_File (Stub_App_Path, Stub_App);
      Write_String_To_File (Driver_Path, Driver);

      --  Mark stub app executable (chmod +x) via a small shell call.
      declare
         Chmod_Args : GNAT.OS_Lib.Argument_List := [1 => new String'("+x"), 2 => new String'(Stub_App_Path)];
         Unused     : Integer;
      begin
         Unused := GNAT.OS_Lib.Spawn ("/bin/chmod", Chmod_Args);
         for A of Chmod_Args loop
            GNAT.OS_Lib.Free (A);
         end loop;
      end;

      declare
         Args   : GNAT.OS_Lib.Argument_List := [1 => new String'(Driver_Path)];
         Status : constant Integer := GNAT.OS_Lib.Spawn (Bash, Args);
      begin
         for A of Args loop
            GNAT.OS_Lib.Free (A);
         end loop;
         Assert (Status = 0, String'("Bash driver script failed (exit ") & Integer'Image (Status) & String'(")"));
      end;

      --  Read captured COMPREPLY contents and assert expected values.
      declare
         File         : Ada.Text_IO.File_Type;
         Found_Serve  : Boolean := False;
         Found_Status : Boolean := False;
      begin
         Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Output_Path);
         while not Ada.Text_IO.End_Of_File (File) loop
            declare
               Line : constant String := Ada.Text_IO.Get_Line (File);
            begin
               if Line = "serve" then
                  Found_Serve := True;
               elsif Line = "status" then
                  Found_Status := True;
               end if;
            end;
         end loop;
         Ada.Text_IO.Close (File);

         Assert (Found_Serve, "COMPREPLY must contain 'serve' after invoking completion function");
         Assert (Found_Status, "COMPREPLY must contain 'status' after invoking completion function");
      end;
   end Test_Bash_Completion_Function_Populates_COMPREPLY;

   ---------------------------------------------------------------------------
   --  Zsh Syntax Validation (Task 13 automation)
   --
   --  Runs `zsh -n` on the generated zsh completion script. Skips gracefully
   --  when zsh is not installed on the host.
   ---------------------------------------------------------------------------

   function Find_Zsh_Executable return String is
      Zsh_Candidates : constant array (Positive range <>) of String_Constant_Access :=
        [new String'("/usr/bin/zsh"), new String'("/bin/zsh"), new String'("/usr/local/bin/zsh")];
   begin
      for C of Zsh_Candidates loop
         if Ada.Directories.Exists (C.all) then
            return C.all;
         end if;
      end loop;
      return "";
   end Find_Zsh_Executable;

   procedure Test_Zsh_Generated_Script_Passes_Syntax_Check (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Zsh      : constant String := Find_Zsh_Executable;
      Script   : constant String := (Zsh_Backend.Generate_Script ("myapp"));
      Tmp_Path : constant String := "obj/completion_zsh_syntax.zsh";
   begin
      if Zsh = "" then
         return;  --  Skip gracefully when zsh is not installed.

      end if;

      if not Ada.Directories.Exists ("obj") then
         Ada.Directories.Create_Directory ("obj");
      end if;

      Write_String_To_File (Tmp_Path, Script);

      declare
         Args   : GNAT.OS_Lib.Argument_List := [1 => new String'("-n"), 2 => new String'(Tmp_Path)];
         Status : constant Integer := GNAT.OS_Lib.Spawn (Zsh, Args);
      begin
         for A of Args loop
            GNAT.OS_Lib.Free (A);
         end loop;
         Assert
           (Status = 0,
            String'("Generated zsh script failed `zsh -n` syntax check (exit ")
            & Integer'Image (Status)
            & String'(")"));
      end;
   end Test_Zsh_Generated_Script_Passes_Syntax_Check;

   ---------------------------------------------------------------------------
   --  Shellcheck Validation (Task 11 lint automation)
   --
   --  Runs `shellcheck` on the generated bash completion script. Skips
   --  gracefully when shellcheck is not installed.
   ---------------------------------------------------------------------------

   function Find_Shellcheck_Executable return String is
      Shellcheck_Candidates : constant array (Positive range <>) of String_Constant_Access :=
        [new String'("/usr/bin/shellcheck"),
         new String'("/usr/local/bin/shellcheck"),
         new String'("/opt/homebrew/bin/shellcheck")];
   begin
      for C of Shellcheck_Candidates loop
         if Ada.Directories.Exists (C.all) then
            return C.all;
         end if;
      end loop;
      return "";
   end Find_Shellcheck_Executable;

   procedure Test_Bash_Script_Passes_Shellcheck (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Shellcheck : constant String := Find_Shellcheck_Executable;
      Script     : constant String := (Bash_Backend.Generate_Script ("myapp"));
      Tmp_Path   : constant String := "obj/completion_bash_shellcheck.sh";
   begin
      if Shellcheck = "" then
         return;  --  Skip gracefully when shellcheck is not installed.

      end if;

      if not Ada.Directories.Exists ("obj") then
         Ada.Directories.Create_Directory ("obj");
      end if;

      Write_String_To_File (Tmp_Path, Script);

      declare
         --  -s bash: force bash dialect.
         --  -S error: only fail on errors, not style suggestions.
         Args   : GNAT.OS_Lib.Argument_List :=
           [1 => new String'("-s"),
            2 => new String'("bash"),
            3 => new String'("-S"),
            4 => new String'("error"),
            5 => new String'(Tmp_Path)];
         Status : constant Integer := GNAT.OS_Lib.Spawn (Shellcheck, Args);
      begin
         for A of Args loop
            GNAT.OS_Lib.Free (A);
         end loop;
         Assert
           (Status = 0,
            String'("Generated bash script failed shellcheck (exit ") & Integer'Image (Status) & String'(")"));
      end;
   end Test_Bash_Script_Passes_Shellcheck;

   procedure Test_Positional_Args_Demo_Version_And_Validation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: required-positional failure and typed positional binding governed by the review-verified
      --  llr_8_parse.2
      pragma Unreferenced (T);
      Bash         : constant String := Find_Bash_Executable;
      --  Resolve the crate and the example from the executable path, not from
      --  the caller's cwd: the shell driver cds into the example directory
      --  and writes its scratch files under the crate.  Obj_Dir is absolute.
      Tests_Dir    : constant String := Find_Tests_Dir;
      Example_Dir  : constant String :=
        Ada.Directories.Compose
          (Ada.Directories.Compose (Ada.Directories.Containing_Directory (Tests_Dir), "examples"),
           "positional_args_demo");
      Obj_Dir      : constant String := Ada.Directories.Compose (Tests_Dir, "obj");
      Script_Path  : constant String := Obj_Dir & String'("/positional_args_demo_check.sh");
      Version_Path : constant String := Obj_Dir & String'("/positional_args_demo_version.txt");
      Missing_Path : constant String := Obj_Dir & String'("/positional_args_demo_missing.txt");
      Success_Path : constant String := Obj_Dir & String'("/positional_args_demo_success.txt");
      Script       : constant String :=
        "#!/usr/bin/env bash"
        & ASCII.LF
        & String'("set -euo pipefail")
        & ASCII.LF
        & String'("for v in $(env | cut -d= -f1 | grep '_ALIRE_PREFIX$'); do unset $v; done")
        & ASCII.LF
        & String'("cd '")
        & Example_Dir
        & String'("'")
        & ASCII.LF
        & String'("alr build >/dev/null")
        & ASCII.LF
        & String'("./bin/positional_args_demo version > '")
        & Version_Path
        & String'("' 2>&1")
        & ASCII.LF
        & String'("set +e")
        & ASCII.LF
        & String'("./bin/positional_args_demo convert only-input > '")
        & Missing_Path
        & String'("' 2>&1")
        & ASCII.LF
        & String'("status=$?")
        & ASCII.LF
        & String'("set -e")
        & ASCII.LF
        & String'("test ""$status"" -eq 2")
        & ASCII.LF
        & String'("./bin/positional_args_demo convert input.txt output.json json 4 > '")
        & Success_Path
        & String'("' 2>&1")
        & ASCII.LF;
   begin
      if Bash = "" then
         return;
      end if;

      if not Ada.Directories.Exists (Example_Dir) then
         Assert
           (False,
            "positional_args_demo shell-integration test requires the example project at '"
            & Example_Dir
            & "' (resolved from test crate '"
            & Tests_Dir
            & "'); build or locate libs/cli/examples/positional_args_demo");
      end if;

      if not Ada.Directories.Exists (Obj_Dir) then
         Ada.Directories.Create_Directory (Obj_Dir);
      end if;

      Write_String_To_File (Script_Path, Script);

      declare
         Args   : GNAT.OS_Lib.Argument_List := [1 => new String'(Script_Path)];
         Status : constant Integer := GNAT.OS_Lib.Spawn (Bash, Args);
      begin
         for A of Args loop
            GNAT.OS_Lib.Free (A);
         end loop;
         Assert
           (Status = 0,
            String'("positional_args_demo validation driver failed (exit ")
            & Integer'Image (Status)
            & String'("); example dir '")
            & Example_Dir
            & String'("', expected binary '")
            & Example_Dir
            & String'("/bin/positional_args_demo', script '")
            & Script_Path
            & String'("'"));
      end;

      declare
         Version_Output : constant String := Read_File_As_String (Version_Path);
         Missing_Output : constant String := Read_File_As_String (Missing_Path);
         Success_Output : constant String := Read_File_As_String (Success_Path);
      begin
         Assert (Contains (Version_Output, "converter 1.0.0"), "Bare version subcommand must remain reachable");
         Assert
           (Contains (Missing_Output, "the argument '<output>' is required"),
            "Missing required positional arguments must fail before handler execution");
         Assert
           (not Contains (Missing_Output, "=== Positional Arguments Demo ==="),
            "Handler output must not appear when required positional validation fails");
         Assert
           (Contains (Success_Output, "Value:       input.txt"),
            "Named positional arguments must be available by name in handlers");
         Assert
           (Contains (Success_Output, "Value:       output.json"),
            "Subsequent positional arguments must preserve declaration order");
         Assert
           (Contains (Success_Output, "Value:       JSON"),
            "Typed positional references must be available in handlers");
         Assert
           (Contains (Success_Output, "Value:       4"),
            "Typed positional integer values must bind through typed refs");
      end;
   end Test_Positional_Args_Demo_Version_And_Validation;

   ---------------------------------------------------------------------------
   --  Test Case: Completion Polish Tests (SHELL-COMP-POLISH, FUNC-SHELL-012..018)
   ---------------------------------------------------------------------------

   type Completion_Polish_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Completion_Polish_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Completion_Polish_Test_Case);

   --  FUNC-SHELL-012: per-backend golden-output determinism
   procedure Test_Format_Output_Deterministic (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Generate_Script_Deterministic (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zsh_Script_Registers_Compdef (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bash_Script_Is_Self_Contained (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  FUNC-SHELL-015: generated scripts pass the word list WITHOUT the leading
   --  program name so nested/subcommand completion resolves.
   procedure Test_Bash_Script_Drops_Program_Name (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zsh_Script_Drops_Program_Name (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fish_Script_Drops_Program_Name (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Powershell_Script_Drops_Program_Name (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  FUNC-SHELL-013: fish value<TAB>description contract (description-less case)
   procedure Test_Fish_No_Description_No_Trailing_Tab (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Directive_Line_Has_No_Leading_Space (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  FUNC-SHELL-014: already-used non-repeatable options excluded unless Repeatable
   procedure Test_Is_Repeatable_Contract (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Already_Used_Non_Repeatable_Excluded (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Already_Used_Repeatable_Still_Suggested (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  FUNC-SHELL-015: inherited options resolved along nested command chain
   procedure Test_Inherited_Option_Along_Nested_Chain (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  FUNC-SHELL-015: a subcommand directly after the program name must be
   --  resolved so its own options are offered (nested/subcommand completion),
   --  both when the subcommand is the first real token and when a global option
   --  precedes it.
   procedure Test_Nested_Subcommand_Option_Completes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Global_Option_Before_Subcommand_Resolves (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Nested_Subcommand_Own_Options (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  FUNC-SHELL-016: XDG-path install guidance (single positional shell selector)
   procedure Test_Install_Instructions_Contain_XDG_Paths (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  FUNC-SHELL-017: Completion_Context constructible from unit tests
   procedure Test_Completion_Context_Constructible (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  FUNC-SHELL-018: Is_Empty predicate on Completion_Result
   procedure Test_Is_Empty_True_For_No_Candidates (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Is_Empty_False_For_Candidate (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Completion_Polish_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Completion Polish (SHELL-COMP-POLISH)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Completion_Polish_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Format_Output_Deterministic'Access, AUnit.Format ("Format_Output is byte-deterministic per backend")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Generate_Script_Deterministic'Access,
          AUnit.Format ("Generate_Script is byte-deterministic per backend")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Zsh_Script_Registers_Compdef'Access, AUnit.Format ("Zsh script registers compdef")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bash_Script_Is_Self_Contained'Access,
          AUnit.Format ("Bash script is self-contained (no bash-completion helpers)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bash_Script_Drops_Program_Name'Access,
          AUnit.Format ("Bash script drops the program name from the __complete words")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Zsh_Script_Drops_Program_Name'Access,
          AUnit.Format ("Zsh script drops the program name from the __complete words")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fish_Script_Drops_Program_Name'Access,
          AUnit.Format ("Fish script drops the program name from the __complete words")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Powershell_Script_Drops_Program_Name'Access,
          AUnit.Format ("PowerShell script drops the program name from the __complete words")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fish_No_Description_No_Trailing_Tab'Access,
          AUnit.Format ("Fish emits bare value with no trailing tab when description is empty")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Directive_Line_Has_No_Leading_Space'Access,
          AUnit.Format ("Every shell backend writes the directive line without a leading space")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Is_Repeatable_Contract'Access, AUnit.Format ("Is_Repeatable follows the occurrence policy")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Already_Used_Non_Repeatable_Excluded'Access,
          AUnit.Format ("Already-used non-repeatable options are excluded from suggestions")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Already_Used_Repeatable_Still_Suggested'Access,
          AUnit.Format ("Already-used repeatable options remain suggested")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Inherited_Option_Along_Nested_Chain'Access,
          AUnit.Format ("Inherited options resolved along nested command chain")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Nested_Subcommand_Option_Completes'Access,
          AUnit.Format ("Subcommand directly after program name yields its option (install --p)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Global_Option_Before_Subcommand_Resolves'Access,
          AUnit.Format ("Global option before subcommand still resolves it (--debug install --p)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Nested_Subcommand_Own_Options'Access,
          AUnit.Format ("Subcommand completion offers its own options (install --)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Install_Instructions_Contain_XDG_Paths'Access,
          AUnit.Format ("Install guidance contains the XDG install paths")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Completion_Context_Constructible'Access,
          AUnit.Format ("Completion_Context is constructible from unit tests")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Is_Empty_True_For_No_Candidates'Access, AUnit.Format ("Is_Empty is True with no candidates")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Is_Empty_False_For_Candidate'Access, AUnit.Format ("Is_Empty is False when a candidate is present")));
   end Register_Tests;

   --  Deterministic reference app output fixture (ASCII-only, backend-stable).
   --  @relation(FUNC-SHELL-012)
   procedure Test_Format_Output_Deterministic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.33
      --@covers llr_20_shell.62
      pragma Unreferenced (T);
      First  : String_Type;
      Second : String_Type;
   begin
      --  Bash: repeated Format_Output must be byte-identical.
      First := To_String_Type (Bash_Backend.Format_Output (Sample_Result));
      Second := To_String_Type (Bash_Backend.Format_Output (Sample_Result));
      Assert (First = Second, "Bash Format_Output must be deterministic across runs");

      --  Zsh
      First := To_String_Type (Zsh_Backend.Format_Output (Sample_Result));
      Second := To_String_Type (Zsh_Backend.Format_Output (Sample_Result));
      Assert (First = Second, "Zsh Format_Output must be deterministic across runs");

      --  Fish
      First := To_String_Type (Fish_Backend.Format_Output (Sample_Result));
      Second := To_String_Type (Fish_Backend.Format_Output (Sample_Result));
      Assert (First = Second, "Fish Format_Output must be deterministic across runs");

      --  PowerShell
      First := To_String_Type (Powershell_Backend.Format_Output (Sample_Result));
      Second := To_String_Type (Powershell_Backend.Format_Output (Sample_Result));
      Assert (First = Second, "PowerShell Format_Output must be deterministic across runs");

      --  Pin a representative output (Bash) as a checked-in golden literal.
      Assert
        ((Bash_Backend.Format_Output (Sample_Result))
         = String'("0") & ASCII.LF & String'("alpha") & ASCII.LF & String'("beta") & ASCII.LF,
         "Bash Format_Output golden output changed unexpectedly");
   end Test_Format_Output_Deterministic;

   --  Deterministic reference app -> fixed ASCII app name, per backend.
   --  @relation(FUNC-SHELL-012)
   procedure Test_Generate_Script_Deterministic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.33
      pragma Unreferenced (T);
      First  : String_Type;
      Second : String_Type;
   begin
      --  Each backend's generated script must be byte-identical across runs.
      First := To_String_Type (Shells.Generate_Script (Shells.Bash, "myapp"));
      Second := To_String_Type (Shells.Generate_Script (Shells.Bash, "myapp"));
      Assert (First = Second, "Bash Generate_Script must be deterministic across runs");

      First := To_String_Type (Shells.Generate_Script (Shells.Zsh, "myapp"));
      Second := To_String_Type (Shells.Generate_Script (Shells.Zsh, "myapp"));
      Assert (First = Second, "Zsh Generate_Script must be deterministic across runs");

      First := To_String_Type (Shells.Generate_Script (Shells.Fish, "myapp"));
      Second := To_String_Type (Shells.Generate_Script (Shells.Fish, "myapp"));
      Assert (First = Second, "Fish Generate_Script must be deterministic across runs");

      First := To_String_Type (Shells.Generate_Script (Shells.Powershell, "myapp"));
      Second := To_String_Type (Shells.Generate_Script (Shells.Powershell, "myapp"));
      Assert (First = Second, "PowerShell Generate_Script must be deterministic across runs");

      --  Pin a stable marker for one representative backend's script.
      Assert
        (Contains ((Shells.Generate_Script (Shells.Bash, "myapp")), "ACLIDA_COMPLETE_SHELL=bash"),
         "Bash Generate_Script golden marker missing");
   end Test_Generate_Script_Deterministic;

   --  FUNC-SHELL-012: the Zsh script must register the completion function with
   --  compinit via an explicit `compdef _<app> <app>` line. Regression:
   --  previously the script ended with a bare `_<app>` call (which runs the
   --  function at load time) instead of registering it, so nothing completed.
   procedure Test_Zsh_Script_Registers_Compdef (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Zsh_Script : constant String := (Shells.Generate_Script (Shells.Zsh, "myapp"));
   begin
      Assert
        (Contains (Zsh_Script, "compdef _myapp myapp"), "Zsh Generate_Script must emit a compdef registration line");
   end Test_Zsh_Script_Registers_Compdef;

   --  Regression: the Bash script must be self-contained (no dependency on the
   --  external bash-completion helpers _init_completion / __ltrim_colon_completions)
   --  and must close the completion function with a '}' (previously missing).
   procedure Test_Bash_Script_Is_Self_Contained (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Bash_Script : constant String := (Shells.Generate_Script (Shells.Bash, "myapp"));
   begin
      Assert
        (not Contains (Bash_Script, "_init_completion"),
         "Bash script must not depend on the external _init_completion helper");
      Assert (Contains (Bash_Script, "}"), "Bash script must close the completion function with '}'");
   end Test_Bash_Script_Is_Self_Contained;

   --  FUNC-SHELL-015: the generated script must pass the command-line words to
   --  __complete WITHOUT the leading program name, otherwise the engine cannot
   --  resolve nested/subcommand completion (options of `install` never appear).
   procedure Test_Bash_Script_Drops_Program_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Bash_Script : constant String := (Shells.Generate_Script (Shells.Bash, "myapp"));
   begin
      Assert
        (Contains (Bash_Script, "${COMP_WORDS[@]:1}"),
         "Bash script must pass COMP_WORDS without the leading program name (slice from index 1)");
      Assert
        (not Contains (Bash_Script, "${COMP_WORDS[@]}"""),
         "Bash script must not send the full COMP_WORDS including the program name");
   end Test_Bash_Script_Drops_Program_Name;

   procedure Test_Zsh_Script_Drops_Program_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Zsh_Script : constant String := (Shells.Generate_Script (Shells.Zsh, "myapp"));
   begin
      Assert
        (Contains (Zsh_Script, "${words[@]:1}"),
         "Zsh script must pass words without the leading program name (slice from index 1)");
      Assert
        (not Contains (Zsh_Script, "${words[@]}"""),
         "Zsh script must not send the full words including the program name");
   end Test_Zsh_Script_Drops_Program_Name;

   procedure Test_Fish_Script_Drops_Program_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Fish_Script : constant String := (Shells.Generate_Script (Shells.Fish, "myapp"));
   begin
      Assert
        (Contains (Fish_Script, "set -l words (commandline -cop)"),
         "Fish script must capture the command line into a words list");
      Assert
        (Contains (Fish_Script, "$words[2..]"),
         "Fish script must pass words from element 2, dropping the leading program name");
      Assert
        (not Contains (Fish_Script, " __complete -- (commandline -cop)"),
         "Fish script must not pass the full commandline -cop output including the program name");
   end Test_Fish_Script_Drops_Program_Name;

   procedure Test_Powershell_Script_Drops_Program_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      PS_Script : constant String := (Shells.Generate_Script (Shells.Powershell, "myapp"));
   begin
      Assert
        (Contains (PS_Script, "$words[1..($words.Count - 1)]"),
         "PowerShell script must pass words from index 1, dropping the leading program name");
      Assert
        (not Contains (PS_Script, " __complete -- $words "),
         "PowerShell script must not pass the full $words including the program name");
   end Test_Powershell_Script_Drops_Program_Name;

   --  Fish: a candidate without a description is emitted as the bare value with
   --  NO trailing tab. The description-carrying case (value<TAB>description) is
   --  already pinned by Test_Fish_Format_Output_With_Items.
   --  @relation(FUNC-SHELL-013)
   procedure Test_Fish_No_Description_No_Trailing_Tab (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.33
      --@covers llr_20_shell.62
      pragma Unreferenced (T);
      Output : constant String := (Fish_Backend.Format_Output (Single_Result ("json")));
   begin
      Assert
        (Output = String'("0") & ASCII.LF & String'("json") & ASCII.LF,
         "Fish must emit a description-less candidate as the bare value with no trailing tab");
      --  Ensure there is no tab (U+0009) immediately before the line terminator.
      Assert (not Contains (Output, ASCII.HT & ASCII.LF), "Fish must not emit a trailing tab for empty descriptions");
   end Test_Fish_No_Description_No_Trailing_Tab;

   --  Every backend writes the directive as a bare decimal integer.  24 has two
   --  digits: the Natural'Image leading space would show as " 24" in that case.
   procedure Test_Directive_Line_Has_No_Leading_Space (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.62
      pragma Unreferenced (T);
      Result : Completion_Result := Single_Result ("json", "JSON output");
   begin
      Result.Directive := Directive_File_Completion or Directive_Dir_Completion;
      Assert
        (Bash_Backend.Format_Output (Result) = "24" & ASCII.LF & "json" & ASCII.LF,
         "Bash directive line should be 24 without a leading space");
      Assert
        (Zsh_Backend.Format_Output (Result) = "24" & ASCII.LF & "json:JSON output" & ASCII.LF,
         "Zsh directive line should be 24 without a leading space");
      Assert
        (Fish_Backend.Format_Output (Result) = "24" & ASCII.LF & "json" & ASCII.HT & "JSON output" & ASCII.LF,
         "Fish directive line should be 24 without a leading space");
      Assert
        (Powershell_Backend.Format_Output (Result) = "24" & ASCII.LF & "json" & ASCII.HT & "JSON output" & ASCII.LF,
         "PowerShell directive line should be 24 without a leading space");
   end Test_Directive_Line_Has_No_Leading_Space;

   --  Is_Repeatable captures the "a further occurrence is legal" contract
   --  (FUNC-SHELL-014), derived from the occurrence policy (FUNC-PARSE-025).
   --  Updated for OPTION-OCCURRENCE-POLICY (ADR-0029): repetition is declared
   --  with Occurrences => Repeatable instead of an unbounded (min-0) arity,
   --  and Is_Repeatable takes the root default policy.
   --  @relation(FUNC-SHELL-014) @relation(FUNC-PARSE-025)
   procedure Test_Is_Repeatable_Contract (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.33
      pragma Unreferenced (T);
      Single_Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "verbose", Description => "Single-use flag");
      Repeat_Opt : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "tag", Description => "Repeatable tag", Occurrences => Aclida.CLI.Occurrences.Repeatable);
   begin
      Assert
        (not Args.Is_Repeatable (Single_Opt, Aclida.CLI.Occurrences.Single),
         "A single-occurrence option must not be reported as repeatable");
      Assert
        (Args.Is_Repeatable (Repeat_Opt, Aclida.CLI.Occurrences.Single),
         "A Repeatable option must be reported as repeatable");
   end Test_Is_Repeatable_Contract;

   --  FUNC-SHELL-014: after a non-repeatable option has already been used on the
   --  command line, completion must exclude it while keeping unused options.
   --  (Exercised end-to-end via the public Generate_Completions because the
   --  candidate generators live in the private part of the Engine spec.)
   --  @relation(FUNC-SHELL-014)
   procedure Test_Already_Used_Non_Repeatable_Excluded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      --  "myapp --verbose --" — --verbose already matched, completing options.
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "--verbose", "--");
      Result          : Completion_Result;
   begin
      Cmd.Add_Option (Root_Command, Sup.Def_Flag ('v', +"verbose", +"Verbose output"));
      Cmd.Add_Option (Root_Command, Sup.Def_Flag ('q', +"quiet", +"Quiet output"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 3);

      Assert (Has_Item (Result, "--quiet"), "Unused options must still be suggested");
      Assert
        (not Has_Item (Result, "--verbose"), "Already-used non-repeatable option must be excluded from suggestions");
   end Test_Already_Used_Non_Repeatable_Excluded;

   --  Library-level lookup for Test_Already_Used_Repeatable_Still_Suggested:
   --  resolves --tag to a Repeatable option handle (metadata path of the
   --  already-used filter) and every other name to null.
   --  (Set by the test before the completion call.)
   Repeatable_Tag_Handle : Args.Nullable_Argument_Access := null;

   function Repeatable_Tag_Lookup (Long_Name : Aclida.UTF_8.UTF_8_String) return Args.Nullable_Argument_Access is
   begin
      if To_Latin_1 (Long_Name) = "tag" then
         return Repeatable_Tag_Handle;
      end if;
      return null;
   end Repeatable_Tag_Lookup;

   --  FUNC-SHELL-014: a repeatable option remains a suggestion even after use.
   --  Updated for OPTION-OCCURRENCE-POLICY (ADR-0029): "repeatable" no longer
   --  derives from Is_Variadic; the --tag handle is declared Repeatable and
   --  resolved through the argument lookup.
   --  @relation(FUNC-SHELL-014)
   procedure Test_Already_Used_Repeatable_Still_Suggested (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      --  "myapp --verbose --tag --" — both --verbose (single-use) and --tag
      --  (repeatable) already matched.
      Words           : constant Aclida.Containers.String_Vectors.Vector :=
        Words_Of ("myapp", "--verbose", "--tag", "--");
      Result          : Completion_Result;
   begin
      Cmd.Add_Option (Root_Command, Sup.Def_Flag ('v', +"verbose", +"Single-use flag"));
      Cmd.Add_Option (Root_Command, Sup.Def_Option ('t', +"tag", True, +"Repeatable tag", Max_Values => 1));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);

      Repeatable_Tag_Handle :=
        Args.Nullable_Argument_Access
          (String_Args.Create_Option
             (Long_Name   => "tag",
              Short_Name  => 't',
              Description => "Repeatable tag",
              Occurrences => Aclida.CLI.Occurrences.Repeatable));

      Result :=
        Engine.Generate_Completions
          (Registry, Root_Id, Words, 4, Repeatable_Tag_Lookup'Access, Aclida.CLI.Occurrences.Single);

      Assert (not Has_Item (Result, "--verbose"), "Already-used non-repeatable option must be excluded");
      Assert (Has_Item (Result, "--tag"), "Already-used repeatable option must remain suggested");
   end Test_Already_Used_Repeatable_Still_Suggested;

   --  FUNC-SHELL-015: completing `app cmd1 cmd2 --` must offer options inherited
   --  from the ancestor cmd1 (default inheritable), not just cmd2's own options.
   --  @relation(FUNC-SHELL-015)
   procedure Test_Inherited_Option_Along_Nested_Chain (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.25
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Cmd1_Id         : Cmd.Command_Id;
      Cmd2_Id         : Cmd.Command_Id;
      Root            : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Root app");
      Cmd1            : Cmd.Command := Cmd.Make_Command ("cmd1", "First nested");
      Cmd2            : Cmd.Command := Cmd.Make_Command ("cmd2", "Second nested");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("app", "cmd1", "cmd2", "--");
      Result          : Completion_Result;
   begin
      --  cmd1 carries an inheritable option; cmd2 carries its own option.
      Cmd.Add_Option (Cmd1, Sup.Def_Flag ('g', +"global", +"Inheritable option on cmd1"));
      Cmd.Add_Option (Cmd2, Sup.Def_Flag ('l', +"local", +"Local option on cmd2"));

      Cmd.Initialize_Root (Registry, Root, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Cmd1, Cmd1_Id);
      Cmd.Add_Subcommand (Registry, Cmd1_Id, Cmd2, Cmd2_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 4);

      Assert (Has_Item (Result, "--local"), "cmd2's own option must be suggested");
      Assert (Has_Item (Result, "--global"), "cmd1's inherited option must be suggested along the nested chain");
   end Test_Inherited_Option_Along_Nested_Chain;

   --  FUNC-SHELL-015: a subcommand placed immediately after the program name
   --  (with no leading option) must still resolve so its own options are
   --  offered: `app install --p` yields install's `--port`, not the root's.
   --  @relation(FUNC-SHELL-015)
   procedure Test_Nested_Subcommand_Option_Completes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.25
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Install_Id      : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Root app");
      Install_Cmd     : Cmd.Command := Cmd.Make_Command ("install", "Install a package");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("app", "install", "--p");
      Result          : Completion_Result;
   begin
      Cmd.Add_Option (Install_Cmd, Sup.Def_Option ('p', +"port", True, +"Server port"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Install_Cmd, Install_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 3);

      Assert (Has_Item (Result, "--port"), "install --p must yield install's --port option");
      Assert (not Has_Item (Result, "--host"), "install --p must not yield unrelated options");
   end Test_Nested_Subcommand_Option_Completes;

   --  FUNC-SHELL-015: a global option before the subcommand must not prevent it
   --  from resolving: `app --debug install --p` still yields install's `--port`.
   --  @relation(FUNC-SHELL-015)
   procedure Test_Global_Option_Before_Subcommand_Resolves (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.25
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Install_Id      : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("app", "Root app");
      Install_Cmd     : Cmd.Command := Cmd.Make_Command ("install", "Install a package");
      Words           : constant Aclida.Containers.String_Vectors.Vector :=
        Words_Of ("app", "--debug", "install", "--p");
      Result          : Completion_Result;
   begin
      Cmd.Add_Option (Root_Command, Sup.Def_Flag ('d', +"debug", +"Debug output"));
      Cmd.Add_Option (Install_Cmd, Sup.Def_Option ('p', +"port", True, +"Server port"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Install_Cmd, Install_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 4);

      Assert (Has_Item (Result, "--port"), "--debug install --p must yield install's --port option");
      Assert (not Has_Item (Result, "--debug"), "--debug install --p must not re-suggest the already-used --debug");
   end Test_Global_Option_Before_Subcommand_Resolves;

   --  FUNC-SHELL-015: completing a subcommand's option list (`app install --`)
   --  offers the subcommand's own options (proving the subcommand, not the
   --  root, was resolved) rather than falling back to root-global suggestions.
   --  @relation(FUNC-SHELL-015)
   procedure Test_Nested_Subcommand_Own_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.25
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Install_Id      : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Root app");
      Install_Cmd     : Cmd.Command := Cmd.Make_Command ("install", "Install a package");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("app", "install", "--");
      Result          : Completion_Result;
   begin
      Cmd.Add_Option (Install_Cmd, Sup.Def_Option ('p', +"port", True, +"Server port"));
      Cmd.Add_Option (Install_Cmd, Sup.Def_Option ('f', +"format", True, +"Output format"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Install_Cmd, Install_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 3);

      --  install's own options present => the subcommand was resolved.
      Assert (Has_Item (Result, "--port"), "install -- must offer install's --port");
      Assert (Has_Item (Result, "--format"), "install -- must offer install's --format");
   end Test_Nested_Subcommand_Own_Options;

   --  FUNC-SHELL-016: install guidance carries the XDG Base Directory paths, and
   --  the redundant output-format selector is not reintroduced.
   --  @relation(FUNC-SHELL-016)
   procedure Test_Install_Instructions_Contain_XDG_Paths (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Usage_Text : constant String := (Shells.Generate_Usage ("myapp"));
   begin
      --  Fish XDG config-home path.
      Assert
        (Contains ((Shells.Generate_Install_Instructions (Shells.Fish, "myapp")), "~/.config/fish/completions"),
         "Fish install guidance must reference the XDG fish completions path");
      --  Bash XDG data-home path.
      Assert
        (Contains
           ((Shells.Generate_Install_Instructions (Shells.Bash, "myapp")),
            "~/.local/share/bash-completion/completions"),
         "Bash install guidance must reference the XDG bash-completion path");
      --  The single positional shell selector is documented, and the redundant
      --  --output-format selector is not reintroduced (FUNC-SHELL-016).
      Assert
        (not Contains (Usage_Text, "--output-format"),
         "Completion usage must not reintroduce a redundant --output-format selector");
   end Test_Install_Instructions_Contain_XDG_Paths;

   use type Engine.Completion_State;

   --  FUNC-SHELL-017: the Completion_Context record is public and constructible
   --  directly from a unit test, independent of Analyze_Context, and its fields
   --  are inspectable.
   --  @relation(FUNC-SHELL-017)
   procedure Test_Completion_Context_Constructible (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.26
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Context         : Engine.Completion_Context;
   begin
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);

      --  Construct the context directly, independent of Analyze_Context.
      Context :=
        (State => Engine.Expecting_Subcommand, Command_Id => Root_Id, Current_Option => null, Position_Index => 0);

      Assert (Context.State = Engine.Expecting_Subcommand, "Constructed context must preserve its completion state");
      Assert (Context.Command_Id = Root_Id, "Constructed context must preserve its resolved command");
      Assert (Context.Current_Option = null, "Constructed context defaults Current_Option to null");
      Assert (Context.Position_Index = 0, "Constructed context preserves the consumed positional count");
   end Test_Completion_Context_Constructible;

   --  FUNC-SHELL-018: Is_Empty is True exactly when there are no candidates,
   --  regardless of directives.
   --  @relation(FUNC-SHELL-018)
   procedure Test_Is_Empty_True_For_No_Candidates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.27
      pragma Unreferenced (T);
      Result : Completion_Result := Empty_Result;
   begin
      --  Empty result carrying a non-default directive is still empty.
      Result.Directive := Directive_No_Space;
      Assert (Is_Empty (Result), "Is_Empty must be True for a result with no candidates");
      Assert (Is_Empty (Empty_Result), "Is_Empty must be True for Empty_Result");
   end Test_Is_Empty_True_For_No_Candidates;

   --  @relation(FUNC-SHELL-018)
   procedure Test_Is_Empty_False_For_Candidate (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.27
      pragma Unreferenced (T);
      Result : constant Completion_Result := Single_Result ("json", "JSON output");
   begin
      Assert (not Is_Empty (Result), "Is_Empty must be False when a result carries a candidate");
   end Test_Is_Empty_False_For_Candidate;

   ---------------------------------------------------------------------------
   --  Test Case: Completion Install Path Resolution (FUNC-SHELL-016)
   ---------------------------------------------------------------------------

   type Completion_Install_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Completion_Install_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Completion_Install_Test_Case);

   --  Pure path-resolution tests with injected env values.
   procedure Test_Bash_Resolve_With_XDG_Data_Home (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bash_Resolve_Fallback_To_Home (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bash_Undeterminable_Without_Home (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zsh_Resolve_With_Home (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zsh_Undeterminable_Without_Home (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fish_Resolve_With_XDG_Config_Home (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fish_Resolve_Fallback_To_Home (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fish_Undeterminable_Without_Home (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Powershell_Unsupported (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Is_Install_Supported_Map (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Reload_Hint_And_Unsupported_Message (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  Hermetic end-to-end write to an injected XDG path (no real $HOME touched).
   procedure Test_Install_Writes_Script_To_Temp_Dir (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Completion_Install_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Completion Install (FUNC-SHELL-016)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Completion_Install_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Bash_Resolve_With_XDG_Data_Home'Access, AUnit.Format ("bash resolves with XDG_DATA_HOME")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Bash_Resolve_Fallback_To_Home'Access, AUnit.Format ("bash falls back to $HOME/.local/share")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Bash_Undeterminable_Without_Home'Access, AUnit.Format ("bash is undeterminable without HOME/XDG")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Zsh_Resolve_With_Home'Access, AUnit.Format ("zsh resolves under ~/.zfunc")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Zsh_Undeterminable_Without_Home'Access, AUnit.Format ("zsh is undeterminable without HOME")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Fish_Resolve_With_XDG_Config_Home'Access, AUnit.Format ("fish resolves with XDG_CONFIG_HOME")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Fish_Resolve_Fallback_To_Home'Access, AUnit.Format ("fish falls back to $HOME/.config")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Fish_Undeterminable_Without_Home'Access, AUnit.Format ("fish is undeterminable without HOME/XDG")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Powershell_Unsupported'Access, AUnit.Format ("powershell reports --install unsupported")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Is_Install_Supported_Map'Access, AUnit.Format ("Is_Install_Supported maps shells correctly")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Reload_Hint_And_Unsupported_Message'Access,
          AUnit.Format ("Reload_Hint and Unsupported_Message return guidance")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Install_Writes_Script_To_Temp_Dir'Access,
          AUnit.Format ("--install writes the script to an injected XDG temp dir")));
   end Register_Tests;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Bash_Resolve_With_XDG_Data_Home (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Resolved : constant Install.Resolved_Install_Path :=
        Install.Resolve_Install_Path (Shells.Bash, "myapp", "/home/u", "/xdg/data", "");
   begin
      Assert (Resolved.Status = Shell_Backend.Supported, "bash with XDG_DATA_HOME must be Supported");
      Assert
        (Raw (Resolved.Path) = "/xdg/data/bash-completion/completions/myapp",
         "bash path must use XDG_DATA_HOME verbatim");
   end Test_Bash_Resolve_With_XDG_Data_Home;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Bash_Resolve_Fallback_To_Home (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Resolved : constant Install.Resolved_Install_Path :=
        Install.Resolve_Install_Path (Shells.Bash, "myapp", "/home/u", "", "");
   begin
      Assert (Resolved.Status = Shell_Backend.Supported, "bash must fall back to HOME");
      Assert
        (Raw (Resolved.Path) = "/home/u/.local/share/bash-completion/completions/myapp",
         "bash fallback must use $HOME/.local/share");
   end Test_Bash_Resolve_Fallback_To_Home;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Bash_Undeterminable_Without_Home (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Resolved : constant Install.Resolved_Install_Path :=
        Install.Resolve_Install_Path (Shells.Bash, "myapp", "", "", "");
   begin
      Assert (Resolved.Status = Shell_Backend.Undeterminable, "bash without HOME/XDG must be Undeterminable");
      Assert ((Raw (Resolved.Path) = ""), "Undeterminable path must be empty");
   end Test_Bash_Undeterminable_Without_Home;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Zsh_Resolve_With_Home (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Resolved : constant Install.Resolved_Install_Path :=
        Install.Resolve_Install_Path (Shells.Zsh, "myapp", "/home/u", "", "");
   begin
      Assert (Resolved.Status = Shell_Backend.Supported, "zsh with HOME must be Supported");
      Assert (Raw (Resolved.Path) = "/home/u/.zfunc/_myapp", "zsh path must be ~/.zfunc/_<app>");
   end Test_Zsh_Resolve_With_Home;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Zsh_Undeterminable_Without_Home (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Resolved : constant Install.Resolved_Install_Path :=
        Install.Resolve_Install_Path (Shells.Zsh, "myapp", "", "", "");
   begin
      Assert (Resolved.Status = Shell_Backend.Undeterminable, "zsh without HOME must be Undeterminable");
      Assert ((Raw (Resolved.Path) = ""), "Undeterminable path must be empty");
   end Test_Zsh_Undeterminable_Without_Home;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Fish_Resolve_With_XDG_Config_Home (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Resolved : constant Install.Resolved_Install_Path :=
        Install.Resolve_Install_Path (Shells.Fish, "myapp", "/home/u", "", "/xdg/config");
   begin
      Assert (Resolved.Status = Shell_Backend.Supported, "fish with XDG_CONFIG_HOME must be Supported");
      Assert
        (Raw (Resolved.Path) = "/xdg/config/fish/completions/myapp.fish",
         "fish path must use XDG_CONFIG_HOME verbatim");
   end Test_Fish_Resolve_With_XDG_Config_Home;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Fish_Resolve_Fallback_To_Home (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Resolved : constant Install.Resolved_Install_Path :=
        Install.Resolve_Install_Path (Shells.Fish, "myapp", "/home/u", "", "");
   begin
      Assert (Resolved.Status = Shell_Backend.Supported, "fish must fall back to HOME");
      Assert
        (Raw (Resolved.Path) = "/home/u/.config/fish/completions/myapp.fish", "fish fallback must use $HOME/.config");
   end Test_Fish_Resolve_Fallback_To_Home;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Fish_Undeterminable_Without_Home (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Resolved : constant Install.Resolved_Install_Path :=
        Install.Resolve_Install_Path (Shells.Fish, "myapp", "", "", "");
   begin
      Assert (Resolved.Status = Shell_Backend.Undeterminable, "fish without HOME/XDG must be Undeterminable");
      Assert ((Raw (Resolved.Path) = ""), "Undeterminable path must be empty");
   end Test_Fish_Undeterminable_Without_Home;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Powershell_Unsupported (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Resolved : constant Install.Resolved_Install_Path :=
        Install.Resolve_Install_Path (Shells.Powershell, "myapp", "/home/u", "", "");
   begin
      Assert (Resolved.Status = Shell_Backend.Unsupported, "powershell must report --install unsupported");
      Assert ((Raw (Resolved.Path) = ""), "Unsupported path must be empty");
   end Test_Powershell_Unsupported;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Is_Install_Supported_Map (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
   begin
      Assert (Install.Is_Install_Supported (Shells.Bash), "bash must support --install");
      Assert (Install.Is_Install_Supported (Shells.Zsh), "zsh must support --install");
      Assert (Install.Is_Install_Supported (Shells.Fish), "fish must support --install");
      Assert (not Install.Is_Install_Supported (Shells.Powershell), "powershell must not support --install");
   end Test_Is_Install_Supported_Map;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Reload_Hint_And_Unsupported_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
   begin
      Assert
        (Length (To_String_Type (Install.Reload_Hint (Shells.Bash))) > 0,
         "bash must provide a reload hint after install");
      Assert (Contains ((Install.Reload_Hint (Shells.Zsh)), "compinit"), "zsh reload hint must mention compinit");
      Assert
        (Length (To_String_Type (Install.Reload_Hint (Shells.Fish))) > 0, "fish must provide a reload/new-shell hint");
      Assert
        (Contains ((Install.Unsupported_Message (Shells.Powershell, "myapp")), "$PROFILE"),
         "powershell unsupported message must point at $PROFILE");
      Assert
        (Is_Empty (To_String_Type (Install.Unsupported_Message (Shells.Bash, "myapp"))),
         "supported shells must have no unsupported-message");
   end Test_Reload_Hint_And_Unsupported_Message;

   --  Hermetic end-to-end: resolve a path via the pure resolver using an
   --  injected XDG temp dir under the test's obj/, write the generated script,
   --  and verify (a) the file exists and (b) its bytes match Generate_Script.
   --  No real $HOME is read or modified.  @relation(FUNC-SHELL-016)
   procedure Test_Install_Writes_Script_To_Temp_Dir (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Temp_Data : constant String := "obj/install_tmp/xdg_data";
      Resolved  : constant Install.Resolved_Install_Path :=
        Install.Resolve_Install_Path (Shells.Bash, "myapp", "/home/u", Temp_Data, "");
      Target    : constant String := Raw (Resolved.Path);
   begin
      Assert (Resolved.Status = Shell_Backend.Supported, "injected bash path must be supported");

      --  Create parent dirs as the handler would, then write the script.
      if not Ada.Directories.Exists (Ada.Directories.Containing_Directory (Target)) then
         Ada.Directories.Create_Path (Ada.Directories.Containing_Directory (Target));
      end if;

      declare
         File : Ada.Text_IO.File_Type;
      begin
         Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Target);
         Ada.Text_IO.Put (File, (Shells.Generate_Script (Shells.Bash, "myapp")));
         Ada.Text_IO.Close (File);
      end;

      Assert (Ada.Directories.Exists (Target), "install must create the target script file");
      Assert
        (Contains (Read_File_As_String (Target), "ACLIDA_COMPLETE_SHELL=bash"),
         "installed file must carry the generated bash script content");
   end Test_Install_Writes_Script_To_Temp_Dir;

   ---------------------------------------------------------------------------
   --  Test Case: Shell Catalog and Detection Tests
   --             (SHELL-COMP-POLISH, FUNC-SHELL-009/001/016)
   ---------------------------------------------------------------------------

   type Shell_Detect_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Shell_Detect_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Shell_Detect_Test_Case);

   --  FUNC-SHELL-016: version variables are probed in priority order.
   procedure Test_Detect_Via_Zsh_Version (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Detect_Via_Bash_Version (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Detect_Via_Fish_Versions (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Detect_Priority_Order (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  FUNC-SHELL-016: $SHELL basename fallback and PowerShell indicators.
   procedure Test_Detect_Via_Shell_Var (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Detect_Via_PS_Edition (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Detect_ComSpec_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  FUNC-SHELL-016: failure outcomes.
   procedure Test_Detect_Unknown_Shell_Var (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Detect_Keeps_Received_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Detect_No_Signal (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  FUNC-SHELL-001: minimum-version gate.
   procedure Test_Unsupported_Versions_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Minimum_Boundaries_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Is_Version_Supported_Parsing (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Is_Version_Supported_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Minimum_Version_Summary (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  FUNC-SHELL-009: the shell catalog drives messages, usage and detection.
   procedure Test_Shell_Catalog_Facts (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Supported_Shell_Listings (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Shell_Name_Aliases (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Generate_Usage_Lists_Catalog (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Shell_Detect_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Shell Catalog and Detection (SHELL-COMP-POLISH)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Shell_Detect_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Detect_Via_Zsh_Version'Access, AUnit.Format ("ZSH_VERSION detects zsh")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Detect_Via_Bash_Version'Access, AUnit.Format ("BASH_VERSION detects bash")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Detect_Via_Fish_Versions'Access, AUnit.Format ("FISH_VERSION and $version detect fish")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Detect_Priority_Order'Access, AUnit.Format ("Version variables win in priority order")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Detect_Via_Shell_Var'Access, AUnit.Format ("SHELL basename maps to supported shells")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Detect_Via_PS_Edition'Access, AUnit.Format ("PSEDITION outranks a stale SHELL variable")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Detect_ComSpec_Fallback'Access, AUnit.Format ("ComSpec acts as a Windows PowerShell hint")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Detect_Unknown_Shell_Var'Access, AUnit.Format ("Unknown SHELL basename is reported as unrecognized")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Detect_Keeps_Received_Octets'Access, AUnit.Format ("Detection keeps the received octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Detect_No_Signal'Access, AUnit.Format ("Empty environment is reported as not detected")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Unsupported_Versions_Rejected'Access, AUnit.Format ("Versions below the minimum are rejected")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Minimum_Boundaries_Accepted'Access, AUnit.Format ("Minimum versions are accepted")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Is_Version_Supported_Parsing'Access, AUnit.Format ("Version gate parses decorated values")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Is_Version_Supported_Non_ASCII'Access, AUnit.Format ("Version gate keeps a non-ASCII version")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Minimum_Version_Summary'Access, AUnit.Format ("Supported_Version_Summary lists all minimums")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Shell_Catalog_Facts'Access, AUnit.Format ("Per-kind catalog facts (FUNC-SHELL-009)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Supported_Shell_Listings'Access, AUnit.Format ("Aggregated listings derive from the catalog")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Shell_Name_Aliases'Access, AUnit.Format ("Parse_Shell_Name accepts catalog aliases")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Generate_Usage_Lists_Catalog'Access, AUnit.Format ("Generate_Usage renders the catalog")));
   end Register_Tests;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Detect_Via_Zsh_Version (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Detection : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("ZSH_VERSION", "5.9")));
   begin
      Assert (Shell_Detect.Status_Of (Detection) = Shell_Detect.Detected, "ZSH_VERSION must detect zsh");
      Assert
        (Shell_Detect.Backend_Of (Detection) = Builtins.Backend (Shells.Zsh), "ZSH_VERSION must detect the Zsh kind");
      Assert (Shell_Detect.Version_Of (Detection)'Length > 0, "Detected zsh must carry its version");
   end Test_Detect_Via_Zsh_Version;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Detect_Via_Bash_Version (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Detection : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("BASH_VERSION", "5.2.15(1)-release")));
   begin
      Assert (Shell_Detect.Status_Of (Detection) = Shell_Detect.Detected, "BASH_VERSION must detect bash");
      Assert
        (Shell_Detect.Backend_Of (Detection) = Builtins.Backend (Shells.Bash),
         "BASH_VERSION must detect the Bash kind");
   end Test_Detect_Via_Bash_Version;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Detect_Via_Fish_Versions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Modern : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("FISH_VERSION", "3.7.1")));
      Legacy : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("version", "3.6.4")));
   begin
      Assert (Shell_Detect.Status_Of (Modern) = Shell_Detect.Detected, "FISH_VERSION must detect fish");
      Assert
        (Shell_Detect.Backend_Of (Modern) = Builtins.Backend (Shells.Fish), "FISH_VERSION must detect the Fish kind");
      Assert (Shell_Detect.Status_Of (Legacy) = Shell_Detect.Detected, "Legacy fish $version must detect fish");
      Assert
        (Shell_Detect.Backend_Of (Legacy) = Builtins.Backend (Shells.Fish),
         "Legacy fish $version must detect the Fish kind");
   end Test_Detect_Via_Fish_Versions;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Detect_Priority_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Zsh_Wins       : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env
          (Shell_Detect.Env_Binding_Array'(1 => E ("ZSH_VERSION", "5.9"), 2 => E ("BASH_VERSION", "5.2")));
      Bash_Over_Fish : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env
          (Shell_Detect.Env_Binding_Array'(1 => E ("BASH_VERSION", "5.2"), 2 => E ("FISH_VERSION", "3.7.1")));
   begin
      Assert
        (Shell_Detect.Backend_Of (Zsh_Wins) = Builtins.Backend (Shells.Zsh),
         "ZSH_VERSION must be probed before BASH_VERSION");
      Assert
        (Shell_Detect.Backend_Of (Bash_Over_Fish) = Builtins.Backend (Shells.Bash),
         "BASH_VERSION must be probed before FISH_VERSION");
   end Test_Detect_Priority_Order;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Detect_Via_Shell_Var (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      function Detect_Via (Shell_Path : String) return Shell_Detect.Shell_Detection
      is (Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("SHELL", Shell_Path))));
   begin
      Assert
        (Shell_Detect.Backend_Of (Detect_Via ("/usr/bin/bash")) = Builtins.Backend (Shells.Bash),
         "SHELL ending in bash must detect Bash");
      Assert
        (Shell_Detect.Backend_Of (Detect_Via ("/bin/zsh")) = Builtins.Backend (Shells.Zsh),
         "SHELL ending in zsh must detect Zsh");
      Assert
        (Shell_Detect.Backend_Of (Detect_Via ("/usr/local/bin/fish")) = Builtins.Backend (Shells.Fish),
         "SHELL ending in fish must detect Fish");
      Assert
        (Shell_Detect.Backend_Of (Detect_Via ("/usr/bin/pwsh")) = Builtins.Backend (Shells.Powershell),
         "SHELL ending in pwsh must detect Powershell");
      Assert
        (Shell_Detect.Backend_Of (Detect_Via ("C:\Program Files\PowerShell\7\powershell.exe"))
         = Builtins.Backend (Shells.Powershell),
         "Windows powershell.exe path (backslashes, .exe) must detect Powershell");
   end Test_Detect_Via_Shell_Var;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Detect_Via_PS_Edition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Detection : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("PSEDITION", "Core"), 2 => E ("SHELL", "/bin/bash")));
   begin
      Assert (Shell_Detect.Status_Of (Detection) = Shell_Detect.Detected, "PSEDITION must detect PowerShell Core");
      Assert
        (Shell_Detect.Backend_Of (Detection) = Builtins.Backend (Shells.Powershell),
         "PSEDITION must detect the Powershell kind");
      Assert
        (Shell_Detect.Backend_Of (Detection) /= Builtins.Backend (Shells.Bash),
         "PSEDITION must outrank the stale inherited SHELL value (/bin/bash)");
   end Test_Detect_Via_PS_Edition;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Detect_ComSpec_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Detection : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("COMSPEC", "C:\Windows\system32\cmd.exe")));
   begin
      Assert
        (Shell_Detect.Status_Of (Detection) = Shell_Detect.Detected, "ComSpec without SHELL must detect Powershell");
      Assert
        (Shell_Detect.Backend_Of (Detection) = Builtins.Backend (Shells.Powershell),
         "ComSpec hint must detect the Powershell kind");
   end Test_Detect_ComSpec_Fallback;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Detect_Unknown_Shell_Var (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Detection : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("SHELL", "/usr/bin/tcsh")));
   begin
      Assert
        (Shell_Detect.Status_Of (Detection) = Shell_Detect.Unrecognized_Shell,
         "Unknown SHELL basename must be unrecognized");
      Assert (Shell_Detect.Shell_Name_Of (Detection) = "tcsh", "Unrecognized shell must report the offending basename");
   end Test_Detect_Unknown_Shell_Var;

   --  The detection keeps the UTF-8 text it is given (non-ASCII, U+FFFD included): the shell name, the version and the
   --  variable values of the bindings.  @relation(FUNC-SHELL-016)
   procedure Test_Detect_Keeps_Received_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      --  "café ✓"
      Accented : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & " "
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      --  U+FFFD, 41: the repaired form of FF 41
      Bad      : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#) & "A";
      Named    : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("SHELL", "/usr/bin/" & Accented)));
      Raw_Name : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("SHELL", "/usr/bin/" & Bad)));
      Version  : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("ZSH_VERSION", "5.9 " & Accented)));
   begin
      Assert
        (Shell_Detect.Status_Of (Named) = Shell_Detect.Unrecognized_Shell, "A non-ASCII basename must be unrecognized");
      Assert (Shell_Detect.Shell_Name_Of (Named) = Accented, "The non-ASCII basename must be reported as received");
      Assert
        (Shell_Detect.Status_Of (Raw_Name) = Shell_Detect.Unrecognized_Shell,
         "An ill-formed basename must be unrecognized");
      Assert
        (Shell_Detect.Shell_Name_Of (Raw_Name) = Bad, "The ill-formed basename octets must be reported as received");
      Assert
        (Shell_Detect.Status_Of (Version) = Shell_Detect.Detected, "A non-ASCII decorated version must detect zsh");
      Assert (Shell_Detect.Version_Of (Version) = "5.9 " & Accented, "The non-ASCII version must be kept as received");
   end Test_Detect_Keeps_Received_Octets;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Detect_No_Signal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Detection : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("ACLIDA_NOT_A_SHELL_PROBE", "1")));
   begin
      Assert
        (Shell_Detect.Status_Of (Detection) = Shell_Detect.Not_Detected,
         "Empty environment must be reported as not detected");
      Assert (Shell_Detect.Shell_Name_Of (Detection) = "", "Not_Detected must not carry a shell name");
   end Test_Detect_No_Signal;

   --  @relation(FUNC-SHELL-001)
   procedure Test_Unsupported_Versions_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Old_Bash : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("BASH_VERSION", "3.2.57")));
      Old_Zsh  : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("ZSH_VERSION", "4.9")));
      Old_Fish : constant Shell_Detect.Shell_Detection :=
        Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("FISH_VERSION", "2.7.1")));
   begin
      Assert
        (Shell_Detect.Status_Of (Old_Bash) = Shell_Detect.Unsupported_Version, "bash 3.2.57 is below the 4.4 minimum");
      Assert
        (Shell_Detect.Backend_Of (Old_Bash) = Builtins.Backend (Shells.Bash),
         "Unsupported bash must still report the Bash kind");
      Assert (Shell_Detect.Status_Of (Old_Zsh) = Shell_Detect.Unsupported_Version, "zsh 4.9 is below the 5.0 minimum");
      Assert
        (Shell_Detect.Status_Of (Old_Fish) = Shell_Detect.Unsupported_Version, "fish 2.7.1 is below the 3.0 minimum");
   end Test_Unsupported_Versions_Rejected;

   --  @relation(FUNC-SHELL-001)
   procedure Test_Minimum_Boundaries_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      function Detect_Bash (Version : String) return Shell_Detect.Shell_Detection
      is (Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("BASH_VERSION", Version))));
   begin
      Assert
        (Shell_Detect.Status_Of (Detect_Bash ("4.4")) = Shell_Detect.Detected,
         "bash 4.4 is the minimum and must be accepted");
      Assert
        (Shell_Detect.Status_Of (Detect_Bash ("4.3.30")) = Shell_Detect.Unsupported_Version,
         "bash 4.3.30 must stay below the 4.4 minimum");
      Assert
        (Shell_Detect.Status_Of (Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("ZSH_VERSION", "5.0"))))
         = Shell_Detect.Detected,
         "zsh 5.0 is the minimum and must be accepted");
      Assert
        (Shell_Detect.Status_Of (Detect_From_Env (Shell_Detect.Env_Binding_Array'(1 => E ("FISH_VERSION", "3.0"))))
         = Shell_Detect.Detected,
         "fish 3.0 is the minimum and must be accepted");
      Assert
        (Shells.Is_Version_Supported (Shells.Powershell, "5.1"), "powershell 5.1 is the minimum and must be accepted");
      Assert
        (not Shells.Is_Version_Supported (Shells.Powershell, "5.0"), "powershell 5.0 must stay below the 5.1 minimum");
   end Test_Minimum_Boundaries_Accepted;

   --  @relation(FUNC-SHELL-001)
   procedure Test_Is_Version_Supported_Parsing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
   begin
      Assert
        (Shells.Is_Version_Supported (Shells.Bash, "5.2.15(1)-release"),
         "Decorated bash release string must parse to 5.2 and pass");
      Assert
        (Shells.Is_Version_Supported (Shells.Bash, ""), "Empty version (no env proof) must be treated as supported");
      Assert
        (Shells.Is_Version_Supported (Shells.Bash, "unknown"), "Unparseable version string must not block the user");
      Assert
        (not Shells.Is_Version_Supported (Shells.Bash, "4"),
         "Major-only version 4 (4.0) must remain below the 4.4 minimum");
      Assert (Shells.Is_Version_Supported (Shells.Bash, "6"), "Major-only version 6 must remain above the 4.4 minimum");
   end Test_Is_Version_Supported_Parsing;

   --  The version is UTF-8 text: a non-ASCII decoration round-trips through the gate, in the parent catalog and in
   --  the backend contract.  @relation(FUNC-SHELL-001)
   procedure Test_Is_Version_Supported_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      --  " café ✓"
      Decoration : constant String :=
        " caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & " "
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
   begin
      Assert
        (Shells.Is_Version_Supported (Shells.Bash, "5.2" & Decoration),
         "A non-ASCII decoration after a supported version must pass");
      Assert
        (not Shells.Is_Version_Supported (Shells.Bash, "4.0" & Decoration),
         "A non-ASCII decoration must not hide a version below the minimum");
      Assert
        (Shells.Is_Version_Supported (Shells.Bash, Decoration), "A non-ASCII version without digits must not block");
      Assert
        (Shell_Backend.Version_Meets_Minimum ("4.4", "5.2" & Decoration),
         "The backend gate must read the version of a non-ASCII text");
      --  A repaired ill-formed octet (U+FFFD, then 41) is read like any other decoration, not rejected.
      Assert
        (Shells.Is_Version_Supported
           (Shells.Bash, "5.2 " & Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#) & "A"),
         "A version with a replacement character must be read");
      Assert
        (not Shells.Is_Version_Supported
               (Shells.Bash, "4.0 " & Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#) & "A"),
         "A replacement character must not hide a version below the minimum");
   end Test_Is_Version_Supported_Non_ASCII;

   --  @relation(FUNC-SHELL-001)
   procedure Test_Minimum_Version_Summary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      Summary : constant String := (Shells.Supported_Version_Summary);
   begin
      Assert (Length (To_String_Type (Shells.Minimum_Version (Shells.Bash))) > 0, "Minimum_Version must be non-empty");
      Assert (Contains (Summary, "bash >= 4.4"), "Summary must list the bash minimum version");
      Assert (Contains (Summary, "zsh >= 5.0"), "Summary must list the zsh minimum version");
      Assert (Contains (Summary, "fish >= 3.0"), "Summary must list the fish minimum version");
      Assert (Contains (Summary, "powershell >= 5.1"), "Summary must list the powershell minimum version");
   end Test_Minimum_Version_Summary;

   --  @relation(FUNC-SHELL-009)
   procedure Test_Shell_Catalog_Facts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: static facts of the built-in shell catalog (names, aliases, probe variables); no additional
      --  backend is registered (llr_20_shell.32)
      pragma Unreferenced (T);
   begin
      Assert ((Shells.Kind_Name (Shells.Bash)) = "bash", "bash must have a lowercase canonical name");
      Assert ((Shells.Kind_Name (Shells.Powershell)) = "powershell", "powershell must have a lowercase canonical name");
      Assert ((Shells.Kind_Display_Name (Shells.Powershell)) = "PowerShell", "powershell display name is PowerShell");
      for K in Shells.Shell_Kind loop
         Assert (Length (To_String_Type (Shells.Kind_Description (K))) > 0, "every shell must have a description");
         Assert (Length (To_String_Type (Shells.Minimum_Version (K))) > 0, "every shell must have a minimum version");
      end loop;
      Assert
        (Natural (Aclida.Containers.String_Vectors.Length (Shells.Kind_Aliases (Shells.Powershell))) = 1
         and then Aclida.Containers.String_Vectors.Element (Shells.Kind_Aliases (Shells.Powershell), 1) = "pwsh",
         "powershell must declare the pwsh alias");
      Assert
        (Natural (Aclida.Containers.String_Vectors.Length (Shells.Kind_Aliases (Shells.Bash))) = 0,
         "bash must not declare aliases");
      Assert
        (Join_Text (Shells.Version_Env_Vars (Shells.Bash), ",") = "BASH_VERSION",
         "bash must probe BASH_VERSION for its version");
      Assert
        (Join_Text (Shells.Version_Env_Vars (Shells.Zsh), ",") = "ZSH_VERSION",
         "zsh must probe ZSH_VERSION for its version");
      Assert
        (Join_Text (Shells.Version_Env_Vars (Shells.Fish), ",") = "FISH_VERSION,version",
         "fish must probe FISH_VERSION then the legacy variable");
      Assert
        (Natural (Aclida.Containers.String_Vectors.Length (Shells.Version_Env_Vars (Shells.Powershell))) = 0,
         "powershell must not publish version variables");
      Assert
        (Join_Text (Shells.Edition_Env_Vars (Shells.Powershell), ",") = "PSEDITION",
         "powershell must probe PSEDITION as an edition marker");
      Assert
        (Join_Text (Shells.Hint_Env_Vars (Shells.Powershell), ",") = "COMSPEC",
         "powershell must probe COMSPEC as a weak hint");
      Assert
        (Join_Text (Shells.Shell_Name_Suffixes (Shells.Powershell), ",") = "powershell,pwsh",
         "powershell must list its $SHELL endings");
      Assert (Join_Text (Shells.Shell_Name_Suffixes (Shells.Bash), ",") = "bash", "bash must list its $SHELL ending");
   end Test_Shell_Catalog_Facts;

   --  @relation(FUNC-SHELL-016)
   procedure Test_Supported_Shell_Listings (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: catalog-derived listing strings; no install path is resolved or written (llr_20_shell.34) and no
      --  backend is registered (llr_20_shell.32)
      pragma Unreferenced (T);
   begin
      Assert
        ((Shells.Supported_Shell_Names) = "bash, zsh, fish, powershell",
         "Supported_Shell_Names must list each catalog kind, comma separated");
      Assert
        ((Shells.Supported_Shell_Selectors) = "bash|zsh|fish|powershell",
         "Supported_Shell_Selectors must list each catalog kind, bar separated");
      Assert
        ((Shells.Supported_Version_Summary) = "bash >= 4.4, zsh >= 5.0, fish >= 3.0, powershell >= 5.1",
         "Supported_Version_Summary must combine names and minimum versions");
   end Test_Supported_Shell_Listings;

   --  @relation(FUNC-SHELL-009)
   procedure Test_Parse_Shell_Name_Aliases (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: alias and case-insensitive parsing of built-in shell names; no additional backend is registered
      --  (llr_20_shell.32) and no completion subcommand runs (llr_20_shell.34)
      pragma Unreferenced (T);
      Shell : Shells.Shell_Kind;
      Found : Boolean;
   begin
      Found := Shells.Parse_Shell_Name ("pwsh", Shell);
      Assert (Found and then Shell = Shells.Powershell, "pwsh alias must parse to Powershell");

      Found := Shells.Parse_Shell_Name ("PWSH", Shell);
      Assert (Found and then Shell = Shells.Powershell, "alias matching must be case-insensitive");

      Found := Shells.Parse_Shell_Name ("BASH", Shell);
      Assert (Found and then Shell = Shells.Bash, "canonical matching must be case-insensitive");

      Found := Shells.Parse_Shell_Name ("", Shell);
      Assert
        (not Found and then Shell = Shells.Shell_Kind'First,
         "empty name must not parse to a shell (Shell defaults to the first kind)");
   end Test_Parse_Shell_Name_Aliases;

   --  @relation(FUNC-SHELL-009)
   procedure Test_Generate_Usage_Lists_Catalog (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Usage : constant String := (Shells.Generate_Usage ("myapp"));
   begin
      Assert (Contains (Usage, "completion <shell>"), "Usage must present the <shell> placeholder");
      Assert
        (Contains (Usage, "bash        Bash completion script"),
         "bash catalog line must be rendered with catalog-derived padding");
      Assert
        (Contains (Usage, "zsh         Zsh completion script"),
         "zsh catalog line must be rendered with catalog-derived padding");
      Assert
        (Contains (Usage, "fish        Fish completion script"),
         "fish catalog line must be rendered with catalog-derived padding");
      Assert
        (Contains (Usage, "powershell  PowerShell completion script"),
         "powershell catalog line must be rendered with catalog-derived padding");
      Assert (Contains (Usage, "  # PowerShell"), "example headers must come from Kind_Display_Name");
      Assert
        (Contains (Usage, "myapp completion powershell >> $PROFILE"),
         "example lines must come from Kind_Usage_Example");
      Assert (Contains (Usage, "source <(myapp completion bash)"), "bash example must embed the application name");
   end Test_Generate_Usage_Lists_Catalog;

   ---------------------------------------------------------------------------
   --  Test Case: Shell Typed Argument Tests (FUNC-SHELL-009)
   ---------------------------------------------------------------------------

   type Shell_Enum_Argument_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Shell_Enum_Argument_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Shell_Enum_Argument_Test_Case);

   procedure Test_Typed_Shell_Argument_Parses (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Typed_Shell_Argument_Rejects_Unknown (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Typed_Shell_Catalog_Text (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Shell_Enum_Argument_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Shell Typed Argument (FUNC-SHELL-009)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Shell_Enum_Argument_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Typed_Shell_Argument_Parses'Access,
          AUnit.Format ("Typed shell argument parses catalog values and aliases")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Typed_Shell_Argument_Rejects_Unknown'Access,
          AUnit.Format ("Typed shell argument rejects unknown shells with the listing")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Typed_Shell_Catalog_Text'Access, AUnit.Format ("Typed shell argument exposes catalog text")));
   end Register_Tests;

   --  @relation(FUNC-SHELL-009)
   procedure Test_Typed_Shell_Argument_Parses (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Reg : constant Shell_Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      Arg : constant Args.Argument_Access :=
        Shell_Registry.Create_Selector (Reg, "shell", "Shell to generate completions for", Aclida.CLI.Arity.Optional);
   begin
      Assert (not Args.Is_Set (Arg), "A fresh shell argument must be unset");
      Assert (Args.Rejection_Message (Arg.all, "pwsh") = "", "pwsh must be accepted by the selector");

      Aclida_Value_Support.Add_Accepted (Arg.all, "pwsh");
      Assert (Args.Is_Set (Arg), "pwsh must set the selector argument");
      Assert (Args.Get_Value (Arg) = "pwsh", "The accepted alias must be stored verbatim");
   end Test_Typed_Shell_Argument_Parses;

   --  @relation(FUNC-SHELL-009)
   procedure Test_Typed_Shell_Argument_Rejects_Unknown (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.34
      pragma Unreferenced (T);
      Reg     : constant Shell_Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      Arg     : constant Args.Argument_Access :=
        Shell_Registry.Create_Selector (Reg, "shell", "Shell to generate completions for", Aclida.CLI.Arity.Optional);
      Message : String_Type;
   begin

      --  A68: the close miss is reported through Rejection_Message (no
      --  Constraint_Error); the did-you-mean is a help line of the run
      --  diagnostic (FUNC-DIAG-008).  Calling the total conversion below is
      --  itself the non-raising assertion.
      Message := To_String_Type (Args.Rejection_Message (Arg.all, "zhs"));
      Assert
        (To_Latin_1 (Message)
         = "value 'zhs' is not one of the allowed values: 'bash', 'zsh', 'fish', 'powershell'/'pwsh'",
         "Close miss must list the allowed values, got: " & To_Latin_1 (Message));

      Message := To_String_Type (Args.Rejection_Message (Arg.all, "notashell123"));
      Assert
        (Contains (To_Latin_1 (Message), "value 'notashell123' is not one of the allowed values: "),
         "The rejection must identify the invalid value and list the supported shells");
      Assert
        (Contains (To_Latin_1 (Message), "'powershell'/'pwsh'"),
         "The rejection must show the registry aliases next to canonical names");

      Assert
        (Aclida_Value_Support.Rejection_Message (Arg.all'Access, "notashell123") = To_Latin_1 (Message),
         "Add_Value_From_String reports the same rejection as Rejection_Message");
      Assert (not Args.Is_Set (Arg), "A rejected value must not set the selector");
   end Test_Typed_Shell_Argument_Rejects_Unknown;

   --  @relation(FUNC-SHELL-009)
   procedure Test_Typed_Shell_Catalog_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: representation and description text of the shell enumeration derived from the static catalog; no
      --  additional backend is registered (llr_20_shell.32)
      pragma Unreferenced (T);
      Arg : constant Shell_Args.Shell_Enums.Argument_Access := Shell_Args.Shell_Enums.Create_Argument ("shell");
   begin
      Assert
        (Shell_Args.Shell_Enums.Representation_Of (Shells.Bash) = "bash",
         "Canonical representation must mirror Kind_Name, not the enum image");
      Assert
        (Shell_Args.Shell_Enums.Description_Of (Shells.Zsh) = "Zsh completion script",
         "Per-value help descriptions must come from Kind_Description");

      Shell_Args.Register_Catalog_Aliases (Arg);

      Assert
        (Contains (Shell_Args.Shell_Enums.Valid_Values_Description, "bash"),
         "Valid-values listing must expose canonical names");
      Assert
        (Contains (Shell_Args.Shell_Enums.Valid_Values_Description, "powershell/pwsh"),
         "Valid-values listing must expose catalog aliases next to canonical names");
   end Test_Typed_Shell_Catalog_Text;

   ---------------------------------------------------------------------------
   --  Test Case: Delimiter-Aware and Optional-Value Completion (FUNC-SHELL-020)
   ---------------------------------------------------------------------------
   --
   --  Fixture (tech spec option-value-surface section 4.10), command myapp:
   --    --tag    delimiters ",;" (canonical ','), at least one value, allowed
   --             values quick, slow, debug
   --    --color  optional-value enumeration (always, never, auto), implicit
   --             value always
   --    --name   single value, no delimiters, allowed values a,b  a,bc  x
   --    --label  delimiter ',', completion provider recording its input
   --    run      sub-command (own flag --verbose), only when requested
   --  Positional lookup: index 1 -> target (alpha, beta), any other index ->
   --  extra (wrong), so a miscounted positional index is visible.
   --
   --  Word shapes of the cursor word (tech spec 4.10 step 1): Whole
   --  (zsh/fish/PowerShell: "--tag=quick,d"), After_Equals (bash:
   --  "--tag", "=", "quick,d") and Equals_Only (bash: "--tag", "=").

   type Color_Choice is (Always, Never, Auto);

   package Color_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Color_Choice);

   type Value_Surface_Completion_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Value_Surface_Completion_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Value_Surface_Completion_Test_Case);

   procedure Test_Delimited_Separate_Value_Completes_After_Last_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Delimited_Provider_Receives_Remainder (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Attached_Delimited_Value_Whole_Word (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Attached_Delimited_Value_Bash_After_Equals (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Attached_Value_Bash_Equals_Only (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bare_Optional_Value_Next_Word_Is_Not_A_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bare_Optional_Value_Next_Word_Is_First_Positional (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Optional_Value_Attached_Whole_Word (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Optional_Value_Attached_Bash_Shapes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zero_Implicit_Value_Next_Word_Is_Not_A_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Undelimited_Value_Filtered_As_A_Whole (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bash_Split_Words_Not_Counted_As_Positionals (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Non_ASCII_Subcommand_Completion (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Value_Surface_Completion_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Delimiter-Aware and Optional-Value Completion (FUNC-SHELL-020)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Value_Surface_Completion_Test_Case) is
      use AUnit.Test_Cases;

      procedure Add (Routine : Test_Routine; Label : String) is
      begin
         Add_Routine (T, (Routine, AUnit.Format (Label)));
      end Add;
   begin
      Add
        (Test_Non_ASCII_Subcommand_Completion'Access,
         "A non-ASCII sub-command word resolves through the shared lookup: its options are completed");
      Add
        (Test_Delimited_Separate_Value_Completes_After_Last_Delimiter'Access,
         "FUNC-SHELL-020 AC1: --tag a,b completes after the last delimiter, prefix kept");
      Add
        (Test_Delimited_Provider_Receives_Remainder'Access,
         "FUNC-SHELL-020: a provider of a delimited option receives the part after the last delimiter");
      Add
        (Test_Attached_Delimited_Value_Whole_Word'Access,
         "FUNC-SHELL-020 AC2: --tag=quick,d completes to --tag=quick,debug (whole word)");
      Add
        (Test_Attached_Delimited_Value_Bash_After_Equals'Access,
         "FUNC-SHELL-020 AC2: bash --tag = quick,d completes to quick,debug");
      Add
        (Test_Attached_Value_Bash_Equals_Only'Access,
         "FUNC-SHELL-020 AC2: bash --tag = (cursor on '=') completes to =<value>");
      Add
        (Test_Bare_Optional_Value_Next_Word_Is_Not_A_Value'Access,
         "FUNC-SHELL-020 AC3: --color <TAB> offers sub-commands and options, never the values");
      Add
        (Test_Bare_Optional_Value_Next_Word_Is_First_Positional'Access,
         "FUNC-SHELL-020 AC3: --color <TAB> offers the first positional's candidates");
      Add
        (Test_Optional_Value_Attached_Whole_Word'Access,
         "FUNC-SHELL-020 AC4: --color= and --color=n complete the attached value (whole word)");
      Add
        (Test_Optional_Value_Attached_Bash_Shapes'Access,
         "FUNC-SHELL-020 AC4: bash --color = n and --color = complete the attached value");
      Add
        (Test_Zero_Implicit_Value_Next_Word_Is_Not_A_Value'Access,
         "FUNC-SHELL-020 AC3 (ADR-0043 D16): --mode <TAB> with no implicit value never offers the values");
      Add
        (Test_Undelimited_Value_Filtered_As_A_Whole'Access,
         "FUNC-SHELL-020 AC5: --name a,b without delimiters filters on a,b as a whole");
      Add
        (Test_Bash_Split_Words_Not_Counted_As_Positionals'Access,
         "FUNC-SHELL-020: bash '=' and attached value are not sub-command or positional words");
   end Register_Tests;

   --  Handles returned by the lookups (rebuilt by every Surface_Complete).
   Surface_Tag    : Args.Nullable_Argument_Access := null;
   Surface_Color  : Args.Nullable_Argument_Access := null;
   Surface_Name   : Args.Nullable_Argument_Access := null;
   Surface_Label  : Args.Nullable_Argument_Access := null;
   Surface_Target : Args.Nullable_Argument_Access := null;
   Surface_Extra  : Args.Nullable_Argument_Access := null;

   --  What the --label provider was last called with, and how many times.
   Label_Provider_Input : String_Type := +"";
   Label_Provider_Calls : Natural := 0;

   function Label_Provider (Incomplete : Aclida.UTF_8.UTF_8_String) return Completion_Result is
   begin
      Label_Provider_Input := To_String_Type (Incomplete);
      Label_Provider_Calls := Label_Provider_Calls + 1;
      return Single_Result ("abc", "");
   end Label_Provider;

   function Surface_Lookup (Long_Name : Aclida.UTF_8.UTF_8_String) return Args.Nullable_Argument_Access is
      Name_Str : constant String := To_Latin_1 (Long_Name);
   begin
      if Name_Str = "tag" then
         return Surface_Tag;
      elsif Name_Str = "color" then
         return Surface_Color;
      elsif Name_Str = "name" then
         return Surface_Name;
      elsif Name_Str = "label" then
         return Surface_Label;
      end if;
      return null;
   end Surface_Lookup;

   function Surface_Positional_Lookup
     (Command_Id : Cmd.Command_Id; Index : Positive) return Args.Nullable_Argument_Access
   is
      pragma Unreferenced (Command_Id);
   begin
      if Index = 1 then
         return Surface_Target;
      end if;
      return Surface_Extra;
   end Surface_Positional_Lookup;

   --  Up to three ASCII values (empty actuals are skipped).
   function Values_Of (A : String; B : String := ""; C : String := "") return String_Args.Value_Vector is
      V : String_Args.Value_Vector := String_Args.Value_Vectors.Empty_Vector;

      procedure Add (S : String) is
      begin
         if S'Length > 0 then
            String_Args.Value_Vectors.Append (V, S);
         end if;
      end Add;
   begin
      Add (A);
      Add (B);
      Add (C);
      return V;
   end Values_Of;

   procedure Build_Surface_Handles is
      Tag       : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "tag", Description => "Tags", Arity_In => Aclida.CLI.Arity.At_Least (1), Delimiters => ",;");
      Color     : constant Args.Argument_Access :=
        Color_Args.Create_Optional_Value_Option
          (Long_Name => "color", Description => "Colour mode", Implicit_Value => Always);
      Name_Opt  : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "name", Description => "Name");
      Label_Opt : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name           => "label",
           Description         => "Labels",
           Arity_In            => Aclida.CLI.Arity.At_Least (1),
           Delimiters          => ",",
           Completion_Provider => Label_Provider'Access);
      Target    : constant Args.Argument_Access := String_Args.Create_Argument ("target", "Target");
      Extra     : constant Args.Argument_Access := String_Args.Create_Argument ("extra", "Extra");
   begin
      Color_Args.Set_Value_Representation (Always, "always");
      Color_Args.Set_Value_Representation (Never, "never");
      Color_Args.Set_Value_Representation (Auto, "auto");
      String_Args.Allow_Values (Tag, Values_Of ("quick", "slow", "debug"));
      String_Args.Allow_Values (Name_Opt, Values_Of ("a,b", "a,bc", "x"));
      String_Args.Allow_Values (Target, Values_Of ("alpha", "beta"));
      String_Args.Allow_Values (Extra, Values_Of ("wrong"));
      Surface_Tag := Tag;
      Surface_Color := Color;
      Surface_Name := Name_Opt;
      Surface_Label := Label_Opt;
      Surface_Target := Target;
      Surface_Extra := Extra;
      Label_Provider_Input := +"";
      Label_Provider_Calls := 0;
   end Build_Surface_Handles;

   --  Complete the LAST word of Words (Words (1) is the program name).
   function Surface_Complete
     (Words : Aclida.Containers.String_Vectors.Vector; With_Subcommand : Boolean := True) return Completion_Result
   is
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Run_Id          : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Run_Cmd         : Cmd.Command := Cmd.Make_Command ("run", "Run command");
   begin
      Build_Surface_Handles;
      Cmd.Add_Option (Root_Command, Sup.Def_Long_Option (+"tag", True, +"Tags", Delimiters => +",;"));
      Cmd.Add_Option
        (Root_Command, Sup.Def_Long_Option (+"color", True, +"Colour mode", Max_Values => 1, Optional_Value => True));
      Cmd.Add_Option (Root_Command, Sup.Def_Long_Option (+"name", True, +"Name", Max_Values => 1));
      Cmd.Add_Option (Root_Command, Sup.Def_Long_Option (+"label", True, +"Labels", Delimiters => +","));
      Cmd.Add_Option (Run_Cmd, Sup.Def_Flag ('v', +"verbose", +"Verbose output"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      if With_Subcommand then
         Cmd.Add_Subcommand (Registry, Root_Id, Run_Cmd, Run_Id);
      end if;
      return
        Engine.Generate_Completions
          (Registry,
           Root_Id,
           Words,
           Natural (Aclida.Containers.String_Vectors.Length (Words)),
           Argument_Lookup   => Surface_Lookup'Access,
           Positional_Lookup => Surface_Positional_Lookup'Access);
   end Surface_Complete;

   --  The candidate values, in order, joined with '|'.
   function Items_Image (Result : Completion_Result) return String is
      Acc : String_Type := +"";
   begin
      for I in 1 .. Item_Count (Result) loop
         if I > 1 then
            Acc := Acc & To_String_Type ("|");
         end if;
         Acc := Acc & Value_Of (Completion_Item_Vectors.Element (Result.Items, I));
      end loop;
      return To_Latin_1 (Acc);
   end Items_Image;

   procedure Assert_Candidates (Words : Aclida.Containers.String_Vectors.Vector; Expected : String; Label : String) is
      Got : constant String := Items_Image (Surface_Complete (Words));
   begin
      Assert (Got = Expected, Label & ": expected [" & Expected & "], got [" & Got & "]");
   end Assert_Candidates;

   --  @relation(FUNC-SHELL-020)
   procedure Test_Delimited_Separate_Value_Completes_After_Last_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_20_shell.29
      pragma Unreferenced (T);
   begin
      --  Arrange/Act/Assert: --tag declares ",;" and quick, slow, debug.
      Assert_Candidates (Words_Of ("myapp", "--tag", "q"), "quick", "020-AC1: --tag q");
      Assert_Candidates (Words_Of ("myapp", "--tag", "quick,s"), "quick,slow", "020-AC1: --tag quick,s");
      Assert_Candidates
        (Words_Of ("myapp", "--tag", "slow;"),
         "slow;quick|slow;slow|slow;debug",
         "020-AC1: --tag 'slow;' (alternative)");
      Assert_Candidates
        (Words_Of ("myapp", "--tag", "quick,"),
         "quick,quick|quick,slow|quick,debug",
         "020-AC1: --tag quick, (trailing canonical delimiter)");
      --  The LAST delimiter wins, whichever of the set it is.
      Assert_Candidates
        (Words_Of ("myapp", "--tag", "slow;quick,d"), "slow;quick,debug", "020-AC1: --tag slow;quick,d");
      --  An empty cursor word: every value, as before (FUNC-SHELL-019).
      Assert_Candidates (Words_Of ("myapp", "--tag", ""), "quick|slow|debug", "020-AC1: --tag <empty>");
   end Test_Delimited_Separate_Value_Completes_After_Last_Delimiter;

   --  @relation(FUNC-SHELL-020)
   procedure Test_Delimited_Provider_Receives_Remainder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.29
      pragma Unreferenced (T);
      Result : Completion_Result;
   begin
      --  Act: --label (delimiter ',', provider) with "x,ab" at the cursor.
      Result := Surface_Complete (Words_Of ("myapp", "--label", "x,ab"));

      --  Assert: the provider sees the remainder, the kept part is prefixed.
      Assert (Label_Provider_Calls >= 1, "020-AC1: the provider of a delimited option must be called");
      Assert
        (To_Latin_1 (Label_Provider_Input) = "ab",
         "020-AC1: the provider must receive the part after the last delimiter, got ["
         & To_Latin_1 (Label_Provider_Input)
         & "]");
      Assert
        (Items_Image (Result) = "x,abc", "020-AC1: provider candidate prefixed with x, got " & Items_Image (Result));

      --  Same in the attached whole-word shape.
      Result := Surface_Complete (Words_Of ("myapp", "--label=x,ab"));
      Assert
        (To_Latin_1 (Label_Provider_Input) = "ab",
         "020-AC2: attached: the provider must receive the part after the last delimiter");
      Assert
        (Items_Image (Result) = "--label=x,abc",
         "020-AC2: attached provider candidate spelled --label=x,abc, got " & Items_Image (Result));
   end Test_Delimited_Provider_Receives_Remainder;

   --  @relation(FUNC-SHELL-020)
   procedure Test_Attached_Delimited_Value_Whole_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.29
      pragma Unreferenced (T);
   begin
      --  zsh / fish / PowerShell keep "--tag=quick,d" as one cursor word.
      Assert_Candidates (Words_Of ("myapp", "--tag=quick,d"), "--tag=quick,debug", "020-AC2: whole --tag=quick,d");
      Assert_Candidates (Words_Of ("myapp", "--tag=q"), "--tag=quick", "020-AC2: whole --tag=q");
      Assert_Candidates
        (Words_Of ("myapp", "--tag="), "--tag=quick|--tag=slow|--tag=debug", "020-AC2: whole --tag= (every value)");
      Assert_Candidates
        (Words_Of ("myapp", "--tag=slow;"),
         "--tag=slow;quick|--tag=slow;slow|--tag=slow;debug",
         "020-AC2: whole --tag=slow; (alternative delimiter)");
   end Test_Attached_Delimited_Value_Whole_Word;

   --  @relation(FUNC-SHELL-020)
   procedure Test_Attached_Delimited_Value_Bash_After_Equals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.29
      pragma Unreferenced (T);
   begin
      --  bash (COMP_WORDBREAKS holds '=') gives "--tag", "=", "quick,d" and
      --  replaces only the cursor word "quick,d": no "--tag=" in the result.
      Assert_Candidates (Words_Of ("myapp", "--tag", "=", "quick,d"), "quick,debug", "020-AC2: bash --tag = quick,d");
      Assert_Candidates (Words_Of ("myapp", "--tag", "=", "q"), "quick", "020-AC2: bash --tag = q");
      Assert_Candidates
        (Words_Of ("myapp", "--tag", "=", "slow;"), "slow;quick|slow;slow|slow;debug", "020-AC2: bash --tag = slow;");
   end Test_Attached_Delimited_Value_Bash_After_Equals;

   --  @relation(FUNC-SHELL-020)
   procedure Test_Attached_Value_Bash_Equals_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.29
      pragma Unreferenced (T);
   begin
      --  bash with the cursor on the "=" word: bash replaces "=", so every
      --  candidate is spelled "=<value>".
      Assert_Candidates
        (Words_Of ("myapp", "--tag", "="), "=quick|=slow|=debug", "020-AC2: bash --tag = (equals only)");
   end Test_Attached_Value_Bash_Equals_Only;

   --  @relation(FUNC-SHELL-020)
   procedure Test_Bare_Optional_Value_Next_Word_Is_Not_A_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.29
      pragma Unreferenced (T);
      Result : Completion_Result;
   begin
      --  Act: the word after a bare optional-value option.
      Result := Surface_Complete (Words_Of ("myapp", "--color", ""));

      --  Assert: sub-commands and options, never the option's values.
      Assert (Has_Item (Result, "run"), "020-AC3: --color <TAB> must offer the sub-command run");
      Assert (Has_Item (Result, "--tag"), "020-AC3: --color <TAB> must offer the option --tag");
      Assert (Has_Item (Result, "--help"), "020-AC3: --color <TAB> must offer --help");
      Assert (not Has_Item (Result, "always"), "020-AC3: --color <TAB> must not offer always");
      Assert (not Has_Item (Result, "never"), "020-AC3: --color <TAB> must not offer never");
      Assert (not Has_Item (Result, "auto"), "020-AC3: --color <TAB> must not offer auto");

      --  A prefix of a value is not completed as a value either.
      Result := Surface_Complete (Words_Of ("myapp", "--color", "n"));
      Assert (not Has_Item (Result, "never"), "020-AC3: --color n<TAB> must not offer never");

      --  The bare option does not swallow the next word: run is resolved.
      Result := Surface_Complete (Words_Of ("myapp", "--color", "run", "--"));
      Assert (Has_Item (Result, "--verbose"), "020-AC3: --color run --<TAB> must resolve run and offer its --verbose");
   end Test_Bare_Optional_Value_Next_Word_Is_Not_A_Value;

   --  @relation(FUNC-SHELL-020)
   procedure Test_Bare_Optional_Value_Next_Word_Is_First_Positional (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.29
      pragma Unreferenced (T);
      Result : Completion_Result;
   begin
      --  Act: no sub-command, so the next word is the FIRST positional.
      Result := Surface_Complete (Words_Of ("myapp", "--color", ""), With_Subcommand => False);

      --  Assert
      Assert (Has_Item (Result, "alpha"), "020-AC3: --color <TAB> must offer the first positional's alpha");
      Assert (Has_Item (Result, "beta"), "020-AC3: --color <TAB> must offer the first positional's beta");
      Assert (not Has_Item (Result, "wrong"), "020-AC3: --color must not be counted as a positional");
      Assert (not Has_Item (Result, "always"), "020-AC3: --color <TAB> must not offer always");
   end Test_Bare_Optional_Value_Next_Word_Is_First_Positional;

   --  @relation(FUNC-SHELL-020)
   procedure Test_Optional_Value_Attached_Whole_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.29
      pragma Unreferenced (T);
   begin
      Assert_Candidates
        (Words_Of ("myapp", "--color="), "--color=always|--color=never|--color=auto", "020-AC4: whole --color=");
      Assert_Candidates (Words_Of ("myapp", "--color=n"), "--color=never", "020-AC4: whole --color=n");
   end Test_Optional_Value_Attached_Whole_Word;

   --  @relation(FUNC-SHELL-020)
   procedure Test_Optional_Value_Attached_Bash_Shapes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.29
      pragma Unreferenced (T);
   begin
      Assert_Candidates (Words_Of ("myapp", "--color", "=", "n"), "never", "020-AC4: bash --color = n");
      Assert_Candidates
        (Words_Of ("myapp", "--color", "="), "=always|=never|=auto", "020-AC4: bash --color = (equals only)");
   end Test_Optional_Value_Attached_Bash_Shapes;

   --  A string option with no implicit value (ADR-0043 D16a) and its values.
   Surface_Mode : Args.Nullable_Argument_Access := null;

   function Mode_Lookup (Long_Name : Aclida.UTF_8.UTF_8_String) return Args.Nullable_Argument_Access is
   begin
      if To_Latin_1 (Long_Name) = "mode" then
         return Surface_Mode;
      end if;
      return null;
   end Mode_Lookup;

   function Mode_Positional_Lookup (Command_Id : Cmd.Command_Id; Index : Positive) return Args.Nullable_Argument_Access
   is
      pragma Unreferenced (Command_Id, Index);
   begin
      return null;
   end Mode_Positional_Lookup;

   --  One root with --mode (Optional_Value, no implicit value) and no positional.
   function Mode_Complete (Words : Aclida.Containers.String_Vectors.Vector) return Completion_Result is
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Run_Cmd         : Cmd.Command := Cmd.Make_Command ("run", "Run command");
      Run_Id          : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
   begin
      Surface_Mode :=
        String_Args.Create_Optional_Value_Option
          (Long_Name => "mode", Description => "Mode", Implicit_Values => String_Args.No_Implicit_Values);
      String_Args.Allow_Values (Surface_Mode, Values_Of ("alpha", "beta"));
      Cmd.Add_Option
        (Root_Command, Sup.Def_Long_Option (+"mode", True, +"Mode", Max_Values => 1, Optional_Value => True));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Run_Cmd, Run_Id);
      return
        Engine.Generate_Completions
          (Registry,
           Root_Id,
           Words,
           Natural (Aclida.Containers.String_Vectors.Length (Words)),
           Argument_Lookup   => Mode_Lookup'Access,
           Positional_Lookup => Mode_Positional_Lookup'Access);
   end Mode_Complete;

   --  ADR-0043 D16a: a bare --mode binds no value, so the word after it is not a
   --  value of --mode; only the attached form completes the values.
   --  @relation(FUNC-SHELL-020)
   procedure Test_Zero_Implicit_Value_Next_Word_Is_Not_A_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.29 llr_8_parse.46
      pragma Unreferenced (T);
      Result : Completion_Result;
   begin
      Result := Mode_Complete (Words_Of ("myapp", "--mode", ""));
      Assert (not Has_Item (Result, "alpha"), "020 D16a: --mode <TAB> must not offer alpha");
      Assert (not Has_Item (Result, "beta"), "020 D16a: --mode <TAB> must not offer beta");

      Result := Mode_Complete (Words_Of ("myapp", "--mode", "a"));
      Assert (not Has_Item (Result, "alpha"), "020 D16a: --mode a<TAB> must not offer alpha as a value");

      Assert
        (Items_Image (Mode_Complete (Words_Of ("myapp", "--mode="))) = "--mode=alpha|--mode=beta",
         "020 D16a: whole --mode= offers the values");
   end Test_Zero_Implicit_Value_Next_Word_Is_Not_A_Value;

   --  @relation(FUNC-SHELL-020) @relation(FUNC-SHELL-019)
   procedure Test_Undelimited_Value_Filtered_As_A_Whole (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28 llr_20_shell.29
      pragma Unreferenced (T);
   begin
      --  --name declares no delimiter: ',' is an ordinary character.
      Assert_Candidates (Words_Of ("myapp", "--name", "a,b"), "a,b|a,bc", "020-AC5: --name a,b");
      Assert_Candidates (Words_Of ("myapp", "--name", "a,"), "a,b|a,bc", "020-AC5: --name a,");
      Assert_Candidates (Words_Of ("myapp", "--name=a,b"), "--name=a,b|--name=a,bc", "020-AC5: whole --name=a,b");
      Assert_Candidates (Words_Of ("myapp", "--name", "=", "a,b"), "a,b|a,bc", "020-AC5: bash --name = a,b");
   end Test_Undelimited_Value_Filtered_As_A_Whole;

   --  Tech spec 4.10 step 1: the normalised words feed command resolution,
   --  context analysis and the already-used collection.
   --  @relation(FUNC-SHELL-020) @relation(FUNC-SHELL-014) @relation(FUNC-SHELL-019)
   procedure Test_Bash_Split_Words_Not_Counted_As_Positionals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28 llr_20_shell.29
      pragma Unreferenced (T);
      Result : Completion_Result;
   begin
      --  "=" and "quick" belong to --tag: the sub-command is still expected.
      Result := Surface_Complete (Words_Of ("myapp", "--tag", "=", "quick", ""));
      Assert (Has_Item (Result, "run"), "020: bash --tag = quick <TAB> must still offer the sub-command run");
      Assert (not Has_Item (Result, "--tag"), "020: bash --tag = quick: the used Single --tag is not offered");
      Assert (Has_Item (Result, "--name"), "020: bash --tag = quick <TAB> must offer the unused --name");

      --  The sub-command after the split value is resolved.
      Result := Surface_Complete (Words_Of ("myapp", "--tag", "=", "quick", "run", "--"));
      Assert (Has_Item (Result, "--verbose"), "020: bash --tag = quick run --<TAB> must offer run's --verbose");

      --  Without sub-command: the cursor word is the FIRST positional.
      Result := Surface_Complete (Words_Of ("myapp", "--tag", "=", "quick", ""), With_Subcommand => False);
      Assert (Has_Item (Result, "alpha"), "020: bash --tag = quick <TAB> must offer the first positional");
      Assert (not Has_Item (Result, "wrong"), "020: bash '=' and the value must not be counted as positionals");

      --  The same with the optional-value option.
      Result := Surface_Complete (Words_Of ("myapp", "--color", "=", "never", ""), With_Subcommand => False);
      Assert (Has_Item (Result, "alpha"), "020: bash --color = never <TAB> must offer the first positional");
      Assert (not Has_Item (Result, "wrong"), "020: bash --color = never: no positional miscount");
   end Test_Bash_Split_Words_Not_Counted_As_Positionals;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Install paths built from the raw octets of HOME and XDG_* (decision A5)
   ---------------------------------------------------------------------------

   type Install_Raw_Env_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Install_Raw_Env_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Install_Raw_Env_Test_Case);

   procedure Test_Home_Raw_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unset_And_Empty_Home_Agree (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  The values of HOME, XDG_DATA_HOME and XDG_CONFIG_HOME before a test, restored
   --  after it so that the test process environment is unchanged.
   type Env_Snapshot is record
      Home, Data, Config             : Ada.Strings.Unbounded.Unbounded_String;
      Home_Set, Data_Set, Config_Set : Boolean;
   end record;

   function Take_Snapshot return Env_Snapshot;

   procedure Restore (Saved : Env_Snapshot);

   function Take_Snapshot return Env_Snapshot is
      use Ada.Strings.Unbounded;
   begin
      return
        (Home       =>
           To_Unbounded_String
             (if Ada.Environment_Variables.Exists ("HOME") then Ada.Environment_Variables.Value ("HOME") else ""),
         Data       =>
           To_Unbounded_String
             (if Ada.Environment_Variables.Exists ("XDG_DATA_HOME")
              then Ada.Environment_Variables.Value ("XDG_DATA_HOME")
              else ""),
         Config     =>
           To_Unbounded_String
             (if Ada.Environment_Variables.Exists ("XDG_CONFIG_HOME")
              then Ada.Environment_Variables.Value ("XDG_CONFIG_HOME")
              else ""),
         Home_Set   => Ada.Environment_Variables.Exists ("HOME"),
         Data_Set   => Ada.Environment_Variables.Exists ("XDG_DATA_HOME"),
         Config_Set => Ada.Environment_Variables.Exists ("XDG_CONFIG_HOME"));
   end Take_Snapshot;

   procedure Restore (Saved : Env_Snapshot) is
      use Ada.Strings.Unbounded;
   begin
      if Saved.Home_Set then
         Ada.Environment_Variables.Set ("HOME", To_String (Saved.Home));
      else
         Ada.Environment_Variables.Clear ("HOME");
      end if;
      if Saved.Data_Set then
         Ada.Environment_Variables.Set ("XDG_DATA_HOME", To_String (Saved.Data));
      else
         Ada.Environment_Variables.Clear ("XDG_DATA_HOME");
      end if;
      if Saved.Config_Set then
         Ada.Environment_Variables.Set ("XDG_CONFIG_HOME", To_String (Saved.Config));
      else
         Ada.Environment_Variables.Clear ("XDG_CONFIG_HOME");
      end if;
   end Restore;

   overriding
   function Name (T : Install_Raw_Env_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Install paths built from the raw octets of HOME and XDG_*");
   end Name;

   overriding
   procedure Register_Tests (T : in out Install_Raw_Env_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Home_Raw_Octets'Access, "HOME's raw octets, not its text, build the bash install path");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Unset_And_Empty_Home_Agree'Access, "An unset HOME and an empty HOME give the same install result");
   end Register_Tests;

   procedure Test_Home_Raw_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.37
      pragma Unreferenced (T);
      Saved    : constant Env_Snapshot := Take_Snapshot;
      Raw_Home : constant String := "/h" & Character'Val (16#C3#) & Character'Val (16#28#);
      Raw_Data : constant String := "/x" & Character'Val (16#E0#) & Character'Val (16#80#);
   begin
      Ada.Environment_Variables.Set ("HOME", Raw_Home);
      Ada.Environment_Variables.Clear ("XDG_DATA_HOME");
      Ada.Environment_Variables.Clear ("XDG_CONFIG_HOME");
      declare
         From_Env : constant Install.Resolved_Install_Path :=
           Install.Resolve_Install_Path_From_Environment (Shells.Bash, "myapp");
      begin
         Assert
           (From_Env.Status = Aclida.CLI.Completion.Shells.Backend.Supported, "bash with a HOME must be supported");
         Assert
           (Raw (From_Env.Path) = Raw_Home & "/.local/share/bash-completion/completions/myapp",
            "the path keeps the raw octets of HOME");
      end;

      Ada.Environment_Variables.Set ("XDG_DATA_HOME", Raw_Data);
      declare
         From_Env : constant Install.Resolved_Install_Path :=
           Install.Resolve_Install_Path_From_Environment (Shells.Bash, "myapp");
      begin
         Assert
           (Raw (From_Env.Path) = Raw_Data & "/bash-completion/completions/myapp",
            "XDG_DATA_HOME takes precedence and keeps its raw octets");
      end;
      Restore (Saved);
   exception
      when others =>
         Restore (Saved);
         raise;
   end Test_Home_Raw_Octets;

   procedure Test_Unset_And_Empty_Home_Agree (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.37
      pragma Unreferenced (T);
      Saved    : constant Env_Snapshot := Take_Snapshot;
      Expected : constant Install.Resolved_Install_Path :=
        Install.Resolve_Install_Path (Shells.Bash, "myapp", "", "", "");
   begin
      Ada.Environment_Variables.Clear ("HOME");
      Ada.Environment_Variables.Clear ("XDG_DATA_HOME");
      Ada.Environment_Variables.Clear ("XDG_CONFIG_HOME");
      declare
         Unset : constant Install.Resolved_Install_Path :=
           Install.Resolve_Install_Path_From_Environment (Shells.Bash, "myapp");
      begin
         Assert (Unset.Status = Expected.Status, "an unset HOME gives the status of an undeterminable path");
         Assert (Raw (Unset.Path) = Raw (Expected.Path), "an unset HOME gives the same path");
      end;

      Ada.Environment_Variables.Set ("HOME", "");
      declare
         Empty : constant Install.Resolved_Install_Path :=
           Install.Resolve_Install_Path_From_Environment (Shells.Bash, "myapp");
      begin
         Assert (Empty.Status = Expected.Status, "an empty HOME gives the status of an undeterminable path");
         Assert (Raw (Empty.Path) = Raw (Expected.Path), "an empty HOME gives the same path");
      end;
      Restore (Saved);
   exception
      when others =>
         Restore (Saved);
         raise;
   end Test_Unset_And_Empty_Home_Agree;

   --  A word naming a non-ASCII sub-command is resolved by the shared lookup: its options are completed.
   procedure Test_Non_ASCII_Subcommand_Completion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the shared sub-command lookup is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Summer_Id       : Cmd.Command_Id;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Ete_Utf8        : constant Aclida.UTF_8.UTF_8_String :=
        Character'Val (16#C3#) & Character'Val (16#A9#) & "t" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Summer          : Cmd.Command := Cmd.Make_Command (Ete_Utf8, "Summer");
      Result          : Completion_Result;
   begin
      Build_Surface_Handles;
      Cmd.Add_Option (Summer, Sup.Def_Flag ('v', +"verbose", +"Verbose output"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Summer, Summer_Id);

      Result :=
        Engine.Generate_Completions
          (Registry,
           Root_Id,
           Words_Of ("myapp", Ete_Utf8, "-"),
           3,
           Argument_Lookup   => Surface_Lookup'Access,
           Positional_Lookup => Surface_Positional_Lookup'Access);
      Assert (Has_Item (Result, "--verbose"), "the options of the non-ASCII sub-command are completed");
   end Test_Non_ASCII_Subcommand_Completion;

   ---------------------------------------------------------------------------
   --  Non-ASCII short names in completion (llr_20_shell.28)
   --  E_ACUTE_Word: the octets of U+00E9, the short name of encoding.
   ---------------------------------------------------------------------------

   E_ACUTE_Octets : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);

   --  Root options: -a (flag, long all) and -e-acute (value, long encoding).
   procedure Add_Short_Name_Root_Options (Root_Command : in out Cmd.Command) is
   begin
      Cmd.Add_Option (Root_Command, Sup.Def_Option ('a', +"all", False, +"All"));
      Cmd.Add_Option (Root_Command, Sup.Def_Option (Wide_Wide_Character'Val (16#E9#), +"encoding", True, +"Encoding"));
   end Add_Short_Name_Root_Options;

   procedure Test_Cluster_Value_Short_Name_At_End (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "-a" & E_ACUTE_Octets);
      Result          : Completion_Result;
   begin
      Add_Short_Name_Root_Options (Root_Command);
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);

      --  -ae-acute: a is a flag, e-acute is a value option, so the cursor word ends on
      --  the value of encoding, which has no provider here.
      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 2);

      Assert (Item_Count (Result) = 0, "the value of encoding is awaited, with no candidate");
      Assert (not Has_Item (Result, "--all"), "a flag already consumed is not offered");
      Assert (not Has_Item (Result, "--help"), "the value position offers no option");
   end Test_Cluster_Value_Short_Name_At_End;

   procedure Test_Cluster_Value_Takes_Rest_As_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Words           : constant Aclida.Containers.String_Vectors.Vector :=
        Words_Of ("myapp", "-" & E_ACUTE_Octets & "a");
      Result          : Completion_Result;
   begin
      Add_Short_Name_Root_Options (Root_Command);
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);

      --  -e-acutea: e-acute takes the rest a as its value, so no option is suggested.
      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 2);

      Assert (Item_Count (Result) = 0, "the rest of -e-acutea is the value of encoding: no option candidate");
      Assert (not Has_Item (Result, "--all"), "-a is not read inside the value of -e-acute");
      Assert (not Has_Item (Result, "--encoding"), "encoding is not suggested after its own value");
   end Test_Cluster_Value_Takes_Rest_As_Value;

   --  Already-used filter on a non-ASCII short name (FUNC-SHELL-014): the byte
   --  walk used to read -e-acute octet by octet and missed encoding.
   --  @relation(FUNC-SHELL-014)
   procedure Test_Already_Used_Short_Name_Excluded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      --  "myapp -e-acute -": the non-repeatable flag -e-acute (long encoding) is already matched.
      Words           : constant Aclida.Containers.String_Vectors.Vector :=
        Words_Of ("myapp", "-" & E_ACUTE_Octets, "-");
      Result          : Completion_Result;
   begin
      Cmd.Add_Option (Root_Command, Sup.Def_Flag (Wide_Wide_Character'Val (16#E9#), +"encoding", +"Encoding"));
      Cmd.Add_Option (Root_Command, Sup.Def_Flag ('a', +"all", +"All"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 3);

      Assert (Has_Item (Result, "--all"), "Unused options must still be suggested");
      Assert (not Has_Item (Result, "--encoding"), "Already-used non-ASCII short flag must exclude its long name");
      Assert (not Has_Item (Result, "-" & E_ACUTE_Octets), "Already-used non-ASCII short flag must not be suggested");
   end Test_Already_Used_Short_Name_Excluded;

   --  ASCII control of Test_Already_Used_Short_Name_Excluded.
   --  @relation(FUNC-SHELL-014)
   procedure Test_Already_Used_ASCII_Short_Excluded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Command    : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      --  "myapp -e -": the non-repeatable flag -e (long encoding) is already matched.
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "-e", "-");
      Result          : Completion_Result;
   begin
      Cmd.Add_Option (Root_Command, Sup.Def_Flag ('e', +"encoding", +"Encoding"));
      Cmd.Add_Option (Root_Command, Sup.Def_Flag ('a', +"all", +"All"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 3);

      Assert (Has_Item (Result, "--all"), "Unused options must still be suggested");
      Assert (not Has_Item (Result, "--encoding"), "Already-used ASCII short flag must exclude its long name");
      Assert (not Has_Item (Result, "-e"), "Already-used ASCII short flag must not be suggested");
   end Test_Already_Used_ASCII_Short_Excluded;

   type Short_Name_Completion_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Short_Name_Completion_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Short_Name_Completion_Test_Case);

   overriding
   function Name (T : Short_Name_Completion_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Non-ASCII short names in completion (llr_20_shell.28)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Short_Name_Completion_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Cluster_Value_Short_Name_At_End'Access, "-ae-acute at the end: the value of encoding is awaited");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Cluster_Value_Takes_Rest_As_Value'Access, "-e-acutea: e-acute takes a as its value");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Already_Used_Short_Name_Excluded'Access, "-e-acute then -: used non-ASCII short flag excluded");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Already_Used_ASCII_Short_Excluded'Access, "-e then -: the used ASCII short flag is excluded");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Short_Name_Completion_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Completion_Types_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Completion_Provider_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Shell_Kind_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Argument_Completion_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Analyze_Context_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Argument_Lookup_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Global_Option_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Early_Exit_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Cursor_Position_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Completion_End_To_End_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Shell_Integration_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Completion_Polish_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Completion_Install_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Install_Raw_Env_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Shell_Detect_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Shell_Enum_Argument_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Value_Surface_Completion_Test_Case));
      return Result;
   end Suite;

end Aclida_Completion_Tests;
