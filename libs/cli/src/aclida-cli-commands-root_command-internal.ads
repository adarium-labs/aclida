-------------------------------------------------------------------------------
--  Aclida.CLI.Commands.Root_Command.Internal - Non-copying registry snapshot
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  FRAMEWORK-INTERNAL — NOT PART OF THE PUBLIC API.  This child unit is
--  visible outside Aclida.CLI.Commands.Root_Command because a private child
--  would be invisible to Aclida.CLI.Help.Builder, which needs it.  It may
--  change or disappear in any release without notice, and applications must
--  not `with` it; the supported surface is Aclida.CLI.Commands.Root_Command.
--  The deliberately public seam is recorded in docs/known-issues.md (KI-037).
--
--  @summary
--  Internal seam: copy the root's command registry out without a stack
--  temporary.
--
--  @description
--  Not user API.  A child unit of Aclida.CLI.Commands.Root_Command, so it is
--  the only place outside that package which may read the private `Registry`
--  component.
--
--  The public `Root_Command.Get_Registry` returns a `Command_Registry` by
--  value.  A registry is a bounded vector of `Max_Commands` commands and is
--  about 9 MB once `String_Type` is a controlled wide/VSS string, so under
--  GNAT 15.1.2 every call materialises a ~9 MB temporary in the caller's
--  frame — the KI-037 overflow on the production `--help` path.  The
--  copy-out profile below writes the registry straight into the caller's
--  object instead, which is what a heap-resident builder snapshot needs.
--
--  `Get_Registry` keeps its value-returning profile: it is public API and
--  callers may use it wherever a copy is acceptable (they need a large stack
--  under vss).  This unit does not replace it.
--
--  External Effects: None
--  Thread Safety: Read-only on the root; the caller owns the destination
--  SPARK Status: Not applicable (SPARK_Mode => Off)

with Aclida.CLI.Command;

package Aclida.CLI.Commands.Root_Command.Internal
  with SPARK_Mode => Off
is

   --  Copy Root's command registry into Registry.
   --
   --  @param Root     The root command whose registry is read
   --  @param Registry Destination, typically a heap-resident record component
   procedure Copy_Registry (Root : Root_Command_Access; Registry : out Aclida.CLI.Command.Command_Registry);

end Aclida.CLI.Commands.Root_Command.Internal;
