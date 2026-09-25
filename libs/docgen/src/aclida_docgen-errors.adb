-------------------------------------------------------------------------------
--  aclida_docgen - Errors: shared error model and exit-code contract (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Bounded buffer builders.  Truncation honours the never-split-a-\[uXXXX]
--  rule of tech spec section 3.1: a cut falling inside a trailing "\[u....]"
--  fragment (before its closing "]") rewinds to before that fragment, so a
--  truncated diagnostic never ends in a half-A escape.

package body Aclida_Docgen.Errors
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Local helpers
   ---------------------------------------------------------------------------

   --  Number of characters of Source to KEEP so the kept part never ends
   --  inside a "\[uXXXX]"-shaped fragment (an escape whose "]" was cut).
   --  Always <= Limit.
   function Keep_Length (Source : String; Limit : Natural) return Natural
   with
     Pre  => Source'First = 1 and then Limit <= Source'Last,
     Post => Keep_Length'Result <= Limit;

   function Keep_Length (Source : String; Limit : Natural) return Natural is
      Kept : Natural;
   begin
      if Limit >= Source'Last then
         return Source'Last;
      end if;
      Kept := Limit;

      --  Walk back over a partial escape: the kept text may end with
      --  "\[u", "\[uX", .. "\[uXXXX" (missing "]").  The longest partial
      --  escape shape is "\[u" + 4 hex digits = 7 characters.
      for Partial in 1 .. 6 loop
         --  Candidate cut length keeps Source (Kept - Partial .. Kept) as
         --  the incomplete head of an escape.
         if Kept - Partial >= Source'First
           and then Source (Kept - Partial) = '\'
           and then Kept - Partial + 1 <= Source'Last
           and then Source (Kept - Partial + 1) = '['
           and then Kept - Partial + 2 <= Source'Last
           and then Source (Kept - Partial + 2) = 'u'
         then
            --  It is a partial escape head only when the fragment is not
            --  already terminated by "]" inside the kept text.
            if Kept - Partial + 2 + Partial <= Kept
              and then (for all J in Kept - Partial + 3 .. Kept =>
                          Source (J) /= ']')
            then
               return Kept - Partial - 1;
            end if;
            exit;
         end if;
      end loop;
      return Kept;
   end Keep_Length;

   ---------------------------------------------------------------------------
   --  Builders
   ---------------------------------------------------------------------------

   --  @relation(REQ-MAN-001)
   function Make_Error
     (Kind          : Error_Kind;
      Message       : String;
      Document_Path : String := "") return Error_Record
   is
      E : Error_Record;
   begin
      E.Kind        := Kind;
      E.Length      := 0;
      E.Path_Length := 0;
      Extend_Message (E, Message);
      --  Path goes through its own bounded copy (same never-split rule; the
      --  path derives from protected ASCII names, but the rule costs little).
      if Document_Path'Length > 0 then
         declare
            Copy_At : constant Natural :=
              Natural'Min (Document_Path'Length, Max_Path);
            Kept_At : constant Natural :=
              (if Copy_At = Document_Path'Length
               then Copy_At
               else Keep_Length (Document_Path, Copy_At));
         begin
            E.Path (1 .. Kept_At) := Document_Path (Document_Path'First
                                                    .. Document_Path'First
                                                      + Kept_At - 1);
            E.Path_Length := Kept_At;
         end;
      end if;
      return E;
   end Make_Error;

   --  @relation(REQ-MAN-001)
   procedure Extend_Message (E : in out Error_Record; Fragment : String) is
      Room      : constant Natural := Max_Message - E.Length;
      Copy_At   : constant Natural := Natural'Min (Fragment'Length, Room);
      Kept_At   : constant Natural :=
        (if Copy_At = Fragment'Length
         then Copy_At
         else Keep_Length (Fragment, Copy_At));
   begin
      if Fragment'Length = 0 then
         return;
      end if;
      E.Message (E.Length + 1 .. E.Length + Kept_At) :=
        Fragment (Fragment'First .. Fragment'First + Kept_At - 1);
      E.Length := E.Length + Kept_At;
   end Extend_Message;

   ---------------------------------------------------------------------------
   --  Images
   ---------------------------------------------------------------------------

   --  @relation(REQ-MAN-001)
   function Message_Image (E : Error_Record) return String is
   begin
      --  Defensive length guard: the harness may materialise an
      --  out-of-contract Error_Record (a Result variant misread under
      --  Discriminant_Check suppression, see the instance bodies); keep
      --  the image total and bounds-safe regardless.
      if E.Length > Max_Message or else E.Length > E.Message'Length then
         return "";
      end if;
      return E.Message (1 .. E.Length);
   end Message_Image;

   --  @relation(REQ-MAN-001)
   function Path_Image (E : Error_Record) return String is
   begin
      if E.Path_Length > Max_Path or else E.Path_Length > E.Path'Length then
         return "";
      end if;
      return E.Path (1 .. E.Path_Length);
   end Path_Image;

   --  @relation(REQ-MAN-001)
   function Diagnostic_Image (E : Error_Record) return String is
      Msg : constant String := Message_Image (E);
      Pth : constant String := Path_Image (E);
   begin
      if Pth'Length = 0 then
         return Msg;
      end if;
      return Msg & " at " & Pth;
   end Diagnostic_Image;

end Aclida_Docgen.Errors;
