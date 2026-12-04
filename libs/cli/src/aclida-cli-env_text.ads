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
--  A variable is classified on its raw length, read through the OS seam
--  (Aclida.OS_Ingress), before any conversion: Unset (absent), Empty (set to the
--  empty string), Present (its well-formed text is then produced by the OS body),
--  or Oversized (its raw length exceeds the limit: a rejected value, never
--  converted). The limit is a parameter; the readers pass
--  Aclida.CLI.Ingress.Argv_Limit and the tests pass a small one.
--
--  SPARK: the environment is read only through Aclida.OS_Ingress (Global =>
--  Input OS_State). Every function here is pure over those reads.
--
--  Private: the public classification is Aclida.CLI.Environment.Env_Source.

with Aclida.CLI.Ingress;
with Aclida.OS_Ingress;
with Aclida.UTF_8;

private package Aclida.CLI.Env_Text
  with SPARK_Mode
is

   type Env_Class is (Unset, Empty, Present, Oversized);

   --  The class of the variable Name: Oversized when its raw length is more than Limit.
   function Classify (Name : String; Limit : Natural) return Env_Class
   with Global => (Input => Aclida.OS_Ingress.OS_State), Pre => Limit <= Aclida.CLI.Ingress.Argv_Limit;

   --  The well-formed text of the variable Name when it is Present and within Limit;
   --  the empty text for any other class (an Oversized value is never converted).
   function Value (Name : String; Limit : Natural) return Aclida.UTF_8.UTF_8_String
   with
     Global => (Input => Aclida.OS_Ingress.OS_State),
     Pre    => Limit <= Aclida.CLI.Ingress.Argv_Limit,
     Post   => Value'Result'First = 1 and then Value'Result'Length <= 3 * Limit;

   --  True when the variable Name is set, empty or not, oversized or not.
   function Is_Set (Name : String) return Boolean
   with Global => (Input => Aclida.OS_Ingress.OS_State);

   --  True when the variable is Empty, or Present with exactly the text Expected.
   --  An Oversized value is never equal to anything.
   function Equals (Name : String; Expected : Aclida.UTF_8.UTF_8_String; Limit : Natural) return Boolean
   with Global => (Input => Aclida.OS_Ingress.OS_State), Pre => Limit <= Aclida.CLI.Ingress.Argv_Limit;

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
