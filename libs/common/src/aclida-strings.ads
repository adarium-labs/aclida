-------------------------------------------------------------------------------
--  Aclida.Strings - Generic String Abstraction for Aclida
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Generic signature package defining abstract string operations.
--
--  @description
--  This package defines a signature (interface) that can be implemented
--  by various string types including:
--    - Standard.String (Latin-1 or UTF-8 encoded)
--    - Wide_String
--    - Wide_Wide_String
--    - VSS.Strings.Virtual_String
--    - UXStrings.UXString
--
--  The signature is designed to be SPARK compatible at Silver level.
--  Users instantiate this generic with their preferred string type by
--  providing the required formal parameters (types and operations).
--
--  See ADR-0006 for architectural rationale.

generic
   --  The string type being abstracted
   type String_Type is private;

   --  The character type used by this string type
   type Character_Type is (<>);

   --  Empty string constant
   Null_String : String_Type;

   --  Returns the length (number of characters) of the string
   with function Length (Source : String_Type) return Natural;

   --  Returns True if the string is empty
   with function Is_Empty (Source : String_Type) return Boolean;

   --  Returns the character at the given position (1-indexed)
   with function Element
     (Source : String_Type;
      Index  : Positive) return Character_Type;

   --  Concatenation of two strings
   with function Concat_Strings
     (Left  : String_Type;
      Right : String_Type) return String_Type;

   --  Concatenation of a string and a character
   with function Concat_String_Character
     (Left  : String_Type;
      Right : Character_Type) return String_Type;

   --  Concatenation of a character and a string
   with function Concat_Character_String
     (Left  : Character_Type;
      Right : String_Type) return String_Type;

   --  Equality comparison
   with function "=" (Left, Right : String_Type) return Boolean is <>;

   --  Less-than comparison
   with function "<" (Left, Right : String_Type) return Boolean is <>;

   --  Less-than-or-equal comparison
   with function "<=" (Left, Right : String_Type) return Boolean is <>;

   --  Greater-than comparison
   with function ">" (Left, Right : String_Type) return Boolean is <>;

   --  Greater-than-or-equal comparison
   with function ">=" (Left, Right : String_Type) return Boolean is <>;

package Aclida.Strings with SPARK_Mode is

   --  Empty string constant
   Empty_String : constant String_Type := Null_String;

   ---------------------------------------------------------------------------
   --  Query Operations
   ---------------------------------------------------------------------------

   --  Returns the length of the string
   function Get_Length (Source : String_Type) return Natural
   is (Length (Source))
   with Post => Get_Length'Result = Length (Source);

   --  Returns True if the string is empty (null or zero-length)
   function Is_Null_Or_Empty (Source : String_Type) return Boolean
   is (Is_Empty (Source))
   with Post => Is_Null_Or_Empty'Result = Is_Empty (Source);

   --  Returns the character at the given position
   function Get_Element
     (Source : String_Type;
      Index  : Positive) return Character_Type
   is (Element (Source, Index))
   with Pre => Index <= Length (Source) and then not Is_Empty (Source);

   --  Returns the first valid index (always 1 for non-empty strings)
   function First_Index (Source : String_Type) return Positive
   is (1)
   with Pre => not Is_Empty (Source);

   --  Returns the last valid index (equals Length for non-empty strings)
   function Last_Index (Source : String_Type) return Natural
   is (Length (Source));

   ---------------------------------------------------------------------------
   --  Concatenation Operations
   ---------------------------------------------------------------------------

   --  Concatenates two strings
   function Concat
     (Left  : String_Type;
      Right : String_Type) return String_Type
   is (Concat_Strings (Left, Right));

   --  Appends a character to a string
   function Append_Character
     (Left  : String_Type;
      Right : Character_Type) return String_Type
   is (Concat_String_Character (Left, Right));

   --  Prepends a character to a string
   function Prepend_Character
     (Left  : Character_Type;
      Right : String_Type) return String_Type
   is (Concat_Character_String (Left, Right));

   --  Standard concatenation operator for two strings
   function "&"
     (Left  : String_Type;
      Right : String_Type) return String_Type
   is (Concat_Strings (Left, Right));

   --  Standard concatenation operator for string and character
   function "&"
     (Left  : String_Type;
      Right : Character_Type) return String_Type
   is (Concat_String_Character (Left, Right));

   --  Standard concatenation operator for character and string
   function "&"
     (Left  : Character_Type;
      Right : String_Type) return String_Type
   is (Concat_Character_String (Left, Right));

   ---------------------------------------------------------------------------
   --  Comparison Operations
   ---------------------------------------------------------------------------

   --  Returns True if strings are equal
   function Equal (Left, Right : String_Type) return Boolean
   is (Left = Right);

   --  Returns True if Left is less than Right
   function Less_Than (Left, Right : String_Type) return Boolean
   is (Left < Right);

   --  Returns True if Left is less than or equal to Right
   function Less_Or_Equal (Left, Right : String_Type) return Boolean
   is (Left <= Right);

   --  Returns True if Left is greater than Right
   function Greater_Than (Left, Right : String_Type) return Boolean
   is (Left > Right);

   --  Returns True if Left is greater than or equal to Right
   function Greater_Or_Equal (Left, Right : String_Type) return Boolean
   is (Left >= Right);

end Aclida.Strings;
