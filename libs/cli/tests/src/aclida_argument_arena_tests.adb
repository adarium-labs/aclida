-------------------------------------------------------------------------------
--  Aclida_Argument_Arena_Tests - Identities and argument arena (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Assertions;
with Ada.Exceptions;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida.UTF_8;

with Aclida.CLI.Argument_Arena;
with Aclida.CLI.Arguments;
with Aclida.CLI.Generic_Identities;
with Aclida.CLI.Identities;
with Aclida.CLI.Value_Source;
with Aclida.CLI.Value_State;

package body Aclida_Argument_Arena_Tests is

   package Arena renames Aclida.CLI.Argument_Arena;
   package Ids renames Aclida.CLI.Identities;
   package VS renames Aclida.CLI.Value_Source;
   package VST renames Aclida.CLI.Value_State;

   use type Arena.Decl_View;
   use type Ids.Root_Identity;

   --  An issuer of three identities: exhaustion is reachable in a test. It
   --  has its own state and type; the framework's issuer is untouched.
   package Small_Ids is new Aclida.CLI.Generic_Identities (Last_Identity => 3);
   use type Small_Ids.Root_Identity;
   use type VS.Value_Source;
   use type VST.Value_State;

   FLAG_SLOT     : constant Arena.Descriptor := (Kind => Arena.Flag_Family, First => 0, Last => 0);
   LEVEL_SLOT    : constant Arena.Descriptor := (Kind => Arena.Integer_Family, First => 0, Last => 9);
   COLOR_SLOT    : constant Arena.Descriptor := (Kind => Arena.Enumeration_Family, First => 0, Last => 2);
   NAME_SLOT     : constant Arena.Descriptor := (Kind => Arena.String_Family, First => 0, Last => 0);
   NEGATIVE_SLOT : constant Arena.Descriptor := (Kind => Arena.Integer_Family, First => -5, Last => -1);

   --  The argument object every Insert copies (the arena owns its copies).
   Sample : constant Aclida.CLI.Arguments.Flag_Access := Aclida.CLI.Arguments.New_Flag (Long_Name => "verbose");

   --  A fresh identity from the issuer.
   function Fresh_Identity return Ids.Root_Identity is
      Id : Ids.Root_Identity;
   begin
      Ids.Issue (Id);
      return Id;
   end Fresh_Identity;

   --  Runs Action and checks that it raises Ada.Assertions.Assertion_Error
   --  with exactly Message.
   procedure Expect_Assertion_Error (Action : access procedure; Message : String; Label : String) is
   begin
      Action.all;
      Assert (False, Label & ": expected Assertion_Error, none raised");
   exception
      when E : Ada.Assertions.Assertion_Error =>
         Assert
           (Ada.Exceptions.Exception_Message (E) = Message,
            Label & ": unexpected message """ & Ada.Exceptions.Exception_Message (E) & """");
   end Expect_Assertion_Error;

   ---------------------------------------------------------------------------
   --  Identities
   ---------------------------------------------------------------------------

   procedure Test_Issue_Strictly_Increasing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      First_Id  : constant Ids.Root_Identity := Fresh_Identity;
      Second_Id : constant Ids.Root_Identity := Fresh_Identity;
   begin
      Assert (First_Id /= Ids.NO_IDENTITY, "an issued identity is never NO_IDENTITY");
      Assert (Second_Id = First_Id + 1, "Issue delivers the last identity plus one");
      pragma Compile_Time_Error (Ids.MAX_IDENTITY /= Ids.Root_Identity'Last, "MAX_IDENTITY is Root_Identity'Last");
      pragma Compile_Time_Error (Ids.MAX_IDENTITY /= 2**63 - 1, "the framework's issuer delivers up to 2 ** 63 - 1");
   end Test_Issue_Strictly_Increasing;

   procedure Test_Exhausted_Issuer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Issued  : array (1 .. 3) of Small_Ids.Root_Identity;
      Last_Id : Small_Ids.Root_Identity := Small_Ids.NO_IDENTITY;

      procedure Issue_One_More is
         Id : Small_Ids.Root_Identity;
      begin
         Small_Ids.Issue (Id);
         Last_Id := Id;
      end Issue_One_More;
   begin
      pragma Compile_Time_Error (Small_Ids.MAX_IDENTITY /= 3, "the small issuer delivers up to 3");
      for K in Issued'Range loop
         Small_Ids.Issue (Issued (K));
         Assert (Issued (K) = Small_Ids.Root_Identity (K), "identity" & K'Image & " issued in order");
      end loop;
      Expect_Assertion_Error
        (Issue_One_More'Access,
         "Identities.Issue: the root identities are exhausted (MAX_IDENTITY issued)",
         "exhausted issuer");
      Expect_Assertion_Error (Issue_One_More'Access, Small_Ids.EXHAUSTED_MESSAGE, "still exhausted, never wraps");
      Assert (Last_Id = Small_Ids.NO_IDENTITY, "an exhausted issuer delivers no identity");
   end Test_Exhausted_Issuer;

   ---------------------------------------------------------------------------
   --  Descriptors and capacity function
   ---------------------------------------------------------------------------

   procedure Test_Descriptor_Rules (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
   begin
      Assert (not Arena.Is_Valid_Descriptor (Arena.NO_DESCRIPTOR), "NO_DESCRIPTOR is not insertable");
      Assert (Arena.Is_Valid_Descriptor (FLAG_SLOT), "flag (0, 0)");
      Assert
        (not Arena.Is_Valid_Descriptor ((Kind => Arena.Flag_Family, First => 0, Last => 1)),
         "flag with bounds other than (0, 0)");
      Assert (Arena.Is_Valid_Descriptor (LEVEL_SLOT), "integer 0 .. 9");
      Assert (Arena.Is_Valid_Descriptor ((Kind => Arena.Integer_Family, First => 4, Last => 4)), "integer 4 .. 4");
      Assert
        (not Arena.Is_Valid_Descriptor ((Kind => Arena.Integer_Family, First => 5, Last => 4)),
         "integer with empty bounds");
      Assert (Arena.Is_Valid_Descriptor (COLOR_SLOT), "enumeration positions 0 .. 2");
      Assert (Arena.Is_Valid_Descriptor (NAME_SLOT), "string (0, 0)");
      Assert
        (not Arena.Is_Valid_Descriptor ((Kind => Arena.String_Family, First => 1, Last => 1)),
         "string with bounds other than (0, 0)");
   end Test_Descriptor_Rules;

   procedure Test_Consistent_State_Rules (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      use Arena;
   begin
      Assert (Is_Consistent_State (Integer_Family, VST.Absent, VS.Unset), "Absent x Unset");
      Assert (Is_Consistent_State (Integer_Family, VST.Absent, VS.Environment), "Absent x Environment");
      Assert (Is_Consistent_State (Integer_Family, VST.Absent, VS.Default), "Absent x Default");
      Assert (Is_Consistent_State (Integer_Family, VST.Absent, VS.Configuration_Provider), "Absent x Provider");
      Assert (not Is_Consistent_State (Integer_Family, VST.Absent, VS.CLI), "Absent x CLI");
      Assert (Is_Consistent_State (String_Family, VST.Bare, VS.CLI), "Bare x CLI");
      Assert (Is_Consistent_State (String_Family, VST.Empty, VS.CLI), "Empty x CLI");
      Assert (Is_Consistent_State (String_Family, VST.Given, VS.CLI), "Given x CLI");
      Assert (not Is_Consistent_State (String_Family, VST.Given, VS.Environment), "Given x Environment");
      Assert (not Is_Consistent_State (String_Family, VST.Bare, VS.Unset), "Bare x Unset");
      Assert (Is_Consistent_State (Flag_Family, VST.Given, VS.CLI), "flag Given x CLI");
      Assert (not Is_Consistent_State (Flag_Family, VST.Bare, VS.CLI), "flag Bare");
      Assert (not Is_Consistent_State (Flag_Family, VST.Empty, VS.CLI), "flag Empty");
   end Test_Consistent_State_Rules;

   procedure Test_Next_Capacity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
   begin
      pragma Compile_Time_Error (Arena.MAX_ARGUMENTS /= 256, "these tests assume the default Max_Arguments (256)");
      Assert (Arena.Next_Capacity (0) = 4, "an empty table gets INITIAL_SLOTS");
      Assert (Arena.Next_Capacity (4) = 8, "4 doubles to 8");
      Assert (Arena.Next_Capacity (64) = 128, "64 doubles to 128");
      Assert (Arena.Next_Capacity (128) = 256, "128 doubles to 256");
      Assert (Arena.Next_Capacity (129) = 256, "past MAX_ARGUMENTS / 2 the capacity is MAX_ARGUMENTS");
      Assert (Arena.Next_Capacity (255) = 256, "255 grows to MAX_ARGUMENTS");
   end Test_Next_Capacity;

   ---------------------------------------------------------------------------
   --  Lifecycle and growth
   ---------------------------------------------------------------------------

   procedure Test_Default_And_Open (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Values : Arena.Arena;
      Never  : Arena.Slot_Reference;
      Id     : constant Ids.Root_Identity := Fresh_Identity;
   begin
      Assert (Arena.Is_Reclaimed (Values), "a declared arena is reclaimed");
      Assert (Arena.Identity (Values) = Ids.NO_IDENTITY, "a declared arena is not open");
      Assert (Arena.Count (Values) = 0 and then Arena.Capacity (Values) = 0, "a declared arena is empty");
      Assert (not Arena.Owns (Arena.View (Values), Never, FLAG_SLOT), "a declared arena owns nothing");

      Arena.Open (Values);
      Assert (Arena.Identity (Values) = Id + 1, "Open issues the next identity itself");
      Assert (Arena.Count (Values) = 0, "an opened arena has no argument");
      Assert (Arena.Capacity (Values) = 0, "Open allocates nothing");
      Assert (Arena.Is_Reclaimed (Values), "an opened arena owns no heap object yet");
      Assert
        (Arena.View (Values) = (Identity => Id + 1, Count => 0, Descriptors => [others => Arena.NO_DESCRIPTOR]),
         "the view of an opened arena");
      Assert (not Arena.Owns (Arena.View (Values), Never, FLAG_SLOT), "the default reference is never owned");
      Arena.Clear (Values);
   end Test_Default_And_Open;

   procedure Test_Lifecycle_Preconditions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Values : Arena.Arena;
      Ref    : Arena.Slot_Reference;

      procedure Insert_Before_Open is
      begin
         Arena.Insert (Values, Sample.all, FLAG_SLOT, Ref);
      end Insert_Before_Open;

      procedure Open_Again is
      begin
         Arena.Open (Values);
      end Open_Again;

      procedure Insert_Invalid_Descriptor is
      begin
         Arena.Insert (Values, Sample.all, (Kind => Arena.Integer_Family, First => 5, Last => 4), Ref);
      end Insert_Invalid_Descriptor;
   begin
      Expect_Assertion_Error (Insert_Before_Open'Access, Arena.NOT_OPEN_MESSAGE, "insert into a closed arena");
      Assert (Arena.Identity (Values) = Ids.NO_IDENTITY, "the rejected call left the arena closed");
      Arena.Open (Values);
      Arena.Insert (Values, Sample.all, FLAG_SLOT, Ref);
      Expect_Assertion_Error (Open_Again'Access, Arena.NOT_RECLAIMED_MESSAGE, "open an arena that owns objects");
      Expect_Assertion_Error
        (Insert_Invalid_Descriptor'Access, Arena.INVALID_DESCRIPTOR_MESSAGE, "insert with an invalid descriptor");
      Assert (Arena.Count (Values) = 1, "the rejected calls changed nothing");
      Arena.Clear (Values);
   end Test_Lifecycle_Preconditions;

   procedure Test_Growth_And_Cap (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      type Reference_Array is array (Arena.Argument_Index) of Arena.Slot_Reference;
      Values     : Arena.Arena;
      References : Reference_Array;
      Before     : Arena.Decl_View;

      procedure Grow_Past_Cap is
         Unused : Arena.Argument_Count;
      begin
         Unused := Arena.Next_Capacity (Arena.Capacity (Values));
         Assert (Unused = 0, "unreachable");
      end Grow_Past_Cap;

      procedure Insert_One_Too_Many is
         Extra : Arena.Slot_Reference;
      begin
         Arena.Insert (Values, Sample.all, FLAG_SLOT, Extra);
         References (1) := Extra;
      end Insert_One_Too_Many;

      function Expected_Capacity (Inserted : Positive) return Natural
      is (if Inserted <= 4
          then 4
          elsif Inserted <= 8
          then 8
          elsif Inserted <= 16
          then 16
          elsif Inserted <= 32
          then 32
          elsif Inserted <= 64
          then 64
          elsif Inserted <= 128
          then 128
          else 256);
   begin
      Arena.Open (Values);
      for K in Arena.Argument_Index loop
         Before := Arena.View (Values);
         Arena.Insert (Values, Sample.all, (if K mod 2 = 0 then FLAG_SLOT else LEVEL_SLOT), References (K));
         pragma Assert (Arena.Extends (Arena.View (Values), Before));
         Assert (Arena.Count (Values) = K, "count after insert" & K'Image);
         Assert
           (Arena.Capacity (Values) = Expected_Capacity (K),
            "capacity after insert" & K'Image & ":" & Arena.Capacity (Values)'Image);
      end loop;
      --  Every reference is still owned with its own descriptor after the six
      --  growth steps, and only with it.
      for K in Arena.Argument_Index loop
         Assert
           (Arena.Owns (Arena.View (Values), References (K), (if K mod 2 = 0 then FLAG_SLOT else LEVEL_SLOT)),
            "reference" & K'Image & " owned after growth");
         Assert
           (not Arena.Owns (Arena.View (Values), References (K), (if K mod 2 = 0 then LEVEL_SLOT else FLAG_SLOT)),
            "reference" & K'Image & " not owned with another descriptor");
      end loop;
      Expect_Assertion_Error (Insert_One_Too_Many'Access, Arena.FULL_MESSAGE, "insert past MAX_ARGUMENTS");
      Assert (Arena.Count (Values) = Arena.MAX_ARGUMENTS, "a rejected insert leaves the count");
      Assert (Arena.Capacity (Values) = Arena.MAX_ARGUMENTS, "the capacity is capped by MAX_ARGUMENTS");
      Expect_Assertion_Error (Grow_Past_Cap'Access, Arena.CAPACITY_MESSAGE, "Next_Capacity at MAX_ARGUMENTS");
      Arena.Clear (Values);
      Assert (Arena.Is_Reclaimed (Values), "Clear frees the table");
      Assert (Arena.Identity (Values) = Ids.NO_IDENTITY, "Clear closes the arena");
      Assert (Arena.Count (Values) = 0 and then Arena.Capacity (Values) = 0, "a cleared arena is empty");
   end Test_Growth_And_Cap;

   --  A filled string slot survives the growth of the table: Grow moves every slot (Move_Slot, whose
   --  postcondition compares the stored texts), and the texts and raw octets are read back through the
   --  reference taken before the growth.
   procedure Test_String_Slot_Kept_Across_Growth (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Values   : Arena.Arena;
      Name     : Arena.Slot_Reference;
      Fillers  : array (1 .. 4) of Arena.Slot_Reference;
      --  "café ✓"
      Accented : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & " "
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      --  FF 41: the octet FF is replaced by one U+FFFD
      Bad      : constant String := Character'Val (16#FF#) & "A";
      Replaced : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#) & "A";
   begin
      Arena.Open (Values);
      Arena.Insert (Values, Sample.all, NAME_SLOT, Name);
      Arena.Append_Text (Values, Name, NAME_SLOT, Accented, Accented);
      Arena.Append_Text (Values, Name, NAME_SLOT, Replaced, Bad);
      for K in 1 .. 3 loop
         Arena.Insert (Values, Sample.all, FLAG_SLOT, Fillers (K));
      end loop;
      Assert (Arena.Capacity (Values) = 4, "the table is full before the fifth insertion");
      Arena.Insert (Values, Sample.all, FLAG_SLOT, Fillers (4));
      Assert (Arena.Capacity (Values) = 8, "the fifth insertion grew the table");
      Assert (Arena.Owns (Arena.View (Values), Name, NAME_SLOT), "the string slot is still owned after growth");
      Assert (Arena.Value_Count (Values, Name, NAME_SLOT) = 2, "both values survive the growth");
      Assert (Arena.Text_At (Values, Name, NAME_SLOT, 1) = Accented, "the non-ASCII text survives the growth");
      Assert (Arena.Raw_At (Values, Name, NAME_SLOT, 1) = Accented, "its raw value survives the growth");
      Assert (not Arena.Has_Raw_Copy (Values, Name, NAME_SLOT, 1), "its raw copy flag survives the growth");
      Assert (Arena.Text_At (Values, Name, NAME_SLOT, 2) = Replaced, "the replacement text survives the growth");
      Assert (Arena.Raw_At (Values, Name, NAME_SLOT, 2) = Bad, "the ill-formed octets survive the growth");
      Assert (Arena.Has_Raw_Copy (Values, Name, NAME_SLOT, 2), "the raw copy flag of ill-formed octets survives");
      Arena.Clear (Values);
   end Test_String_Slot_Kept_Across_Growth;

   procedure Test_Stale_Reference_After_Reinitialization (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Values     : Arena.Arena;
      Old, Fresh : Arena.Slot_Reference;
      Seen       : VST.Value_State := VST.Given;
      First_Life : Ids.Root_Identity;

      procedure Read_Old is
      begin
         Seen := Arena.State (Values, Old, FLAG_SLOT);
      end Read_Old;

      procedure Write_Old is
      begin
         Arena.Set_Occurrence (Values, Old, FLAG_SLOT, VST.Given, VS.CLI);
      end Write_Old;
   begin
      Arena.Open (Values);
      First_Life := Arena.Identity (Values);
      Arena.Insert (Values, Sample.all, FLAG_SLOT, Old);
      Arena.Clear (Values);
      Arena.Open (Values);
      Assert (Arena.Identity (Values) = First_Life + 1, "a re-opened arena gets the next identity");
      Arena.Insert (Values, Sample.all, FLAG_SLOT, Fresh);   --  the same slot 1, the same descriptor
      Assert (Arena.Owns (Arena.View (Values), Fresh, FLAG_SLOT), "the new reference is owned");
      Assert (not Arena.Owns (Arena.View (Values), Old, FLAG_SLOT), "the reference of the earlier life is not owned");
      Expect_Assertion_Error (Read_Old'Access, Arena.NOT_OWNED_MESSAGE, "stale read");
      Expect_Assertion_Error (Write_Old'Access, Arena.NOT_OWNED_MESSAGE, "stale write");
      Assert (Seen = VST.Given, "the rejected read delivered nothing");
      Assert (Arena.State (Values, Fresh, FLAG_SLOT) = VST.Absent, "the rejected write changed nothing");
      Arena.Clear (Values);
   end Test_Stale_Reference_After_Reinitialization;

   procedure Test_Foreign_Reference (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Mine, Other         : Arena.Arena;
      Mine_Ref, Other_Ref : Arena.Slot_Reference;
      Seen                : Arena.Value_Count_Range := 7;

      procedure Read_Foreign is
      begin
         Seen := Arena.Value_Count (Mine, Other_Ref, LEVEL_SLOT);
      end Read_Foreign;

      procedure Append_Foreign is
      begin
         Arena.Append_Number (Mine, Other_Ref, LEVEL_SLOT, 3);
      end Append_Foreign;
   begin
      Arena.Open (Mine);
      Arena.Open (Other);
      Assert
        (Arena.Identity (Other) = Arena.Identity (Mine) + 1,
         "two arenas opened one after the other get different identities");
      Arena.Insert (Mine, Sample.all, LEVEL_SLOT, Mine_Ref);
      Arena.Insert (Other, Sample.all, LEVEL_SLOT, Other_Ref);   --  same index, same descriptor
      Assert (Arena.Owns (Arena.View (Other), Other_Ref, LEVEL_SLOT), "owned by its own arena");
      Assert (not Arena.Owns (Arena.View (Mine), Other_Ref, LEVEL_SLOT), "not owned by another arena");
      Assert (not Arena.Owns (Arena.View (Other), Mine_Ref, LEVEL_SLOT), "nor the other way round");
      Expect_Assertion_Error (Read_Foreign'Access, Arena.NOT_OWNED_MESSAGE, "foreign read");
      Expect_Assertion_Error (Append_Foreign'Access, Arena.NOT_OWNED_MESSAGE, "foreign append");
      Assert (Seen = 7, "the rejected read delivered nothing");
      Assert (Arena.Value_Count (Mine, Mine_Ref, LEVEL_SLOT) = 0, "the rejected append changed nothing");
      Arena.Clear (Mine);
      Arena.Clear (Other);
   end Test_Foreign_Reference;

   procedure Test_Reference_Beyond_View_Count (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Values : Arena.Arena;
      Before : Arena.Decl_View;
      Ref    : Arena.Slot_Reference;
   begin
      Arena.Open (Values);
      Before := Arena.View (Values);   --  the snapshot taken before the Insert: Count = 0
      Assert (Before.Identity = Arena.Identity (Values), "the snapshot carries the arena's identity");
      Assert (Before.Count = 0, "the snapshot declares no slot");
      Arena.Insert (Values, Sample.all, FLAG_SLOT, Ref);   --  Ref: this identity, index 1
      Assert (Arena.Owns (Arena.View (Values), Ref, FLAG_SLOT), "the current view owns the new reference");
      Assert
        (not Arena.Owns (Before, Ref, FLAG_SLOT),
         "a view taken before the Insert does not own it: same identity, index beyond its Count");
      Arena.Clear (Values);
   end Test_Reference_Beyond_View_Count;

   procedure Test_Foreign_Reference_Every_Operation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Mine, Other             : Arena.Arena;
      Mine_Name, Mine_Level   : Arena.Slot_Reference;
      Other_Name, Other_Level : Arena.Slot_Reference;

      procedure Source_Foreign is
         Unused : VS.Value_Source;
      begin
         Unused := Arena.Source (Mine, Other_Level, LEVEL_SLOT);
         Assert (Unused = VS.Default, "unreachable");
      end Source_Foreign;

      procedure Number_At_Foreign is
         Unused : Arena.Number;
      begin
         Unused := Arena.Number_At (Mine, Other_Level, LEVEL_SLOT, 1);
         Assert (Unused = -1, "unreachable");
      end Number_At_Foreign;

      procedure Text_At_Foreign is
         Unused : constant Aclida.UTF_8.UTF_8_String := Arena.Text_At (Mine, Other_Name, NAME_SLOT, 1);
      begin
         Assert (Unused = "unreachable", "unreachable");
      end Text_At_Foreign;

      procedure Append_Text_Foreign is
      begin
         Arena.Append_Text (Mine, Other_Name, NAME_SLOT, "x", "x");
      end Append_Text_Foreign;

      procedure Clear_Values_Foreign is
      begin
         Arena.Clear_Values (Mine, Other_Name, NAME_SLOT);
      end Clear_Values_Foreign;
   begin
      Arena.Open (Mine);
      Arena.Open (Other);
      --  The same descriptors at the same indices (1 and 2) in both arenas.
      Arena.Insert (Mine, Sample.all, NAME_SLOT, Mine_Name);
      Arena.Insert (Mine, Sample.all, LEVEL_SLOT, Mine_Level);
      Arena.Insert (Other, Sample.all, NAME_SLOT, Other_Name);
      Arena.Insert (Other, Sample.all, LEVEL_SLOT, Other_Level);
      Arena.Append_Text (Mine, Mine_Name, NAME_SLOT, "kept", "kept");
      Arena.Append_Number (Mine, Mine_Level, LEVEL_SLOT, 2);
      Arena.Append_Text (Other, Other_Name, NAME_SLOT, "other", "other");
      Arena.Append_Number (Other, Other_Level, LEVEL_SLOT, 8);
      Expect_Assertion_Error (Source_Foreign'Access, Arena.NOT_OWNED_MESSAGE, "foreign Source");
      Expect_Assertion_Error (Number_At_Foreign'Access, Arena.NOT_OWNED_MESSAGE, "foreign Number_At");
      Expect_Assertion_Error (Text_At_Foreign'Access, Arena.NOT_OWNED_MESSAGE, "foreign Text_At");
      Expect_Assertion_Error (Append_Text_Foreign'Access, Arena.NOT_OWNED_MESSAGE, "foreign Append_Text");
      Expect_Assertion_Error (Clear_Values_Foreign'Access, Arena.NOT_OWNED_MESSAGE, "foreign Clear_Values");
      Assert (Arena.Value_Count (Mine, Mine_Name, NAME_SLOT) = 1, "the rejected calls changed nothing");
      Assert (Arena.Text_At (Mine, Mine_Name, NAME_SLOT, 1) = "kept", "mine keeps its string");
      Assert (Arena.Number_At (Mine, Mine_Level, LEVEL_SLOT, 1) = 2, "mine keeps its number");
      Arena.Clear (Mine);
      Arena.Clear (Other);
   end Test_Foreign_Reference_Every_Operation;

   procedure Test_Wrong_Descriptor (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Values : Arena.Arena;
      Ref    : Arena.Slot_Reference;
      Seen   : VS.Value_Source := VS.Default;

      procedure Read_As_Other_Bounds is
      begin
         Seen := Arena.Source (Values, Ref, (Kind => Arena.Integer_Family, First => 0, Last => 8));
      end Read_As_Other_Bounds;
   begin
      Arena.Open (Values);
      Arena.Insert (Values, Sample.all, LEVEL_SLOT, Ref);
      Assert
        (not Arena.Owns (Arena.View (Values), Ref, (Kind => Arena.Integer_Family, First => 0, Last => 8)),
         "a reference is owned only with the descriptor of its slot");
      Assert (not Arena.Owns (Arena.View (Values), Ref, COLOR_SLOT), "nor with another family");
      Expect_Assertion_Error (Read_As_Other_Bounds'Access, Arena.NOT_OWNED_MESSAGE, "read with other bounds");
      Assert (Seen = VS.Default, "the rejected read delivered nothing");
      Arena.Clear (Values);
   end Test_Wrong_Descriptor;

   ---------------------------------------------------------------------------
   --  Value state per family
   ---------------------------------------------------------------------------

   procedure Test_Flag_State (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Values : Arena.Arena;
      Flag   : Arena.Slot_Reference;

      procedure Set_Bare is
      begin
         Arena.Set_Occurrence (Values, Flag, FLAG_SLOT, VST.Bare, VS.CLI);
      end Set_Bare;
   begin
      Arena.Open (Values);
      Arena.Insert (Values, Sample.all, FLAG_SLOT, Flag);
      Assert (Arena.State (Values, Flag, FLAG_SLOT) = VST.Absent, "a new flag is Absent");
      Assert (Arena.Source (Values, Flag, FLAG_SLOT) = VS.Unset, "a new flag is Unset");
      Assert (Arena.Value_Count (Values, Flag, FLAG_SLOT) = 0, "a flag holds no value");
      Arena.Set_Occurrence (Values, Flag, FLAG_SLOT, VST.Given, VS.CLI);
      Assert (Arena.State (Values, Flag, FLAG_SLOT) = VST.Given, "flag Given");
      Assert (Arena.Source (Values, Flag, FLAG_SLOT) = VS.CLI, "flag from the command line");
      Assert (Arena.Value_Count (Values, Flag, FLAG_SLOT) = 0, "a given flag holds no value");
      Arena.Set_Occurrence (Values, Flag, FLAG_SLOT, VST.Absent, VS.Environment);
      Assert (Arena.State (Values, Flag, FLAG_SLOT) = VST.Absent, "flag bound from the environment is Absent");
      Assert (Arena.Source (Values, Flag, FLAG_SLOT) = VS.Environment, "flag from the environment");
      Expect_Assertion_Error (Set_Bare'Access, Arena.INCONSISTENT_STATE_MESSAGE, "a flag is never Bare");
      Assert (Arena.State (Values, Flag, FLAG_SLOT) = VST.Absent, "the rejected update changed nothing");
      Arena.Clear (Values);
   end Test_Flag_State;

   procedure Test_Integer_List (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Values   : Arena.Arena;
      Level    : Arena.Slot_Reference;
      Negative : Arena.Slot_Reference;
      Before   : Arena.Decl_View;

      procedure Append_Out_Of_Bounds is
      begin
         Arena.Append_Number (Values, Level, LEVEL_SLOT, 10);
      end Append_Out_Of_Bounds;

      procedure Read_Past_Count is
         Unused : Arena.Number;
      begin
         Unused := Arena.Number_At (Values, Level, LEVEL_SLOT, 4);
         Assert (Unused = -1, "unreachable");
      end Read_Past_Count;

      procedure Set_Given_From_Environment is
      begin
         Arena.Set_Occurrence (Values, Level, LEVEL_SLOT, VST.Given, VS.Environment);
      end Set_Given_From_Environment;
   begin
      Arena.Open (Values);
      Arena.Insert (Values, Sample.all, LEVEL_SLOT, Level);
      Arena.Insert (Values, Sample.all, NEGATIVE_SLOT, Negative);
      Before := Arena.View (Values);
      Arena.Append_Number (Values, Level, LEVEL_SLOT, 3);
      Arena.Append_Number (Values, Level, LEVEL_SLOT, 9);
      Arena.Append_Number (Values, Level, LEVEL_SLOT, 0);
      Arena.Set_Occurrence (Values, Level, LEVEL_SLOT, VST.Given, VS.CLI);
      Arena.Append_Number (Values, Negative, NEGATIVE_SLOT, -5);
      Assert (Arena.View (Values) = Before, "recording values never changes the view");
      Assert (Arena.Value_Count (Values, Level, LEVEL_SLOT) = 3, "three occurrences recorded");
      Assert (Arena.Number_At (Values, Level, LEVEL_SLOT, 1) = 3, "first value");
      Assert (Arena.Number_At (Values, Level, LEVEL_SLOT, 2) = 9, "second value (upper bound)");
      Assert (Arena.Number_At (Values, Level, LEVEL_SLOT, 3) = 0, "third value (lower bound)");
      Assert (Arena.State (Values, Level, LEVEL_SLOT) = VST.Given, "state Given");
      Assert (Arena.Source (Values, Level, LEVEL_SLOT) = VS.CLI, "source CLI");
      Assert (Arena.Value_Count (Values, Negative, NEGATIVE_SLOT) = 1, "the other slot keeps its own list");
      Assert (Arena.Number_At (Values, Negative, NEGATIVE_SLOT, 1) = -5, "negative bounds");
      Assert (Arena.State (Values, Negative, NEGATIVE_SLOT) = VST.Absent, "the other slot keeps its state");
      Expect_Assertion_Error (Append_Out_Of_Bounds'Access, Arena.OUT_OF_BOUNDS_MESSAGE, "a value outside the bounds");
      Expect_Assertion_Error (Read_Past_Count'Access, Arena.POSITION_MESSAGE, "a position past the count");
      Expect_Assertion_Error
        (Set_Given_From_Environment'Access, Arena.INCONSISTENT_STATE_MESSAGE, "Given with a source other than CLI");
      Assert (Arena.Value_Count (Values, Level, LEVEL_SLOT) = 3, "the rejected calls changed nothing");

      --  A Last_Wins replacement empties the list and keeps the state.
      Arena.Clear_Values (Values, Level, LEVEL_SLOT);
      Assert (Arena.Value_Count (Values, Level, LEVEL_SLOT) = 0, "Clear_Values empties the list");
      Assert (Arena.State (Values, Level, LEVEL_SLOT) = VST.Given, "Clear_Values keeps the state");
      Assert (Arena.Source (Values, Level, LEVEL_SLOT) = VS.CLI, "Clear_Values keeps the source");
      Arena.Append_Number (Values, Level, LEVEL_SLOT, 5);
      Assert (Arena.Number_At (Values, Level, LEVEL_SLOT, 1) = 5, "the replacing value");
      Arena.Clear (Values);
   end Test_Integer_List;

   procedure Test_Enumeration_Position (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      type Color is (Red, Green, Blue);
      Values : Arena.Arena;
      Choice : Arena.Slot_Reference;

      procedure Append_Past_Last_Position is
      begin
         Arena.Append_Number (Values, Choice, COLOR_SLOT, Color'Pos (Color'Last) + 1);
      end Append_Past_Last_Position;
   begin
      Arena.Open (Values);
      Arena.Insert (Values, Sample.all, COLOR_SLOT, Choice);
      Arena.Append_Number (Values, Choice, COLOR_SLOT, Color'Pos (Red));
      Arena.Append_Number (Values, Choice, COLOR_SLOT, Color'Pos (Blue));
      Arena.Set_Occurrence (Values, Choice, COLOR_SLOT, VST.Given, VS.CLI);
      Assert (Arena.Value_Count (Values, Choice, COLOR_SLOT) = 2, "two positions");
      Assert
        (Color'Val (Arena.Number_At (Values, Choice, COLOR_SLOT, 1)) = Red, "the first position converts back to Red");
      Assert
        (Color'Val (Arena.Number_At (Values, Choice, COLOR_SLOT, 2)) = Blue,
         "the second position converts back to Blue");
      Assert (Color'Pos (Green) in COLOR_SLOT.First .. COLOR_SLOT.Last, "every literal is within the bounds");
      Expect_Assertion_Error
        (Append_Past_Last_Position'Access, Arena.OUT_OF_BOUNDS_MESSAGE, "a position past the last literal");
      Arena.Clear (Values);
   end Test_Enumeration_Position;

   procedure Test_String_List (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Values : Arena.Arena;
      Name   : Arena.Slot_Reference;
      Level  : Arena.Slot_Reference;

      procedure Append_Text_To_Integer is
      begin
         Arena.Append_Text (Values, Level, LEVEL_SLOT, "x", "x");
      end Append_Text_To_Integer;

      procedure Append_Number_To_String is
      begin
         Arena.Append_Number (Values, Name, NAME_SLOT, 1);
      end Append_Number_To_String;

      procedure Read_Number_Of_String is
         Unused : Arena.Number;
      begin
         Unused := Arena.Number_At (Values, Name, NAME_SLOT, 1);
         Assert (Unused = -1, "unreachable");
      end Read_Number_Of_String;

      procedure Read_Text_Of_Integer is
         Unused : constant Aclida.UTF_8.UTF_8_String := Arena.Text_At (Values, Level, LEVEL_SLOT, 1);
      begin
         Assert (Unused = "unreachable", "unreachable");
      end Read_Text_Of_Integer;

      procedure Read_Text_Past_Count is
         Unused : constant Aclida.UTF_8.UTF_8_String := Arena.Text_At (Values, Name, NAME_SLOT, 4);
      begin
         Assert (Unused = "unreachable", "unreachable");
      end Read_Text_Past_Count;
   begin
      Arena.Open (Values);
      Arena.Insert (Values, Sample.all, NAME_SLOT, Name);
      Arena.Insert (Values, Sample.all, LEVEL_SLOT, Level);
      Arena.Append_Text (Values, Name, NAME_SLOT, "alpha", "alpha");
      Arena.Append_Text (Values, Name, NAME_SLOT, "", "");
      Arena.Append_Text (Values, Name, NAME_SLOT, "gamma", "gamma");
      Arena.Set_Occurrence (Values, Name, NAME_SLOT, VST.Given, VS.CLI);
      Assert (Arena.Value_Count (Values, Name, NAME_SLOT) = 3, "three strings recorded");
      Assert (Arena.Text_At (Values, Name, NAME_SLOT, 1) = "alpha", "first string");
      Assert (Arena.Text_At (Values, Name, NAME_SLOT, 2) = "", "an empty string is a value");
      Assert (Arena.Text_At (Values, Name, NAME_SLOT, 3) = "gamma", "third string");
      Assert (Arena.Value_Count (Values, Level, LEVEL_SLOT) = 0, "the integer slot holds no string");
      Expect_Assertion_Error
        (Append_Text_To_Integer'Access, Arena.WRONG_FAMILY_MESSAGE, "a string into an integer slot");
      Expect_Assertion_Error
        (Append_Number_To_String'Access, Arena.WRONG_FAMILY_MESSAGE, "a number into a string slot");
      Expect_Assertion_Error
        (Read_Number_Of_String'Access, Arena.WRONG_FAMILY_MESSAGE, "a number read of a string slot");
      Expect_Assertion_Error
        (Read_Text_Of_Integer'Access, Arena.WRONG_FAMILY_MESSAGE, "a string read of an integer slot");
      Expect_Assertion_Error (Read_Text_Past_Count'Access, Arena.POSITION_MESSAGE, "a string position past the count");
      Assert (Arena.Value_Count (Values, Name, NAME_SLOT) = 3, "the rejected calls changed nothing");
      Arena.Clear (Values);
   end Test_String_List;

   --  A raw copy is stored only when the ingress replaced something (ADR-0045 section 4).
   procedure Test_Raw_Copy_Only_When_Replaced (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Values        : Arena.Arena;
      Name          : Arena.Slot_Reference;
      --  "caf" then a lone lead octet E9 then ".txt": replaced by one U+FFFD.
      Bad_Octets    : constant String := "caf" & Character'Val (16#E9#) & ".txt";
      Replaced_Text : constant String :=
        "caf" & Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#) & ".txt";
   begin
      Arena.Open (Values);
      Arena.Insert (Values, Sample.all, NAME_SLOT, Name);
      Arena.Append_Text (Values, Name, NAME_SLOT, "plain", "plain");
      Arena.Append_Text (Values, Name, NAME_SLOT, Replaced_Text, Bad_Octets);
      Assert (not Arena.Has_Raw_Copy (Values, Name, NAME_SLOT, 1), "an unreplaced value stores no raw copy");
      Assert (Arena.Raw_At (Values, Name, NAME_SLOT, 1) = "plain", "the raw value of an unreplaced value is its text");
      Assert (Arena.Has_Raw_Copy (Values, Name, NAME_SLOT, 2), "a replaced value stores its raw copy");
      Assert (Arena.Raw_At (Values, Name, NAME_SLOT, 2) = Bad_Octets, "the raw value is the native octets");
      Assert
        (Arena.Text_At (Values, Name, NAME_SLOT, 2) = Replaced_Text, "the text of a replaced value is the replacement");
      Arena.Clear (Values);
   end Test_Raw_Copy_Only_When_Replaced;

   --  Non-ASCII text round-trips, and ill-formed raw octets are kept exactly (ADR-0045 section 4).
   procedure Test_Non_ASCII_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Values   : Arena.Arena;
      Name     : Arena.Slot_Reference;
      --  "café ✓"
      Accented : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & " "
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      --  FF 41: the octet FF is replaced by one U+FFFD
      Bad      : constant String := Character'Val (16#FF#) & "A";
      Replaced : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#) & "A";
   begin
      Arena.Open (Values);
      Arena.Insert (Values, Sample.all, NAME_SLOT, Name);
      Arena.Append_Text (Values, Name, NAME_SLOT, Accented, Accented);
      Arena.Append_Text (Values, Name, NAME_SLOT, Replaced, Bad);
      Assert (Arena.Text_At (Values, Name, NAME_SLOT, 1) = Accented, "the non-ASCII text round-trips");
      Assert (Arena.Raw_At (Values, Name, NAME_SLOT, 1) = Accented, "the raw value of well-formed text is the text");
      Assert (not Arena.Has_Raw_Copy (Values, Name, NAME_SLOT, 1), "well-formed text stores no raw copy");
      Assert (Arena.Text_At (Values, Name, NAME_SLOT, 2) = Replaced, "the replacement text round-trips");
      Assert (Arena.Raw_At (Values, Name, NAME_SLOT, 2) = Bad, "the ill-formed octets are kept exactly");
      Arena.Clear (Values);
   end Test_Non_ASCII_Round_Trip;

   procedure Test_Values_Capacity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Values : Arena.Arena;
      Name   : Arena.Slot_Reference;
      Level  : Arena.Slot_Reference;

      procedure Append_One_Too_Many is
      begin
         Arena.Append_Text (Values, Name, NAME_SLOT, "extra", "extra");
      end Append_One_Too_Many;

      procedure Append_Number_Too_Many is
      begin
         Arena.Append_Number (Values, Level, LEVEL_SLOT, 1);
      end Append_Number_Too_Many;
   begin
      Arena.Open (Values);
      Arena.Insert (Values, Sample.all, NAME_SLOT, Name);
      Arena.Insert (Values, Sample.all, LEVEL_SLOT, Level);
      for K in 1 .. Arena.MAX_VALUES loop
         Arena.Append_Text (Values, Name, NAME_SLOT, "v", "v");
         Arena.Append_Number (Values, Level, LEVEL_SLOT, 9);
      end loop;
      Assert (Arena.Value_Count (Values, Level, LEVEL_SLOT) = Arena.MAX_VALUES, "MAX_VALUES numbers recorded");
      Expect_Assertion_Error
        (Append_Number_Too_Many'Access, Arena.VALUES_FULL_MESSAGE, "append a number past MAX_VALUES");
      Assert (Arena.Value_Count (Values, Name, NAME_SLOT) = Arena.MAX_VALUES, "MAX_VALUES values recorded");
      Expect_Assertion_Error (Append_One_Too_Many'Access, Arena.VALUES_FULL_MESSAGE, "append past MAX_VALUES");
      Assert (Arena.Value_Count (Values, Name, NAME_SLOT) = Arena.MAX_VALUES, "the rejected append changed nothing");
      Arena.Clear (Values);
   end Test_Values_Capacity;

   procedure Test_Reset_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: K2 unit not used by the root yet; its statements are traced in K3 and K4 (PLAN K2)
      pragma Unreferenced (T);
      Values            : Arena.Arena;
      Flag, Level, Name : Arena.Slot_Reference;
      Before            : Arena.Decl_View;
   begin
      Arena.Open (Values);
      Arena.Insert (Values, Sample.all, FLAG_SLOT, Flag);
      Arena.Insert (Values, Sample.all, LEVEL_SLOT, Level);
      Arena.Insert (Values, Sample.all, NAME_SLOT, Name);
      Arena.Set_Occurrence (Values, Flag, FLAG_SLOT, VST.Given, VS.CLI);
      Arena.Append_Number (Values, Level, LEVEL_SLOT, 4);
      Arena.Set_Occurrence (Values, Level, LEVEL_SLOT, VST.Absent, VS.Default);
      Arena.Append_Text (Values, Name, NAME_SLOT, "n", "n");
      Arena.Set_Occurrence (Values, Name, NAME_SLOT, VST.Empty, VS.CLI);
      Before := Arena.View (Values);
      Arena.Reset_Values (Values);
      Assert (Arena.View (Values) = Before, "a new run keeps the declaration view");
      Assert (Arena.Owns (Arena.View (Values), Flag, FLAG_SLOT), "a new run keeps every reference");
      Assert (Arena.State (Values, Flag, FLAG_SLOT) = VST.Absent, "flag Absent after reset");
      Assert (Arena.Source (Values, Flag, FLAG_SLOT) = VS.Unset, "flag Unset after reset");
      Assert (Arena.Value_Count (Values, Level, LEVEL_SLOT) = 0, "integer list empty after reset");
      Assert (Arena.Source (Values, Level, LEVEL_SLOT) = VS.Unset, "integer Unset after reset");
      Assert (Arena.Value_Count (Values, Name, NAME_SLOT) = 0, "string list empty after reset");
      Assert (Arena.State (Values, Name, NAME_SLOT) = VST.Absent, "string Absent after reset");
      Arena.Clear (Values);
   end Test_Reset_Values;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   type Argument_Arena_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Argument_Arena_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Argument_Arena_Test);

   overriding
   function Name (T : Argument_Arena_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Identities and argument arena (KI-051 K2)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Argument_Arena_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Issue_Strictly_Increasing'Access, "identities strictly increasing");
      Register_Routine (T, Test_Exhausted_Issuer'Access, "exhausted issuer: Assertion_Error");
      Register_Routine (T, Test_Descriptor_Rules'Access, "descriptor rules");
      Register_Routine (T, Test_Consistent_State_Rules'Access, "consistent occurrence state");
      Register_Routine (T, Test_Next_Capacity'Access, "Next_Capacity");
      Register_Routine (T, Test_Default_And_Open'Access, "default arena and Open");
      Register_Routine (T, Test_Lifecycle_Preconditions'Access, "Open and Insert preconditions");
      Register_Routine (T, Test_Growth_And_Cap'Access, "growth 4, 8, ..., 256 and the MAX_ARGUMENTS cap");
      Register_Routine (T, Test_String_Slot_Kept_Across_Growth'Access, "a string slot is kept across arena growth");
      Register_Routine
        (T, Test_Stale_Reference_After_Reinitialization'Access, "stale reference after re-initialization");
      Register_Routine (T, Test_Foreign_Reference'Access, "foreign reference");
      Register_Routine (T, Test_Reference_Beyond_View_Count'Access, "reference beyond the Count of an earlier view");
      Register_Routine
        (T, Test_Foreign_Reference_Every_Operation'Access, "foreign reference rejected by every operation");
      Register_Routine (T, Test_Wrong_Descriptor'Access, "reference with another descriptor");
      Register_Routine (T, Test_Flag_State'Access, "flag family");
      Register_Routine (T, Test_Integer_List'Access, "integer family, multi-occurrence list");
      Register_Routine (T, Test_Enumeration_Position'Access, "enumeration family by position");
      Register_Routine (T, Test_String_List'Access, "string family, multi-occurrence list");
      Register_Routine
        (T, Test_Raw_Copy_Only_When_Replaced'Access, "raw copy stored only when the ingress replaced something");
      Register_Routine (T, Test_Non_ASCII_Round_Trip'Access, "non-ASCII text and ill-formed raw octets");
      Register_Routine (T, Test_Values_Capacity'Access, "MAX_VALUES per slot");
      Register_Routine (T, Test_Reset_Values'Access, "Reset_Values");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Argument_Arena_Test));
      return Result;
   end Suite;

end Aclida_Argument_Arena_Tests;
