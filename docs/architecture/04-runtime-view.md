# Runtime View

## Root_Command Entry Point (ADR-0013)

The recommended entry point for CLI applications uses Root_Command with a unified Run() function:

```
┌─────────────────────────────────────────────────────────────────┐
│                  Root_Command.Run() Flow                         │
│                      (ADR-0013)                                  │
└─────────────────────────────────────────────────────────────────┘

Application Start
     │
     ▼
┌─────────────────────────────────────────────────────────────────┐
│ PHASE 0: INITIALIZATION                                          │
│ ┌─────────────────────────────────────────────────────────────┐ │
│ │  1. Read arguments from Ada.Command_Line                    │ │
│ │  2. Check for --version early exit                          │ │
│ │  3. Register deferred help/version flags (conflict check)   │ │
│ │  4. Add help flags recursively to all subcommands           │ │
│ └─────────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────┘
     │
     ▼
┌─────────────────────────────────────────────────────────────────┐
│ DEFERRED FLAG CONFLICT RESOLUTION (FUNC-CMD-015)                 │
│                                                                  │
│   User defined -h?  ──Yes──► Built-in help uses -? fallback     │
│         │                                                        │
│        No                                                        │
│         │                                                        │
│         ▼                                                        │
│   Built-in help uses -h                                          │
│                                                                  │
│   (Same logic for -V/--version)                                 │
└─────────────────────────────────────────────────────────────────┘
     │
     ▼
  [Continue to Parsing Flow below]
```

## Parsing Flow (ADR-0007)

