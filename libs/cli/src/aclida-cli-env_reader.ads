-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The reading of one environment variable with an injected ingress limit (Q-U3-3, A3).
--
--  @description
--  One OS read (Aclida.CLI.Env_Read_Seam.Read, i.e. Aclida.OS_Ingress.Read_Environment), then the
--  class and the text from that snapshot (Aclida.CLI.Env_Text); or the OS failure of that read.
--  Aclida.CLI.Environment.Read is Read_With_Limit at Aclida.CLI.Ingress.Argv_Limit. The command
--  pipeline passes the limit it was given, so the tests drive the Oversized class with a small limit.
--
--  SPARK (O-U3-2): the OS is read only through the SPARK seam; the reading is the public
--  Aclida.CLI.Environment.Env_Reading record.

with Aclida.CLI.Environment;
with Aclida.CLI.Env_Text;
with Aclida.CLI.Ingress;
with Aclida.OS_Ingress;
with Aclida.UTF_8;
with String_Types;

private package Aclida.CLI.Env_Reader
  with SPARK_Mode
is

   --  The reading as the public Aclida.CLI.Environment.Read gives it: an OS failure of the read is
   --  projected on Unset (the public Env_Source has no failure case, so a direct call follows the
   --  convention "absent"). The bindings do not use it: they read through Read_Raw and reject the failure.
   function Read_With_Limit (Name : String_Types.String_Type; Limit : Natural) return Aclida.CLI.Environment.Env_Reading
   with Volatile_Function, Pre => Limit <= Aclida.CLI.Ingress.Argv_Limit;

   --  The one outcome of a lookup (A-U3w-11): exactly one of
   --    * a classified reading with the raw octets of the value it read (Failed = False): Raw is the
   --      octets of the received value when Reading.Source is Present, and empty otherwise; Text is its
   --      well-formed text (Aclida.CLI.Env_Text.Value_Item), empty otherwise;
   --    * a failure of the OS read with its native code (Failed = True), no class and no octets: the
   --      variable is neither absent nor present, its existence is unknown.
   --  Reading is the one Read_With_Limit returns for the same read, when the read did not fail.
   type Raw_Reading
     (Failed      : Boolean;
      Length      : Natural;
      Text_Length : Natural)
   is record
      case Failed is
         when False =>
            Reading : Aclida.CLI.Environment.Env_Reading;
            Raw     : String (1 .. Length);
            Text    : Aclida.UTF_8.UTF_8_String (1 .. Text_Length);

         when True =>
            Code : Aclida.OS_Ingress.OS_Error_Code;
      end case;
   end record;

   --  The lookup of Name: one OS read (Aclida.CLI.Env_Read_Seam.Read), then its classification.
   function Read_Raw (Name : String_Types.String_Type; Limit : Natural) return Raw_Reading
   with Volatile_Function, Pre => Limit <= Aclida.CLI.Ingress.Argv_Limit;

   --  The classification of an outcome: a snapshot is classified at Limit, a failure keeps its code.
   function Raw_Of_Outcome (Outcome : Aclida.CLI.Env_Text.Outcomes.Result; Limit : Natural) return Raw_Reading
   with Global => null, Pre => Limit <= Aclida.CLI.Ingress.Argv_Limit;

   --  True when the OS read failed.
   function Is_Failed (Lookup : Raw_Reading) return Boolean
   is (Lookup.Failed);

   --  The reading of a lookup that did not fail; Unset for a failure (callers test Is_Failed first).
   function Reading_Of (Lookup : Raw_Reading) return Aclida.CLI.Environment.Env_Reading
   is (if Lookup.Failed
       then (Source => Aclida.CLI.Environment.Unset, Value => String_Types.Empty_String)
       else Lookup.Reading);

end Aclida.CLI.Env_Reader;
