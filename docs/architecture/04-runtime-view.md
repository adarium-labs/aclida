# Runtime View

## Root_Command Entry Point (ADR-0013)

The recommended entry point for CLI applications uses Root_Command with a unified Run() function:

```mermaid
flowchart TD
    Start(["Application Start: Root_Command.Run (ADR-0013)"])
    subgraph Phase0["PHASE 0: INITIALIZATION"]
        I1["1. Read arguments from Ada.Command_Line"]
        I2["2. Check for --version early exit"]
        I3["3. Register deferred help/version flags (conflict check)"]
        I4["4. Add help flags recursively to all subcommands"]
        I1 --> I2 --> I3 --> I4
    end
    subgraph Deferred["DEFERRED FLAG CONFLICT RESOLUTION (FUNC-CMD-015)"]
        Q{"User defined -h?"}
        Fallback["Built-in help uses -? fallback"]
        Normal["Built-in help uses -h"]
        Same["Same logic for -V/--version"]
        Q -->|"Yes"| Fallback
        Q -->|"No"| Normal
    end
    Start --> Phase0 --> Deferred
    Deferred --> Next["Continue to the parsing flow below"]
```

## Parsing Flow (ADR-0007)

The CLI execution follows a clear separation between lexing and parsing (inspired by Clap's clap_lex):

```mermaid
flowchart TD
    Input["User input: myapp --verbose clone https://repo.git -b main"]
    subgraph P1["PHASE 1: LEXICAL ANALYSIS (ADR-0012; SPARK Gold unit, ADR-0003)"]
        Lexer["Lexer (POSIX): tokenize into typed tokens<br/>LongFlag verbose, Word clone, Word https://repo.git, ShortFlag b, Value main<br/>POSIX Guideline 5: -p1234 gives ShortOption p + Value 1234;<br/>-vp1234 gives ShortFlag v + ShortOption p + Value 1234"]
        LexRes["Result: Token_Stream or Lexer_Error (ADR-0010)"]
        Lexer --> LexRes
    end
    subgraph P2["PHASE 2: PARSING (SPARK AoRTE target, ADR-0003)"]
        Parser["Parser: match tokens against the command structure<br/>route clone to its subcommand, bind --verbose to the global flag, bind -b main to the local option"]
        PR["Result: Parse_Tree or Parser_Error (ADR-0010)"]
        Parser --> PR
    end
    subgraph P3["PHASE 3: TYPE CONVERSION (ADR-0008, ADR-0009; AoRTE target)"]
        Conv["Converter (Vaton): strings to typed values<br/>URL validated, branch name as string"]
        CR["Result: Typed_Values or Conversion_Error"]
        Conv --> CR
    end
    subgraph P4["PHASE 4: VALIDATION (SPARK AoRTE target, ADR-0003)"]
        Val["Validator: required arguments present, mutually exclusive options, relationship validation (FUNC-VAL-003)"]
        VR["Result: Validated_Context or Validation_Error"]
        Val --> VR
    end
    subgraph P5["PHASE 5: EXECUTION (SPARK Silver)"]
        Pre["Pre-handler hooks (On_Pre_Handler, FUNC-CMD-004)"]
        Handler["Handler: command callback (FUNC-CMD-009)"]
        Post["Post-handler hooks (On_Post_Handler, FUNC-CMD-004)"]
        Pre --> Handler --> Post
    end
    Input --> P1 --> P2 --> P3 --> P4 --> P5
```

## Detailed Parsing Sequence

```mermaid
sequenceDiagram
    participant User
    participant Command
    participant Parser
    participant Validator
    participant Handler
    User->>Command: Execute()
    Command->>Parser: Parse(args)
    Parser->>Parser: Tokenize
    Parser->>Parser: Match command
    Parser->>Validator: Validate(vals)
    Validator-->>Parser: Result
    Parser-->>Command: Parse_Result
    Command->>Handler: Run_Hooks(Pre)
    Command->>Handler: Handler(context)
    Command->>Handler: Run_Hooks(Post)
    Command-->>User: Output
```

## Help Generation Flow

```mermaid
flowchart TD
    Request["Help request: myapp clone --help"]
    Router["Router: find the clone command"]
    Builder["Help.Builder: traverse the command tree, build the help IR"]
    Info["Command info"]
    Opts["Options and flags"]
    Args["Arguments"]
    Examples["Examples"]
    Renderer["Help.Renderer: lay out the sections"]
    Output["Output"]
    Request --> Router --> Builder
    Builder --> Info
    Builder --> Opts
    Builder --> Args
    Builder --> Examples
    Info --> Renderer
    Opts --> Renderer
    Args --> Renderer
    Examples --> Renderer
    Renderer --> Output
```

Corrected (Track 2 W5): the former "Help Generator" and template "Formatter"
are `Help.Builder` and `Help.Renderer`; the template types were deleted
(A20).

## SPARK Verification Boundaries

The verification ladder of [ADR-0003](../adr/0003-spark-gold-target.md) sets
the targets; the proof state is tracked outside this page.

```mermaid
flowchart TB
    Gold["Gold: functional correctness, designated core units only<br/>Lexer first (Aclida.CLI.Parsing.Lexer)<br/>The list of Gold units is owned by Track 3 of docs/plans/2026-10-05-pre-release-verification.md"]
    Silver["AoRTE (SPARK Silver): blanket target on libs/cli<br/>Every unit: proven absence of run-time errors"]
    NonSpark["Non-SPARK (Ada only)<br/>User-provided command handlers<br/>Third-party code in the closure (none for text since ADR-0045)<br/>I/O operations (terminal sinks, shell completion output)"]
    Hygiene["Hygiene: no pragma Assume, no suppressed checks; unproved checks are reported as proof debt"]
    Gold --- Silver --- NonSpark --- Hygiene
```

Proof runs crate by crate (`tools/prove.sh`, `gmake prove`). `libs/cli` does
not pass GNATprove yet: SPARK legality errors stop it before any proof (KI-039
in [known-issues.md](../known-issues.md)).

## Error Handling Flow (ADR-0010)

Error handling uses Result types throughout, avoiding exceptions in SPARK-verified code:

```mermaid
flowchart TD
    Input["Invalid input: myapp clone --branc main"]
    Lexer["Lexer<br/>Returns Ok(Token_Stream): lexing succeeds<br/>--branc tokenized as LongFlag branc"]
    Parser["Parser<br/>Returns Err(Parser_Error): kind Unknown_Option, token branc, position 3, context clone"]
    Suggest["Suggestion engine (FUNC-VAL-004)<br/>Levenshtein distance over the known options<br/>finds --branch (distance 1), attaches it to the error"]
    Format["Diagnostic renderer (FUNC-VAL-005, ADR-0030)<br/>error: unknown option '--branc'<br/>the quoted command line with a caret span<br/>= help: a similar option exists: '--branch'"]
    Input --> Lexer --> Parser --> Suggest --> Format
```

Corrected (Track 2 W5): the diagnostic format is the ADR-0030 one; the
former "Did you mean" / "Usage" / "For more info" lines are not printed.

### Result Type Propagation

```ada
-- Each phase returns a Result type (ADR-0010)
Tokens : constant Lexer_Result := Lexer.Tokenize_Args_Leveled (Args, Defs, Levels);
if Tokens.Is_Err then
   return Err (Convert_Lexer_Error (Tokens.Unwrap_Err));
end if;

Parse_Tree : constant Parser_Result := Parser.Parse_With_Options (Tokens.Unwrap, Options, Mode);
if Parse_Tree.Is_Err then
   return Err (Convert_Parser_Error (Parse_Tree.Unwrap_Err));
end if;

-- Chain continues through conversion and validation...
```

## Context Propagation

```mermaid
flowchart TD
    RootCtx["Root command context<br/>Global options: --verbose, --config<br/>Environment: APP_TOKEN, APP_CONFIG<br/>Config file: ~/.myapp/config.yaml"]
    SubCtx["Sub-command context (clone)<br/>Parent context: reference<br/>Local options: --branch, --depth<br/>Arguments: repository"]
    Handler["Handler function (captured handles, ADR-0015)<br/>Args.Get_Flag (Verbose_Flag) is True<br/>Strings.Get_Value (Branch_Opt) is main<br/>Strings.Get_Value (Repo_Arg) is the URL<br/>no lookup by name or index"]
    RootCtx -->|"Inherited"| SubCtx
    SubCtx -->|"Passed to"| Handler
```

Handlers read values through the handles captured when the arguments were
declared, never by name or index (ADR-0015); see
`libs/cli/examples/hello_world/src/hello_world_handler.adb`.

## Performance Considerations

### Lazy Initialization

```mermaid
flowchart TD
    Start["Application Start"]
    Tree["Only parse the command tree structure<br/>no I/O, no config file reading"]
    Config["Load the config file<br/>only if the option is not given on the command line"]
    Help["Generate help<br/>only if --help is passed"]
    Start --> Tree
    Tree -->|"When needed"| Config
    Config -->|"When needed"| Help
```

### Memory Management

- Command tree built once, reused
- Parsed values allocated only when needed
- String interning for common values
- No dynamic allocation in SPARK core
