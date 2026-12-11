-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Fixed_Point.Internal - Ingress-limit seam
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  FRAMEWORK-INTERNAL — NOT PART OF THE PUBLIC API.  Generic child unit of
--  Aclida.CLI.Types.Constrained.Fixed_Point: instantiate it from an instance
--  of the parent (`package X is new P (...); package Y is new X.Internal;`).
--  It re-exports the Limit-parameter Add_Value_From_String overloads that
--  live in the parent's private part, for the tests of the oversized-value
--  rejection.  Applications must not `with` it.
--
--  @summary
--  Internal seam: the ingress length limit as a parameter of the fixed-point
--  Add_Value_From_String overloads.
--
--  @description
--  Each body delegates to the parent's private seam, so the public Value-only
--  overloads and this seam share one implementation.
--
--  External Effects: None
--  Thread Safety: As the parent instance
--  SPARK Status: On; each seam carries the Pre of the parent seam it delegates to

with Aclida.Conversion;
with Aclida.UTF_8;
with String_Types; use String_Types;

generic
package Aclida.CLI.Types.Constrained.Fixed_Point.Internal with SPARK_Mode => On is

   --  Argument form: Limit is the longest accepted value, in octets.
   procedure Add_Value_From_String
     (Arg     : in out Fixed_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

   --  Option form.
   procedure Add_Value_From_String
     (Arg     : in out Fixed_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

   --  Environment-variable form.
   procedure Add_Value_From_String
     (Arg     : in out Fixed_Point_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

end Aclida.CLI.Types.Constrained.Fixed_Point.Internal;
