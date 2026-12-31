-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_UTF8_Test_Text
--
--  Purpose: Test-support bridge from String_Type literal wraps to the UTF-8 text contract
--           (ADR-0045, utf8-u5a migration-plan principle 5).
--
--  Responsibilities:
--    * Provide a To_String_Type identity on String, so that To_String_Type ("...") resolves
--      to a UTF-8 text where the migrated API takes Aclida.UTF_8.UTF_8_String.
--    * Leave the octets unchanged: no conversion, no bound, no replacement.
--
--  Design Notes:
--    Ada resolves the overload by the expected type: when a test unit `use`s this package
--    next to String_Types, a literal wrap that feeds a UTF-8 parameter picks this identity,
--    and one that feeds a String_Type keeps the String_Types version.
--
--  @summary
--  Test-support identity for the UTF-8 text contract (utf8-u5a, migration-plan principle 5).
--
--  @description
--  Literal wraps To_String_Type ("...") in the test units still compile while the API takes
--  Aclida.UTF_8.UTF_8_String: Ada resolves the overload by the expected type. The octets are unchanged.
--
--  External Effects: None
--  Thread Safety: Not applicable (pure function)
--  SPARK Status: Not Applicable (test support)

package Aclida_UTF8_Test_Text is

   function To_String_Type (Item : String) return String
   is (Item);

   --  Latin-1 projection of a UTF-8 text, as the former anystrings To_Latin_1 (pin c5ca8f6) gave it:
   --  the text is first made well-formed by U+FFFD substitution of each maximal ill-formed subpart
   --  (Unicode 3.9), then each code point is projected: a code point up to U+00FF gives the octet of
   --  that value, a higher one gives '?'. A leading byte order mark (EF BB BF) is not stripped: it
   --  gives '?' like any code point above U+00FF. Input is taken as String, so a non-well-formed
   --  octet string (for example a lone FF) is accepted and projected, not rejected by a predicate.
   function To_Latin_1 (Text : String) return String;

end Aclida_UTF8_Test_Text;
