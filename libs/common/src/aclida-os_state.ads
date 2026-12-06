-------------------------------------------------------------------------------
--  Aclida.OS_State - Abstract states of the process environment and arguments
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Public abstract states naming the operating-system inputs of the process:
--  the environment and the command-line arguments.
--
--  @description
--  This package declares two abstract states and no operation and no type.
--  Aclida.OS_Ingress, the private child that reads the operating system, attaches
--  its own states to them with Part_Of, so that the proof can name the OS inputs
--  from a public package (SPARK RM 7.2.6(3)).
--
--    * Environment_State (External => Async_Writers): the process environment.
--      It is modified by other threads and processes, so its value may change
--      between two reads.
--
--    * Argument_State (External => Async_Readers, Initializes): the command-line
--      arguments. They are stable for the whole execution and never modified.
--
--  The body is empty and SPARK_Mode Off: the states have no SPARK refinement and
--  nothing executes in them. The trust premise is the one of the OS seam
--  (Aclida.OS_Ingress): the runtime hands over the arguments before elaboration.

package Aclida.OS_State
  with
    SPARK_Mode,
    Abstract_State =>
      ((Environment_State with External => Async_Writers),
      (Argument_State with External => Async_Readers)),
    Initializes    => Argument_State,
    Elaborate_Body
is

end Aclida.OS_State;
