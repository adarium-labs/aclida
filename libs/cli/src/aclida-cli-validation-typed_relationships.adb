-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Typed_Relationships - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-003)

with Aclida.CLI.Validation.Concrete_Conditions;

package body Aclida.CLI.Validation.Typed_Relationships is

   package Conditions renames Aclida.CLI.Validation.Concrete_Conditions;
   use Aclida.CLI.Validation.Typed_Rules;

   ---------------------------------------------------------------------------
   --  Group Patterns
   ---------------------------------------------------------------------------

   function Mutually_Exclusive (Args : Argument_Access_Array) return Typed_Rule is
      --  Mutually exclusive: fail when any pair of the arguments is present:
      --  (A and B) or (A and C) or (B and C) ... -> Fail.  Fewer than two
      --  arguments can never clash: the condition is Never.
      Cond : Conditions.Condition_Interface_Ref := Conditions.Never;
      Any  : Boolean := False;
   begin
      for I in Args'Range loop
         for J in I + 1 .. Args'Last loop
            declare
               Pair : constant Conditions.Condition_Interface_Ref :=
                 Conditions.Make_And_Condition (Conditions.Present (Args (I)), Conditions.Present (Args (J)));
            begin
               Cond := (if Any then Conditions.Make_Or_Condition (Cond, Pair) else Pair);
               Any := True;
            end;
         end loop;
      end loop;

      return With_Origin (Rule (Cond => Cond, Eff => Effects.Fail), Origin_Mutually_Exclusive, Args);
   end Mutually_Exclusive;

   function At_Least_One (Args : Argument_Access_Array) return Typed_Rule is
      --  At least one required: Always -> Must_Have_One (Args)
   begin
      return
        With_Origin (Rule (Cond => Conditions.Always, Eff => Effects.Must_Have_One (Args)), Origin_At_Least_One, Args);
   end At_Least_One;

   function Exactly_One (Args : Argument_Access_Array) return Typed_Rule is
      --  Exactly one: Always -> Must_Have_Exactly_One (Args).  The effect
      --  fails with the Must_Have_One message when none is present and with
      --  "only one of ..." when more than one is.
   begin
      return
        With_Origin
          (Rule (Cond => Conditions.Always, Eff => Effects.Must_Have_Exactly_One (Args)), Origin_Exactly_One, Args);
   end Exactly_One;

   function Co_Occurring (Args : Argument_Access_Array) return Typed_Rule is
      --  If any one is present, all must be present:
      --  Present (A1) or Present (A2) or ... -> Must_Have (All).  An empty
      --  list never applies.
      Any_Present : Conditions.Condition_Interface_Ref := Conditions.Never;
   begin
      for I in Args'Range loop
         Any_Present :=
           (if I = Args'First
            then Conditions.Present (Args (I))
            else Conditions.Make_Or_Condition (Any_Present, Conditions.Present (Args (I))));
      end loop;

      return With_Origin (Rule (Cond => Any_Present, Eff => Effects.Must_Have (Args)), Origin_Co_Occurring, Args);
   end Co_Occurring;

   ---------------------------------------------------------------------------
   --  Binary Dependencies
   ---------------------------------------------------------------------------

   function Requires (Source : Argument_Access; Target : Argument_Access) return Typed_Rule is
      --  If source is present, target must be present
      Target_Array : constant Argument_Access_Array := [Target];
   begin
      return
        With_Origin
          (Rule (Cond => Conditions.Present (Source), Eff => Effects.Must_Have (Target_Array)),
           Origin_Requires,
           [Source, Target]);
   end Requires;

   function Requires (Source : Argument_Access; Targets : Argument_Access_Array) return Typed_Rule is
      --  If source is present, all targets must be present
      use type Argument_Access_Array;
   begin
      return
        With_Origin
          (Rule (Cond => Conditions.Present (Source), Eff => Effects.Must_Have (Targets)),
           Origin_Requires,
           Source & Targets);
   end Requires;

   function Conflicts (Arg1 : Argument_Access; Arg2 : Argument_Access) return Typed_Rule is
      --  If both are present, it's a violation
      Cond : constant Conditions.Condition_Interface_Ref :=
        Conditions.Make_And_Condition (Conditions.Present (Arg1), Conditions.Present (Arg2));
   begin
      return With_Origin (Rule (Cond => Cond, Eff => Effects.Fail), Origin_Conflicts, [Arg1, Arg2]);
   end Conflicts;

   ---------------------------------------------------------------------------
   --  Implies (pivot-format alias of the single-target Requires rule)
   ---------------------------------------------------------------------------

   function Implies (Source : Argument_Access; Target : Argument_Access) return Typed_Rule is
      --  Source present implies target must be present.
      --  Same engine rule as Requires (Source, Target); the dedicated name
      --  mirrors the "implies" constraint kind of the OpenCLI pivot proposal.
      Target_Array : constant Argument_Access_Array := [Target];
   begin
      return
        With_Origin
          (Rule (Cond => Conditions.Present (Source), Eff => Effects.Must_Have (Target_Array)),
           Origin_Implies,
           [Source, Target]);
   end Implies;

end Aclida.CLI.Validation.Typed_Relationships;
