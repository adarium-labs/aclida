--  uxstrings_round_trip - a UXStrings UXString holding a non-ASCII text, converted to
--  Aclida.UTF_8.UTF_8_String and back into a fresh UXString with To_UTF_8 and From_UTF_8.
--  UXStrings is a dependency of this example crate only: the application that uses
--  UXStrings declares it, Aclida does not.
--
--  Demonstrates:
--    - To_UTF_8 gives the UTF-8 octets of a UXString, with no byte order mark by default;
--    - the octets are checked with Aclida.UTF_8.Is_Well_Formed before the conversion;
--    - the conversion back is From_UTF_8, into a destination that starts empty;
--    - U+1F600 (GRINNING FACE) takes four UTF-8 octets, like any non-BMP code point.
--
--  Usage:
--    alr build
--    ./bin/uxstrings_round_trip

with Ada.Text_IO;

with UXStrings;

with Aclida.UTF_8;

procedure UXStrings_Round_Trip is

   --  "caf" + e-acute (C3 A9) + space + grinning face (F0 9F 98 80) + space + euro sign (E2 82 AC).
   Octets : constant String :=
     "caf"
     & Character'Val (16#C3#)
     & Character'Val (16#A9#)
     & " "
     & Character'Val (16#F0#)
     & Character'Val (16#9F#)
     & Character'Val (16#98#)
     & Character'Val (16#80#)
     & " "
     & Character'Val (16#E2#)
     & Character'Val (16#82#)
     & Character'Val (16#AC#);

   Source : constant UXStrings.UXString := UXStrings.From_UTF_8 (Octets);

   --  The destination starts empty: only the conversion below fills it, so the
   --  comparison checks what the round trip produced, not the input itself.
   Back : UXStrings.UXString;
begin
   declare
      Encoded : constant String := UXStrings.To_UTF_8 (Source);
   begin
      if Aclida.UTF_8.Is_Well_Formed (Encoded) then
         declare
            Text : constant Aclida.UTF_8.UTF_8_String := Encoded;
         begin
            Ada.Text_IO.Put_Line ("text: " & Text);
            Ada.Text_IO.Put_Line ("octets:" & Text'Length'Image);
            Back := UXStrings.From_UTF_8 (Text);
         end;
      else
         Ada.Text_IO.Put_Line ("error: the UXString is not UTF-8");
      end if;
   end;

   Ada.Text_IO.Put_Line ("equal: " & Boolean'Image (UXStrings.To_UTF_8 (Back) = Octets));
end UXStrings_Round_Trip;
