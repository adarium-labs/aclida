# Runtime View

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
│ PHASE 1: LEXICAL ANALYSIS (SPARK Gold)                          │
│ ┌─────────────┐                                                  │
│ │   Lexer     │  Tokenize input into typed tokens:              │
│ │             │  [LongFlag("verbose"), Word("clone"),           │
│ │             │   Word("https://repo.git"), ShortFlag("b"),     │
│ │             │   Value("main")]                                │
│ └─────────────┘                                                  │
│     Result<Token_Stream, Lexer_Error>  (ADR-0010)               │
└─────────────────────────────────────────────────────────────────┘
     │
     ▼
┌─────────────────────────────────────────────────────────────────┐
│ PHASE 2: PARSING (SPARK Gold)                                    │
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
│ PHASE 3: TYPE CONVERSION (SPARK Gold - ADR-0008, ADR-0009)      │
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
│ PHASE 4: VALIDATION (SPARK Gold)                                 │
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

```
┌─────────────────────────────────────────────────────────────────┐
│                    SPARK Verification Levels                     │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌───────────────────────────────────────────────────────────┐  │
│  │ SPARK GOLD - Functional Correctness Proofs                 │  │
│  │                                                            │  │
│  │  • Lexer: All tokens extracted, no input loss              │  │
│  │  • Parser: Parse tree correctness                          │  │
│  │  • Type Conversion (Vaton): No overflow, valid results     │  │
│  │  • Validation: Constraint satisfaction                     │  │
│  │  • Result Types: Success/failure correctness               │  │
│  │                                                            │  │
│  │  Packages: Aclida.CLI.Internal.Lexer                       │  │
│  │            Aclida.CLI.Internal.Parser                       │  │
│  │            Aclida.CLI.Types.*                               │  │
│  │            Aclida.Results                                   │  │
│  │            Aclida.Conversion                                │  │
│  └───────────────────────────────────────────────────────────┘  │
│                                                                  │
│  ┌───────────────────────────────────────────────────────────┐  │
│  │ SPARK SILVER - Absence of Runtime Errors (AoRTE)           │  │
│  │                                                            │  │
│  │  • Help Generator: No buffer overflow                      │  │
│  │  • Error Formatter: Safe string operations                 │  │
│  │  • Command Execution: No unhandled exceptions              │  │
│  │  • Hooks: Safe callback invocation                         │  │
│  │                                                            │  │
│  │  Packages: Aclida.CLI.Help                                  │  │
│  │            Aclida.CLI.Commands                              │  │
│  │            Aclida.CLI.Internal.Executor                     │  │
│  └───────────────────────────────────────────────────────────┘  │
│                                                                  │
│  ┌───────────────────────────────────────────────────────────┐  │
│  │ Non-SPARK (Ada only)                                       │  │
│  │                                                            │  │
│  │  • User-provided callbacks                                 │  │
│  │  • External library integrations                           │  │
│  │  • I/O operations (file config, shell completion output)   │  │
│  └───────────────────────────────────────────────────────────┘  │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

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
Handler Function
┌────────────────────────────────────────┐
│ context.Get_Option("verbose")  → True  │
│ context.Get_Option("branch")   → "main"│
│ context.Get_Argument("repo")   → URL   │
│ context.Get_Root_Option("config") → ..│
└────────────────────────────────────────┘
```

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
