-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Builtins - Built-in Shell Backend Instances
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Completion.Shells.Builtins
--
--  Purpose:
--    Exposes the four built-in shells (Bash, Zsh, Fish, PowerShell) as
--    ordinary Shell_Backend instances, so that `completion` listing,
--    detection, script generation and installation exercise the same open
--    contract as an application-registered backend (ADR-0038).
--
--  Responsibilities:
--    * Declare Backend (Kind), returning the library-level aliased instance
--      for one built-in Shell_Kind.
--    * The instances delegate every primitive to the unchanged built-in
--      catalog (Aclida.CLI.Completion.Shells) and install helpers
--      (Aclida.CLI.Completion.Install), so generated scripts, formatted
--      output, install paths, listings and detection results remain
--      byte-identical (llr_20_shell.41).
--
--  Design Notes:
--    The instances are immutable, framework-owned objects declared at library
--    level in the body, in the fixed order Bash, Zsh, Fish, PowerShell; no
--    process-global mutable state is introduced (ADR-0037 concerns mutable
--    state only, plan P10).
--
--    A built-in instance carries its Shell_Kind and resolves the canonical
--    name, aliases, version probes and install path through the catalog it
--    came from.  Detection_Priority is 1 for Zsh, 2 for Bash, 3 for Fish and
--    4 for PowerShell, preserving the catalog detection order.
--
--  Requirements Coverage:
--    - FUNC-SHELL-009: built-in backends as instances @relation(FUNC-SHELL-009)
--
--  Architecture:
--    - ADR-0038: Application-Registered Completion Shell Backends behind an
--      Abstract Interface and a Per-Root Registry
--    - ADR-0015: non-owning captured handles
--
--  External Effects: None (pure delegation to the catalog and install
--    helpers; script formatting may allocate)
--  Thread Safety: Thread-safe (immutable library-level instances)
--  SPARK Status: Non-SPARK (delegates to Non-SPARK script generation and
--    formatting)

with Aclida.CLI.Completion.Shells.Backend;

package Aclida.CLI.Completion.Shells.Builtins
  with SPARK_Mode => Off
is

   use Aclida.CLI.Completion.Shells.Backend;

   --  Return the built-in backend instance for Kind.
   --
   --  The returned access value designates a library-level immutable object
   --  and remains valid for the life of the program; the caller never owns
   --  it.  Instances exist for every Shell_Kind in the built-in catalog.
   --
   --  @param Kind The built-in shell kind.
   --  @return Non-owning access to the corresponding built-in backend.
   --  @relation(FUNC-SHELL-009)
   function Backend (Kind : Shell_Kind) return Shell_Backend_Access;

end Aclida.CLI.Completion.Shells.Builtins;
