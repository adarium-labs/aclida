-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The failure texts of a run as one private copyable record with an invariant
--  (private, SPARK, ADR-0045, human decision A-U5b-41).
--
--  @description
--  Message_Data holds the first failure text, the later failure texts joined by
--  "; ", the flag that says the later text is full (cut at its bound), and the
--  dedupe key of the later texts. The four parts are kept together so that the
--  bound of the key is a type invariant, proved in this unit: outside a cut, the
--  key is at most the length of the first text, of the later text and of their
--  separators and NUL marks; a cut adds one entry of at most 65 538 octets, so the
--  key then stays within 196 614 octets. The append of the key therefore needs no
--  guard: its precondition follows from the invariant.
--
--  The unit is private to Aclida.CLI. Aclida.CLI.Context exposes the record
--  through its public part; the stores are those of Aclida.CLI.Bounded_Stored_Text.

with Aclida.UTF_8;
with Aclida.CLI.Bounded_Stored_Text;

private package Aclida.CLI.Failure_Messages
  with SPARK_Mode => On, Always_Terminates
is

   --  A failure record: well-formed UTF-8 texts within the bounds of the stores.
   type Message_Data is private;

   --  The empty record: no text, no key, not full.
   function Empty return Message_Data
   with Global => null;

   --  Octets of the first failure text, and the first failure text (lower bound 1).
   function First_Length (Item : Message_Data) return Natural
   with Global => null, Post => First_Length'Result <= Aclida.CLI.Bounded_Stored_Text.MAX_STORED_FAILURE_OCTETS;

   function First_Value (Item : Message_Data) return Aclida.UTF_8.UTF_8_String
   with Global => null, Post => First_Value'Result'First = 1 and then First_Value'Result'Length = First_Length (Item);

   --  Octets of the later failure texts, and those texts (lower bound 1).
   function Later_Length (Item : Message_Data) return Natural
   with Global => null, Post => Later_Length'Result <= Aclida.CLI.Bounded_Stored_Text.MAX_STORED_FAILURE_OCTETS;

   function Later_Value (Item : Message_Data) return Aclida.UTF_8.UTF_8_String
   with Global => null, Post => Later_Value'Result'First = 1 and then Later_Value'Result'Length = Later_Length (Item);

   --  True once the later texts are cut at their bound: the message is then full.
   function Is_Full (Item : Message_Data) return Boolean
   with Global => null;

   --  The dedupe key (lower bound 1).
   function Key_Length (Item : Message_Data) return Natural
   with Global => null, Post => Key_Length'Result <= Aclida.CLI.Bounded_Stored_Text.MAX_STORED_KEY_OCTETS;

   function Key_Value (Item : Message_Data) return Aclida.UTF_8.UTF_8_String
   with Global => null, Post => Key_Value'Result'First = 1 and then Key_Value'Result'Length = Key_Length (Item);

   --  The dedupe entry of a text: the text between two NUL characters, so a whole text is matched.
   function Key_Entry (Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Text'First = 1 and then Text'Length <= Aclida.CLI.Bounded_Stored_Text.MAX_STORED_FAILURE_OCTETS,
     Post   => Key_Entry'Result'First = 1 and then Key_Entry'Result'Length = Text'Length + 2;

   --  Left & Middle & Right, the concatenation of three well-formed texts from 1.
   function Join
     (Left : Aclida.UTF_8.UTF_8_String; Middle : Aclida.UTF_8.UTF_8_String; Right : Aclida.UTF_8.UTF_8_String)
      return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    =>
       Left'First = 1
       and then Middle'First = 1
       and then Right'First = 1
       and then Left'Length <= Aclida.CLI.Bounded_Stored_Text.MAX_STORED_FAILURE_OCTETS
       and then Middle'Length <= 2
       and then Right'Length <= Aclida.CLI.Bounded_Stored_Text.MAX_STORED_FAILURE_OCTETS,
     Post   => Join'Result = Left & Middle & Right and then Join'Result'First = 1;

   --  Sets the first failure text of a record that has none (no later text, no key).
   procedure Set_First (Item : in out Message_Data; Text : Aclida.UTF_8.UTF_8_String)
   with
     Global => null,
     Pre    =>
       Text'First = 1
       and then Text'Length <= Aclida.CLI.Bounded_Stored_Text.MAX_STORED_FAILURE_OCTETS
       and then First_Length (Item) = 0,
     Post   => First_Value (Item) = Text;

   --  Adds a text that is not already reported. Text is the bounded text: Was_Cut tells that its raw
   --  form was cut to fit. An empty record takes Text as its first text; otherwise Text joins the later
   --  texts, cut at the bound with Marker when the joined text does not fit, which makes the record full.
   --  Keyed adds the text to the dedupe key (its entry is Key_Entry (Text)).
   procedure Add_Text
     (Item    : in out Message_Data;
      Text    : Aclida.UTF_8.UTF_8_String;
      Was_Cut : Boolean;
      Marker  : Aclida.UTF_8.UTF_8_String;
      Keyed   : Boolean)
   with
     Global => null,
     Pre    =>
       Text'First = 1
       and then Text'Length in 1 .. Aclida.CLI.Bounded_Stored_Text.MAX_STORED_FAILURE_OCTETS
       and then Marker'First = 1
       and then Marker'Length <= Aclida.CLI.Bounded_Stored_Text.MAX_STORED_FAILURE_OCTETS
       and then not Is_Full (Item);

private

   --  The key of a full record: two full texts of the bound, with their separator, plus one entry of a text
   --  that is cut (2 * 65 536 + 4 + 65 538).
   Full_Key_Bound : constant := 196_614;

   type Message_Data is record
      First_Text : Aclida.CLI.Bounded_Stored_Text.Failure_Store;
      Later_Text : Aclida.CLI.Bounded_Stored_Text.Failure_Store;
      Later_Full : Boolean := False;
      Dedupe     : Aclida.CLI.Bounded_Stored_Text.Key_Store;
   end record
   with
     Type_Invariant =>
       (if Aclida.CLI.Bounded_Stored_Text.Failure_Length (First_Text) = 0
        then
          Aclida.CLI.Bounded_Stored_Text.Failure_Length (Later_Text) = 0
          and then not Later_Full
          and then Aclida.CLI.Bounded_Stored_Text.Key_Length (Dedupe) = 0)
       and then (if Later_Full
                 then
                   Aclida.CLI.Bounded_Stored_Text.Failure_Length (First_Text) > 0
                   and then Aclida.CLI.Bounded_Stored_Text.Key_Length (Dedupe) <= Full_Key_Bound)
       and then (if not Later_Full
                 then
                   Aclida.CLI.Bounded_Stored_Text.Key_Length (Dedupe)
                   <= Aclida.CLI.Bounded_Stored_Text.Failure_Length (First_Text)
                      + Aclida.CLI.Bounded_Stored_Text.Failure_Length (Later_Text)
                      + (if Aclida.CLI.Bounded_Stored_Text.Failure_Length (First_Text) > 0 then 2 else 0)
                      + (if Aclida.CLI.Bounded_Stored_Text.Failure_Length (Later_Text) > 0 then 2 else 0));

end Aclida.CLI.Failure_Messages;
