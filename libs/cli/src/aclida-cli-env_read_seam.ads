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
--  Private: no public API. The injection is a test seam, set and cleared by the tests only.

with Aclida.OS_Ingress;

private package Aclida.CLI.Env_Read_Seam
  with SPARK_Mode, Abstract_State => (Injected_Failure with External => Async_Writers)
is

   --  The longest variable name that can be made to fail.
   Max_Name_Length : constant := 256;

   --  One read of the variable Name: the OS read, or the injected failure for that exact name.
   procedure Read (Name : String; Outcome : out Aclida.OS_Ingress.Environment_Results.Result)
   with Global => (Input => (Injected_Failure, Aclida.OS_Ingress.OS_State)), Always_Terminates;

   --  From now on, the read of Name fails with Code (one name at a time; a second call replaces it).
   procedure Inject_Failure (Name : String; Code : Aclida.OS_Ingress.OS_Error_Code)
   with Global => (Output => Injected_Failure), Pre => Name'Length <= Max_Name_Length, Always_Terminates;

   --  No read fails any more.
   procedure Clear_Failure
   with Global => (Output => Injected_Failure), Always_Terminates;

end Aclida.CLI.Env_Read_Seam;