The CLI execution follows a clear separation between lexing and parsing (inspired by Clap's clap_lex):

```
┌──────────────────────────────────────────────────────────────────┐
│                      CLI Execution Flow                           │
│              (Lexer + Parser Architecture - ADR-0007)             │
└──────────────────────────────────────────────────────────────────┘

User Input: myapp --verbose clone https://repo.git -b main

     │
     ▼
┌─────────────────────────────────────────────────────────────────┐
│ PHASE 1: LEXICAL ANALYSIS (ADR-0012; SPARK Gold unit, ADR-0003) │
│ ┌─────────────┐                                                  │
│ │   Lexer     │  Tokenize input into typed tokens:              │
│ │   (POSIX)   │  [LongFlag("verbose"), Word("clone"),           │
│ │             │   Word("https://repo.git"), ShortFlag("b"),     │
│ │             │   Value("main")]                                │
│ │             │                                                  │
│ │             │  POSIX Guideline 5 support:                     │
│ │             │  -p1234 → ShortOption("p") + Value("1234")      │
│ │             │  -vp1234 → ShortFlag("v") + ShortOption("p")    │
│ │             │            + Value("1234")                       │
│ └─────────────┘                                                  │
│     Result<Token_Stream, Lexer_Error>  (ADR-0010)               │
└─────────────────────────────────────────────────────────────────┘
     │
     ▼
┌─────────────────────────────────────────────────────────────────┐
│ PHASE 2: PARSING (SPARK AoRTE target, ADR-0003)                  │
│ ┌─────────────┐                                                  │
│ │   Parser    │  Match tokens against command structure:        │
│ │             │  - Route "clone" to subcommand definition       │
│ │             │  - Bind --verbose to global flag                │
│ │             │  - Bind -b main to local option                 │
│ └─────────────┘                                                  │
│     Result<Parse_Tree, Parser_Error>  (ADR-0010)                │
└─────────────────────────────────────────────────────────────────┘
     │
     ▼
┌─────────────────────────────────────────────────────────────────┐
│ PHASE 3: TYPE CONVERSION (ADR-0008, ADR-0009; AoRTE target)     │
│ ┌─────────────┐                                                  │
│ │  Converter  │  Convert strings to typed values:               │
│ │   (Vaton)   │  - URL validated                                │
│ │             │  - Branch name as string                        │
│ └─────────────┘                                                  │
│     Result<Typed_Values, Conversion_Error>                      │
└─────────────────────────────────────────────────────────────────┘
     │
     ▼
┌─────────────────────────────────────────────────────────────────┐
│ PHASE 4: VALIDATION (SPARK AoRTE target, ADR-0003)               │
│ ┌─────────────┐                                                  │
│ │  Validator  │  Check semantic constraints:                    │
│ │             │  - Required arguments present                   │
│ │             │  - Mutually exclusive options                   │
│ │             │  - Relationship validation (FUNC-VAL-003)       │
│ └─────────────┘                                                  │
│     Result<Validated_Context, Validation_Error>                 │
└─────────────────────────────────────────────────────────────────┘
     │
     ▼
┌─────────────────────────────────────────────────────────────────┐
│ PHASE 5: EXECUTION (SPARK Silver)                                │
│ ┌─────────────┐                                                  │
│ │  Pre-Run    │  Execute pre-run hooks (FUNC-CMD-004)           │
│ │  Hooks      │                                                 │
│ └─────────────┘                                                  │
│        │                                                         │
│        ▼                                                         │
│ ┌─────────────┐                                                  │
│ │  Handler    │  Execute command callback (FUNC-CMD-009)        │
│ └─────────────┘                                                  │
│        │                                                         │
│        ▼                                                         │
│ ┌─────────────┐                                                  │
│ │  Post-Run   │  Execute post-run hooks (FUNC-CMD-004)          │
│ │  Hooks      │                                                 │
│ └─────────────┘                                                  │
└─────────────────────────────────────────────────────────────────┘
```

## Detailed Parsing Sequence

```
┌────────┐     ┌─────────┐     ┌────────┐     ┌───────────┐     ┌─────────┐
│  User  │     │ Command │     │ Parser │     │ Validator │     │ Handler │
└───┬────┘     └────┬────┘     └───┬────┘     └─────┬─────┘     └────┬────┘
    │               │              │                │                │
    │  Execute()    │              │                │                │
    │──────────────►│              │                │                │
    │               │              │                │                │
    │               │ Parse(args)  │                │                │
    │               │─────────────►│                │                │
    │               │              │                │                │
    │               │              │ Tokenize       │                │
    │               │              │────────┐       │                │
    │               │              │        │       │                │
    │               │              │◄───────┘       │                │
    │               │              │                │                │
    │               │              │ Match command  │                │
    │               │              │────────┐       │                │
    │               │              │        │       │                │
    │               │              │◄───────┘       │                │
    │               │              │                │                │
    │               │              │ Validate(vals) │                │
    │               │              │───────────────►│                │
    │               │              │                │                │
    │               │              │     Result     │                │
    │               │              │◄───────────────│                │
    │               │              │                │                │
    │               │ Parse_Result │                │                │
    │               │◄─────────────│                │                │
    │               │              │                │                │
    │               │ Run_Hooks(Pre)                │                │
    │               │────────────────────────────────────────────────►
    │               │                               │                │
    │               │ Handler(context)              │                │
    │               │────────────────────────────────────────────────►
    │               │                               │                │
    │               │ Run_Hooks(Post)               │                │
    │               │────────────────────────────────────────────────►
    │               │              │                │                │
    │    Output     │              │                │                │
    │◄──────────────│              │                │                │
    │               │              │                │                │
```

## Help Generation Flow

```
Help Request: myapp clone --help

     │
     ▼
┌─────────────┐
│  Router     │  Find "clone" command
└─────────────┘
     │
     ▼
┌─────────────┐
│    Help     │  Traverse command tree
│  Generator  │
└─────────────┘
     │
     ├──────────────┬──────────────┬──────────────┐
     ▼              ▼              ▼              ▼
┌─────────┐  ┌─────────────┐  ┌─────────┐  ┌───────────┐
│ Command │  │ Options &   │  │Arguments│  │  Examples │
│  Info   │  │   Flags     │  │         │  │           │
└─────────┘  └─────────────┘  └─────────┘  └───────────┘
     │              │              │              │
     └──────────────┴──────────────┴──────────────┘
                           │
                           ▼
                    ┌─────────────┐
                    │  Formatter  │  Apply template
                    └─────────────┘
                           │
                           ▼
                    ┌─────────────┐
                    │   Output    │
                    └─────────────┘
```

## SPARK Verification Boundaries

The verification ladder of [ADR-0003](../adr/0003-spark-gold-target.md) sets
the targets; the proof state is tracked outside this page.

```
┌─────────────────────────────────────────────────────────────────┐
│                SPARK Verification Ladder (ADR-0003)              │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  Gold — functional correctness, designated core units only      │
│    • Lexer first (Aclida.CLI.Parsing.Lexer)                      │
│    • The list of Gold units is owned by Track 3 of               │
│      docs/plans/2026-10-05-pre-release-verification.md          │
│                                                                  │
│  AoRTE (SPARK Silver) — blanket target on libs/cli               │
│    • Every unit: proven absence of run-time errors               │
│                                                                  │
│  Non-SPARK (Ada only)                                            │
│    • User-provided command handlers                              │
│    • Third-party code in the closure (anystrings back ends)     │
│    • I/O operations (terminal sinks, shell completion output)   │
│                                                                  │
│  Hygiene: no pragma Assume, no suppressed checks; unproved      │
│  checks are reported as proof debt.                             │
└─────────────────────────────────────────────────────────────────┘
```

Proof runs crate by crate (`tools/prove.sh`, `gmake prove`). `libs/cli` does
not pass GNATprove yet: SPARK legality errors stop it before any proof (KI-039
in [known-issues.md](../known-issues.md)).

## Error Handling Flow (ADR-0010)

Error handling uses Result types throughout, avoiding exceptions in SPARK-verified code:

```
Invalid Input: myapp clone --branc main

     │
     ▼
┌─────────────────────────────────────────────────────────────────┐
│ Lexer                                                            │
│   Returns: Ok(Token_Stream)  -- Lexing succeeds                 │
│   "--branc" tokenized as LongFlag("branc")                      │
└─────────────────────────────────────────────────────────────────┘
     │
     ▼
┌─────────────────────────────────────────────────────────────────┐
│ Parser                                                           │
│   Returns: Err(Parser_Error{                                     │
│     kind: Unknown_Option,                                       │
│     token: "branc",                                             │
│     position: 3,                                                │
│     context: "clone"                                            │
│   })                                                            │
└─────────────────────────────────────────────────────────────────┘
     │
     ▼
┌─────────────────────────────────────────────────────────────────┐
│ Suggestion Engine (FUNC-VAL-004)                                 │
│   Calculate Levenshtein distance for known options              │
│   Find "--branch" (distance=1)                                  │
│   Attach suggestion to error                                    │
└─────────────────────────────────────────────────────────────────┘
     │
     ▼
┌─────────────────────────────────────────────────────────────────┐
│ Error Formatter (FUNC-VAL-005)                                   │
│                                                                  │
│   error: unknown option '--branc'                               │
│                                                                  │
│   Did you mean '--branch'?                                      │
│                                                                  │
│   Usage: myapp clone [OPTIONS] <repo>                           │
│                                                                  │
│   For more info: myapp clone --help                             │
└─────────────────────────────────────────────────────────────────┘
```

### Result Type Propagation

```ada
-- Each phase returns a Result type (ADR-0010)
Tokens : constant Lexer_Result := Lexer.Tokenize (Args);
if Tokens.Is_Err then
   return Err (Convert_Lexer_Error (Tokens.Unwrap_Err));
end if;

Parse_Tree : constant Parser_Result := Parser.Parse (Tokens.Unwrap, Cmd);
if Parse_Tree.Is_Err then
   return Err (Convert_Parser_Error (Parse_Tree.Unwrap_Err));
end if;

-- Chain continues through conversion and validation...
```

## Context Propagation

```
Root Command Context
┌────────────────────────────────────────┐
│ Global Options: --verbose, --config    │
│ Environment: APP_TOKEN, APP_CONFIG     │
│ Config File: ~/.myapp/config.yaml      │
└────────────────────────────────────────┘
            │
            │ Inherited
            ▼
Sub-Command Context (clone)
┌────────────────────────────────────────┐
│ Parent Context: (reference)            │
│ Local Options: --branch, --depth       │
│ Arguments: repository                  │
└────────────────────────────────────────┘
            │
            │ Passed to
            ▼
Handler Function (captured handles, ADR-0015)
┌────────────────────────────────────────┐
│ Verbose_Flag.Is_Set           → True   │
│ Strings.Get_Value (Branch_Opt) → "main"│
│ Strings.Get_Value (Repo_Arg)  → URL    │
│ (no lookup by name or index)           │
└────────────────────────────────────────┘
```

Handlers read values through the handles captured when the arguments were
declared, never by name or index (ADR-0015); see
`libs/cli/examples/hello_world/src/hello_world_handler.adb`.

## Performance Considerations

### Lazy Initialization

```
Application Start
     │
     ▼
┌─────────────────────────────────────────┐
│ Only parse command tree structure       │
│ (No I/O, no config file reading)        │
└─────────────────────────────────────────┘
     │
     │ When needed
     ▼
┌─────────────────────────────────────────┐
│ Load config file (only if option not    │
│ provided via command line)              │
└─────────────────────────────────────────┘
     │
     │ When needed
     ▼
┌─────────────────────────────────────────┐
│ Generate help (only if --help passed)   │
└─────────────────────────────────────────┘
```

### Memory Management

- Command tree built once, reused
- Parsed values allocated only when needed
- String interning for common values
- No dynamic allocation in SPARK core
