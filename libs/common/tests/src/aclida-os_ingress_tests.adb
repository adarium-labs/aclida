-------------------------------------------------------------------------------
--  Aclida.OS_Ingress_Tests - Unit Tests for the private OS ingress seam
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Command_Line;
with Ada.Environment_Variables;
with AUnit.Assertions;          use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.OS_Ingress;
with Aclida.OS_Ingress_Decoding;
with Aclida.UTF_8.Substitution;

package body Aclida.OS_Ingress_Tests is

   use AUnit.Test_Cases.Registration;

   type Octet_List is array (Positive range <>) of Natural range 0 .. 255;

   --  Boundaries B (1) .. B (n) of a raw value: the octets consumed by its first k scalars.
   type Bound_List is array (Positive range <>) of Natural;

   --  The String holding the given octets, with lower bound 1.
   function Octets (List : Octet_List) return String;

   function Octets (List : Octet_List) return String is
      Result : String (1 .. List'Length);
   begin
      for Index in List'Range loop
         Result (Index - List'First + 1) := Character'Val (List (Index));
      end loop;
      return Result;
   end Octets;

   --  The number of scalars of S, counted as the octets that are not continuation octets.
   function Scalars_In (S : String) return Natural;

   function Scalars_In (S : String) return Natural is
      Count : Natural := 0;
   begin
      for C of S loop
         if Character'Pos (C) not in 16#80# .. 16#BF# then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Scalars_In;

   --  Asserts the boundaries of Raw: Bounds (k) octets for the first k scalars,
   --  zero for no scalar, and the raw length beyond the last scalar; the scalar
   --  count matches the well-formed text of Raw.
   procedure Check_Boundaries (Raw : String; Bounds : Bound_List; Label : String);

   procedure Check_Boundaries (Raw : String; Bounds : Bound_List; Label : String) is
      use Aclida.OS_Ingress_Decoding;
      Text : constant String := Aclida.UTF_8.Substitution.To_Well_Formed (Raw);
   begin
      Assert (Scalar_Count (Raw) = Bounds'Length, Label & ": the scalar count");
      Assert (Scalars_In (Text) = Scalar_Count (Raw), Label & ": the scalar count matches the text");
      Assert (Octets_Before (Raw, 0) = 0, Label & ": B (0) is zero");
      for K in 1 .. Bounds'Length loop
         Assert
           (Octets_Before (Raw, K) = Bounds (Bounds'First + K - 1),
            Label & ": B (k) for k =" & Natural'Image (K));
      end loop;
      Assert (Octets_Before (Raw, Bounds'Length + 1) = Raw'Length, Label & ": beyond the last scalar");
      Assert (Octets_Before (Raw, Bounds'Length) = Raw'Length, Label & ": the last boundary is the raw length");
   end Check_Boundaries;

   Absent_Name : constant String := "ACLIDA_OS_INGRESS_TEST_ABSENT";
   Empty_Name  : constant String := "ACLIDA_OS_INGRESS_TEST_EMPTY";
   Raw_Name    : constant String := "ACLIDA_OS_INGRESS_TEST_RAW";

   type Ingress_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Ingress_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Ingress_Test_Case);

   procedure Test_Boundaries_Well_Formed (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Boundaries_Ill_Formed (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Boundaries_Ill_Formed_Four_Octet (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Environment_Absent_And_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Environment_Raw_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Argument_Binding (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Ingress_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("OS ingress raw octets and scalar boundaries");
   end Name;

   procedure Register_Tests (T : in out Ingress_Test_Case) is
   begin
      Register_Routine (T, Test_Boundaries_Well_Formed'Access, "Boundaries of well-formed and empty values");
      Register_Routine (T, Test_Boundaries_Ill_Formed'Access, "Boundaries of C3 28, E0 80 80 and ED A0 80");
      Register_Routine
        (T, Test_Boundaries_Ill_Formed_Four_Octet'Access, "Boundaries of a truncated four-octet subpart");
      Register_Routine
        (T, Test_Environment_Absent_And_Empty'Access, "Absent and present-empty environment values differ");
      Register_Routine (T, Test_Environment_Raw_Octets'Access, "Environment values keep their raw octets");
      Register_Routine (T, Test_Argument_Binding'Access, "Argument count and values match Ada.Command_Line");
   end Register_Tests;

   procedure Test_Boundaries_Well_Formed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (boundaries of the well-formed text of a raw value)
      pragma Unreferenced (T);
   begin
      Check_Boundaries (Raw => "", Bounds => Bound_List'(1 .. 0 => 0), Label => "empty");
      Check_Boundaries (Raw => "abc", Bounds => [1, 2, 3], Label => "ASCII");
      Check_Boundaries (Raw => Octets ([16#C3#, 16#A9#]), Bounds => [2], Label => "e with acute accent");
      Check_Boundaries
        (Raw    => Octets ([16#EF#, 16#BF#, 16#BD#, 16#41#]),
         Bounds => [3, 4],
         Label  => "a well-formed U+FFFD then A");
   end Test_Boundaries_Well_Formed;

   procedure Test_Boundaries_Ill_Formed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (one U+FFFD per maximal subpart, boundaries per scalar)
      pragma Unreferenced (T);
   begin
      --  C3 is a lead with no continuation: one subpart of 1 octet, then the ASCII '('.
      Check_Boundaries (Raw => Octets ([16#C3#, 16#28#]), Bounds => [1, 2], Label => "C3 28");
      --  E0 needs A0..BF after it: E0 alone is a subpart, then two lone 80.
      Check_Boundaries (Raw => Octets ([16#E0#, 16#80#, 16#80#]), Bounds => [1, 2, 3], Label => "E0 80 80");
      --  ED is followed by A0, which is outside 80..9F: ED, A0 and 80 are three subparts.
      Check_Boundaries (Raw => Octets ([16#ED#, 16#A0#, 16#80#]), Bounds => [1, 2, 3], Label => "ED A0 80");
      --  A lone 80 in the middle of ASCII.
      Check_Boundaries
        (Raw    => Octets ([16#61#, 16#80#, 16#62#]),
         Bounds => [1, 2, 3],
         Label  => "a lone 80 between ASCII");
   end Test_Boundaries_Ill_Formed;

   procedure Test_Boundaries_Ill_Formed_Four_Octet (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (a truncated sequence is one subpart)
      pragma Unreferenced (T);
   begin
      --  E1 80 at the end is a valid prefix cut short: one subpart of 2 octets.
      Check_Boundaries (Raw => Octets ([16#E1#, 16#80#]), Bounds => [2], Label => "E1 80 at the end");
      --  F0 90 80 then A: one subpart of 3 octets, then A.
      Check_Boundaries
        (Raw    => Octets ([16#F0#, 16#90#, 16#80#, 16#41#]),
         Bounds => [3, 4],
         Label  => "F0 90 80 41");
      --  61, then F1 80 80 (one subpart of 3), then 62.
      Check_Boundaries
        (Raw    => Octets ([16#61#, 16#F1#, 16#80#, 16#80#, 16#62#]),
         Bounds => [1, 4, 5],
         Label  => "a, F1 80 80, b");
   end Test_Boundaries_Ill_Formed_Four_Octet;

   procedure Test_Environment_Absent_And_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (POSIX: a variable is read, absent and present-empty apart)
      pragma Unreferenced (T);
   begin
      Ada.Environment_Variables.Clear (Absent_Name);
      Ada.Environment_Variables.Clear (Empty_Name);
      Assert (not Aclida.OS_Ingress.Environment_Present (Absent_Name), "an unset variable is absent");
      Ada.Environment_Variables.Set (Empty_Name, "");
      Assert (Aclida.OS_Ingress.Environment_Present (Empty_Name), "a variable set to the empty string is present");
      Assert (Aclida.OS_Ingress.Environment_Raw (Empty_Name)'Length = 0, "a present-empty value has no octets");
      Ada.Environment_Variables.Clear (Empty_Name);
      Assert (not Aclida.OS_Ingress.Environment_Present (Empty_Name), "a cleared variable is absent again");
   end Test_Environment_Absent_And_Empty;

   procedure Test_Environment_Raw_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (POSIX: the exact octets of an ill-formed value)
      pragma Unreferenced (T);
      Expected : constant String := Octets ([16#C3#, 16#28#, 16#E0#, 16#80#, 16#80#]);
   begin
      Ada.Environment_Variables.Set (Raw_Name, Expected);
      Assert (Aclida.OS_Ingress.Environment_Present (Raw_Name), "the value is present");
      Assert (Aclida.OS_Ingress.Environment_Raw (Raw_Name)'First = 1, "the raw value starts at 1");
      Assert (Aclida.OS_Ingress.Environment_Raw (Raw_Name) = Expected, "the raw octets are kept exactly");
      Ada.Environment_Variables.Clear (Raw_Name);
   end Test_Environment_Raw_Octets;

   procedure Test_Argument_Binding (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (the process arguments are the raw octets of argv)
      pragma Unreferenced (T);
      Count : constant Natural := Aclida.OS_Ingress.Argument_Count;
   begin
      Assert (Count = Ada.Command_Line.Argument_Count, "the count is the one of Ada.Command_Line");
      for Index in 1 .. Count loop
         Assert
           (Aclida.OS_Ingress.Argument_Raw (Index) = Ada.Command_Line.Argument (Index),
            "argument" & Natural'Image (Index) & " has the octets of Ada.Command_Line");
      end loop;
   end Test_Argument_Binding;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Ingress_Test_Case));
      return Result;
   end Suite;

end Aclida.OS_Ingress_Tests;
