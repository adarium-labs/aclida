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
with Aclida.OS_Ingress;
with Aclida.OS_Ingress_Value;
with Aclida.UTF_8;

private package Aclida.CLI.Env_Text
  with SPARK_Mode
is

   package Outcomes renames Aclida.OS_Ingress.Environment_Results;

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

   ---------------------------------------------------------------------------
   --  The failure of an environment read (A-U3w-10)
   ---------------------------------------------------------------------------

   --  Aclida.OS_Ingress.Read_Environment gives a snapshot or an OS failure (Windows only: POSIX
   --  cannot fail). Every reader that has no error channel treats the failure as "absent": the
   --  variable counts as not set, and the failure is not reported. The functions below are that
   --  treatment, one per way the readers use a snapshot; each is the snapshot function of the
   --  same name applied to the snapshot of the outcome.

   --  The snapshot of an outcome: the snapshot of a success, and the absent snapshot of a failure.
   function Item_Of (Outcome : Outcomes.Result) return Aclida.OS_Ingress_Value.Environment_Value
   with
     Global => null,
     Post   => (if Outcomes.Is_Failure (Outcome) then not Aclida.OS_Ingress_Value.Is_Present (Item_Of'Result));

   --  Classify_Item of the outcome (Unset for a failure): the reading of Aclida.CLI.Env_Reader.
   function Classify_Outcome
     (Outcome : Outcomes.Result; Limit : Natural) return Env_Class
   with Global => null, Pre => Limit <= Aclida.CLI.Ingress.Argv_Limit;

   --  Is_Present of the outcome (False for a failure): the presence predicate of the prerequisites.
   function Is_Present_Outcome (Outcome : Outcomes.Result) return Boolean
   with Global => null;

   --  Equals_Item of the outcome (False for a failure, whatever Expected): the equality predicate of
   --  the prerequisites.
   function Equals_Outcome
     (Outcome : Outcomes.Result;
      Expected : Aclida.UTF_8.UTF_8_String;
      Limit : Natural) return Boolean
   with Global => null, Pre => Limit <= Aclida.CLI.Ingress.Argv_Limit;

   --  Value_Item of the outcome (the empty text for a failure): the locale choice of the i18n layer
   --  and the shell detection.
   function Value_Outcome
     (Outcome : Outcomes.Result; Limit : Natural) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Limit <= Aclida.CLI.Ingress.Argv_Limit,
     Post   => Value_Outcome'Result'First = 1 and then Value_Outcome'Result'Length <= 3 * Limit;

   --  The raw octets of the outcome (empty for a failure): the install paths.
   function Raw_Outcome (Outcome : Outcomes.Result) return String
   with Global => null, Post => Raw_Outcome'Result'First = 1;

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
