-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Proof_Instances - Library-level instances
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Types.Constrained.Proof_Instances
--
--  Purpose:
--    Instantiates the four numeric constrained generics once each, at library
--    level, so that GNATprove analyses them.  A generic unit is not analysed
--    on its own; only its instances are (tools/prove.sh cli).  Without this
--    unit the numeric families are never proved.  The String and Enumeration
--    families are instantiated by Root_Command and Completion.Shells.
--
--  Design Notes:
--    * The formal types are fixed examples.  They only give the instances a
--      concrete shape; no client uses them.
--    * The instances are declared in a SPARK-On package with no body; the
--      generic bodies carry the proof obligations.  Validators are stored in
--      the Off validator store of each generic (ADR-0042 layer 8).
--
--  External Effects: None.
--  Thread Safety:    Pure declarations.
--  SPARK Status:     SPARK_Mode => On.
--
--  @see Aclida.CLI.Types.Constrained.Integers
--  @see Aclida.CLI.Types.Constrained.Floats
--  @see Aclida.CLI.Types.Constrained.Fixed_Point
--  @see Aclida.CLI.Types.Constrained.Modular
--  @relation(llr_9_val.33)

with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Modular;

package Aclida.CLI.Types.Constrained.Proof_Instances
  with SPARK_Mode => On
is

   type Proof_Integer is range -(2 ** 15) .. 2 ** 15 - 1;
   type Proof_Float is digits 6;
   type Proof_Fixed is delta 0.5 range -1000.0 .. 1000.0;
   type Proof_Modular is mod 2 ** 16;

   package Integer_Instance is new Aclida.CLI.Types.Constrained.Integers (T => Proof_Integer);

   package Float_Instance is new Aclida.CLI.Types.Constrained.Floats (T => Proof_Float);

   package Fixed_Instance is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Proof_Fixed);

   package Modular_Instance is new Aclida.CLI.Types.Constrained.Modular (T => Proof_Modular);

end Aclida.CLI.Types.Constrained.Proof_Instances;
