# Contributing to Aclida

Thank you for your interest in Aclida. The project is a work in progress: the
API is not stable and nothing is released yet (see [STATUS.md](STATUS.md) and
the [road to 1.0.0](docs/plans/2026-11-22-road-to-1.0.0.md)).

## How to take part for now

- **Issues are open to everyone.** Report bugs, ask questions and propose
  features there. For any change beyond a typo, open an issue first and describe
  the change.
- **Pull requests are limited to collaborators for now.** A maintainer decides
  whether and how an issue becomes a change.
- **Contributions are signed off under the Developer Certificate of Origin
  (DCO), not a Contributor License Agreement.** Every commit carries a
  `Signed-off-by` line. See [Developer Certificate of Origin](#developer-certificate-of-origin-dco).
  Each contribution is licensed under the licence of the files it changes: the code and the documentation
  under Apache-2.0 WITH LLVM-exception ([LICENSE](LICENSE)), the vendored portions listed in
  [NOTICE.md](NOTICE.md) under Apache-2.0 OR CC-BY-4.0, and `tools/ste_lint/` under MIT.
- **Security problems are never reported in a public issue.** See
  [SECURITY.md](SECURITY.md).

## Repository layout

| Path | Content |
|------|---------|
| `libs/` | The Alire crates: `cli` (the framework), `common`, `style`, `reflow`, `aclida_terminal`, `docgen` (`aclida-doc`), `layout` (skeleton), `aclida` (meta-package) |
| `docs/` | Guide (Diátaxis), architecture (arc42), ADRs, technical specifications, plans |
| `requirements/` | EARS requirements (CONOPS, HLR, LLR) and their traceability |
| `tools/` | Build, verification, coverage and proof scripts; `tools/ci/` for CI helpers |
| `workflow/` | Notes from the multi-agent development workflow; not needed to build or test |

## Setting up

### Prerequisites

- GNAT: GNAT 16 or later (GNATprove and SPARKlib 16.1.0 from Alire). The
  validated compiler is listed in `tools/toolchain.expected`.
- [Alire](https://alire.ada.dev/) (`alr`).
- GNU make 4 or later (`gmake`) for the verification targets of the root
  `Makefile`.

`gmake doctor` probes the toolchain and reports what is missing.

### Sibling crates

The path pins of `libs/*/alire.toml` expect six public sibling crates next to
the repository checkout (`anystring`, `umwi` (LGPL-3.0-or-later OR Apache-2.0),
`radix_literals`, `termicap`,
`functional`, `vss_text`, at the commits listed in `tools/ci/siblings.txt`).
Fetch them once:

```bash
git clone <repository-url> aclida
cd aclida
tools/ci/checkout-siblings.sh      # clones the siblings into the parent directory
```

Do not add a `url` pin for a shared dependency: Alire would clone it into every
crate.

### Build and test

```bash
cd libs/cli && alr build                             # development profile
cd libs/cli && alr build --release                   # release profile
cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests
```

Each library and test project has its own `alire.toml`: always `cd` into the
right directory before running `alr`.

Build directories are per string backend (`obj/<STRING_TYPE>`,
`bin/<STRING_TYPE>`). Switch backends without deleting them.

From the repository root:

| Command | What it does |
|---------|--------------|
| `gmake build` | Builds the CLI library |
| `gmake test` | Builds and runs every library's AUnit suite |
| `libs/cli/tests/scripts/run-all-backends.sh [backend ...]` | Runs the CLI suite on each backend (default: all five) |
| `tools/run_e2e.sh` | Runs the end-to-end scenarios on the current backend (`--all-backends` for all of them; `--no-build` to reuse binaries) |
| `gmake validate-reqs` | Validates the requirement files and their migration lineage |
| `gmake trace-check` | Runs the traceability gate (the exit status is the verdict) |
| `gmake prove-diff` | Compares the SPARK findings with `tools/proof_baseline/` and fails on a new one |
| `gmake coverage-test && gmake check-coverage` | Coverage with gnatcov, against the ratchet in `tools/coverage_baseline.json` (requires gnatcov) |
| `gmake ci-local-fast` | Runs the push subset of the CI workflow locally under `act` |
| `gmake format` | Reformats the Ada sources (requires `gnatformat`) |

Single-unit proofs: `tools/prove.sh --unit FILE`, or `gmake prove-unit
UNIT=<file.adb>`. `gmake help` lists every public target.

## Coding standard

The authoritative Ada standard is [`.opencode/ada-style-guide.md`](.opencode/ada-style-guide.md).
Its key rules:

- 3-space indentation, lines of at most 120 columns, no tabs, no double blank
  lines.
- Zero compiler messages: the libraries compile with `-gnatwe` (warnings are
  errors) in both Alire profiles.
- Use `String_Type` from the `anystrings` library for stored data. Never use
  `Ada.Strings.Unbounded` or the predefined `String` for stored data; the
  predefined `String` is acceptable only for local conversions.
- Constants in `ALL_CAPS_WITH_UNDERSCORES`, access types with a `_Ptr` suffix,
  exceptions with an `E_` prefix, interfaces with an `I_` prefix, abstract types
  with an `Abstract_` prefix.
- File names are lowercase with dashes and match the package hierarchy.
- Argument handling is by captured `Argument_Access` or `Flag_Access` handles
  only; never resolve an argument by name or index at run time (ADR-0015).
- SPARK units carry no defensive code: express a rule as a precondition, a
  subtype or a proved invariant, not as a runtime guard. Never add
  `pragma Assume`.
- Every source file starts with a licence header, in this form:

  ```ada
  -------------------------------------------------------------------------------
  --  Copyright (c) 2026 Aclida Contributors
  --  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
  -------------------------------------------------------------------------------
  ```

### Tests

- Add a test for each change. A bug fix comes with a regression test where one
  fits.
- Code that handles strings is validated on `standard` and `uxstring`, and on at
  least one wide backend (`wide_wide_string`). Run
  `libs/cli/tests/scripts/run-all-backends.sh` for the full set.
- Coverage must not fall below the ratchet, and the target is above 95 %.

### Documentation

- Update the guide and the reference for every API change.
- Record a significant architecture decision as an ADR: copy
  [`docs/adr/template.md`](docs/adr/template.md) and number it after the last
  ADR in `docs/adr/`.
- Framework diagnostics and message identifiers follow the
  [diagnostic message style guide](docs/contributing/diagnostic-messages.md).

## Commit messages

Use [Conventional Commits](https://www.conventionalcommits.org/):

```
type(scope): short description

Longer explanation if needed.
```

Types: `feat`, `fix`, `refactor`, `build`, `ci`, `chore`, `docs`, `style`,
`perf`, `test`.

## Pre-review gate

Run `gmake pre-review` on a clean, committed branch before asking for an independent review. It checks
the committed diff against `main` for the findings a script can see: commit subjects and sign-offs,
proof or coverage masking (`pragma Assume`, `SPARK_Mode => Off`, baseline edits), tests missing for a
source change or without their `--@covers` tag, requirement traceability, and gnatformat cleanliness.
Lines marked `NEEDS-EVIDENCE` are yours to run and report (the backend matrix, for instance). The Ada
checks look at `libs/**` only; `spikes/` is not checked. A masking construct already in a statement that you modify (say, a parameter added to a header with `SPARK_Mode => Off`) is a `NEEDS-EVIDENCE` note, not a failure; only added masking text fails. It does not build, test or prove: those stay
in the lot GATE. `gmake test-pre-review` tests the gate itself.

## Developer Certificate of Origin (DCO)

Contributions are accepted under the [Developer Certificate of Origin](DCO) 1.1. The project does not
use a Contributor License Agreement. By signing off a commit you certify the clauses of the
[`DCO`](DCO) file for that commit.

- Sign off every commit with `git commit -s`. The line added is:

  ```
  Signed-off-by: Your Name <you@example.com>
  ```

- The name and the address must match the commit author (`git config user.name` and
  `git config user.email`).
- Sign off with a known identity. As in the Linux kernel, anonymous contributions are not accepted.
- The sign-off does not change the licence: a contribution stays under the project licence.
- What the `DCO` check verifies, on pull requests only (`tools/ci/check_dco.sh`, run from the base branch):
  - every commit of the pull request that is not a merge must carry a `Signed-off-by` line whose name
    and address equal the commit author's name and address; the comparison ignores letter case;
  - merge commits (two or more parents) are not checked;
  - the check does not run on pushes, and it does not inspect the commit history before the base.
  The check fails and lists each commit that does not match.

To fix a missing sign-off:

- Last commit only: `git commit --amend -s --no-edit`.
- Every commit of the branch: `git rebase --signoff main`, then `git push --force-with-lease`.

## AI-assisted contributions

You may use generative-AI tools to write code, tests, and documentation. The full rules are in
[AI_POLICY.md](AI_POLICY.md). In short: a human opens the pull request and owns every line; substantial AI use
is declared in the pull request description, not in the commit messages; commits carry no AI trailer.

## Pull requests (collaborators)

Open the pull request against `main` with:

- a summary of the change and the related issue;
- the commands you ran (`alr build`, the test suite, the backends you touched);
- the result of `gmake validate-reqs`, `gmake trace-check` and
  `gmake prove-diff` when the change touches requirements, traceability or
  proved code;
- a `CHANGELOG.md` entry under `Unreleased` for a user-visible change.

## Code of conduct

Be respectful and inclusive. The project follows the
[Code of Conduct](CODE_OF_CONDUCT.md) (Contributor Covenant 2.1). Report a
conduct concern through the private channel described in
[SECURITY.md](SECURITY.md), never in a public issue or pull request.

## Questions

Ask in an issue. General questions belong in issues until a discussion space
is opened.
