-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The private OS ingress seam: the process argument vector and the environment,
--  read as raw octets (ADR-0045 section 4, decision A5).
--
--  @description
--  Every read of the process command line and of the environment that Aclida
--  performs goes through this package. Each value comes back as its raw octets,
--  exactly as the operating system handed them over; the well-formed text of a
--  value and the scalar-to-octet boundaries of that text are computed from the
--  raw octets by the private sibling package Aclida.OS_Ingress_Decoding (pure SPARK).
--
--  The package is private: it is visible to the Aclida.CLI bodies and not part
--  of the public API. Its body is selected per operating system by the project
--  file: src/posix/ on POSIX systems, src/windows/ on Windows (later lot U3w,
--  which must implement this same specification).
--
--  The reads are modelled as external state (OS_State, Async_Writers): their
--  result is not a function of the Ada state, so callers take it through these
--  functions and never assume it is stable.

private package Aclida.OS_Ingress
  with SPARK_Mode, Abstract_State => (OS_State with External => Async_Writers)
is

   --  The number of arguments after the program name, the arguments of argv
   --  (argv (2) .. argv (argc)) numbered 1 .. Argument_Count.
   function Argument_Count return Natural
   with Global => (Input => OS_State);

   --  The raw octets of argument Index (1 = the first argument after the
   --  program name), lower bound 1.
   function Argument_Raw (Index : Positive) return String
   with
     Global => (Input => OS_State),
     Pre    => Index <= Argument_Count,
     Post   => Argument_Raw'Result'First = 1;

   --  True when the environment variable Name is set. A variable that is set
   --  to the empty string is set: absent and present-empty are different.
   function Environment_Present (Name : String) return Boolean
   with Global => (Input => OS_State);

   --  The raw octets of the value of the environment variable Name, lower
   --  bound 1. The value is empty when the variable is set to the empty string.
   function Environment_Raw (Name : String) return String
   with
     Global => (Input => OS_State),
     Pre    => Environment_Present (Name),
     Post   => Environment_Raw'Result'First = 1;

end Aclida.OS_Ingress;
