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
--  The text and the scalar-to-octet boundaries of an argument or of an environment
--  value are produced by the OS body, and callers must never re-derive them from
--  the raw octets. The POSIX body applies Algorithm R (one U+FFFD per maximal
--  ill-formed subpart, Aclida.UTF_8.Substitution) and the boundaries of that walk.
--  The Windows body (lot U3w) decodes the UTF-16 value directly (one U+FFFD per
--  unpaired surrogate, a lone surrogate being 3 WTF-8 octets and 1 scalar); the
--  same specification then holds. Callers test the raw length once against the
--  substitution input bound before the text getter.
--
--  The reads are modelled as the abstract state OS_State, read through Global =>
--  Input. Within one call the process environment is taken as fixed: a CLI does not
--  modify its own environment while it reads it. A concurrent in-process change
--  (setenv from another thread) is outside this model. The model is not external
--  (Async_Writers) because a precondition such as Environment_Length (Name) after
--  Environment_Present (Name) must be provable, and it is not provable across
--  independent volatile reads.

with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

private package Aclida.OS_Ingress
  with SPARK_Mode, Abstract_State => OS_State
is

   --  The number of arguments after the program name, the arguments of argv
   --  (argv (2) .. argv (argc)) numbered 1 .. Argument_Count.
   function Argument_Count return Natural
   with Global => (Input => OS_State);

   --  The raw octets of argument Index (1 = the first argument after the
   --  program name), lower bound 1.
   function Argument_Raw (Index : Positive) return String
   with Global => (Input => OS_State), Pre => Index <= Argument_Count, Post => Argument_Raw'Result'First = 1;

   --  True when the environment variable Name is set. A variable that is set
   --  to the empty string is set: absent and present-empty are different.
   function Environment_Present (Name : String) return Boolean
   with Global => (Input => OS_State);

   --  The raw octets of the value of the environment variable Name, lower
   --  bound 1. The value is empty when the variable is set to the empty string.
   function Environment_Raw (Name : String) return String
   with Global => (Input => OS_State), Pre => Environment_Present (Name), Post => Environment_Raw'Result'First = 1;

   --  The number of raw octets of argument Index and of environment value Name.
   function Argument_Length (Index : Positive) return Natural
   with Global => (Input => OS_State), Pre => Index <= Argument_Count;

   function Environment_Length (Name : String) return Natural
   with Global => (Input => OS_State), Pre => Environment_Present (Name);

   --  The well-formed text of argument Index and of environment value Name, produced
   --  by the OS body (see the header). The caller has tested the raw length against
   --  the substitution input bound.
   function Argument_Text (Index : Positive) return Aclida.UTF_8.UTF_8_String
   with
     Global => (Input => OS_State),
     Pre    => Index <= Argument_Count and then Argument_Length (Index) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   => Argument_Text'Result'First = 1 and then Argument_Text'Result'Length <= 3 * Argument_Length (Index);

   function Environment_Text (Name : String) return Aclida.UTF_8.UTF_8_String
   with
     Global => (Input => OS_State),
     Pre    =>
       Environment_Present (Name) and then Environment_Length (Name) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   =>
       Environment_Text'Result'First = 1 and then Environment_Text'Result'Length <= 3 * Environment_Length (Name);

   --  The number of scalars of the text of argument Index and of environment value Name.
   function Argument_Scalar_Count (Index : Positive) return Natural
   with
     Global => (Input => OS_State),
     Pre    => Index <= Argument_Count,
     Post   => Argument_Scalar_Count'Result <= Argument_Length (Index);

   function Environment_Scalar_Count (Name : String) return Natural
   with
     Global => (Input => OS_State),
     Pre    => Environment_Present (Name),
     Post   => Environment_Scalar_Count'Result <= Environment_Length (Name);

   --  B (Scalars): the raw octets consumed by the first Scalars scalars of the text.
   --  B (0) is zero, and B (Scalar count) is the raw length.
   function Argument_Octets_Before (Index : Positive; Scalars : Natural) return Natural
   with
     Global => (Input => OS_State),
     Pre    => Index <= Argument_Count and then Scalars <= Argument_Scalar_Count (Index),
     Post   =>
       Argument_Octets_Before'Result <= Argument_Length (Index)
       and then (if Scalars = 0 then Argument_Octets_Before'Result = 0)
       and then (if Scalars = Argument_Scalar_Count (Index)
                 then Argument_Octets_Before'Result = Argument_Length (Index));

   function Environment_Octets_Before (Name : String; Scalars : Natural) return Natural
   with
     Global => (Input => OS_State),
     Pre    => Environment_Present (Name) and then Scalars <= Environment_Scalar_Count (Name),
     Post   =>
       Environment_Octets_Before'Result <= Environment_Length (Name)
       and then (if Scalars = 0 then Environment_Octets_Before'Result = 0)
       and then (if Scalars = Environment_Scalar_Count (Name)
                 then Environment_Octets_Before'Result = Environment_Length (Name));

end Aclida.OS_Ingress;
