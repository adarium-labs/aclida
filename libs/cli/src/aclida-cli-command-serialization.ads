-------------------------------------------------------------------------------
--  Aclida.CLI.Command.Serialization - Command Registry to JSON emitter
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Command.Serialization
--
--  Purpose: Turn the Command IR (Aclida.CLI.Command.Command_Registry, plus a
--  supplemental captured-handle feed of rich per-argument metadata) into a
--  single, deterministic, lossless JSON document shaped after the OpenCLI +
--  Aclida superset schema.  The document is printed to standard output by the
--  hidden built-in "__dump-registry" root subcommand (roadmap ID:
--  COMMAND-IR-JSON-DUMP) and consumed by external tooling: the doc-renderer
--  workbench, man-page and markdown generators.
--
--  Responsibilities:
--    * Define Dump_Options, the settings record the caller passes to
--      Make_Dump_Input (identity strings, root settings, the captured argument
--      handles and the registered hooks), and the private Dump_Input the
--      emitter walks, so this package stays decoupled from Root_Command — no
--      circular with in either direction (REQ-IRJSON-001).
--    * Provide Make_Dump_Input and the Add_* builders (Add_Dump_Arg,
--      Add_Dump_Hook, Add_Excluded_Command, ...) that feed a dump; they are the
--      only way to build one (REQ-IRJSON-001, REQ-IRJSON-008).
--    * Provide the primary Serialize_To_JSON emitter: a hand-rolled, fixed
--      member-order JSON walk over the registry tree in registration order,
--      emitting exactly the opencli/schema/info/command envelope and the
--      command-node field mapping (REQ-IRJSON-002..007).
--    * Provide registry-only and To_Json_String helpers for golden tests and
--      callers that need JSON structural escaping + uniform \uXXXX code-point
--      normalization in isolation (REQ-IRJSON-009, REQ-IRJSON-010).
--
--  Design Notes:
--    * D1 (supplemental feed — handles, not snapshots): rich facets (aliases,
--      hidden, deprecated, sensitive, required, defaults, completion hints,
--      env bindings, groups, negation) live on the Abstract_Argument
--      hierarchy, not in the registry's parser-level Option_Def.  The feed is
--      (Command_Id, Argument_Access) pairs and the emitter extracts facets
--      through the public Aclida.CLI.Arguments API — lossless by construction
--      and never a dependency on Root_Command.  Captured-handle discipline
--      only: no name- or index-based lookup (ADR-0015).
--    * D2 (public API shape): Dump_Input is private, so a dump is built only
--      through Make_Dump_Input and the Add_* builders; Dump_Options is the one
--      public record of settings.  Bounded tables are private; UTF-8 text only
--      public API (ADR-0045).  Excluded-entry names are pre-captured by the
--      consumer, so the serializer performs no command name lookup at all.
--    * D3 (merge discipline): registry Option_Def entries and feed entries are
--      merged per command by normalized long/short name; unmatched entries of
--      either side are still emitted — nothing is silently dropped.
--    * D4 (env names): effective env names are derived by calling the pure
--      function Aclida.CLI.Environment.Resolve_Effective_Name at emit time —
--      no runtime state, no side effects, so the dependency is safe.
--    * D7 (uniform \uXXXX): To_Json_String escapes ALL non-ASCII code points
--      as \uXXXX (surrogate pairs above 0xFFFF; scalars only, see item 7) on
--      so output is pure-ASCII UTF-8 and byte-identical across
--      platforms.  Never raises for inputs of at most Natural'Last / 6 octets
--      (its precondition; REQ-IRJSON-009; amendment of the uxstring raw-UTF-8
--      clause owned by DOC-PIVOT).
--    * D8 (self-exclusion): the "__dump-registry" subcommand's captured Id is
--      registered by the caller via Add_Excluded_Command (with pre-captured
--      name); the serializer skip-those-ids and never name-matches
--      (REQ-IRJSON-008).
--    * D9 (reserved facet, NOT emitted): the optional `x-aclida-msgctxt`
--      facet key is reserved for future node-level msgctxt metadata
--      (FUNC-I18N-005; ADR-0027) but is not emitted by this emitter this
--      slice: msgctxt is supplied at Aclida.CLI.I18n.Translate call sites
--      (no in-memory IR node carries it), the dump keeps emitting plain
--      strings per ADR-0023, and node-level TranslatableText {msgid,
--      default} remains a DOC-PIVOT decision (documented gap
--      REQ-IRJSON-007).
--    * Max_Registry_Args mirrors Root_Command.Max_Custom_Args (70 = 64
--      application declarations + 6 built-ins, FUNC-PARSE-028) plus one
--      slot for the built-in version flag handle (71).  It is
--      local to this spec because Root_Command must not appear in the with
--      clause of this package (circularity), and Aclida_Cli_Config is owned
--      by the Alire build (do not edit).
--    * SPARK verification level for this slice is NONE (REQ-IRJSON-001); the
--      package is declared SPARK_Mode (Off), following the house pattern for
--      emitter-style units (cf. Aclida.CLI.Environment).  The text sub-programs
--      hold is Aclida.UTF_8.UTF_8_String (ADR-0045); Character is converted
--      only through 'Val/'Pos.  To_Json_String takes and returns
--      Aclida.UTF_8.UTF_8_String.
--
--  External Effects: None (pure computation; no I/O, no environment access)
--  Thread Safety:   Read-only over its inputs; safe as long as the captured
--                   handles' argument objects are not mutated concurrently.
--  SPARK Status:    Not Applicable (SPARK_Mode Off — verification level NONE
--                   per REQ-IRJSON-001; no proof obligations).
--
--  Requirements Coverage (schema "aclida-2", ADR-0033):
--    - REQ-IRJSON-001: serialization facility, primary Serialize_To_JSON,
--      no new dependency, JSON only, handle-based supplemental feed
--      @relation(REQ-IRJSON-001)
--    - REQ-IRJSON-002: envelope — opencli / schema / info / command markers,
--      info.version always present @relation(REQ-IRJSON-002)
--    - REQ-IRJSON-003: command-node field mapping ("commands" and the
--      x-aclida-* command proposals), recursion, registration order
--      @relation(REQ-IRJSON-003)
--    - REQ-IRJSON-004: exitCodes facet in declaration order
--      @relation(REQ-IRJSON-004)
--    - REQ-IRJSON-005: the object's own x-aclida-category (no roll-up)
--      @relation(REQ-IRJSON-005)
--    - REQ-IRJSON-006: env binding facet, effective derived names
--      @relation(REQ-IRJSON-006)
--    - REQ-IRJSON-007: dialect rule (a base key only with its OpenCLI 0.1
--      meaning, x-aclida-<kebab-case> otherwise, camelCase inside an
--      x-aclida-* value) @relation(REQ-IRJSON-007)
--    - REQ-IRJSON-008: hidden __dump-registry subcommand — self-exclusion by
--      captured Id, never emitted in the document
--      @relation(REQ-IRJSON-008)
--    - REQ-IRJSON-009: UTF-8 output and JSON structural escaping, uniform
--      \uXXXX @relation(REQ-IRJSON-009)
--    - REQ-IRJSON-010: structural validity, deterministic registration-order
--      output (golden-pinnable) @relation(REQ-IRJSON-010)
--    - REQ-IRJSON-014: "x-aclida-occurrences" member on option/flag objects
--      and declaration-based "required" (Dump_Options.Default_Occurrences)
--      @relation(REQ-IRJSON-014)
--    - REQ-IRJSON-015: flag facets match the runtime ("x-aclida-no-negation"
--      on registry-only flags, no "x-aclida-default" on counters)
--      @relation(REQ-IRJSON-015)
--    - REQ-IRJSON-016: "x-aclida-examples" member on command objects
--      (Add_Dump_Example) @relation(REQ-IRJSON-016)
--    - REQ-IRJSON-017: base "recursive": true on inheritable options and
--      environment entries @relation(REQ-IRJSON-017)
--    - REQ-IRJSON-018: option value surface on the holder ("required":
--      false for an optional value, real per-occurrence minimum,
--      "x-aclida-delimiter", "x-aclida-delimiter-alternatives",
--      "x-aclida-word-capture", "x-aclida-implicit-value") and
--      "x-aclida-default-hint" @relation(REQ-IRJSON-018)
--    - REQ-IRJSON-019: typed values (x-aclida-type), acceptedValues, arity
--      without the 1024 sentinel, multi-value defaults, positional facets
--      @relation(REQ-IRJSON-019)
--    - REQ-IRJSON-020: application-wide settings on info, root metadata,
--      built-in markers @relation(REQ-IRJSON-020)
--    - REQ-IRJSON-021: x-aclida-constraints on the declaring command's node
--      (relationship kinds, value and rule trees, argument references,
--      "recursive" when inheritable, ADR-0034) @relation(REQ-IRJSON-021)

