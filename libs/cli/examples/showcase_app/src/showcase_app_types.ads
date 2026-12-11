-------------------------------------------------------------------------------
--  Showcase App Types — All Constrained Type Families
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Instantiates ALL seven constrained type generics of Aclida.CLI.Types.Constrained:
--
--    Strings      —  Strings_Pkg              free-form strings + built-in
--                                              constraints (length, charset, prefix)
--    Integers     —  Port_Numbers              port number 1 .. 65_535
--    Floats       —  Timeout_Floats            timeout seconds 0.1 .. 3600.0
--    Fixed_Point  —  Ratio_Fixed_Points        completion ratio 0.00 .. 1.00 delta 0.01
--    Modular      —  Checksum_Modulars         32-bit checksum 0 .. 2**32 - 1
--    Enumerations —  Output_Format_Enums       text | json | yaml
--    Booleans     —  (re-exported via Aclida.CLI.Types.Constrained.Booleans —
--                     used by Showcase_App_Args for the standalone NO_COLOR env var)
--
--  Also declares two custom validators:
--    * Validate_Non_Privileged_Port  — instance validator on Port_Numbers
--    * Validate_No_Whitespace        — type-level validator on Strings_Pkg
--
-------------------------------------------------------------------------------

with Aclida.UTF_8;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Showcase_App_Types is

   pragma Elaborate_Body;

   ---------------------------------------------------------------------------
   --  User Type Definitions (the values the CLI will parse)
   ---------------------------------------------------------------------------

   --  Integers: server port range
   type Port_Number is range 1 .. 65_535;

   --  Floats: connect timeout in seconds
   type Timeout_Seconds is digits 6 range 0.1 .. 3_600.0;

   --  Fixed_Point: completion ratio (ordinary fixed-point — Constrained.Fixed_Point
   --  expects `type T is delta <>`).  Using a small that divides 1.0 exactly
   --  (delta = 1/128) so the upper bound 1.0 is representable without rounding.
   --  Without the size clause GNAT may drop the bound 1.0 (RM 3.5.9(13): a
   --  bound that is a power-of-two multiple of small can be excluded when it
   --  would need one more bit), so `--ratio 1.0` would be out of range.
   type Completion_Ratio is delta 1.0 / 128.0 range 0.0 .. 1.0 with Size => 16;

   --  Modular: 32-bit checksum (covers full unsigned 32-bit range)
   type Checksum_32 is mod 2**32;

   --  Enumerations: output rendering format
   type Output_Format is (Text, Json, Yaml);

   ---------------------------------------------------------------------------
   --  Typed Argument Package Instantiations
   ---------------------------------------------------------------------------

   package Port_Numbers is new Aclida.CLI.Types.Constrained.Integers (T => Port_Number);
   package Timeout_Floats is new Aclida.CLI.Types.Constrained.Floats (T => Timeout_Seconds);
   package Ratio_Fixed_Points is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Completion_Ratio);
   package Checksum_Modulars is new Aclida.CLI.Types.Constrained.Modular (T => Checksum_32);
   package Output_Format_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Output_Format);
   package Strings_Pkg is new Aclida.CLI.Types.Constrained.Strings;

   ---------------------------------------------------------------------------
   --  Custom Validators (FUNC-VAL-002)
   ---------------------------------------------------------------------------

   --  Instance validator on Port_Number: warn against privileged ports (<1024).
   function Validate_Non_Privileged_Port (Value : Port_Number) return Aclida.CLI.Types.Validation_Result;

   --  Type-level validator on String values: reject leading/trailing whitespace.
   function Validate_No_Whitespace (Value : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Types.Validation_Result;

end Showcase_App_Types;
