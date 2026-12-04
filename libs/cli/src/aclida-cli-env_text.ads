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
--  A variable is classified once, on the raw length reported by the OS seam
--  (Aclida.OS_Ingress), before any conversion: Unset (absent), Empty (set to
--  the empty string), Present (its text is then produced by the OS body, with
--  Algorithm R), or Oversized (its raw length exceeds the limit, the length
--  rule of the ingress: a rejected value, never converted).
--
--  The limit is a parameter, so the tests drive the boundary with a small
--  limit; the readers pass Aclida.CLI.Ingress.Argv_Limit.
--
--  Not a public unit: the readers reach it through Aclida.CLI.Environment
--  (Read) and their own bodies; Aclida.CLI.Environment.Env_Source is the public
--  classification.

with Aclida.CLI.Ingress;
with String_Types;

private package Aclida.CLI.Env_Text
  with SPARK_Mode => Off
is

   type Env_Class is (Unset, Empty, Present, Oversized);

   --  The class of the variable Name, its raw length compared to Limit.
   function Classify (Name : String; Limit : Natural) return Env_Class
   with Pre => Limit <= Aclida.CLI.Ingress.Argv_Limit;

   --  The well-formed text of the variable Name when it is Present, Empty_String
   --  for any other class (an Oversized value is never converted).
   function Value (Name : String; Limit : Natural) return String_Types.String_Type
   with Pre => Limit <= Aclida.CLI.Ingress.Argv_Limit;

   --  True when the variable Name is set, empty or not, oversized or not.
   function Is_Set (Name : String) return Boolean;

   --  True when the variable is Empty or Present with exactly the text Expected.
   --  An Oversized value is never equal to anything.
   function Equals (Name : String; Expected : String_Types.String_Type; Limit : Natural) return Boolean
   with Pre => Limit <= Aclida.CLI.Ingress.Argv_Limit;

   --  The first of the three values that is not empty (the locale candidates
   --  LC_ALL, LC_MESSAGES, LANG); Empty_String when all are empty.
   function First_Non_Empty (First, Second, Third : String_Types.String_Type) return String_Types.String_Type;

end Aclida.CLI.Env_Text;
