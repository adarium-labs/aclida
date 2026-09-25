-------------------------------------------------------------------------------
--  Aclida_Docgen_Markdown_Golden_Tests - Markdown golden tree (REQ-MKDN-002)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AUnit golden-suite for the full Markdown pipeline (REQ-MKDN-002).
--
--  @description
--  Read-Render-Byte-Compare over the SAME pinned PRODUCER dumps as the man
--  golden suite (REQ-MKDN-002's reuse rule; tech spec sections 10.1/10.2
--  group 8/10.3):
--
--      test-data/dumps/showcase_app.json      <- showcase_app __dump-registry
--      test-data/dumps/doc_producer_demo.json <- doc_producer_demo example
--      test-data/dumps/hello_world.json       <- hello_world example
--
--  each rendered Markdown page must byte-match
--  test-data/goldens/markdown/<producer>/<file>, and the rendered page SET
--  must correspond 1:1 to the golden directory contents.
--
--  ***************************************************************************
--  ***  FIXTURE STATUS (TDD phase): THESE TESTS ARE EXPECTED-RED.          ***
--  ***                                                                     ***
--  ***  The Markdown goldens are GENERATED ARTIFACTS produced by            ***
--  ***  scripts/regen_fixtures.sh (Phase 6) from REAL producers, and the   ***
--  ***  goldens/markdown/ tree does not exist yet.  Until that script has  ***
--  ***  run (and the goldens were reviewed and committed), every test here ***
--  ***  fails with a clear "fixture missing - run scripts/regen_fixtures   ***
--  ***  .sh" diagnostic.  That is the DESIGNED pre-Phase-6 state, not a    ***
--  ***  bug in the suite.                                                  ***
--  ***************************************************************************
--
--  Path resolution: the suite defaults to "../test-data" relative to the
--  process working directory (documented invocation: run ./bin/
--  aclida_docgen_tests from libs/docgen/tests) and honours the environment
--  variable ACLIDA_DOCGEN_TEST_DATA_DIR for other invocation styles.

with AUnit.Test_Suites;

package Aclida_Docgen_Markdown_Golden_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Markdown_Golden_Tests;
