-------------------------------------------------------------------------------
--  Strings - Generic String Abstraction
--
--  Copyright (c) 2025 Anystrings Contributors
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
--  Users instantiate this generic with their preferred string type by
--  providing the required formal parameters (types and operations).

with Ada.Containers;

generic
   --  The string type being abstracted
   type String_Type is private;

   --  The character type used by this string type
   type Character_Type is (<>);

   --  Empty string constant
   Null_String : String_Type;

   ---------------------------------------------------------------------------
   --  Core Operations (required for basic string manipulation)
   ---------------------------------------------------------------------------

   --  Returns the length (number of characters) of the string
   with function Length (Source : String_Type) return Natural;

   --  Returns True if the string is empty
   with function Is_Empty (Source : String_Type) return Boolean;

   --  Returns the character at the given position (1-indexed)
   with function Element (Source : String_Type; Index : Positive) return Character_Type;

   --  Concatenation of two strings
   with function Concat_Strings (Left : String_Type; Right : String_Type) return String_Type;

   --  Concatenation of a string and a character
   with function Concat_String_Character (Left : String_Type; Right : Character_Type) return String_Type;

   --  Concatenation of a character and a string
   with function Concat_Character_String (Left : Character_Type; Right : String_Type) return String_Type;

   ---------------------------------------------------------------------------
   --  Comparison Operations
   ---------------------------------------------------------------------------

   with function "=" (Left, Right : String_Type) return Boolean is <>;
   with function "<" (Left, Right : String_Type) return Boolean is <>;
   with function "<=" (Left, Right : String_Type) return Boolean is <>;
   with function ">" (Left, Right : String_Type) return Boolean is <>;
   with function ">=" (Left, Right : String_Type) return Boolean is <>;

   ---------------------------------------------------------------------------
   --  Conversion Operations (to/from Latin-1 String)
   ---------------------------------------------------------------------------

   with function To_String_Type (Source : String) return String_Type;
   with function To_Latin_1 (Source : String_Type) return String;

   ---------------------------------------------------------------------------
   --  Extended Operations (required by the framework)
   ---------------------------------------------------------------------------

   with function Hash (Key : String_Type) return Ada.Containers.Hash_Type;
   with function Slice (Source : String_Type; Low : Positive; High : Natural) return String_Type;
   with function Index (Source : String_Type; Pattern : String_Type) return Natural;
   with function Index_Latin_1 (Source : String_Type; Pattern : String) return Natural;
   with function To_Lower (Source : String_Type) return String_Type;
   with function To_Upper (Source : String_Type) return String_Type;
   with function Starts_With (Source : String_Type; Prefix : String_Type) return Boolean;
   with function Starts_With_Latin_1 (Source : String_Type; Prefix : String) return Boolean;
   with function Ends_With (Source : String_Type; Suffix : String_Type) return Boolean;
   with function Trim (Source : String_Type) return String_Type;
   with function From_Character (C : Character_Type) return String_Type;

   ---------------------------------------------------------------------------
   --  Concatenation with Latin-1 String
   ---------------------------------------------------------------------------

   with function Concat_String_Latin_1 (Left : String_Type; Right : String) return String_Type;
   with function Concat_Latin_1_String (Left : String; Right : String_Type) return String_Type;

