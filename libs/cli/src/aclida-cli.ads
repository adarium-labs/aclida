-------------------------------------------------------------------------------
--  Aclida.CLI - Modern CLI Framework for Ada
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Root package for the Aclida CLI framework.
--
--  @description
--  Aclida provides a modern, type-safe CLI argument parsing framework for Ada.
--  It supports hierarchical commands, automatic help generation, and
--  SPARK-compatible core for formal verification.
--
--  Example usage:
--
--     with Aclida.CLI; use Aclida.CLI;
--
--     App : constant Command := Create ("myapp")
--        .Description ("My application")
--        .Add_Option (Long ("verbose").Short ('v').Flag)
--        .Handler (My_Handler'Access);
--
--     App.Execute;

package Aclida.CLI is

   pragma Pure;

   --  Framework version
   Version : constant String := "0.1.0-dev";

end Aclida.CLI;
