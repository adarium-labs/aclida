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
with Aclida.CLI.Failure_Cut;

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

   --  Text holds Value as a whole delimited occurrence (both lower-cased).  Every index is
   --  tested against its bound by subtraction before it is computed: no sum of a position
   --  and a length is formed that could pass Natural'Last.
   function Holds_Delimited (Text : String_Type; Value : String_Type) return Boolean is
      Value_Length : constant Natural := Length (Value);
      Text_Length  : constant Natural := Length (Text);
      Start        : Positive := 1;
      Found        : Natural;
   begin
      loop
         Found := Index_From (Text, Value, Start);
         exit when Found = 0;
         declare
            --  The characters after the occurrence: Text_Length - (Found - 1) - Value_Length.
            After : constant Integer := Text_Length - (Found - 1) - Value_Length;
         begin
            if (not Is_Word (Element (Value, 1)) or else Found = 1 or else not Is_Word (Element (Text, Found - 1)))
              and then (not Is_Word (Element (Value, Value_Length))
                        or else After <= 0
                        or else not Is_Word (Element (Text, Found + Value_Length)))
            then
               return True;
            end if;
         end;
         exit when Found >= Text_Length;
         Start := Found + 1;
      end loop;
      return False;
   end Holds_Delimited;

   --  Total: whatever goes wrong while the parameters are examined, every parameter is masked
   --  (never leaking has priority over keeping the text).
   procedure Redact (Request : in out Aclida.CLI.I18n.Translation_Request; Redacted : out Boolean) is
      Marker : constant String_Type := To_String_Type (Redaction_Marker);
   begin
      Redacted := False;
      for I in 1 .. Aclida.CLI.I18n.Param_Count (Request) loop
         if To_String_Type (Aclida.CLI.I18n.Param (Request, I)) = Marker then
            Redacted := True;
         else
            declare
               Lower : constant String_Type := Simple_To_Lower (To_String_Type (Aclida.CLI.I18n.Param (Request, I)));
            begin
               for Value of Sensitive_Values loop
                  if Holds_Delimited (Lower, Simple_To_Lower (Value)) then
                     Aclida.CLI.I18n.Set_Param (Request, I, Redaction_Marker);
                     Redacted := True;
                     exit;
                  end if;
               end loop;
            end;
         end if;
      end loop;
   exception
      when others =>
         pragma
           Annotate
             (Xcov,
              Exempt_On,
              "fail-closed handler of Redact: reached only when the examination raises Storage_Error "
                & "(heap exhaustion), which no test can provoke; the parameters are masked instead");
         for I in 1 .. Aclida.CLI.I18n.Param_Count (Request) loop
            Aclida.CLI.I18n.Set_Param (Request, I, Redaction_Marker);
         end loop;
         Redacted := True;
         pragma Annotate (Xcov, Exempt_Off);
   end Redact;

   package Boolean_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Boolean);

   --  Positions are 1 .. Whole; a
   --  position is never computed past a bound: the room left is tested by subtraction first,
   --  and the loops are `for` loops over ranges that end at Whole or Kept.
   function Mask_Text (Text : String_Type) return String_Type is
      Marker     : constant String_Type := To_String_Type (Redaction_Marker);
      Cut        : constant String_Type := To_String_Type (Aclida.CLI.Context.TRUNCATION_MARKER);
      Whole      : constant Natural := Length (Text);
      Lower_Text : constant String_Type := Simple_To_Lower (Text);
      --  The part of the text that is the text of the caller: all of it, or, for a text cut at its
      --  bound, what precedes the truncation marker (the marker is the framework's own).
      Is_Cut     : constant Boolean :=
        Whole > Length (Cut) and then Slice (Text, Whole - Length (Cut) + 1, Whole) = Cut;
      Kept       : constant Natural := (if Is_Cut then Whole - Length (Cut) else Whole);
      Masked     : Boolean_Vectors.Vector;
      Any        : Boolean := False;
      Result     : String_Type := Empty_String;

      procedure Flush (First : Positive; Last : Positive; Run_Masked : Boolean) is
      begin
         Result := Result & (if Run_Masked then Marker else Slice (Text, First, Last));
      end Flush;
   begin
      if Sensitive_Values.Is_Empty or else Whole = 0 then
         return Text;
      end if;
      Masked.Set_Length (Ada.Containers.Count_Type (Whole));
      for K in 1 .. Whole loop
         Masked.Replace_Element (K, False);
      end loop;

      --  The union of the places of every value, over the original text (so that values that
      --  contain or overlap one another leave no remnant), whatever the case.
      for Value of Sensitive_Values loop
         declare
            Lower_Value : constant String_Type := Simple_To_Lower (Value);
            Value_Len   : constant Natural := Length (Lower_Value);
            Start       : Positive := 1;
            Found       : Natural;
         begin
            --  A value longer than the kept part has no occurrence in it (the cut remnant below
            --  still applies). An empty value is never found: Index_From answers 0.
            if Value_Len <= Kept then
               loop
                  Found := Index_From (Lower_Text, Lower_Value, Start);
                  --  The occurrence fits in the kept part when Found - 1 <= Kept - Value_Len.
                  exit when Found = 0 or else Found - 1 > Kept - Value_Len;
                  for K in Found .. Found - 1 + Value_Len loop
                     Masked.Replace_Element (K, True);
                  end loop;
                  Any := True;
                  Start := Found + 1;
               end loop;
            end if;

            --  A text cut at its bound: the end of the kept part can be the beginning of a value.
            if Is_Cut and then Value_Len > 1 then
               for K in reverse 1 .. Natural'Min (Value_Len - 1, Kept) loop
                  if Slice (Lower_Text, Kept - K + 1, Kept) = Slice (Lower_Value, 1, K) then
                     for P in Kept - K + 1 .. Kept loop
                        Masked.Replace_Element (P, True);
                     end loop;
                     Any := True;
                     exit;
                  end if;
               end loop;
            end if;
         end;
      end loop;

      if not Any then
         return Text;
      end if;

      --  One marker for each run of masked places.
      declare
         Run_Start  : Positive := 1;
         Run_Masked : Boolean := Masked.Element (1);
      begin
         for K in 2 .. Whole loop
            if Masked.Element (K) /= Run_Masked then
               Flush (Run_Start, K - 1, Run_Masked);
               Run_Start := K;
               Run_Masked := Masked.Element (K);
            end if;
         end loop;
         Flush (Run_Start, Whole, Run_Masked);
      end;
      return Result;
   end Mask_Text;

   function Redact_Text (Text : String_Type) return String_Type is
   begin
      return Mask_Text (Text);
   exception
      when others =>
         --  The declarations of Mask_Text included: nothing the examination raises leaves the
         --  text unmasked or escapes into the caller.
         pragma
           Annotate
             (Xcov,
              Exempt_On,
              "fail-closed handler of Redact_Text: reached only when the examination raises Storage_Error "
                & "(heap exhaustion), which no test can provoke; the text is replaced by the marker");
         return To_String_Type (Redaction_Marker);
         pragma Annotate (Xcov, Exempt_Off);
   end Redact_Text;

   --  The longest complete UTF-8 prefix of Message within Max_Failure_Text octets
   --  (A-U5c-5): Failure_Cut.Kept_Octets finds the last character boundary that does
   --  not exceed the bound, and no marker is added.
   function Bounded_Message (Message : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      if Message'Length <= Max_Failure_Text then
         return Message;
      end if;

      --  Rebased to 1: Failure_Cut works on texts that start at 1.
      declare
         Text : constant Aclida.UTF_8.UTF_8_String (1 .. Message'Length) := Message;
      begin
         return Text (1 .. Aclida.CLI.Failure_Cut.Kept_Octets (Text, Max_Failure_Text));
      end;
   end Bounded_Message;

end Aclida.CLI.Translator_Failure;
