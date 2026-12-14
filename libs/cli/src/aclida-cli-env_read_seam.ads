-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The one environment read of the CLI library, with a synthetic failure for the tests (A-U3w-11).
--
--  @description
--  Read is Aclida.OS_Ingress.Read_Environment, except for the one variable name given to
--  Inject_Failure: the read of that name then gives an OS failure with the injected code, as a
--  Windows read that GetEnvironmentVariableW refuses. POSIX cannot fail, so this is the only way
--  to drive the failure through the production path (the readers, the bindings, the diagnostic).
--  Nothing is injected by default: the production behavior is the OS read.
--
--  Private: no public API. The injection is a test seam, set and cleared by the tests only; they
--  are sequential, so a read and an injection never overlap.
--
--  SPARK: the specification is SPARK and states the contract of Read as the one of the OS read.
--  The injected failure is package state of the body, which carries no SPARK aspect and is not
--  analysed: the state is hidden from the contracts, so the proof of the readers sees the OS read only
--  (the injected failure is a result of the same type, a failed Aclida.Results value).

with Aclida.OS_Ingress;

private package Aclida.CLI.Env_Read_Seam
  with SPARK_Mode
is

   --  The longest variable name that can be made to fail.
   Max_Name_Length : constant := 256;

   --  One read of the variable Name: the OS read, or the injected failure for that exact name.
   function Read (Name : String) return Aclida.OS_Ingress.Environment_Results.Result
   with Volatile_Function, Global => (Input => Aclida.OS_Ingress.OS_State);

   --  From now on, the read of Name fails with Code (one name at a time; a second call replaces it).
   procedure Inject_Failure (Name : String; Code : Aclida.OS_Ingress.OS_Error_Code)
   with Global => null, Pre => Name'Length <= Max_Name_Length, Always_Terminates;

   --  No read fails any more.
   procedure Clear_Failure
   with Global => null, Always_Terminates;

end Aclida.CLI.Env_Read_Seam;
