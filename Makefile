# Aclida — the verification spine (requirements, traceability, report) and the
# day-to-day build/test entry points, on top of Alire and the engines vendored
# under engine/ (GNAT Foundry: Intersection, see NOTICE.md).
#
# GNU make 4+ is required. macOS ships /usr/bin/make 3.81 (2006): install GNU
# make (`brew install make`) and run `gmake`, or alias make=gmake.
SHELL := bash
.SHELLFLAGS := -eu -o pipefail -c
.ONESHELL:

MAKE_MAJOR := $(firstword $(subst ., ,$(MAKE_VERSION)))
ifeq ($(MAKE_MAJOR),3)
$(error GNU make 4+ required (found $(MAKE_VERSION)); on macOS: brew install make, then run gmake)
endif

.DEFAULT_GOAL := help

HOST_OS := $(shell uname -s)
ifeq ($(HOST_OS),Darwin)
# GNAT's gcc derives -mmacosx-version-min from the kernel (18.0 on macOS 27),
# which clang rejects; pin the deployment target instead.
export MACOSX_DEPLOYMENT_TARGET ?= 26.0
endif
# Dependency projects (libgpr2's gpr2_shared.gpr) read a stray OS variable as a
# Windows_NT/UNIX scenario and reject other values.
unexport OS

ALR := alr -n
UV  := uv
# `alr install` and deno's installer put their binaries outside the PATH of
# non-login shells (~/.alire/bin, ~/.deno/bin); resolve them like GNATCOV does.
GNATFORMAT ?= $(or $(shell command -v gnatformat 2>/dev/null),$(HOME)/.alire/bin/gnatformat)
DENO       ?= $(or $(shell command -v deno 2>/dev/null),$(HOME)/.deno/bin/deno)

# The per-crate toolchain policies (tools/toolchain.expected).
# `gmake check-toolchain-libs` / `check-toolchain-tracer` (prerequisites of
# `build` and the tracer targets) check what each crate RESOLVES against its
# policy; `gmake doctor` also prints the machine-global selection as
# information only. The file records the evidence.
TOOLCHAIN_EXPECTED := $(CURDIR)/tools/toolchain.expected

# --- Engines ----------------------------------------------------------------
REQS_ENGINE   := $(CURDIR)/engine/requirements
REPORT_ENGINE := $(CURDIR)/engine/report
TRACER_DIR    := $(CURDIR)/engine/ada_tracer
TRACER        := $(TRACER_DIR)/bin/ada_tracer
# `uv run --project` keeps the caller's working directory, and `reqs` /
# `vreport` take absolute paths, so both invite the root. The engine DEV
# tools must not inherit it: pytest's `testpaths`, ruff's file discovery and
# mypy's `files` are all relative to the cwd, so from the repo root they
# collect the *other* engine's tests (under the wrong venv) and lint every
# Python file in the tree. `--directory` runs them where their pyproject is.
UVR  := $(UV) run --project "$(REQS_ENGINE)" --locked
UVRP := $(UV) run --project "$(REPORT_ENGINE)" --locked
DEVR  := $(UVR) --directory "$(REQS_ENGINE)"
DEVP  := $(UVRP) --directory "$(REPORT_ENGINE)"

# --- Requirements -----------------------------------------------------------
REQS_DIR     := $(CURDIR)/requirements
TRACE_CHAIN  := $(REQS_DIR)/trace_chain.yaml
# Traced corpus plus the audited backlog (validated, not traced; requirements/README.md).
CORPUS_DIRS  := $(REQS_DIR)/hlr $(REQS_DIR)/llr $(REQS_DIR)/backlog/hlr $(REQS_DIR)/backlog/llr
# Layers `validate-reqs` traces: the ones that need no Ada toolchain.
TRACE_LAYERS := CONOPS,HLR,LLR
MIGRATION_MAP := $(CURDIR)/docs/requirements-migration-map.md

# --- Inventories and reports ------------------------------------------------
INVENTORY_DIR  := $(CURDIR)/obj/analysis
# Per-crate tracer runs land here and are merged into the two documents the
# chain reads; kept apart so a merge never folds a previous merge back in.
CRATE_INVENTORIES := $(INVENTORY_DIR)/crates
CODE_INVENTORY := $(INVENTORY_DIR)/code_inventory.json
TEST_INVENTORY := $(INVENTORY_DIR)/test_inventory.json
REPORTS      := $(CURDIR)/reports
TRACE_REPORT := $(REPORTS)/trace/trace_report.json
REQS_DOC     := $(REPORTS)/requirements
REPORT_OUT   := $(REPORTS)/report

# --- Crates -----------------------------------------------------------------
# Every library is loaded from its tests crate, so the generated Alire config
# of the library keeps the profile the tests build it with (CLAUDE.md: a root
# `alr build` in libs/cli flips the profile and recompiles the library).
# <tests crate>:<library project, relative to the tests crate>:<project name>
CODE_CRATES := \
  libs/cli/tests:../aclida_cli.gpr:aclida_cli \
  libs/docgen/tests:../aclida_docgen.gpr:aclida_docgen \
  libs/style/tests:../aclida_style.gpr:aclida_style \
  libs/reflow/tests:../aclida_reflow.gpr:aclida_reflow \
  libs/common/tests:../aclida_common.gpr:aclida_common \
  libs/aclida_terminal/tests:../aclida_terminal.gpr:aclida_terminal
# Test crates whose routines enter the TEST layer. common has requirements too
# (llr_8_parse.* for the Windows ingress, llr_9_val.* for the conversion
# package), so it is listed like every other library: no crate stays out of the
# gate. Every test routine of a listed crate must carry a `--@covers` tag.
# libs/cli/tests/env_read_failure runs on the test build of aclida_cli (ENV_READ_FAILURE_CRATE).
# libs/cli/tests/validation_truncation runs on a test build of aclida_cli with Max_Collected_Errors = 1 (A-U5b-53-15).
# The three AUnit suites of libs/cli (test-cli): the library's tests crate and the two test builds of aclida_cli.
CLI_TEST_CRATES := libs/cli/tests libs/cli/tests/env_read_failure libs/cli/tests/validation_truncation
TEST_CRATES := $(CLI_TEST_CRATES) \
               libs/docgen/tests libs/style/tests libs/reflow/tests libs/aclida_terminal/tests libs/common/tests
# Test crates `test` builds and runs.
ALL_TEST_CRATES := $(TEST_CRATES)

