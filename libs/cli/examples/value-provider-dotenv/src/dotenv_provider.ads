-------------------------------------------------------------------------------
--  Dotenv_Provider - A Tiny .env Value_Provider (FUNC-SHELL-003)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package is the user-supplied side of the pluggable value-provider
--  contract.  It extends Aclida.CLI.Value_Providers.Value_Provider and
--  overrides the two dispatching primitives Name and Lookup.
--
--  The backend is a hand-rolled, dependency-free parser of the classic
--  `.env` format:
--
--      KEY=value        a single key/value assignment
--      # comment        a comment line (ignored)
--      <blank>          ignored
--
--  An argument's Long_Name is mapped to a KEY by upper-casing it and
--  replacing '-' with '_'  (e.g. "db-pass" -> "DB_PASS"), exactly mirroring
--  the environment-variable derivation convention.
--
--  The provider populates the Configuration_Provider slot (position 3) of the
--  precedence chain:  CLI > Environment > Configuration_Provider > Default.
--
--  @relation(FUNC-SHELL-003-A)
--
-------------------------------------------------------------------------------

with Aclida.UTF_8;
with Aclida.CLI.Value_Providers;

package Dotenv_Provider is

   package VP renames Aclida.CLI.Value_Providers;

   --  A concrete value provider over an in-memory `.env` document.
   --
   --  The whole document is held as a single UTF_8_String (Content); a real
   --  provider would instead wrap a file handle or a parsed map.  Because
   --  Value_Provider is limited, the instance is created in place (see the
   --  Make function below) and registered by reference.
   --
   --  The length discriminant is unknown here: Make is the only way to build an
   --  object, so every object holds a complete, valid document (no object has an
   --  uninitialised Content).
   type Dotenv_Provider (<>) is new VP.Value_Provider with private;

   --  Construct a provider over the given `.env` document text.
   --  @param Content The raw .env file contents (newline-separated lines).
   function Make (Content : Aclida.UTF_8.UTF_8_String) return Dotenv_Provider;

   --  Diagnostic name surfaced by the framework in provider-sourced errors.
   overriding
   function Name (Self : Dotenv_Provider) return Aclida.UTF_8.UTF_8_String;

   --  Resolve one argument keyed by its long name and declared command scope.
   --
   --  Behaviour:
   --    * Path with Length > 0          -> Make_Skipped  (root scope only)
   --    * KEY present, value well-formed -> Make_Found    (DB_PASS sensitive)
   --    * KEY absent                     -> Make_Absent
   --    * KEY present but line malformed -> Make_Failed   (String_Error)
   --
   --  Never raises across the package boundary (documented contract).
   --  @relation(FUNC-SHELL-003-A)
   overriding
   function Lookup
     (Self : Dotenv_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result;

private

   --  The document is a component constrained by the length discriminant: no access and no heap
   --  copy. The discriminant has no default: an object exists only through Make.
   type Dotenv_Provider (Content_Length : Natural) is new VP.Value_Provider with record
      Content : Aclida.UTF_8.UTF_8_String (1 .. Content_Length);
   end record;

end Dotenv_Provider;
