# Use Applicative Pattern for Parser Composition

* Status: superseded
* Deciders: Project maintainers
* Date: 2025-12-03; retired 2026-10-06
* Superseded by: ADR-0007 (parsing), ADR-0013 (command definition)

## Tombstone

This decision chose an optparse-applicative style parser: parsers as composable
data, traversed statically to produce help. It was never implemented.

What was built instead:

* Parsing is a two-phase lexer and parser that consumes tokens in sequence
  (`libs/cli/src/aclida-cli-parsing-parser.ads`, "Consume tokens sequentially
  from lexer output") — see [ADR-0007](0007-lexer-parser-architecture.md).
* Commands are declared through the `Root_Command` builder and the typed
  argument factories (`New_Root_Command` in
  `libs/cli/src/aclida-cli-commands-root_command.ads`); help is rendered from
  that registered command model — see [ADR-0013](0013-root-command-entry-point.md).
