-------------------------------------------------------------------------------
--  Aclida.CLI.Translator_Failure - Run State of a Failing Translator (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-I18N-003)

with Ada.Containers.Vectors;

with Aclida.CLI.Context;

package body Aclida.CLI.Translator_Failure is

   package Value_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => String_Type);

   Sensitive_Values : Value_Vectors.Vector;

   Disabled_Flag : Boolean := False;

   --  The default policy is Propagate: outside a run, a raising translator
   --  reaches the caller exactly as before (standalone Generate_Help, Q4).
   Policy_Flag : Aclida.CLI.I18n.Failure_Policy := Aclida.CLI.I18n.Propagate;

   Observer_Ref : Aclida.CLI.I18n.Failure_Observer := null;

   function Translator_Disabled return Boolean is
   begin
      return Disabled_Flag;
   end Translator_Disabled;

   procedure Set_Translator_Disabled (Disabled : Boolean) is
   begin
      Disabled_Flag := Disabled;
   end Set_Translator_Disabled;

   function Current_Policy return Aclida.CLI.I18n.Failure_Policy is
   begin
      return Policy_Flag;
   end Current_Policy;

   procedure Set_Policy (Policy : Aclida.CLI.I18n.Failure_Policy) is
   begin
      Policy_Flag := Policy;
   end Set_Policy;

   function Current_Observer return Aclida.CLI.I18n.Failure_Observer is
   begin
      return Observer_Ref;
   end Current_Observer;

   procedure Set_Observer (Observer : Aclida.CLI.I18n.Failure_Observer) is
   begin
      Observer_Ref := Observer;
   end Set_Observer;

   procedure Add_Sensitive_Value (Value : String_Type) is
   begin
      if Length (Value) > 0 then
         Sensitive_Values.Append (Value);
      end if;
   end Add_Sensitive_Value;

   procedure Clear_Sensitive_Values is
   begin
      Sensitive_Values.Clear;
   end Clear_Sensitive_Values;

   --  A letter or a digit of ASCII, in lower case (the texts compared are lower-cased).
   --  Every other character, a non-ASCII one included, is a delimiter: the rule can
   --  only mask more.
   function Is_Word (C : Character_Type) return Boolean is
      Code : constant Natural := Character_Type'Pos (C);
   begin
      return Code in 48 .. 57 or else Code in 97 .. 122;
   end Is_Word;

   --  Text holds Value as a whole delimited occurrence (both lower-cased).
   function Holds_Delimited (Text : String_Type; Value : String_Type) return Boolean is
      Value_Length : constant Natural := Length (Value);
      Text_Length  : constant Natural := Length (Text);
      Start        : Positive := 1;
      Found        : Natural;
   begin
      if Value_Length = 0 or else Text_Length < Value_Length then
         return False;
      end if;
      loop
         Found := Index_From (Text, Value, Start);
         exit when Found = 0;
         if (not Is_Word (Element (Value, 1)) or else Found = 1 or else not Is_Word (Element (Text, Found - 1)))
           and then
             (not Is_Word (Element (Value, Value_Length))
              or else Found + Value_Length > Text_Length
              or else not Is_Word (Element (Text, Found + Value_Length)))
         then
            return True;
         end if;
         exit when Found >= Text_Length;
         Start := Found + 1;
      end loop;
      return False;
   end Holds_Delimited;

   procedure Redact (Request : in out Aclida.CLI.I18n.Translation_Request; Redacted : out Boolean) is
      Marker : constant String_Type := To_String_Type (Redaction_Marker);
   begin
      Redacted := False;
      for I in 1 .. Request.Param_Count loop
         if Request.Params (I) = Marker then
            Redacted := True;
         else
            declare
               Lower : constant String_Type := To_Lower (Request.Params (I));
            begin
               for Value of Sensitive_Values loop
                  if Holds_Delimited (Lower, To_Lower (Value)) then
                     Request.Params (I) := Marker;
                     Redacted := True;
                     exit;
                  end if;
               end loop;
            end;
         end if;
      end loop;
   end Redact;

   function Redact_Text (Text : String_Type) return String_Type is
      Marker : constant String_Type := To_String_Type (Redaction_Marker);
      Cut    : constant String_Type := To_String_Type (Aclida.CLI.Context.TRUNCATION_MARKER);
      Result : String_Type := Text;
   begin
      if Sensitive_Values.Is_Empty or else Length (Text) = 0 then
         return Text;
      end if;

      --  Every occurrence of every value, whatever the case.
      for Value of Sensitive_Values loop
         declare
            Lower_Value : constant String_Type := To_Lower (Value);
            Lower_Text  : constant String_Type := To_Lower (Result);
            Value_Len   : constant Natural := Length (Lower_Value);
            Built       : String_Type := Empty_String;
            Copied      : Natural := 0;
            Start       : Positive := 1;
            Found       : Natural;
         begin
            if Length (Lower_Text) /= Length (Result) then
               --  A lower-casing that changes the length cannot be mapped back: mask the whole text.
               return Marker;
            end if;
            loop
               exit when Value_Len = 0 or else Start > Length (Lower_Text);
               Found := Index_From (Lower_Text, Lower_Value, Start);
               exit when Found = 0;
               if Found > Copied + 1 then
                  Built := Built & Slice (Result, Copied + 1, Found - 1);
               end if;
               Built := Built & Marker;
               Copied := Found + Value_Len - 1;
               Start := Copied + 1;
            end loop;
            if Copied > 0 then
               if Copied < Length (Result) then
                  Built := Built & Slice (Result, Copied + 1, Length (Result));
               end if;
               Result := Built;
            end if;
         end;
      end loop;

      --  A text cut at its bound: the end of the kept part can be the beginning of a value.
      if Length (Result) > Length (Cut)
        and then Slice (Result, Length (Result) - Length (Cut) + 1, Length (Result)) = Cut
      then
         declare
            Kept      : constant String_Type := Slice (Result, 1, Length (Result) - Length (Cut));
            Lower_Kept : constant String_Type := To_Lower (Kept);
            Longest   : Natural := 0;
         begin
            for Value of Sensitive_Values loop
               declare
                  Lower_Value : constant String_Type := To_Lower (Value);
                  Upper       : constant Natural := Natural'Min (Length (Lower_Value) - 1, Length (Lower_Kept));
               begin
                  for K in reverse 1 .. Upper loop
                     if K > Longest
                       and then Slice (Lower_Kept, Length (Lower_Kept) - K + 1, Length (Lower_Kept))
                                = Slice (Lower_Value, 1, K)
                     then
                        Longest := K;
                        exit;
                     end if;
                  end loop;
               end;
            end loop;
            if Longest > 0 then
               return Slice (Kept, 1, Length (Kept) - Longest) & Marker & Cut;
            end if;
         end;
      end if;
      return Result;
   end Redact_Text;

   function Bounded_Message (Message : String) return String is
   begin
      if Message'Length <= Max_Failure_Text then
         return Message;
      end if;

      return Message (Message'First .. Message'First + Max_Failure_Text - 1);
   end Bounded_Message;

end Aclida.CLI.Translator_Failure;
