-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Arguments - Typed Shell Argument Factory
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Enumeration-constrained CLI argument factory for the shell selector.
--
--  @description
--  This child package instantiates the generic enumeration argument
--  machinery (Aclida.CLI.Types.Constrained.Enumerations) over the shell
--  catalog, so the `completion <shell>` positional (and any shell option an
--  application wants to add) goes through the standard typed pipeline
--  instead of hand-written string parsing:
--
--    - canonical representations mirror Kind_Name (bash, zsh, fish,
--      powershell) — synced at elaboration from the catalog;
--    - every value carries its catalog Kind_Description for the --help
--      allowed-values listing (FUNC-CE-002);
--    - catalog Kind_Aliases ("pwsh" for Powershell) parse via
--      Register_Catalog_Aliases on any entity of this instantiation;
--    - invalid values are rejected by the parser with the supported-shells
--      listing ("Invalid enumeration value ... Valid values are ...",
--      including a did-you-mean hint when close).
--
--  Registering a new shell in Aclida.CLI.Completion.Shells therefore flows
--  into typed parsing, help listing and error messages with no extra work
--  here (FUNC-SHELL-009).
--
--  The framework's own `completion <shell>` selection no longer uses this
--  instantiation: it goes through the registry-aware selector in
--  Aclida.CLI.Completion.Shells.Registry, which accepts application-registered
--  backends and their aliases (llr_20_shell.46).  Shell_Enums remains the
--  catalog-typed factory for applications that want a built-in Shell_Kind
--  argument or option.
--
--  Requirements Coverage:
--    - FUNC-SHELL-004: Built-in completion subcommand @relation(FUNC-SHELL-004)
--    - FUNC-SHELL-009: typed shell argument derives from the catalog
--      @relation(FUNC-SHELL-009)
--
--  External Effects: Elaboration syncs the instantiation's representations
--                    and per-value descriptions with the shell catalog.
--  Thread Safety: Thread-safe after elaboration and after
--                 Register_Catalog_Aliases.
--  SPARK Status: Non-SPARK (generic enumeration machinery)

with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.Containers.String_Vectors;

package Aclida.CLI.Completion.Shells.Arguments is

   --  Typed shell enumeration arguments: parsing, validation, aliases and
   --  help listing for the Shell_Kind catalog.
   --  @relation(FUNC-SHELL-009)
   package Shell_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Shell_Kind);

   --  Register the catalog aliases (FUNC-SHELL-009) on this instantiation
   --  ("pwsh" -> Powershell).  Alias storage is per instantiation and
   --  shared by every entity created from it, so one registration per
   --  program is enough and re-registering is a no-op.  Call it once, right
   --  after creating the first shell argument/option.
   --
   --  Capacity (A-U5e-29): each catalog alias is already registered for its
   --  shell, or unregistered; and either all of them are registered, or the
   --  table has room for the whole catalog (Alias_Count plus an over-estimate
   --  of the catalog aliases, the number of shells times the largest alias
   --  list of one shell, does not exceed Max_Aliases).
   --  @param Entity A shell argument/option created from Shell_Enums
   --     (kept for API documentation; alias storage is instance-wide)
   --  @relation(FUNC-SHELL-009)
   procedure Register_Catalog_Aliases (Entity : Shell_Enums.Argument_Access)
   with
     Pre =>
       (for all Kind in Shell_Kind =>
          (for all Position in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Kind_Aliases (Kind))) =>
             (Shell_Enums.Alias_Count (Aclida.Containers.String_Vectors.Element (Kind_Aliases (Kind), Position)) = 0
              or else Shell_Enums.Is_Alias_Compatible
                        (Aclida.Containers.String_Vectors.Element (Kind_Aliases (Kind), Position), Kind))))
       and then ((for all Kind in Shell_Kind =>
                    (for all Position in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Kind_Aliases (Kind))) =>
                       Shell_Enums.Is_Alias_Compatible
                         (Aclida.Containers.String_Vectors.Element (Kind_Aliases (Kind), Position), Kind)))
                 or else (for all Kind in Shell_Kind =>
                            Shell_Enums.Alias_Count
                            + (Shell_Kind'Pos (Shell_Kind'Last) + 1)
                              * Natural (Aclida.Containers.String_Vectors.Length (Kind_Aliases (Kind)))
                            <= Shell_Enums.Max_Aliases));

end Aclida.CLI.Completion.Shells.Arguments;
