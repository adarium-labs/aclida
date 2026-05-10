-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained - Constrained Scalar Type Abstractions
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Parent package for constrained scalar type handling in CLI arguments.
--
--  @description
--  This package provides the common infrastructure for scalar types with
--  constraints (ranges, bounds). Child packages include:
--
--    - Integers: Types defined with `type T is range Lo .. Hi`
--    - Floats: Types defined with `type T is digits D`
--    - Fixed_Point: Types defined with `type T is delta D`
--    - Modular: Types defined with `type T is mod M`
--    - Enumerations: Enumeration types
--
--  All constrained types share:
--  - Polymorphic Argument_Access return type for uniform handling
--  - Automatic constraint validation based on type bounds
--  - Custom validator support via argument-level validators
--  - Parsing results using Aclida.Results pattern
--  - Integration with automatic help generation

with Aclida.CLI.Arguments;

package Aclida.CLI.Types.Constrained is

   ---------------------------------------------------------------------------
   --  Re-exports from Arguments for convenience
   ---------------------------------------------------------------------------

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;
   subtype Flag_Access is Aclida.CLI.Arguments.Flag_Access;

end Aclida.CLI.Types.Constrained;
