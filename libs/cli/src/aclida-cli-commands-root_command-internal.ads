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
--  This is the kept private copy-out seam (T3-10, ADR-0043 D4): the only
--  internal path to a copy of the root's registry.  The public
--  `Root_Command.Get_Registry`, which returned a `Command_Registry` by value
--  (about 9 MB under vss, the KI-037 overflow), was removed in ADR-0043 D5
--  (lot L5).  Applications read the registry through `Has_Root`,
--  `Command_Count` and `Get_Command`, which never copy it.
--
--  The copy-out profile below writes the registry straight into the caller's
--  object instead of a stack temporary, which is what a heap-resident builder
--  snapshot needs.  Only `Aclida.CLI.Help.Builder` calls it.
--
--  External Effects: None
--  Thread Safety: Read-only on the root; the caller owns the destination
--  SPARK Status: Not applicable (SPARK_Mode => Off)

with Aclida.CLI.Command;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Native_Vectors;
with Aclida.Terminal;

package Aclida.CLI.Commands.Root_Command.Internal
  with SPARK_Mode => Off
is

   --  Copy Root's command registry into Registry.
   --
   --  @param Root     The root command whose registry is read
   --  @param Registry Destination, typically a heap-resident record component
   procedure Copy_Registry (Root : Root_Command_Access; Registry : out Aclida.CLI.Command.Command_Registry);

   --  The injected-sink Run with the ingress length limit as a parameter, for the
   --  tests of the oversized-argument rejection: the public overloads pass
   --  Aclida.CLI.Ingress.Argv_Limit, a test passes a small limit, so the real
   --  rejection is driven end to end with a few octets.
   --
   --  @param Root_Cmd The root command
   --  @param Argv     User tokens, as native octets
   --  @param Limit    The longest accepted element, in octets
   --  @param Stdout   Sink receiving the standard-output channel
   --  @param Stderr   Sink receiving the standard-error channel
   --  @return Exit code
   function Run_With_Limit
     (Root_Cmd : Root_Command_Access;
      Argv     : Aclida.CLI.Native_Vectors.Vector;
      Limit    : Natural;
      Stdout   : aliased in out Aclida.Terminal.Terminal;
      Stderr   : aliased in out Aclida.Terminal.Terminal) return Exit_Code;

   --  The usage diagnostic of an oversized environment value binding (Q-U3-3, answer A3): an
   --  error with code "invalid-env-value" and the untranslated ingress line
   --  Aclida.CLI.Ingress.Oversized_Message, once per binding. It carries no explicit exit
   --  code, so the root maps it to the usage exit code (Exit_Usage_Error).
   function Oversized_Env_Diagnostic return Aclida.CLI.Diagnostics.Diagnostic;

end Aclida.CLI.Commands.Root_Command.Internal;
