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

   --  Latin-1 projection of a UTF-8 text, as the former anystrings To_Latin_1 (pin c5ca8f6) gave it.
   --  Input is taken as String, so a non-well-formed octet string (for example a lone FF) is accepted
   --  and projected, not rejected by a predicate. The oracle is independent of the production decoder
   --  and substituter: it walks Text directly, left to right, and never forms an index past Text'Last.
   --  At each position it reads either
   --    * one well-formed sequence (Unicode Table 3-7: shortest form, no surrogate, at most U+10FFFF),
   --      which gives the octet of its scalar when that is at most U+00FF, else '?'; or
   --    * one maximal ill-formed subpart (Unicode 3.9, as Decode_Replacing at the pin): the lead byte
   --      and the continuation bytes the table accepts after it, the first refused byte not consumed;
   --      a byte that is never a lead (80 .. C1, F5 .. FF) is a subpart of one byte; it gives one '?'.
   --  A leading byte order mark (EF BB BF, U+FEFF) is not stripped: it gives '?' like any scalar above
   --  U+00FF. The result is never longer than Text, as each sequence or subpart gives one octet.
   function To_Latin_1 (Text : String) return String;

end Aclida_UTF8_Test_Text;
