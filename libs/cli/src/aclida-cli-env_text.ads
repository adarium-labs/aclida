-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The classification of one environment variable on its raw octets (Q-U3-3,
--  answer A3), shared by every reader of the environment of the CLI library.
--
--  @description
--  A lookup reads the variable ONCE: the caller takes the snapshot with
--  Aclida.OS_Ingress.Read_Environment, then the class, the text and the equality are
--  pure functions of that snapshot (Aclida.OS_Ingress_Value). A concurrent change of the
--  environment therefore cannot make two answers of one lookup disagree.
--  The classes: Unset (absent), Empty (set to the empty string), Present (its text is
--  Algorithm R of the raw octets), Oversized (raw length above the limit: never converted).
--  The limit is a parameter; the readers pass Aclida.CLI.Ingress.Argv_Limit.
--
--  Every function here is pure (Global => null): the OS is read only by the caller.

with Aclida.CLI.Ingress;
with Aclida.OS_Ingress_Value;
with Aclida.UTF_8;

private package Aclida.CLI.Env_Text
  with SPARK_Mode
is

   type Env_Class is (Unset, Empty, Present, Oversized);

   --  The class of a snapshot, its raw length compared to Limit.
   function Classify_Item (Item : Aclida.OS_Ingress_Value.Environment_Value; Limit : Natural) return Env_Class
   with
     Global => null,
     Pre    => Limit <= Aclida.CLI.Ingress.Argv_Limit,
     Post   =>
       (if Classify_Item'Result = Present then Aclida.OS_Ingress_Value.Length (Item) in 1 .. Limit)
       and then (if Classify_Item'Result = Empty then Aclida.OS_Ingress_Value.Length (Item) = 0);

   --  The well-formed text of a snapshot when it is Present and within Limit; the empty
   --  text otherwise (an Oversized value is never converted).
   function Value_Item
     (Item : Aclida.OS_Ingress_Value.Environment_Value; Limit : Natural) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Limit <= Aclida.CLI.Ingress.Argv_Limit,
     Post   => Value_Item'Result'First = 1 and then Value_Item'Result'Length <= 3 * Limit;

   --  True when the snapshot is Empty, or Present with exactly the text Expected. An
   --  Oversized value is never equal to anything.
   function Equals_Item
     (Item : Aclida.OS_Ingress_Value.Environment_Value; Expected : Aclida.UTF_8.UTF_8_String; Limit : Natural)
      return Boolean
   with Global => null, Pre => Limit <= Aclida.CLI.Ingress.Argv_Limit;

   --  The first of the three values that is not empty (the locale candidates
   --  LC_ALL, LC_MESSAGES, LANG); the empty text when all three are empty.
   function First_Non_Empty (First, Second, Third : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Post   =>
       (if First'Length > 0 then First_Non_Empty'Result = First)
       and then (if First'Length = 0 and then Second'Length > 0 then First_Non_Empty'Result = Second)
       and then (if First'Length = 0 and then Second'Length = 0 then First_Non_Empty'Result = Third);

end Aclida.CLI.Env_Text;
