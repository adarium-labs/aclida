with Harness_Utf16;

package body Harness_Vectors is

   Quote    : constant Wide_Character := '"';
   Lone_High : constant Wide_Character := Wide_Character'Val (16#D800#);
   Lone_Low  : constant Wide_Character := Wide_Character'Val (16#DC00#);

   --  U+1F600 as its UTF-16 code units (D83D DE00).
   Smile : constant Wide_String :=
     [Wide_Character'Val (16#D83D#), Wide_Character'Val (16#DE00#)];

   Default_Value : constant String := "probe";

   function To_Text (Text : String) return Wide_String renames Harness_Utf16.To_Text;

   function Name (Index : Vector_Index) return String is
   begin
      case Index is
         when 1 => return "empty argument";
         when 2 => return "quoted spaces";
         when 3 => return "backslashes before a quote";
         when 4 => return "trailing backslash in quotes";
         when 5 => return "non-BMP in argument (U+1F600)";
         when 6 => return "lone high surrogate (D800)";
         when 7 => return "lone low surrogate (DC00)";
         when 8 => return "non-BMP and lone low surrogate in environment";
         when 9 => return "quotes, spaces and backslash in environment";
      end case;
   end Name;

   function Command_Tail (Index : Vector_Index) return Wide_String is
   begin
      case Index is
         when 1 =>
            --  An empty argument: two quote characters.
            return Quote & Quote;
         when 2 =>
            return Quote & To_Text ("a b c") & Quote;
         when 3 =>
            --  Three backslashes before a quote, then b: a\\\"b
            return To_Text ("a\\\") & Quote & To_Text ("b");
         when 4 =>
            --  A trailing backslash immediately before the closing quote: "c:\dir\"
            return Quote & To_Text ("c:\dir\") & Quote;
         when 5 =>
            return To_Text ("x") & Smile & To_Text ("y");
         when 6 =>
            return To_Text ("x") & Lone_High & To_Text ("y");
         when 7 =>
            return To_Text ("x") & Lone_Low & To_Text ("y");
         when 8 =>
            return To_Text ("env-non-bmp");
         when 9 =>
            return To_Text ("env-quotes");
      end case;
   end Command_Tail;

   function Environment_Value (Index : Vector_Index) return Wide_String is
   begin
      case Index is
         when 1 .. 7 =>
            return To_Text (Default_Value);
         when 8 =>
            return Smile & Lone_Low & To_Text ("z");
         when 9 =>
            --  Quotes, spaces and a backslash: a "b" c\d
            return To_Text ("a ""b"" c\d");
      end case;
   end Environment_Value;

end Harness_Vectors;
