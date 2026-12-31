--  vss_round_trip - a VSS Virtual_String holding a non-ASCII text, converted to
--  Aclida.UTF_8.UTF_8_String and back into a fresh Virtual_String with the
--  VSS.Strings.Conversions functions. VSS is a dependency of this example crate
--  only: the application that uses VSS declares it, Aclida does not.
--
--  Demonstrates:
--    - To_UTF_8_String gives the UTF-8 octets of a Virtual_String;
--    - the octets are checked with Aclida.UTF_8.Is_Well_Formed before the conversion;
--    - the conversion back is To_Virtual_String, into a destination that starts empty;
--    - U+1F600 (GRINNING FACE) takes four UTF-8 octets, like any non-BMP code point.
--
--  Usage:
--    alr build
--    ./bin/vss_round_trip

with Ada.Text_IO;

with VSS.Strings;
with VSS.Strings.Conversions;

with Aclida.UTF_8;

procedure Vss_Round_Trip is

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

   Source : constant VSS.Strings.Virtual_String := VSS.Strings.Conversions.To_Virtual_String (Octets);

   --  The destination starts empty: only the conversion below fills it, so the
   --  comparison checks what the round trip produced, not the input itself.
   Back : VSS.Strings.Virtual_String;
begin
   declare
      Encoded : constant String := VSS.Strings.Conversions.To_UTF_8_String (Source);
   begin
      if Aclida.UTF_8.Is_Well_Formed (Encoded) then
         declare
            Text : constant Aclida.UTF_8.UTF_8_String := Encoded;
         begin
            Ada.Text_IO.Put_Line ("text: " & Text);
            Ada.Text_IO.Put_Line ("octets:" & Text'Length'Image);
            Back := VSS.Strings.Conversions.To_Virtual_String (Text);
         end;
      else
         Ada.Text_IO.Put_Line ("error: the VSS text is not UTF-8");
      end if;
   end;

   Ada.Text_IO.Put_Line ("equal: " & Boolean'Image (VSS.Strings.Conversions.To_UTF_8_String (Back) = Octets));
end Vss_Round_Trip;
