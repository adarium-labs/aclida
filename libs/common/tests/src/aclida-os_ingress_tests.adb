-------------------------------------------------------------------------------
--  Aclida.OS_Ingress_Tests - Unit Tests for the private OS ingress seam
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Command_Line;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.OS_Ingress;
with Aclida.OS_Ingress_Decoding;
with Aclida.OS_Ingress_Entries;
with Aclida.OS_Ingress_Names;
with Aclida.OS_Ingress_Value;
with Aclida.UTF_8.Substitution;
with Aclida.UTF_8_Decoding;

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
         Assert (Octets_Before (Raw, K) = Bounds (Bounds'First + K - 1), Label & ": B (k) for k =" & Natural'Image (K));
      end loop;
      Assert (Octets_Before (Raw, Bounds'Length + 1) = Raw'Length, Label & ": beyond the last scalar");
      Assert (Octets_Before (Raw, Bounds'Length) = Raw'Length, Label & ": the last boundary is the raw length");
   end Check_Boundaries;

   type Ingress_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Ingress_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Ingress_Test_Case);

   procedure Test_Boundaries_Well_Formed (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Boundaries_Ill_Formed (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Boundaries_Ill_Formed_Four_Octet (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Argument_Binding (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Argument_Text_And_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Slice_Cases (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Slice_Decodes_To_Text_Slice (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Decode_Matches_Former_Loop (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Provenance_Lone_Surrogate (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Provenance_Pair_And_Ordinary (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Accepted_Names (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Entry_Cut (T : in out AUnit.Test_Cases.Test_Case'Class);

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
      Register_Routine (T, Test_Argument_Binding'Access, "Argument count and values match Ada.Command_Line");
      Register_Routine
        (T, Test_Argument_Text_And_Boundaries'Access, "Text and boundaries of argument values from the OS body");
      Register_Routine (T, Test_Raw_Slice_Cases'Access, "Raw_Slice keeps the octets between two boundaries");
      Register_Routine
        (T, Test_Raw_Slice_Decodes_To_Text_Slice'Access, "Raw_Slice decodes to the slice of the decoded text");
      Register_Routine
        (T, Test_Decode_Matches_Former_Loop'Access, "The proved decoder gives what the former loop gave");
      Register_Routine
        (T, Test_Provenance_Lone_Surrogate'Access, "ED A0 80 by the two provenances: one U+FFFD or three");
      Register_Routine
        (T, Test_Provenance_Pair_And_Ordinary'Access, "A UTF-16 snapshot walks pairs and ordinary units");
      Register_Routine (T, Test_Accepted_Names'Access, "Environment names the OS can be asked for");
      Register_Routine (T, Test_Entry_Cut'Access, "An environment entry is cut at its first separator");
   end Register_Tests;

   procedure Test_Boundaries_Well_Formed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.59
      pragma Unreferenced (T);
   begin
      Check_Boundaries (Raw => "", Bounds => Bound_List'(1 .. 0 => 0), Label => "empty");
      Check_Boundaries (Raw => "abc", Bounds => [1, 2, 3], Label => "ASCII");
      Check_Boundaries (Raw => Octets ([16#C3#, 16#A9#]), Bounds => [2], Label => "e with acute accent");
      Check_Boundaries
        (Raw => Octets ([16#EF#, 16#BF#, 16#BD#, 16#41#]), Bounds => [3, 4], Label => "a well-formed U+FFFD then A");
   end Test_Boundaries_Well_Formed;

   procedure Test_Boundaries_Ill_Formed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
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
        (Raw => Octets ([16#61#, 16#80#, 16#62#]), Bounds => [1, 2, 3], Label => "a lone 80 between ASCII");
   end Test_Boundaries_Ill_Formed;

   procedure Test_Boundaries_Ill_Formed_Four_Octet (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
      pragma Unreferenced (T);
   begin
      --  E1 80 at the end is a valid prefix cut short: one subpart of 2 octets.
      Check_Boundaries (Raw => Octets ([16#E1#, 16#80#]), Bounds => [2], Label => "E1 80 at the end");
      --  F0 90 80 then A: one subpart of 3 octets, then A.
      Check_Boundaries (Raw => Octets ([16#F0#, 16#90#, 16#80#, 16#41#]), Bounds => [3, 4], Label => "F0 90 80 41");
      --  61, then F1 80 80 (one subpart of 3), then 62.
      Check_Boundaries
        (Raw => Octets ([16#61#, 16#F1#, 16#80#, 16#80#, 16#62#]), Bounds => [1, 4, 5], Label => "a, F1 80 80, b");
   end Test_Boundaries_Ill_Formed_Four_Octet;

   --  Asserts Raw_Slice (Raw, Before, Through) = Expected, with lower bound 1.
   procedure Check_Slice (Raw : String; Before, Through : Natural; Expected : String; Label : String);

   procedure Check_Slice (Raw : String; Before, Through : Natural; Expected : String; Label : String) is
      Slice : constant String := Aclida.OS_Ingress_Decoding.Raw_Slice (Raw, Before, Through);
   begin
      Assert (Slice = Expected, Label & ": the octets of the slice");
      Assert (Slice'First = 1, Label & ": the lower bound of the slice");
   end Check_Slice;

   U_FFFD : constant String := Octets ([16#EF#, 16#BF#, 16#BD#]);

   procedure Test_Raw_Slice_Cases (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Raw_Slice octets on fixed cases (-=80, 80 80 80, a E2 82); its rule is proof-only
      pragma Unreferenced (T);
      Dash_Equal_80 : constant String := "-=" & Octets ([16#80#]);
      Lone_80s      : constant String := Octets ([16#80#, 16#80#, 16#80#]);
      Cut_Euro      : constant String := "a" & Octets ([16#E2#, 16#82#]);
   begin
      --  "-=" then 80: the value is the third scalar, the octet 80 alone.
      Check_Slice (Dash_Equal_80, 2, 3, Octets ([16#80#]), "-= then 80");
      Check_Slice (Dash_Equal_80, 0, 2, "-=", "-= then 80, the prefix");
      --  Empty slices at every boundary, the empty value included.
      for K in 0 .. Aclida.OS_Ingress_Decoding.Scalar_Count (Dash_Equal_80) loop
         Check_Slice (Dash_Equal_80, K, K, "", "-= then 80, empty at" & K'Image);
      end loop;
      Check_Slice ("", 0, 0, "", "empty value");
      --  Three lone 80: the text is nine octets (three U+FFFD), the slices are the raw octets.
      Check_Slice (Lone_80s, 0, 3, Lone_80s, "80 80 80, whole");
      Check_Slice (Lone_80s, 1, 2, Octets ([16#80#]), "80 80 80, the second");
      --  "a" then E2 82 cut short: one subpart of two octets, one scalar.
      Check_Slice (Cut_Euro, 1, 2, Octets ([16#E2#, 16#82#]), "a then E2 82");
      Assert
        (Aclida.UTF_8.Substitution.To_Well_Formed (Aclida.OS_Ingress_Decoding.Raw_Slice (Cut_Euro, 1, 2)) = U_FFFD,
         "a then E2 82: the cut subpart decodes to one U+FFFD");
      --  A well-formed two-octet scalar between ASCII.
      Check_Slice ("x" & Octets ([16#C3#, 16#A9#]) & "y", 1, 2, Octets ([16#C3#, 16#A9#]), "x e-acute y");
   end Test_Raw_Slice_Cases;

   --  For every value of a small corpus and every pair Before <= Through, the slice decodes to the
   --  part of the decoded value between the text of the first Before scalars and that of the first
   --  Through scalars (the text before k scalars is the decoding of the octets before them).
   procedure Test_Raw_Slice_Decodes_To_Text_Slice (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: checks the decoded slice on a small corpus; no promoted test-verified LLR states it
      pragma Unreferenced (T);
      use Aclida.OS_Ingress_Decoding;

      procedure Check_Value (Raw : String; Label : String) is
         Text : constant String := Aclida.UTF_8.Substitution.To_Well_Formed (Raw);

         --  The octets of the text of the first K scalars.
         function Text_Before (K : Natural) return Natural is
            Prefix : constant String := Raw (Raw'First .. Raw'First + Octets_Before (Raw, K) - 1);
         begin
            return Aclida.UTF_8.Substitution.To_Well_Formed (Prefix)'Length;
         end Text_Before;
      begin
         for Before in 0 .. Scalar_Count (Raw) loop
            for Through in Before .. Scalar_Count (Raw) loop
               Assert
                 (Aclida.UTF_8.Substitution.To_Well_Formed (Raw_Slice (Raw, Before, Through))
                  = Text (Text'First + Text_Before (Before) .. Text'First + Text_Before (Through) - 1),
                  Label & ": slice" & Before'Image & " .." & Through'Image);
            end loop;
         end loop;
      end Check_Value;
   begin
      Check_Value ("-=" & Octets ([16#80#]), "-= then 80");
      Check_Value (Octets ([16#80#, 16#80#, 16#80#]), "80 80 80");
      Check_Value ("a" & Octets ([16#E2#, 16#82#]), "a then E2 82");
      Check_Value (Octets ([16#E2#, 16#82#, 16#E2#, 16#82#, 16#AC#]), "E2 82 then a euro sign");
      Check_Value
        (Octets ([16#C3#, 16#28#, 16#E0#, 16#80#, 16#80#, 16#ED#, 16#A0#, 16#80#]), "C3 28 E0 80 80 ED A0 80");
      Check_Value (Octets ([16#61#, 16#F1#, 16#80#, 16#80#, 16#62#, 16#F0#, 16#90#, 16#80#]), "a F1 80 80 b F0 90 80");
      Check_Value ("x" & Octets ([16#C3#, 16#A9#, 16#F0#, 16#9F#, 16#98#, 16#80#]) & "y", "well-formed mix");
   end Test_Raw_Slice_Decodes_To_Text_Slice;

   --  The loop To_Well_Formed ran before it returned Aclida.UTF_8_Decoding.Decode (lot U3, A14): each
   --  well-formed sequence copied, each maximal ill-formed subpart replaced by U+FFFD.
   function Former_Loop (S : String) return String is
      Offset : Natural := 0;
      Width  : Natural;
      Result : String (1 .. 3 * S'Length);
      Last   : Natural := 0;
   begin
      while Offset < S'Length loop
         Width := Aclida.UTF_8.Sequence_Width_At (S, Offset);
         if Width > 0 then
            Result (Last + 1 .. Last + Width) := S (S'First + Offset .. S'First + Offset + Width - 1);
            Last := Last + Width;
            Offset := Offset + Width;
         else
            Result (Last + 1 .. Last + 3) := Aclida.UTF_8.Substitution.REPLACEMENT_CHARACTER;
            Last := Last + 3;
            Offset := Offset + Aclida.UTF_8.Substitution.Maximal_Subpart_Length (S, Offset);
         end if;
      end loop;
      return Result (1 .. Last);
   end Former_Loop;

   procedure Test_Decode_Matches_Former_Loop (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
      pragma Unreferenced (T);

      procedure Check (S : String; Label : String) is
      begin
         Assert (Aclida.UTF_8_Decoding.Decode (S) = Former_Loop (S), Label & ": Decode");
         Assert (Aclida.UTF_8.Substitution.To_Well_Formed (S) = Former_Loop (S), Label & ": To_Well_Formed");
         Assert (Aclida.UTF_8_Decoding.Decode (S)'First = 1, Label & ": lower bound 1");
      end Check;

      Odd_Bounds : constant String (10 .. 13) := "a" & Octets ([16#E2#, 16#82#]) & "b";
   begin
      Check ("", "empty");
      Check ("abc", "ASCII");
      Check (Octets ([16#C3#, 16#A9#, 16#E2#, 16#82#, 16#AC#, 16#F0#, 16#9F#, 16#98#, 16#80#]), "well formed");
      Check (Octets ([16#80#]), "a lone 80");
      Check (Octets ([16#80#, 16#80#, 16#80#]), "80 80 80");
      Check (Octets ([16#C3#, 16#28#]), "C3 28");
      Check (Octets ([16#E0#, 16#80#, 16#80#]), "E0 80 80");
      Check (Octets ([16#ED#, 16#A0#, 16#80#]), "ED A0 80");
      Check (Octets ([16#F4#, 16#90#, 16#80#, 16#80#]), "F4 90 80 80");
      Check (Octets ([16#E2#, 16#82#]), "E2 82 at the end");
      Check (Octets ([16#E2#, 16#82#, 16#E2#, 16#82#, 16#AC#]), "E2 82 then a euro sign");
      Check (Octets ([16#F0#, 16#90#, 16#80#, 16#41#]), "F0 90 80 41");
      Check (Octets ([16#61#, 16#F1#, 16#80#, 16#80#, 16#62#]), "a F1 80 80 b");
      Check (Octets ([16#C0#, 16#C1#, 16#F5#, 16#FF#, 16#FE#]), "octets that start nothing");
      Check (Octets ([16#EF#, 16#BF#, 16#BD#, 16#EF#, 16#BF#]), "U+FFFD then EF BF");
      Check (Odd_Bounds, "bounds 10 .. 13");
   end Test_Decode_Matches_Former_Loop;

   procedure Test_Provenance_Lone_Surrogate (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: provenance of the private snapshot (O-U3w-11); the requirement for it is not promoted yet
      pragma Unreferenced (T);
      Triplet  : constant String := Octets ([16#ED#, 16#A0#, 16#80#]);
      Fffd     : constant String := Octets ([16#EF#, 16#BF#, 16#BD#]);
      From_Raw : constant Aclida.OS_Ingress_Value.Environment_Value :=
        Aclida.OS_Ingress_Value.Of_Octets (Present => True, Raw => Triplet);
      From_16  : constant Aclida.OS_Ingress_Value.Environment_Value :=
        Aclida.OS_Ingress_Value.Of_UTF_16 (Present => True, Units => [1 => Wide_Character'Val (16#D800#)]);
   begin
      --  Octets provenance: Algorithm R, one U+FFFD per ill-formed subpart (three of them).
      Assert (not Aclida.OS_Ingress_Value.Is_WTF_8_Origin (From_Raw), "the octets keep the octets provenance");
      Assert (Aclida.OS_Ingress_Value.Raw (From_Raw) = Triplet, "the octets are kept");
      Assert (Aclida.OS_Ingress_Value.Text (From_Raw) = Fffd & Fffd & Fffd, "the triplet is three U+FFFD");
      Assert (Aclida.OS_Ingress_Value.Scalar_Count (From_Raw) = 3, "three scalars by the octets provenance");
      Assert (Aclida.OS_Ingress_Value.Octets_Before (From_Raw, 1) = 1, "the first boundary is 1 by the octets");

      --  WTF-8 provenance: the same three octets are one lone surrogate, one U+FFFD.
      Assert (Aclida.OS_Ingress_Value.Is_WTF_8_Origin (From_16), "the units keep the WTF-8 provenance");
      Assert (Aclida.OS_Ingress_Value.Is_Present (From_16), "the value is present");
      Assert (Aclida.OS_Ingress_Value.Length (From_16) = 3, "the length is three octets");
      Assert (Aclida.OS_Ingress_Value.Raw (From_16) = Triplet, "the raw octets are the WTF-8 triplet");
      Assert (Aclida.OS_Ingress_Value.Text (From_16) = Fffd, "the text is one U+FFFD");
      Assert (Aclida.OS_Ingress_Value.Scalar_Count (From_16) = 1, "one scalar by the WTF-8 provenance");
      Assert (Aclida.OS_Ingress_Value.Octets_Before (From_16, 0) = 0, "the zeroth boundary is 0");
      Assert (Aclida.OS_Ingress_Value.Octets_Before (From_16, 1) = 3, "the first raw boundary is 3");
   end Test_Provenance_Lone_Surrogate;

   procedure Test_Provenance_Pair_And_Ordinary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: provenance of the private snapshot (O-U3w-11); the requirement for it is not promoted yet
      pragma Unreferenced (T);
      Fffd   : constant String := Octets ([16#EF#, 16#BF#, 16#BD#]);
      Pair   : constant Aclida.OS_Ingress_Value.Environment_Value :=
        Aclida.OS_Ingress_Value.Of_UTF_16
          (Present => True, Units => [Wide_Character'Val (16#D83D#), Wide_Character'Val (16#DE00#)]);
      Mixed  : constant Aclida.OS_Ingress_Value.Environment_Value :=
        Aclida.OS_Ingress_Value.Of_UTF_16
          (Present => True,
           Units   =>
             ['a', Wide_Character'Val (16#E9#), Wide_Character'Val (16#DC00#), Wide_Character'Val (16#D800#), 'b']);
      Empty  : constant Aclida.OS_Ingress_Value.Environment_Value :=
        Aclida.OS_Ingress_Value.Of_UTF_16 (Present => True, Units => "");
      Bounds : constant array (0 .. 5) of Natural := [0, 1, 3, 6, 9, 10];
   begin
      --  A valid pair is one scalar of four octets.
      Assert
        (Aclida.OS_Ingress_Value.Raw (Pair) = Octets ([16#F0#, 16#9F#, 16#98#, 16#80#]), "the pair is four octets");
      Assert (Aclida.OS_Ingress_Value.Text (Pair) = Aclida.OS_Ingress_Value.Raw (Pair), "the pair keeps its text");
      Assert (Aclida.OS_Ingress_Value.Scalar_Count (Pair) = 1, "the pair is one scalar");
      Assert (Aclida.OS_Ingress_Value.Octets_Before (Pair, 1) = 4, "the pair boundary is 4");

      --  a, e acute (2 octets), a low then a high surrogate (each unpaired: 3 octets, one U+FFFD), b.
      Assert (Aclida.OS_Ingress_Value.Length (Mixed) = 1 + 2 + 3 + 3 + 1, "ten raw octets");
      Assert (Aclida.OS_Ingress_Value.Scalar_Count (Mixed) = 5, "five scalars");
      Assert
        (Aclida.OS_Ingress_Value.Text (Mixed) = "a" & Octets ([16#C3#, 16#A9#]) & Fffd & Fffd & "b",
         "each unpaired surrogate is one U+FFFD");
      for Scalars in 0 .. 5 loop
         Assert
           (Aclida.OS_Ingress_Value.Octets_Before (Mixed, Scalars) = Bounds (Scalars),
            "the boundary after" & Natural'Image (Scalars) & " scalars");
      end loop;

      Assert (Aclida.OS_Ingress_Value.Is_Present (Empty), "an empty UTF-16 value is present");
      Assert (Aclida.OS_Ingress_Value.Length (Empty) = 0, "an empty value has no octets");
      Assert (Aclida.OS_Ingress_Value.Scalar_Count (Empty) = 0, "an empty value has no scalar");
   end Test_Provenance_Pair_And_Ordinary;

   procedure Test_Accepted_Names (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: name rule of the private seam (O-U3w-5, F3); the requirement for it is not promoted yet
      pragma Unreferenced (T);
      use Aclida.OS_Ingress_Names;
   begin
      Assert (not Is_Accepted_Name (""), "an empty name is refused");
      Assert (not Is_Accepted_Name (Octets ([16#C3#, 16#28#])), "an ill-formed name is refused");
      Assert (not Is_Accepted_Name ("A" & ASCII.NUL & "B"), "a name with a NUL is refused");
      Assert (not Is_Accepted_Name ("A=B"), "a name with a separator is refused");
      Assert (not Is_Accepted_Name ("="), "the separator alone is refused");
      Assert (Is_Accepted_Name ("PATH"), "an ordinary name is accepted");
      Assert (Is_Accepted_Name (Octets ([16#C3#, 16#A9#, 16#74#, 16#C3#, 16#A9#])), "a UTF-8 name is accepted");
      Assert (Is_Accepted_Name ("N" & Octets ([16#ED#, 16#A0#, 16#80#])), "a name with a WTF-8 surrogate is accepted");
      Assert
        (not Is_Accepted_Name (Octets ([16#ED#, 16#A0#, 16#80#, 16#ED#, 16#B0#, 16#80#])),
         "a pair written as two surrogate triplets is not WTF-8");
   end Test_Accepted_Names;

   procedure Test_Entry_Cut (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: entry format of the private seam (O-U3w-9, P1); the requirement for it is not promoted yet
      pragma Unreferenced (T);
      use Aclida.OS_Ingress_Entries;

      --  The cut of Text, checked against the expected visibility and separator.
      procedure Check (Text : Wide_String; Visible : Boolean; Separator : Natural; Label : String) is
         Parts : constant Entry_Cut := Cut (Text);
      begin
         Assert (Parts.Visible = Visible, Label & ": visibility");
         Assert (Parts.Separator = Separator, Label & ": separator");
      end Check;
   begin
      Check ("a=b", True, 2, "a=b");
      Check ("a=", True, 2, "a=");
      Check ("=C:=C:\dir", False, 0, "a hidden entry is ignored");
      Check ("a=b=c", True, 2, "the name ends at the first separator");
      Check ("PATH", False, 0, "an entry without separator is ignored");
      Check ("=", False, 0, "the separator alone is ignored");
      Check ("", False, 0, "an empty entry is ignored");
      Check ("=a", False, 0, "an entry with an empty name is ignored");
   end Test_Entry_Cut;

   procedure Test_Argument_Binding (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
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

   procedure Test_Argument_Text_And_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
      pragma Unreferenced (T);
      use Aclida.OS_Ingress;
   begin
      for Index in 1 .. Argument_Count loop
         declare
            Text : constant Aclida.UTF_8.UTF_8_String := Argument_Text (Index);
         begin
            Assert (Scalars_In (Text) = Argument_Scalar_Count (Index), "argument text: the scalar count matches");
            Assert
              (Argument_Octets_Before (Index, Argument_Scalar_Count (Index)) = Argument_Length (Index),
               "argument text: the last boundary is the raw length");
         end;
      end loop;
   end Test_Argument_Text_And_Boundaries;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Ingress_Test_Case));
      return Result;
   end Suite;

end Aclida.OS_Ingress_Tests;
