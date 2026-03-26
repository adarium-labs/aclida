-------------------------------------------------------------------------------
--  Advanced Parsing Types - Typed Option Definitions
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------
--
--  Package: Advanced_Parsing_Types
--
--  Purpose: Define constrained integer types for the advanced parsing
--  example, demonstrating typed option support with automatic range
--  validation.
--
--  Responsibilities:
--    * Define Port_Range subtype for --port option
--    * Instantiate typed integer package for port arguments
--
--  External Effects: None (pure modeling package)
--  Thread Safety: N/A
--  SPARK Status: Compatible
--
-------------------------------------------------------------------------------

with Aclida.CLI.Types.Constrained.Integers;

package Advanced_Parsing_Types is

   --  Valid TCP/UDP port range for the --port option
   type Port_Range is range 1 .. 65_535;

   --  Typed integer package for port options with automatic range validation
   package Port_Options is new
     Aclida.CLI.Types.Constrained.Integers (T => Port_Range);

end Advanced_Parsing_Types;
