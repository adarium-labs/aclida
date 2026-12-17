-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Engine - Shell-Agnostic Completion Engine
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Shell-agnostic completion engine for generating TAB-completion candidates.
--
--  @description
--  This package provides the core logic for computing completion candidates
--  given a partial command line. It is shell-agnostic: it works with the
--  command registry, execution engine, and argument definitions to determine
--  what the user might be trying to type.
--
--  **Key operations:**
--    - Generate_Completions: Main entry point — takes partial words and
--      cursor position, returns candidates with directives
--    - Resolve_Partial_Command: Walk words to find the deepest matching
--      command in the registry
--    - Get_Option_Completions: List available options for a command
--    - Get_Subcommand_Completions: List available subcommands
--
--  This package depends on Arguments and Command (unlike the parent
--  Aclida.CLI.Completion which is types-only). The separation avoids
--  circular dependencies: Arguments withs Completion (types), and this
--  Engine child withs Arguments back.
--
--  Requirements Coverage:
--    - FUNC-SHELL-004: Script generation (engine supports __complete) @relation(FUNC-SHELL-004)
--    - FUNC-SHELL-005: Runtime completion candidates @relation(FUNC-SHELL-005)
--    - FUNC-SHELL-006: Custom completion providers @relation(FUNC-SHELL-006)
--    - FUNC-SHELL-007: Value hints @relation(FUNC-SHELL-007)
--    - FUNC-SHELL-014: Already-used options excluded unless Repeatable @relation(FUNC-SHELL-014)
--    - FUNC-SHELL-015: Inherited-option resolution for nested chains @relation(FUNC-SHELL-015)
--    - FUNC-SHELL-017: Completion_Context constructible from unit tests @relation(FUNC-SHELL-017)
--    - FUNC-SHELL-020: Delimited, attached and optional values @relation(FUNC-SHELL-020)
--    - REQ-TOPIC-008: Topics are valid completion targets, annotated
--      with a "(topic)" description suffix @relation(REQ-TOPIC-008)
--
--  Architecture:
--    - ADR-0014: Shell Completion Architecture
--
--  External Effects: None (pure computation, no I/O)
--  Thread Safety: Thread-safe (no mutable state)
--  SPARK Status: Not SPARK (uses access types from Arguments)

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Occurrences;
with Aclida.Containers.String_Vectors;