.PHONY: test-cli run-test-crates check-truncation-config test-check-truncation-config
.PHONY: help doctor check-toolchain-libs check-toolchain-tracer check-toolchain build test e2e prove format format-all test-format-selection clean check-workflow pre-review test-pre-review check-spark-mode test-spark-mode-ratchet test-prove-tools test-prove-cold test-run-detached check-client check-readme-example check-unicode-version \
        test-build-all-crates \
        ci-local-fast ci-local-full ci-local-plan remote-gate remote-gate-wait local-gate-wait \
        test-remote-gate test-gate-detach test-ci-plan test-run-local-stage \
        generate-config build-tracer check-tracer-solution tracer-update test-tracer code-inventory test-inventory inventories \
        validate-reqs-corpus validate-reqs migration-check trace-check trace-check-code \
        trace-check-proof trace trace-report requirements-doc \
        prove-report prove-unit prove-subp prove-changed prove-diff prove-baseline-update prove-stats \
        report report-pdf report-gate-coverage signoff test-reqs-engine test-report-engine check-python \
        coverage-rts coverage-test coverage-report-xml all-coverage check-coverage \
        coverage-baseline-update

# ----------------------------------------------------------------------------
##@ General
# ----------------------------------------------------------------------------

# Sections come from the `##@ <name>` banners, target descriptions from a
# trailing `## <text>` on the target's own line.
help: ## List the public targets, by section
	@awk 'BEGIN { FS = ":[^#]*##" } \
	     /^##@/ { printf "\n%s\n", substr($$0, 5); next } \
	     /^[a-zA-Z0-9_.-]+:.*##/ { printf "  %-24s %s\n", $$1, $$2 }' \
	     $(MAKEFILE_LIST)

doctor: ## Probe the toolchain; non-zero on any missing piece
	@rc=0
	if ! bash tools/check_toolchain.sh --expected-file "$(TOOLCHAIN_EXPECTED)" --global --all; then rc=1; fi
	for t in alr uv; do
	  if command -v $$t >/dev/null 2>&1; then
	    printf '  %-12s OK       %s\n' "$$t" "$$($$t --version 2>/dev/null | head -1)"
	  else
	    printf '  %-12s MISSING\n' "$$t"; rc=1
	  fi
	done
	if [ -x "$(GNATFORMAT)" ]; then
	  printf '  %-12s OK       %s\n' gnatformat "$$("$(GNATFORMAT)" --version 2>/dev/null | head -1)"
	else
	  printf '  %-12s MISSING  (alr install gnatformat; ~/.alire/bin)\n' gnatformat; rc=1
	fi
	if [ -x "$(DENO)" ]; then
	  printf '  %-12s OK       %s\n' deno "$$("$(DENO)" --version 2>/dev/null | head -1)"
	else
	  printf '  %-12s MISSING  (deno installer; ~/.deno/bin)\n' deno; rc=1
	fi
	printf '  %-12s OK       %s\n' "gmake" "$(MAKE_VERSION)"
	if (cd libs/cli && $(ALR) exec -- gnatprove --version >/dev/null 2>&1); then
	  printf '  %-12s OK       %s\n' gnatprove "$$(cd libs/cli && $(ALR) exec -- gnatprove --version 2>/dev/null | head -1)"
	else
	  printf '  %-12s MISSING  (Alire dependency of libs/cli)\n' gnatprove; rc=1
	fi
	if [ -x "$(GNATCOV)" ]; then
	  printf '  %-12s OK       %s\n' gnatcov "$$("$(GNATCOV)" --version 2>/dev/null | head -1)"
	else
	  printf '  %-12s MISSING  (alr install gnatcov; ~/.alire/bin)\n' gnatcov; rc=1
	fi
	for s in anystring functional termicap radix_literals umwi vss_text; do
	  if [ -e "$(CURDIR)/../$$s" ]; then printf '  %-12s OK       sibling checkout\n' "$$s"
	  else printf '  %-12s MISSING  sibling checkout ../%s (CLAUDE.md)\n' "$$s" "$$s"; rc=1; fi
	done
	if [ $$rc -eq 0 ]; then echo "doctor: all tools present"; fi
	exit $$rc

clean: ## Remove the inventories, the reports and the coverage traces (build products are per crate)
	rm -rf "$(INVENTORY_DIR)" "$(REPORTS)" "$(GNATCOV_TRACES)" "$(GNATCOV_SIDS)"

check-readme-example: ## Fail when the README quick start code differs from its example source
	bash tools/test_check_readme_example.sh
	bash tools/check_readme_example.sh
check-unicode-version: ## Fail when the Unicode version of libs/common differs from umwi (tools/ci/siblings.txt)
	bash tools/test_check_unicode_version.sh
	bash tools/check_unicode_version.sh

check-workflow: ## Check the feature-workflow surface (task specs, thin agents, /dev twins)
	bash tools/check_workflow.sh

# The coder's pre-review gate (tools/pre_review.sh). BASE is target-specific so that
# prove-changed keeps its own default. Builds, tests and proofs stay in the lot GATE.
# The self-tests are prerequisites: a failing one stops the gate before pre_review.sh runs.
# PRE_REVIEW_SELFTESTS is reserved for the fixture of tools/test_pre_review.sh, which sets it on the
# command line (empty): that fixture has no git history of its own, the self-tests read the real clone.
# Plain `=`: a value inherited from the environment never skips the self-tests.
PRE_REVIEW_SELFTESTS = test-ci-plan test-run-local-stage
pre-review: BASE ?= $(shell git merge-base HEAD main 2>/dev/null)
pre-review: $(PRE_REVIEW_SELFTESTS)
pre-review: ## Pre-review checks on BASE...HEAD before independent review (BASE=<ref>, default merge-base with main)
	@PRE_REVIEW_MAKE="$(MAKE)" bash tools/pre_review.sh --base "$(BASE)"

test-pre-review: ## Self-test of the pre-review gate (throw-away git repositories)
	bash tools/test_pre_review.sh

check-spark-mode: BASE ?= main
check-spark-mode: ## SPARK_Mode ratchet on libs/*/src: no new unit without a mode (BASE=<ref>, default main)
	bash tools/check_spark_mode_ratchet.sh --base "$(BASE)"

test-spark-mode-ratchet: ## Self-test of the SPARK_Mode ratchet (throw-away git repositories)
	bash tools/test_spark_mode_ratchet.sh

test-prove-tools: ## Self-test of the proof result-directory selection (fixture obj/ trees)
	bash tools/test_prove_tools.sh

test-prove-cold: ## Self-test of the cold proof step (archive by mv, refusals; fixture worktree, fake prover)
	bash tools/test_prove_cold.sh

