-------------------------------------------------------------------------------
--  Aclida.Containers - SPARK-Compatible Containers for Aclida
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Root package for Aclida's SPARK-compatible container types.
--
--  @description
--  This package provides access to formally verified container types from
--  SPARKlib (SPARK.Containers.Formal). These containers are designed for
--  use in SPARK code with full formal verification support.
--
--  Available child packages:
--    - Aclida.Containers.Integer_Vectors - Vectors of Integer values
--    - Aclida.Containers.String_Vectors - Vectors of Unbounded_String values
--
--  The underlying containers are bounded (fixed capacity) which enables
--  SPARK proof obligations to be discharged without heap analysis.

package Aclida.Containers
  with SPARK_Mode, Pure
is

   --  Maximum capacity for bounded containers
   --  This value balances memory usage with practical CLI needs
   Default_Capacity : constant := 1000;

end Aclida.Containers;
