# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Initial project structure
- Documentation framework (StrictDoc, MADR, arc42, Diátaxis)
- Requirements specification
- Architecture Decision Records
- User guide structure
- Built-in `help` and `version` sub-commands are registered only on a root
  that declares a sub-command of its own, matching clap/cobra/commander.js
- Per-command built-in `--help` definitions on every Run, with stable help and
  version flag handles and a per-level resolved spelling
- Per-crate toolchain policy (`tools/toolchain.expected`, KI-042); the whole
  library family is validated on GNAT 15.1.2
- `tools/stack_limit.sh` raises the stack limit inside the scripts (KI-037)

### Changed
- A crate created with `alr init` builds against `aclida_cli` without adding
  `-gnat2022`: the library exports it through its Alire environment (W5-Q5)
- The mutual-exclusion diagnostic uses `cannot be used together`, matching the
  diagnostic style guide
- Environment-variable type markers in help use the placeholder roles
- `docs/contributing/diagnostic-messages.md` is a contributor rule set

### Deprecated
- Nothing yet

### Removed
- The framework no longer advertises `help` and `version` sub-commands on a
  leafless root, nor copies the whole command registry in the help path

### Fixed
- A reader that closes the output pipe (`prog | head -1`) is a lost reader,
  not an error: the sink stops writing, prints no diagnostic, and the run
  exits 141 (128 + SIGPIPE) (llr_39_nfr.8, first GitHub CI run)
- Any other stdout/stderr write failure (a full disk on `app > out.json`, an
  I/O error, an EBADF) is reported instead of being mistaken for a lost
  reader: a diagnostic names the stream and the OS error, and the run fails
  (llr_39_nfr.9). The standard streams are now written by one C call that
  also captures the errno of a failure, compiled with `aclida_terminal`
  (llr_39_nfr.10), so a stale errno can never silence a real error. Before
  every framework write the application's `Ada.Text_IO` buffers (all three
  flavours, both streams) are flushed, so a handler's buffered line cannot
  appear after a framework diagnostic. A flush that loses the application's
  buffered bytes on a live stream is reported rather than silent
- KI-037: the help path no longer builds a ~9 MB registry copy in its frame;
  the internal `Copy_Registry` seam fills the heap record in place
- FG-9: `checkout-siblings.sh` links next to the requested worktree
- FG-5/FG-6/FG-7: requirement gaps and the W-RS3 warning on `llr_1_cmd.17`
- Follow-up B: stale `showcase_app`/`doc_producer_demo` docgen fixtures
- Follow-up C: the mutual-exclusion msgid no longer uses the modal "may"

### Security
- Nothing yet

## [0.1.0] - TBD

### Added
- Core CLI parsing (Phase 1)
- Command definition API
- Argument and option handling
- Help generation
- Error messages with suggestions

---

[Unreleased]: https://github.com/adarium/aclida/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/adarium/aclida/releases/tag/v0.1.0