test-run-detached: ## Self-test of tools/run_detached.py (exit status, signals, missing argv)
	bash tools/test_run_detached.sh

test-build-all-crates: ## Self-test of tools/ci/build_all_crates.sh (fake alr; no Ada build)
	bash tools/test_build_all_crates.sh

# Quiet self-test: the log goes to a temporary file; success prints its last line (the summary),
# failure prints the whole log and the RC, and the RC is propagated. No interleaving under make -j.
# $(1) = script. One shell (.ONESHELL, -e): the `if` keeps a failing script from exiting early.
define run_quiet_selftest
	log="$$(mktemp)"
	if bash $(1) >"$$log" 2>&1; then rc=0; else rc=$$?; fi
	if [[ $$rc -eq 0 ]]; then tail -n 1 "$$log"; else cat "$$log"; echo "$(1): FAIL (RC $$rc)"; fi
	rm -f "$$log"
	exit $$rc
endef

test-ci-plan: ## Self-test of tools/ci/ci_plan.sh and its ignore list (throw-away repositories, stub curl; no network)
	@$(call run_quiet_selftest,tools/test_ci_plan.sh)

test-run-local-stage: ## Self-test of the act staging of run-local.sh (origin/main import; no act)
	@$(call run_quiet_selftest,tools/test_run_local_stage.sh)

# ----------------------------------------------------------------------------
##@ Build and test (Alire)
# ----------------------------------------------------------------------------

check-toolchain-libs: ## Fail when a library crate's resolved compiler is outside its policy
	bash tools/check_toolchain.sh --expected-file "$(TOOLCHAIN_EXPECTED)" --libs libs/cli

check-toolchain-tracer: ## Fail when the tracer's resolved compiler is not the pinned one
	bash tools/check_toolchain.sh --expected-file "$(TOOLCHAIN_EXPECTED)" --pinned engine/ada_tracer

check-toolchain: ## Check every crate's resolved toolchain against its policy
	bash tools/check_toolchain.sh --expected-file "$(TOOLCHAIN_EXPECTED)" --all

build: check-toolchain-libs ## Build the CLI library (libs/cli)
	cd libs/cli && $(ALR) build

# Each suite lands in bin/<crate>. A suite runs from its own crate: the docgen golden fixtures are resolved
# relative to the working directory.
#
# The suites assert plain, colourless help text, so they must see what a
# developer's shell shows. A GitHub runner exports CI=true, which termicap maps
# to Basic_16: help then comes out coloured and 74 assertions fail on ANSI
# escapes. Drop the CI markers on the run line rather than forcing NO_COLOR:
# NO_COLOR changes which branches of Aclida.Terminal run, which would shift the
# measured coverage under the committed ratchet. `coverage-test` invokes the
# same binaries directly and uses this too.
TEST_ENV := env -u CI -u GITHUB_ACTIONS -u CONTINUOUS_INTEGRATION

# The style test binary runs in a new POSIX session (tools/run_detached.py):
# termicap opens /dev/tty unconditionally for its OSC 11 probe, so on a terminal
# that answers OSC 11 the two COLORFGBG-guarded background-mode tests would see
# Dark or Light. Only the style crate is detached; the other suites are not.
DETACHED_TEST_CRATE := libs/style/tests
DETACH_CMD := python3 $(CURDIR)/tools/run_detached.py --

# gprbuild switches every build passes, so a build tree restored from
# actions/cache is reused exactly when its sources are unchanged. The three
# switches make gprbuild's up-to-date decision content-based instead of
# timestamp-based (see docs/guide/reference/ci-caching.md). Override with
# ACLIDA_CI_BUILD_SWITCHES=""; an empty value keeps gprbuild's default rule.
ACLIDA_CI_BUILD_SWITCHES ?= -s -m -m2
CI_GPRBUILD_SWITCHES := $(if $(strip $(ACLIDA_CI_BUILD_SWITCHES)),-- $(ACLIDA_CI_BUILD_SWITCHES))

test: ## Build and run every library's AUnit suite
	$(MAKE) run-test-crates TEST_RUN_CRATES="$(ALL_TEST_CRATES)"
	$(MAKE) check-client

test-cli: ## Build and run the three AUnit suites of libs/cli (tests, env_read_failure, validation_truncation)
	$(MAKE) run-test-crates TEST_RUN_CRATES="$(CLI_TEST_CRATES)"
	$(MAKE) check-truncation-config

# Builds, then runs, the AUnit suite of each crate of TEST_RUN_CRATES in order (no ## line: not a public target).
# The suite runs as bin/<project name>, directly, not through `alr run`; only the style crate runs detached.
run-test-crates:
	test -n "$(TEST_RUN_CRATES)"
	for crate in $(TEST_RUN_CRATES); do
	  name=$$(basename "$$(ls $$crate/*.gpr | head -1)" .gpr)
	  echo "== $$crate"
	  (cd "$$crate" && $(ALR) build $(CI_GPRBUILD_SWITCHES))
	  launch=""; [ "$$crate" = "$(DETACHED_TEST_CRATE)" ] && launch="$(DETACH_CMD)"; \
	  (cd "$$crate" && $(TEST_ENV) $$launch "bin/$$name")
	done

# The validation_truncation configuration copy must be the generated one with one substitution (A-U5b-53-15).
check-truncation-config:
	bash tools/test_check_truncation_config.sh
	bash tools/check_truncation_config.sh

test-check-truncation-config: ## Self-test of tools/check_truncation_config.sh (throw-away trees; no Ada build)
	bash tools/test_check_truncation_config.sh

e2e: ## Run the bbt end-to-end scenarios (tools/run_e2e.sh; E2E_ARGS)
	tools/run_e2e.sh $(E2E_ARGS)
check-client: ## Build a fresh `alr init` client against aclida_cli with no -gnat2022 (W5-Q5)
	tools/check_client_no_ada2022.sh

# ----------------------------------------------------------------------------
##@ Remote gate (SSH hosts)
# ----------------------------------------------------------------------------

