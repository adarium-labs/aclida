--  validate_octets - octets from outside the program become a UTF_8_String only
--  when Aclida.UTF_8.Is_Well_Formed accepts them; Aclida.UTF_8.Validation.Validate
--  gives the first error and its offset for a diagnostic.
--
--  Demonstrates:
--    - the conversion guarded by Is_Well_Formed, which is the only path to a UTF_8_String;
--    - Validate for the message of a rejected input (its Ok result is not a conversion).
--
--  Usage:
--    alr build
--    ./bin/validate_octets

with Ada.Text_IO;

with Aclida.UTF_8;
with Aclida.UTF_8.Validation;

procedure Validate_Octets is

   procedure Accept_Or_Report (Octets : String) is
   begin
      if Aclida.UTF_8.Is_Well_Formed (Octets) then
         declare
            Text : constant Aclida.UTF_8.UTF_8_String := Octets;
         begin
            Ada.Text_IO.Put_Line ("accepted: " & Text);
         end;
      else
         declare
            Result : constant Aclida.UTF_8.Validation.Validation_Result := Aclida.UTF_8.Validation.Validate (Octets);
         begin
            if Result.Is_Ok then
               Ada.Text_IO.Put_Line ("rejected: no error reported");
            else
               Ada.Text_IO.Put_Line
                 ("rejected: "
                  & Aclida.UTF_8.Validation.UTF_8_Decode_Error'Image (Result.Error)
                  & " at offset"
                  & Result.Offset'Image);
            end if;
         end;
      end if;
   end Accept_Or_Report;

   --  "caf" + e-acute as UTF-8 (C3 A9): well-formed.
   Utf8_Input : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);

   --  "caf" + e-acute as the Latin-1 octet E9: a lead byte with no continuation.
   Latin1_Input : constant String := "caf" & Character'Val (16#E9#);
begin
   Accept_Or_Report (Utf8_Input);
   Accept_Or_Report (Latin1_Input);
end Validate_Octets;
