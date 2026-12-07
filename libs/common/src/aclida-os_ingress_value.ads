-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The immutable snapshot of one environment lookup (Aclida.OS_Ingress.Environment_Value)
--  and its pure functions: presence, raw length and octets, well-formed text, scalar
--  boundaries.
--
--  @description
--  Pure SPARK over the snapshot: no OS state is read (Global => null). The snapshot is
--  built once by Aclida.OS_Ingress.Read_Environment (through Of_Octets) and never changed,
--  so the proofs hold for the one read that produced it.
--
--  Text is Algorithm R of the raw octets (POSIX). The Windows body (lot U3w) builds the
--  snapshot from the UTF-16 value; these functions are unchanged.

with Ada.Strings.Unbounded;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

private package Aclida.OS_Ingress_Value
  with SPARK_Mode, Always_Terminates
is

   --  An environment lookup result: Present (set, empty or not) and its raw octets.
   type Environment_Value is private;

   --  True when the variable was set at the read (empty or not).
   function Is_Present (Item : Environment_Value) return Boolean
   with Global => null;

   --  The snapshot with the given presence and raw octets (Raw is empty when absent).
   function Of_Octets (Present : Boolean; Raw : String) return Environment_Value
   with Global => null;

   --  The raw octets of the snapshot, lower bound 1; empty when absent.
   function Raw (Item : Environment_Value) return String
   with Global => null, Post => Raw'Result'First = 1;

   --  The number of raw octets of the snapshot: the length of its raw octets.
   function Length (Item : Environment_Value) return Natural
   is (Raw (Item)'Length);

   --  The number of scalars of the well-formed text of the snapshot.
   function Scalar_Count (Item : Environment_Value) return Natural
   with
     Global => null,
     Pre    => Length (Item) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   => Scalar_Count'Result <= Length (Item);

   --  The well-formed text of the snapshot (Algorithm R). The caller has bounded the length.
   function Text (Item : Environment_Value) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Length (Item) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   => Text'Result'First = 1 and then Text'Result'Length <= 3 * Length (Item);

   --  B (Scalars): the raw octets consumed by the first Scalars scalars of the text.
   function Octets_Before (Item : Environment_Value; Scalars : Natural) return Natural
   with
     Global => null,
     Pre    => Length (Item) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
      Post   => Octets_Before'Result <= Length (Item) and then (if Scalars = 0 then Octets_Before'Result = 0);

private

   type Environment_Value is record
      Present : Boolean := False;
      Raw     : Ada.Strings.Unbounded.Unbounded_String;
   end record;

end Aclida.OS_Ingress_Value;
