-------------------------------------------------------------------------------
--  aclida_docgen - Model: the Command IR dump document model (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Pure tree queries and placeholder derivation (tech spec section 3.2).
--  No I/O, no exceptions; plain unbounded-string text everywhere.

package body Aclida_Docgen.Model
  with SPARK_Mode => Off
is

   use Ada.Containers;

   ---------------------------------------------------------------------------
   --  Local placeholder helper
   ---------------------------------------------------------------------------

   --  True when C may appear in a placeholder (a "name character").  Text
   --  here is reader-protected ASCII; anything not in this set is stripped
   --  before upper-casing (workbench strip/upper/VALUE-fallback rule).
   function Is_Name_Character (C : Character) return Boolean
   is (C in '0' .. '9' or else C in 'A' .. 'Z' or else C in 'a' .. 'z' or else C = '_');

   --  Builds Placeholder from Value: name characters upper-cased, other
   --  characters stripped; an empty result falls back to "VALUE" (the
   --  producer's constant holder name; tech spec section 4.3).
   function Placeholder_Of (Value : Unbounded_String) return Unbounded_String is
      Text   : constant String := To_String (Value);
      Result : Unbounded_String := Null_Unbounded_String;
   begin
      for C of Text loop
         if Is_Name_Character (C) then
            if C in 'a' .. 'z' then
               Append (Result, Character'Val (Character'Pos (C) - 32));
            else
               Append (Result, C);
            end if;
         end if;
      end loop;
      if Length (Result) = 0 then
         return To_Unbounded_String ("VALUE");
      end if;
      return Result;
   end Placeholder_Of;

   ---------------------------------------------------------------------------
   --  Tree helpers
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-026)
   --  @relation(FUNC-MAN-004)
   --  @relation(FUNC-MKDN-015)
   function Chain_Of (Dump : Document; Node : Command_Ptr) return Command_Ptr_Vectors.Vector is
      --  Depth-first search from Current towards Target; returns the chain
      --  Current..Target (empty when Target is not reachable from Current).
      function Search (Current : Command_Ptr; Target : Command_Ptr) return Command_Ptr_Vectors.Vector;

      function Search (Current : Command_Ptr; Target : Command_Ptr) return Command_Ptr_Vectors.Vector is
         Chain : Command_Ptr_Vectors.Vector;
         Sub   : Command_Ptr_Vectors.Vector;
      begin
         if Current = Target then
            Chain.Append (Current);
            return Chain;
         end if;
         for Child of Current.all.Subcommands loop
            Sub := Search (Child, Target);
            if Command_Ptr_Vectors.Length (Sub) > 0 then
               Sub.Prepend (Current);
               return Sub;
            end if;
         end loop;
         return Command_Ptr_Vectors.Empty_Vector;
      end Search;

   begin
      if Dump.Root = null then
         return Command_Ptr_Vectors.Empty_Vector;
      end if;
      return Search (Dump.Root, Node);
   end Chain_Of;

   --  @relation(FUNC-MAN-004)
   --  @relation(FUNC-MAN-010)
   --  @relation(FUNC-MKDN-004)
   function Visible_Subcommands (Node : Command_Ptr) return Command_Ptr_Vectors.Vector is
      Result : Command_Ptr_Vectors.Vector;
   begin
      for Child of Node.all.Subcommands loop
         if not Child.all.Hidden then
            Result.Append (Child);
         end if;
      end loop;
      return Result;
   end Visible_Subcommands;

   ---------------------------------------------------------------------------
   --  Placeholder derivation
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-006)
   --  @relation(FUNC-MAN-008)
   --  @relation(FUNC-MKDN-008)
   function Option_Value_Placeholder (Option : Option_Node) return Unbounded_String is
   begin
      --  2026-09-24 amendment (REQ-IRJSON-012): the dump's value holder
      --  carries the producer-derived display name (e.g. TIMEOUT); the
      --  strip/upper/VALUE-fallback rule applies to it as before.
      if Length (Option.Placeholder) > 0 then
         return Placeholder_Of (Option.Placeholder);
      end if;
      return To_Unbounded_String ("VALUE");
   end Option_Value_Placeholder;

   --  @relation(FUNC-MAN-006)
   --  @relation(FUNC-MKDN-009)
   function Argument_Placeholder (Argument : Argument_Node) return Unbounded_String is
   begin
      return Placeholder_Of (Argument.Name);
   end Argument_Placeholder;

   --  @relation(REQ-MAN-014)
   --  @relation(REQ-MKDN-010)
   function Default_Text
     (Single : Unbounded_String; Values : String_Vectors.Vector; Hint : Unbounded_String) return Unbounded_String
   is
      Joined : Unbounded_String;
      First  : Boolean := True;
   begin
      if Natural (Values.Length) > 1 then
         for Value of Values loop
            if not First then
               Append (Joined, ", ");
            end if;
            Append (Joined, Value);
            First := False;
         end loop;
         return Joined;
      end if;
      if Length (Single) > 0 then
         return Single;
      end if;
      return Hint;
   end Default_Text;

   --  @relation(FUNC-MAN-019)
   --  @relation(REQ-MAN-017)
   --  @relation(REQ-IRJSON-022)
   function Parse_Page_Reference
     (Spec : String; Name : out Unbounded_String; Section : out Declared_Man_Section) return Boolean
   is
      Open_At : Natural := 0;
      Value   : Natural := 0;
   begin
      Name := Null_Unbounded_String;
      Section := 0;
      if Spec'Length = 0 then
         return False;
      end if;
      for I in Spec'Range loop
         if Spec (I) = '(' then
            Open_At := I;
            exit;
         end if;
      end loop;

      if Open_At = 0 then
         --  Bare name: no section.
         Name := To_Unbounded_String (Spec);
         return True;
      end if;

      --  NAME(S): non-empty name, closing parenthesis at the very end,
      --  decimal digits inside, value within 1..9 (accumulation stops past
      --  9, so no digit run can overflow).
      if Open_At = Spec'First or else Spec (Spec'Last) /= ')' or else Spec'Last - Open_At < 2 then
         return False;
      end if;
      for C of Spec (Open_At + 1 .. Spec'Last - 1) loop
         if C not in '0' .. '9' then
            return False;
         end if;
         Value := 10 * Value + (Character'Pos (C) - Character'Pos ('0'));
         if Value > 9 then
            return False;
         end if;
      end loop;
      if Value = 0 then
         return False;
      end if;
      Name := To_Unbounded_String (Spec (Spec'First .. Open_At - 1));
      Section := Value;
      return True;
   end Parse_Page_Reference;

end Aclida_Docgen.Model;
