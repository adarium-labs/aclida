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
--  The raw octets are stored in a SPARKlib formal vector of octets (no Unbounded_String):
--  the snapshot is a plain SPARK value whose length is its element count.
--
--  A snapshot has a provenance, fixed by its constructor. Of_Octets (POSIX) keeps octets of any
--  kind: the text is Algorithm R of the raw octets. Of_UTF_16 (Windows) keeps the UTF-16 code
--  units of the value: the text is the direct decoding of the units (one U+FFFD per unpaired
--  surrogate, a lone surrogate being 3 raw octets and 1 scalar), never Algorithm R of the
--  octets (which gives three U+FFFD for the same three octets ED A0 80), and the raw octets
--  are the WTF-8 form of the units (Aclida.UTF_8.WTF_8.From_UTF_16). The provenance is never
--  deduced from the content. The WTF-8 form of the units has exactly the raw length of the
--  walk of the units (Aclida.UTF_16_Walk_Provenance), so the boundaries stay inside the value.

with Aclida.OS_Ingress_Octets;
with Aclida.OS_Ingress_Units;
with Aclida.OS_Ingress_Wire;
with Aclida.UTF_16_Walk;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

private package Aclida.OS_Ingress_Value
  with SPARK_Mode, Always_Terminates
is
   --  The postconditions and the invariant are proved, not evaluated: the octets are compared one
   --  by one and the invariant walks the whole value.
   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore, Type_Invariant => Ignore);

   --  An environment lookup result: Present (set, empty or not) and its raw octets.
   type Environment_Value is private;

   --  True when the variable was set at the read (empty or not).
   function Is_Present (Item : Environment_Value) return Boolean
   with Global => null;

   --  True when the snapshot keeps the WTF-8 form of a UTF-16 value (built by Of_WTF_8).
   function Is_WTF_8_Origin (Item : Environment_Value) return Boolean
   with Global => null;

   --  The number of raw octets of the snapshot: the length of its raw octets.
   function Length (Item : Environment_Value) return Natural
   with Global => null;

   --  The raw octets of the snapshot, lower bound 1; empty when absent.
   function Raw (Item : Environment_Value) return String
   with Global => null, Post => Raw'Result'First = 1 and then Raw'Result'Length = Length (Item);

   --  The snapshot with the given presence and raw octets (Raw is empty when absent).
   --  The caller bounds the number of octets by the substitution input bound: the OS
   --  limits every value (boundary B-OS-4), and the copy is not a guard.
   function Of_Octets (Present : Boolean; Raw : String) return Environment_Value
   with
     Global => null,
     Pre    => Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   =>
       Length (Of_Octets'Result) = Raw'Length
       and then Is_Present (Of_Octets'Result) = Present
       and then not Is_WTF_8_Origin (Of_Octets'Result);

   --  The snapshot with the given presence and the UTF-16 code units of a Windows value: it keeps that
   --  provenance, so that its text and boundaries are those of the units, and its raw octets are their
   --  WTF-8 form. The caller bounds the number of units by the OS limit (boundary B-OS-4).
   function Of_UTF_16 (Present : Boolean; Units : Wide_String) return Environment_Value
   with
     Global => null,
     Pre    => Units'Length <= Aclida.UTF_16_Walk.MAX_UNITS,
     Post   => Is_Present (Of_UTF_16'Result) = Present and then Is_WTF_8_Origin (Of_UTF_16'Result);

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

   --  Where the value comes from: any octets (POSIX), or the UTF-16 code units of Windows.
   type Origin_Kind is (Octets_Origin, WTF_8_Origin);

   --  The invariant of a snapshot: its units are within the bound of the walk. A POSIX snapshot has no
   --  unit (Of_Octets leaves them empty), so the bound holds for both origins without a case split.
   function Is_Sound (Units : Aclida.OS_Ingress_Units.Unit_Vector) return Boolean
   is (Aclida.OS_Ingress_Units.Count (Units) <= Aclida.UTF_16_Walk.MAX_UNITS);

   --  A POSIX snapshot holds its octets; a Windows snapshot holds its code units (the octets are their
   --  WTF-8 form, computed from the same vector).
   type Environment_Value is record
      Present : Boolean := False;
      Origin  : Origin_Kind := Octets_Origin;
      Octets  : Aclida.OS_Ingress_Octets.Octet_Vector;
      Units   : Aclida.OS_Ingress_Units.Unit_Vector := Aclida.OS_Ingress_Units.Empty;
   end record
   with Type_Invariant => Is_Sound (Environment_Value.Units);

   function Is_WTF_8_Origin (Item : Environment_Value) return Boolean
   is (Item.Origin = WTF_8_Origin);

   function Is_Present (Item : Environment_Value) return Boolean
   is (Item.Present);

   function Length (Item : Environment_Value) return Natural
   is (if Item.Origin = WTF_8_Origin
       then Aclida.OS_Ingress_Wire.Length (Item.Units)
       else Aclida.OS_Ingress_Octets.Count (Item.Octets));

end Aclida.OS_Ingress_Value;
