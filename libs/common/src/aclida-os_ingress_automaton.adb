-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.OS_Ingress_Automaton
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore);

   ------------
   -- Opened --
   ------------

   --  The state after an argument opens at C, if it does: a unit that is not a
   --  separator while between arguments gives an unquoted argument.
   function Opened (S : State_Type; C : Wide_Character) return State_Type
   is (if S.Mode = Separator and then not Is_Separator (C) then (Mode => Word, Pending => 0) else S)
   with Pre => S.Pending < Natural'Last, Post => Opened'Result.Pending <= S.Pending;

   ----------------
   -- Back_Units --
   ----------------

   function Back_Units (S : State_Type; C : Wide_Character) return Natural
   is (declare
         T : constant State_Type := Opened (S, C);
       begin
         (if C = '\' then 0 elsif C = '"' then T.Pending / 2 else T.Pending));

   ----------------
   -- Tail_Units --
   ----------------

   function Tail_Units (S : State_Type; C : Wide_Character) return Natural
   is (declare
         T : constant State_Type := Opened (S, C);
       begin
         (if C = '\'
          then 0
          elsif C = '"'
          then T.Pending mod 2
          elsif T.Mode /= Quoted and then Is_Separator (C)
          then 0
          else 1));

   ----------
   -- Next --
   ----------

   function Next (S : State_Type; C : Wide_Character) return State_Type
   is (declare
         T : constant State_Type := Opened (S, C);
       begin
         (if T.Mode = Separator
          then (Mode => Separator, Pending => 0)
          elsif C = '\'
          then (Mode => T.Mode, Pending => T.Pending + 1)
          elsif C = '"'
          then (Mode => (if T.Pending mod 2 = 1 then T.Mode elsif T.Mode = Word then Quoted else Word), Pending => 0)
          elsif T.Mode = Word and then Is_Separator (C)
          then (Mode => Separator, Pending => 0)
          else (Mode => T.Mode, Pending => 0)));

   --------------
   -- Units_Of --
   --------------

   function Units_Of (S : State_Type; C : Wide_Character) return Natural
   is (Back_Units (S, C) + Tail_Units (S, C));

   ----------------
   -- Units_From --
   ----------------

   function Units_From (Line : Wide_String; Index : Natural; S : State_Type) return Natural
   is (if Index >= Line'Length
       then S.Pending
       else Units_Of (S, Line (Index + 1)) + Units_From (Line, Index + 1, Next (S, Line (Index + 1))));

   ---------------
   -- Args_From --
   ---------------

   function Args_From (Line : Wide_String; Index : Natural; S : State_Type) return Natural
   is (if Index >= Line'Length
       then 0
       else Opens_Argument (S, Line (Index + 1)) + Args_From (Line, Index + 1, Next (S, Line (Index + 1))));

   -----------------
   -- Lemma_Units --
   -----------------

   procedure Lemma_Units (Line : Wide_String; Index : Natural; S : State_Type) is null;

   ----------------
   -- Lemma_Args --
   ----------------

   procedure Lemma_Args (Line : Wide_String; Index : Natural; S : State_Type) is null;

end Aclida.OS_Ingress_Automaton;