# Runs gate steps on a remote host (tools/remote_gate.sh). REMOTE_ARGS carries the
# script arguments, for example:
#   gmake remote-gate REMOTE_ARGS="--dry-run heziode@paseo-agents tools/remote-gate build-dev test-cli"
# DETACH=1 starts the run detached: it returns a run id in seconds. Read the outcome with
# remote-gate-wait (WAIT_SECONDS: 0..90, default 90):
#   gmake remote-gate DETACH=1 REMOTE_ARGS="heziode@paseo-agents tools/remote-gate closing"
#   gmake remote-gate-wait RUN=<id> [WAIT_SECONDS=n]
remote-gate: ## Run gate steps on a remote host (REMOTE_ARGS="[--dry-run] [--resume] user@host ref step..."; DETACH=1)
	@test -n "$(REMOTE_ARGS)" || { echo "remote-gate: set REMOTE_ARGS (see tools/remote_gate.sh --help)" >&2; exit 2; }
	@test -z "$(DETACH)" || test "$(DETACH)" = 1 \
	   || { echo "remote-gate: DETACH must be 1 or empty, got '$(DETACH)'" >&2; exit 2; }
	bash tools/remote_gate.sh $(if $(filter 1,$(DETACH)),--detach )$(REMOTE_ARGS)

# Waits for a detached remote run (no ssh). The line `state=<s> run=<id>` (the reader's last line,
# before any make diagnostic) is the authority. Exit 10 (running) is turned into 0 here; the other
# codes (ok 0, failed 1, dead 11, unknown 12) reach make, which turns any failing recipe into exit 2:
# read the state line.
remote-gate-wait: ## Wait for a detached remote run (RUN=<id>, WAIT_SECONDS=0..90, default 90) and print its state
	@test -n "$(RUN)" || { echo "remote-gate-wait: set RUN=<id> (printed by gmake remote-gate DETACH=1)" >&2; exit 2; }
	@rc=0; python3 tools/gate_detach.py wait "$(RUN)" --seconds "$(or $(WAIT_SECONDS),90)" \
	   || rc=$$?; if [ $$rc -eq 10 ]; then exit 0; fi; exit $$rc

test-remote-gate: ## Self-test of the remote gate (fake host via an ssh shim; no network)
	bash tools/test_remote_gate.sh

test-gate-detach: ## Self-test of the detached gate driver (tools/gate_detach.py with a fake script; no network)
	bash tools/test_gate_detach.sh

# The local closing line: the same step table as the remote gate (tools/gate_steps.txt), run on
# this machine in this checkout. LOCAL_ARGS takes the same step names and presets.
#   gmake local-gate LOCAL_ARGS="closing"
# DETACH=1 starts the run detached and returns a run id in seconds; read it with local-gate-wait:
#   gmake local-gate DETACH=1 LOCAL_ARGS="closing"
#   gmake local-gate-wait RUN=<id> [WAIT_SECONDS=n]
local-gate: ## Run gate steps on this machine (LOCAL_ARGS="[--dry-run] step..."; DETACH=1; closing alone)
	@test -z "$(DETACH)" || test "$(DETACH)" = 1 \
	   || { echo "local-gate: DETACH must be 1 or empty, got '$(DETACH)'" >&2; exit 2; }
	bash tools/local_gate.sh $(if $(filter 1,$(DETACH)),--detach )$(LOCAL_ARGS)

# Waits for a detached local run (no ssh; same reader as remote-gate-wait). Exit 10 (running) is
# turned into 0 here, as for the remote gate: read the line `state=<s> run=<id>`.
local-gate-wait: ## Wait for a detached local run (RUN=<id>, WAIT_SECONDS=0..90, default 90) and print its state
	@test -n "$(RUN)" || { echo "local-gate-wait: set RUN=<id> (printed by gmake local-gate DETACH=1)" >&2; exit 2; }
	@rc=0; python3 tools/gate_detach.py wait "$(RUN)" --seconds "$(or $(WAIT_SECONDS),90)" \
	   || rc=$$?; if [ $$rc -eq 10 ]; then exit 0; fi; exit $$rc

test-local-gate: ## Self-test of the local gate driver (fixture repository; no network, no heavy step)
	bash tools/test_local_gate.sh

# ----------------------------------------------------------------------------
##@ CI locally (act)
# ----------------------------------------------------------------------------

# The trigger policy (tools/ci/ci_plan.sh) decides which jobs an event runs;
# `ci-local-plan` prints that decision for each event without a container, and
# the `ci-local-*` run targets replay one event under act.
#
# `ci-local-fast` is the gate a pre-push hook runs: the five jobs GitHub runs
# on a `push` (~29 billable minutes there), in ONE act invocation so the job
# graph behaves as it does on a runner. `ci-local-full` is the pull request's
# full matrix and takes hours under amd64 emulation.
#
# ACT_EVENT selects the fixture event for `ci-local-fast`: `push` (default) or
# `workflow_dispatch`; ACT_INPUTS passes its inputs (`ACT_INPUTS=full=false`).
CI_ACT := tools/ci/run-local.sh
ACT_EVENT ?= push
ACT_INPUTS ?=

ci-local-fast: ## Run the push subset (what a push costs on GitHub) under act
	$(CI_ACT) --event $(ACT_EVENT)$(if $(ACT_INPUTS), $(foreach i,$(ACT_INPUTS),--input $(i))) push-all

ci-local-full: ## Run the full matrix under act (slow: e2e, coverage)
	$(CI_ACT) --event pull_request all

ci-local-plan: ## Show which jobs each event selects (tools/ci/ci_plan.sh, no container)
	@for event in push pull_request workflow_dispatch; do \
	  echo "== $$event"; \
	  SHA=$$(git rev-parse HEAD) SKIP_API=1 EVENT=$$event bash tools/ci/ci_plan.sh | sed 's/^/   /'; \
	done

prove: ## SPARK proofs, each crate on its own sources (tools/prove.sh; PROVE_ARGS)
	tools/prove.sh $(PROVE_ARGS)

# Incremental proof. The VC cache under .proof-cache/ (PROOF_CACHE_DIR
# overrides it) and each crate's obj/gnatprove make a re-run cheap:
# only the units that changed are re-analysed, and unchanged VCs replay from
# the cache when the admission rule accepts them (four exact forms: z3, z3 with
# warnings, cvc5 and alt-ergo, each a complete `unsat` answer). `gmake clean`
# does not clear the VC cache. PROOF_CACHE=refresh empties the current
# generation of the crates named; see docs/guide/how-to/prove-incrementally.md.
# `prove` still proves every crate, unchanged.
prove-unit: ## Prove one unit (UNIT=<file.ads|adb>; exit 0 only with no finding; make exits 2 on failure)
	@test -n "$(UNIT)" || { echo "prove-unit: set UNIT=<file.ads|adb>" >&2; exit 2; }
	tools/prove.sh --unit "$(UNIT)" $(CRATE)

prove-subp: ## Prove one subprogram (SUBP=<file:line>; CRATE inferred from the path)
	@test -n "$(SUBP)" || { echo "prove-subp: set SUBP=<file:line>" >&2; exit 2; }
	tools/prove.sh --subp "$(SUBP)" $(CRATE)

