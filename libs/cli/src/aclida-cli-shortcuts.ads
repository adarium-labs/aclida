--  Aclida.CLI.Shortcuts - Command Shortcut (argv Token Expansion) Framework
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

--  @summary
--  Abstract provider interface, value types, and framework-shipped concrete
--  providers (Static, File) for single-token argv expansion.
--
--  @description
--  A shortcut maps a single argv token to an ordered sequence of tokens
--  applied before lexing, parsing, or command routing.  The token "radd"
--  may expand to ["remote", "add"], so "my_app radd origin" reaches the
--  parser as if the user typed "my_app remote add origin".
--
--  The feature is opt-in per Root_Command (Enable_Shortcuts) and zero-cost
--  when disabled.  Expansion is single-pass: a result token that itself
--  matches a registered shortcut is never re-expanded.
--
--  Name collisions (llr_20_shell.23) are refused by two operations, split by
--  design.  Register_Shortcut_Provider checks the tokens a provider holds when
--  it is registered (its seeds).  Root_Command.Add_Shortcut checks every later
--  addition, before any mutation.  The Add primitives of the providers in this
--  package are storage only: they check no collision, and the real command
--  always takes precedence at expansion.
--
--  Refused collisions are: a token equal to a sub-command name or alias of the
--  root command, or to a token of another provider registered on that root.
--
--  Key types:
--    Token_Vector             - ordered argv token sequence
--    Entries                  - ordered (token, expansion) pair collection
--    Lookup_Result (tristate) - Found / Absent / Failed
--    Result_Type   (bistate)  - Success / Failure for mutation operations
--    Shortcut_Provider        - abstract provider interface
--    Static_Shortcut_Provider - in-memory concrete provider
--    File_Shortcut_Provider   - file-backed concrete provider (dev serializer)
--
--  Package-Layout Rationale (ADR-0020 §1):
--    Both concrete providers live in this parent package rather than in
--    child packages.  A downstream author needing an alternative concrete
--    provider composes it via multi-interface inheritance against the same
--    abstract Shortcut_Provider.
--
--  Requirements Coverage:
--    @relation(FUNC-SHELL-011)
--    @relation(FUNC-SHELL-011-A)
--    @relation(FUNC-SHELL-011-B)
--    @relation(FUNC-SHELL-011-C)
--    @relation(FUNC-SHELL-011-D)
--    @relation(FUNC-SHELL-011-E)
--
--  Architecture:
--    ADR-0020: Provider Pattern Conventions (single-package layout for
--              domains that host their own concrete providers).
--    ADR-0017: Pluggable Value Providers Instead of Bundled Config Parsers
--              (precedent: framework does NOT bundle a TOML/JSON/INI parser).
--
--  SPARK Status: Package-level SPARK_Mode is not set because
--    File_Shortcut_Provider carries access-to-subprogram callbacks that
--    fall outside the SPARK subset.  Individual SPARK-friendly subprograms
--    may re-enable SPARK_Mode locally.

