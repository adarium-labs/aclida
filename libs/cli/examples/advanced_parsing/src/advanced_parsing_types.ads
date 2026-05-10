-------------------------------------------------------------------------------
--  Advanced Parsing Types - Typed Option and Argument Definitions
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Package: Advanced_Parsing_Types
--
--  Purpose: Define constrained types for the advanced parsing example,
--  demonstrating both typed options and typed positional arguments with
--  automatic validation.
--
--  Responsibilities:
--    * Define Port_Range subtype for --port option (typed integer option)
--    * Define Build_Target enum for <target> positional argument (typed enum arg)
--    * Instantiate typed packages for both
--
--  External Effects: None (pure modeling package)
--  Thread Safety: N/A
--  SPARK Status: Compatible
--
-------------------------------------------------------------------------------

with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Enumerations;

package Advanced_Parsing_Types is

   ---------------------------------------------------------------------------
   --  Typed Integer Option: Port
   ---------------------------------------------------------------------------

   --  Valid TCP/UDP port range for the --port option
   type Port_Range is range 1 .. 65_535;

   --  Typed integer package for port options with automatic range validation
   package Port_Options is new Aclida.CLI.Types.Constrained.Integers (T => Port_Range);

   ---------------------------------------------------------------------------
   --  Typed Enum Positional Argument: Build Target
   ---------------------------------------------------------------------------

   --  Build target for the <target> positional argument on deploy build.
   --  (Note: "Package" is a reserved word in Ada, hence "Archive" is used.)
   type Build_Target is (Application, Docker, Archive);

   --  Typed enumeration package for the build target positional argument.
   --  Provides automatic string-to-enum conversion and allowed-values help text.
   package Build_Target_Options is new Aclida.CLI.Types.Constrained.Enumerations (T => Build_Target);

end Advanced_Parsing_Types;
