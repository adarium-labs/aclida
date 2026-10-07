# POSIX Short Option Syntax Compliance

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-01-07; amended 2026-10-06 (per-level tokenization mode)
* Amended by: ADR-0030 (third, per-level tokenization mode)

## Context and Problem Statement

POSIX Utility Syntax Guidelines define standard behaviors for short options that many users expect. Guideline 5 specifies that option-arguments may be attached directly to options without whitespace (e.g., `-ofile`). How should Aclida handle these POSIX conventions while maintaining unambiguous parsing?

## Decision Drivers

* User expectations from POSIX-compliant tools (tar, grep, etc.)
* Combined short flags are common (`-xvf` = `-x -v -f`)
* Options with attached values need distinction from combined flags
* Numeric options create ambiguity (`-12` could be flags `-1 -2` or option `-1` with value `2`)
* Related requirements: FUNC-PARSE-017, FUNC-PARSE-018, FUNC-PARSE-019

## Considered Options

* Reject POSIX attached values (require space separation only)
* Heuristic-based parsing (guess based on patterns)
* Option-definition-aware parsing (use definitions to disambiguate)
* Strict mode only (no combined options)

## Decision Outcome

Chosen option: "Option-definition-aware parsing", using registered option definitions to determine whether each character in a combined short option string is a flag or a value-requiring option. This enables unambiguous POSIX compliance.

### Positive Consequences

* Full POSIX Guideline 5 compliance
* Unambiguous parsing of `-vp1234` (flag v + option p with value "1234")
* Numeric options work correctly when defined
* Familiar syntax for users of POSIX tools

### Negative Consequences

* Lexer needs option definitions for precise tokenization
* Several tokenization modes (heuristic, option-aware, and the per-level mode added by ADR-0030)
* More complex than space-only separation
* Users must understand the distinction

## Supported Syntax Patterns

### Attached Values (POSIX Guideline 5)

```
-ovalue      Option -o with attached value "value"
-p1234       Option -p with attached value "1234"
--port=3000  Long option with = attachment
```

### Combined Short Options

```
-abc         Three flags: -a, -b, -c (if all are flags)
-vp1234      Flag -v, then option -p with value "1234"
-abcovalue   Flags -a, -b, -c, option -o with value "value"
```

### Space-Separated Values

```
-o value     Option -o with space-separated value
-p 3000      Option -p with space-separated value
--port 3000  Long option with space-separated value
```

## Tokenization Modes

### Heuristic Mode (Tokenize, Tokenize_Args)

Used when option definitions are unavailable:
- Alphabetic strings after `-` are treated as combined flags
- Numeric suffix is treated as potential attached value
- May be ambiguous for numeric options

### Option-Aware Mode (Tokenize_Args_With_Options)

Used when option definitions are available:
- Each character checked against known flags vs value-requiring options
- Unambiguous tokenization based on definitions
- Required for numeric option support

### Per-Level Mode (Tokenize_Args_Leveled)

Added by ADR-0030 (§ Classification per command level); this is the mode
`Root_Command.Run` uses (`libs/cli/src/aclida-cli-commands-root_command.adb`):
- Same character-by-character rules as the option-aware mode
- Each argv element is read with the definitions visible at its command level
  (the command's own options, the inherited options of its ancestors, and the
  built-ins of that level), given as a `Leveled_Option_Def_Array` and a
  `Level_Array` (`libs/cli/src/aclida-cli-parsing-lexer.ads`)
- Every token records its command level, so the same short name can be a
  flag at one level and a value-taking option at another

## Valid Short Option Characters

Per POSIX, visible ASCII characters (33-126) are valid except:
- `-` (conflicts with long option prefix)
- `:` (used in option string syntax)
- `;` (shell command separator)

This enables special options like `-?`, `-@`, `-+`, `-#`, `-!`.

## Links

* POSIX Utility Syntax Guidelines: https://pubs.opengroup.org/onlinepubs/9699919799/basedefs/V1_chap12.html
* Related to: FUNC-PARSE-017, FUNC-PARSE-018, FUNC-PARSE-019, FUNC-PARSE-021
* Implemented in: `Aclida.CLI.Parsing.Lexer`
* Depends on: ADR-0007 (Lexer-Parser Architecture)
* Related to: ADR-0030 (per-level tokenization)