package Aclida.CLI.Completion.Engine is

   ---------------------------------------------------------------------------
   --  Argument Lookup Callback
   ---------------------------------------------------------------------------

   --  Callback type for resolving option long names to rich Argument_Access
   --  metadata. The completion engine uses this to access completion providers
   --  and value hints stored on argument objects in Root_Command.Custom_Args.
   --
   --  @param Long_Name The option's long name (without "--" prefix)
   --  @return The Argument_Access for the option, or null if not found
   type Argument_Lookup_Access is
     access function (Long_Name : String_Type) return Aclida.CLI.Arguments.Nullable_Argument_Access;

   --  Callback type for resolving the positional argument that receives the
   --  Index-th positional word (1-based) of a command: the Index-th declared
   --  positional, or the last one when it is variadic; null when none.
   --  @relation(FUNC-SHELL-019)
   type Positional_Lookup_Access is
     access function
       (Command_Id : Aclida.CLI.Command.Command_Id; Index : Positive)
        return Aclida.CLI.Arguments.Nullable_Argument_Access;

   ---------------------------------------------------------------------------
   --  Main Completion Function
   ---------------------------------------------------------------------------

   --  Generate completion candidates for a partial command line.
   --
   --  This is the main engine entry point, called by Handle_Complete
   --  (the __complete hidden subcommand handler). It walks the partial
   --  command line, determines context, and returns matching candidates.
   --
   --  Algorithm:
   --  0. Normalise the words: bash splits --tag=a,b into --tag, =, a,b
   --     (COMP_WORDBREAKS); the engine re-joins them and records how the
   --     shell holds the cursor word (whole, after '=', '=' only) so that
   --     candidates are re-spelled for it (FUNC-SHELL-020)
   --  1. Walk Words(1..Cursor-1) to resolve the deepest matching command
   --  2. Analyze context: what is the cursor word expecting?
   --  3. Generate candidates based on context (subcommands, options, values)
   --  4. Filter candidates by prefix match against Words(Cursor); an
   --     attached value (--name=<partial>) and a delimited value complete
   --     the part after the last declared delimiter, prefixed with what
   --     precedes it; a bare optional-value option does not expect a value
   --     in the next word (FUNC-SHELL-020)
   --  5. Return Completion_Result with candidates and directive
   --
   --  @param Registry The command registry containing all commands
   --  @param Root_Id The root command ID
   --  @param Words The partial command line split into words
   --  @param Cursor The 1-based index of the word being completed
   --  @param Argument_Lookup Optional callback to resolve option names to
   --    rich Argument_Access metadata (providers, hints). If null, the engine
   --    cannot invoke custom completion providers or value hints.
   --  @param Default_Policy The root command's default occurrence policy
   --    (Root_Command.Get_Default_Occurrence_Policy); decides whether an
   --    already-used option/flag without an explicit policy is still offered
   --    (FUNC-SHELL-014).  Defaults to the framework default Single.
   --  @param Positional_Lookup Optional callback resolving the positional
   --    expected at the cursor; when null, no positional candidates.
   --  @return Completion candidates with shell directives
   --  @relation(FUNC-SHELL-005) @relation(FUNC-SHELL-014) @relation(FUNC-SHELL-019) @relation(FUNC-SHELL-020)
   function Generate_Completions
     (Registry          : Aclida.CLI.Command.Command_Registry;
      Root_Id           : Aclida.CLI.Command.Command_Id;
      Words             : Aclida.Containers.String_Vectors.Vector;
      Cursor            : Positive;
      Argument_Lookup   : Argument_Lookup_Access := null;
      Default_Policy    : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single;
      Positional_Lookup : Positional_Lookup_Access := null) return Completion_Result
   with Pre => Cursor <= Natural (Aclida.Containers.String_Vectors.Length (Words));

   ---------------------------------------------------------------------------
   --  Completion State
   ---------------------------------------------------------------------------

   --  Describes what the cursor position is expecting next.
   --  Used internally to determine which candidates to generate.
   type Completion_State is
     (Expecting_Subcommand,    --  Next word could be a subcommand name
      Expecting_Option_Value,  --  Next word is the value for the previous option
      Expecting_Positional,    --  Next word is a positional argument
      Expecting_Any);          --  Could be option or positional (e.g., after --)

   ---------------------------------------------------------------------------
   --  Completion Context
   ---------------------------------------------------------------------------

   --  Value describing the completion analysis for the cursor position: the
   --  completion state, the resolved command, the current option, and the
   --  consumed positional count.
   --
   --  The record is public and fully constructible from unit tests,
   --  independent of Analyze_Context, enabling each candidate generator to
   --  be exercised in isolation (FUNC-SHELL-017).
   --
   --  @relation(FUNC-SHELL-017)
   type Completion_Context is record
      --  What the cursor position is expecting next.
      State : Completion_State;

      --  The deepest resolved command for this completion.
      Command_Id : Aclida.CLI.Command.Command_Id;

      --  The option whose value is being completed; null if not mid-option.
      Current_Option : Aclida.CLI.Arguments.Nullable_Argument_Access;

      --  Number of positional arguments consumed so far.
      Position_Index : Natural;
   end record;