prove-changed: ## Prove the units that differ from BASE (default origin/main)
	tools/prove.sh --changed $(BASE)

prove-diff: ## Fail on a finding absent from tools/proof_baseline/ (CRATE narrows)
	tools/prove_diff.sh $(CRATE)

prove-baseline-update: ## Rewrite tools/proof_baseline/<crate>.txt from the last capture (CRATE narrows)
	tools/prove_diff.sh --update-baseline $(CRATE)

# Which checks cost the most, from the .spark files of a proof run. Incremental
# on purpose: it runs `tools/prove.sh` with --report=statistics, so a warm
# tree answers from the cache instead of re-proving. TOP= narrows the lists.
#
# The proof run must SUCCEED for the numbers to be published: .spark files are
# per unit and a failed or partial run leaves a mixture of this run's and an
# earlier run's, which would silently pass for current. A non-zero exit, or a
# run that rewrote no .spark at all, is reported and the target fails.
#  Every crate tools/prove.sh proves, in dependency order (tools/prove_lib.sh
#  holds the same list; keep the two in step).
ALL_PROVE_CRATES ?= common style reflow layout aclida_terminal cli docgen
PROVE_STATS_TOP ?= 10
#  TOP= is the knob the help advertises; PROVE_STATS_TOP= is the long form.
ifneq ($(TOP),)
PROVE_STATS_TOP := $(TOP)
endif
prove-stats: ## Most expensive SPARK checks, time and steps (CRATE= narrows; TOP= list size)
	@for crate in $(or $(CRATE),$(ALL_PROVE_CRATES)); do \
	   echo "=== $$crate"; \
	   dir=$$(bash tools/prove_proof_dir.sh "$$crate") || { echo "prove-stats: no proof directory for $$crate" >&2; exit 1; }; \
	   marker=$$(mktemp); \
	   tools/prove.sh "$$crate" -- --report=statistics >/dev/null 2>&1; \
	   rc=$$?; \
	   if [ "$$rc" -ne 0 ]; then \
	      echo "prove-stats: tools/prove.sh $$crate exited $$rc — refusing to rank" >&2; \
	      echo "  its .spark files would be a mix of this run and an earlier one" >&2; \
	      rm -f "$$marker"; exit 1; \
	   fi; \
	   fresh=0; \
	   for f in "$$dir"/*.spark; do [ -f "$$f" ] && [ "$$f" -nt "$$marker" ] && fresh=1; done; \
	   rm -f "$$marker"; \
	   if [ "$$fresh" -ne 1 ]; then \
	      echo "prove-stats: nothing was analysed in $$crate — refusing to rank stale data" >&2; \
	      exit 1; \
	   fi; \
	   python3 tools/prove_stats.py --top $(PROVE_STATS_TOP) "$$dir" || exit $$?; \
	done

# The Ada sources pre-review FORMAT judges (BASE...HEAD plus the working tree), the same selection
# as tools/pre_review.sh. BASE defaults to the merge-base with main, as pre-review does.
format: BASE ?= $(shell git merge-base HEAD main 2>/dev/null)
format: ## Reformat the changed Ada sources, the pre-review FORMAT selection (BASE=<ref>; format-all: every source)
	GNATFORMAT="$(GNATFORMAT)" tools/format_code.sh --base "$(BASE)"

format-all: ## Reformat every Ada source of the repository (tools/format_code.sh --all)
	GNATFORMAT="$(GNATFORMAT)" tools/format_code.sh --all

test-format-selection: ## Self-test of the format selection shared with pre-review (fixture repository, stub gnatformat)
	bash tools/test_format_selection.sh

# ----------------------------------------------------------------------------
##@ Requirements and traceability (engine/requirements)
# ----------------------------------------------------------------------------

# Split out because `report` gates on this, not on the trace below.
validate-reqs-corpus: ## Check the requirement files (schema, EARS) — traced corpus and backlog
	$(UVR) reqs validate schema --complete $(CORPUS_DIRS)
	$(UVR) reqs validate ears $(CORPUS_DIRS)

validate-reqs: validate-reqs-corpus migration-check check-unicode-version ## Requirement files + requirements-layer trace + migration lineage
	$(UVR) reqs trace --complete --layers $(TRACE_LAYERS) --chain "$(TRACE_CHAIN)"

migration-check: ## StrictDoc -> EARS lineage (nothing lost, no silent merge/split); renders the map
	$(UVR) python tools/migration_check.py --map "$(MIGRATION_MAP)"

trace-check: inventories ## The traceability gate CI runs: exit status is the verdict
	$(UVR) reqs trace --complete --chain "$(TRACE_CHAIN)"

trace-check-code: code-inventory ## Trace gate for the implementation step (CODE + STATIC)
	$(UVR) reqs trace --complete --layers CONOPS,HLR,LLR,CODE,STATIC \
	    --allow-unselected test,proof --chain "$(TRACE_CHAIN)"

trace-check-proof: code-inventory ## Trace gate for the proof step (CODE + STATIC + PROOF)
	$(UVR) reqs trace --complete --layers CONOPS,HLR,LLR,CODE,STATIC,PROOF \
	    --allow-unselected test --chain "$(TRACE_CHAIN)"

trace: inventories ## Show the traceability tables for development
	$(UVR) reqs trace --complete --format table --chain "$(TRACE_CHAIN)"

# Machine-readable, not a gate: exits 0 with the gaps in the payload so the
# report renders what is still open.
trace-report: inventories ## Write the trace report `report` reads
	$(UVR) reqs trace --complete --format json --chain "$(TRACE_CHAIN)" --output "$(TRACE_REPORT)"

requirements-doc: inventories ## Render the requirements as a document `report` reads
	$(UVR) reqs document --chain "$(TRACE_CHAIN)" --out "$(REQS_DOC)" --source-root "$(CURDIR)"

test-reqs-engine: ## Run the requirements engine's own test suite
	$(DEVR) pytest

check-python: ## Lint, type-check and format-check the engines
	$(DEVR) ruff check
	$(DEVR) mypy
	$(DEVR) ruff format --check
	$(DEVP) ruff check
	$(DEVP) mypy
	$(DEVP) ruff format --check

# ----------------------------------------------------------------------------
##@ Code inventory (engine/ada_tracer)
# ----------------------------------------------------------------------------

# The tracer has no committed lockfile: a lock records one host's binary origins
# and is not portable. `alire.toml` pins the whole solution exactly and
# `check-tracer-solution` fails when a fresh solve drifts from those pins, so
# `alr build` always resolves the validated versions. The first build compiles
# Libadalang (about ten minutes).
build-tracer: check-toolchain-tracer check-tracer-solution ## Build the Libadalang tracer against the pinned solution
	cd "$(TRACER_DIR)" && $(ALR) build

check-tracer-solution: ## Fail when the solved tracer solution drifts from the alire.toml pins
	python3 tools/check_tracer_solution.py --tracer-dir "$(TRACER_DIR)"

tracer-update: ## Re-solve the tracer (deliberate; not on any gate path; update the pins after)
	cd "$(TRACER_DIR)" && $(ALR) update

test-tracer: build-tracer ## Run the tracer end-to-end fixture test
	ADA_TRACER="$(TRACER)" $(DEVR) pytest tests/test_ada_tracer.py

# Alire writes each crate's config/ project on a generation-only build; the
# tracer loads the project like any other tool and needs it.
generate-config: ## Generate the Alire config/ of every crate the tracer loads
	for crate in $(ALL_TEST_CRATES); do
	  (cd "$$crate" && $(ALR) build --stop-after=generation >/dev/null)
	done

# One run per library, scoped to that library's own project (`-U` would drag
# the whole Alire closure in), then merged: the CODE layer reads one document.
# A run also reads the sources of the libraries it compiles against (style
# compiles libs/common/src), so each run is filtered to its own crate directory
# (`libs/<crate>`, its src/ and generated config/): every source file is
# inventoried once.
code-inventory: build-tracer generate-config ## Generate the CODE-layer inventory
	mkdir -p "$(CRATE_INVENTORIES)"
	rm -f "$(CRATE_INVENTORIES)"/code_*.json "$(CRATE_INVENTORIES)"/raw_code_*.json
	for spec in $(CODE_CRATES); do
	  crate=$${spec%%:*}; rest=$${spec#*:}; gpr=$${rest%%:*}; name=$${rest#*:}
	  (cd "$$crate" && $(ALR) exec -- "$(TRACER)" -P "$$gpr" --subproject "$$name" \
	      --base-dir "$(CURDIR)" -o "$(CRATE_INVENTORIES)/raw_code_$$name.json")
	  $(UVR) python tools/merge_inventories.py --owned-by "$${crate%/tests}" \
	      -o "$(CRATE_INVENTORIES)/code_$$name.json" "$(CRATE_INVENTORIES)/raw_code_$$name.json"
	done
	$(UVR) python tools/merge_inventories.py -o "$(CODE_INVENTORY)" "$(CRATE_INVENTORIES)"/code_*.json

# The test project's own sources only (no -U): the bodies the TEST layer reads.
test-inventory: build-tracer generate-config ## Generate the TEST-layer inventory
	mkdir -p "$(CRATE_INVENTORIES)"
	rm -f "$(CRATE_INVENTORIES)"/test_*.json
	for crate in $(TEST_CRATES); do
	  name=$$(basename "$$(ls $$crate/*.gpr | head -1)" .gpr)
	  (cd "$$crate" && $(ALR) exec -P -- "$(TRACER)" --base-dir "$(CURDIR)" \
	      -o "$(CRATE_INVENTORIES)/test_$$name.json")
	done
	$(UVR) python tools/merge_inventories.py -o "$(TEST_INVENTORY)" "$(CRATE_INVENTORIES)"/test_*.json

inventories: code-inventory test-inventory ## Generate both inventories

# ----------------------------------------------------------------------------
##@ Proof evidence (gnatprove)
# ----------------------------------------------------------------------------

# The report reads one clean, forced gnatprove run. tools/prove.sh proves each
# crate on its own sources (KI-039: the closure is not SPARK-legal), so the
# report's proof scope is one crate per run, PROOF_CRATE (default: common).
# Widening it to several crates needs an aggregate proof root (Track 3).
PROOF_CRATE ?= common
# The crate's own proof directory, not the one of the sparklib dependency
# that shares its obj/ tree.
PROOF_DIR = $(shell bash tools/prove_proof_dir.sh "$(PROOF_CRATE)" 2>/dev/null)

prove-report: ## Clean, forced gnatprove run of PROOF_CRATE feeding `report` (assumptions, output header)
	# tools/prove.sh runs a plain `alr exec`: resolve the crate non-interactively
	# first, or an unresolved crate waits on Alire's prompt forever.
	(cd "libs/$(PROOF_CRATE)" && $(ALR) build --stop-after=generation >/dev/null)
	tools/prove.sh $(PROOF_CRATE) -- --clean >/dev/null 2>&1 || true
	tools/prove.sh $(PROOF_CRATE) -- -f --level=2 --report=statistics --assumptions --output-header
	dir=$$(bash tools/prove_proof_dir.sh "$(PROOF_CRATE)") && test -n "$$dir"
	(cd "libs/$(PROOF_CRATE)" && $(ALR) exec -- gnatprove --version) > "$$dir/gnatprove-version.txt"

# ----------------------------------------------------------------------------
##@ Coverage (gnatcov)
# ----------------------------------------------------------------------------

# Statement and MC/DC coverage of the library units, measured from each
# library's own AUnit suite run under the gnatcov instrumented runtime. One
# entry per crate, <tests crate>:<library project name>; the library crate is
# the parent directory of its tests crate (where the SID files of its
# instrumented units land). gnatcov inserts witness declarations at the start
# of each declarative part, so a body sets SPARK_Mode Off with the aspect,
# never with a leading pragma (GNAT rejects the displaced pragma).
COVERAGE_CRATES ?= libs/common/tests:aclida_common libs/style/tests:aclida_style \
                   libs/reflow/tests:aclida_reflow libs/docgen/tests:aclida_docgen \
                   libs/aclida_terminal/tests:aclida_terminal libs/cli/tests:aclida_cli \
                   libs/cli/tests/env_read_failure:aclida_cli_env_read_failure \
                   libs/cli/tests/validation_truncation:aclida_cli_validation_truncation
# The tests crate of the OS failure of an environment read (O-U3w-12). Its library project
# (seam/aclida_cli_env_read_failure.gpr) extends aclida_cli and substitutes the body of
# Aclida.CLI.Env_Read_Seam: gnatcov counts the inherited aclida_cli units as units of the extending
# project, so their SID files land in its object directory, and their traces consolidate with the
# ones of libs/cli/tests (same sources). The substituted body and its name table are test code:
# never instrumented. The crate measures libs/cli/src, so it adds no library root.
ENV_READ_FAILURE_CRATE := libs/cli/tests/env_read_failure
ENV_READ_FAILURE_SIDS := $(ENV_READ_FAILURE_CRATE)/seam/obj
ENV_READ_FAILURE_TEST_SOURCES := aclida-cli-env_read_seam.adb aclida-cli-env_read_failures.ads
# The tests crate of the Validate_All truncation (A-U5b-53-15): a second test build of aclida_cli, with its own crate
# configuration (Max_Collected_Errors = 1, seam/src/aclida_cli_config.ads). Same scheme as the crate above; the copy of
# the configuration package is test code, never instrumented (its units would not consolidate with the delivered one).
VALIDATION_TRUNCATION_CRATE := libs/cli/tests/validation_truncation
VALIDATION_TRUNCATION_SIDS := $(VALIDATION_TRUNCATION_CRATE)/seam/obj
VALIDATION_TRUNCATION_TEST_SOURCES := aclida_cli_config.ads
COVERAGE_LEVEL  ?= stmt+mcdc
# Vendored third-party SPARKlib UTF-8 units (ADR-0045 section 8, option L3): deactivated
# code whose only caller is a Ghost lemma. Named files only, no glob. Excluded from the
# instrumentation and from the inventory, temporary: removed with the vendored copy when
# a released sparklib ships these units (human decision A-U0-cov, 2026-12-02).
COVERAGE_EXCLUDED_SOURCES := \
  aclida-utf_8-vendored_sparklib-unicode-utf_8.adb \
  aclida-utf_8-vendored_sparklib-unicode-utf_8.ads \
  aclida-utf_8-vendored_sparklib-unicode-models.ads \
  aclida-utf_8-vendored_sparklib-unicode.ads
COVERAGE_EXCLUDE_ARGS := $(foreach src,$(COVERAGE_EXCLUDED_SOURCES),--exclude $(src))
# `alr install gnatcov` lands in ~/.alire/bin, which `alr exec` does not put on
# PATH: resolve the binary here and pass its absolute path through.
GNATCOV ?= $(or $(shell command -v gnatcov 2>/dev/null),$(HOME)/.alire/bin/gnatcov)
# The configuration pragmas gnatcov ships for building instrumented SPARK code
# (GNATcoverage User's Guide, "Inhibiting SPARK related pragmas"): its witness
# declarations would otherwise be unlisted hidden state of a body with
# Refined_State. Resolved from the installed gnatcov (bin/../share), overridable.
GNATCOV_SPARK_ADC ?= $(abspath $(dir $(or $(realpath $(GNATCOV)),$(GNATCOV)))../share/examples/gnatcoverage/support/instrument-spark.adc)
GNATCOV_RTS_PREFIX := $(CURDIR)/obj/gnatcov-rts
GNATCOV_RTS        := $(GNATCOV_RTS_PREFIX)/share/gpr/gnatcov_rts.gpr
GNATCOV_TRACES     := $(CURDIR)/obj/gnatcov-traces
GNATCOV_SIDS       := $(CURDIR)/obj/gnatcov-sids.txt
COVERAGE_XML       := $(REPORTS)/coverage/xml
# The crate whose Alire environment gnatcov runs in: the first measured one.
COVERAGE_ENV_CRATE := $(firstword $(subst :, ,$(firstword $(COVERAGE_CRATES))))
# The library source roots an unrestricted run must have measured: derived from
# the tests crate of each covered library (`libs/<lib>/tests` -> `libs/<lib>/src`).
COVERAGE_LIB_ROOTS := $(foreach spec,$(filter-out $(ENV_READ_FAILURE_CRATE):% $(VALIDATION_TRUNCATION_CRATE):%,$(COVERAGE_CRATES)),\
                        $(dir $(firstword $(subst :, ,$(spec))))src)

coverage-rts: $(GNATCOV_RTS) ## Provision the local gnatcov runtime (once, obj/gnatcov-rts)

# Built in the Alire environment of a tests crate, so the instrumented runtime
# matches the compiler the suites build with.
$(GNATCOV_RTS):
	cd "$(COVERAGE_ENV_CRATE)" && $(ALR) exec -- "$(GNATCOV)" setup --prefix="$(GNATCOV_RTS_PREFIX)"

# Per crate: drop the SIDs of any earlier instrumentation (a stale tree's
# would otherwise consolidate as stale units), instrument the library units
# (`--no-subprojects`: `--projects` alone also instruments every project the
# library imports, dependencies and sibling checkouts included), build the
# suite against the instrumented sources (-m2: checksums, so the switch between
# plain and instrumented builds recompiles only what changed) and run it; one
# trace per crate. Only the instrumented build reads GNATCOV_SPARK_ADC; the
# proofs run on the real sources with every SPARK aspect in force.
coverage-test: $(GNATCOV_RTS) generate-config ## Instrument, build and run the suites of COVERAGE_CRATES under gnatcov
	test -f "$(GNATCOV_SPARK_ADC)" || { echo "coverage-test: gnatcov SPARK pragma file not found: $(GNATCOV_SPARK_ADC) (set GNATCOV_SPARK_ADC)" >&2; exit 1; }
	rm -rf "$(GNATCOV_TRACES)"
	mkdir -p "$(GNATCOV_TRACES)"
	for spec in $(COVERAGE_CRATES); do
	  crate=$${spec%%:*}; lib=$${spec#*:}
	  gpr=$$(basename "$$(ls $$crate/*.gpr | head -1)"); name=$${gpr%.gpr}
	  echo "== coverage: $$crate (scope $$lib)"
	  sids="$$(dirname "$$crate")/obj"; test_build=""
	  if [ "$$crate" = "$(ENV_READ_FAILURE_CRATE)" ]; then
	    sids="$(ENV_READ_FAILURE_SIDS)"
	    test_build="$(foreach src,$(ENV_READ_FAILURE_TEST_SOURCES),--excluded-source-files=$(src))"
	  fi
	  if [ "$$crate" = "$(VALIDATION_TRUNCATION_CRATE)" ]; then
	    sids="$(VALIDATION_TRUNCATION_SIDS)"
	    test_build="$(foreach src,$(VALIDATION_TRUNCATION_TEST_SOURCES),--excluded-source-files=$(src))"
	  fi
	  find "$$sids" -name '*.sid' -delete 2>/dev/null || true
	  (cd "$$crate" \
	     && $(ALR) exec -- "$(GNATCOV)" instrument -P "$$gpr" --level=$(COVERAGE_LEVEL) \
	          --projects "$$lib" --no-subprojects --runtime-project "$(GNATCOV_RTS)" \
	          $(foreach src,$(COVERAGE_EXCLUDED_SOURCES),--excluded-source-files=$(src)) $$test_build \
	     && $(ALR) build -- -g -O0 -m2 --src-subdirs=gnatcov-instr --implicit-with="$(GNATCOV_RTS)" \
	          -cargs:Ada -gnatec="$(GNATCOV_SPARK_ADC)")
	  exe="bin/$$name"
	  launch=""; [ "$$crate" = "$(DETACHED_TEST_CRATE)" ] && launch="$(DETACH_CMD)"; \
	  args=""; [ "$$crate" = "libs/common/tests" ] && args="café"; \
	  (cd "$$crate" && $(TEST_ENV) GNATCOV_TRACE_FILE="$(GNATCOV_TRACES)/$$name.srctrace" $$launch "./$$exe" $$args) \
	    > "$(GNATCOV_TRACES)/$$name.log" 2>&1 || { tail -5 "$(GNATCOV_TRACES)/$$name.log"; exit 1; }
	  tail -3 "$(GNATCOV_TRACES)/$$name.log"
	  # Kept beside the trace now: instrumenting a later crate cleans the
	  # gnatcov artifacts of every project in its closure, this library's
	  # SIDs included.
	  mkdir -p "$(GNATCOV_TRACES)/sids/$$name"
	  find "$$sids" -name '*.sid' -exec cp {} "$(GNATCOV_TRACES)/sids/$$name/" \;
	  test -n "$$(ls "$(GNATCOV_TRACES)/sids/$$name")" || { echo "no SID file for $$lib"; exit 1; }
	done

# One consolidated XML report over every trace: the SID files kept by
# coverage-test are listed explicitly, so several crates consolidate into one
# document (a unit two libraries compile, like the common sources the style
# library includes, merges the traces of both suites). The tool version and the exact command are recorded beside the
# XML `report` reads, the command only after a zero exit.
coverage-report-xml: ## gnatcov XML report over the traces of coverage-test (what `report` reads)
	rm -rf "$(COVERAGE_XML)"
	mkdir -p "$(COVERAGE_XML)"
	find "$(GNATCOV_TRACES)/sids" -name '*.sid' | sort > "$(GNATCOV_SIDS)"
	test -s "$(GNATCOV_SIDS)"
	ls "$(GNATCOV_TRACES)"/*.srctrace >/dev/null
	cmd="$(GNATCOV) coverage --level=$(COVERAGE_LEVEL) --sid=@$(GNATCOV_SIDS) --annotate=xml --output-dir $(COVERAGE_XML) $(GNATCOV_TRACES)/*.srctrace"
	(cd "$(COVERAGE_ENV_CRATE)" && $(ALR) exec -- $$cmd)
	echo "$$cmd" > "$(COVERAGE_XML)/gnatcov-command.txt"
	"$(GNATCOV)" --version > "$(COVERAGE_XML)/gnatcov-version.txt"

# The report step runs after the traces exist whatever the job count.
all-coverage: coverage-test ## Instrument, build and run the suites, then write the XML report
	$(MAKE) coverage-report-xml

# The gate of the `coverage` workflow task and of the report. Feature-scoped
# (COVERAGE_FILES) it fails on non-exempted violations in the feature's files;
# unrestricted it checks complete evidence and the committed ratchet: the
# overall fully-covered percentage must not drop and no file's non-exempted
# violation count may grow. The 95% goal stays a target (ratchet-enforced).
COVERAGE_FILES ?=
COVERAGE_BASELINE := tools/coverage_baseline.json
check-coverage: ## Fail on non-exempted violations (scoped) or a ratchet regression (unrestricted)
	$(UVRP) python tools/check_coverage.py --xml-dir "$(COVERAGE_XML)" \
	    --baseline "$(COVERAGE_BASELINE)" \
	    $(foreach root,$(COVERAGE_LIB_ROOTS),--library-root "$(root)") \
	    $(COVERAGE_EXCLUDE_ARGS) \
	    $(if $(COVERAGE_FILES),--files $(COVERAGE_FILES))

coverage-baseline-update: ## Refresh tools/coverage_baseline.json (improvements only; RESET=1 to reset)
	if [ -n "$(RESET)" ] && [ "$(RESET)" != "1" ]; then
	  echo "coverage-baseline-update: RESET must be unset or exactly 1 (got '$(RESET)')" >&2
	  exit 2
	fi
	$(UVRP) python tools/check_coverage.py --xml-dir "$(COVERAGE_XML)" \
	    --baseline "$(COVERAGE_BASELINE)" --update-baseline $(COVERAGE_EXCLUDE_ARGS) \
	    $(if $(filter 1,$(RESET)),--allow-regressions) \
	    $(foreach root,$(COVERAGE_LIB_ROOTS),--library-root "$(root)")

# ----------------------------------------------------------------------------
##@ Verification report (engine/report)
# ----------------------------------------------------------------------------

# The prerequisites regenerate the evidence, so the report never describes
# stale artifacts. Not `validate-reqs`: trace gaps are open items in the
# report, not a stop.
# `report` must not publish a green verification report over a failing
# coverage gate. It runs the full-scope gate after `all-coverage` wrote the
# XML; COVERAGE_FILES is forced empty so a narrowed feature scope cannot leak
# into the release report.
report-gate-coverage: all-coverage
	$(MAKE) check-coverage COVERAGE_FILES=

REPORT_EVIDENCE := validate-reqs-corpus trace-report requirements-doc prove-report

report: $(REPORT_EVIDENCE) report-gate-coverage ## Regenerate the evidence, then the verification report (HTML)
	$(UVRP) vreport generate --root "$(CURDIR)" --out "$(REPORT_OUT)" \
	    --code-inventory "$(CODE_INVENTORY)" --proof-dir "$(PROOF_DIR)"

report-pdf: $(REPORT_EVIDENCE) report-gate-coverage ## Same, plus a PDF rendering (rst2pdf)
	$(UVRP) vreport generate --root "$(CURDIR)" --out "$(REPORT_OUT)" --pdf \
	    --code-inventory "$(CODE_INVENTORY)" --proof-dir "$(PROOF_DIR)"

# HUMAN ONLY: a human runs this having read the item; agents are forbidden to.
signoff: ## (human) Sign a review item, or list their state (ITEM=<id>, ALL=1, BY=, DATE=, NOTE=)
	$(UVRP) vreport signoff --root "$(CURDIR)" \
	    $(if $(ITEM),--item "$(ITEM)") $(if $(ALL),--all) \
	    $(if $(BY),--by "$(BY)") $(if $(DATE),--date "$(DATE)") $(if $(NOTE),--note "$(NOTE)")

test-report-engine: ## Run the report engine's own test suite
	$(DEVP) pytest
