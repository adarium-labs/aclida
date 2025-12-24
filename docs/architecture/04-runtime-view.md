# Runtime View

## Parsing Flow

```
┌──────────────────────────────────────────────────────────────────┐
│                      CLI Execution Flow                           │
└──────────────────────────────────────────────────────────────────┘

User Input: myapp --verbose clone https://repo.git -b main

     │
     ▼
┌─────────────┐
│  Tokenizer  │  Split into tokens: ["--verbose", "clone", ...]
└─────────────┘
     │
     ▼
┌─────────────┐
│  Router     │  Match "clone" to sub-command
└─────────────┘
     │
     ▼
┌─────────────┐
│  Parser     │  Parse arguments per command definition
└─────────────┘
     │
     ▼
┌─────────────┐
│  Validator  │  Check types, ranges, required fields
└─────────────┘
     │
     ▼
┌─────────────┐
│  Pre-Run    │  Execute pre-run hooks
│  Hooks      │
└─────────────┘
     │
     ▼
┌─────────────┐
│  Handler    │  Execute command handler with parsed values
└─────────────┘
     │
     ▼
┌─────────────┐
│  Post-Run   │  Execute post-run hooks
│  Hooks      │
└─────────────┘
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

## Error Handling Flow

```
Invalid Input: myapp clone --branc main

     │
     ▼
┌─────────────┐
│   Parser    │  Unknown option "--branc"
└─────────────┘
     │
     ▼
┌─────────────┐
│  Suggestion │  Calculate Levenshtein distance
│   Engine    │  Find "--branch" (distance=1)
└─────────────┘
     │
     ▼
┌─────────────────────────────────────────┐
│  Error Message                          │
│                                         │
│  error: unknown option '--branc'        │
│                                         │
│  Did you mean '--branch'?               │
│                                         │
│  Usage: myapp clone [OPTIONS] <repo>    │
│                                         │
│  For more info: myapp clone --help      │
└─────────────────────────────────────────┘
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