with SPARK.Containers.Formal.Unbounded_Vectors;
with Aclida_Cli_Config;
with Aclida.UTF_8;
with Aclida.Errors;
with Aclida.UTF_8.Substitution;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Shortcuts is

   --  Token_Vector - Ordered Argv Token Sequence  @relation(FUNC-SHELL-011-A)

   type Token_Vector is private;

   function Empty_Tokens return Token_Vector;

   function Length (V : Token_Vector) return Natural;

   function Element (V : Token_Vector; I : Positive) return Aclida.UTF_8.UTF_8_String
   with Pre => I <= Length (V);

   --  Most tokens one expansion holds.  An expansion is built from the tokens of
   --  one command line, which the lexer caps at Aclida_Cli_Config.Max_Tokens;
   --  the 4096 floor keeps the bound above that cap for the default configuration.
   Max_Shortcut_Tokens : constant := Integer'Max (4096, Aclida_Cli_Config.Max_Tokens);

   --  The only writer of a token vector. Each stored token is at most the seam bound
   --  of a value (Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH), so a token rewritten
   --  into an argv is bounded; the vector holds fewer than Max_Shortcut_Tokens
   --  tokens before the call and exactly one more after it.
   procedure Append (V : in out Token_Vector; T : Aclida.UTF_8.UTF_8_String)
   with
     Pre  => T'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH and then Length (V) < Max_Shortcut_Tokens,
     Post => Length (V) = Length (V)'Old + 1;

   --  Entries - Ordered (Token, Expansion) Pair Collection  @relation(FUNC-SHELL-011-C)

   type Entries is private;

   function Empty_Entries return Entries;

   function Length (E : Entries) return Natural;

   function Token (E : Entries; I : Positive) return Aclida.UTF_8.UTF_8_String
   with Pre => I <= Length (E);

   function Expansion (E : Entries; I : Positive) return Token_Vector
   with Pre => I <= Length (E);

   --  Most (token, expansion) pairs one provider holds.  A shortcut is typed by a person, so 4096 is far above
   --  any real set while keeping every provider collection bounded.
   Max_Shortcut_Entries : constant := 4096;

   --  The only writer of an entries collection: the collection holds fewer than Max_Shortcut_Entries pairs
   --  before the call and exactly one more after it.  The Load callback of a File_Shortcut_Provider fills its
   --  cache through this procedure, so the callback is the one that keeps within the bound.
   procedure Append (E : in out Entries; T : Aclida.UTF_8.UTF_8_String; X : Token_Vector)
   with Pre => Length (E) < Max_Shortcut_Entries, Post => Length (E) = Length (E)'Old + 1;

   --  Lookup_Result - Tristate Outcome  @relation(FUNC-SHELL-011-B)

   type Lookup_Status is (Found, Absent, Failed);
   type Lookup_Result (Status : Lookup_Status := Absent) is private;

   function Make_Found (Tokens : Token_Vector) return Lookup_Result;
   function Make_Absent return Lookup_Result;
   function Make_Failed (Error : Aclida.Errors.String_Error) return Lookup_Result;

   function Status (R : Lookup_Result) return Lookup_Status;
   function Is_Found (R : Lookup_Result) return Boolean;
   function Is_Absent (R : Lookup_Result) return Boolean;
   function Is_Failed (R : Lookup_Result) return Boolean;

   function Tokens (R : Lookup_Result) return Token_Vector
   with Pre => Is_Found (R);
   function Error (R : Lookup_Result) return Aclida.Errors.String_Error
   with Pre => Is_Failed (R);

   --  Result_Type - Bistate Outcome for Mutation Operations

   type Mutation_Status is (Success, Failure);
   --  Default discriminant so callers can declare `Result : Result_Type`
   --  unconstrained; callees may then set any variant through the out
   --  parameter without triggering CONSTRAINT_ERROR at return time.
   type Result_Type (Status : Mutation_Status := Success) is private;

   function Make_Success return Result_Type;
   function Make_Failure (Error : Aclida.Errors.String_Error) return Result_Type;

   function Is_Success (R : Result_Type) return Boolean;
   function Is_Failure (R : Result_Type) return Boolean;
   function Get_Error (R : Result_Type) return Aclida.Errors.String_Error
   with Pre => Is_Failure (R);

   --  Shortcut_Provider - Abstract Provider Interface  @relation(FUNC-SHELL-011-B)

   type Shortcut_Provider is abstract tagged limited private;

   type Nullable_Shortcut_Provider_Access is access all Shortcut_Provider'Class;
   subtype Shortcut_Provider_Access is not null Nullable_Shortcut_Provider_Access;

   --  Stable diagnostic identifier (e.g. "app.static", "file:.myapp/shortcuts.toml").
   --  Appears verbatim in every shortcut-related diagnostic.  @relation(FUNC-SHELL-011-B)
   function Name (Self : Shortcut_Provider) return Aclida.UTF_8.UTF_8_String is abstract;

   --  Look up a single argv token.  Report expected failures via Make_Failed.
   --  An exception propagated by Lookup during a run is reported as the
   --  callback-error internal error with exit code 3 (ADR-0042 layer 7,
   --  llr_20_shell.55).  @relation(FUNC-SHELL-011-C)
   function Lookup (Self : Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return Lookup_Result is abstract;

   --  Enumerate all (token, expansion) pairs; ordering stable across calls.
   --  Consumed at registration time for the collision walk and by the
   --  built-in "shortcut list" command.  @relation(FUNC-SHELL-011-C)
   function List (Self : Shortcut_Provider) return Entries is abstract;

   --  Number of pairs the provider holds.  The version given here is computed from List, so it
   --  materializes the whole list at each call (and so at each Add of a user-defined provider that does
   --  not redefine it).  Consistency obligation: a user-defined provider that redefines List or
   --  Shortcut_Count keeps Shortcut_Count (P) equal to the length of List (P).
   function Shortcut_Count (Self : Shortcut_Provider) return Natural;

   --  1 when a pair whose token is Token (byte for byte, case included) is held, else 0.  The version given
   --  here is computed from List, at the same cost.  Consistency obligation: a user-defined provider that
   --  redefines List or Shortcut_Count keeps Shortcut_Count (P, T) equal to the presence of T in List (P).
   function Shortcut_Count (Self : Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return Natural
   with Post'Class => Shortcut_Count'Result <= 1;

   --  Register or replace a shortcut mapping.  Empty Token or empty
   --  Expansion must return Failure.  Duplicate-token policy is
   --  concrete-provider-specific: framework-shipped providers hold a token
   --  once, and Add replaces its entry by the Expansion given.  Providers that
   --  do not support mutation (e.g. read-only user-defined ones) shall
   --  return a Failure result naming the unsupported operation.
   --  A provider holding Max_Shortcut_Entries pairs accepts only a Token it
   --  already holds (the pair is replaced); the Pre'Class refuses any other.
   --  @relation(FUNC-SHELL-011-D) @relation(FUNC-SHELL-011-E)
   --  @relation(FUNC-SHELL-011-F)
   procedure Add
     (Self      : in out Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : Token_Vector;
      Result    : out Result_Type)
   is abstract
   with
     Pre'Class  =>
       Shortcut_Count (Shortcut_Provider'Class (Self), Token) = 1
       or else Shortcut_Count (Shortcut_Provider'Class (Self)) < Max_Shortcut_Entries,
     Post'Class =>
       Shortcut_Count (Shortcut_Provider'Class (Self))
       = Shortcut_Count (Shortcut_Provider'Class (Self))'Old
         + Boolean'Pos (Is_Success (Result)) * (1 - Shortcut_Count (Shortcut_Provider'Class (Self), Token)'Old)
       and then (if Is_Success (Result) then Shortcut_Count (Shortcut_Provider'Class (Self), Token) = 1);

   --  Remove a shortcut mapping.  Returns Failure if Token is unknown.
   --  @relation(FUNC-SHELL-011-D) @relation(FUNC-SHELL-011-E)
   --  @relation(FUNC-SHELL-011-F)
   procedure Remove (Self : in out Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out Result_Type)
   is abstract;

   --  Load/Save Callback Types (used by File_Shortcut_Provider)  @relation(FUNC-SHELL-011-E)

   type Nullable_Load_Callback is
     access function (Path : Aclida.UTF_8.UTF_8_String; Result : out Entries) return Result_Type;
   subtype Load_Callback is not null Nullable_Load_Callback;

   type Nullable_Save_Callback is
     access procedure (Path : Aclida.UTF_8.UTF_8_String; Values : Entries; Result : out Result_Type);
   subtype Save_Callback is not null Nullable_Save_Callback;

   --  Static_Shortcut_Provider - In-Memory Concrete Provider  @relation(FUNC-SHELL-011-D)

   type Static_Shortcut_Provider is new Shortcut_Provider with private;

   --  Construct a Static provider with a caller-set diagnostic name.
   --  The name is echoed verbatim in every shortcut-related diagnostic
   --  attributed to this provider (ADR-0020 §3 attribution rule).
   function Make (Name : Aclida.UTF_8.UTF_8_String) return Static_Shortcut_Provider;

   overriding
   function Name (Self : Static_Shortcut_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup (Self : Static_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return Lookup_Result;

   overriding
   function List (Self : Static_Shortcut_Provider) return Entries;

   overriding
   function Shortcut_Count (Self : Static_Shortcut_Provider) return Natural;

   overriding
   function Shortcut_Count (Self : Static_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return Natural;

   --  Register or replace a shortcut mapping.  Empty Token or empty
   --  Expansion returns Failure.  Duplicate policy: existing entry for
   --  the same Token is replaced by the Expansion given.  No collision is
   --  checked here: seeds are checked by Register_Shortcut_Provider, later
   --  additions by Root_Command.Add_Shortcut.
   overriding
   procedure Add
     (Self      : in out Static_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : Token_Vector;
      Result    : out Result_Type);

   --  Remove a shortcut mapping.  Returns Failure if Token is unknown.
   overriding
   procedure Remove
     (Self : in out Static_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out Result_Type);

   --  Drop all shortcuts unconditionally.
   procedure Clear (Self : in out Static_Shortcut_Provider);

   --  File_Shortcut_Provider - File-Backed Concrete Provider  @relation(FUNC-SHELL-011-E)

   type File_Shortcut_Provider is new Shortcut_Provider with private;

   --  Construct a File provider bound to Path with developer-supplied
   --  Load/Save callbacks.  Load is called once at construction time to
   --  populate the in-memory cache; subsequent Lookup/List operate on the
   --  cache.  Save is called after every successful Add/Remove; a Save
   --  failure rolls back the in-memory mutation.  The framework
   --  bundles no format parser -- TOML/JSON/INI/etc. are entirely the
   --  developer's concern (ADR-0017 stance).  Load fills its entries through the public
   --  Entries.Append: Load may return at most Max_Shortcut_Entries entries, duplicates
   --  included; duplicates are then dropped, first wins.  Create keeps the first entry of
   --  each token, so the cache holds every token once, and Lookup, Shortcut_Count, Add
   --  and Remove act on that single entry (A-U5e-27).
   function Create
     (Path : Aclida.UTF_8.UTF_8_String; Load : Load_Callback; Save : Save_Callback) return File_Shortcut_Provider
   with Pre => Path'Length <= Natural'Last - 5;  --  the diagnostic name is "file:" & Path

   overriding
   function Name (Self : File_Shortcut_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup (Self : File_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return Lookup_Result;

   overriding
   function List (Self : File_Shortcut_Provider) return Entries;

   overriding
   function Shortcut_Count (Self : File_Shortcut_Provider) return Natural;

   overriding
   function Shortcut_Count (Self : File_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return Natural;

   --  Add mutates the in-memory Cache, then invokes Save.  If Save
   --  returns Failure the Cache is rolled back to its pre-mutation
   --  snapshot and the Save failure is propagated.  Empty Token or
   --  empty Expansion returns Failure without touching the Cache or
   --  invoking Save.  Duplicate policy mirrors Static_Shortcut_Provider:
   --  the entry the cache holds for the same Token is replaced by Add.
   overriding
   procedure Add
     (Self      : in out File_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : Token_Vector;
      Result    : out Result_Type);

   --  Remove deletes the single entry of the Token from the Cache and invokes Save.
   --  On Save failure the Cache is rolled back.  Returns Failure if
   --  Token is not registered.
   overriding
   procedure Remove (Self : in out File_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out Result_Type);

private

   use type Aclida.UTF_8_Storage.Stored_String;

   package Token_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Positive,
        Element_Type => Aclida.UTF_8_Storage.Stored_String);

   type Token_Vector is record
      Items : Token_Vectors.Vector;
   end record;

   type Entry_Pair is record
      Pair_Token     : Aclida.UTF_8_Storage.Stored_String;
      Pair_Expansion : Token_Vectors.Vector := Token_Vectors.Empty_Vector;
   end record;

   package Entry_Pair_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Entry_Pair);

   type Entries is record
      Pairs : Entry_Pair_Vectors.Vector;
   end record;

   type Lookup_Result (Status : Lookup_Status := Absent) is record
      case Status is
         when Found =>
            Found_Tokens : Token_Vector;

         when Failed =>
            Lookup_Error : Aclida.Errors.String_Error;

         when Absent =>
            null;
      end case;
   end record;

   type Result_Type (Status : Mutation_Status := Success) is record
      case Status is
         when Failure =>
            Mutation_Error : Aclida.Errors.String_Error;

         when Success =>
            null;
      end case;
   end record;

   type Shortcut_Provider is abstract tagged limited null record;

   type Static_Shortcut_Provider is new Shortcut_Provider with record
      Provider_Name : Aclida.UTF_8_Storage.Stored_String;
      Data          : Entries;
   end record;

   type File_Shortcut_Provider is new Shortcut_Provider with record
      File_Path : Aclida.UTF_8_Storage.Stored_String;
      Load      : Nullable_Load_Callback := null;
      Save      : Nullable_Save_Callback := null;
      Cache     : Entries;
   end record;

end Aclida.CLI.Shortcuts;
