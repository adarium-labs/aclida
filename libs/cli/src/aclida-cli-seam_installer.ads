-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Which root installed the active translation seam (ADR-0044 § 1.3, § 1.4).
--
--  @description
--  Root_Command records the root whose Run or Generate_Help installed the seam, so that Destroy detaches the seam
--  only from its installer. The record is cleared by every installation made through the public
--  Aclida.CLI.I18n.Activate and Deactivate, so an application that installs its own seam takes it over: the root
--  that installed the previous one no longer owns it.
--
--  Private: only the bodies of Aclida.CLI.I18n and Aclida.CLI.Commands.Root_Command use it. The root is kept by
--  address, as the identity of a root is not reachable from the I18n package.
--
--  The installer is a variable of the package body, with no Abstract_State: a state abstraction of a private
--  child has to be a constituent of a state abstraction of its parent or of a public descendant of that parent
--  (SPARK RM 7.2.6), and Aclida.CLI is Pure, with no public state that this record belongs to. GNATprove
--  generates the Global contracts of the three subprograms from the body.

with System;

private package Aclida.CLI.Seam_Installer
  with SPARK_Mode
is

   use type System.Address;

   --  The address of the root that installed the active seam, or System.Null_Address when none did.
   --
   --  @return The installer, or System.Null_Address
   function Installer return System.Address;

   --  Records the root that has just installed the active seam.
   --
   --  @param Root_Address The address of the installing root
   procedure Set_Installer (Root_Address : System.Address)
   with Post => Installer = Root_Address;

   --  Forgets the installer: the active seam, if any, belongs to nobody.
   procedure Clear
   with Post => Installer = System.Null_Address;

end Aclida.CLI.Seam_Installer;
