-------------------------------------------------------------------------------
--  I18n_Extract - Generated .pot Skeleton for the Aclida Framework Messages
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: I18n_Extract
--
--  Purpose: Root package of the extractor: the model of one recognized
--  seam call site and of the catalog skeleton the run produces.
--
--  Responsibilities:
--    * Entry model: which Call_Sites consultation (Tr, Tr_Template,
--      Tr_Template_ST, Tr_Plural), the msgctxt / msgid / msgid_plural /
--      count of the call when statically extractable, the framework or
--      application classification, and the #: references.
--    * Result model: every entry of one run, plus the summary counts.

package I18n_Extract is

   --  Which Aclida.CLI.I18n.Call_Sites consultation the call reaches.
   type Consultation_Kind is (R_Tr, R_Tr_Template, R_Tr_Template_ST, R_Tr_Plural, R_None);

   --  How a string actual is certified static by the extractor.
   type Actual_Kind is (A_Static, A_Dynamic);

   --  Catalogue membership of one call site (FUNC-I18N-006): framework
   --  catalog entries (static literals) go into the emitted skeleton;
   --  application entries (IR-carried app-text pass-throughs and
   --  Aclida.Defaults.Config-derived templates) are listed as comments.
   type Catalogue is (C_Framework, C_Application);

   --  One recognized Call_Sites consultation.
   type Call_Site is record
      Consultation : Consultation_Kind;
      Membership   : Catalogue;
      File         : access String;
      Line         : Positive;
      Msgctxt_Kind : Actual_Kind;
      Msgctxt      : access String;
      Msgid_Kind   : Actual_Kind;
      Msgid        : access String;
      Plural_Kind  : Actual_Kind;
      Msgid_Plural : access String;
      Count_Kind   : Actual_Kind;
      Count        : Natural;
   end record;

   --  Every recognized call site of one run.
   type Call_Site_List is array (Positive range <>) of Call_Site;

   --  Summary of one run.
   type Run_Summary is record
      Total_Sites       : Natural;
      Framework_Entries : Natural;
      Application_Sites : Natural;
   end record;

end I18n_Extract;
