-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Private ordered log of bounded error messages (private, SPARK, ADR-0045, human decision A-U5b-48).
--
--  @description
--  The log keeps up to MAX_ENTRIES messages of at most MAX_MESSAGE_OCTETS octets each, in the order they were added.
--  The bound of one message is the type invariant of its Failure_Store (Aclida.CLI.Bounded_Stored_Text), so the log
--  states no quantified invariant over its elements: Aclida.CLI.Validation keeps its aggregate result in a log and
--  reaches it only through the contracts below. Joined is the messages separated by LF; its total length is bounded
--  by the bound of one message times the capacity, and that is proved here. The unit is a private child of
--  Aclida.CLI: the log is not part of the public interface.

with Aclida.CLI.Bounded_Stored_Text;
with Aclida.UTF_8;
with Aclida_Cli_Config;
private with Aclida.CLI.Failure_Cut;

private package Aclida.CLI.Error_Log
  with SPARK_Mode => On, Always_Terminates
is

   --  Maximum number of messages
   MAX_ENTRIES : constant := Aclida_Cli_Config.Max_Collected_Errors;

   --  Maximum octets of one message
   MAX_MESSAGE_OCTETS : constant := Aclida.CLI.Bounded_Stored_Text.MAX_STORED_FAILURE_OCTETS;

   --  The log of at most MAX_ENTRIES messages, with a mark that tells that a message was dropped. The default is the
   --  empty log, not marked. A smaller capacity is the business of the client (Aclida.CLI.Validation states it in
   --  the type invariant of its aggregate result).
   type Log is private with Default_Initial_Condition => Count (Log) = 0 and then not Has_Drop_Mark (Log);

   --  Number of messages; never more than MAX_ENTRIES.
   function Count (Item : Log) return Natural
   with Global => null, Post => Count'Result <= MAX_ENTRIES;

   --  True once Mark_Dropped was called.
   function Has_Drop_Mark (Item : Log) return Boolean
   with Global => null;

   --  The log without message, not marked.
   function Empty return Log
   with Global => null, Post => Count (Empty'Result) = 0 and then not Has_Drop_Mark (Empty'Result);

   --  The message at Index, with lower bound 1.
   function Message (Item : Log; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Index <= Count (Item),
     Post   => Message'Result'First = 1 and then Message'Result'Length <= MAX_MESSAGE_OCTETS;

   --  The marker that ends a cut message (the marker of Aclida.CLI.Context, A-U5b-2).
   TRUNCATION_MARKER : constant Aclida.UTF_8.UTF_8_String := " [truncated]";

   --  Result is the cut of Text that A-U5b-2 prescribes, with the bound of one message: Text itself when it fits,
   --  otherwise its longest complete UTF-8 prefix that leaves room for TRUNCATION_MARKER, then the marker. The
   --  statement is given by Lemma_Cut_Statement; the function itself is opaque to the clients, so that the
   --  quantified statement is not part of their proof context.
   function Is_Cut (Text : Aclida.UTF_8.UTF_8_String; Result : Aclida.UTF_8.UTF_8_String) return Boolean
   with Ghost, Global => null;

   --  The statement of Is_Cut (the shape of Aclida.CLI.Context.Is_Prescribed_Cut, with MAX_MESSAGE_OCTETS and
   --  TRUNCATION_MARKER). A ghost procedure, not a function: its Post is used where it is called only.
   procedure Lemma_Cut_Statement (Text : Aclida.UTF_8.UTF_8_String; Result : Aclida.UTF_8.UTF_8_String)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Is_Cut (Text, Result),
     Post   =>
       Text'First = 1
       and then Result'First = 1
       and then (if Text'Length <= MAX_MESSAGE_OCTETS
                 then Result = Text
                 else
                   Result'Length >= TRUNCATION_MARKER'Length
                   and then Result'Length <= MAX_MESSAGE_OCTETS
                   and then Result'Length - TRUNCATION_MARKER'Length < Text'Length
                   and then Aclida.UTF_8.Octet_At (Text, Result'Length - TRUNCATION_MARKER'Length)
                            not in 16#80# .. 16#BF#
                   and then Result (Result'Length - TRUNCATION_MARKER'Length + 1 .. Result'Length) = TRUNCATION_MARKER
                   and then Result (1 .. Result'Length - TRUNCATION_MARKER'Length)
                            = Text (1 .. Result'Length - TRUNCATION_MARKER'Length)
                   and then (for all Q in
                               Result'Length
                               - TRUNCATION_MARKER'Length
                               + 1
                               .. MAX_MESSAGE_OCTETS - TRUNCATION_MARKER'Length =>
                               Q < Text'Length and then Aclida.UTF_8.Octet_At (Text, Q) in 16#80# .. 16#BF#));

   --  Every message of Old_Log is, at the same index, a message of New_Log (New_Log has at least as many).
   --  Opaque to the clients, like Is_Cut; Lemma_Same_Prefix gives one message at a time.
   function Same_Prefix (New_Log : Log; Old_Log : Log) return Boolean
   with Ghost, Global => null;

   --  The message of Old_Log at Index is the message of New_Log at Index.
   procedure Lemma_Same_Prefix (New_Log : Log; Old_Log : Log; Index : Positive)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Same_Prefix (New_Log, Old_Log) and then Index <= Count (Old_Log),
     Post   => Count (Old_Log) <= Count (New_Log) and then Message (New_Log, Index) = Message (Old_Log, Index);

   --  Appends the cut of Text as the last message; the messages before it are unchanged. The log must have a place
   --  left. No precondition on the length of Text: a long text is cut (A-U5b-48).
   procedure Add_Cut (Item : in out Log; Text : Aclida.UTF_8.UTF_8_String)
   with
     Global => null,
     Pre    => Count (Item) < MAX_ENTRIES and then Text'First = 1,
     Post   =>
       Count (Item) = Count (Item'Old) + 1
       and then Is_Cut (Text, Message (Item, Count (Item)))
       and then Same_Prefix (Item, Item'Old)
       and then Has_Drop_Mark (Item) = Has_Drop_Mark (Item'Old);

   --  The messages in order, separated by LF (no separator after the last one), with lower bound 1.
   function Joined (Item : Log) return Aclida.UTF_8.UTF_8_String
   with Global => null, Post => Joined'Result'First = 1;

   --  Marks the log: a message was dropped. The messages and the count are unchanged.
   procedure Mark_Dropped (Item : in out Log)
   with
     Global => null,
     Post   =>
       Has_Drop_Mark (Item)
       and then Count (Item) = Count (Item'Old)
       and then Same_Prefix (Item, Item'Old)
       and then Joined (Item) = Joined (Item'Old);

private

   type Entry_Array is array (1 .. MAX_ENTRIES) of Aclida.CLI.Bounded_Stored_Text.Failure_Store;

   --  The number of messages held: the bound is the subtype, so the log needs no invariant.
   subtype Entry_Count is Natural range 0 .. MAX_ENTRIES;

   type Log is record
      Used      : Entry_Count := 0;
      Truncated : Boolean := False;
      Entries   : Entry_Array;
   end record;

   function Count (Item : Log) return Natural
   is (Item.Used);

   function Has_Drop_Mark (Item : Log) return Boolean
   is (Item.Truncated);

   --  The messages Entries (1 .. Used), separated by LF.
   function Join (Entries : Entry_Array; Used : Natural) return Aclida.UTF_8.UTF_8_String
   with Global => null, Pre => Used <= MAX_ENTRIES, Post => Join'Result'First = 1;

   function Joined (Item : Log) return Aclida.UTF_8.UTF_8_String
   is (Join (Item.Entries, Item.Used));

   function Same_Prefix (New_Log : Log; Old_Log : Log) return Boolean
   is (Old_Log.Used <= New_Log.Used
       and then (for all I in 1 .. Old_Log.Used =>
                   Aclida.CLI.Bounded_Stored_Text.Failure_Value (New_Log.Entries (I))
                   = Aclida.CLI.Bounded_Stored_Text.Failure_Value (Old_Log.Entries (I))));

   function Is_Cut (Text : Aclida.UTF_8.UTF_8_String; Result : Aclida.UTF_8.UTF_8_String) return Boolean
   is (Text'First = 1
       and then Result'First = 1
       and then Result = Aclida.CLI.Failure_Cut.Cut (Text, TRUNCATION_MARKER, MAX_MESSAGE_OCTETS));

end Aclida.CLI.Error_Log;