package Strings
is

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   Empty_String : constant String_Type := Null_String;

   ---------------------------------------------------------------------------
   --  Query Operations
   ---------------------------------------------------------------------------

   function Get_Length (Source : String_Type) return Natural
   is (Length (Source));

   function Is_Null_Or_Empty (Source : String_Type) return Boolean
   is (Is_Empty (Source));

   function Get_Element (Source : String_Type; Index : Positive) return Character_Type
   is (Element (Source, Index));

   function First_Index (Source : String_Type) return Positive
   is (1);

   function Last_Index (Source : String_Type) return Natural
   is (Length (Source));

   ---------------------------------------------------------------------------
   --  Concatenation Operations
   ---------------------------------------------------------------------------

   function Concat (Left : String_Type; Right : String_Type) return String_Type
   is (Concat_Strings (Left, Right));

   function Append_Character (Left : String_Type; Right : Character_Type) return String_Type
   is (Concat_String_Character (Left, Right));

   function Prepend_Character (Left : Character_Type; Right : String_Type) return String_Type
   is (Concat_Character_String (Left, Right));

   function "&" (Left : String_Type; Right : String_Type) return String_Type
   is (Concat_Strings (Left, Right));

   function "&" (Left : String_Type; Right : Character_Type) return String_Type
   is (Concat_String_Character (Left, Right));

   function "&" (Left : Character_Type; Right : String_Type) return String_Type
   is (Concat_Character_String (Left, Right));

   ---------------------------------------------------------------------------
   --  Comparison Operations
   ---------------------------------------------------------------------------

   function Equal (Left, Right : String_Type) return Boolean
   is (Left = Right);

   function Less_Than (Left, Right : String_Type) return Boolean
   is (Left < Right);

   function Less_Or_Equal (Left, Right : String_Type) return Boolean
   is (Left <= Right);

   function Greater_Than (Left, Right : String_Type) return Boolean
   is (Left > Right);

   function Greater_Or_Equal (Left, Right : String_Type) return Boolean
   is (Left >= Right);

   ---------------------------------------------------------------------------
   --  Conversion Operations
   ---------------------------------------------------------------------------

   function From_Latin_1 (Source : String) return String_Type
   is (To_String_Type (Source));

   function As_Latin_1 (Source : String_Type) return String
   is (To_Latin_1 (Source));

   ---------------------------------------------------------------------------
   --  Extended String Operations
   ---------------------------------------------------------------------------

   function Get_Hash (Key : String_Type) return Ada.Containers.Hash_Type
   is (Hash (Key));

   function Get_Slice (Source : String_Type; Low : Positive; High : Natural) return String_Type
   is (Slice (Source, Low, High));

   function Find_Index (Source : String_Type; Pattern : String_Type) return Natural
   is (Index (Source, Pattern));

   function Find_Index_Latin_1 (Source : String_Type; Pattern : String) return Natural
   is (Index_Latin_1 (Source, Pattern));

   function Contains (Source : String_Type; Pattern : String_Type) return Boolean
   is (Index (Source, Pattern) > 0);

   function Lower_Case (Source : String_Type) return String_Type
   is (To_Lower (Source));

   function Upper_Case (Source : String_Type) return String_Type
   is (To_Upper (Source));

   function Has_Prefix (Source : String_Type; Prefix : String_Type) return Boolean
   is (Starts_With (Source, Prefix));

   function Has_Prefix_Latin_1 (Source : String_Type; Prefix : String) return Boolean
   is (Starts_With_Latin_1 (Source, Prefix));

   function Has_Suffix (Source : String_Type; Suffix : String_Type) return Boolean
   is (Ends_With (Source, Suffix));

   function Trimmed (Source : String_Type) return String_Type
   is (Trim (Source));

   function Character_To_String (C : Character_Type) return String_Type
   is (From_Character (C));

   ---------------------------------------------------------------------------
   --  Latin-1 Concatenation
   ---------------------------------------------------------------------------

   function Concat_With_Latin_1 (Left : String_Type; Right : String) return String_Type
   is (Concat_String_Latin_1 (Left, Right));

   function Concat_Latin_1_With (Left : String; Right : String_Type) return String_Type
   is (Concat_Latin_1_String (Left, Right));

   ---------------------------------------------------------------------------
   --  Character Predicates
   ---------------------------------------------------------------------------

   function Is_Equals_Sign (C : Character_Type) return Boolean
   is (Character_Type'Pos (C) = Character'Pos ('='));

   function Is_Dash (C : Character_Type) return Boolean
   is (Character_Type'Pos (C) = Character'Pos ('-'));

end Strings;
