-------------------------------------------------------------------------------
--  Dotenv_App - Library-Level Handles, Provider, and Handler
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Per the captured-handle pattern (ADR-0015) the option handles, the value
--  provider, and the inline `.env` document are all declared at LIBRARY level
--  here.  Library-level accessibility is required: the framework stores the
--  captured handles and a non-owning reference to the provider, so locals in
--  the main procedure would fail the runtime accessibility check.
--
--  The handler reads each option's value and resolved Value_Source directly
--  through the captured handles -- no Execution_Context name/index lookups.
--
--  @relation(FUNC-SHELL-003-A) @relation(FUNC-SHELL-003-B)
--  @relation(FUNC-SHELL-003-C) @relation(FUNC-SHELL-003-E)
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Value_Providers;
with Aclida.UTF_8;

with Dotenv_Provider;

package Dotenv_App is

   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;
   package VP renames Aclida.CLI.Value_Providers;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   ---------------------------------------------------------------------------
   --  Captured option handles (library-level constants).
   ---------------------------------------------------------------------------

   Host_Opt : constant Args.Argument_Access :=
     Strings.Create_Option (Long_Name => "host", Description => "Database host");

   Port_Opt : constant Args.Argument_Access :=
     Strings.Create_Option (Long_Name => "port", Description => "Database port");

   --  Sensitive at the CLI level: a command-line --db-pass is redacted in
   --  help/errors.  Independently, the .env provider flags the DB_PASS Found
   --  value Sensitive => True; the framework now propagates that flag to the
   --  bound argument too (llr_20_shell.14), so a provider-sourced value is
   --  redacted even if the application had not declared the option sensitive.
   --  @relation(FUNC-SHELL-003-E)
   Db_Pass_Opt : constant Args.Argument_Access :=
     Strings.Create_Option (Long_Name => "db-pass", Description => "Database password (sensitive)", Sensitive => True);

   ---------------------------------------------------------------------------
   --  Inline sample `.env` document and the provider over it.
   --  Mirrors the bundled sample.env so the example is self-contained.
   ---------------------------------------------------------------------------

   Sample_Env : constant Aclida.UTF_8.UTF_8_String :=
     ("# Aclida dotenv value-provider sample"
      & ASCII.LF
      & "HOST=localhost"
      & ASCII.LF
      & "PORT=8080"
      & ASCII.LF
      & "# the password below is flagged Sensitive by the provider"
      & ASCII.LF
      & "DB_PASS=hunter2"
      & ASCII.LF);

   --  Library-level aliased provider; the framework keeps a non-owning
   --  reference to it via Provider_Ref below.
   --  The discriminant is unknown outside the provider package: Make yields the constrained value, so
   --  the object takes its size from Make and carries no discriminant constraint.
   Provider : aliased Dotenv_Provider.Dotenv_Provider := Dotenv_Provider.Make (Sample_Env);

   --  Class-wide reference passed to Register_Value_Provider.
   --  @relation(FUNC-SHELL-003-B)
   Provider_Ref : constant VP.Value_Provider_Access := Provider'Access;

   ---------------------------------------------------------------------------
   --  Handler: print each resolved value and the source it came from.
   ---------------------------------------------------------------------------

   procedure Handle_Show (Context : in out Ctx.Execution_Context);

end Dotenv_App;
