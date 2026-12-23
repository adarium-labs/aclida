-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Ascii_Text - ASCII-only Octet Helpers
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  ASCII-only comparison helpers for the shell catalog, the built-in backends
--  and the backend contract.
--
--  @description
--  Shell names, aliases, environment probe names and version strings are
--  ASCII by nature, and the environment values are raw octets that may not be
--  UTF-8 (ADR-0045, A5).  These helpers therefore work on Standard String
--  octets and touch only the ASCII letters and the ASCII white space: a byte
--  that is not an ASCII letter or white space is never changed, so no UTF-8
--  sequence is altered and no UTF-8 predicate is involved.
--
--  Private child of Aclida.CLI.Completion.Shells: only its sibling children
--  can name it.
--
--  External Effects: None.
--  Thread Safety: Thread-safe (no mutable state).
--  SPARK Status: SPARK_Mode On.

with Aclida.UTF_8;

private package Aclida.CLI.Completion.Shells.Ascii_Text
  with SPARK_Mode
is

   --  Offset between an ASCII upper-case letter and its lower-case form.
   Case_Offset : constant := Character'Pos ('a') - Character'Pos ('A');

   --  The lower-case form of one octet: an ASCII upper-case letter maps to its
   --  lower-case letter, every other octet is unchanged.  An octet of a
   --  multi-octet UTF-8 sequence (above 127) is never changed, and an ASCII
   --  octet stays ASCII.
   function Fold (C : Character) return Character
   is (if C in 'A' .. 'Z' then Character'Val (Character'Pos (C) + Case_Offset) else C)
   with
     Global => null,
     Post   => (if Character'Pos (C) > 127 then Fold'Result = C else Character'Pos (Fold'Result) <= 127);

   --  Copy of Item with every ASCII upper-case letter mapped to lower case.
   --  Other octets are unchanged.
   --
   --  @param Item The octets to fold.
   --  @return The folded octets, same bounds length as Item.
   function Lower (Item : String) return String
   with
     Global => null,
     Post   =>
       Lower'Result'Length = Item'Length
       and then Lower'Result'First = Item'First
       and then (for all Index in Item'Range => Lower'Result (Index) = Fold (Item (Index)));

   --  Copy of Item with every ASCII lower-case letter mapped to upper case.
   --  Other octets are unchanged.
   --
   --  @param Item The octets to fold.
   --  @return The folded octets, same length as Item.
   function Upper (Item : String) return String
   with Global => null, Post => Upper'Result'Length = Item'Length;

   --  Copy of Item without its leading and trailing ASCII white space (space,
   --  horizontal tab, line feed, vertical tab, form feed, carriage return).
   --
   --  @param Item The octets to trim.
   --  @return The trimmed octets, a sub-sequence of Item.
   function Trim (Item : String) return String
   with Global => null, Post => Trim'Result'Length <= Item'Length;

   --  Folding to lower case keeps well-formed UTF-8 well formed: it maps ASCII
   --  octets to ASCII octets and leaves every other octet as it is, so the
   --  sequence widths are unchanged.
   procedure Lemma_Lower_Well_Formed (Item : Aclida.UTF_8.UTF_8_String)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Item'Length <= Natural'Last,
     Post   => Aclida.UTF_8.Is_Well_Formed (Lower (Item));

end Aclida.CLI.Completion.Shells.Ascii_Text;
