-------------------------------------------------------------------------------
--  Aclida_Docgen_Golden_Tests - Golden tree tests (REQ-MAN-006)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AUnit golden-suite for the aclida-doc full pipeline (REQ-MAN-006).
--
--  @description
--  Read-Render-Byte-Compare over pinned PRODUCER dumps (REQ-MAN-006's
--  real-producer rule; tech spec §10.1/§10.2 group 5/§10.3):
--
--      test-data/dumps/showcase_app.json      <- showcase_app __dump-registry
--      test-data/dumps/doc_producer_demo.json <- doc_producer_demo example
--      test-data/dumps/hello_world.json       <- hello_world example
--
--  each rendered page must byte-match test-data/goldens/man/<producer>/<file>,
--  and the rendered page SET must correspond 1:1 to the golden directory
--  contents.  (The per-format golden trees are ADR-0025 rule 4; the Markdown
--  twin lives in Aclida_Docgen_Markdown_Golden_Tests.)
--
--  ***************************************************************************
--  ***  FIXTURE STATUS (TDD phase): THESE TESTS ARE EXPECTED-RED.          ***
--  ***                                                                     ***
--  ***  The pinned dumps and goldens are GENERATED ARTIFACTS produced by   ***
--  ***  scripts/regen_fixtures.sh (Phase 6) from REAL producers:           ***
--  ***                                                                     ***
--  ***      libs/cli/examples/showcase_app  __dump-registry                ***
--  ***      libs/cli/examples/doc_producer_demo __dump-registry            ***
--  ***      libs/cli/examples/hello_world   __dump-registry                ***
--  ***                                                                     ***
--  ***  Until that script has run (and the goldens were reviewed and       ***
--  ***  committed), the fixture files do not exist and every test here     ***
--  ***  fails with a clear "fixture missing - run scripts/regen_fixtures   ***
--  ***  .sh" diagnostic.  That is the DESIGNED pre-Phase-6 state, not a    ***
--  ***  bug in the suite.  Identifier naming is Test_Golden_*.             ***
--  ***************************************************************************
--
--  Layout/determinism contract of the fixtures:
--    - renders use Tool_Options defaults with the PINNED Resolved_Date
--      "2026-09-24" (same date scripts/regen_fixtures.sh passes as --date,
--      so test bytes == regen bytes);
--    - one golden SET for all four anystrings backends is NOT applicable
--      here (single-backend tool crate) but the output is
--      backend-independent BY CONSTRUCTION anyway (REQ-MAN-004);
--    - regenerating goldens is always an explicit, reviewed act
--      (--force in regen_fixtures.sh; REG-MAN-006 no-auto-overwrite).
--
--  Path resolution: the suite defaults to "../test-data" relative to the
--  process working directory (documented invocation: run ./bin/
--  aclida_docgen_tests from libs/docgen/tests) and honours the environment
--  variable ACLIDA_DOCGEN_TEST_DATA_DIR for other invocation styles.

with AUnit.Test_Suites;

package Aclida_Docgen_Golden_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Golden_Tests;
