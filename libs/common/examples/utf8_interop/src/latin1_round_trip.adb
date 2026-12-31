--  latin1_round_trip - a Latin-1 String encoded to UTF-8 and decoded back with
--  Ada.Strings.UTF_Encoding.Strings. The standard library does the transcoding;
--  Aclida only receives the UTF-8 result.
--
--  Demonstrates:
--    - Encode: each Latin-1 character becomes one code point, UTF-8 encoded;
--    - Decode: UTF-8 back to Latin-1, which fails for code points above U+00FF.
--
--  Usage:
--    alr build
--    ./bin/latin1_round_trip

with Ada.Strings.UTF_Encoding;
with Ada.Strings.UTF_Encoding.Strings;
with Ada.Text_IO;

with Aclida.UTF_8;

procedure Latin1_Round_Trip is

   --  "caf" + e-acute as the single Latin-1 octet E9.
   Latin1 : constant String := "caf" & Character'Val (16#E9#);

   --  The same text as UTF-8 octets: e-acute becomes C3 A9.
   Encoded : constant Aclida.UTF_8.UTF_8_String := Ada.Strings.UTF_Encoding.Strings.Encode (Latin1);

   Decoded : constant String := Ada.Strings.UTF_Encoding.Strings.Decode (Encoded);

   --  Euro sign U+20AC as UTF-8 octets E2 82 AC: above U+00FF, so Latin-1 has no octet for it.
   Euro : constant Aclida.UTF_8.UTF_8_String :=
     Character'Val (16#E2#) & Character'Val (16#82#) & Character'Val (16#AC#);
begin
   Ada.Text_IO.Put_Line ("text: " & Encoded);
   Ada.Text_IO.Put_Line ("octets:" & Encoded'Length'Image);
   Ada.Text_IO.Put_Line ("equal: " & Boolean'Image (Decoded = Latin1));

   begin
      declare
         Unused : constant String := Ada.Strings.UTF_Encoding.Strings.Decode (Euro);
      begin
         Ada.Text_IO.Put_Line ("unexpected: the euro sign decoded to Latin-1");
      end;
   exception
      when Ada.Strings.UTF_Encoding.Encoding_Error =>
         Ada.Text_IO.Put_Line ("cannot decode: U+20AC has no Latin-1 octet");
   end;
end Latin1_Round_Trip;
