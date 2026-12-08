--  UTF-16 code units for the transport harness (lot CI-W).
--
--  A code unit is one 16-bit value. The harness never decodes text: a surrogate is data to be carried
--  unchanged, so every conversion here is unit-for-unit. Text is held as Wide_String (its characters are
--  the code units), and the buffers handed to Win32 are Unit_Array, NUL-terminated where Win32 requires it.

package Harness_Utf16 is

   type Unit is mod 2 ** 16;

   type Unit_Array is array (Positive range <>) of Unit;

   Max_Units : constant := 32_768;

   --  Fixed-size buffer for a Win32 output parameter (the length is the argument to the call).
   subtype Unit_Buffer is Unit_Array (1 .. Max_Units);

   --  The ASCII text as a Wide_String.
   function To_Text (Text : String) return Wide_String;

   --  The code units of Text followed by one NUL unit (the terminator Win32 expects).
   function From_Wide (Text : Wide_String) return Unit_Array;

   --  The Wide_String whose characters are the given code units.
   function To_Wide (Units : Unit_Array) return Wide_String;

   --  Four upper-case hexadecimal digits per code unit, no terminator, no separator.
   function To_Hex (Units : Unit_Array) return String;

   --  Hexadecimal form of the code units of Text, without terminator.
   function Hex_Of (Text : Wide_String) return String;

   --  1-based index of the first character where Expected and Actual differ; 0 when they are equal.
   --  A difference in length reports the first character past the shorter one.
   function First_Difference (Expected, Actual : String) return Natural;

end Harness_Utf16;