private

   ---------------------------------------------------------------------------
   --  Command Resolution
   ---------------------------------------------------------------------------

   --  Resolve a partial command line to the deepest matching command.
   --  Stops at the first word that doesn't match a subcommand name.
   --  Unlike the normal parser, this is lenient: unknown words are not errors.
   --
   --  @param Registry The command registry
   --  @param Root_Id The root command ID to start resolution from
   --  @param Words The partial command line words
   --  @param Consumed Output: number of words consumed as command path
   --  @return The deepest resolved command ID
   function Resolve_Partial_Command
     (Registry : Aclida.CLI.Command.Command_Registry;
      Root_Id  : Aclida.CLI.Command.Command_Id;
      Words    : Aclida.Containers.String_Vectors.Vector;
      Consumed : out Natural) return Aclida.CLI.Command.Command_Id;

   ---------------------------------------------------------------------------
   --  Candidate Generators
   ---------------------------------------------------------------------------

   --  Get option/flag name completions for a command.
   --  Returns long-form names (--option) and short-form names (-o) that
   --  match the given prefix. Includes descriptions from argument metadata.
   --
   --  @param Registry The command registry
   --  @param Target_Command_Id The command to get options for
   --  @param Prefix Filter prefix (e.g., "--ver" to match "--verbose")
   --  @param Argument_Lookup Optional callback to resolve option metadata for
   --    hidden/deprecated filtering. If null, options cannot be filtered using
   --    argument metadata.
   --  @param Default_Policy The root command's default occurrence policy
   --  @return Completion candidates for matching options
   --  @relation(FUNC-SHELL-014)
   function Get_Option_Completions
     (Registry          : Aclida.CLI.Command.Command_Registry;
      Target_Command_Id : Aclida.CLI.Command.Command_Id;
      Prefix            : String_Type;
      Argument_Lookup   : Argument_Lookup_Access := null;
      Default_Policy    : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single)
      return Completion_Result;

   --  Get option/flag name completions for a command, excluding non-repeatable
   --  options whose long names already appear in Already_Used.
   --
   --  This overload threads the already-used long option/flag names (without
   --  the "--" prefix) collected by Analyze_Context across the resolved
   --  command chain.  A candidate whose long name is present in Already_Used
   --  is suppressed UNLESS a further occurrence of the corresponding option
   --  is legal (Arguments.Is_Repeatable: effective occurrence policy
   --  Repeatable or Last_Wins, resolved against Default_Policy), which
   --  remains suggested regardless of prior occurrences.  Without argument
   --  metadata (Argument_Lookup = null) an option is repeatable iff
   --  Default_Policy /= Single; repetition no longer derives from the arity.
   --  Inherited options from ancestor commands remain offered, gated by
   --  Is_Inheritable (FUNC-SHELL-015).
   --
   --  Pure additive overload: identical to the 5-parameter form when
   --  Already_Used is empty, preserving all existing callers.
   --
   --  @param Registry The command registry
   --  @param Target_Command_Id The command to get options for
   --  @param Prefix Filter prefix (e.g., "--ver" to match "--verbose")
   --  @param Already_Used Long option/flag names already matched on the
   --    command line (without "--"); these are excluded unless Repeatable
   --  @param Argument_Lookup Optional callback to resolve option metadata
   --  @param Default_Policy The root command's default occurrence policy
   --  @return Completion candidates for matching options, minus already-used
   --    non-repeatable options
   --  @relation(FUNC-SHELL-014) @relation(FUNC-SHELL-015)
   function Get_Option_Completions
     (Registry          : Aclida.CLI.Command.Command_Registry;
      Target_Command_Id : Aclida.CLI.Command.Command_Id;
      Prefix            : String_Type;
      Already_Used      : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (0);
      Argument_Lookup   : Argument_Lookup_Access := null;
      Default_Policy    : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single)
      return Completion_Result;

   --  Get subcommand name completions for a command.
   --  Returns names and descriptions of all subcommands that match
   --  the given prefix. Hidden and deprecated commands are excluded.
   --
   --  Topics (Mode_Topic children, REQ-TOPIC-008) are valid targets: they
   --  are returned like regular subcommands, with the descriptive text
   --  annotated by a " (topic)" suffix. Filtering, ordering, and quote
   --  handling are identical for both.
   --
   --  @param Registry The command registry
   --  @param Target_Command_Id The parent command to list subcommands for
   --  @param Prefix Filter prefix (e.g., "ser" to match "serve")
   --  @return Completion candidates for matching subcommands
   --  @relation(REQ-TOPIC-008)
   function Get_Subcommand_Completions
     (Registry          : Aclida.CLI.Command.Command_Registry;
      Target_Command_Id : Aclida.CLI.Command.Command_Id;
      Prefix            : String_Type) return Completion_Result;

   ---------------------------------------------------------------------------
   --  Internal Analysis
   ---------------------------------------------------------------------------

   --  Analyze the partial command line to determine completion context.
   --  Examines words before the cursor to determine what kind of completion
   --  is expected at the cursor position.
   --
   --  @param Registry The command registry
   --  @param Resolved_Id The command resolved from the partial line
   --  @param Words The full word array
   --  @param Consumed Number of words consumed by command resolution
   --  @param Cursor The cursor position (word being completed)
   --  @return The completion context describing what to complete
   function Analyze_Context
     (Registry        : Aclida.CLI.Command.Command_Registry;
      Resolved_Id     : Aclida.CLI.Command.Command_Id;
      Words           : Aclida.Containers.String_Vectors.Vector;
      Consumed        : Natural;
      Cursor          : Positive;
      Argument_Lookup : Argument_Lookup_Access := null) return Completion_Context;

   --  Filter completion candidates by prefix match.
   --  Removes items from Result whose Value does not start with Prefix.
   --
   --  @param Result The candidates to filter (modified in place)
   --  @param Prefix The prefix to match against
   procedure Filter_By_Prefix (Result : in out Completion_Result; Prefix : String_Type);

end Aclida.CLI.Completion.Engine;