pragma SPARK_Mode (Off);

with Ada.Assertions;
with Ada.Containers.Indefinite_Holders;
with Ada.Containers.Indefinite_Vectors;
with Ada.Containers.Vectors;
with Aclida.CLI.Arguments;
with Aclida.Containers.String_Vectors;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Help;
with Aclida.CLI.Hooks;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Short_Names;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Value_Providers;
with Aclida.Errors;
with Aclida.Results;
with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;
--  NOTE: Aclida.CLI.Command is NOT withed: this is a child package of
--  Aclida.CLI.Command, so the parent's declarations are directly visible
--  (implicit parent withing).  The explicit with would be flagged as an
--  unnecessary with of ancestor.

package Aclida.CLI.Command.Serialization is

   package Cmd renames Aclida.CLI.Command;

   --  The null test of a captured handle (Dump_Options.Captured_Args) is an
   --  operator of an argument-access type that is not directly visible here.
   use type Aclida.CLI.Arguments.Nullable_Argument_Access;

   ---------------------------------------------------------------------------
   --  Bounded-Capacity Constants
   ---------------------------------------------------------------------------

   --  Maximum number of supplemental feed entries.  Mirrors
   --  Root_Command.Max_Custom_Args (70: 64 application declarations + 6
   --  built-ins, FUNC-PARSE-028) plus one slot for the built-in version
   --  flag, fed as a handle by the __dump-registry handler
   --  (REQ-IRJSON-015) — kept local because this package must not
   --  with Aclida.CLI.Commands.Root_Command (dependency direction is
   --  strictly downward; REQ-IRJSON-001).  If Max_Custom_Args changes,
   --  update this constant in lockstep.  Referenced by the intro-table
   --  comment of REQ-IRJSON-001 ("Max 71 entries").
   Max_Registry_Args : constant := 71;

   --  Maximum number of excluded (self- and other-skipped) command Ids.
   --  Every dump needs at most one slot (__dump-registry's own captured Id,
   --  REQ-IRJSON-008); headroom is kept for future built-in exclusions.
   Max_Excluded_Commands : constant := 8;

   --  Maximum number of authors carried by the dump feed (REQ-IRJSON-011).
   --  Bounded like the other feed tables so the emitter stays allocation
   --  free; the __dump-registry handler feeds Root_Command's own (already
   --  bounded) author list through Set_Authors in one call.
   Max_Authors : constant := 64;

   --  Capacity of the other public feeds of a dump.  The dump stores them in
   --  unbounded vectors; these constants are the largest count the Add_* and
   --  Set_* builders accept, so a root accepted by its own preconditions
   --  always serializes.  Root_Command aligns its own bounds on them (this
   --  package must not with Root_Command: the dependency runs downward).

   --  Usage examples: at most Help.Max_Examples on each command of the registry.
   Max_Dump_Examples : constant := Aclida.CLI.Command.Max_Commands * Aclida.CLI.Help.Max_Examples;

   --  Application metadata pairs (Root_Command.Max_Metadata).
   Max_Dump_Metadata : constant := 1024;

   --  Registered hooks (the hook registry capacity).
   Max_Dump_Hooks : constant := Aclida.CLI.Hooks.Max_Total_Hooks;

   --  Value providers (Root_Command.Max_Value_Providers).
   Max_Dump_Value_Providers : constant := 1024;

   --  Shortcut providers (Root_Command.Max_Shortcut_Providers).
   Max_Dump_Shortcut_Providers : constant := 1024;

   --  Constraints (Root_Command.Max_Constraints).
   Max_Dump_Constraints : constant := 4096;

   --  Documentation facts (Root_Command.Max_Doc_Facts).
   Max_Dump_Doc_Facts : constant := 4096;

   --  Standalone environment entities (Root_Command.Max_Environment_Variables).
   Max_Dump_Environment_Entities : constant := 4096;

   ---------------------------------------------------------------------------
   --  Version / Registration Markers
   ---------------------------------------------------------------------------

   --  Marker spelling detail: these are plain ASCII String constants; the
   --  emitter echoes them verbatim as UTF-8 text and no API surface carries them
   --  beyond byte-exact echo (REQ-IRJSON-002/010 golden pinning).
   Opencli_Version_Marker : constant String := "0.1";

   --  Aclida superset annex version marker.  Emitted as the top-level
   --  "schema" member value; byte-pinnable by tests (REQ-IRJSON-002,
   --  REQ-IRJSON-010).  Value: "aclida-2" — the dialect of ADR-0033 (the
   --  only one aclida-doc accepts).
   Schema_Version_Marker : constant String := "aclida-2";

   --  The parser's variadic terminator token (FUNC-PARSE-020), emitted as
   --  info "x-aclida-variadic-terminator" (ADR-0033 §7).
   Variadic_Terminator : constant String := "++";

   --  Name of the hidden built-in dump subcommand.  Used by
   --  Root_Command.Add_Builtin_Dump_Subcommand for registration only; the
   --  serializer itself never matches by name (captured handles only,
   --  ADR-0015) — the emitter compares captured Ids only; the name is
   --  consumed exclusively by the handler's registration code.
   --  Value: "__dump-registry" (REQ-IRJSON-008).
   Dump_Command_Name : constant String := "__dump-registry";

   ---------------------------------------------------------------------------
   --  Supplemental Feed Types (D1: handles, not snapshots)
   ---------------------------------------------------------------------------

   --  One supplemental feed entry: the owning command's captured Id bound to
   --  a non-null argument handle.  Storage uses Nullable_Argument_Access
   --  (mirroring Root_Command's Custom_Arg_Entry fallback per ADR-0015,
   --  because non-null access components have no implicit default); the
   --  contract is that entries 1..Count always hold non-null handles —
   --  Add_Dump_Arg accepts only the not-null Argument_Access subtype, so the
   --  serializer never stores or sees null.  Env_Bound is False for a
   --  handle the runtime never reads from the environment (the built-in
   --  version flag, outside Custom_Args): no env name is derived for it
   --  (REQ-IRJSON-006: the dump names only the variables consulted).
   --  Builtin is True for a framework-generated option (the version flag):
   --  it carries "x-aclida-builtin": true (ADR-0033 §4, REQ-IRJSON-020).
   type Dump_Arg_Entry is record
      Command_Id : Cmd.Command_Id_Extended := Cmd.No_Command;
      Handle     : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Env_Bound  : Boolean := True;
      Builtin    : Boolean := False;
   end record;

   --  The captured-handle entries of a dump request, registration order, as
   --  the Captured_Args field of Dump_Options.  Each Handle is non-null.
   package Dump_Arg_Vectors is new Ada.Containers.Vectors (Positive, Dump_Arg_Entry);

   --  2026-09-24 amendment (REQ-IRJSON-013): one standalone environment
   --  entity, registration order preserved.  Name and Description are
   --  pre-resolved by the caller.  Handle (ADR-0033 §6) is the captured
   --  entity: when non-null, every other facet of the entry (defaults,
   --  default hint, allowed text, type, sensitive, allowEmpty, required,
   --  hidden, category) is read from it through the public Arguments API,
   --  like an option (D1); when null, the pre-resolved Default (one value,
   --  "" = none), Allowed and Default_Hint strings are emitted instead.
   --  Command_Id (FUNC-ENV-014): the declaring command, whose node carries
   --  the entry; No_Command = the root (like Dump_Arg_Entry).  Inheritable
   --  True emits "recursive": true (REQ-IRJSON-017).
   --  Texts of one environment entry (Name, Description, Default, Allowed,
   --  Default_Hint), stored as UTF-8 (ADR-0045).  Read with the Environment_
   --  Entry readers and written with its Set_ procedures; the default is the
   --  empty text of every field.
   type Environment_Texts is private;

   type Environment_Entry is record
      Texts       : Environment_Texts;
      Command_Id  : Cmd.Command_Id_Extended := Cmd.No_Command;  --  @relation(FUNC-ENV-014)
      Inheritable : Boolean := True;  --  @relation(REQ-IRJSON-017)
      Handle      : Aclida.CLI.Arguments.Nullable_Argument_Access := null;  --  @relation(REQ-IRJSON-013)
   end record;

   --  Readers and writers of the texts of Environment_Entry (empty by default).
   --  @relation(REQ-IRJSON-013)
   function Name (Item : Environment_Entry) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Name (Item : in out Environment_Entry; Value : Aclida.UTF_8.UTF_8_String);
   function Description (Item : Environment_Entry) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Description (Item : in out Environment_Entry; Value : Aclida.UTF_8.UTF_8_String);
   function Default (Item : Environment_Entry) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Default (Item : in out Environment_Entry; Value : Aclida.UTF_8.UTF_8_String);
   function Allowed (Item : Environment_Entry) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Allowed (Item : in out Environment_Entry; Value : Aclida.UTF_8.UTF_8_String);
   function Default_Hint (Item : Environment_Entry) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Default_Hint (Item : in out Environment_Entry; Value : Aclida.UTF_8.UTF_8_String);

   type Environment_Array is array (Natural range <>) of Environment_Entry;

   --  ADR-0033 §7: one registered hook (named point, priority, owning
   --  command; No_Command = a global hook), registration order.
   type Hook_Feed_Entry is record
      Point      : Aclida.CLI.Hooks.Hook_Point_Name := Aclida.CLI.Hooks.On_Initialize;
      Priority   : Natural := 0;
      Command_Id : Cmd.Command_Id_Extended := Cmd.No_Command;
   end record;

   package Hook_Feed_Vectors is new Ada.Containers.Vectors (Positive, Hook_Feed_Entry);

   --  ADR-0033 §3 / ADR-0035: the roles of the framework-generated commands
   --  ("x-aclida-builtin-role"); No_Role for the shortcut sub-commands.
   type Builtin_Role is (No_Role, Role_Help, Role_Version, Role_Completion, Role_Complete, Role_Shortcut);

   --  Built-in commands of the feed: the five entry points the root installs (help, version, completion, complete,
   --  shortcut) and the sub-commands of the shortcut command, at most Command.Max_Subcommands.
   Max_Builtin_Commands : constant := 5 + Aclida.CLI.Command.Max_Subcommands;

   --  Built-in commands that carry a role: one per entry point, so one per role but No_Role.
   Max_Builtin_Roles : constant := Builtin_Role'Pos (Builtin_Role'Last);

   --  ADR-0035: one per-command documentation fact, registration order.
   --  Text is the page name (see-also), path (file), sentence (standard),
   --  text (bugs, history) or title (custom section); Detail the file
   --  description or the section content; Section the see-also section
   --  (0 = none).
   type Doc_Fact_Kind is (Fact_See_Also, Fact_File, Fact_Standard, Fact_Bugs, Fact_History, Fact_Custom_Section);

   --  Texts of one documentation fact (Text, Detail), stored as UTF-8.
   type Doc_Fact_Texts is private;

   type Doc_Fact_Entry is record
      Command_Id : Cmd.Command_Id;
      Kind       : Doc_Fact_Kind := Fact_Standard;
      Texts      : Doc_Fact_Texts;
      Section    : Natural range 0 .. 9 := 0;
   end record;

   --  Readers and writers of the texts of Doc_Fact_Entry (empty by default).
   function Text (Item : Doc_Fact_Entry) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Text (Item : in out Doc_Fact_Entry; Value : Aclida.UTF_8.UTF_8_String);
   function Detail (Item : Doc_Fact_Entry) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Detail (Item : in out Doc_Fact_Entry; Value : Aclida.UTF_8.UTF_8_String);

   --  ADR-0035: the application-wide documentation facts of "info"; empty
   --  strings and Man_Section 0 mean "not declared".
   --  Texts of the application documentation facts, stored as UTF-8.
   type Info_Doc_Texts is private;

   type Info_Doc_Facts is record
      Texts       : Info_Doc_Texts;
      Man_Section : Natural range 0 .. 9 := 0;
   end record;

   --  Readers and writers of the texts of Info_Doc_Facts (empty by default).
   function License_Name (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String;
   procedure Set_License_Name (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String);
   function License_Identifier (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String;
   procedure Set_License_Identifier (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String);
   function License_Url (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String;
   procedure Set_License_Url (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String);
   function Contact_Name (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Contact_Name (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String);
   function Contact_Url (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Contact_Url (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String);
   function Contact_Email (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Contact_Email (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String);
   function Man_Title (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Man_Title (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String);
   function Man_Source (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Man_Source (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String);
   function Man_Manual (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Man_Manual (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String);

   --  Outcome of a feed builder that checks its input against the registry
   --  (Q7, human 2026-11-24): success carries True; failure carries the
   --  message naming the rejected command ID.  Same form as the shell
   --  backend registry (Registry_Results).
   package Feed_Results is new Aclida.Results (Success_Type => Boolean, Error_Type => Aclida.Errors.String_Error);

   subtype Feed_Result is Feed_Results.Result;

   ---------------------------------------------------------------------------
   --  Dump_Options — the settings and the captured feed of one dump
   ---------------------------------------------------------------------------

   --  The request record of Make_Dump_Input (P7e-3, human 2026-11-25): every
   --  setting of the dump and the owner-checked feed of its handler.  The
   --  defaults are the Root_Command defaults, so (others => <>) is a dump
   --  with no identity strings, no captured handles and no hooks.
   --
   --  Every owner of Captured_Args and Hooks must satisfy Is_Dump_Owner for
   --  the Root_Id of the request: Make_Dump_Input states it in its
   --  precondition.  The Add_Dump_Arg and Add_Dump_Hook builders are the
   --  checked forms for an owner added after the request is built.
   --  Texts of Dump_Options (App_Version, Env_Prefix, Help_Long_Name,
   --  Epilogue), stored as UTF-8 (ADR-0045).  Empty by default.
   type Dump_Option_Texts is private;

   type Dump_Options is record
      --  Application version string (REQ-IRJSON-002 "info.version" source).
      --  Always emitted (OpenCLI requires it); "" when the
      --  application declared none — never fabricated.
      Texts : Dump_Option_Texts;

      --  Root command default occurrence policy at dump time
      --  (REQ-IRJSON-014): resolves the effective policy of options/flags
      --  declared without an explicit one; "x-aclida-occurrences" is emitted
      --  only when the effective policy is not Single.
      --  @relation(REQ-IRJSON-014)
      Default_Occurrences : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single;

      --  ADR-0033 §3/§4/§10.12: built-in markers.  Help_Long_Name is the long
      --  name of the built-in help flag ("" when none): its registry-only
      --  definition is emitted once, on the root, with "recursive": true and
      --  "x-aclida-builtin": true, and skipped on the other commands (the
      --  runtime accepts it everywhere).

      --  Effective root-only short spelling of the built-in version flag
      --  (follow-up D review).  The version flag object keeps its stable
      --  default 'V', so the IR emits this resolved spelling instead;
      --  No_Short means long-only.
      Version_Short_Name : Aclida.CLI.Short_Names.Optional_Short_Name := 'V';

      --  ADR-0035: documentation facts of "info" (REQ-IRJSON-022).
      Info_Docs : Info_Doc_Facts;

      --  ADR-0033 §7 application-wide settings, emitted on info
      --  (REQ-IRJSON-020).  The defaults are the Root_Command defaults.
      Unknown_Mode      : Par.Unknown_Parameter_Mode := Par.Mode_Strict;
      Collected_Warning : Boolean := True;
      Conflict          : Aclida.CLI.Command.Options.Conflict_Strategy := Aclida.CLI.Command.Options.Local_Priority;

      --  "x-aclida-shortcuts" is emitted only when expansion is enabled.
      Shortcuts_Enabled : Boolean := False;

      --  Captured-handle feed entries, registration order (REQ-IRJSON-001, D1).
      --  At most Max_Registry_Args entries; each Handle is non-null.  The
      --  owner of an entry must be a command of the walked tree (the
      --  registry this request is built from; see Make_Dump_Input).
      Captured_Args : Dump_Arg_Vectors.Vector;

      --  Registered hooks, registration order (ADR-0033 §7, REQ-IRJSON-020).
      --  The owner of a hook must be a command of the walked tree.
      Hooks : Hook_Feed_Vectors.Vector;
   end record;

   --  Readers and writers of the texts of Dump_Options (empty by default).
   --
   --  App_Version: application version string (REQ-IRJSON-002 "info.version"
   --  source), always emitted; "" when the application declared none.
   --  Env_Prefix: application-level environment prefix at dump time
   --  ("x-aclida-env-prefix", effective env-name derivation, D4); "" = none.
   --  Help_Long_Name: long name of the built-in help flag; "" when none.
   --  Epilogue: application epilogue (REQ-IRJSON-020).
   function App_Version (Item : Dump_Options) return Aclida.UTF_8.UTF_8_String;
   procedure Set_App_Version (Item : in out Dump_Options; Value : Aclida.UTF_8.UTF_8_String);
   function Env_Prefix (Item : Dump_Options) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Env_Prefix (Item : in out Dump_Options; Value : Aclida.UTF_8.UTF_8_String);
   function Help_Long_Name (Item : Dump_Options) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Help_Long_Name (Item : in out Dump_Options; Value : Aclida.UTF_8.UTF_8_String);
   function Epilogue (Item : Dump_Options) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Epilogue (Item : in out Dump_Options; Value : Aclida.UTF_8.UTF_8_String);

   --  Dump request assembled by the "__dump-registry" handler and consumed
   --  by Serialize_To_JSON (REQ-IRJSON-001).  Private: a dump is built only
   --  through Make_Dump_Input and the Add_* builders, so no caller can write
   --  the feed behind their owner checks.  Read it through Arg_Count and
   --  Excluded_Count.
   type Dump_Input is private;

   --  Owner rule of a dump (llr_21.27, llr_21.29, human 2026-11-24 and
   --  2026-11-25): True when Id may own an entry of the dump of Root_Id over
   --  Registry, that is No_Command (root-scoped) or Root_Id itself or one of its
   --  descendants.  False for an ID past the registry and for a registered
   --  command outside that subtree.  A pure query.
   --
   --  @relation(REQ-IRJSON-001)
   function Is_Dump_Owner
     (Registry : Cmd.Command_Registry; Root_Id : Cmd.Command_Id; Id : Cmd.Command_Id_Extended) return Boolean;

   --  Build a dump request over the given registry (a registry snapshot,
   --  copied into the request) with the dump's settings and captured feed.
   --
   --  Every owner of Options (the Command_Id of a captured handle and of a hook)
   --  must be No_Command or a command of the tree of Root_Id, the rule of
   --  Is_Dump_Owner (llr_21.29); the precondition states it, and the failure
   --  names the contract.  Add_Dump_Arg and Add_Dump_Hook are the checked
   --  forms for an owner added after the request is built.
   --
   --  @param Registry Registry snapshot to walk (includes Root_Id's tree).
   --  @param Root_Id  Root command Id for the envelope "command" member.
   --  @param Options  Settings and captured feed (defaults: none).
   --  @return Ready-to-extend Dump_Input (add via Add_*).
   --
   --  **Preconditions:**
   --    - Root_Id identifies a command of Registry.
   --    - Options.Captured_Args holds at most Max_Registry_Args entries, each
   --      with a non-null Handle.
   --    - Options.Hooks holds at most Max_Dump_Hooks entries.
   --    - Every owner of Options.Captured_Args and Options.Hooks is accepted by
   --      Is_Dump_Owner (Registry, Root_Id, Owner).
   --
   --  @relation(REQ-IRJSON-001) @relation(REQ-IRJSON-014) @relation(REQ-IRJSON-020)
   function Make_Dump_Input
     (Registry : Cmd.Command_Registry; Root_Id : Cmd.Command_Id; Options : Dump_Options := (others => <>))
      return Dump_Input
   with
     Pre =>
       (Natural (Root_Id) <= Cmd.Command_Count (Registry)
        and then Options.Captured_Args.Length <= Max_Registry_Args
        and then Options.Hooks.Length <= Max_Dump_Hooks
        and then (for all Arg of Options.Captured_Args => Arg.Handle /= null))
       and then (((for all Arg of Options.Captured_Args => Is_Dump_Owner (Registry, Root_Id, Arg.Command_Id))
                  and then (for all H of Options.Hooks => Is_Dump_Owner (Registry, Root_Id, H.Command_Id)))
                 or else raise Ada.Assertions.Assertion_Error
                           with "Make_Dump_Input: an owner of Options is not a command of the tree of Root_Id");

   --  Number of captured-handle feed entries of Input (0 .. Max_Registry_Args),
   --  registration order.  @relation(REQ-IRJSON-001)
   function Arg_Count (Input : Dump_Input) return Natural;

   --  Number of excluded command Ids of Input (0 .. Max_Excluded_Commands).
   --  @relation(REQ-IRJSON-008)
   function Excluded_Count (Input : Dump_Input) return Natural;

   --  Number of entries of each feed of Input, each at most the Max_Dump_*
   --  constant of its feed (Max_Authors for the authors).  The Add_* and Set_*
   --  builders state their capacity and their effect on these counts.
   function Example_Count (Input : Dump_Input) return Natural
   with Post => Example_Count'Result <= Max_Dump_Examples;
   function Metadata_Count (Input : Dump_Input) return Natural
   with Post => Metadata_Count'Result <= Max_Dump_Metadata;
   function Hook_Count (Input : Dump_Input) return Natural
   with Post => Hook_Count'Result <= Max_Dump_Hooks;
   function Value_Provider_Count (Input : Dump_Input) return Natural
   with Post => Value_Provider_Count'Result <= Max_Dump_Value_Providers;
   function Shortcut_Provider_Count (Input : Dump_Input) return Natural
   with Post => Shortcut_Provider_Count'Result <= Max_Dump_Shortcut_Providers;
   function Constraint_Count (Input : Dump_Input) return Natural
   with Post => Constraint_Count'Result <= Max_Dump_Constraints;
   function Doc_Fact_Count (Input : Dump_Input) return Natural
   with Post => Doc_Fact_Count'Result <= Max_Dump_Doc_Facts;
   function Author_Count (Input : Dump_Input) return Natural
   with Post => Author_Count'Result <= Max_Authors;
   function Environment_Entity_Count (Input : Dump_Input) return Natural
   with Post => Environment_Entity_Count'Result <= Max_Dump_Environment_Entities;
   function Builtin_Command_Count (Input : Dump_Input) return Natural
   with Post => Builtin_Command_Count'Result <= Max_Builtin_Commands;
   function Builtin_Role_Count (Input : Dump_Input) return Natural
   with Post => Builtin_Role_Count'Result <= Max_Builtin_Roles;

   --  Add one captured-handle feed entry (registration order is the order of
   --  the Add_Dump_Arg calls).  Non-null is enforced by the parameter subtype —
   --  the serializer never stores null behind Handle.
   --
   --  @param Input      Dump_Input to extend.
   --  @param Command_Id Owning command (No_Command = root-scoped metadata).
   --  @param Arg        Captured argument handle (never null).
   --  @param Env_Bound  False when the runtime never reads Arg from the
   --                    environment (no x-aclida-env, REQ-IRJSON-006).
   --  @param Status     Output: success, or failure naming Command_Id when it
   --                    is neither No_Command nor a command of the tree the
   --                    dump walks, that is Input.Root_Id or one of its
   --                    descendants (Q7, human 2026-11-24 and 2026-11-25).
   --                    On failure nothing is added.
   --
   --  **Preconditions:**
   --    - Arg_Count (Input) < Max_Registry_Args (feed capacity not exhausted).
   --    - Status is not a constrained object (Feed_Result is discriminated).
   --
   --  @relation(REQ-IRJSON-001)
   procedure Add_Dump_Arg
     (Input      : in out Dump_Input;
      Command_Id : Cmd.Command_Id_Extended;
      Arg        : Aclida.CLI.Arguments.Argument_Access;
      Status     : out Feed_Result;
      Env_Bound  : Boolean := True;
      Builtin    : Boolean := False)
   with
     Pre  => Arg_Count (Input) < Max_Registry_Args and then not Status'Constrained,
     Post => Arg_Count (Input) = Arg_Count (Input)'Old + Boolean'Pos (Feed_Results.Is_Ok (Status));

   --  Add one usage example of command Command_Id (declaration order is the
   --  order of the calls).  @relation(REQ-IRJSON-016)
   procedure Add_Dump_Example
     (Input       : in out Dump_Input;
      Command_Id  : Cmd.Command_Id;
      Command     : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String)
   with Pre => Example_Count (Input) < Max_Dump_Examples, Post => Example_Count (Input) = Example_Count (Input)'Old + 1;

   --  Add one application metadata pair (root "metadata", ADR-0033 §3).
   --  @relation(REQ-IRJSON-020)
   procedure Add_Dump_Metadata
     (Input : in out Dump_Input; Name : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String)
   with
     Pre  => Metadata_Count (Input) < Max_Dump_Metadata,
     Post => Metadata_Count (Input) = Metadata_Count (Input)'Old + 1;

   --  Add one registered hook (info "x-aclida-hooks", ADR-0033 §7), in
   --  registration order.  Command_Id No_Command = a global hook; otherwise
   --  the owner must be a command of the tree the dump walks, that is
   --  Input.Root_Id or one of its descendants (Q7, human 2026-11-24 and
   --  2026-11-25).  An owner outside that tree is refused: Status names it
   --  and nothing is added.
   --
   --  @param Status Output: success, or failure naming Command_Id.
   --
   --  **Preconditions:**
   --    - Status is not a constrained object (Feed_Result is discriminated).
   --
   --  @relation(REQ-IRJSON-020) @relation(REQ-IRJSON-001)
   procedure Add_Dump_Hook
     (Input      : in out Dump_Input;
      Point      : Aclida.CLI.Hooks.Hook_Point_Name;
      Priority   : Natural;
      Command_Id : Cmd.Command_Id_Extended;
      Status     : out Feed_Result)
   with
     Pre  => Hook_Count (Input) < Max_Dump_Hooks and then not Status'Constrained,
     Post => Hook_Count (Input) = Hook_Count (Input)'Old + Boolean'Pos (Feed_Results.Is_Ok (Status));

   --  Add one value provider, precedence order (info
   --  "x-aclida-value-providers").  @relation(REQ-IRJSON-020)
   procedure Add_Dump_Value_Provider
     (Input : in out Dump_Input; Provider : Aclida.CLI.Value_Providers.Value_Provider_Access)
   with
     Pre  => Value_Provider_Count (Input) < Max_Dump_Value_Providers,
     Post => Value_Provider_Count (Input) = Value_Provider_Count (Input)'Old + 1;

   --  Add one shortcut provider, chain order (info "x-aclida-shortcuts").
   --  @relation(REQ-IRJSON-020)
   procedure Add_Dump_Shortcut_Provider
     (Input : in out Dump_Input; Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access)
   with
     Pre  => Shortcut_Provider_Count (Input) < Max_Dump_Shortcut_Providers,
     Post => Shortcut_Provider_Count (Input) = Shortcut_Provider_Count (Input)'Old + 1;

   --  Add one constraint, registration order: emitted in the
   --  "x-aclida-constraints" member of its declaring command's node
   --  (Command_Id; No_Command = the root), with "recursive": true when
   --  Inheritable (ADR-0033 §9, ADR-0034).  @relation(REQ-IRJSON-021)
   procedure Add_Dump_Constraint
     (Input       : in out Dump_Input;
      Rule        : Aclida.CLI.Validation.Typed_Rules.Typed_Rule;
      Command_Id  : Cmd.Command_Id_Extended := Cmd.No_Command;
      Inheritable : Boolean := True)
   with
     Pre  => Constraint_Count (Input) < Max_Dump_Constraints,
     Post => Constraint_Count (Input) = Constraint_Count (Input)'Old + 1;

   --  Mark command Id as framework-generated ("x-aclida-builtin": true).
   --  Role, when not No_Role, is recorded as well.
   --
   --  **Preconditions:**
   --    - Builtin_Command_Count (Input) < Max_Builtin_Commands.
   --    - Role is No_Role, or Builtin_Role_Count (Input) < Max_Builtin_Roles.
   --
   --  **Postcondition:** one command more, and one role more when Role is not No_Role.  GNAT refuses 'Old on
   --  the right of "and then" (RM 6.1.1 (27)), so both counts are stated in one equality, the role count
   --  weighted by Max_Builtin_Commands + 1 (a command count never exceeds Max_Builtin_Commands).
   --
   --  @relation(REQ-IRJSON-020)
   procedure Add_Builtin_Command (Input : in out Dump_Input; Id : Cmd.Command_Id; Role : Builtin_Role := No_Role)
   with
     Pre  =>
       Builtin_Command_Count (Input) < Max_Builtin_Commands
       and then (Role = No_Role or else Builtin_Role_Count (Input) < Max_Builtin_Roles),
     Post =>
       Builtin_Command_Count (Input) + (Max_Builtin_Commands + 1) * Builtin_Role_Count (Input)
       = Builtin_Command_Count (Input)'Old
         + 1
         + (Max_Builtin_Commands + 1) * (Builtin_Role_Count (Input)'Old + Boolean'Pos (Role /= No_Role));

   --  Append one per-command documentation fact (ADR-0035), emitted on the
   --  node of Fact.Command_Id in registration order.  @relation(REQ-IRJSON-022)
   procedure Add_Doc_Fact (Input : in out Dump_Input; Fact : Doc_Fact_Entry)
   with
     Pre  => Doc_Fact_Count (Input) < Max_Dump_Doc_Facts,
     Post => Doc_Fact_Count (Input) = Doc_Fact_Count (Input)'Old + 1;

   --  Register a command the walker must skip entirely (REQ-IRJSON-008: the
   --  emitted document MUST NOT contain "__dump-registry" itself).  The
   --  caller captures the child command's Id and name from registration
   --  handles; the serializer compares Ids only — no name matching,
   --  no lookup (ADR-0015, D8).
   --
   --  @param Input Dump_Input to extend.
   --  @param Id    Captured Id of the excluded command.
   --  @param Name  Pre-captured name (documented bookkeeping; never used to
   --               match, emitted nowhere).
   --
   --  **Preconditions:**
   --    - Excluded_Count (Input) < Max_Excluded_Commands.
   --
   --  @relation(REQ-IRJSON-008)
   procedure Add_Excluded_Command (Input : in out Dump_Input; Id : Cmd.Command_Id; Name : Aclida.UTF_8.UTF_8_String)
   with Pre => Excluded_Count (Input) < Max_Excluded_Commands;

   --  Set the dump feed's author list (REQ-IRJSON-011): replaces any
   --  previously fed authors with the given array (registration order is
   --  the array's order).  The __dump-registry handler feeds it in one
   --  call from Root_Command's own list:
   --    Ser.Set_Authors (Input, Root.Get_Authors (R))
   --  Emission: the root info object carries "x-aclida-authors" as a
   --  string array when (and only when) the feed is non-empty — with
   --  zero authors the member is omitted entirely, so authorless dumps
   --  stay byte-identical to the pre-facet golden document.
   --
   --  @param Input   Dump_Input whose author feed is replaced.
   --  @param Authors The ordered author strings (empty = zero authors).
   --
   --  **Preconditions:**
   --    - Authors'Length <= Max_Authors.
   --
   --  @relation(REQ-IRJSON-011)
   --  @relation(REQ-IRJSON-012) (holder/allowed annotation parity, 2026-09-24 addendum)
   procedure Set_Authors (Input : in out Dump_Input; Authors : Aclida.Containers.String_Vectors.Vector)
   with
     Pre  => Natural (Aclida.Containers.String_Vectors.Length (Authors)) <= Max_Authors,
     Post => Author_Count (Input) = Natural (Aclida.Containers.String_Vectors.Length (Authors));

   --  Feed the standalone environment entities (2026-09-24 amendment,
   --  REQ-IRJSON-013).  Replaces any previous feed (Set semantics, like
   --  Set_Authors).  The caller resolves each entity's facets through the
   --  public Arguments API BEFORE the call; each entry is emitted verbatim
   --  in the "x-aclida-environments" member of its declaring command's
   --  node (Environment_Entry.Command_Id, FUNC-ENV-014), omitted entirely
   --  on a node that declares none (omitted-when-empty).  The feed is
   --  unbounded: no entity is ever dropped.
   --
   --  @relation(REQ-IRJSON-013) @relation(FUNC-ENV-014)
   procedure Set_Environment_Entities (Input : in out Dump_Input; Envs : Environment_Array)
   with Pre => Envs'Length <= Max_Dump_Environment_Entities, Post => Environment_Entity_Count (Input) = Envs'Length;

   --  Append one standalone environment entity to the feed (registration
   --  order is the order of the calls).
   --  @relation(REQ-IRJSON-013) @relation(FUNC-ENV-014)
   procedure Add_Environment_Entity (Input : in out Dump_Input; Env : Environment_Entry)
   with
     Pre  => Environment_Entity_Count (Input) < Max_Dump_Environment_Entities,
     Post => Environment_Entity_Count (Input) = Environment_Entity_Count (Input)'Old + 1;

   ---------------------------------------------------------------------------
   --  JSON Emission
   ---------------------------------------------------------------------------

   --  The JSON document a serialization produced (UTF-8, ADR-0045).  Private:
   --  the only way to read its text is Value, and no caller builds one.
   type Dump_Document is private;

   --  The document text: pure-ASCII UTF-8 (see Serialize_To_JSON); empty when
   --  the serialization failed.
   function Value (Document : Dump_Document) return Aclida.UTF_8.UTF_8_String;

   --  Serialize the registry + supplemental feed to the full JSON document.
   --
   --  Emits exactly the four top-level members
   --  {opencli, schema, info, command} (REQ-IRJSON-002) and the fixed,
   --  tech-spec member order for command and option nodes; recursion over
   --  "commands" follows registration order (REQ-IRJSON-003).  Exit codes
   --  are emitted in declaration order (REQ-IRJSON-004); each object
   --  carries its own category (REQ-IRJSON-005); env bindings carry effective
   --  derived names via Resolve_Effective_Name (REQ-IRJSON-006, D4); all
   --  Aclida-only facets stay in the x-aclida-* namespace (REQ-IRJSON-007,
   --  D8: "__dump-registry" excluded).  All strings pass through
   --  To_Json_String (uniform \uXXXX, D7/REQ-IRJSON-009).  Output is
   --  deterministic: no timestamps, addresses, hash ordering, or locale
   --  content; same input yields byte-identical output (REQ-IRJSON-010).
   --
   --  Traversal guards: excluded Id (D8) -> depth cap (Max_Path_Depth on the
   --  emitted depth).  The registry is a tree by construction, so no visited
   --  set: every command within the cap appears exactly once.  The path of
   --  each command (Command_Path) is complete at any depth.
   --
   --  The Root_Id of Input identifies a command of its registry (Make_Dump_Input).
   --
   --  @param Input Fully Assembled dump request (see Make_Dump_Input,
   --               Add_Dump_Arg, Add_Excluded_Command).
   --  @param Document JSON document text (pure-ASCII UTF-8,
   --          two-space indented, trailing newline); empty when Outcome is
   --          Callback_Raised.
   --  @param Outcome  Ok, or Callback_Raised with the provider's exception.
   --
   --  @relation(REQ-IRJSON-001) @relation(REQ-IRJSON-002) @relation(REQ-IRJSON-003)
   --  @relation(REQ-IRJSON-004) @relation(REQ-IRJSON-005) @relation(REQ-IRJSON-006)
   --  @relation(REQ-IRJSON-007) @relation(REQ-IRJSON-008) @relation(REQ-IRJSON-009)
   --  @relation(REQ-IRJSON-010)
   --  The outcome (human decision 2026-11-06, errors as values): Ok with the
   --  document, or Callback_Raised with the exception name and message when a
   --  provider raised while the document was built (its Name or its tokens).
   --  The document is then empty, and no exception leaves the procedure
   --  (ADR-0042 layer 7).
   --
   --  The serialization is total for a representable document. The dump has
   --  no global capacity bound today (a pre-existing defect, tracked in the
   --  backlog as KI-045 / Track 3), and the internal call of To_Json_String
   --  from Emit_Quoted does not establish its precondition statically.
   procedure Serialize_To_JSON
     (Input : Dump_Input; Document : out Dump_Document; Outcome : out Aclida.CLI.Callback_Outcome.Outcome);

   --  Registry-only convenience overload.
   --
   --  Thin wrapper: Make_Dump_Input (Registry, Root_Id) followed by the
   --  primary emitter.  No supplemental feed, no identity strings, no
   --  exclusions — every registry facet (including "__dump-registry" if
   --  present in the snapshot) is emitted from parser-level data only.
   --  Intended for tests and structural checks; the "__dump-registry"
   --  handler uses the full-Dump_Input form.
   --
   --  **Preconditions:**
   --    - Root_Id identifies a command currently in Registry.
   --
   --  @param Registry  Registry snapshot to walk.
   --  @param Root_Id   Root command Id for the envelope "command" member.
   --  @return JSON document text.
   --
   --  @relation(REQ-IRJSON-001)
   --  No feed, so no provider is called: the outcome is always Ok.
   procedure Serialize_To_JSON
     (Registry : Cmd.Command_Registry;
      Root_Id  : Cmd.Command_Id;
      Document : out Dump_Document;
      Outcome  : out Aclida.CLI.Callback_Outcome.Outcome)
   with Pre => Natural (Root_Id) <= Cmd.Command_Count (Registry);

   --  Escape one UTF-8 text for embedding in a JSON document (D7, ADR-0045).
   --
   --  Per code point, each well-formed sequence of Value decoded in turn with
   --  Aclida.UTF_8.Case_Mapping.Decode (no buffer proportional to Value):
   --    1. Structural escaping, always: '"' -> \", '\' -> \\.
   --    2. Control characters: 0x08 -> \b, 0x0C -> \f, 0x0A -> \n,
   --       0x0D -> \r, 0x09 -> \t.
   --    3. Cp < 0x20 (remaining) -> \u00XX (lowercase hex digits).
   --    4. Cp in 0x20..0x7E -> literal ASCII character ('/' included).
   --    5. Cp in 0x7F..0xFFFF -> \uXXXX, lowercase hex digits (uniform policy:
   --       ALL non-ASCII is escaped, so the output is pure-ASCII UTF-8).
   --    6. Cp in 0x10000..0x10FFFF -> surrogate pair of two \uXXXX escapes.
   --
   --  Value is well-formed UTF-8 by its type (UTF_8_String), so no code point
   --  is a surrogate or above U+10FFFF and no replacement step exists.
   --  The dump bytes of well-formed text are pinned by the goldens.
   --
   --  Precondition: Value'Length <= Natural'Last / 6. Each octet of Value
   --  yields at most six octets (U+0000 becomes \u0000), so the escaped text
   --  always fits a Natural-length result. Within this domain the function
   --  never raises for content and never truncates (REQ-IRJSON-009); a longer
   --  Value is outside its contract.
   --
   --  @param Value UTF-8 text (descriptions, epilogues, names), at most
   --               Natural'Last / 6 octets.
   --  @return Escaped text safe to embed inside JSON quotes.
   --
   --  @relation(REQ-IRJSON-009) @relation(REQ-IRJSON-010)
   function To_Json_String (Value : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with Pre => Value'Length <= Natural'Last / 6;

private

   --  Stored texts of the public records (ADR-0045, A9): the readers and
   --  writers of the package spec are the only access to them.
   type Dump_Option_Texts is record
      App_Version    : Aclida.UTF_8_Storage.Stored_String;
      Env_Prefix     : Aclida.UTF_8_Storage.Stored_String;
      Help_Long_Name : Aclida.UTF_8_Storage.Stored_String;
      Epilogue       : Aclida.UTF_8_Storage.Stored_String;
   end record;

   type Environment_Texts is record
      Name         : Aclida.UTF_8_Storage.Stored_String;
      Description  : Aclida.UTF_8_Storage.Stored_String;
      Default      : Aclida.UTF_8_Storage.Stored_String;
      Allowed      : Aclida.UTF_8_Storage.Stored_String;
      Default_Hint : Aclida.UTF_8_Storage.Stored_String;
   end record;

   type Doc_Fact_Texts is record
      Text   : Aclida.UTF_8_Storage.Stored_String;
      Detail : Aclida.UTF_8_Storage.Stored_String;
   end record;

   type Info_Doc_Texts is record
      License_Name       : Aclida.UTF_8_Storage.Stored_String;
      License_Identifier : Aclida.UTF_8_Storage.Stored_String;
      License_Url        : Aclida.UTF_8_Storage.Stored_String;
      Contact_Name       : Aclida.UTF_8_Storage.Stored_String;
      Contact_Url        : Aclida.UTF_8_Storage.Stored_String;
      Contact_Email      : Aclida.UTF_8_Storage.Stored_String;
      Man_Title          : Aclida.UTF_8_Storage.Stored_String;
      Man_Source         : Aclida.UTF_8_Storage.Stored_String;
      Man_Manual         : Aclida.UTF_8_Storage.Stored_String;
   end record;

   --  The serialized document text (Dump_Document).
   type Dump_Document is record
      Text : Aclida.UTF_8_Storage.Stored_String;
   end record;

   --  The registry snapshot is held on the heap: a Command_Registry is a
   --  large bounded record (about 6.7 MB), and copies
   --  of it on the stack overflowed the main task (KI-037).
   package Registry_Holders is new Ada.Containers.Indefinite_Holders (Cmd.Command_Registry);

   --  Bounded feed array; sized to the Root_Command.Custom_Args capacity
   --  the handler can ever push, so Add_Dump_Arg cannot overflow in practice.
   type Dump_Arg_Array is array (1 .. Max_Registry_Args) of Dump_Arg_Entry;

   --  One excluded command: captured Id plus the pre-captured command name.
   --  The name is captured by the caller so the serializer needs no command
   --  name lookup while walking (ADR-0015, captured-handle discipline).
   type Excluded_Entry is record
      Id   : Cmd.Command_Id;
      Name : Aclida.UTF_8_Storage.Stored_String;
   end record;

   --  Bounded exclusion table (D8: self-exclusion by Id).
   type Excluded_Array is array (1 .. Max_Excluded_Commands) of Excluded_Entry;

   --  Bounded author feed table (REQ-IRJSON-011): one slot per registered
   --  author, registration order preserved.
   type Author_Array is array (1 .. Max_Authors) of Aclida.UTF_8_Storage.Stored_String;

   --  Unbounded feed storage: every declared entity reaches the dump, none
   --  is dropped for lack of room (REQ-IRJSON-013, AoRTE).
   package Environment_Feed_Vectors is new Ada.Containers.Vectors (Positive, Environment_Entry);

   --  One usage example of a command (REQ-IRJSON-016), declaration order
   --  preserved; strings pre-resolved by the caller.
   type Example_Feed_Entry is record
      Command_Id  : Cmd.Command_Id;
      Command     : Aclida.UTF_8_Storage.Stored_String;
      Description : Aclida.UTF_8_Storage.Stored_String;
   end record;

   package Example_Feed_Vectors is new Ada.Containers.Vectors (Positive, Example_Feed_Entry);

   --  ADR-0033 §3: application metadata (Root.Set_Metadata), emitted as the
   --  base "metadata" array of the root command in the caller's order.
   type Metadata_Feed_Entry is record
      Name  : Aclida.UTF_8_Storage.Stored_String;
      Value : Aclida.UTF_8_Storage.Stored_String;
   end record;

   package Metadata_Feed_Vectors is new Ada.Containers.Vectors (Positive, Metadata_Feed_Entry);

   --  The registered value providers in precedence order (captured handles;
   --  the emitter reads their Name).
   type Value_Provider_Feed_Entry is record
      Provider : Aclida.CLI.Value_Providers.Value_Provider_Access;
   end record;

   package Value_Provider_Feed_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, Value_Provider_Feed_Entry);

   --  ADR-0033 §7 / §10.8: the shortcut providers in chain order (captured
   --  handles; a static provider's entries are enumerated, a dynamic one is
   --  a name only).
   type Shortcut_Feed_Entry is record
      Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access;
   end record;

   package Shortcut_Feed_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, Shortcut_Feed_Entry);

   --  ADR-0033 §9, ADR-0034: one registered constraint, registration
   --  order.  Command_Id is the declaring command, whose node carries the
   --  entry; No_Command = the root (like Environment_Entry).  Inheritable
   --  True emits "recursive": true.
   type Constraint_Entry is record
      Rule        : Aclida.CLI.Validation.Typed_Rules.Typed_Rule;
      Command_Id  : Cmd.Command_Id_Extended := Cmd.No_Command;
      Inheritable : Boolean := True;
   end record;

   package Constraint_Feed_Vectors is new Ada.Containers.Vectors (Positive, Constraint_Entry);

   --  ADR-0033 §3: the Ids of the framework-generated commands.
   package Command_Id_Feed_Vectors is new Ada.Containers.Vectors (Positive, Cmd.Command_Id);

   --  The roles an entry can carry: No_Role is never fed (Add_Builtin_Command
   --  skips it), so the subtype keeps it out of the feed by construction.
   subtype Feed_Builtin_Role is Builtin_Role range Role_Help .. Role_Shortcut;

   type Builtin_Role_Entry is record
      Id   : Cmd.Command_Id;
      Role : Feed_Builtin_Role;
   end record;

   package Builtin_Role_Feed_Vectors is new Ada.Containers.Vectors (Positive, Builtin_Role_Entry);

   --  Private store of the dump's facts.  The public instance of the same
   --  element type is the child unit Doc_Fact_Feed_Vectors (a parent cannot
   --  with its child, so the dump keeps its own).
   package Doc_Fact_Store_Vectors is new Ada.Containers.Vectors (Positive, Doc_Fact_Entry);

   --  The request record (see the declaration above).  Every field is written
   --  by Make_Dump_Input or an Add_* builder of this package.
   type Dump_Input is record
      --  Registry walked by the emitter (tree reached from Root_Id).
      Registry : Registry_Holders.Holder;

      --  Id of the root command; the "command" envelope member (position
      --  encodes Is_Root, REQ-IRJSON-002).  A bad Id (no such command) is a
      --  caller contract violation — an argument precondition, not a runtime
      --  Result (REQ-IRJSON-001).
      Root_Id : Cmd.Command_Id;

      --  Application version string (REQ-IRJSON-002 "info.version" source).
      App_Version : Aclida.UTF_8_Storage.Stored_String;

      --  Application-level environment prefix at dump time (D4).
      Env_Prefix : Aclida.UTF_8_Storage.Stored_String;

      --  Number of valid entries in Args (0 .. Max_Registry_Args), in
      --  registration order (mirrors Custom_Args_Record.Count).
      Count : Natural := 0;

      --  Captured-handle feed entries 1..Count (registration order);
      --  entries beyond Count are invalid and never read.
      Args : Dump_Arg_Array;

      --  Number of valid entries in Excluded_Commands (0 .. Max_Excluded_Commands).
      Excluded_Count : Natural := 0;

      --  Command Ids (with pre-captured names) the walker must skip;
      --  entries 1..Excluded_Count are valid (D8: __dump-registry itself).
      Excluded_Commands : Excluded_Array;

      --  Number of valid entries in Authors (0 .. Max_Authors), in
      --  registration order (REQ-IRJSON-011).
      Authors_Count : Natural := 0;

      --  Author strings 1..Authors_Count (registration order); entries
      --  beyond Authors_Count are invalid and never read.  Emitted as the
      --  root-only info member "x-aclida-authors", entirely omitted when
      --  Authors_Count = 0 (omitted-when-empty, REQ-IRJSON-011).
      Authors : Author_Array;

      --  2026-09-24 amendment (REQ-IRJSON-013): standalone environment
      --  entities, registration order; each is emitted in the
      --  "x-aclida-environments" member of its declaring command's node
      --  (FUNC-ENV-014), omitted entirely on a node that declares none.
      Environments : Environment_Feed_Vectors.Vector;

      --  Root command default occurrence policy at dump time
      --  (REQ-IRJSON-014).
      Default_Occurrences : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single;

      --  Usage examples of every command, declaration order; each command
      --  node carries its own as "x-aclida-examples" (REQ-IRJSON-016).
      Examples : Example_Feed_Vectors.Vector;

      --  ADR-0033 §7 application-wide settings, emitted on info
      --  (REQ-IRJSON-020).  The defaults are the Root_Command defaults.
      Unknown_Mode      : Par.Unknown_Parameter_Mode := Par.Mode_Strict;
      Collected_Warning : Boolean := True;
      Conflict          : Aclida.CLI.Command.Options.Conflict_Strategy := Aclida.CLI.Command.Options.Local_Priority;
      Value_Providers   : Value_Provider_Feed_Vectors.Vector;
      --  "x-aclida-shortcuts" is emitted only when expansion is enabled.
      Shortcuts_Enabled : Boolean := False;
      Shortcuts         : Shortcut_Feed_Vectors.Vector;
      Hooks             : Hook_Feed_Vectors.Vector;

      --  ADR-0033 §3: root metadata (base "metadata").
      Metadata : Metadata_Feed_Vectors.Vector;

      --  ADR-0033 §3/§4/§10.12: built-in markers.  Builtin_Commands lists
      --  the framework-generated commands ("x-aclida-builtin": true).
      --  Help_Long_Name is the long name of the built-in help flag ("" when
      --  none): its registry-only definition is emitted once, on the root,
      --  with "recursive": true and "x-aclida-builtin": true, and skipped
      --  on the other commands (the runtime accepts it everywhere).
      Builtin_Commands : Command_Id_Feed_Vectors.Vector;
      Help_Long_Name   : Aclida.UTF_8_Storage.Stored_String;
      Epilogue         : Aclida.UTF_8_Storage.Stored_String;

      --  Effective root-only short spelling of the built-in version flag
      --  (follow-up D review).  The version flag object keeps its stable
      --  default 'V', so the IR emits this resolved spelling instead;
      --  No_Short means long-only.
      Version_Short_Name : Aclida.CLI.Short_Names.Optional_Short_Name := 'V';

      --  ADR-0035: the roles of the framework-generated commands.
      Builtin_Roles : Builtin_Role_Feed_Vectors.Vector;

      --  ADR-0033 §9, ADR-0034: constraints with their declaring command
      --  (REQ-IRJSON-021).
      Constraints : Constraint_Feed_Vectors.Vector;

      --  ADR-0035: documentation facts (REQ-IRJSON-022).
      Info_Docs : Info_Doc_Facts;
      Doc_Facts : Doc_Fact_Store_Vectors.Vector;
   end record;

end Aclida.CLI.Command.Serialization;
