-------------------------------------------------------------------------------
--  Aclida.Standard_String_Operations - Operations for Unbounded_String
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Provides operations required for instantiating Aclida.Strings with
--  Ada.Strings.Unbounded.Unbounded_String.
--
--  @description
--  This package wraps Unbounded_String operations to match the signature
--  required by the Aclida.Strings generic package. Note that we use
--  Unbounded_String instead of Standard.String because String is an
--  unconstrained array type which cannot be used as a generic formal
--  private type.
--
--  For UTF-8 support, string content is assumed to be UTF-8 encoded.
--  Length and Element operate on bytes (Character values), not Unicode
--  code points. For full Unicode support, use the VSS or UXStrings
--  instantiation.

with Ada.Strings.Unbounded;

package Aclida.Standard_String_Operations is

   subtype Unbounded_String is Ada.Strings.Unbounded.Unbounded_String;

   --  Empty string constant
   Null_Unbounded_String : constant Unbounded_String :=
     Ada.Strings.Unbounded.Null_Unbounded_String;

   --  Returns the length of the string
   function Length (Source : Unbounded_String) return Natural
     renames Ada.Strings.Unbounded.Length;

   --  Returns True if the string is empty
   function Is_Empty (Source : Unbounded_String) return Boolean
   is (Ada.Strings.Unbounded.Length (Source) = 0);

   --  Returns the character at position Index (1-indexed)
   function Element
     (Source : Unbounded_String;
      Index  : Positive) return Character
     renames Ada.Strings.Unbounded.Element;

   --  Concatenation of two strings
   function Concat_Strings
     (Left  : Unbounded_String;
      Right : Unbounded_String) return Unbounded_String
     renames Ada.Strings.Unbounded."&";

   --  Concatenation of a string and a character
   function Concat_String_Character
     (Left  : Unbounded_String;
      Right : Character) return Unbounded_String
     renames Ada.Strings.Unbounded."&";

   --  Concatenation of a character and a string
   function Concat_Character_String
     (Left  : Character;
      Right : Unbounded_String) return Unbounded_String
     renames Ada.Strings.Unbounded."&";

   --  Comparison operators
   function "="
     (Left, Right : Unbounded_String) return Boolean
     renames Ada.Strings.Unbounded."=";

   function "<"
     (Left, Right : Unbounded_String) return Boolean
     renames Ada.Strings.Unbounded."<";

   function "<="
     (Left, Right : Unbounded_String) return Boolean
     renames Ada.Strings.Unbounded."<=";

   function ">"
     (Left, Right : Unbounded_String) return Boolean
     renames Ada.Strings.Unbounded.">";

   function ">="
     (Left, Right : Unbounded_String) return Boolean
     renames Ada.Strings.Unbounded.">=";

   --  Conversion helpers
   function To_Unbounded_String (Source : String) return Unbounded_String
     renames Ada.Strings.Unbounded.To_Unbounded_String;

   function To_String (Source : Unbounded_String) return String
     renames Ada.Strings.Unbounded.To_String;

end Aclida.Standard_String_Operations;
