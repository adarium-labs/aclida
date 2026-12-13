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
--  exactly as the operating system handed them over.
--
--  Environment lookups are snapshots. Read_Environment performs ONE read of the
--  OS state and stores the result (presence and raw octets) in an Environment_Value,
--  which is immutable from then on: Aclida.OS_Ingress_Value computes everything
--  from it (presence, length, text, boundaries) with no further OS access. Within one
--  lookup, presence, length and octets therefore agree with each other.
--  Outside the model: a concurrent change of the environment by another thread during
--  the read (setenv, unsetenv) is an application responsibility, as for
--  Ada.Environment_Variables: getenv and setenv are not thread-safe in POSIX. No
--  synchronization is provided here.
--
--  The text and the scalar-to-octet boundaries of an argument or of an environment
--  value are produced by the OS body, and callers must never re-derive them from
--  the raw octets. The POSIX body applies Algorithm R (one U+FFFD per maximal
--  ill-formed subpart, Aclida.UTF_8.Substitution) and the boundaries of that walk
--  (Aclida.OS_Ingress_Decoding). The Windows body (lot U3w) fills the snapshot from
--  the UTF-16 value and decodes it directly (one U+FFFD per unpaired surrogate, a
--  lone surrogate being 3 WTF-8 octets and 1 scalar); the same specification holds.
--
--  The package has two abstract states, both constituents of the public states of
--  Aclida.OS_State (Part_Of, SPARK RM 7.2.6(3); the public child names the OS inputs):
--
--    * OS_State (Part_Of Aclida.OS_State.Environment_State, External => Async_Writers):
--      the process environment, modelled as written by others. Read_Environment is
--      the only reader of it; every environment read is one call to Read_Environment.
--      Absent and present-empty variables are different (Present, empty raw octets
--      versus Absent).
--
--    * Argument_State (Part_Of Aclida.OS_State.Argument_State, External => Async_Readers,
--      Initializes): the command-line arguments. The number and the octets of the
--      arguments are stable for the whole execution: the POSIX body reads them through
--      Ada.Command_Line, and they are never modified. The Argument_* functions read only
--      this state, so their results are stable across calls. The environment remains
--      Async_Writers and is never part of Argument_State.

with Aclida.OS_Ingress_Value;
with Aclida.OS_State;
with Aclida.Results;
with Interfaces;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

private package Aclida.OS_Ingress
  with
    SPARK_Mode,
    Abstract_State =>
      ((OS_State with External => Async_Writers, Part_Of => Aclida.OS_State.Environment_State),
      (Argument_State with External => Async_Readers, Part_Of => Aclida.OS_State.Argument_State)),
    Initializes    => Argument_State
is

   --  The immutable snapshot of one environment lookup: whether the variable is set,
   --  and its raw octets (empty when absent or set to the empty string).
   subtype Environment_Value is Aclida.OS_Ingress_Value.Environment_Value;

   --  The native code of an OS failure of an environment read: the Win32 error code (GetLastError)
   --  that GetEnvironmentVariableW left. POSIX never fails.
   subtype OS_Error_Code is Interfaces.Unsigned_32;

   --  The outcome of one environment read: the snapshot, or the native code of the OS failure.
   package Environment_Results is new
     Aclida.Results (Success_Type => Environment_Value, Error_Type => OS_Error_Code);

   --  Reads the environment variable Name once and stores the outcome in Item: the snapshot (set,
   --  possibly empty, or absent), or an OS error carrying its native code. The POSIX body cannot
   --  fail and always gives a success. On success the snapshot is the only record of that read: the
   --  functions of Aclida.OS_Ingress_Value take it and never read the environment again.
   procedure Read_Environment (Name : String; Item : out Environment_Results.Result)
   with Global => (Input => OS_State), Always_Terminates;

   --  The visitor of Iterate_Environment: called once per environment entry, with the name of
   --  the variable and its snapshot (present, raw octets).
   type Environment_Visitor is access procedure (Name : String; Item : Environment_Value);

   --  Visits every variable of the process environment, one call of Visit per entry, in the
   --  order of the OS. An entry without a name (an entry that starts with the separator) is
   --  not visited, and the name of an entry ends at its first separator. Succeeded is False
   --  when the OS could not give the environment (the Windows block is null); an empty
   --  environment is a success with no call. The snapshots are the ones of Read_Environment:
   --  the caller never reads the environment again for an entry it was given.
   procedure Iterate_Environment (Visit : not null Environment_Visitor; Succeeded : out Boolean)
   with Global => (Input => OS_State), Always_Terminates;

   --  The number of arguments after the program name, the arguments of argv
   --  (argv (2) .. argv (argc)) numbered 1 .. Argument_Count.
   function Argument_Count return Natural
   with Global => (Input => Argument_State);

   --  The raw octets of argument Index (1 = the first argument after the
   --  program name), lower bound 1.
   function Argument_Raw (Index : Positive) return String
   with Global => (Input => Argument_State), Pre => Index <= Argument_Count, Post => Argument_Raw'Result'First = 1;

   --  The number of raw octets of argument Index.
   function Argument_Length (Index : Positive) return Natural
   with Global => (Input => Argument_State), Pre => Index <= Argument_Count;

   --  The well-formed text of argument Index, produced by the OS body (see the header).
   --  The caller has tested the raw length against the substitution input bound.
   function Argument_Text (Index : Positive) return Aclida.UTF_8.UTF_8_String
   with
     Global => (Input => Argument_State),
     Pre    => Index <= Argument_Count and then Argument_Length (Index) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   => Argument_Text'Result'First = 1 and then Argument_Text'Result'Length <= 3 * Argument_Length (Index);

   --  The number of scalars of the text of argument Index.
   function Argument_Scalar_Count (Index : Positive) return Natural
   with
     Global => (Input => Argument_State),
     Pre    => Index <= Argument_Count and then Argument_Length (Index) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   => Argument_Scalar_Count'Result <= Argument_Length (Index);

   --  B (Scalars): the raw octets consumed by the first Scalars scalars of the text
   --  of argument Index. B (0) is zero, and B (scalar count) is the raw length.
   function Argument_Octets_Before (Index : Positive; Scalars : Natural) return Natural
   with
     Global => (Input => Argument_State),
     Pre    =>
       Index <= Argument_Count
       and then Argument_Length (Index) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
       and then Scalars <= Argument_Scalar_Count (Index),
     Post   =>
       Argument_Octets_Before'Result <= Argument_Length (Index)
       and then (if Scalars = 0 then Argument_Octets_Before'Result = 0)
       and then (if Scalars = Argument_Scalar_Count (Index)
                 then Argument_Octets_Before'Result = Argument_Length (Index));

end Aclida.OS_Ingress;
