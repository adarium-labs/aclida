-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained - Constrained Scalar Type Abstractions
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Parent package for constrained scalar type handling in CLI arguments.
--
--  @description
--  This package provides the common infrastructure for scalar types with
--  constraints (ranges, bounds). Child packages implement specific type
--  categories:
--
--  - Integers: Types defined with `type T is range Lo .. Hi`
--  - Floats: Types defined with `type T is digits D` (Phase 4)
--  - Fixed: Types defined with `type T is delta D` (Phase 4)
--  - Modular: Types defined with `type T is mod M` (Phase 4)
--
--  All constrained types share:
--  - Automatic range validation based on type constraints
--  - Custom validator support via access-to-function pattern
--  - Value storage using SPARK-compatible bounded vectors
--  - Parsing results using Aclida.Results pattern

package Aclida.CLI.Types.Constrained with SPARK_Mode is

   --  This package is a namespace for constrained type children.
   --  See child packages for type-specific implementations.

end Aclida.CLI.Types.Constrained;
