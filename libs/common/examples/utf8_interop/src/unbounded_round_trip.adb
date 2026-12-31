--  unbounded_round_trip - an Ada.Strings.Unbounded text holding UTF-8 octets,
--  converted to Aclida.UTF_8.UTF_8_String and back.
--
--  Demonstrates:
--    - the application keeps its text in Unbounded_String, which Aclida never sees;
--    - the octets are checked with Aclida.UTF_8.Is_Well_Formed before the conversion;
--    - the conversion back is To_Unbounded_String, an application-side call.
--
--  Usage:
--    alr build
--    ./bin/unbounded_round_trip

with Ada.Strings.Unbounded;
with Ada.Text_IO;

with Aclida.UTF_8;

procedure Unbounded_Round_Trip is

   use Ada.Strings.Unbounded;

   --  "caf" + e-acute (UTF-8 C3 A9) + space + euro sign (UTF-8 E2 82 AC).
   Octets : constant String :=
     "caf"
     & Character'Val (16#C3#)
     & Character'Val (16#A9#)
     & " "
     & Character'Val (16#E2#)
     & Character'Val (16#82#)
     & Character'Val (16#AC#);

   Stored : constant Unbounded_String := To_Unbounded_String (Octets);

   --  The destination starts empty: only the conversion below fills it, so the
   --  comparison checks what the round trip produced, not the input itself.
   Back : Unbounded_String;
begin
   if Aclida.UTF_8.Is_Well_Formed (To_String (Stored)) then
      declare
         Text : constant Aclida.UTF_8.UTF_8_String := To_String (Stored);
      begin
         Ada.Text_IO.Put_Line ("text: " & Text);
         Ada.Text_IO.Put_Line ("octets:" & Text'Length'Image);
         Back := To_Unbounded_String (Text);
      end;
   else
      Ada.Text_IO.Put_Line ("error: the stored octets are not UTF-8");
   end if;

   Ada.Text_IO.Put_Line ("equal: " & Boolean'Image (To_String (Back) = Octets));
end Unbounded_Round_Trip;
