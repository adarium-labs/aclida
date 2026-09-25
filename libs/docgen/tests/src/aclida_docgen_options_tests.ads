-------------------------------------------------------------------------------
--  Aclida_Docgen_Options_Tests - Unit Tests for Aclida_Docgen.Options
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AUnit suite for the tool CLI surface (Aclida_Docgen.Options, tech spec
--  section 4.7).
--
--  @description
--  Full flag surface per the tool usage contract, tech spec §10.2 group 5:
--  - defaults: --output-dir required, format man, section 1, separator "-",
--    stdin input, no suppressions, resolved date well-formed after success;
--  - validation errors are usage errors (Kind K_Usage -> exit 1):
--    unknown flags/positionals, missing --output-dir, --section 0/10,
--    bad separators, malformed --date, bad --see-also forms, mandatory
--    --no-section names, invalid SOURCE_DATE_EPOCH;
--  - --format (REQ-MKDN-006): default man; --format markdown selects the
--    Markdown renderer; an unknown value is a usage error; the man-only
--    flags (--section, --title/--source/--manual, --see-also, --no-section)
--    are rejected under --format markdown; --date and --separator stay
--    shared (--date accepted as a Markdown no-op);
--  - --see-also: name(sect) and bare-name forms, repeatable, deduped by
--    name+section at parse time, section binds to the FINAL --section;
--  - --no-section: repeatable and comma-separated, mandatory sections
--    rejected at parse time;
--  - --help always wins (exit-0 usage path) and Usage_Text is non-empty;
--  - SOURCE_DATE_EPOCH (passed as the policy INPUT, seconds -> UTC date;
--    the environment read belongs to main, never to Parse);
--  - the Is_Well_Formed_Separator / Is_Well_Formed_Date predicates as
--    unit-test seams.

with AUnit.Test_Suites;

package Aclida_Docgen_Options_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Options_Tests;
