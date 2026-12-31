--  wide_wide_round_trip - a Wide_Wide_String with a code point outside the Basic
--  Multilingual Plane, encoded to UTF-8 and decoded back with
--  Ada.Strings.UTF_Encoding.Wide_Wide_Strings.
--
--  Demonstrates:
--    - one Wide_Wide_Character is one code point, whatever its UTF-8 length;
--    - U+1F600 (GRINNING FACE) takes four UTF-8 octets, U+00E9 takes two.
--
--  Usage:
--    alr build
--    ./bin/wide_wide_round_trip

with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Ada.Text_IO;

with Aclida.UTF_8;

procedure Wide_Wide_Round_Trip is

   --  "a", U+1F600 GRINNING FACE, U+00E9 (e-acute): three code points.
   Sample : constant Wide_Wide_String := "a" & Wide_Wide_Character'Val (16#1F600#) & Wide_Wide_Character'Val (16#E9#);

   Encoded : constant Aclida.UTF_8.UTF_8_String := Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (Sample);

   Decoded : constant Wide_Wide_String := Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Decode (Encoded);
begin
   Ada.Text_IO.Put_Line ("text: " & Encoded);
   Ada.Text_IO.Put_Line ("code points:" & Sample'Length'Image);
   Ada.Text_IO.Put_Line ("octets:" & Encoded'Length'Image);
   Ada.Text_IO.Put_Line ("equal: " & Boolean'Image (Decoded = Sample));
end Wide_Wide_Round_Trip;
